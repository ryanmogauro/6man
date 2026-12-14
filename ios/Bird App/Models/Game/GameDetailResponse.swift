struct GameDetailResponse: Decodable {
    let away_team_id: Int
    let away_team_player_logs: [PlayerLog]?
    let home_team_id: Int
    let home_team_player_logs: [PlayerLog]?
    let status: String
    let scorebox: GameScoreLine?
    let live_odds: LiveOdds?
    let pregame_odds: PregameOdds?
    let metadata: GameMetadata?
    let standings: GameTeamStandingsData?
    let last_five_games: LastFiveGamesData?
    /// Who was on the roster but did not appear. Sent for final games only —
    /// absent while a game is upcoming or live, since the bench is still in
    /// play, and an empty array when everyone on the roster got in.
    let home_team_inactives: [InactivePlayer]?
    let away_team_inactives: [InactivePlayer]?
}
