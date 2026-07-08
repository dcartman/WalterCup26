@preconcurrency import Foundation

// MARK: - Match Status
// Moved from WorldCupService.swift

struct MatchStatus: Sendable, Hashable {
    let text: String
    let color: String          // hex, e.g. "#1a1a1a"
    let backgroundColor: String? // hex or nil

    enum State: Sendable { case pre, live, post }

    var state: State {
        if text.contains("✅") { return .post }
        if text.contains("🔴") { return .live }
        return .pre
    }
}

// MARK: - Goal Scorer
// Moved from WorldCupService.swift

struct GoalScorer: Sendable, Hashable {
    let playerName: String
    let minuteDisplay: String   // e.g. "9'", "45'+5'"
    let timeValue: Double       // seconds since kick-off, for sorting
}

// MARK: - Card Event
// Moved from WorldCupService.swift

struct CardEvent: Sendable, Identifiable, Hashable {
    let id: String
    let playerName: String
    let minuteDisplay: String
    let timeValue: Double
    let cardType: CardType

    enum CardType: String, Sendable {
        case yellow
        case red

        var emoji: String {
            switch self {
            case .yellow: return "\u{1F7E8}" // 🟨
            case .red:    return "\u{1F7E5}" // 🟥
            }
        }
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: CardEvent, rhs: CardEvent) -> Bool { lhs.id == rhs.id }
}

// MARK: - Match Team

struct MatchTeam: Sendable, Hashable {
    let id: Int
    let name: String
    let abbreviation: String
    let color: String?
}

// MARK: - Match Venue

struct MatchVenue: Sendable, Hashable {
    let id: Int?
    let name: String
    let city: String?
    let country: String?

    var displayName: String {
        guard let city, !city.isEmpty else { return name }
        return "\(name), \(city)"
    }
}

// MARK: - Match

struct Match: Identifiable, Sendable, Hashable {
    let id: Int
    let home: MatchTeam
    let away: MatchTeam
    let homeScore: String
    let awayScore: String
    let status: MatchStatus
    let venue: MatchVenue
    let group: String
    let kickoffISO: String
    let kickoffDate: Date?
    let userLocalDate: String?      // MM/dd/yyyy (pre-computed)
    let userLocalTime: String?      // HH:mm     (pre-computed)
    let userLocalTime12h: String?   // hh:mm a   (pre-computed)
    let homeScorers: [GoalScorer]
    let awayScorers: [GoalScorer]
    let homeCards: [CardEvent]
    let awayCards: [CardEvent]
    /// ESPN season.type — identifies bracket round (13800=R16, 13799=QF, etc.). 0 = group stage.
    let seasonType: Int

    // MARK: Convenience aliases — ease gradual migration from EnrichedGame
    var homeTeam: String   { home.name }
    var awayTeam: String   { away.name }
    var homeTeamId: Int    { home.id }
    var awayTeamId: Int    { away.id }
    var homeAbbrev: String { home.abbreviation }
    var awayAbbrev: String { away.abbreviation }
    var homeColor: String? { home.color }
    var awayColor: String? { away.color }
    var stadiumName: String      { venue.displayName }
    var homeScoreDisplay: String { homeScore }
    var awayScoreDisplay: String { awayScore }
    var eventDate: String        { kickoffISO }
    /// Match status state string for BracketMatchRow ("pre" / "in" / "post").
    var statusState: String {
        switch status.state {
        case .post: return "post"
        case .live: return "in"
        case .pre:  return "pre"
        }
    }
}

// MARK: - Preview Fixture

extension Match {
    /// Ready-made post-game USA vs Canada match for Xcode previews.
    static let preview = Match(
        id: 1,
        home: MatchTeam(id: 1, name: "USA",    abbreviation: "USA", color: "002868"),
        away: MatchTeam(id: 2, name: "Canada", abbreviation: "CAN", color: "FF0000"),
        homeScore: "2", awayScore: "1",
        status: MatchStatus(text: "\u{2705} Full Time", color: "#2D6A4F", backgroundColor: nil),
        venue: MatchVenue(id: 7, name: "MetLife Stadium", city: "East Rutherford", country: "USA"),
        group: "Group A",
        kickoffISO: "2026-06-18T16:00Z",
        kickoffDate: ISO8601DateFormatter().date(from: "2026-06-18T16:00Z"),
        userLocalDate: "Jun 18, 2026",
        userLocalTime: "12:00",
        userLocalTime12h: "12:00 PM",
        homeScorers: [
            GoalScorer(playerName: "C. Pulisic",  minuteDisplay: "9'" , timeValue: 540),
            GoalScorer(playerName: "T. Weah",     minuteDisplay: "67'", timeValue: 4020)
        ],
        awayScorers: [
            GoalScorer(playerName: "A. Davies",   minuteDisplay: "45'+2'", timeValue: 2820)
        ],
        homeCards: [],
        awayCards: [],
        seasonType: 0
    )
}
