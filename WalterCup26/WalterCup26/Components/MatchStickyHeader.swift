import SwiftUI

// MARK: - Scroll Offset Preference Key

struct ScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Match Sticky Header

/// Collapsible match header that transitions from large score display to compact pill as user scrolls.
struct MatchStickyHeader: View {
    let match: Match
    let game: EnrichedGame
    let viewModel: WorldCupViewModel
    let scrollOffset: CGFloat

    // MARK: - Layout Metrics

    static let largeHeight: CGFloat  = 160
    static let compactHeight: CGFloat = 48

    /// Height for a given scroll offset — call from parent to size the placeholder spacer.
    static func headerHeight(for offset: CGFloat) -> CGFloat {
        let delta = largeHeight - compactHeight
        guard delta > 0 else { return largeHeight }
        return largeHeight - delta * min(offset / delta, 1)
    }

    private var progress: CGFloat {
        let delta = Self.largeHeight - Self.compactHeight
        guard delta > 0 else { return 0 }
        return min(scrollOffset / delta, 1)
    }

    private var currentHeight: CGFloat { Self.headerHeight(for: scrollOffset) }

    // MARK: - Colors (derived from status text)

    private var statusColor: Color {
        if game.status.text.contains("\u{2705}") {
            return Color(red: 0x2D/255, green: 0x6A/255, blue: 0x4F/255)
        }
        if game.status.text.contains("\u{1F534}") {
            return Color(red: 0xE6/255, green: 0x39/255, blue: 0x46/255)
        }
        return .primary
    }

    private var statusBackground: Color {
        if game.status.text.contains("\u{2705}") {
            return Color(red: 0xF0/255, green: 0xF7/255, blue: 0xF0/255)
        }
        if game.status.text.contains("\u{1F534}") {
            return Color(red: 0xFF/255, green: 0xF5/255, blue: 0xF5/255)
        }
        return Color(.tertiarySystemGroupedBackground)
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if progress < 0.5 {
                largeState
            } else {
                compactState
            }
        }
        .frame(height: currentHeight)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
        .clipped()
        .animation(.interactiveSpring(response: 0.3), value: scrollOffset)
    }

    // MARK: - Large State (score + team names)

    private var largeState: some View {
        VStack(spacing: 6) {
            Spacer()
            Text(game.status.text)
                .font(.title3.weight(.semibold))
                .foregroundColor(statusColor)
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
                .background(statusBackground)
                .clipShape(Capsule())

            HStack(spacing: 16) {
                NavigationLink(destination: TeamView(team: match.home, viewModel: viewModel)) {
                    teamLabel(abbrev: match.homeAbbrev, name: match.homeTeam)
                }
                .buttonStyle(.plain).frame(maxWidth: .infinity)

                Text("\(game.homeScoreDisplay) - \(game.awayScoreDisplay)")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(statusColor)
                    .frame(width: 120)

                NavigationLink(destination: TeamView(team: match.away, viewModel: viewModel)) {
                    teamLabel(abbrev: match.awayAbbrev, name: match.awayTeam)
                }
                .buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            Spacer()
        }
    }

    private func teamLabel(abbrev: String, name: String) -> some View {
        VStack(spacing: 2) {
            Text(abbrev).font(.title.weight(.bold)).foregroundColor(.primary)
            Text(name)
                .font(.footnote.weight(.medium)).foregroundColor(.secondary)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
        }
    }

    // MARK: - Compact State (inline pill)

    private var compactState: some View {
        HStack(spacing: 10) {
            Circle().fill(statusColor).frame(width: 8, height: 8)
            Text(game.status.text)
                .font(.caption.weight(.semibold))
                .foregroundColor(statusColor)
            Spacer()
            Text(game.homeAbbrev).font(.headline.weight(.bold))
            Text("\(game.homeScoreDisplay) - \(game.awayScoreDisplay)")
                .font(.title3.weight(.bold))
                .foregroundColor(statusColor)
            Text(game.awayAbbrev).font(.headline.weight(.bold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}
