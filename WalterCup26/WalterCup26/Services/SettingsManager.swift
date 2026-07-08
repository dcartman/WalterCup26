//
//  SettingsManager.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import Foundation

/// Manages persistent app settings using UserDefaults.
final class SettingsManager {
    static let shared = SettingsManager()

    private let defaults = UserDefaults.standard
    private let settingsKey = "appSettings"

    private var currentSettings: SettingsModel

    private init() {
        if let data = defaults.data(forKey: settingsKey),
           let settings = try? JSONDecoder().decode(SettingsModel.self, from: data) {
            self.currentSettings = settings
        } else {
            self.currentSettings = SettingsModel()
        }
    }

    /// Load the current settings.
    func load() -> SettingsModel {
        return currentSettings
    }

    /// Save the current settings.
    func save() {
        if let data = try? JSONEncoder().encode(currentSettings) {
            defaults.set(data, forKey: settingsKey)
        }
    }

    /// Update settings with a new model.
    func update(_ newSettings: SettingsModel) {
        currentSettings = newSettings
        save()
    }

    /// Update a specific prompt text section.
    func updatePromptText(_ text: String, forSection section: String) {
        currentSettings.editablePromptTexts[section] = text
        save()
    }

    /// Toggle a data set's enabled state.
    func toggleDataSet(_ identifier: String) {
        if currentSettings.enabledDataSets.contains(identifier) {
            currentSettings.enabledDataSets.remove(identifier)
        } else {
            currentSettings.enabledDataSets.insert(identifier)
        }
        save()
    }

    /// Add a new custom data set.
    func addCustomDataSet(name: String, prompt: String, url: String?) {
        let newSet = CustomDataSet(name: name, prompt: prompt, url: url)
        currentSettings.customDataSets.append(newSet)
        save()
    }

    /// Remove a custom data set.
    func removeCustomDataSet(_ id: UUID) {
        currentSettings.customDataSets.removeAll { $0.id == id }
        save()
    }
}
