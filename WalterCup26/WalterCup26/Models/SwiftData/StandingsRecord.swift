import Foundation
import SwiftData

// MARK: - StandingsGroupRecord
// Replaces StadiumCache / inline standings from GameCache.

@Model final class StandingsGroupRecord {
    @Attribute(.unique) var groupName: String = ""
    var cachedAt: Date = Date()

    @Relationship(deleteRule: .cascade) var entries: [StandingsEntryRecord] = []

    init(groupName: String) {
        self.groupName = groupName
    }
}

// MARK: - StandingsEntryRecord

@Model final class StandingsEntryRecord {
    var teamId: Int = 0
    var teamName: String = ""
    var teamAbbrev: String = ""
    var played: Int = 0
    var wins: Int = 0
    var draws: Int = 0
    var losses: Int = 0
    var goalsFor: Int = 0
    var goalsAgainst: Int = 0
    var goalDiff: Int = 0
    var points: Int = 0
    var group: StandingsGroupRecord?

    init(teamId: Int, teamName: String, teamAbbrev: String,
         played: Int, wins: Int, draws: Int, losses: Int,
         goalsFor: Int, goalsAgainst: Int, goalDiff: Int, points: Int) {
        self.teamId = teamId
        self.teamName = teamName
        self.teamAbbrev = teamAbbrev
        self.played = played
        self.wins = wins
        self.draws = draws
        self.losses = losses
        self.goalsFor = goalsFor
        self.goalsAgainst = goalsAgainst
        self.goalDiff = goalDiff
        self.points = points
    }
}
