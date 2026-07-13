//
//  SettingsView.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI
@preconcurrency import FoundationModels

/// Unified settings view showing all options on one page.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = SettingsManager.shared.load()
    @State private var expandedPrompts: Set<String> = ["preGame", "inGame", "postGame"]
    @State private var newCustomDataSetName = ""
    @State private var newCustomDataSetPrompt = ""
    @State private var newCustomDataSetURL = ""

    // Default prompt texts for reference
    private let defaultPrompts: [String: String] = [
        "preGame": "Write a brief pre-match analysis (3-4 sentences). You can discuss: key players, recent form, head-to-head history, tactical approaches, predicted outcome.",
        "inGame": "Write a brief LIVE match analysis (3-4 sentences). Discuss: current score, momentum, impact players, tactical observations, what teams need to win.",
        "postGame": "Write a brief post-match analysis (3-4 sentences). Cover: final score, star players, key moments, tactical analysis, comparison to predictions."
    ]

    var body: some View {
        NavigationStack {
            Form {
                // Section 0: AI Model Selection
                Section {
                    Picker("AI Model", selection: Binding(
                        get: { settings.aiModel },
                        set: { newValue in
                            settings.aiModel = newValue
                            SettingsManager.shared.update(settings)
                        }
                    )) {
                        ForEach(availableModels) { model in
                            Text(model.displayName).tag(model)
                        }
                    }
                    .pickerStyle(.menu)
                } footer: {
                    Text("Apple Intelligence uses system on-device LLM (iOS 26+). MLX models run via MLX framework. Fallback to Bonsai if Apple Intelligence unavailable.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Section 1: AI Personality
                Section {
                    Picker("Personality", selection: Binding(
                        get: { settings.personality },
                        set: { newValue in
                            settings.personality = newValue
                            SettingsManager.shared.update(settings)
                        }
                    )) {
                        ForEach(AIPersonality.allCases) { personality in
                            Text(personality.displayName).tag(personality)
                        }
                    }
                    .pickerStyle(.menu)

                    if settings.personality == .neutral {
                        TextField("Custom personality prompt...", text: Binding(
                            get: { settings.customPersonalityPrompt },
                            set: { newValue in
                                settings.customPersonalityPrompt = newValue
                                SettingsManager.shared.update(settings)
                            }
                        ), axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                    }
                } header: {
                    Text("AI Personality")
                } footer: {
                    Text("Controls tone of AI analysis and chat. Custom lets you write your own.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Section 2: Prompt Customization
                Section {
                    Text(LocalizedString.settingsPromptCustomization)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)

                    ForEach(Array(defaultPrompts.keys), id: \.self) { key in
                        DisclosureGroup(
                                   isExpanded: Binding(
                                       get: { expandedPrompts.contains(key) },
                                       set: { isExpanded in
                                           if isExpanded {
                                               expandedPrompts.insert(key)
                                           } else {
                                               expandedPrompts.remove(key)
                                           }
                                       }
                                   ),
                                   content: {
                                       VStack(alignment: .leading) {
                                           Text(formattedKey(key))
                                               .font(.subheadline)
                                               .foregroundColor(.secondary)
                                               .padding(.bottom, 4)

                                           TextEditor(text: bindingForPrompt(key))
                                               .font(.body)
                                               .frame(height: 120)
                                               .overlay(
                                                   RoundedRectangle(cornerRadius: 8)
                                                       .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                               )

                                           HStack {
                                               Spacer()
                                               Text(LocalizedString.settingsCharacterCount(characterCountForPrompt(key)))
                                                   .font(.caption)
                                                   .foregroundColor(.secondary)

                                               Button(action: { resetPrompt(key) }) {
                                                   Text("Reset")
                                                       .font(.caption)
                                                       .foregroundColor(.red)
                                               }
                                           }
                                       }
                                       .padding(.vertical, 8)
                                   },
                                   label: {
                                       HStack {
                                           Text(formattedKey(key))
                                               .font(.headline)
                                           Spacer()
                                           Text("ⓘ")
                                               .font(.caption)
                                               .foregroundColor(.gray)
                                       }
                                   }
                               )
                        .padding(.vertical, 8)
                    }
                }

                // Section 2: Data Set Toggles
                Section {
                    Text(LocalizedString.settingsDataToggles)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)

                    ToggleSectionView(
                        title: LocalizedString.settingsDataToggles,
                        footer: LocalizedString.footerDataSources,
                        toggles: [
                            (LocalizedString.datasetStats, AppStrings.DataSets.matchStatistics, Binding(
                                get: { settings.enabledDataSets.contains(AppStrings.DataSets.matchStatistics) },
                                set: { isOn in
                                    toggleDataSet(AppStrings.DataSets.matchStatistics, isOn: isOn)
                                }
                            )),
                            (LocalizedString.datasetHistory, AppStrings.DataSets.historicalContext, Binding(
                                get: { settings.enabledDataSets.contains(AppStrings.DataSets.historicalContext) },
                                set: { isOn in
                                    toggleDataSet(AppStrings.DataSets.historicalContext, isOn: isOn)
                                }
                            )),
                            (LocalizedString.datasetForm, AppStrings.DataSets.recentForm, Binding(
                                get: { settings.enabledDataSets.contains(AppStrings.DataSets.recentForm) },
                                set: { isOn in
                                    toggleDataSet(AppStrings.DataSets.recentForm, isOn: isOn)
                                }
                            )),
                            (LocalizedString.datasetRoster, AppStrings.DataSets.squadInformation, Binding(
                                get: { settings.enabledDataSets.contains(AppStrings.DataSets.squadInformation) },
                                set: { isOn in
                                    toggleDataSet(AppStrings.DataSets.squadInformation, isOn: isOn)
                                }
                            )),
                            (LocalizedString.datasetRankings, AppStrings.DataSets.fifaRankings, Binding(
                                get: { settings.enabledDataSets.contains(AppStrings.DataSets.fifaRankings) },
                                set: { isOn in
                                    toggleDataSet(AppStrings.DataSets.fifaRankings, isOn: isOn)
                                }
                            ))
                        ]
                    )
                }

                // Section 3: Custom Data Sets
                Section {
                    Text(LocalizedString.settingsCustomData)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 8)

                    // Add new custom data set form
                    DataSetFormView(
                        name: $newCustomDataSetName,
                        prompt: $newCustomDataSetPrompt,
                        url: $newCustomDataSetURL,
                        onAdd: addCustomDataSet,
                        addButtonDisabled: newCustomDataSetName.isEmpty || newCustomDataSetPrompt.isEmpty
                    )

                    // List existing custom data sets
                    if !settings.customDataSets.isEmpty {
                        ForEach(settings.customDataSets) { dataSet in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(dataSet.name)
                                        .font(.headline)
                                    Text(dataSet.prompt)
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                    if let url = dataSet.url {
                                        Text(url)
                                            .font(.caption)
                                            .foregroundColor(.blue)
                                    }
                                }
                                Spacer()
                                Button(action: { deleteCustomDataSet(dataSet) }) {
                                    Image(systemName: "trash")
                                        .foregroundColor(.red)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                    }
                } footer: {
                    Text(LocalizedString.footerCustomData)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                // If Apple Intelligence became unavailable, fall back to Bonsai
                if !appleIntelligenceAvailable && settings.aiModel == .appleIntelligence {
                    settings.aiModel = .bonsai
                    SettingsManager.shared.update(settings)
                }
            }
        }
    }

    // MARK: - Helpers

    /// Models available on this device.
    private var availableModels: [AIModel] {
        var models = AIModel.allCases
        if !appleIntelligenceAvailable {
            models.removeAll { $0 == .appleIntelligence }
        }
        return models
    }

    /// Whether Apple Intelligence is available on this device.
    private var appleIntelligenceAvailable: Bool {
        guard #available(iOS 26.0, *) else { return false }
        guard case .available = SystemLanguageModel.default.availability else { return false }
        return true
    }

    private func characterCountForPrompt(_ key: String) -> Int {
        return settings.editablePromptTexts[key]?.count ?? defaultPrompts[key]?.count ?? 0
    }

    private func bindingForPrompt(_ key: String) -> Binding<String> {
        return Binding(
            get: {
                self.settings.editablePromptTexts[key] ?? self.defaultPrompts[key] ?? ""
            },
            set: { newValue in
                self.settings.editablePromptTexts[key] = newValue
                SettingsManager.shared.update(self.settings)
            }
        )
    }

    private func formattedKey(_ key: String) -> String {
        switch key {
        case "preGame": return LocalizedString.promptPreGame
        case "inGame": return LocalizedString.promptInGame
        case "postGame": return LocalizedString.promptPostGame
        default: return key.capitalized
        }
    }

    private func resetPrompt(_ key: String) {
        settings.editablePromptTexts[key] = defaultPrompts[key]
        SettingsManager.shared.update(settings)
    }

    private func toggleDataSet(_ id: String, isOn: Bool) {
        if isOn {
            settings.enabledDataSets.insert(id)
        } else {
            settings.enabledDataSets.remove(id)
        }
        SettingsManager.shared.update(settings)
    }

    private func addCustomDataSet() {
        let trimmedName = newCustomDataSetName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPrompt = newCustomDataSetPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = newCustomDataSetURL.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty && !trimmedPrompt.isEmpty else { return }

        SettingsManager.shared.addCustomDataSet(
            name: trimmedName,
            prompt: trimmedPrompt,
            url: trimmedURL.isEmpty ? nil : trimmedURL
        )

        // Refresh settings
        settings = SettingsManager.shared.load()
        newCustomDataSetName = ""
        newCustomDataSetPrompt = ""
        newCustomDataSetURL = ""
    }

    private func deleteCustomDataSet(_ dataSet: CustomDataSet) {
        SettingsManager.shared.removeCustomDataSet(dataSet.id)
        settings = SettingsManager.shared.load()
    }
}

#Preview {
    SettingsView()
}
