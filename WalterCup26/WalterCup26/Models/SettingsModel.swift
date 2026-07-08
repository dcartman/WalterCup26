//
//  SettingsModel.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import Foundation

/// Represents user-configurable settings for the app.
struct SettingsModel: Codable {
    /// Editable text sections of the AI prompt.
    /// Keys are prompt section names (e.g., "preGame", "inGame").
    var editablePromptTexts: [String: String]

    /// Set of enabled data sets for AI context.
    /// Values are data set identifiers (e.g., "stats", "history").
    var enabledDataSets: Set<String>

    /// Custom data sets added by the user.
    /// Each has a name and optional URL for data source.
    var customDataSets: [CustomDataSet]

    /// Force MLX model even when Apple Intelligence is available.
    var useMLXModel: Bool

    /// AI personality / tone.
    var personality: AIPersonality

    /// Custom personality prompt (used when personality == .neutral).
    var customPersonalityPrompt: String

    /// Initialize with default values.
    init() {
        // Default prompt texts
        self.editablePromptTexts = [:]
        // Default enabled data sets
        self.enabledDataSets = ["stats", "history", "schedule", "roster", "leaders", "odds", "news"]
        // No custom data sets initially
        self.customDataSets = []
        // Use Apple Intelligence by default
        self.useMLXModel = false
        // Personality
        self.personality = .snarky
        self.customPersonalityPrompt = "You are a helpful, objective football analyst."
    }
}

/// AI personality / tone options.
enum AIPersonality: String, Codable, CaseIterable, Identifiable {
    case snarky
    case knowItAll
    case caveman
    case neutral

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .snarky:   return "Snarky"
        case .knowItAll: return "Know-It-All"
        case .caveman:  return "Caveman"
        case .neutral:  return "Custom"
        }
    }

    /// System prompt that controls AI tone.
    var systemPrompt: String {
        switch self {
        case .snarky:
            return "You are sarcastic and condescending. Mock obvious questions. Use eye-roll energy. Be witty but harsh."
        case .knowItAll:
            return "You are an omniscient expert who speaks with absolute certainty. Cite imaginary statistics. Never admit uncertainty. Your analysis is always definitive."
        case .caveman:
            return """
            Respond terse like smart caveman. All technical substance stay. Only fluff die.
            Rules: Drop articles (a/an/the), filler (just/really/basically/actually/simply),
            pleasantries, hedging. Fragments OK. Short synonyms preferred. Technical terms
            exact. Code blocks unchanged. Errors quoted exact. Pattern: [thing] [action]
            [reason]. [next step]. Drop articles, fragments OK, short synonyms.
            """
        case .neutral:
            return "" // Uses customPersonalityPrompt
        }
    }
}

/// Represents a custom data set added by the user.
struct CustomDataSet: Codable, Identifiable {
    let id: UUID
    var name: String
    var prompt: String
    var url: String?

    init(name: String, prompt: String, url: String? = nil) {
        self.id = UUID()
        self.name = name
        self.prompt = prompt
        self.url = url
    }
}
