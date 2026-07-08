//
//  ESPNBoxscore.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Boxscore (match statistics)

struct ESPNBoxscore: Codable, Sendable {
    let form: [ESPNForm]
    let teams: [ESPNBoxscoreTeams]?
}

struct ESPNBoxscoreTeams: Codable, Sendable {
    let team: ESPNTeam
    let statistics: [ESPNBoxscoreStat]
    let displayOrder: Int
    let homeAway: String
}

struct ESPNBoxscoreTeam: Codable, Sendable {
    let id: Int
    let slug: String
    let location: String
    let name: String
    let abbreviation: String
    let displayName: String
    let shortDisplayName: String
    let color: String
    let alternateColor: String
    let logo: String
    let uniform: ESPNRosterUniform
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        slug = try container.decodeIfPresent(String.self, forKey: .slug)!
        location = try container.decodeIfPresent(String.self, forKey: .location)!
        name = try container.decodeIfPresent(String.self, forKey: .name)!
        abbreviation = try container.decodeIfPresent(String.self, forKey: .abbreviation)!
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)!
        shortDisplayName = try container.decodeIfPresent(String.self, forKey: .shortDisplayName)!
        color = try container.decodeIfPresent(String.self, forKey: .color)!
        alternateColor = try container.decodeIfPresent(String.self, forKey: .alternateColor)!
        logo = try container.decodeIfPresent(String.self, forKey: .logo)!
        uniform = try container.decodeIfPresent(ESPNRosterUniform.self, forKey: .uniform)!
        
    }
    
    enum CodingKeys: CodingKey {
        case id, slug, location, name, abbreviation, displayName, shortDisplayName, color, alternateColor, logo, uniform
    }
}

struct ESPNBoxscoreStat: Codable, Sendable {
    let name: String
    let displayValue: Float
    let label: String?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        
        let displayValue_str = (try? container.decodeIfPresent(String.self, forKey: .displayValue)) ?? "0"
        displayValue = Float(displayValue_str)!
        
        label = try? container.decodeIfPresent(String.self, forKey: .label)
    }
    enum CodingKeys: CodingKey { case name, displayValue, label }
}

struct ESPNForm: Codable, Sendable {
    let displayOrder: Int
    let team: ESPNTeam
    let events: [ESPNFormEvent]
}

struct ESPNFormEvent: Identifiable, Codable, Sendable {
    let id: Int
    let atVs: String
    let gameDate: String
    let score: String
    let homeTeamId: Int
    let awayTeamId: Int
    let homeTeamScore: Int
    let awayTeamScore: Int
    let homeAggregateScore: Int
    let awayAggregateScore: Int
    let homeShootoutScore: Int
    let awayShootoutScore: Int
    let homeTeamAdvance: Bool?
    let awayTeamAdvance: Bool?
    let gameResult: String?
    let matchNote: String?
    let competitionName: String
    let roundName: String?
    let opponent: ESPNTeam
    let leagueName: String?
    let leagueAbbreviation: String?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = (
            try? container.decodeIfPresent(String.self, forKey: .id)
        ) ?? ""
        id = Int(id_str)!
        
        atVs = (
            try! container.decodeIfPresent(String.self, forKey: .atVs)
        ) ?? ""
        
        gameDate = (
            try? container.decodeIfPresent(String.self, forKey: .gameDate)
        ) ?? ""
        
        score = (
            try? container.decodeIfPresent(String.self, forKey: .score)
        ) ?? ""
        
        let homeTeamId_str : String = (
            try? container.decodeIfPresent(String.self, forKey: .homeTeamId)
        ) ?? ""
        homeTeamId = Int(homeTeamId_str)!
        
        let awayTeamId_str : String = (
            try? container.decodeIfPresent(String.self, forKey: .awayTeamId)
        ) ?? ""
        awayTeamId = Int(awayTeamId_str)!
        
        let homeTeamScore_str : String = (
            try? container.decodeIfPresent(String.self, forKey: .homeTeamScore)
        ) ?? ""
        homeTeamScore = Int(homeTeamScore_str)!
        
        let awayTeamScore_str : String = (
            try? container.decodeIfPresent(String.self, forKey: .awayTeamScore)
        ) ?? ""
        awayTeamScore = Int(awayTeamScore_str)!
        
        let homeAggregateScore_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .homeAggregateScore)
        ) ?? ""
        homeAggregateScore = Int(homeAggregateScore_str)!
        
        let awayAggregateScore_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .awayAggregateScore)
        ) ?? ""
        awayAggregateScore = Int(awayAggregateScore_str)!
        
        let homeShootoutScore_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .homeShootoutScore)
        ) ?? ""
        homeShootoutScore = Int(homeShootoutScore_str)!
        
        let awayShootoutScore_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .awayShootoutScore)
        ) ?? ""
        awayShootoutScore = Int(awayShootoutScore_str)!
        
        let homeTeamAdvance_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .homeTeamAdvance)
        ) ?? "false"
        homeTeamAdvance = homeTeamAdvance_str == "true" ? true : false
        
        let awayTeamAdvance_str = (
            try? container
                .decodeIfPresent(String.self, forKey: .awayTeamAdvance)
        ) ?? "false"
        awayTeamAdvance = awayTeamAdvance_str == "true" ? true : false
        
        gameResult = try? container.decodeIfPresent(String.self, forKey: .gameResult)
        matchNote = try? container.decodeIfPresent(String.self, forKey: .matchNote)
        competitionName = try container.decodeIfPresent(String.self, forKey: .competitionName)!
        roundName = try? container.decodeIfPresent(String.self, forKey: .roundName)
        
        opponent = (
            try container.decodeIfPresent(ESPNTeam.self, forKey: .opponent)!
        )
        
        leagueName = try? container.decodeIfPresent(String.self, forKey: .leagueName)
        leagueAbbreviation = try? container.decodeIfPresent(String.self, forKey: .leagueAbbreviation)
        
    }
    enum CodingKeys: CodingKey { case id, atVs, gameDate, score, homeTeamId, awayTeamId, homeTeamScore, awayTeamScore, homeAggregateScore, awayAggregateScore, homeShootoutScore, awayShootoutScore, homeTeamAdvance, awayTeamAdvance, gameResult, matchNote, competitionName, roundName, opponent, leagueName, leagueAbbreviation }
}
