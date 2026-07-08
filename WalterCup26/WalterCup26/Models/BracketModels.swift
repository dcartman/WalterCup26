import Foundation

// MARK: - Bracket Data Types

/// A single round in the bracket (e.g., "Round of 32", "Quarterfinals").
struct BracketRound: Identifiable, Sendable {
    let id: Int                // season.type value
    let name: String
    let slug: String
    let order: Int             // display order (0 = final at bottom)
    let matches: [BracketMatch]
}

/// A single match in the bracket.
struct BracketMatch: Identifiable, Sendable {
    let id: String             // event.id as String
    let roundType: Int
    let roundIndex: Int        // position within round (0-based)
    let match: Match
    let topTeam: BracketTeamEntry
    let bottomTeam: BracketTeamEntry
}

/// One team slot in a bracket match.
struct BracketTeamEntry: Identifiable, Sendable {
    let id: String             // team id string
    let abbreviation: String
    let displayName: String
    let score: String?
    let isWinner: Bool
    let isPlaceholder: Bool

    /// Human-readable label. For placeholders, converts API displayName
    /// (e.g. "Group L Winner") to compact form ("1st L").
    var displayLabel: String {
        if !isPlaceholder { return abbreviation }
        // Convert API display names to compact format
        let name = displayName
        if name.hasPrefix("Group ") && name.hasSuffix(" Winner") {
            // "Group L Winner" → "1st L"
            let group = name.dropFirst(6).dropLast(7)
            return "1st \(group)"
        }
        if name.hasPrefix("Group ") && name.hasSuffix(" 2nd Place") {
            // "Group J 2nd Place" → "2nd J"
            let group = name.dropFirst(6).dropLast(10)
            return "2nd \(group)"
        }
        if name.hasPrefix("Third Place Group ") {
            // "Third Place Group A/B/C/D/F" → "3rd A/B/C/D/F"
            let groups = name.dropFirst(18)
            return "3rd \(groups)"
        }
        if name.hasPrefix("Round of 32 ") && name.hasSuffix(" Winner") {
            // "Round of 32 1 Winner" → "R32 W1"
            let num = name.dropFirst(11).dropLast(7)
            return "R32 W\(num)"
        }
        if name.hasPrefix("Round of 16 ") && name.hasSuffix(" Winner") {
            let num = name.dropFirst(11).dropLast(7)
            return "R16 W\(num)"
        }
        if name.hasPrefix("Quarterfinal ") && name.hasSuffix(" Winner") {
            let num = name.dropFirst(13).dropLast(7)
            return "QF W\(num)"
        }
        if name.hasPrefix("Semifinal ") && name.hasSuffix(" Winner") {
            let num = name.dropFirst(10).dropLast(7)
            return "SF W\(num)"
        }
        if name.hasPrefix("Semifinal ") && name.hasSuffix(" Loser") {
            let num = name.dropFirst(10).dropLast(6)
            return "SF L\(num)"
        }
        // Fallback: use abbreviation
        return abbreviation
    }
}

// MARK: - Bracket Constants

/// Season type values for bracket stages.
enum BracketStageType: Int, CaseIterable {
    case roundOf32 = 13801
    case roundOf16 = 13800
    case quarterfinals = 13799
    case semifinals = 13798
    case thirdPlace = 13797
    case final = 13803

    var name: String {
        switch self {
        case .roundOf32: return "Round of 32"
        case .roundOf16: return "Round of 16"
        case .quarterfinals: return "Quarterfinals"
        case .semifinals: return "Semifinals"
        case .thirdPlace: return "3rd Place Match"
        case .final: return "Final"
        }
    }

    var order: Int {
        switch self {
        case .final: return 0
        case .thirdPlace: return 1
        case .semifinals: return 2
        case .quarterfinals: return 3
        case .roundOf16: return 4
        case .roundOf32: return 5
        }
    }
}

// MARK: - Bracket Winner Propagation

/// Describes which slot in a later round corresponds to a winner from an earlier round.
struct BracketSlotLink: Sendable {
    let roundType: Int
    let roundIndex: Int
    let isHome: Bool
}

