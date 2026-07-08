//
//  ESPNStatus.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Status

struct ESPNStatus: Codable, Sendable {
    let clock: Double?
    let displayClock: String?
    let period: Int?
    let type: ESPNStatusType

    static let `default` = ESPNStatus(
        clock: nil, displayClock: nil, period: nil,
        type: ESPNStatusType(id: 0, name: "", state: "pre", completed: false,
                             description: "Scheduled", detail: "", shortDetail: "")
    )

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        clock = try? container.decodeIfPresent(Double.self, forKey: .clock)
        displayClock = try? container.decodeIfPresent(String.self, forKey: .displayClock)
        period = try? container.decodeIfPresent(Int.self, forKey: .period)
        type = (try? container.decodeIfPresent(ESPNStatusType.self, forKey: .type)) ?? ESPNStatusType(id: 0, name: "", state: "pre", completed: false, description: "", detail: "", shortDetail: "")
    }
    enum CodingKeys: CodingKey { case clock, displayClock, period, type }

    // For the default init
    init(clock: Double?, displayClock: String?, period: Int?, type: ESPNStatusType) {
        self.clock = clock
        self.displayClock = displayClock
        self.period = period
        self.type = type
    }
}

struct ESPNStatusType: Codable, Sendable {
    let id: Int
    let name: String
    let state: String       // "pre", "in", "post"
    let completed: Bool?
    let description: String
    let detail: String      // "FT", "HT", etc.
    let shortDetail: String

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        id = Int(id_str)!
        
        name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        state = (try? container.decodeIfPresent(String.self, forKey: .state)) ?? "pre"
        completed = try? container.decodeIfPresent(Bool.self, forKey: .completed)
        description = (try? container.decodeIfPresent(String.self, forKey: .description)) ?? ""
        detail = (try? container.decodeIfPresent(String.self, forKey: .detail)) ?? ""
        shortDetail = (try? container.decodeIfPresent(String.self, forKey: .shortDetail)) ?? ""
    }
    enum CodingKeys: CodingKey { case id, name, state, completed, description, detail, shortDetail }

    nonisolated init(
        id: Int,
        name: String,
        state: String,
        completed: Bool?,
        description: String,
        detail: String,
        shortDetail: String
    ) {
        self.id = id; self.name = name; self.state = state; self.completed = completed
        self.description = description; self.detail = detail; self.shortDetail = shortDetail
    }
}
