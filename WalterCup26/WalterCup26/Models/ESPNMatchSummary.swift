//
//  ESPNMatchSummary.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Match Summary

/// Response from the summary endpoint for a single match.
/// The summary returns the event data in a `header` field with same structure as scoreboard events.
struct ESPNMatchSummary: Codable, Sendable {
    let boxscore: ESPNBoxscore
    let gameInfo: ESPNSummaryGameInfo
    let lastFiveGames: [ESPNLastFiveGames]
    let headToHeadGames: [ESPNHeadToHeadGames]
    let leaders: [ESPNStatTeamLeaders]
    let pickcenter: [ESPNPickCenter]
    let news: ESPNNews
    let rosters: [ESPNGameRoster]
    let keyEvents: [ESPNKeyEvent]?
    let commentary: [ESPNCommentary]?
    let header: ESPNSummaryHeader
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        boxscore = try container
            .decodeIfPresent(ESPNBoxscore.self, forKey: .boxscore)!
        gameInfo = try container
            .decodeIfPresent(ESPNSummaryGameInfo.self, forKey: .gameInfo)!
        lastFiveGames = try container
            .decodeIfPresent([ESPNLastFiveGames].self, forKey: .lastFiveGames)!
        headToHeadGames = try container
            .decodeIfPresent([ESPNHeadToHeadGames].self, forKey: .headToHeadGames)!
        leaders = try container
            .decodeIfPresent([ESPNStatTeamLeaders].self, forKey: .leaders)!
        pickcenter = try container
            .decodeIfPresent([ESPNPickCenter].self, forKey: .pickcenter)!
        news = try container
            .decodeIfPresent(ESPNNews.self, forKey: .news)!
        rosters = try container
            .decodeIfPresent([ESPNGameRoster].self, forKey: .rosters)!
        keyEvents = try? container
            .decodeIfPresent([ESPNKeyEvent].self, forKey: .keyEvents)
        commentary = try? container
            .decodeIfPresent([ESPNCommentary].self, forKey: .commentary)
        header = try container
            .decodeIfPresent(ESPNSummaryHeader.self, forKey: .header)!
    }
    enum CodingKeys: CodingKey {
        case boxscore, gameInfo, lastFiveGames, headToHeadGames, leaders, pickcenter, news, rosters, keyEvents, commentary, header
    }
    
}

struct ESPNSummaryGameInfo: Codable, Sendable {
    let venue: ESPNVenue
    let attendance: Int?
    let officials: [ESPNOfficial]?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        venue = try container.decodeIfPresent(ESPNVenue.self, forKey: .venue)!
        attendance = try? container.decodeIfPresent(Int.self, forKey: .attendance)
        officials = try? container.decodeIfPresent([ESPNOfficial].self, forKey: .officials)
    }
    
    enum CodingKeys: CodingKey {
        case venue, attendance, officials
    }
}

// MARK: - Header Similar but not identical to Event
struct ESPNSummaryHeader: Codable, Sendable {
    let id: Int
    let season: ESPNSeason
    let timeValid: Bool
    let competitions: [ESPNCompetition]
    let league: ESPNLeague
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        season = try container.decodeIfPresent(ESPNSeason.self, forKey: .season)!
        timeValid = try container.decodeIfPresent(Bool.self, forKey: .timeValid)!
        competitions = try container
            .decodeIfPresent([ESPNCompetition].self, forKey: .competitions)!
        league = try container.decodeIfPresent(ESPNLeague.self, forKey: .league)!
    }
    
    enum CodingKeys: CodingKey {
        case id, season, timeValid, competitions, league
    }
}

struct ESPNSeason: Codable, Sendable {
    let year: Int
    let current: Bool
    let type: Int
    let name: String
}

struct ESPNLeague: Codable, Sendable {
    let id: String
    let uid: String
    let name: String
    let abbreviation: String
    let shortName: String
    let midsizeName: String
    let slug: String
    let isTournament: Bool
}

