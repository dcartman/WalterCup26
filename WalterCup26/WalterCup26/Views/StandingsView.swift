import SwiftUI

// MARK: - Standings View
// Phase 2: now consumes domain [StandingsGroup] instead of [ESPNStandingsGroup].

struct StandingsView: View {
    let groups: [StandingsGroup]
    let advancementStatus: [Int: AdvancementStatus]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(groups) { group in groupSection(group) }
            }
            .padding(.vertical, 8)
        }
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Group Section

    @ViewBuilder
    private func groupSection(_ group: StandingsGroup) -> some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(group.name).font(.headline.weight(.bold)).foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Color(.secondarySystemGroupedBackground))

            // Column headers
            HStack(spacing: 0) {
                Text("#").frame(width: 24, alignment: .center)
                Text("Team").frame(maxWidth: .infinity, alignment: .leading)
                Text("GP").frame(width: 28, alignment: .center)
                Text("W").frame(width: 24, alignment: .center)
                Text("D").frame(width: 24, alignment: .center)
                Text("L").frame(width: 24, alignment: .center)
                Text("GD").frame(width: 32, alignment: .trailing)
                Text("Pts").frame(width: 32, alignment: .trailing).foregroundColor(.blue)
            }
            .font(.caption2.weight(.semibold)).foregroundColor(.secondary)
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(Color(.tertiarySystemGroupedBackground))

            // Entries sorted by points desc, then GD desc
            let sorted = group.entries.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goalDiff != rhs.goalDiff { return lhs.goalDiff > rhs.goalDiff }
                return false
            }
            ForEach(Array(sorted.enumerated()), id: \.offset) { idx, entry in
                teamRow(entry, index: idx + 1)
                if idx < sorted.count - 1 { Divider().padding(.leading, 36) }
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 12)
    }

    // MARK: - Team Row

    @ViewBuilder
    private func teamRow(_ entry: StandingsEntry, index: Int) -> some View {
        let gdStr = entry.goalDiff > 0 ? "+\(entry.goalDiff)" : "\(entry.goalDiff)"
        HStack(spacing: 0) {
            Text("\(index)").font(.caption.weight(.medium)).foregroundColor(.secondary)
                .frame(width: 24, alignment: .center)
            Text(entry.team.name).font(.subheadline.weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(entry.played)").frame(width: 28, alignment: .center)
            Text("\(entry.wins)").frame(width: 24, alignment: .center)
            Text("\(entry.draws)").frame(width: 24, alignment: .center)
            Text("\(entry.losses)").frame(width: 24, alignment: .center)
            Text(gdStr).font(.caption.weight(.medium))
                .foregroundColor(entry.goalDiff >= 0 ? .secondary : .red)
                .frame(width: 32, alignment: .trailing)
            Text("\(entry.points)").font(.subheadline.weight(.bold))
                .frame(width: 32, alignment: .trailing)
                .padding(.vertical, 2).padding(.horizontal, 4)
                .background(RoundedRectangle(cornerRadius: 4)
                    .fill(advancementColor(for: entry.teamId).opacity(0.3)))
        }
        .font(.subheadline).padding(.horizontal, 12).padding(.vertical, 6)
    }

    // MARK: - Advancement Color

    private func advancementColor(for teamId: Int) -> Color {
        switch advancementStatus[teamId] {
        case .advancing:  return .green
        case .tiedLast:   return .yellow
        case .eliminated: return .red
        case nil:         return .clear
        }
    }
}

// MARK: - Hex Color Helper

extension Color {
    init?(hex: String) {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard h.count == 6, let rgb = UInt64(h, radix: 16) else { return nil }
        self.init(red: Double((rgb >> 16) & 0xFF) / 255.0,
                  green: Double((rgb >> 8) & 0xFF) / 255.0,
                  blue: Double(rgb & 0xFF) / 255.0)
    }
}

// MARK: - Preview Helpers

