import SwiftUI
import SwiftData

// MARK: - TeamView

struct TeamView: View {
    let team: MatchTeam
    let viewModel: WorldCupViewModel
    @Environment(\.modelContext) private var modelContext

    @State private var roster: [RosterAthlete] = []
    @State private var recentForm: [FormMatch] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    // MARK: - Computed

    private var teamGroup: StandingsGroup? {
        viewModel.standings.first { $0.entries.contains { $0.teamId == team.id } }
    }

    private var teamColor: Color {
        guard let hex = team.color, !hex.isEmpty else { return .blue }
        return Color(hex: hex) ?? .blue
    }

    private var rosterByPosition: [(pos: String, athletes: [RosterAthlete])] {
        let order = ["G", "D", "M", "F"]
        let grouped = Dictionary(grouping: roster) {
            $0.position?.abbreviation?.prefix(1).uppercased() ?? "?"
        }
        var result: [(pos: String, athletes: [RosterAthlete])] = []
        for pos in order {
            if let players = grouped[String(pos)], !players.isEmpty {
                let posLabel: String
                switch pos {
                case "G": posLabel = "Goalkeepers"
                case "D": posLabel = "Defenders"
                case "M": posLabel = "Midfielders"
                case "F": posLabel = "Forwards"
                default:  posLabel = pos
                }
                result.append((posLabel, players.sorted { ($0.jersey ?? "99") < ($1.jersey ?? "99") }))
            }
        }
        // Catch any uncategorised players
        let categorised = Set(order)
        let others = roster.filter { !categorised.contains($0.position?.abbreviation?.prefix(1).uppercased() ?? "") }
        if !others.isEmpty { result.append(("Other", others)) }
        return result
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                teamHeaderCard
                if let group = teamGroup { groupStandingCard(group) }
                if !recentForm.isEmpty { recentFormCard }
                if !roster.isEmpty { rosterCard }
                if let err = errorMessage {
                    Text(err).foregroundColor(.secondary).font(.caption).padding()
                }
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(team.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadData() }
    }

    // MARK: - Header Card

