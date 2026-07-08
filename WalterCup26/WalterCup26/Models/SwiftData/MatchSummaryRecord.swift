import Foundation
import SwiftData

// MARK: - MatchSummaryRecord
// Caches detail-view data for one match. matchId links to MatchRecord (no @Relationship
// — looked up by matchId to keep the schema simple).

@Model final class MatchSummaryRecord {
    @Attribute(.unique) var matchId: Int = 0
    var cachedAt: Date = Date()

    @Relationship(deleteRule: .cascade) var events: [MatchEventRecord] = []
    @Relationship(deleteRule: .cascade) var stats: [MatchStatRecord] = []
    @Relationship(deleteRule: .cascade) var leaders: [MatchLeaderRecord] = []
    @Relationship(deleteRule: .cascade) var odds: MatchOddsRecord?
    @Relationship(deleteRule: .cascade) var newsItems: [MatchNewsRecord] = []
    @Relationship(deleteRule: .cascade) var teamForm: [TeamFormRecord] = []

    init(matchId: Int) {
        self.matchId = matchId
    }
}

// MARK: - MatchEventRecord

@Model final class MatchEventRecord {
    var timeValue: Double = 0
    var minuteDisplay: String = ""
    var eventType: String = ""        // UnifiedEventType.storageKey
    var teamId: Int = 0
    var playerName: String?
    var eventDescription: String?
    var isHome: Bool?
    var substitutionOutName: String?
    var source: String = ""           // EventSource.rawValue
    var wallclockISO: String?
    var phaseLabel: String?
    var summary: MatchSummaryRecord?

    init(timeValue: Double, minuteDisplay: String, eventType: String,
         teamId: Int, playerName: String?, description: String?,
         isHome: Bool?, substitutionOutName: String?,
         source: String, wallclockISO: String?, phaseLabel: String?) {
        self.timeValue = timeValue
        self.minuteDisplay = minuteDisplay
        self.eventType = eventType
        self.teamId = teamId
        self.playerName = playerName
        self.eventDescription = description
        self.isHome = isHome
        self.substitutionOutName = substitutionOutName
        self.source = source
        self.wallclockISO = wallclockISO
        self.phaseLabel = phaseLabel
    }
}

// MARK: - MatchStatRecord

@Model final class MatchStatRecord {
    var statName: String = ""
    var displayName: String = ""
    var abbreviation: String = ""
    var homeValue: Int = 0
    var awayValue: Int = 0
    var summary: MatchSummaryRecord?

    init(statName: String, displayName: String, abbreviation: String,
         homeValue: Int, awayValue: Int) {
        self.statName = statName
        self.displayName = displayName
        self.abbreviation = abbreviation
        self.homeValue = homeValue
        self.awayValue = awayValue
    }
}

// MARK: - MatchLeaderRecord

@Model final class MatchLeaderRecord {
    var playerName: String = ""
    var teamName: String = ""
    var isHome: Bool = true
    var statType: String = ""
    var statValue: String = ""
    var summary: MatchSummaryRecord?

    init(playerName: String, teamName: String,
         isHome: Bool, statType: String, statValue: String) {
        self.playerName = playerName
        self.teamName = teamName
        self.isHome = isHome
        self.statType = statType
        self.statValue = statValue
    }
}

// MARK: - MatchOddsRecord

@Model final class MatchOddsRecord {
    var provider: String?
    var homeWinOdds: String?
    var drawOdds: String?
    var awayWinOdds: String?
    var homeWinPct: Double?
    var drawPct: Double?
    var awayWinPct: Double?
    var summary: MatchSummaryRecord?

    init() {}
}

// MARK: - MatchNewsRecord

@Model final class MatchNewsRecord {
    var headline: String = ""
    var newsDescription: String?
    var publishedISO: String?
    var isHomeTeam: Bool?
    var summary: MatchSummaryRecord?

    init(headline: String, description: String?,
         publishedISO: String?, isHomeTeam: Bool?) {
        self.headline = headline
        self.newsDescription = description
        self.publishedISO = publishedISO
        self.isHomeTeam = isHomeTeam
    }
}

// MARK: - TeamFormRecord

@Model final class TeamFormRecord {
    var teamId: Int = 0
    var isHome: Bool = true
    var opponentName: String = ""
    var result: String = ""    // "W" / "L" / "D"
    var score: String = ""
    var gameDate: String = ""
    var summary: MatchSummaryRecord?

    init(teamId: Int, isHome: Bool, opponentName: String,
         result: String, score: String, gameDate: String) {
        self.teamId = teamId
        self.isHome = isHome
        self.opponentName = opponentName
        self.result = result
        self.score = score
        self.gameDate = gameDate
    }
}
