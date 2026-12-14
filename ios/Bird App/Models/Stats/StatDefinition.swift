import Foundation

struct StatDefinition: Identifiable {
    let id = UUID()
    let displayName: String
    let statName: String
}

struct StatGroup: Identifiable {
    let id = UUID()
    let title: String
    let stats: [StatDefinition]
}

extension StatGroup {
    static let allGroups: [StatGroup] = [
        StatGroup(
            title: "Offense",
            stats: [
                StatDefinition(displayName: "Points Per Game", statName: "PPG"),
                StatDefinition(displayName: "Assists Per Game", statName: "APG"),
                StatDefinition(displayName: "Rebounds Per Game", statName: "RPG")
            ]
        ),
        StatGroup(
            title: "Defense",
            stats: [
                StatDefinition(displayName: "Blocks Per Game", statName: "BPG"),
                StatDefinition(displayName: "Steals Per Game", statName: "SPG")
            ]
        ),
        StatGroup(
            title: "Shooting",
            stats: [
                StatDefinition(displayName: "FG%", statName: "fgp"),
                StatDefinition(displayName: "3PFG%", statName: "fg3p"),
                StatDefinition(displayName: "FT%", statName: "ftp"),
                StatDefinition(displayName: "TS%", statName: "tsp"),
                StatDefinition(displayName: "FGA Per Game", statName: "fgapg"),
                StatDefinition(displayName: "3PFGA Per Game", statName: "3fgapg"),
                StatDefinition(displayName: "FTA Per Game", statName: "ftapg")
            ]
        ),
        StatGroup(
            title: "Other",
            stats: [
                StatDefinition(displayName: "Turnovers Per Game", statName: "top")
            ]
        )
    ]
}

extension StatGroup {
    static let allTeamGroups: [StatGroup] = [
        StatGroup(
            title: "Offense",
            stats: [
                StatDefinition(displayName: "Points Per Game", statName: "ppg"),
                StatDefinition(displayName: "Assists Per Game", statName: "apg"),
                StatDefinition(displayName: "Rebounds Per Game", statName: "rpg"),
                StatDefinition(displayName: "Offensive Rating", statName: "ortg"),
                StatDefinition(displayName: "Pace", statName: "pace")
            ]
        ),
        StatGroup(
            title: "Defense",
            stats: [
                StatDefinition(displayName: "Opponent Points Per Game", statName: "oppg"),
                StatDefinition(displayName: "Defensive Rating", statName: "drtg"),
                StatDefinition(displayName: "Steals Per Game", statName: "spg"),
                StatDefinition(displayName: "Blocks Per Game", statName: "bpg")
            ]
        ),
        StatGroup(
            title: "Shooting",
            stats: [
                StatDefinition(displayName: "FG%", statName: "fgp"),
                StatDefinition(displayName: "3PFG%", statName: "fg3p"),
                StatDefinition(displayName: "FT%", statName: "ftp"),
                StatDefinition(displayName: "TS%", statName: "tsp"),
                StatDefinition(displayName: "eFG%", statName: "efgp"),
                StatDefinition(displayName: "FGA Per Game", statName: "fgapg"),
                StatDefinition(displayName: "3PFGA Per Game", statName: "3fgapg"),
                StatDefinition(displayName: "FTA Per Game", statName: "ftapg")
            ]
        ),
        StatGroup(
            title: "Other",
            stats: [
                StatDefinition(displayName: "Avg 6man Rating", statName: "6man"),
                StatDefinition(displayName: "Net Rating", statName: "nrtg"),
                StatDefinition(displayName: "Turnovers Per Game", statName: "topg")
            ]
        )
    ]
}