    private var teamHeaderCard: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 6)
                .fill(teamColor)
                .frame(width: 8, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                Text(team.name)
                    .font(.title2.weight(.bold))
                Text(team.abbreviation)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if isLoading {
                ProgressView().controlSize(.small)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - Group Standing Card

    @ViewBuilder
    private func groupStandingCard(_ group: StandingsGroup) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Group \(group.name.replacingOccurrences(of: "Group ", with: ""))")

            // Column headers
            HStack(spacing: 0) {
                Text("").frame(width: 24)
                Text("Team").frame(maxWidth: .infinity, alignment: .leading)
                Text("GP").frame(width: 28, alignment: .center)
                Text("W").frame(width: 24, alignment: .center)
                Text("D").frame(width: 24, alignment: .center)
                Text("L").frame(width: 24, alignment: .center)
                Text("GD").frame(width: 32, alignment: .trailing)
                Text("Pts").frame(width: 32, alignment: .trailing).foregroundColor(.blue)
            }
            .font(.caption2.weight(.semibold))
            .foregroundColor(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Color(.tertiarySystemGroupedBackground))

            let sorted = group.entries.sorted {
                if $0.points != $1.points { return $0.points > $1.points }
                return $0.goalDiff > $1.goalDiff
            }
            ForEach(Array(sorted.enumerated()), id: \.offset) { idx, entry in
                let isHighlighted = entry.teamId == team.id
                HStack(spacing: 0) {
                    Text("\(idx + 1)").font(.caption.weight(.medium)).foregroundColor(.secondary)
                        .frame(width: 24, alignment: .center)
                    Text(entry.team.name).font(.subheadline.weight(isHighlighted ? .bold : .regular))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(entry.played)").frame(width: 28, alignment: .center)
                    Text("\(entry.wins)").frame(width: 24, alignment: .center)
                    Text("\(entry.draws)").frame(width: 24, alignment: .center)
                    Text("\(entry.losses)").frame(width: 24, alignment: .center)
                    let gdStr = entry.goalDiff > 0 ? "+\(entry.goalDiff)" : "\(entry.goalDiff)"
                    Text(gdStr).font(.caption.weight(.medium))
                        .foregroundColor(entry.goalDiff >= 0 ? .secondary : .red)
                        .frame(width: 32, alignment: .trailing)
                    Text("\(entry.points)").font(.subheadline.weight(.bold))
                        .frame(width: 32, alignment: .trailing)
                        .padding(.vertical, 2).padding(.horizontal, 4)
                        .background(isHighlighted ? teamColor.opacity(0.2) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .font(.subheadline)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(isHighlighted ? teamColor.opacity(0.07) : Color.clear)

                if idx < sorted.count - 1 {
                    Divider().padding(.leading, 36)
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    // MARK: - Recent Form Card

    private var recentFormCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Recent Results")
            ForEach(Array(recentForm.prefix(8).enumerated()), id: \.offset) { idx, match in
                HStack(spacing: 12) {
                    let result = match.isDraw ? "D" : (match.won ? "W" : "L")
                    let resultColor: Color = match.isDraw ? .orange : (match.won ? .green : .red)
                    Text(result)
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: 24, height: 24)
                        .background(resultColor)
                        .clipShape(Circle())
                    Text(match.isHome ? "vs" : "@").font(.caption).foregroundColor(.secondary).frame(width: 16)
                    Text(match.opponent).font(.subheadline).lineLimit(1)
                    Spacer()
                    Text(formatDate(match.date)).font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                if idx < min(7, recentForm.count - 1) { Divider().padding(.leading, 52) }
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    // MARK: - Roster Card

    private var rosterCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Roster")
            ForEach(Array(rosterByPosition.enumerated()), id: \.offset) { _, group in
                Text(group.pos)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemGroupedBackground))

                ForEach(Array(group.athletes.enumerated()), id: \.element.id) { idx, athlete in
                    NavigationLink(destination: AthleteView(athlete: athlete, teamColor: team.color)) {
                        athleteRow(athlete)
                    }
                    .buttonStyle(.plain)
                    if idx < group.athletes.count - 1 { Divider().padding(.leading, 52) }
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func athleteRow(_ athlete: RosterAthlete) -> some View {
        HStack(spacing: 12) {
            // Jersey number
            Text(athlete.jersey ?? "—")
                .font(.caption.weight(.bold))
                .foregroundColor(teamColor)
                .frame(width: 28, alignment: .center)

            // Headshot
            AsyncImage(url: URL(string: athlete.headshot?.href ?? "")) { phase in
                if let img = phase.image {
                    img.resizable().scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle").foregroundColor(.secondary)
                        .font(.title2)
                }
            }
            .frame(width: 36, height: 36)
            .clipShape(Circle())
            .overlay(Circle().stroke(teamColor.opacity(0.3), lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                Text(athlete.shortName).font(.subheadline.weight(.medium))
                Text(athlete.position?.displayName ?? "").font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
            .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private func formatDate(_ isoString: String) -> String {
        guard let date = parseISODate(isoString) else { return "" }
        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d"
        return fmt.string(from: date)
    }

    // MARK: - Data Loading

    private func loadData() async {
        isLoading = true
        let rosterRepo = RosterRepository()
        let schedSvc = ESPNScheduleService()
        do {
            async let rosterFetch = rosterRepo.getRoster(teamId: team.id, context: modelContext)
            async let formFetch = schedSvc.fetchSchedule(teamId: team.id)
            let (r, f) = try await (rosterFetch, formFetch)
            roster = r
            recentForm = f
        } catch {
            errorMessage = "Could not load team data: \(error.localizedDescription)"
        }
        isLoading = false
    }
}

// MARK: - Preview

extension TeamView {
    /// Injects pre-built data so the preview canvas never hits the network.
    init(team: MatchTeam, viewModel: WorldCupViewModel,
         roster: [RosterAthlete], recentForm: [FormMatch]) {
        self.team        = team
        self.viewModel   = viewModel
        self._roster     = State(initialValue: roster)
        self._recentForm = State(initialValue: recentForm)
        self._isLoading  = State(initialValue: false)
    }
}

#Preview("Team — USA") {
    let roster: [RosterAthlete] = [
        RosterAthlete(id: "1", displayName: "Matt Turner",       shortName: "M. Turner",
                      position: RosterPosition(name: "Goalkeeper", displayName: "Goalkeeper", abbreviation: "G"),
                      jersey: "1",  age: 30, height: 75.0, weight: 190.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
        RosterAthlete(id: "2", displayName: "Sergino Dest",      shortName: "S. Dest",
                      position: RosterPosition(name: "Defender", displayName: "Defender", abbreviation: "D"),
                      jersey: "2",  age: 24, height: 70.0, weight: 152.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
        RosterAthlete(id: "3", displayName: "Tim Ream",          shortName: "T. Ream",
                      position: RosterPosition(name: "Defender", displayName: "Defender", abbreviation: "D"),
                      jersey: "5",  age: 37, height: 74.0, weight: 172.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
        RosterAthlete(id: "4", displayName: "Weston McKennie",   shortName: "W. McKennie",
                      position: RosterPosition(name: "Midfielder", displayName: "Midfielder", abbreviation: "M"),
                      jersey: "8",  age: 26, height: 72.0, weight: 172.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
        RosterAthlete(id: "5", displayName: "Christian Pulisic", shortName: "C. Pulisic",
                      position: RosterPosition(name: "Forward", displayName: "Forward", abbreviation: "F"),
                      jersey: "10", age: 27, height: 70.0, weight: 155.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
        RosterAthlete(id: "6", displayName: "Timothy Weah",      shortName: "T. Weah",
                      position: RosterPosition(name: "Forward", displayName: "Forward", abbreviation: "F"),
                      jersey: "21", age: 24, height: 72.0, weight: 163.0,
                      headshot: nil, flag: nil, injuries: nil, statistics: nil),
    ]
    let form: [FormMatch] = [
        FormMatch(opponent: "Mexico",  score: "USA @ MEX", isHome: false, won: true,  isDraw: false, date: "2026-06-14T20:00Z"),
        FormMatch(opponent: "Canada",  score: "USA vs CAN", isHome: true,  won: true,  isDraw: false, date: "2026-06-18T16:00Z"),
        FormMatch(opponent: "Uruguay", score: "URU @ USA",  isHome: true,  won: false, isDraw: true,  date: "2026-06-22T18:00Z"),
    ]
    NavigationStack {
        TeamView(team: Match.preview.home, viewModel: WorldCupViewModel(),
                 roster: roster, recentForm: form)
    }
}
