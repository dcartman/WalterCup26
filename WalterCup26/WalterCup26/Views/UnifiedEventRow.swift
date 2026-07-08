import SwiftUI

// MARK: - Unified Event Row

/// Single row in the match timeline. Adapts layout to event type and team side.
struct UnifiedEventRow: View {
    let event: UnifiedMatchEvent
    let homeAbbrev: String
    let awayAbbrev: String
    let homeColor: String?
    let awayColor: String?

    @State private var isExpanded = false

    // MARK: - Color Resolution

    private var eventColor: Color? {
        guard let isHome = event.isHome else { return nil }
        return Self.resolveColor(isHome ? homeColor : awayColor)
    }

    static func resolveColor(_ hex: String?) -> Color? {
        guard let hex, !hex.isEmpty else { return nil }
        let hexStr = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let clean = hexStr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count == 6, let val = Int(clean, radix: 16) else { return nil }
        return Color(
            red:   Double((val >> 16) & 0xFF) / 255,
            green: Double((val >>  8) & 0xFF) / 255,
            blue:  Double( val        & 0xFF) / 255
        )
    }

    // MARK: - Body

    @ViewBuilder
    var body: some View {
        if case .period(let period) = event.type {
            periodDivider(label: period.isEmpty ? event.description ?? "" : period)
        } else {
            eventRow
        }
    }

    // MARK: - Period Divider

    private func periodDivider(label: String) -> some View {
        HStack {
            Divider().frame(maxWidth: .infinity)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
            Divider().frame(maxWidth: .infinity)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Event Row

    @ViewBuilder
    private var eventRow: some View {
        let isNeutral = event.isHome == nil
        let color = eventColor
        let isImportant = [EventSource.keyEvent, .paired, .detail].contains(event.source)
        let bgOpacity: Double = isImportant ? 0.18 : 0.10

        if isNeutral {
            neutralRow
        } else {
            teamRow(color: color, bgOpacity: bgOpacity, isImportant: isImportant)
        }
    }

    // MARK: - Neutral Row (centered, no team context)

    private var neutralRow: some View {
        HStack(spacing: 0) {
            Spacer()
            VStack(alignment: .center, spacing: 2) {
                HStack(spacing: 4) {
                    Text(event.type.emoji).font(.caption)
                    VStack(alignment: .center, spacing: 1) {
                        playerName(aligned: .center)
                        descriptionText(aligned: .center)
                    }
                }
                minuteLabel
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
            .background(Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Team Row (3-column: abbrev / content / abbrev)

    private func teamRow(color: Color?, bgOpacity: Double, isImportant: Bool) -> some View {
        let isHome = event.isHome ?? false
        return HStack(spacing: 0) {
            if isHome { abbrevLabel(homeAbbrev, color: color) } else { Color.clear.frame(width: 30) }
            Spacer()
            VStack(alignment: isHome ? .leading : .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    if isHome { Text(event.type.emoji).font(.caption) }
                    VStack(alignment: isHome ? .leading : .trailing, spacing: 1) {
                        playerName(aligned: isHome ? .leading : .trailing)
                        substitutionOut(isHome: isHome)
                        descriptionText(aligned: isHome ? .leading : .trailing)
                        minuteLabel
                    }
                    if !isHome { Text(event.type.emoji).font(.caption) }
                }
            }
            .frame(maxWidth: .infinity, alignment: isHome ? .leading : .trailing)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(color?.opacity(bgOpacity) ?? Color(.tertiarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            Spacer()
            if !isHome { abbrevLabel(awayAbbrev, color: color) } else { Color.clear.frame(width: 30) }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Sub-views

    @ViewBuilder
    private func playerName(aligned: TextAlignment) -> some View {
        if let player = event.playerName, !player.isEmpty {
            Text(player)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(aligned)
                .lineLimit(isExpanded ? nil : 1)
                .onTapGesture { isExpanded.toggle() }
        }
    }

    @ViewBuilder
    private func substitutionOut(isHome: Bool) -> some View {
        if case .substitution = event.type, let out = event.substitutionOutName {
            Text("\(out) \u{2192}")
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(isHome ? .leading : .trailing)
        }
    }

    @ViewBuilder
    private func descriptionText(aligned: TextAlignment) -> some View {
        if let desc = event.description, !desc.isEmpty {
            Text(desc)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(aligned)
                .lineLimit(isExpanded ? nil : 1)
                .onTapGesture { isExpanded.toggle() }
        }
    }

    private var minuteLabel: some View {
        Group {
            if !event.minuteDisplay.isEmpty {
                Text(event.minuteDisplay)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
            }
        }
    }

    private func abbrevLabel(_ text: String, color: Color?) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundColor(.secondary)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(color?.opacity(0.2) ?? Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
