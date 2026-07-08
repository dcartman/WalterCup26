//
//  PromptSectionView.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Reusable view for editing a single prompt section.
struct PromptSectionView: View {
    @Binding var settings: SettingsModel
    let sectionKey: String
    let defaultText: String

    @State private var editedText: String
    @State private var showResetAlert = false
    @Environment(\.dismiss) private var dismiss

    init(settings: Binding<SettingsModel>, sectionKey: String, defaultText: String) {
        self._settings = settings
        self.sectionKey = sectionKey
        self.defaultText = defaultText
        self._editedText = State(initialValue:
            settings.wrappedValue.editablePromptTexts[sectionKey] ?? defaultText
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextEditor(text: $editedText)
                        .font(.body)
                        .frame(minHeight: 200)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                        .padding(.vertical, 8)

                    HStack {
                        Spacer()
                        Text("Characters: \(editedText.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } header: {
                    Text("Prompt Text")
                }

                Section {
                    Button("Reset to Default") {
                        showResetAlert = true
                    }
                    .foregroundColor(.red)

                    Button("Save Changes") {
                        saveChanges()
                        dismiss()
                    }
                    .disabled(editedText.isEmpty)
                }
            }

            Spacer()
        }
        .navigationTitle(formattedKey(sectionKey))
        .navigationBarTitleDisplayMode(.inline)
        .alert("Reset to Default", isPresented: $showResetAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                editedText = defaultText
            }
        } message: {
            Text("This will discard all your custom changes to this prompt section.")
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
    }

    private func formattedKey(_ key: String) -> String {
        switch key {
        case "preGame": return "Pre-Game Prompt"
        case "inGame": return "In-Game Prompt"
        case "postGame": return "Post-Game Prompt"
        default: return key.capitalized + " Prompt"
        }
    }

    private func saveChanges() {
        settings.editablePromptTexts[sectionKey] = editedText
        SettingsManager.shared.update(settings)
    }
}

#Preview {
    NavigationStack {
        PromptSectionView(
            settings: .constant(SettingsModel()),
            sectionKey: "preGame",
            defaultText: "Default pre-game prompt text"
        )
    }
}
