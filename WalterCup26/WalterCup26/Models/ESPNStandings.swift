//
//  ESPNStandings.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Standings

struct ESPNStandings: Codable, Sendable {
    let children: [ESPNStandingsGroup]?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        children = try? container.decodeIfPresent([ESPNStandingsGroup].self, forKey: .children)
    }
    enum CodingKeys: CodingKey { case children }
}

struct ESPNStandingsGroup: Identifiable, Codable, Sendable {
    let id: String
    let name: String
    let standings: ESPNStandingsData?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        standings = try? container.decodeIfPresent(ESPNStandingsData.self, forKey: .standings)
    }
    enum CodingKeys: CodingKey { case id, name, standings }
}

struct ESPNStandingsData: Codable, Sendable {
    let entries: [ESPNStandingEntry]?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entries = try? container.decodeIfPresent([ESPNStandingEntry].self, forKey: .entries)
    }
    enum CodingKeys: CodingKey { case entries }
}

struct ESPNStandingEntry: Identifiable, Codable, Sendable {
    let team: ESPNTeam
    let stats: [ESPNStandingStat]?
    let note: ESPNStandingNote?
    var id: Int { team.id }
}

struct ESPNStandingStat: Codable, Sendable {
    let name: String
    let displayValue: String
    let abbreviation: String?
}

struct ESPNStandingNote: Codable, Sendable {
    let color: String?
    let description: String?
}
