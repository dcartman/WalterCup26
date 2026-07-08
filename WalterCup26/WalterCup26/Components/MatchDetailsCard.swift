import SwiftUI

// MARK: - Match Details Card

/// Compact info card: AI pick badge, group, date/time, stadium.
struct MatchDetailsCard: View {
    let game: EnrichedGame
    /// Pre-computed by MatchDetailView from phase state + scores.
    let pickBadge: (text: String, color: Color)?
    
    @State private var isExpanded = false

    var body: some View {
        VStack(spacing: 10) {
            DisclosureGroup(isExpanded: $isExpanded) {
                if let pick = pickBadge {
                    pickRow(pick)
                }
                if !game.group.isEmpty {
                    LabeledDetailRow(icon: "\u{1F3C6}", label: "Group",   value: game.group)
                }
                if let time = game.userLocalTime12h, let date = game.userLocalDate {
                    LabeledDetailRow(icon: "\u{1F4C5}", label: "Date",    value: "\(date) \(time)")
                }
                LabeledDetailRow(icon: "\u{1F3DF}", label: "Stadium", value: game.stadiumName)
            } label: {
                Text("Match Details").font(.headline.weight(.semibold))
            }
        }
        .padding(.vertical, 5)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 5)
    }

    private func pickRow(_ pick: (text: String, color: Color)) -> some View {
        HStack(spacing: 10) {
            Text("\u{1F3C6}").font(.title3).frame(width: 28)
            Text(pick.text)
                .font(.subheadline.weight(.medium))
                .foregroundColor(pick.color)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
