import Foundation

// MARK: - Standings Team

struct StandingsTeam: Sendable {
    let id: Int
    let name: String
    let abbreviation: String
}

// MARK: - Standings Entry

struct StandingsEntry: Identifiable, Sendable {
    var id: Int { teamId }
    let teamId: Int
    let team: StandingsTeam
    let played: Int
    let wins: Int
    let draws: Int
    let losses: Int
    let goalsFor: Int
    let goalsAgainst: Int
    let goalDiff: Int
    let points: Int

    /// Alias kept for compatibility with existing gd references during migration.
    var gd: Int { goalDiff }
}

// MARK: - Standings Group

struct StandingsGroup: Identifiable, Sendable {
    let id: String
    let name: String
    let entries: [StandingsEntry]
}