/// Mapping: R32 match index (0-based) → R16 slot it feeds into.
let roundOf32To16Links: [Int: BracketSlotLink] = [
    0: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 0, isHome: true),
    2: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 0, isHome: false),
    1: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 1, isHome: true),
    4: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 1, isHome: false),
    3: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 2, isHome: true),
    5: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 2, isHome: false),
    6: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 3, isHome: true),
    7: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 3, isHome: false),
    10: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 4, isHome: true),
    11: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 4, isHome: false),
    8: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 5, isHome: true),
    9: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 5, isHome: false),
    13: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 6, isHome: true),
    15: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 6, isHome: false),
    12: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 7, isHome: true),
    14: BracketSlotLink(roundType: BracketStageType.roundOf16.rawValue, roundIndex: 7, isHome: false)
]

/// Mapping: R16 index → QF slot.
let roundOf16ToQFLinks: [Int: BracketSlotLink] = [
    0: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 0, isHome: true),
    1: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 0, isHome: false),
    4: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 1, isHome: true),
    5: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 1, isHome: false),
    2: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 2, isHome: true),
    3: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 2, isHome: false),
    6: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 3, isHome: true),
    7: BracketSlotLink(roundType: BracketStageType.quarterfinals.rawValue, roundIndex: 3, isHome: false)
]

/// Mapping: QF index → SF slot.
let quarterfinalToSFLinks: [Int: BracketSlotLink] = [
    0: BracketSlotLink(roundType: BracketStageType.semifinals.rawValue, roundIndex: 0, isHome: true),
    1: BracketSlotLink(roundType: BracketStageType.semifinals.rawValue, roundIndex: 0, isHome: false),
    2: BracketSlotLink(roundType: BracketStageType.semifinals.rawValue, roundIndex: 1, isHome: true),
    3: BracketSlotLink(roundType: BracketStageType.semifinals.rawValue, roundIndex: 1, isHome: false)
]

/// Mapping: SF index → Final slot (winner) and 3rd place slot (loser).
struct SemifinalToFinalLinks: Sendable {
    let winnerLink: BracketSlotLink
    let loserLink: BracketSlotLink
}
let semifinalToFinalLinks: [Int: SemifinalToFinalLinks] = [
    0: SemifinalToFinalLinks(
        winnerLink: BracketSlotLink(roundType: BracketStageType.final.rawValue, roundIndex: 0, isHome: true),
        loserLink: BracketSlotLink(roundType: BracketStageType.thirdPlace.rawValue, roundIndex: 0, isHome: true)
    ),
    1: SemifinalToFinalLinks(
        winnerLink: BracketSlotLink(roundType: BracketStageType.final.rawValue, roundIndex: 0, isHome: false),
        loserLink: BracketSlotLink(roundType: BracketStageType.thirdPlace.rawValue, roundIndex: 0, isHome: false)
    )
]

// MARK: - Bracket Builder

enum BracketBuilder {
    /// Build bracket rounds from ESPN events, propagating winners downstream
    /// and resolving group-based placeholders from standings.
    static func build(from matches: [Match], standings: [StandingsGroup]? = nil) -> [BracketRound] {
        // Filter only bracket-stage events
        let bracketTypes = Set(BracketStageType.allCases.map(\.rawValue))
        let bracketMatches = matches.filter { bracketTypes.contains($0.seasonType) }

        // Group by seasonType
        let grouped = Dictionary(grouping: bracketMatches) { $0.seasonType }

        // Build rounds sorted by display order (final first)
        var rounds: [BracketRound] = []
        for stage in BracketStageType.allCases.sorted(by: { $0.order < $1.order }) {
            guard let evts = grouped[stage.rawValue], !evts.isEmpty else { continue }
            let sorted = evts.sorted { $0.kickoffISO < $1.kickoffISO }
            let bracketMatchList = sorted.enumerated().map { idx, m in
                bracketMatchFromDomain(from: m, roundIndex: idx)
            }
            let round = BracketRound(
                id: stage.rawValue,
                name: stage.name,
                slug: stage.slugName,
                order: stage.order,
                matches: bracketMatchList
            )
            rounds.append(round)
        }

        // Propagate winners through bracket links
        var result = propagateWinners(rounds: rounds)

        // Resolve group-based placeholders from standings
        if let st = standings {
            result = resolveGroupPlaceholders(rounds: result, standings: st)
        }

        return result
    }