// MARK: - Key Events & Commentary
struct ESPNKeyEvent: Codable, Sendable {
    let id: Int
    let type: ESPNDetailType
    let period: ESPNKeyEventPeriod
    let clock: ESPNClock
    let scoringPlay: Bool
    let wallclock: String
    let shootout: Bool
    let team: ESPNTeamRef?
    let participants: [ESPNParticipant]?
    let text: String?
    let shortText: String?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        type = try container.decodeIfPresent(ESPNDetailType.self, forKey: .type)!
        period = try container.decodeIfPresent(ESPNKeyEventPeriod.self, forKey: .period)!
        clock = try container.decodeIfPresent(ESPNClock.self, forKey: .clock)!
        scoringPlay = try container.decodeIfPresent(Bool.self, forKey: .scoringPlay)!
        wallclock = try container.decodeIfPresent(String.self, forKey: .wallclock) ?? ""
        shootout = try container.decodeIfPresent(Bool.self, forKey: .shootout)!
        team = try? container.decodeIfPresent(ESPNTeamRef.self, forKey: .team)
        participants = try? container
            .decodeIfPresent([ESPNParticipant].self, forKey: .participants)
        text = try? container.decodeIfPresent(String.self, forKey: .text)
        shortText = try? container.decodeIfPresent(String.self, forKey: .shortText)
    }
    
    enum CodingKeys: CodingKey {
        case id, type, period, clock, scoringPlay, wallclock, shootout, team, participants, text, shortText
    }
}

struct ESPNKeyEventPeriod: Codable, Sendable {
    let number: Int
}

struct ESPNKeyEventType: Codable, Sendable {
    let id: Int
    let text: String
    let type: String
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        text = try container.decodeIfPresent(String.self, forKey: .text)!
        type = try container.decodeIfPresent(String.self, forKey: .type)!
    }
    
    enum CodingKeys: CodingKey {
        case id, text, type
    }
}

struct ESPNCommentary: Codable, Sendable {
    let sequence: Int
    let time: ESPNCommentaryTime
    let text: String?
    let clock: ESPNClock?
    let play: ESPNCommentaryPlay?
    let team: ESPNTeamRef?
    let athletes: [ESPNAthlete]?
}

struct ESPNCommentaryTime: Codable, Sendable {
    let value: Float
    let displayValue: String
}

struct ESPNCommentaryPlay: Codable, Sendable {
    let id: Int
    let type: ESPNKeyEventType
    let text: String
    let shortText: String?
    let period: ESPNKeyEventPeriod
    let clock: ESPNClock
    let team: ESPNCommentaryTeam?
    let participants: [ESPNParticipant]?
    let wallclock: String?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        type = try container
            .decodeIfPresent(ESPNKeyEventType.self, forKey: .type)!
        text = try container.decodeIfPresent(String.self, forKey: .text)!
        shortText = try? container.decodeIfPresent(String.self, forKey: .shortText)
        period = try container
            .decodeIfPresent(ESPNKeyEventPeriod.self, forKey: .period)!
        clock = try container.decodeIfPresent(ESPNClock.self, forKey: .clock)!
        team = try? container
            .decodeIfPresent(ESPNCommentaryTeam.self, forKey: .team)
        participants = try? container
            .decodeIfPresent([ESPNParticipant].self, forKey: .participants)
        wallclock = try? container
            .decodeIfPresent(String.self, forKey: .wallclock)
    }
    
    enum CodingKeys: CodingKey {
        case id, type, text, shortText, period, clock, team, participants, wallclock
    }
}

struct ESPNCommentaryTeam: Codable, Sendable {
    let displayName: String
}

// MARK: - Last Five Games
struct ESPNLastFiveGames: Codable, Sendable {
    let displayOrder: Int
    let team: ESPNTeam
    let events: [ESPNFormEvent]
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayOrder = try container
            .decodeIfPresent(Int.self, forKey: .displayOrder)!
        team = try container
            .decodeIfPresent(ESPNTeam.self, forKey: .team)!
        events = try container
            .decodeIfPresent([ESPNFormEvent].self, forKey: .events)!
    }
    
    enum CodingKeys: CodingKey {
        case displayOrder, team, events
    }
}

struct ESPNLastFiveGame: Codable, Sendable {
    let id: String?
    let date: String?
    let name: String?
    let shortName: String?
    let competitions: [ESPNLastFiveCompetition]
}

struct ESPNLastFiveCompetition: Codable, Sendable {
    let id: String?
    let competitors: [ESPNLastFiveCompetitor]
    let status: ESPNLastFiveStatus?
}

struct ESPNLastFiveCompetitor: Codable, Sendable {
    let id: String
    let homeAway: String
    let winner: Bool
    let score: String
    let team: ESPNLastFiveTeam
}

struct ESPNLastFiveTeam: Codable, Sendable {
    let id: String?
    let abbreviation: String?
    let displayName: String?
}

struct ESPNLastFiveStatus: Codable, Sendable {
    let type: ESPNLastFiveStatusType?
}

struct ESPNLastFiveStatusType: Codable, Sendable {
    let id: String?
    let name: String?
    let state: String?
    let completed: Bool?
    let description: String?
    let detail: String?
    let shortDetail: String?
}
