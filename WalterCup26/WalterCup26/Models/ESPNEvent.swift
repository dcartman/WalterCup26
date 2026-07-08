//
//  ESPNEvent.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//

// MARK: - ESPN Event (Match)
struct ESPNEvent: Identifiable, Codable, Sendable {
    let id: Int
    let date: String
    let name: String
    let shortName: String
    let season: ESPNSeasonRef
    let competitions: [ESPNCompetition]
    let status: ESPNStatus
    let venue: ESPNEventVenue
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id_str = try container.decodeIfPresent(String.self, forKey: .id)!
        id = Int(id_str)!
        
        date = try container.decodeIfPresent(String.self, forKey: .date)!
        name = try container.decodeIfPresent(String.self, forKey: .name)!
        shortName = try container
            .decodeIfPresent(String.self, forKey: .shortName)!
        season = try container.decode(ESPNSeasonRef.self, forKey: .season)
        competitions = try container
            .decodeIfPresent([ESPNCompetition].self, forKey: .competitions)!
        status = try container.decodeIfPresent(ESPNStatus.self, forKey: .status)!
        venue = try container
            .decodeIfPresent(ESPNEventVenue.self, forKey: .venue)!
    }
    
    enum CodingKeys: CodingKey {
        case id, date, name, shortName, season, competitions, status, venue
    }
}

struct ESPNEventVenue: Codable, Sendable {
    let displayName: String
}

// MARK: - ESPN Competition (Match Details)
struct ESPNCompetition: Codable, Sendable {
    let id: Int
    let date: String
    let status: ESPNStatus
    let venue: ESPNVenue?
    let altGameNote: String?
    let competitors: [ESPNCompetitor]?
    let details: [ESPNDetail]?
    let notes: [String]?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id)!
        id = Int(id_str)!
        
        date = try container.decodeIfPresent(String.self, forKey: .date)!
        status = try container.decodeIfPresent(ESPNStatus.self, forKey: .status)!
        venue = try? container.decodeIfPresent(ESPNVenue.self, forKey: .venue)
        altGameNote = try? container.decodeIfPresent(String.self, forKey: .altGameNote)
        competitors = try? container.decodeIfPresent([ESPNCompetitor].self, forKey: .competitors)
        details = try? container.decodeIfPresent([ESPNDetail].self, forKey: .details)
        notes = try? container.decodeIfPresent([String].self, forKey: .notes)
    }
    enum CodingKeys: CodingKey { case id, date, status, venue, altGameNote, competitors, details, notes }
}

// MARK: - Competitor (Team in Match)

struct ESPNCompetitor: Codable, Sendable {
    let id: Int
    let type: String?
    let order: Int
    let homeAway: String       // "home" or "away"
    let winner: Bool
    let advance: Bool?
    let score: String?
    let team: ESPNTeam
    let records: [ESPNRecord]?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        id = Int(id_str)!
        
        type = try? container.decodeIfPresent(String.self, forKey: .type)
        order = try container.decodeIfPresent(Int.self, forKey: .order)!
        homeAway = try container.decodeIfPresent(String.self, forKey: .homeAway)!
        winner = try container.decodeIfPresent(Bool.self, forKey: .winner)!
        advance = try? container.decodeIfPresent(Bool.self, forKey: .advance)
        score = try? container.decodeIfPresent(String.self, forKey: .score)
        team = (try? container.decodeIfPresent(ESPNTeam.self, forKey: .team)) ?? ESPNTeam(
            id: 0,
            abbreviation: "",
            displayName: "?",
            shortDisplayName: "",
            name: "?",
            location: "",
            color: "",
            alternateColor: "",
            isActive: false,
            logo: ""
        )
        records = try? container.decodeIfPresent([ESPNRecord].self, forKey: .records)
    }
    enum CodingKeys: CodingKey { case id, type, order, homeAway, winner, advance, score, team, records }
}

struct ESPNRecord: Codable, Sendable {
    let name: String?
    let summary: String?
}
