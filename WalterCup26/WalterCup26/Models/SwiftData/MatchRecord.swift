import Foundation
import SwiftData

// MARK: - MatchRecord
// Replaces GameCache (JSON blob). Stores one match per row with typed fields.

@Model final class MatchRecord {
    @Attribute(.unique) var matchId: Int = 0

    // Teams
    var homeTeamId: Int = 0
    var homeTeamName: String = ""
    var homeTeamAbbrev: String = ""
    var homeTeamColor: String?

    var awayTeamId: Int = 0
    var awayTeamName: String = ""
    var awayTeamAbbrev: String = ""
    var awayTeamColor: String?

    // Score & Status
    var homeScore: String = ""
    var awayScore: String = ""
    var statusState: String = "pre"   // "pre" / "in" / "post"
    var statusText: String = ""
    var statusColor: String = "#1a1a1a"
    var statusBgColor: String?

    // Venue
    var venueId: Int?
    var venueName: String = "TBD"
    var venueCity: String?
    var venueCountry: String?

    // Match info
    var group: String = ""
    var kickoffISO: String = ""
    var userLocalDate: String?
    var userLocalTime: String?
    var userLocalTime12h: String?

    var cachedAt: Date = Date()
    var seasonType: Int = 0

    // Relationships
    @Relationship(deleteRule: .cascade) var scorers: [ScorerRecord] = []
    @Relationship(deleteRule: .cascade) var cards: [CardRecord] = []

    init(matchId: Int) {
        self.matchId = matchId
    }
}

// MARK: - ScorerRecord

@Model final class ScorerRecord {
    var playerName: String = ""
    var minuteDisplay: String = ""
    var timeValue: Double = 0
    var isHome: Bool = true
    var isOwnGoal: Bool = false
    var match: MatchRecord?

    init(playerName: String, minuteDisplay: String,
         timeValue: Double, isHome: Bool, isOwnGoal: Bool) {
        self.playerName = playerName
        self.minuteDisplay = minuteDisplay
        self.timeValue = timeValue
        self.isHome = isHome
        self.isOwnGoal = isOwnGoal
    }
}

// MARK: - CardRecord

@Model final class CardRecord {
    var playerName: String = ""
    var minuteDisplay: String = ""
    var timeValue: Double = 0
    var isHome: Bool = true
    var cardType: String = "yellow"   // "yellow" / "red"
    var match: MatchRecord?

    init(playerName: String, minuteDisplay: String,
         timeValue: Double, isHome: Bool, cardType: String) {
        self.playerName = playerName
        self.minuteDisplay = minuteDisplay
        self.timeValue = timeValue
        self.isHome = isHome
        self.cardType = cardType
    }
}
