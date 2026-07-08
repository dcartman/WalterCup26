//
//  ESPNTeam.swift
//  WalterCup26
//
//  Created by Daniel Carter on 6/24/26.
//


struct ESPNTeam: Codable, Sendable {
    let id: Int
    let displayName: String
    let abbreviation: String
    
    
    // Optional
    let logo: String?
    let shortDisplayName: String?
    let name: String?
    let location: String?
    let color: String?
    let alternateColor: String?
    let isActive: Bool?
    

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id_str : String = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        id = Int(id_str)!
        abbreviation = (try? container.decodeIfPresent(String.self, forKey: .abbreviation)) ?? ""
        displayName = (try? container.decodeIfPresent(String.self, forKey: .displayName)) ?? "?"
        logo = try? container.decodeIfPresent(String.self, forKey: .logo)
        
        shortDisplayName = try? container.decodeIfPresent(String.self, forKey: .shortDisplayName)
        name = try? container.decodeIfPresent(String.self, forKey: .name)
        location = try? container.decodeIfPresent(String.self, forKey: .location)
        color = try? container.decodeIfPresent(String.self, forKey: .color)
        alternateColor = try? container.decodeIfPresent(String.self, forKey: .alternateColor)
        isActive = try? container.decodeIfPresent(Bool.self, forKey: .isActive)
    }
    enum CodingKeys: CodingKey { case id, abbreviation, displayName, shortDisplayName, name, location, color, alternateColor, isActive, logo }

    nonisolated init(
        id: Int,
        abbreviation: String,
        displayName: String,
        shortDisplayName: String,
        name: String,
        location: String,
        color: String,
        alternateColor: String,
        isActive: Bool,
        logo: String
    ) {
        self.id = id
        self.abbreviation = abbreviation
        self.displayName = displayName
        self.shortDisplayName = shortDisplayName
        self.name = name
        self.location = location
        self.color = color
        self.alternateColor = alternateColor
        self.isActive = isActive
        self.logo = logo
    }
}
