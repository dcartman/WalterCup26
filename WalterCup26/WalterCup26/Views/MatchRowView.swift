import SwiftUI

struct MatchRowView: View {
    let game: Match
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            // Group label
            HStack {
                Text("Home")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading)

                if !game.group.isEmpty {
                    Text("Group \(game.group)")

                }

                Text("Away")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing)
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
            .padding(.top, 4)
            .padding(.bottom, 4)

            // Teams & Score row
            HStack(alignment: .center, spacing: 8) {
                // Home team
                VStack(spacing: 2) {
                    Text(game.homeAbbrev)
                        .font(.title3.weight(.bold))
                        .foregroundColor(.primary)
                    Text(game.homeTeam)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)

                // Score
                VStack(spacing: 2) {
                    Text("\(game.homeScoreDisplay) - \(game.awayScoreDisplay)")
                        .font(.title2.weight(.bold))
                        .foregroundColor(scoreColor)
                        .frame(minWidth: 70)

                    // Status (always centered below score)
                    Text(game.status.text)
                        .font(.subheadline)
                        .foregroundColor(statusTextColor)

                }
                // Away team
                VStack(spacing: 2) {
                    Text(game.awayAbbrev)
                        .font(.title3.weight(.bold))
                        .foregroundColor(.primary)
                    Text(game.awayTeam)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)

            // Stadium
            HStack {
                Spacer()
                Text("\u{1F3DF} \(game.stadiumName)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.bottom, 4)
            .padding(.top, 8)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
        .background(rowBackground)
    }

    // MARK: - Computed Colors

    private var isPreGame: Bool { game.status.text.hasPrefix("\u{1F550}") }
    private var isInProgress: Bool { game.status.text.hasPrefix("\u{1F534}") }
    private var isPostGame: Bool { game.status.text.hasPrefix("\u{2705}") }

    private var scoreColor: Color {
        if isPostGame {
            return colorScheme == .dark ? Color(red: 0x52/255, green: 0xB7/255, blue: 0x88/255) : Color(red: 0x2D/255, green: 0x6A/255, blue: 0x4F/255)
        }
        if isInProgress {
            return colorScheme == .dark ? Color(red: 0xFF/255, green: 0x6B/255, blue: 0x6B/255) : Color(red: 0xE6/255, green: 0x39/255, blue: 0x46/255)
        }
        return colorScheme == .dark ? .white : Color(red: 0x1A/255, green: 0x1A/255, blue: 0x1A/255)
    }

    private var statusTextColor: Color { scoreColor }

    private var rowBackground: Color? {
        if isPostGame {
            return colorScheme == .dark ? Color(red: 0x1A/255, green: 0x3A/255, blue: 0x1A/255) : Color(red: 0xF0/255, green: 0xF7/255, blue: 0xF0/255)
        }
        if isInProgress {
            return colorScheme == .dark ? Color(red: 0x3A/255, green: 0x1A/255, blue: 0x1A/255) : Color(red: 0xFF/255, green: 0xF5/255, blue: 0xF5/255)
        }
        return nil
    }

    private func colorFromHex(_ hex: String) -> Color {
        var hexSanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        hexSanitized = hexSanitized.replacingOccurrences(of: "#", with: "")

        var rgb: UInt64 = 0
        Scanner(string: hexSanitized).scanHexInt64(&rgb)

        let redVal = Double((rgb >> 16) & 0xFF) / 255.0
        let greenVal = Double((rgb >> 8) & 0xFF) / 255.0
        let blueVal = Double(rgb & 0xFF) / 255.0

        return Color(red: redVal, green: greenVal, blue: blueVal)
    }
}

#Preview {
    let game = Match(
        id: 1,
        home: MatchTeam(id: 1, name: "USA", abbreviation: "USA", color: "002868"),
        away: MatchTeam(id: 2, name: "Canada", abbreviation: "CAN", color: "FF0000"),
        homeScore: "2", awayScore: "1",
        status: MatchStatus(text: "✅ FT", color: "#2d6a4f", backgroundColor: "#f0f7f0"),
        venue: MatchVenue(id: 7, name: "MetLife Stadium", city: "East Rutherford", country: "USA"),
        group: "A", kickoffISO: "2026-06-18T16:00Z", kickoffDate: nil,
        userLocalDate: "06/18/2026", userLocalTime: "12:00", userLocalTime12h: "12:00 PM",
        homeScorers: [GoalScorer(playerName: "C. Pulisic", minuteDisplay: "36'", timeValue: 2160)],
        awayScorers: [],
        homeCards: [], awayCards: [], seasonType: 0
    )
    MatchRowView(game: game)
        .padding(.horizontal)
}
