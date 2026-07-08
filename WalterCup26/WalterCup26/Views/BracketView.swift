import SwiftUI

// MARK: - Bracket View

struct BracketView: View {
    let rounds: [BracketRound]
    let viewModel: WorldCupViewModel
    @State private var selectedGameId: String?

    var body: some View {
        // Show rounds from R32 (early) to Final (late) — rounds come sorted final-first,
        // so reverse for chronological top-to-bottom scroll.
        let displayRounds = rounds.reversed()
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(Array(displayRounds.enumerated()), id: \.element.id) { idx, round in
                    BracketRoundSection(
                        round: round,
                        isLast: idx == displayRounds.count - 1,
                        viewModel: viewModel,
                        selectedGameId: $selectedGameId
                    )
                }
            }
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Bracket Round Section

struct BracketRoundSection: View {
    let round: BracketRound
    let isLast: Bool
    let viewModel: WorldCupViewModel
    @Binding var selectedGameId: String?

    var body: some View {
        VStack(spacing: 0) {
            // Round header
            HStack {
                Text(round.name.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundColor(.secondary)
                    .tracking(1.2)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 6)

            // Matches
            VStack(spacing: 8) {
                ForEach(Array(round.matches.enumerated()), id: \.element.id) { idx, match in
                    NavigationLink(
                        destination: {
                            MatchDetailView(game: match.match, viewModel: viewModel)
                        },
                        label: {
                            BracketMatchRow(match: match, advancementStatus: viewModel.advancementStatus, teamGroupFinish: viewModel.teamGroupFinish)
                        }
                    )
                    .buttonStyle(.plain)

                    // Connector to next round (between pairs)
                    if !isLast && idx % 2 == 1 && idx + 1 < round.matches.count {
                        connectorLine
                    }
                }
            }
            .padding(.horizontal, 12)

            // Vertical connector from this round to next
            if !isLast && !round.matches.isEmpty {
                roundConnector(matchCount: round.matches.count)
            }
        }
    }

    /// Thin vertical connector line after each round (except last).
    private func roundConnector(matchCount: Int) -> some View {
        VStack(spacing: 0) {
            // Horizontal merge line
            if matchCount >= 2 {
                HStack(spacing: 0) {
                    // Left half
                    Rectangle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(height: 2)
                        .frame(maxWidth: .infinity)
                        .padding(.leading, 40)
                    // Center gap
                    Spacer()
                        .frame(width: 80)
                    // Right half
                    Rectangle()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(height: 2)
                        .frame(maxWidth: .infinity)
                        .padding(.trailing, 40)
                }
                .frame(height: 2)
            }

            // Vertical line down
            Rectangle()
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 2)
                .frame(height: 12)
        }
    }



    /// Visual connector between two sibling matches that converge into the next round.
    private var connectorLine: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.2))
            .frame(width: 2, height: 8)
    }
}

// MARK: - Bracket Match Row

struct BracketMatchRow: View {
    let match: BracketMatch
    let advancementStatus: [Int: AdvancementStatus]
    let teamGroupFinish: [Int: String]

    var body: some View {
        VStack(spacing: 0) {
            // Top team
            teamRow(
                entry: match.topTeam,
                isTop: true
            )

            Divider()
                .padding(.leading, 12)

            // Bottom team
            teamRow(
                entry: match.bottomTeam,
                isTop: false
            )
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(matchBorderColor, lineWidth: 1)
        )
    }

    /// Border color: gold if completed match, subtle if scheduled.
    private var matchBorderColor: Color {
        let st = match.match.statusState
        if st == "post" { return .yellow.opacity(0.6) }
        if st == "in" { return .green.opacity(0.5) }
        return Color(.separator).opacity(0.3)
    }

