//
//  PromptEditorView.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Reusable view for editing prompt text with character count and reset functionality.
struct PromptEditorView: View {
    @Binding var text: String
    let defaultText: String
    let title: String
    let onReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.bottom, 4)

            // Text Editor
            TextEditor(text: $text)
                .font(.body)
                .frame(height: 120)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                )

            // Character count and reset
            HStack {
                Spacer()
                Text("Characters: \(text.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: onReset) {
                    Text("Reset")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var text = "Sample prompt text"

        var body: some View {
            PromptEditorView(
                text: $text,
                defaultText: "Default text",
                title: "Pre-Game Analysis Prompt",
                onReset: { text = "Default text" }
            )
            .padding()
        }
    }

    return PreviewWrapper()
}
