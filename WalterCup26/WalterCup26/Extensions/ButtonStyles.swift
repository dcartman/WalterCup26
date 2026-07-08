//
//  ButtonStyles.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import SwiftUI

/// Standard button styles for consistent UI.
extension View {
    /// Primary action button style
    func primaryButtonStyle() -> some View {
        self
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
    }

    /// Secondary action button style
    func secondaryButtonStyle() -> some View {
        self
            .buttonStyle(.bordered)
            .controlSize(.regular)
    }

    /// Destructive action button style
    func destructiveButtonStyle() -> some View {
        self
            .buttonStyle(.bordered)
            .controlSize(.regular)
            .foregroundColor(.red)
    }
}

#Preview {
    VStack {
        Button("Primary") { }
            .primaryButtonStyle()

        Button("Secondary") { }
            .secondaryButtonStyle()

        Button("Destructive") { }
            .destructiveButtonStyle()
    }
    .padding()
}
