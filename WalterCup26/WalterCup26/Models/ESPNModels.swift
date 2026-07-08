import Foundation


// MARK: - Clock

struct ESPNClock: Codable, Sendable {
    let value: Double
    let displayValue: String
}

struct ESPNTeamRef: Codable, Sendable {
    let id: Int

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let idStr = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(idStr) ?? 0
    }
}


struct ESPNOfficial: Codable, Sendable {
    let fullName: String
    let displayName: String
    let position: ESPNOfficialPosition
    let order: Int
}

struct ESPNOfficialPosition: Identifiable, Codable, Sendable {
    let id: Int
    let name: String
    let displayName: String
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        name = try container.decodeIfPresent(String.self, forKey: .name)!
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)!
    }
    
    enum CodingKeys: CodingKey {
        case id, name, displayName
    }
}

// MARK: - Calendar (for date range)

struct ESPNCalendarResponse: Codable, Sendable {
    let season: ESPNCalendarSeason?
}

struct ESPNCalendarSeason: Codable, Sendable {
    let startDate: String?
    let endDate: String?
}

// MARK: - Season Ref (embedded)

struct ESPNSeasonRef: Codable, Sendable {
    let year: Int
    let type: Int
    let slug: String
}

// MARK: - Head to Head games
struct ESPNHeadToHeadGames: Codable, Sendable {
    let team: ESPNTeam
    let events: [ESPNFormEvent]
}

// MARK: - Leaders
struct ESPNStatTeamLeaders: Codable, Sendable {
    let team: ESPNTeam
    let leaders: [ESPNStatLeaders]
}

struct ESPNStatLeaders: Codable, Sendable {
    let name: String
    let displayName: String
    let leaders: [ESPNLeader]
    let advantage: Bool?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)!
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)!
        leaders = try container
            .decodeIfPresent([ESPNLeader].self, forKey: .leaders)!
        advantage = try? container
            .decodeIfPresent(Bool.self, forKey: .advantage)
    }
    
    enum CodingKeys: CodingKey {
        case name, displayName, leaders, advantage
    }
}

struct ESPNLeader: Codable, Sendable {
    let displayValue: String
    let athlete: ESPNAthlete
    let statistics: [ESPNStatistic]?
    let summary: String?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayValue = try container
            .decodeIfPresent(String.self, forKey: .displayValue)!
        athlete = try container
            .decodeIfPresent(ESPNAthlete.self, forKey: .athlete)!
        statistics = try? container
            .decodeIfPresent([ESPNStatistic].self, forKey: .statistics)
        summary = try? container
            .decodeIfPresent(String.self, forKey: .summary)
    }
    
    enum CodingKeys: CodingKey {
        case displayValue, athlete, statistics, summary
    }
}

struct ESPNStatistic: Codable, Sendable {
    let name: String
    let displayName: String
    let shortDisplayName: String
    let description: String
    let abbreviation: String
    let value: Float
    let displayValue: String
}


// MARK: - Pick Center & Odds

struct ESPNPickCenter: Codable, Sendable {
    let details: String
    let overUnder: Float
    let spread: Float
    let overOdds: Float
    let underOdds: Float
    let awayTeamOdds: ESPNTeamOdds
    let homeTeamOdds: ESPNTeamOdds
}

struct ESPNOdds: Codable, Sendable {
    let details: String
    let overUnder: Float
    let spread: Float
    let overOdds: Float
    let underOdds: Float
    let awayTeamOdds: ESPNTeamOdds
    let homeTeamOdds: ESPNTeamOdds
    
}

struct ESPNTeamOdds: Codable, Sendable {
    let favorite: Bool
    let underdog: Bool
    let moneyLine: Int
    let spreadOdds: Float
    let teamId: Int?
    let favoriteAtOpen: Bool
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        favorite = try container.decodeIfPresent(Bool.self, forKey: .favorite)!
        underdog = try container.decodeIfPresent(Bool.self, forKey: .underdog)!
        moneyLine = try container.decodeIfPresent(Int.self, forKey: .moneyLine)!
        spreadOdds = try container.decodeIfPresent(Float.self, forKey: .spreadOdds)!
        let teamId_str = try container.decodeIfPresent(String.self,forKey: .teamId) ?? ""
        teamId = Int(teamId_str)
        favoriteAtOpen = try container.decodeIfPresent(Bool.self, forKey: .favoriteAtOpen)!
    }
    
    enum CodingKeys: CodingKey {
        case favorite, underdog, moneyLine, spreadOdds, teamId, favoriteAtOpen
    }
}

// MARK: - News
struct ESPNNews: Codable, Sendable {
    let header: String
    let articles: [ESPNNewsArticle]?
}

struct ESPNTeamNews: Codable, Sendable {
    let articles: [ESPNNewsArticle]?
    let headlines: [ESPNNewsHeadline]?
}

struct ESPNNewsArticle: Codable, Sendable {
    let id: Int
    let type: String
    let headline: String
    let description: String
    let published: String
}

struct ESPNNewsHeadline: Codable, Sendable {
    let text: String?
    let timestamp: String?
}

// MARK: - Rosters
struct ESPNGameRoster: Codable, Sendable {
    let homeAway: String
    let winner: Bool
    let team: ESPNTeam
    let roster: [ESPNRosterSpot]?
    let uniform: ESPNRosterUniform?
    let formation: String?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        homeAway = try container
            .decodeIfPresent(String.self, forKey: .homeAway)!
        winner = try container
            .decodeIfPresent(Bool.self, forKey: .winner)!
        team = try container
            .decodeIfPresent(ESPNTeam.self, forKey: .team)!
        roster = try? container
            .decodeIfPresent([ESPNRosterSpot].self, forKey: .roster)
        uniform = try? container
            .decodeIfPresent(ESPNRosterUniform.self, forKey: .uniform)
        formation = try? container
            .decodeIfPresent(String.self, forKey: .formation)
    }
    
    enum CodingKeys: CodingKey {
        case homeAway, winner, team, roster, uniform, formation
    }
}

struct ESPNRosterSpot: Codable, Sendable {
    let active: Bool
    let starter: Bool
    let jersey: String
    let athlete: ESPNAthlete
    let position: ESPNAthletePosition?
    let subbedIn: Bool
    let subbedOut: Bool
    let formationPlace: String
    let stats: [ESPNStatistic]
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        active = try container
            .decodeIfPresent(Bool.self, forKey: .active)!
        starter = try container
            .decodeIfPresent(Bool.self, forKey: .starter)!
        jersey = try container
            .decodeIfPresent(String.self, forKey: .jersey)!
        athlete = try container
            .decodeIfPresent(ESPNAthlete.self, forKey: .athlete)!
        position = try? container
            .decodeIfPresent(ESPNAthletePosition.self, forKey: .position)
        subbedIn = try container
            .decodeIfPresent(Bool.self, forKey: .subbedIn)!
        subbedOut = try container
            .decodeIfPresent(Bool.self, forKey: .subbedOut)!
        formationPlace = try container
            .decodeIfPresent(String.self, forKey: .formationPlace)!
        stats = try container
            .decodeIfPresent([ESPNStatistic].self, forKey: .stats)!
    }
    
    enum CodingKeys: CodingKey {
        case active, starter, jersey, athlete, position, subbedIn, subbedOut, formationPlace, stats
    }
}

struct ESPNRosterUniform: Codable, Sendable {
    let type: String
    let color: String
    let alternateColor: String?
}
