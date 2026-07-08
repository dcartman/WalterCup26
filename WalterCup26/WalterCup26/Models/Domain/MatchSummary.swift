import Foundation

// MARK: - Match Stat Row
// Moved from MatchDetailView.swift

struct MatchStatRow: Identifiable, Sendable {
    let id: String
    let name: String
    let displayName: String
    let abbreviation: String
    let homeValue: Int
    let awayValue: Int

    init(name: String, displayName: String, abbreviation: String, homeValue: Int, awayValue: Int) {
        self.id = name
        self.name = name
        self.displayName = displayName
        self.abbreviation = abbreviation
        self.homeValue = homeValue
        self.awayValue = awayValue
    }
}

// MARK: - Match Leader

struct MatchLeader: Sendable {
    let playerName: String
    let teamName: String
    let isHome: Bool
    let statType: String
    let statValue: String
}

// MARK: - Match Odds

struct MatchOdds: Sendable {
    let homeWinOdds: String?
    let drawOdds: String?
    let awayWinOdds: String?
    let homeWinPct: Double?
    let drawPct: Double?
    let awayWinPct: Double?
    let provider: String?
}

// MARK: - Match News Item

struct MatchNewsItem: Sendable {
    let headline: String
    let description: String?
    let publishedISO: String?
    let isHomeTeam: Bool?
}

// MARK: - Team Form

struct TeamForm: Sendable {
    let teamId: Int
    let isHome: Bool
    let entries: [FormEntry]
}

struct FormEntry: Sendable {
    let opponentName: String
    let result: String   // "W" / "L" / "D"
    let score: String
    let gameDate: String
}

// MARK: - Match Official

struct MatchOfficial: Sendable {
    let fullName: String
    let role: String
}

// MARK: - Match Summary

/// Full data for the match detail view.
/// `events` uses UnifiedMatchEvent (Phase 1 compat — will become MatchEvent in Phase 3).
struct MatchSummary: Sendable {
    let match: Match
    let events: [UnifiedMatchEvent]
    let stats: [MatchStatRow]
    let leaders: [MatchLeader]
    let odds: MatchOdds?
    let news: [MatchNewsItem]
    let teamForm: [TeamForm]
    let attendance: Int?
    let officials: [MatchOfficial]
}
