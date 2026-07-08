import Foundation
import SwiftData

// MARK: - RosterRecord
// Replaces RosterCache (JSON blob). One record per team with athlete rows.

@Model final class RosterRecord {
    @Attribute(.unique) var teamId: Int = 0
    var cachedAt: Date = Date()

    @Relationship(deleteRule: .cascade) var athletes: [AthleteRecord] = []

    init(teamId: Int) {
        self.teamId = teamId
    }
}

// MARK: - AthleteRecord

@Model final class AthleteRecord {
    var athleteId: String = ""
    var displayName: String = ""
    var shortName: String = ""

    // Position
    var positionName: String?
    var positionDisplayName: String?
    var positionAbbrev: String?

    // Profile
    var jersey: String?
    var age: Int?
    var heightInches: Double?   // imperial — stored as ESPN provides
    var weightPounds: Double?   // imperial — stored as ESPN provides

    // Images
    var headshotURL: String?
    var flagURL: String?

    // Injury (first injury only)
    var injuryStatus: String?
    var injuryDetail: String?

    // Stats — general category only
    var statsAppearances: Int?
    var statsGoals: Int?
    var statsAssists: Int?
    var statsYellowCards: Int?
    var statsRedCards: Int?

    var roster: RosterRecord?

    init(from athlete: RosterAthlete) {
        self.athleteId = athlete.id
        self.displayName = athlete.displayName
        self.shortName = athlete.shortName
        self.positionName = athlete.position?.name
        self.positionDisplayName = athlete.position?.displayName
        self.positionAbbrev = athlete.position?.abbreviation
        self.jersey = athlete.jersey
        self.age = athlete.age
        self.heightInches = athlete.height
        self.weightPounds = athlete.weight
        self.headshotURL = athlete.headshot?.href
        self.flagURL = athlete.flag?.href
        self.injuryStatus = athlete.injuries?.first?.status
        self.injuryDetail = athlete.injuries?.first?.detail

        // Extract general stats
        let general = athlete.statistics?.splits?.categories?.first {
            let n = $0.name?.lowercased() ?? ""
            let d = $0.displayName?.lowercased() ?? ""
            return n == "general" || d == "general"
        }
        for stat in general?.stats ?? [] {
            switch stat.name.lowercased() {
            case "gamesplayed", "gp":   statsAppearances  = Int(stat.value ?? 0)
            case "goals", "g":          statsGoals        = Int(stat.value ?? 0)
            case "assists", "a":        statsAssists      = Int(stat.value ?? 0)
            case "yellowcards", "yc":   statsYellowCards  = Int(stat.value ?? 0)
            case "redcards", "rc":      statsRedCards     = Int(stat.value ?? 0)
            default: break
            }
        }
    }
}
