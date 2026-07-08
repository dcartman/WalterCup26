//
//  AddDataSetView.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// View for adding a new custom data set.
struct AddDataSetView: View {
    @Binding var settings: SettingsModel
    @State private var name = ""
    @State private var url = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Data Set Name", text: $name)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)

                    TextField("Data Source URL (optional)", text: $url)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)

                    if !url.isEmpty && !isValidURL(url) {
                        Text("Please enter a valid URL")
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                } header: {
                    Text("Custom Data Set Details")
                }

                Section {
                    Button(action: addDataSet) {
                        Text("Add Data Set")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(name.isEmpty)
                }
            }
            .navigationTitle("Add Data Set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func isValidURL(_ urlString: String) -> Bool {
        if let url = URL(string: urlString) {
            return url.scheme != nil && url.host != nil
        }
        return false
    }

    private func addDataSet() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else { return }

        let urlToUse = trimmedURL.isEmpty ? nil : trimmedURL

        SettingsManager.shared.addCustomDataSet(
            name: trimmedName,
            prompt: "", // Default empty prompt
            url: urlToUse
        )

        // Update our binding
        settings = SettingsManager.shared.load()

        dismiss()
    }
}

#Preview {
    AddDataSetView(settings: .constant(SettingsModel()))
}
