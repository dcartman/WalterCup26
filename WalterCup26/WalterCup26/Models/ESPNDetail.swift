//
//  ESPNDetail.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Details (Goal / Card Events)

struct ESPNDetail: Codable, Sendable {
    // Standard
    let clock: ESPNClock
    let team: ESPNDetailTeam
    let scoringPlay: Bool
    let redCard: Bool
    let penaltyKick: Bool
    let ownGoal: Bool
    
    // Scoreboard
    let type: ESPNDetailType?
    let scoreValue: Int?
    let yellowCard: Bool?
    let shootout: Bool?
    let athletesInvolved: [ESPNAthlete]?
    
    // Match Summary
    let participants: [ESPNParticipant]?
    let addedClock: ESPNAddedClock?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        clock = try container.decodeIfPresent(ESPNClock.self, forKey: .clock)!
        team = try container.decodeIfPresent(ESPNDetailTeam.self, forKey: .team)!
        scoringPlay = try container.decodeIfPresent(Bool.self, forKey: .scoringPlay)!
        redCard = try container.decodeIfPresent(Bool.self, forKey: .redCard)!
        penaltyKick = try container.decodeIfPresent(Bool.self, forKey: .penaltyKick)!
        ownGoal = try container.decodeIfPresent(Bool.self, forKey: .ownGoal)!
        
        type = try? container.decodeIfPresent(ESPNDetailType.self, forKey: .type)
        scoreValue = try? container.decodeIfPresent(Int.self, forKey: .scoreValue)
        yellowCard = try? container.decodeIfPresent(Bool.self, forKey: .yellowCard)
        shootout = try? container.decodeIfPresent(Bool.self, forKey: .shootout)
        athletesInvolved = try? container.decodeIfPresent([ESPNAthlete].self, forKey: .athletesInvolved)
        
        participants = try? container.decodeIfPresent([ESPNParticipant].self, forKey: .participants)
        addedClock = try? container.decodeIfPresent(ESPNAddedClock.self, forKey: .addedClock)
    }
    enum CodingKeys: CodingKey { case type, team, clock, scoreValue, scoringPlay, redCard, yellowCard, penaltyKick, ownGoal, shootout, athletesInvolved, participants, addedClock }
}

struct ESPNAddedClock: Codable, Sendable {
    let value: Float
    let displayValue: String
}

struct ESPNDetailType: Codable, Sendable {
    let id: Int
    let text: String       // "Goal", "Yellow Card", etc.

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        text = try container.decodeIfPresent(String.self, forKey: .text)!
    }
    
    enum CodingKeys: CodingKey {
        case id, text
    }
    
    init(id: Int, text: String) {
        self.id = id
        self.text = text
    }
}

struct ESPNDetailTeam: Codable, Sendable {
    let id: Int
    let location: String?
    let name: String?
    let abbreviation: String?
    let displayName: String?

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let idStr = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(idStr) ?? 0
        location = try? container.decodeIfPresent(String.self, forKey: .location)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        abbreviation = try? container.decodeIfPresent(String.self, forKey: .abbreviation)
        displayName = try? container.decodeIfPresent(String.self, forKey: .displayName)
    }
}

// MARK: - Participant (summary endpoint uses this instead of athletesInvolved)
struct ESPNParticipant: Codable, Sendable {
    let athlete: ESPNAthlete
}
