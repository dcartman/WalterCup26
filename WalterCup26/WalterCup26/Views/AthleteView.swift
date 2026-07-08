import SwiftUI

// MARK: - AthleteView

struct AthleteView: View {
    let athlete: RosterAthlete
    let teamColor: String?

    private var accentColor: Color {
        guard let hex = teamColor, !hex.isEmpty else { return .blue }
        return Color(hex: hex) ?? .blue
    }

    private var generalStats: [RosterStat] {
        athlete.statistics?.splits?.categories?
            .first { ($0.name?.lowercased() ?? "") == "general"
                  || ($0.displayName?.lowercased() ?? "") == "general" }?
            .stats ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headshotCard
                profileCard
                if !generalStats.isEmpty { statsCard }
                if let injury = athlete.injuries?.first { injuryCard(injury) }
            }
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(athlete.shortName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Headshot Card

    private var headshotCard: some View {
        ZStack(alignment: .bottom) {
            // Team color banner
            accentColor.opacity(0.15)
                .frame(height: 160)

            VStack(spacing: 8) {
                AsyncImage(url: URL(string: athlete.headshot?.href ?? "")) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 80))
                            .foregroundColor(accentColor.opacity(0.5))
                    }
                }
                .frame(width: 120, height: 120)
                .clipShape(Circle())
                .overlay(Circle().stroke(accentColor, lineWidth: 3))
                .shadow(radius: 4)

                HStack(spacing: 6) {
                    if let flag = athlete.flag?.href {
                        AsyncImage(url: URL(string: flag)) { phase in
                            if let img = phase.image {
                                img.resizable().scaledToFill()
                                    .frame(width: 22, height: 16)
                                    .clipShape(RoundedRectangle(cornerRadius: 2))
                            }
                        }
                    }
                    Text(athlete.displayName)
                        .font(.title3.weight(.bold))
                }
                .padding(.bottom, 12)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 0))
    }

    // MARK: - Profile Card

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            profileCardHeader
            Divider()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 0) {
                if let pos = athlete.position?.displayName {
                    profileField(label: "Position", value: pos)
                }
                if let jersey = athlete.jersey {
                    profileField(label: "Number", value: "#\(jersey)")
                }
                if let age = athlete.age {
                    profileField(label: "Age", value: "\(age)")
                }
                if let height = athlete.height {
                    profileField(label: "Height", value: formatHeight(height))
                }
                if let weight = athlete.weight {
                    profileField(label: "Weight", value: formatWeight(weight))
                }
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    private var profileCardHeader: some View {
        HStack {
            Text("Profile")
                .font(.subheadline.weight(.semibold))
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    @ViewBuilder
    private func profileField(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundColor(.secondary)
            Text(value).font(.subheadline.weight(.medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    // MARK: - Stats Card

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Tournament Stats")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            .padding(.horizontal, 12).padding(.vertical, 8)

            Divider()

            HStack(spacing: 0) {
                ForEach(Array(generalStats.enumerated()), id: \.offset) { idx, stat in
                    VStack(spacing: 4) {
                        Text(stat.displayValue ?? "0")
                            .font(.title2.weight(.bold))
                            .foregroundColor(accentColor)
                        Text(stat.shortDisplayName ?? stat.abbreviation ?? stat.name)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    if idx < generalStats.count - 1 {
                        Divider().frame(height: 36)
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 14)
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    // MARK: - Injury Card

    @ViewBuilder
    private func injuryCard(_ injury: RosterInjury) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "cross.circle.fill")
                .foregroundColor(.red)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(injury.status ?? "Injured")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.red)
                if let detail = injury.detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundColor(.secondary)
                }
                if let ret = injury.returnDate, !ret.isEmpty {
                    Text("Expected return: \(ret)").font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
        }
        .padding()
        .background(Color.red.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.3), lineWidth: 1))
        .padding(.horizontal, 16)
    }

    // MARK: - Formatters

    private func formatHeight(_ inches: Double) -> String {
        let feet = Int(inches) / 12
        let rem = Int(inches) % 12
        return "\(feet)'\(rem)\""
    }

    private func formatWeight(_ lbs: Double) -> String { "\(Int(lbs)) lbs" }
}

// MARK: - Preview

#Preview("Athlete — Pulisic") {
    let stats = RosterStatistics(splits: RosterSplit(categories: [
        RosterStatCategory(name: "general", displayName: "General", stats: [
            RosterStat(name: "appearances",  displayName: "Appearances",  shortDisplayName: "GP",  abbreviation: "GP",  value: 4,  displayValue: "4",  description: nil),
            RosterStat(name: "goals",        displayName: "Goals",        shortDisplayName: "G",   abbreviation: "G",   value: 2,  displayValue: "2",  description: nil),
            RosterStat(name: "assists",      displayName: "Assists",      shortDisplayName: "A",   abbreviation: "A",   value: 1,  displayValue: "1",  description: nil),
            RosterStat(name: "yellowCards",  displayName: "Yellow Cards", shortDisplayName: "YC",  abbreviation: "YC",  value: 1,  displayValue: "1",  description: nil),
            RosterStat(name: "redCards",     displayName: "Red Cards",    shortDisplayName: "RC",  abbreviation: "RC",  value: 0,  displayValue: "0",  description: nil),
        ])
    ]))

    let athlete = RosterAthlete(
        id: "3728390",
        displayName: "Christian Pulisic",
        shortName: "C. Pulisic",
        position: RosterPosition(name: "Forward", displayName: "Forward", abbreviation: "F"),
        jersey: "10",
        age: 27,
        height: 70.0,   // 5'10"
        weight: 155.0,  // lbs
        headshot: nil,
        flag: nil,
        injuries: nil,
        statistics: stats
    )

    NavigationStack {
        AthleteView(athlete: athlete, teamColor: "002868")
    }
}