    /// Create a BracketMatch from a domain Match.
    private static func bracketMatchFromDomain(from match: Match, roundIndex: Int) -> BracketMatch {
        let homeEntry = teamEntryFromMatch(team: match.home, score: match.homeScore,
                                              isWinner: match.homeScore > match.awayScore && match.statusState == "post")
        let awayEntry = teamEntryFromMatch(team: match.away, score: match.awayScore,
                                              isWinner: match.awayScore > match.homeScore && match.statusState == "post")
        return BracketMatch(
            id: "\(match.id)",
            roundType: match.seasonType,
            roundIndex: roundIndex,
            match: match,
            topTeam: homeEntry,
            bottomTeam: awayEntry
        )
    }

    /// Create a BracketTeamEntry from a MatchTeam.
    private static func teamEntryFromMatch(team: MatchTeam, score: String, isWinner: Bool) -> BracketTeamEntry {
        let abbrev = team.abbreviation
        let isPH = isPlaceholder(abbrev: abbrev)
        return BracketTeamEntry(
            id: "\(team.id)",
            abbreviation: abbrev,
            displayName: team.name,
            score: score.isEmpty || score == "?" ? nil : score,
            isWinner: isWinner,
            isPlaceholder: isPH
        )
    }

    /// Check if team abbreviation is a placeholder (e.g., "1L", "3RD", "RD32", etc.).
    static func isPlaceholder(abbrev: String) -> Bool {
        // Placeholder patterns: 1L, 2K, 3RD, 1G, 1H, 2J, 2L, 2G, 2H, 1K
        // Round advancement: RD32, RD16, QFW, SFW, SFL
        let placeholders: Set<String> = [
            "1L", "2K", "3RD", "1G", "1H", "2J", "2L", "2G", "2H", "1K",
            "RD32", "RD16", "QFW", "SFW", "SFL"
        ]
        if placeholders.contains(abbrev) { return true }
        // Also check if starts with a digit (like "1L", "2K", etc.)
        if let first = abbrev.first, first.isNumber { return true }
        return false
    }

