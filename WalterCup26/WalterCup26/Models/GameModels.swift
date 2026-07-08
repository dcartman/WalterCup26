import Foundation
import SwiftData

// GameCache and StadiumCache removed in Phase 2.
// Replaced by MatchRecord / StandingsGroupRecord (Models/SwiftData/).

// MARK: - AI Analysis Cache

@Model
final class AnalysisCache {
    @Attribute(.unique) var gameId: Int

    // Pre-game analysis
    var pregameAnalysis: String?
    var pregamePick: String?
    var pregameTimestamp: Date?

    // In-game / live analysis (single, deprecated in favor of sub-phases below)
    var ingameAnalysis: String?
    var ingamePick: String?
    var ingameTimestamp: Date?

    // In-game sub-phase analyses (preferred over the single ingameAnalysis)
    var midFirstHalfAnalysis: String?
    var midFirstHalfPick: String?
    var midFirstHalfTimestamp: Date?

    var halfTimeAnalysis: String?
    var halfTimePick: String?
    var halfTimeTimestamp: Date?

    var midSecondHalfAnalysis: String?
    var midSecondHalfPick: String?
    var midSecondHalfTimestamp: Date?

    // Post-game analysis
    var postgameAnalysis: String?
    var postgamePick: String?
    var postgameTimestamp: Date?

    init(gameId: Int) {
        self.gameId = gameId
    }
}

// MARK: - Chat Messages

@Model
final class ChatMessage {
    @Attribute(.unique) var id: String
    var gameId: Int
    var role: String  // "user" or "assistant"
    var content: String
    var timestamp: Date

    init(gameId: Int, role: String, content: String, timestamp: Date) {
        self.id = UUID().uuidString
        self.gameId = gameId
        self.role = role
        self.content = content
        self.timestamp = timestamp
    }
}

// RosterCache removed — replaced by RosterRecord + AthleteRecord (Models/SwiftData/RosterRecord.swift)
