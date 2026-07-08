//
//  EditablePromptView.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// View for editing AI prompt sections.
struct EditablePromptView: View {
    @Binding var settings: SettingsModel
    @Environment(\.dismiss) private var dismiss

    // Default prompt sections
    private let defaultPrompts: [String: String] = [
        "preGame": "Write a brief pre-match analysis (3-4 sentences). " +
                   "You can discuss aspects like: - Key players to watch " +
                   "- Recent form and momentum - Historical head-to-head " +
                   "- Tactical approaches expected " +
                   "- Predicted outcome based on current form",
        "inGame": "Write a brief LIVE match analysis (3-4 sentences). " +
                  "You can discuss aspects like: - Current score and momentum " +
                  "- Players making an impact - Tactical observations " +
                  "- What each team needs to do to win " +
                  "- Predicted outcome based on current state",
        "postGame": "Write a brief post-match analysis (3-4 sentences). " +
                    "You can discuss aspects like: - Final score and whether result was expected " +
                    "- Star players and key moments - Tactical analysis of what decided the game " +
                    "- Comparison to pre-match predictions " +
                    "- Implications for tournament progression"
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(defaultPrompts.keys), id: \.self) { key in
                    NavigationLink("Edit \(formattedKey(key)) Prompt") {
                        PromptSectionView(
                            settings: $settings,
                            sectionKey: key,
                            defaultText: defaultPrompts[key] ?? ""
                        )
                    }
                }
            }
            .navigationTitle("Edit AI Prompts")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func formattedKey(_ key: String) -> String {
        switch key {
        case "preGame": return "Pre-Game"
        case "inGame": return "In-Game"
        case "postGame": return "Post-Game"
        default: return key.capitalized
        }
    }
}

#Preview {
    EditablePromptView(settings: .constant(SettingsModel()))
}