    /// Propagate winners through the bracket, replacing placeholder team entries.
    // swiftlint:disable:next cyclomatic_complexity
    private static func propagateWinners(rounds: [BracketRound]) -> [BracketRound] {
        // Collect completed matches: for each round, track winners by roundIndex
        var winnerMap: [Int: [Int: String]] = [:] // [roundType: [roundIndex: winnerAbbrev]]
        var winnerDisplayMap: [Int: [Int: String]] = [:] // [roundType: [roundIndex: winnerDisplayName]]
        var winnerIdMap: [Int: [Int: String]] = [:] // [roundType: [roundIndex: winnerTeamId]]
        var loserMap: [Int: [Int: String]] = [:] // for 3rd place: SF loser abbrevs
        var loserDisplayMap: [Int: [Int: String]] = [:] // for 3rd place: SF loser full names

        for round in rounds {
            for match in round.matches {
                if match.topTeam.isWinner {
                    winnerMap[match.roundType, default: [:]][match.roundIndex] = match.topTeam.abbreviation
                    winnerDisplayMap[match.roundType, default: [:]][match.roundIndex] = match.topTeam.displayName
                    winnerIdMap[match.roundType, default: [:]][match.roundIndex] = match.topTeam.id
                    // Track loser for 3rd place
                    if match.roundType == BracketStageType.semifinals.rawValue {
                        loserMap[match.roundType, default: [:]][match.roundIndex] = match.bottomTeam.abbreviation
                        loserDisplayMap[match.roundType, default: [:]][match.roundIndex] = match.bottomTeam.displayName
                    }
                } else if match.bottomTeam.isWinner {
                    winnerMap[match.roundType, default: [:]][match.roundIndex] = match.bottomTeam.abbreviation
                    winnerDisplayMap[match.roundType, default: [:]][match.roundIndex] = match.bottomTeam.displayName
                    winnerIdMap[match.roundType, default: [:]][match.roundIndex] = match.bottomTeam.id
                    if match.roundType == BracketStageType.semifinals.rawValue {
                        loserMap[match.roundType, default: [:]][match.roundIndex] = match.topTeam.abbreviation
                        loserDisplayMap[match.roundType, default: [:]][match.roundIndex] = match.topTeam.displayName
                    }
                }
            }
        }

        // Now replace placeholders in later rounds
        var updatedRounds = rounds
        for (roundIdx, round) in updatedRounds.enumerated() {
            let newMatches = round.matches.map { match -> BracketMatch in
                var top = match.topTeam
                var bottom = match.bottomTeam

                // Replace R16 placeholders with R32 winners
                if match.roundType == BracketStageType.roundOf16.rawValue {
                    if let link = roundOf32To16Links.first(where: { $0.value.roundIndex == match.roundIndex && $0.value.isHome }) {
                        let r32Idx = link.key
                        if let winner = winnerMap[BracketStageType.roundOf32.rawValue]?[r32Idx],
                           let display = winnerDisplayMap[BracketStageType.roundOf32.rawValue]?[r32Idx],
                           let wid = winnerIdMap[BracketStageType.roundOf32.rawValue]?[r32Idx] {
                            if top.isPlaceholder {
                                top = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                    if let link = roundOf32To16Links.first(where: { $0.value.roundIndex == match.roundIndex && !$0.value.isHome }) {
                        let r32Idx = link.key
                        if let winner = winnerMap[BracketStageType.roundOf32.rawValue]?[r32Idx],
                           let display = winnerDisplayMap[BracketStageType.roundOf32.rawValue]?[r32Idx],
                           let wid = winnerIdMap[BracketStageType.roundOf32.rawValue]?[r32Idx] {
                            if bottom.isPlaceholder {
                                bottom = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                }

                // Replace QF placeholders with R16 winners
                if match.roundType == BracketStageType.quarterfinals.rawValue {
                    if let link = roundOf16ToQFLinks.first(where: { $0.value.roundIndex == match.roundIndex && $0.value.isHome }) {
                        let r16Idx = link.key
                        if let winner = winnerMap[BracketStageType.roundOf16.rawValue]?[r16Idx],
                           let display = winnerDisplayMap[BracketStageType.roundOf16.rawValue]?[r16Idx],
                           let wid = winnerIdMap[BracketStageType.roundOf16.rawValue]?[r16Idx] {
                            if top.isPlaceholder {
                                top = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                    if let link = roundOf16ToQFLinks.first(where: { $0.value.roundIndex == match.roundIndex && !$0.value.isHome }) {
                        let r16Idx = link.key
                        if let winner = winnerMap[BracketStageType.roundOf16.rawValue]?[r16Idx],
                           let display = winnerDisplayMap[BracketStageType.roundOf16.rawValue]?[r16Idx],
                           let wid = winnerIdMap[BracketStageType.roundOf16.rawValue]?[r16Idx] {
                            if bottom.isPlaceholder {
                                bottom = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                }

                // Replace SF placeholders with QF winners
                if match.roundType == BracketStageType.semifinals.rawValue {
                    if let link = quarterfinalToSFLinks.first(where: { $0.value.roundIndex == match.roundIndex && $0.value.isHome }) {
                        let qfIdx = link.key
                        if let winner = winnerMap[BracketStageType.quarterfinals.rawValue]?[qfIdx],
                           let display = winnerDisplayMap[BracketStageType.quarterfinals.rawValue]?[qfIdx],
                           let wid = winnerIdMap[BracketStageType.quarterfinals.rawValue]?[qfIdx] {
                            if top.isPlaceholder {
                                top = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                    if let link = quarterfinalToSFLinks.first(where: { $0.value.roundIndex == match.roundIndex && !$0.value.isHome }) {
                        let qfIdx = link.key
                        if let winner = winnerMap[BracketStageType.quarterfinals.rawValue]?[qfIdx],
                           let display = winnerDisplayMap[BracketStageType.quarterfinals.rawValue]?[qfIdx],
                           let wid = winnerIdMap[BracketStageType.quarterfinals.rawValue]?[qfIdx] {
                            if bottom.isPlaceholder {
                                bottom = BracketTeamEntry(id: wid, abbreviation: winner, displayName: display, score: nil, isWinner: false, isPlaceholder: false)
                            }
                        }
                    }
                }

                // Replace Final + 3rd Place placeholders with SF winner/loser
                if match.roundType == BracketStageType.final.rawValue {
                    // SF[0] winner → Final home, SF[1] winner → Final away
                    if let winner0 = winnerMap[BracketStageType.semifinals.rawValue]?[0],
                       let display0 = winnerDisplayMap[BracketStageType.semifinals.rawValue]?[0],
                       let wid0 = winnerIdMap[BracketStageType.semifinals.rawValue]?[0] {
                        if top.isPlaceholder {
                            top = BracketTeamEntry(id: wid0, abbreviation: winner0, displayName: display0, score: nil, isWinner: false, isPlaceholder: false)
                        }
                    }
                    if let winner1 = winnerMap[BracketStageType.semifinals.rawValue]?[1],
                       let display1 = winnerDisplayMap[BracketStageType.semifinals.rawValue]?[1],
                       let wid1 = winnerIdMap[BracketStageType.semifinals.rawValue]?[1] {
                        if bottom.isPlaceholder {
                            bottom = BracketTeamEntry(id: wid1, abbreviation: winner1, displayName: display1, score: nil, isWinner: false, isPlaceholder: false)
                        }
                    }
                }

                if match.roundType == BracketStageType.thirdPlace.rawValue {
                    // SF[0] loser → 3rd home, SF[1] loser → 3rd away
                    if let loser0 = loserMap[BracketStageType.semifinals.rawValue]?[0] {
                        if top.isPlaceholder {
                            let name0 = loserDisplayMap[BracketStageType.semifinals.rawValue]?[0] ?? loser0
                            top = BracketTeamEntry(id: "0", abbreviation: loser0, displayName: name0, score: nil, isWinner: false, isPlaceholder: true)
                        }
                    }
                    if let loser1 = loserMap[BracketStageType.semifinals.rawValue]?[1] {
                        if bottom.isPlaceholder {
                            let name1 = loserDisplayMap[BracketStageType.semifinals.rawValue]?[1] ?? loser1
                            bottom = BracketTeamEntry(id: "0", abbreviation: loser1, displayName: name1, score: nil, isWinner: false, isPlaceholder: true)
                        }
                    }
                }

                return BracketMatch(
                    id: match.id,
                    roundType: match.roundType,
                    roundIndex: match.roundIndex,
                    match: match.match,
                    topTeam: top,
                    bottomTeam: bottom
                )
            }
            updatedRounds[roundIdx] = BracketRound(
                id: round.id,
                name: round.name,
                slug: round.slug,
                order: round.order,
                matches: newMatches
            )
        }

        return updatedRounds
    }

    // MARK: - Resolve Group Placeholders from Standings

    /// Replace R32 placeholder teams ("Group L Winner", "Group J 2nd Place", "Third Place Group...")
    /// with actual team data from standings. Third-place allocation uses a greedy algorithm:
    /// sort all 12 third-place teams by Pts↓ GD↓, assign highest-ranked eligible team to each slot.
    private static func resolveGroupPlaceholders(rounds: [BracketRound], standings: [StandingsGroup]) -> [BracketRound] {
        // Build lookup: group name → sorted entries
        var groupEntries: [String: [StandingsEntry]] = [:]
        for group in standings {
            let name = group.name
            let sorted = group.entries.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goalDiff != rhs.goalDiff { return lhs.goalDiff > rhs.goalDiff }
                return false
            }
            groupEntries[name] = sorted
        }

        // Collect all 3rd-place teams, sorted by Pts↓ GD↓
        var allThird: [(entry: StandingsEntry, group: String)] = []
        for (groupName, entries) in groupEntries where entries.count >= 3 {
            allThird.append((entries[2], groupName))
        }
        allThird.sort { a, b in
            if a.entry.points != b.entry.points { return a.entry.points > b.entry.points }
            if a.entry.goalDiff != b.entry.goalDiff { return a.entry.goalDiff > b.entry.goalDiff }
            return false
        }
        let advancingThirdIds = Set(allThird.prefix(8).map { $0.entry.teamId })
        let cutoffPts = allThird.count > 8 ? allThird[7].entry.points : allThird.last?.entry.points ?? 0

        // Track which 3rd-place teams have been assigned to a slot
        var assignedThird: Set<Int> = []

        var updatedRounds = rounds
        for (roundIdx, round) in updatedRounds.enumerated() where round.id == BracketStageType.roundOf32.rawValue {
            // Phase 1: resolve Winner and 2nd Place placeholders (non-3rd-place)
            let resolvedMatches = round.matches.map { match -> BracketMatch in
                var top = match.topTeam
                var bottom = match.bottomTeam

                if top.isPlaceholder && !top.displayName.hasPrefix("Third Place Group ") {
                    if let r = resolveWinnerOrSecond(entry: top, groupEntries: groupEntries) {
                        top = r
                    }
                }
                if bottom.isPlaceholder && !bottom.displayName.hasPrefix("Third Place Group ") {
                    if let r = resolveWinnerOrSecond(entry: bottom, groupEntries: groupEntries) {
                        bottom = r
                    }
                }

                return BracketMatch(
                    id: match.id,
                    roundType: match.roundType,
                    roundIndex: match.roundIndex,
                    match: match.match,
                    topTeam: top,
                    bottomTeam: bottom
                )
            }

            // Phase 2: collect 3rd-place slots, sort by constraint (fewest eligible groups first)
            struct ThirdSlot {
                let matchIdx: Int
                let isTop: Bool
                let eligibleSet: Set<String>
            }
            var thirdSlots: [ThirdSlot] = []
            for (mi, match) in round.matches.enumerated() {
                for (isTop, entry) in [(true, match.topTeam), (false, match.bottomTeam)] {
                    if entry.isPlaceholder && entry.displayName.hasPrefix("Third Place Group ") {
                        let groupsStr = entry.displayName.dropFirst(18)
                        let eligible = groupsStr.split(separator: "/").map {
                            "Group \($0.trimmingCharacters(in: .whitespaces))"
                        }
                        thirdSlots.append(ThirdSlot(matchIdx: mi, isTop: isTop, eligibleSet: Set(eligible)))
                    }
                }
            }
            // Sort most constrained first
            thirdSlots.sort { $0.eligibleSet.count < $1.eligibleSet.count }

            // Phase 3: resolve 3rd-place slots in constraint order
            var matchesWithThird = resolvedMatches
            for slot in thirdSlots {
                var entry = slot.isTop ? matchesWithThird[slot.matchIdx].topTeam : matchesWithThird[slot.matchIdx].bottomTeam
                if let r = resolveThirdSlot(
                    eligibleSet: slot.eligibleSet,
                    allThird: allThird,
                    advancingThirdIds: advancingThirdIds,
                    cutoffPts: cutoffPts,
                    assignedThird: &assignedThird
                ) {
                    entry = r
                }
                let match = matchesWithThird[slot.matchIdx]
                if slot.isTop {
                    matchesWithThird[slot.matchIdx] = BracketMatch(
                        id: match.id,
                        roundType: match.roundType,
                        roundIndex: match.roundIndex,
                        match: match.match,
                        topTeam: entry,
                        bottomTeam: match.bottomTeam
                    )
                } else {
                    matchesWithThird[slot.matchIdx] = BracketMatch(
                        id: match.id,
                        roundType: match.roundType,
                        roundIndex: match.roundIndex,
                        match: match.match,
                        topTeam: match.topTeam,
                        bottomTeam: entry
                    )
                }
            }

            updatedRounds[roundIdx] = BracketRound(
                id: round.id,
                name: round.name,
                slug: round.slug,
                order: round.order,
                matches: matchesWithThird
            )
        }

        return updatedRounds
    }

    /// Resolve "Group X Winner" or "Group X 2nd Place".
    private static func resolveWinnerOrSecond(entry: BracketTeamEntry, groupEntries: [String: [StandingsEntry]]) -> BracketTeamEntry? {
        guard entry.isPlaceholder else { return nil }
        let name = entry.displayName

        if name.hasPrefix("Group ") && name.hasSuffix(" Winner") {
            let groupName = "Group " + name.dropFirst(6).dropLast(7).trimmingCharacters(in: .whitespaces)
            if let entries = groupEntries[groupName], entries.count >= 1 {
                return makeTeamEntry(from: entries[0])
            }
        }

        if name.hasPrefix("Group ") && name.hasSuffix(" 2nd Place") {
            let groupName = "Group " + name.dropFirst(6).dropLast(10).trimmingCharacters(in: .whitespaces)
            if let entries = groupEntries[groupName], entries.count >= 2 {
                return makeTeamEntry(from: entries[1])
            }
        }

        return nil
    }

    /// Resolve one 3rd-place slot: assign best eligible advancing team from available pool.
    private static func resolveThirdSlot(
        eligibleSet: Set<String>,
        allThird: [(entry: StandingsEntry, group: String)],
        advancingThirdIds: Set<Int>,
        cutoffPts: Int,
        assignedThird: inout Set<Int>
    ) -> BracketTeamEntry? {
        let candidates = allThird.filter {
            advancingThirdIds.contains($0.entry.team.id) &&
            !assignedThird.contains($0.entry.team.id) &&
            eligibleSet.contains($0.group)
        }

        // Fallback: any unassigned advancing 3rd-place team
        let pool = candidates.isEmpty
            ? allThird.filter { advancingThirdIds.contains($0.entry.team.id) && !assignedThird.contains($0.entry.team.id) }
            : candidates

        if pool.isEmpty {
            return nil
        }

        // If multiple remaining candidates share same points at/above cutoff, show joined
        let allAtCutoff = pool.allSatisfy { $0.entry.points >= cutoffPts }
        let allSamePts = Set(pool.map { $0.entry.points }).count == 1

        if pool.count > 1 && allAtCutoff && allSamePts {
            let names = pool.map { $0.entry.team.name }
            let firstId = pool[0].entry.team.id
            for c in pool { assignedThird.insert(c.entry.team.id) }
            let label = names.joined(separator: "\\")
            let abbrevLabel = pool.map { $0.entry.team.abbreviation }.joined(separator: "\\")
            return BracketTeamEntry(
                id: "\(firstId)",
                abbreviation: abbrevLabel,
                displayName: label,
                score: nil,
                isWinner: false,
                isPlaceholder: false
            )
        }

        let best = pool[0]
        assignedThird.insert(best.entry.team.id)
        return makeTeamEntry(from: best.entry)
    }

    private static func makeTeamEntry(from entry: StandingsEntry) -> BracketTeamEntry {
        BracketTeamEntry(
            id: "\(entry.teamId)",
            abbreviation: entry.team.abbreviation,
            displayName: entry.team.name,
            score: nil,
            isWinner: false,
            isPlaceholder: false
        )
    }
}

// MARK: - Slug names for BracketStageType

extension BracketStageType {
    var slugName: String {
        switch self {
        case .roundOf32: return "round-of-32"
        case .roundOf16: return "round-of-16"
        case .quarterfinals: return "quarterfinals"
        case .semifinals: return "semifinals"
        case .thirdPlace: return "3rd-place-match"
        case .final: return "final"
        }
    }
}
