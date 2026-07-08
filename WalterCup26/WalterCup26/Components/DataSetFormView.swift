//
//  DataSetFormView.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Reusable form for adding custom data sets.
struct DataSetFormView: View {
    @Binding var name: String
    @Binding var prompt: String
    @Binding var url: String
    let onAdd: () -> Void
    let addButtonDisabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Add New Data Set")
                .font(.subheadline)
                .foregroundColor(.secondary)

            TextField("Data Set Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()

            TextField("Prompt Text", text: $prompt)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()

            TextField("Data Source URL (optional)", text: $url)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .keyboardType(.URL)

            Button(action: onAdd) {
                Text("Add Data Set")
                    .frame(maxWidth: .infinity)
            }
            .disabled(addButtonDisabled)
            .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var name = ""
        @State private var prompt = ""
        @State private var url = ""

        var body: some View {
            Form {
                DataSetFormView(
                    name: $name,
                    prompt: $prompt,
                    url: $url,
                    onAdd: {},
                    addButtonDisabled: name.isEmpty || prompt.isEmpty
                )
            }
        }
    }

    return PreviewWrapper()
}
