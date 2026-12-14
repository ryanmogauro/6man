package live

import (
	"context"
	"database/sql"
	"log"
)

// DBWriteJob is one unit of work for the DBWriter.
type DBWriteJob struct {
	Game *MappedGame
	Odds *MappedOdds // may be nil if odds haven't been fetched yet
}

// DBWriter persists write jobs on its own goroutine so database latency never
// blocks the Hub.
type DBWriter struct {
	db   *sql.DB
	jobs chan DBWriteJob

	// Games already seen Final. Line scores are only written for Live games, so
	// a job built before a game ended can still be sitting in the queue once it
	// has, and writing it would put a partial fourth quarter over the finished
	// result. Only processJob touches this, and Run calls processJob
	// sequentially, so it needs no locking.
	finalized map[int]bool
}

// NewDBWriter creates a DBWriter that queues up to bufSize jobs.
func NewDBWriter(db *sql.DB, bufSize int) *DBWriter {
	return &DBWriter{
		db:        db,
		jobs:      make(chan DBWriteJob, bufSize),
		finalized: make(map[int]bool),
	}
}

// Enqueue adds a job without blocking, dropping it if the queue is full.
func (w *DBWriter) Enqueue(job DBWriteJob) {
	select {
	case w.jobs <- job:
	default:
		log.Printf("[db_writer] write queue full, dropping job for game %d", job.Game.GameID)
	}
}

// Run processes jobs sequentially until ctx is cancelled.
func (w *DBWriter) Run(ctx context.Context) {
	log.Println("[db_writer] started")

	for {
		select {
		case <-ctx.Done():
			log.Println("[db_writer] stopped")
			return
		case job := <-w.jobs:
			w.processJob(ctx, job)
		}
	}
}

// processJob runs all writes for one poll result. Errors are logged, not fatal.
func (w *DBWriter) processJob(ctx context.Context, job DBWriteJob) {
	g := job.Game

	if g.Status == StatusLive || g.Status == StatusFinal {
		if err := w.updateGame(ctx, g); err != nil {
			log.Printf("[db_writer] updateGame failed for game %d: %v", g.GameID, err)
		}
	}

	if g.Status == StatusFinal {
		w.finalized[g.GameID] = true
	}

	// Player logs and line scores are only available from BDL for Live games.
	if g.Status == StatusLive && g.RawBDL != nil {
		if err := w.upsertPlayerLogs(ctx, g); err != nil {
			log.Printf("[db_writer] upsertPlayerLogs failed for game %d: %v", g.GameID, err)
		}
		// A Live job for a game that has already ended is stale by definition:
		// its line score stops partway through the last quarter, and writing it
		// would undo the finished one.
		if w.finalized[g.GameID] {
			log.Printf("[db_writer] skipping stale live line score for finished game %d", g.GameID)
		} else if err := w.upsertLineScore(ctx, g); err != nil {
			log.Printf("[db_writer] upsertLineScore failed for game %d: %v", g.GameID, err)
		}
	}

	if job.Odds != nil {
		if err := w.upsertLiveOdds(ctx, g.GameID, job.Odds); err != nil {
			log.Printf("[db_writer] upsertLiveOdds failed for game %d: %v", g.GameID, err)
		}
	}
}

// updateGame writes live score, period, clock and status.
func (w *DBWriter) updateGame(ctx context.Context, g *MappedGame) error {
	_, err := w.db.ExecContext(ctx, `
		UPDATE games
		SET home_score = $1,
		    away_score = $2,
		    period     = $3,
		    clock      = $4,
		    status     = $5,
		    updated_at = NOW()
		WHERE game_id = $6
	`, g.HomeScore, g.AwayScore, g.Period, g.Clock, string(g.Status), g.GameID)
	return err
}

