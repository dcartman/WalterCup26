import Foundation

// MARK: - Match Data Source Protocol

/// Abstraction over any match data provider (ESPN, mock, future API).
/// Conforming to this protocol allows swapping the data source without
/// touching the repository, view model, or views.
protocol MatchDataSource: Sendable {
    func fetchMatches() async throws -> [Match]
    func fetchMatchSummary(id: Int) async throws -> MatchSummary
    func fetchStandings() async throws -> [StandingsGroup]
}
