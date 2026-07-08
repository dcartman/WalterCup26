import SwiftUI

// MARK: - Match Stats Card

/// Collapsible match statistics card (home value / stat name / away value).
struct MatchStatsCard: View {
    let stats: [MatchStatRow]
    let isLoading: Bool

    @State private var isExpanded = false

    var body: some View {
        if isLoading && stats.isEmpty {
            loadingView
        } else if !stats.isEmpty {
            statsContent
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Loading stats...").font(.caption).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 16)
    }

    // MARK: - Stats Content

    private var statsContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(spacing: 4) {
                    ForEach(stats) { row in
                        statRow(row)
                        if row.id != stats.last?.id {
                            Divider().padding(.horizontal, 8)
                        }
                    }
                }
                .padding(.top, 8)
            } label: {
                Text("Match Statistics").font(.headline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 5)
    }

    private func statRow(_ row: MatchStatRow) -> some View {
        HStack(spacing: 0) {
            Text("\(row.homeValue)")
                .font(.title3.monospaced())
                .frame(width: 60, alignment: .center)
            Text(row.displayName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            Text("\(row.awayValue)")
                .font(.title3.monospaced())
                .frame(width: 60, alignment: .center)
        }
        .padding(.top, 10).padding(.bottom, 5)
    }
}
