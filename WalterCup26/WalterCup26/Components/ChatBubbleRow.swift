import SwiftUI

// MARK: - Chat Bubble Row

/// Renders a single chat message as a bubble — user on the right, AI on the left.
/// AI messages start collapsed (6 lines); tap bubble or "Show more" to expand fully.
/// User messages always show full text (they're short).
struct ChatBubbleRow: View {
    let event: UnifiedMatchEvent

    @State private var isExpanded = false
    @State private var showThinking = false

    private var isUser: Bool { event.source == .chatMessage }

    /// Parsed thinking and response from the AI text.
    private var parsed: (thinking: String?, response: String) {
        AnalysisTextParser.parse(event.description ?? "")
    }

    // MARK: - Body

    var body: some View {
        HStack(alignment: .bottom) {
            if isUser { Spacer(minLength: 60) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                bubbleContent
                timestampLabel
            }
            if !isUser { Spacer(minLength: 60) }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 12)
    }

    // MARK: - Bubble

    @ViewBuilder
    private var bubbleContent: some View {
        if let text = event.description {
            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                // Thinking block (AI messages only)
                if !isUser, let think = parsed.thinking {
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

                // Response text
                Text(parsed.response.isEmpty ? text : parsed.response)
                    .font(.subheadline)
                    .foregroundColor(isUser ? .white : .primary)
                    .lineLimit(isUser ? nil : (isExpanded ? nil : 6))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(isUser ? Color.blue : Color(.systemGray5))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .onTapGesture {
                        guard !isUser else { return }
                        withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
                    }

                if !isUser {
                    expandToggle
                }
            }
        }
    }

    private var expandToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
        } label: {
            HStack(spacing: 3) {
                Text(isExpanded ? "Show less" : "Show more")
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
    }

    // MARK: - Timestamp

    @ViewBuilder
    private var timestampLabel: some View {
        if let wc = event.wallclockDate {
            Text(wc, style: .time)
                .font(.caption2)
                .foregroundColor(.secondary)
                .padding(.horizontal, 4)
        }
    }
}
