import SwiftUI

// MARK: - Match Timeline Card

/// Collapsible card containing the unified match timeline: events, AI analysis, and chat.
/// `timelineRow`, `typingIndicator` are private implementation details kept here per convention.
struct MatchTimelineCard: View {
    let events: [UnifiedMatchEvent]
    let analysisLoading: Bool
    let chatMessages: [ChatMessage]
    let chatSending: Bool
    let homeAbbrev: String
    let awayAbbrev: String
    let homeColor: String?
    let awayColor: String?

    @State private var isExpanded = true

    // MARK: - Body

    var body: some View {
        if !events.isEmpty || analysisLoading {
            VStack(alignment: .leading, spacing: 0) {
                DisclosureGroup(isExpanded: $isExpanded) {
                    content
                } label: {
                    HStack {
                        Text("Match Timeline").font(.headline.weight(.semibold))
                        if analysisLoading { ProgressView().controlSize(.small) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 5)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 5)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if events.isEmpty && analysisLoading {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Loading timeline...").font(.caption).foregroundColor(.secondary)
            }
            .padding(.vertical, 8).padding(.horizontal, 12)
        } else {
            timelineList
        }
    }

    // MARK: - Timeline List

    private var timelineList: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(events.enumerated()), id: \.offset) { idx, event in
                    VStack(spacing: 0) {
                        timelineRow(for: event)
                        if idx < events.count - 1 { Divider().padding(.leading, 40) }
                    }
                    .id(idx == events.count - 1 ? "last" : nil)
                }
                if chatSending { typingIndicator.id("last") }
            }
            .onChange(of: events.count) { _, _ in
                withAnimation { proxy.scrollTo("last", anchor: .bottom) }
            }
            .onChange(of: chatSending) { _, val in
                if val { withAnimation { proxy.scrollTo("last", anchor: .bottom) } }
            }
            .onAppear {
                if !events.isEmpty {
                    proxy.scrollTo("last", anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Timeline Row (private router)

    @ViewBuilder
    private func timelineRow(for event: UnifiedMatchEvent) -> some View {
        switch event.source {
        case .chatMessage, .chatResponse:
            ChatBubbleRow(event: event)
        case .aiAnalysis:
            AnalysisCardRow(event: event)
        default:
            UnifiedEventRow(
                event: event,
                homeAbbrev: homeAbbrev,
                awayAbbrev: awayAbbrev,
                homeColor:  homeColor,
                awayColor:  awayColor
            )
        }
    }

    // MARK: - Typing Indicator

    private var typingIndicator: some View {
        HStack {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(Color.blue).frame(width: 6, height: 6)
                }
            }
            .padding(10)
            .background(Color(.systemGray5))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            Spacer(minLength: 60)
        }
        .padding(.horizontal, 12).padding(.top, 4)
    }
}
