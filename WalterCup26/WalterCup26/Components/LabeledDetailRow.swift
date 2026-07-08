import SwiftUI

// MARK: - Labeled Detail Row

/// Generic icon + label + value row used in detail cards throughout the app.
struct LabeledDetailRow: View {
    let icon: String
    let label: String
    let value: String
    var labelWidth: CGFloat = 60

    var body: some View {
        HStack(spacing: 10) {
            Text(icon)
                .font(.title3)
                .frame(width: 28)
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: labelWidth, alignment: .leading)
            Text(value)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