    @ViewBuilder
    private func teamRow(entry: BracketTeamEntry, isTop: Bool) -> some View {
        HStack(spacing: 10) {
            // Team label (abbreviation or formatted placeholder)
            Text(entry.displayName)
                .font(.subheadline.weight(entry.isWinner ? .bold : .medium))
                .foregroundColor(teamTextColor(for: entry))
                .lineLimit(1)
                .frame(minWidth: 48, alignment: .leading)

            // Group stage finish
            if let teamId = Int(entry.id), let finish = teamGroupFinish[teamId] {
                Text(finish)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(teamTextColor(for: entry).opacity(0.5))
                    .lineLimit(1)
                    .frame(minWidth: 32, alignment: .leading)
            }
            
            Spacer()
            
            // Match score
            if let score = entry.score {
                Text(score)
                    .font(.subheadline.weight(entry.isWinner ? .bold : .regular))
                    .foregroundColor(entry.isWinner ? .primary : .secondary)
                    .frame(width: 28, alignment: .center)
            } else {
                Text("–")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(width: 28, alignment: .center)
            }

            // Placeholder hint showing full description
            if entry.isPlaceholder && !entry.isWinner {
                Text(entry.displayName)
                    .font(.caption2)
                    .foregroundColor(.secondary.opacity(0.5))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(teamBgColor(for: entry))
    }

    private func teamTextColor(for entry: BracketTeamEntry) -> Color {
        if entry.isPlaceholder && !entry.isWinner { return .secondary.opacity(0.5) }
        if entry.isWinner { return .primary }
        // Color by advancement status from standings
        if let teamId = Int(entry.id), let adv = advancementStatus[teamId] {
            switch adv {
            case .advancing: return .green
            case .tiedLast: return .yellow
            case .eliminated: return .red
            }
        }
        return .primary
    }

    private func teamBgColor(for entry: BracketTeamEntry) -> Color {
        if entry.isWinner {
            return Color.green.opacity(0.06)
        }
        return .clear
    }
}

// MARK: - Preview

// swiftlint:disable line_length
#Preview {
    let json = """
    {"id":"1","date":"2026-06-28T19:00Z","name":"Canada at South Africa","shortName":"CAN @ RSA","season":{"year":2026,"type":13801,"slug":"round-of-32"},"competitions":[{"id":"1","date":"2026-06-28T19:00Z","status":{"type":{"id":"1","name":"STATUS_SCHEDULED","state":"pre","completed":false,"description":"Scheduled","detail":"Scheduled","shortDetail":"Scheduled"}},"venue":{"id":"7","fullName":"MetLife Stadium","address":{"city":"East Rutherford","country":"USA"}},"competitors":[{"id":"1","homeAway":"home","winner":false,"score":"","team":{"id":"1","abbreviation":"CAN","displayName":"Canada","name":"Canada","location":"Canada"}},{"id":"2","homeAway":"away","winner":false,"score":"","team":{"id":"2","abbreviation":"RSA","displayName":"South Africa","name":"South Africa","location":"South Africa"}}]}]}
    """
// swiftlint:enable line_length
    let data = json.data(using: .utf8) ?? Data()
    let previewMatch = Match(
        id: 1,
        home: MatchTeam(id: 1, name: "Canada", abbreviation: "CAN", color: nil),
        away: MatchTeam(id: 2, name: "South Africa", abbreviation: "RSA", color: nil),
        homeScore: "", awayScore: "",
        status: MatchStatus(text: "\u{1F550} 19:00", color: "#1a1a1a", backgroundColor: nil),
        venue: MatchVenue(id: 7, name: "MetLife Stadium", city: "East Rutherford", country: "USA"),
        group: "", kickoffISO: "2026-06-28T19:00Z", kickoffDate: nil,
        userLocalDate: nil, userLocalTime: nil, userLocalTime12h: nil,
        homeScorers: [], awayScorers: [], homeCards: [], awayCards: [], seasonType: 13801
    )
    if true {
        let match = BracketMatch(
            id: "1",
            roundType: 13801,
            roundIndex: 0,
            match: previewMatch,
            topTeam: BracketTeamEntry(id: "1", abbreviation: "CAN", displayName: "Canada", score: nil, isWinner: false, isPlaceholder: false),
            bottomTeam: BracketTeamEntry(id: "2", abbreviation: "RSA", displayName: "South Africa", score: nil, isWinner: false, isPlaceholder: false)
        )
        let round = BracketRound(id: 13801, name: "Round of 32", slug: "round-of-32", order: 5, matches: [match])
        NavigationStack {
            BracketView(rounds: [round], viewModel: WorldCupViewModel())
        }
    } else {
        Text("Preview error")
    }
}