private extension StandingsEntry {
    init(id: Int, name: String, abbrev: String,
         gp: Int, w: Int, d: Int, l: Int, gf: Int, ga: Int) {
        self.init(
            teamId: id,
            team: StandingsTeam(id: id, name: name, abbreviation: abbrev),
            played: gp, wins: w, draws: d, losses: l,
            goalsFor: gf, goalsAgainst: ga,
            goalDiff: gf - ga,
            points: w * 3 + d
        )
    }
}

#Preview("Group Stage — mixed states") {
    // Three groups with realistic 2026 standings data.
    // Group A — complete (4 teams, clear advancement)
    let groupA = StandingsGroup(id: "A", name: "Group A", entries: [
        StandingsEntry(id: 1,  name: "USA",           abbrev: "USA", gp: 3, w: 2, d: 1, l: 0, gf: 5, ga: 2),
        StandingsEntry(id: 2,  name: "Mexico",        abbrev: "MEX", gp: 3, w: 1, d: 1, l: 1, gf: 3, ga: 3),
        StandingsEntry(id: 3,  name: "Canada",        abbrev: "CAN", gp: 3, w: 1, d: 1, l: 1, gf: 2, ga: 2),
        StandingsEntry(id: 4,  name: "Uzbekistan",    abbrev: "UZB", gp: 3, w: 0, d: 1, l: 2, gf: 1, ga: 4),
    ])

    // Group B — in progress (points tied, yellow danger zone)
    let groupB = StandingsGroup(id: "B", name: "Group B", entries: [
        StandingsEntry(id: 5,  name: "Brazil",        abbrev: "BRA", gp: 2, w: 2, d: 0, l: 0, gf: 4, ga: 1),
        StandingsEntry(id: 6,  name: "Argentina",     abbrev: "ARG", gp: 2, w: 1, d: 0, l: 1, gf: 2, ga: 2),
        StandingsEntry(id: 7,  name: "Saudi Arabia",  abbrev: "KSA", gp: 2, w: 1, d: 0, l: 1, gf: 2, ga: 3),
        StandingsEntry(id: 8,  name: "DR Congo",      abbrev: "COD", gp: 2, w: 0, d: 0, l: 2, gf: 0, ga: 2),
    ])

    // Group C — early stage (1 match played, all uncertain)
    let groupC = StandingsGroup(id: "C", name: "Group C", entries: [
        StandingsEntry(id: 9,  name: "England",       abbrev: "ENG", gp: 1, w: 1, d: 0, l: 0, gf: 2, ga: 0),
        StandingsEntry(id: 10, name: "France",        abbrev: "FRA", gp: 1, w: 1, d: 0, l: 0, gf: 1, ga: 0),
        StandingsEntry(id: 11, name: "Senegal",       abbrev: "SEN", gp: 1, w: 0, d: 0, l: 1, gf: 0, ga: 1),
        StandingsEntry(id: 12, name: "New Zealand",   abbrev: "NZL", gp: 1, w: 0, d: 0, l: 1, gf: 0, ga: 2),
    ])

    // Advancement status reflecting the three scenarios above
    let status: [Int: AdvancementStatus] = [
        // Group A — decided
        1: .advancing,  // USA — top
        2: .advancing,  // Mexico — 2nd
        3: .tiedLast,   // Canada — eliminated but same pts as MEX
        4: .eliminated, // Uzbekistan
        // Group B — in progress
        5: .advancing,  // Brazil — top, clinched
        6: .tiedLast,   // Argentina — 2nd on pts, goal diff tiebreak
        7: .tiedLast,   // Saudi Arabia — tied 2nd/3rd
        8: .eliminated, // DR Congo
        // Group C — too early, no status assigned
    ]

    ScrollView {
        StandingsView(groups: [groupA, groupB, groupC], advancementStatus: status)
    }
    .background(Color(.systemGroupedBackground))
}