// upsertPlayerLogs writes player stat lines for both teams.
func (w *DBWriter) upsertPlayerLogs(ctx context.Context, g *MappedGame) error {
	allPlayers := append(g.HomePlayers, g.AwayPlayers...)

	for _, p := range allPlayers {
		var minVal *int
		if p.Min != nil {
			minVal = p.Min
		}

		_, err := w.db.ExecContext(ctx, `
			INSERT INTO player_game_logs (
				game_id, player_id, team_id,
				min, fgm, fga, fg_pct,
				fg3m, fg3a, fg3_pct,
				ftm, fta, ft_pct,
				oreb, dreb, reb,
				ast, stl, blk, tov, pf, pts,
				plus_minus
			) VALUES (
				$1, $2, $3,
				$4, $5, $6, $7,
				$8, $9, $10,
				$11, $12, $13,
				$14, $15, $16,
				$17, $18, $19, $20, $21, $22,
				$23
			)
			ON CONFLICT (game_id, player_id) DO UPDATE SET
				team_id    = EXCLUDED.team_id,
				min        = EXCLUDED.min,
				fgm        = EXCLUDED.fgm,
				fga        = EXCLUDED.fga,
				fg_pct     = EXCLUDED.fg_pct,
				fg3m       = EXCLUDED.fg3m,
				fg3a       = EXCLUDED.fg3a,
				fg3_pct    = EXCLUDED.fg3_pct,
				ftm        = EXCLUDED.ftm,
				fta        = EXCLUDED.fta,
				ft_pct     = EXCLUDED.ft_pct,
				oreb       = EXCLUDED.oreb,
				dreb       = EXCLUDED.dreb,
				reb        = EXCLUDED.reb,
				ast        = EXCLUDED.ast,
				stl        = EXCLUDED.stl,
				blk        = EXCLUDED.blk,
				tov        = EXCLUDED.tov,
				pf         = EXCLUDED.pf,
				pts        = EXCLUDED.pts,
				plus_minus = EXCLUDED.plus_minus
		`, g.GameID, p.PlayerID, p.TeamID,
			minVal, p.FGM, p.FGA, p.FGPct,
			p.FG3M, p.FG3A, p.FG3Pct,
			p.FTM, p.FTA, p.FTPct,
			p.OREB, p.DREB, p.REB,
			p.AST, p.STL, p.BLK, p.TOV, p.PF, p.PTS,
			p.PlusMinus,
		)
		if err != nil {
			return err
		}
	}

	return nil
}

// upsertLineScore writes the per-period scoring breakdown.
//
// An update that would lower either total is refused: scores only rise, so the
// incoming row is stale. The finalize workflow also writes this row, so
// ordering is not guaranteed. Downward corrections must be applied by hand.
func (w *DBWriter) upsertLineScore(ctx context.Context, g *MappedGame) error {
	ls := g.LineScore

	_, err := w.db.ExecContext(ctx, `
		INSERT INTO game_line_scores (
			game_id, home_team_id, away_team_id,
			h_q1, h_q2, h_q3, h_q4,
			h_ot1, h_ot2, h_ot3, h_ot4,
			h_total,
			a_q1, a_q2, a_q3, a_q4,
			a_ot1, a_ot2, a_ot3, a_ot4,
			a_total
		) VALUES (
			$1, $2, $3,
			$4, $5, $6, $7,
			$8, $9, $10, $11,
			$12,
			$13, $14, $15, $16,
			$17, $18, $19, $20,
			$21
		)
		ON CONFLICT (game_id) DO UPDATE SET
			home_team_id = EXCLUDED.home_team_id,
			away_team_id = EXCLUDED.away_team_id,
			h_q1 = EXCLUDED.h_q1, h_q2 = EXCLUDED.h_q2,
			h_q3 = EXCLUDED.h_q3, h_q4 = EXCLUDED.h_q4,
			h_ot1 = EXCLUDED.h_ot1, h_ot2 = EXCLUDED.h_ot2,
			h_ot3 = EXCLUDED.h_ot3, h_ot4 = EXCLUDED.h_ot4,
			h_total = EXCLUDED.h_total,
			a_q1 = EXCLUDED.a_q1, a_q2 = EXCLUDED.a_q2,
			a_q3 = EXCLUDED.a_q3, a_q4 = EXCLUDED.a_q4,
			a_ot1 = EXCLUDED.a_ot1, a_ot2 = EXCLUDED.a_ot2,
			a_ot3 = EXCLUDED.a_ot3, a_ot4 = EXCLUDED.a_ot4,
			a_total = EXCLUDED.a_total
		WHERE COALESCE(EXCLUDED.h_total, 0) >= COALESCE(game_line_scores.h_total, 0)
		  AND COALESCE(EXCLUDED.a_total, 0) >= COALESCE(game_line_scores.a_total, 0)
	`, g.GameID, g.HomeTeamID, g.AwayTeamID,
		ls.HQ1, ls.HQ2, ls.HQ3, ls.HQ4,
		ls.HOT1, ls.HOT2, ls.HOT3, ls.HOT4,
		ls.HTotal,
		ls.AQ1, ls.AQ2, ls.AQ3, ls.AQ4,
		ls.AOT1, ls.AOT2, ls.AOT3, ls.AOT4,
		ls.ATotal,
	)
	return err
}

// upsertLiveOdds writes to live_odds, which is separate from pregame_odds.
func (w *DBWriter) upsertLiveOdds(ctx context.Context, gameID int, odds *MappedOdds) error {
	_, err := w.db.ExecContext(ctx, `
		INSERT INTO live_odds (
			game_id, spread, total,
			moneyline_away, moneyline_home
		) VALUES (
			$1, $2, $3, $4, $5
		)
		ON CONFLICT (game_id) DO UPDATE SET
			spread         = EXCLUDED.spread,
			total          = EXCLUDED.total,
			moneyline_away = EXCLUDED.moneyline_away,
			moneyline_home = EXCLUDED.moneyline_home,
			updated_at     = NOW()
	`, gameID, odds.Spread, odds.Total, odds.MoneylineAway, odds.MoneylineHome)
	return err
}
