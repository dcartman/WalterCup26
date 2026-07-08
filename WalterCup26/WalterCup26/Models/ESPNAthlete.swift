//
//  ESPNAthlete.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


struct ESPNAthlete: Codable, Sendable {
    let id: Int?
    let lastName: String?
    let fullName: String?
    let displayName: String?
    let shortName: String?
    let jersey: String?
    let team: ESPNTeamRef?
    let headshot: ESPNHeadshot?
    let position: ESPNAthletePosition?
    let status: ESPNAthleteStatus?
    
    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)
        
        lastName = try? container
            .decodeIfPresent(String.self, forKey: .lastName)
        fullName = try? container
            .decodeIfPresent(String.self, forKey: .fullName)
        displayName = try? container
            .decodeIfPresent(String.self, forKey: .displayName)
        shortName = try? container
            .decodeIfPresent(String.self, forKey: .shortName)
        jersey = try? container.decodeIfPresent(String.self, forKey: .jersey)
        team = try? container.decodeIfPresent(ESPNTeamRef.self, forKey: .team)
        headshot = try? container
            .decodeIfPresent(ESPNHeadshot.self, forKey: .headshot)
        position = try? container
            .decodeIfPresent(ESPNAthletePosition.self, forKey: .position)
        status = try? container
            .decodeIfPresent(ESPNAthleteStatus.self, forKey: .status)
    }
    
    enum CodingKeys: CodingKey {
        case id, lastName, fullName, displayName, shortName, jersey, team, headshot, position, status
    }
}

struct ESPNHeadshot: Codable, Sendable {
    let href: String
    let alt: String
}

struct ESPNAthleteStatus: Identifiable, Codable, Sendable {
    let id: Int
    let name: String
    let type: String
    let Abbreviation: String
}

struct ESPNAthletePosition: Codable, Sendable {
    let name: String
    let displayName: String
    let abbreviation: String?
}
