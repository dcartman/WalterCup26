//
//  ToggleSectionView.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Reusable view for a section with toggles.
struct ToggleSectionView: View {
    let title: String
    let footer: String
    let toggles: [(label: String, key: String, isOn: Binding<Bool>)]

    var body: some View {
        Section {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)

            ForEach(toggles, id: \.key) { toggle in
                Toggle(toggle.label, isOn: toggle.isOn)
                    .toggleStyle(.switch)
            }
        } footer: {
            Text(footer)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var statsEnabled = true
        @State private var historyEnabled = false

        var body: some View {
            Form {
                ToggleSectionView(
                    title: "DATA SET TOGGLES",
                    footer: "Enable data sources to include in AI analysis.",
                    toggles: [
                        ("Match Statistics", "stats", $statsEnabled),
                        ("Historical Context", "history", $historyEnabled)
                    ]
                )
            }
        }
    }

    return PreviewWrapper()
}
