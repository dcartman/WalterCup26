//
//  DataSetsView.swift
//  WalterCup26
//
//  Created by Daniel on 6/20/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// View for managing which data sets are enabled for AI context.
struct DataSetsView: View {
    @Binding var settings: SettingsModel
    @State private var showingAddDataSet = false
    @Environment(\.dismiss) private var dismiss

    // Built-in data sets with descriptions
    private let builtInDataSets: [(id: String, name: String, description: String)] = [
        ("stats", "Match Statistics", "Possession, shots, passes, etc."),
        ("history", "Historical Context", "Previous World Cup meetings and results"),
        ("schedule", "Recent Form", "Last 3-5 match results for each team"),
        ("roster", "Squad Information", "Key players, injuries, suspensions"),
        ("rankings", "FIFA Rankings", "Current team rankings and points")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Built-in Data Sets") {
                    ForEach(builtInDataSets, id: \.id) { dataSet in
                        Toggle(isOn: Binding(
                            get: { settings.enabledDataSets.contains(dataSet.id) },
                            set: { isOn in
                                if isOn {
                                    settings.enabledDataSets.insert(dataSet.id)
                                } else {
                                    settings.enabledDataSets.remove(dataSet.id)
                                }
                                SettingsManager.shared.update(settings)
                            }
                        )) {
                            VStack(alignment: .leading) {
                                Text(dataSet.name)
                                    .font(.headline)
                                Text(dataSet.description)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Custom Data Sets") {
                    if settings.customDataSets.isEmpty {
                        Text("No custom data sets added")
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(settings.customDataSets) { dataSet in
                            VStack(alignment: .leading) {
                                HStack {
                                    Text(dataSet.name)
                                        .font(.headline)
                                    Spacer()
                                    Button(action: {
                                        deleteCustomDataSet(dataSet)
                                    }) {
                                        Image(systemName: "trash")
                                            .foregroundColor(.red)
                                    }
                                }
                                if let url = dataSet.url {
                                    Text(url)
                                        .font(.caption)
                                        .foregroundColor(.blue)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 8)
                        }
                    }

                    Button(action: {
                        showingAddDataSet = true
                    }) {
                        Label("Add Custom Data Set", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("Data Sets")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingAddDataSet) {
                AddDataSetView(settings: $settings)
            }
        }
    }

    private func deleteCustomDataSet(_ dataSet: CustomDataSet) {
        settings.customDataSets.removeAll { $0.id == dataSet.id }
        SettingsManager.shared.update(settings)
    }
}

#Preview {
    DataSetsView(settings: .constant(SettingsModel()))
}
