import SwiftUI

// MARK: - Analysis Card Row

/// Renders a single AI analysis entry in the match timeline — phase label + text block.
struct AnalysisCardRow: View {
    let event: UnifiedMatchEvent

    // MARK: - Body

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(phaseEmoji(for: event.analysisPhaseLabel))
                .font(.title3)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                header
                if let desc = event.description {
                    Text(desc)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color.accentColor.opacity(0.04))
    }

    // MARK: - Header Row

    private var header: some View {
        HStack(spacing: 6) {
            if let phase = event.analysisPhaseLabel {
                Text(phase)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.accentColor)
            }
            if let wc = event.wallclockDate {
                Text(wc, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Helpers

    private func phaseEmoji(for phase: String?) -> String {
        switch phase {
        case "Pre-Game":              return "\u{1F3C6}"
        case "Mid 1st Half":          return "\u{23F1}\u{FE0F}"
        case "Half Time":             return "\u{1F550}"
        case "Mid 2nd Half":          return "\u{23F1}\u{FE0F}"
        case "Post-Game":             return "\u{2705}"
        default:                      return "\u{1F916}"
        }
    }
}
