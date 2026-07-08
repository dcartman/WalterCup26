//
//  ESPNScoreboard.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - ESPN Scoreboard Response

struct ESPNScoreboard: Codable, Sendable {
    let events: [ESPNEvent]
    let day: ESPNDay?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        events = (try? container.decodeIfPresent([ESPNEvent].self, forKey: .events)) ?? []
        day = try? container.decodeIfPresent(ESPNDay.self, forKey: .day)
    }
    enum CodingKeys: CodingKey { case events, day }
}

struct ESPNDay: Codable, Sendable {
    let date: String
}
