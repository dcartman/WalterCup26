//
//  ESPNVenue.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


// MARK: - Venue

struct ESPNVenue: Identifiable, Codable, Sendable {
    let id: Int
    let fullName: String
    let address: ESPNAddress

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id_str = try container.decodeIfPresent(String.self, forKey: .id) ?? ""
        id = Int(id_str)!
        
        fullName = try container.decodeIfPresent(String.self, forKey: .fullName)!
        address = try container.decodeIfPresent(ESPNAddress.self, forKey: .address)!
    }
    enum CodingKeys: CodingKey { case id, fullName, address }
}

struct ESPNAddress: Codable, Sendable {
    let city: String
    let country: String
}
