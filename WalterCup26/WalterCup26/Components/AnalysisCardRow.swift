import SwiftUI

// MARK: - Analysis Card Row

/// Renders a single AI analysis entry in the match timeline — phase label + text block.
/// If the response contains a `<think>...</think>` block (MiniCPM5 reasoning model),
/// it's shown in a collapsible section.
struct AnalysisCardRow: View {
    let event: UnifiedMatchEvent
    @State private var showThinking = false

    /// Parsed thinking and response from the AI text.
    private var parsed: (thinking: String?, response: String) {
        AnalysisTextParser.parse(event.description ?? "")
    }

    // MARK: - Body

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(phaseEmoji(for: event.analysisPhaseLabel))
                .font(.title3)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                header
                if let think = parsed.thinking {
                    DisclosureGroup(
                        isExpanded: $showThinking,
                        content: {
                            Text(think)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(8)
                                .background(Color(.systemGray6))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        },
                        label: {
                            HStack(spacing: 4) {
                                Image(systemName: "brain")
                                    .font(.caption)
                                Text("Thinking")
                                    .font(.caption.weight(.medium))
                            }
                            .foregroundColor(.secondary)
                        }
                    )
                    .padding(.vertical, 2)
                }
                if !parsed.response.isEmpty {
                    Text(parsed.response)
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
