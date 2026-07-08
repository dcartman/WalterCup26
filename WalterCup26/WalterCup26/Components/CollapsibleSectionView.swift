//
//  CollapsibleSectionView.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Reusable section header with consistent styling.
struct CollapsibleSectionView: View {
    let title: String
    let footer: String?

    var body: some View {
        Section {
            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)

            // Content will be provided by parent
        } footer: {
            if let footer = footer {
                Text(footer)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

#Preview {
    CollapsibleSectionView(
        title: "AI PROMPT CUSTOMIZATION",
        footer: "Customize the text prompts used for analysis."
    )
}
