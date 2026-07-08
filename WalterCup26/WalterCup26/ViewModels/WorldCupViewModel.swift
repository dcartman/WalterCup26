import SwiftUI
import Observation
import SwiftData

// MARK: - Sectioned Game Group

struct GameSection: Sendable {
    let date: Date
    let dateString: String   // MM/dd/yyyy for matching
    let label: String        // "Today", "Tomorrow", "Thu, Jun 18"
    let games: [Match]
}

// MARK: - View Mode

public enum ViewMode: String, CaseIterable {
    case matches, standings, bracket

    var localizedString: String {
        switch self {
        case .matches:   return LocalizedString.contentMatches
        case .standings: return LocalizedString.contentStandings
        case .bracket:   return "Bracket"
        }
    }
}

// MARK: - WorldCupViewModel

@MainActor
@Observable
final class WorldCupViewModel {

    // MARK: Domain data (Phase 2+)
    var matches: [Match] = []
    var groupedGames: [GameSection] = []
    var standings: [StandingsGroup] = []
    var advancementStatus: [Int: AdvancementStatus] = [:]
    var teamGroupFinish: [Int: String] {
        var result: [Int: String] = [:]
        for group in standings {
            let groupLetter = group.name.replacingOccurrences(of: "Group ", with: "")
            let sorted = group.entries.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goalDiff != rhs.goalDiff { return lhs.goalDiff > rhs.goalDiff }
                return false
            }
            for (index, entry) in sorted.enumerated() {
                let pos = index + 1
                let suffix: String
                switch pos {
                case 1: suffix = "st"
                case 2: suffix = "nd"
                case 3: suffix = "rd"
                default: suffix = "th"
                }
                result[entry.teamId] = "\(pos)\(suffix)-\(groupLetter)"
            }
        }
        return result
    }
    var bracketRounds: [BracketRound] = []

    // MARK: Detail view live data (moved from MatchDetailView in Phase 2)
    var currentSummary: MatchSummary?
    var summaryLoading = false
    private var livePollingTask: Task<Void, Never>?


    // MARK: Filter state
    var filterTeam: String?
    var filterGroup: String?
    var filterVenue: String?

    var hasActiveFilters: Bool {
        filterTeam != nil || filterGroup != nil || filterVenue != nil
    }

    var availableTeams: [String] {
        Set(matches.flatMap { [$0.homeTeam, $0.awayTeam] }).sorted()
    }
    var availableGroups: [String] {
        Set(matches.map(\.group).filter { !$0.isEmpty }).sorted()
    }
    var availableVenues: [String] {
        Set(matches.map(\.stadiumName).filter { $0 != "TBD" }).sorted()
    }

    var filteredGroupedGames: [GameSection] {
        let filtered = matches.filter { match in
            if let team = filterTeam, !team.isEmpty {
                guard match.homeTeam.localizedCaseInsensitiveContains(team) ||
                      match.awayTeam.localizedCaseInsensitiveContains(team) else { return false }
            }
            if let group = filterGroup, !group.isEmpty {
                guard match.group == group else { return false }
            }
            if let venue = filterVenue, !venue.isEmpty {
                guard match.stadiumName.localizedCaseInsensitiveContains(venue) else { return false }
            }
            return true
        }
        return Self.groupGamesByDate(filtered)
    }

    func scrollTargetForCurrentFilters() -> String {
        let sections = hasActiveFilters ? filteredGroupedGames : groupedGames
        if sections.contains(where: { $0.dateString == todayDateString }) {
            return todayDateString
        }
        if let closest = Self.findClosestSection(to: Date(), in: sections) {
            return closest.dateString
        }
        return sections.first?.dateString ?? todayDateString
    }

    func clearFilters() {
        filterTeam = nil; filterGroup = nil; filterVenue = nil
    }

    // MARK: UI State
    var statusMessage = ""
    var isLoading = false
    var isLoaded = false
    var errorMessage: String?
    var viewMode: ViewMode = .matches
    var isLoadingStandings = false
    var standingsError: String?
    var todayDateString: String = ""
    var lastScrolledSectionID: String?

    private let repository = MatchRepository()
    var modelContext: ModelContext?

    // MARK: - Initial Load

    func initialLoad() async {
        AppLog.info("VM", "=== initialLoad START ===")
        isLoading = true
        isLoaded = false
        statusMessage = "Loading..."

        let todayFmt = DateFormatter()
        todayFmt.dateFormat = "MM/dd/yyyy"
        todayDateString = todayFmt.string(from: Date())

        guard let ctx = modelContext else {
            AppLog.error("VM", "modelContext nil")
            isLoading = false; isLoaded = true; return
        }

        // Phase 1: try SwiftData cache
        do {
            let cached = try await repository.getMatches(context: ctx)
            if !cached.isEmpty {
                AppLog.info("VM", "Phase1: \(cached.count) matches from cache")
                matches = cached
                groupGamesByDate()
                buildBracket()
                isLoaded = true
                isLoading = false

                // Check if cache is fresh enough to skip API call
                let descriptor = FetchDescriptor<MatchRecord>()
                let records = (try? ctx.fetch(descriptor)) ?? []
                let age = records.compactMap { Date().timeIntervalSince($0.cachedAt) }.min() ?? .infinity
                if age < CacheTTL.games {
                    statusMessage = "Cached — \(Int(age))s old"
                    AppLog.info("VM", "Phase1: cache fresh, done")
                    return
                }
                statusMessage = "Cached (\(Int(age / 60))min old) — refreshing..."
            }
        } catch {
            AppLog.warning("VM", "cache load error: \(error.localizedDescription)")
        }

        // Phase 2: fetch fresh from ESPN
        AppLog.info("VM", "=== Phase2: fetching from ESPN ===")
        do {
            let result = try await repository.espnServiceFetchAndCache(context: ctx)
            matches = result.matches
groupGamesByDate()
            buildBracket()
            isLoaded = true
            isLoading = false
            statusMessage = "Updated"
            errorMessage = nil
            AppLog.info("VM", "=== initialLoad SUCCESS — \(groupedGames.count) sections ===")
        } catch {
            AppLog.error("VM", "=== initialLoad FAILED: \(error.localizedDescription) ===")
            if !isLoaded { isLoaded = true; groupedGames = [] }
            isLoading = false
            statusMessage = "⚠ \(error.localizedDescription)"
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Standings

    func loadStandings() async {
        guard standings.isEmpty else { return }
        guard let ctx = modelContext else { return }
        isLoadingStandings = true
        standingsError = nil
        do {
            let groups = try await repository.getStandings(context: ctx)
            standings = groups.sorted { $0.name < $1.name }
advancementStatus = Self.computeAdvancementStatus(for: groups)
            buildBracket()
            AppLog.info("VM", "standings: \(groups.count) groups")
        } catch {
            AppLog.error("VM", "standings failed: \(error.localizedDescription)")
            standingsError = "Standings unavailable"
        }
        isLoadingStandings = false
    }

    // MARK: - Match Summary (live polling, moved from MatchDetailView)

    func loadMatchSummary(id: Int) async {
        guard let ctx = modelContext else { return }
        summaryLoading = true
        do {
            currentSummary = try await repository.getMatchSummary(id: id, context: ctx)
            AppLog.info("VM", "summary loaded for match \(id)")
        } catch {
            AppLog.error("VM", "summary failed for \(id): \(error.localizedDescription)")
        }
        summaryLoading = false
    }

    /// Fetch match summary and return it directly, without touching shared state.
    /// Used by MatchDetailView for per-view summary ownership.
    func fetchMatchSummary(id: Int) async -> MatchSummary? {
        guard let ctx = modelContext else { return nil }
        do {
            return try await repository.getMatchSummary(id: id, context: ctx)
        } catch {
            AppLog.error("VM", "fetch summary failed for \(id): \(error.localizedDescription)")
            return nil
        }
    }

    func startLivePolling(matchId: Int) {
        livePollingTask?.cancel()
        livePollingTask = Task {
            guard let ctx = modelContext else { return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(60))
                    guard !Task.isCancelled else { break }
                    currentSummary = try await repository.getMatchSummary(id: matchId, context: ctx)
                    AppLog.debug("VM", "live poll summary for match \(matchId)")
                } catch { break }
            }
        }
    }

    func stopLivePolling() {
        livePollingTask?.cancel()
        livePollingTask = nil
    }

    // MARK: - Bracket

    private func buildBracket() {
        bracketRounds = BracketBuilder.build(from: matches, standings: standings.isEmpty ? nil : standings)
        AppLog.info("VM", "bracket: \(bracketRounds.count) rounds from \(matches.count) matches")
    }

    // MARK: - Group by Date

    private func groupGamesByDate() {
        groupedGames = Self.groupGamesByDate(matches)
        AppLog.info("VM", "grouped into \(groupedGames.count) sections")
    }

    static func groupGamesByDate(_ games: [Match]) -> [GameSection] {
        let df = DateFormatter()
        df.dateFormat = "MM/dd/yyyy"
        let raw = Dictionary(grouping: games) { $0.userLocalDate ?? "Unknown" }
        var sections: [GameSection] = []
        for (dateStr, gs) in raw {
            guard let date = df.date(from: dateStr) else { continue }
            let sorted = gs.sorted { ($0.userLocalTime ?? "99:99") < ($1.userLocalTime ?? "99:99") }
            sections.append(GameSection(date: date, dateString: dateStr,
                                        label: Self.labelForDate(date), games: sorted))
        }
        return sections.sorted { $0.date < $1.date }
    }

    static func findClosestSection(to date: Date, in sections: [GameSection]) -> GameSection? {
        sections.min {
            let ld = abs($0.date.timeIntervalSince(date))
            let rd = abs($1.date.timeIntervalSince(date))
            return ld == rd ? $0.date < $1.date : ld < rd
        }
    }

    private static func labelForDate(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date)     { return "Today" }
        if cal.isDateInTomorrow(date)  { return "Tomorrow" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        let fmt = DateFormatter()
        fmt.dateFormat = "EEE, MMM d"
        return fmt.string(from: date)
    }

    // MARK: - Refresh

    func refresh() async {
        AppLog.info("VM", "=== Refresh triggered ===")
        if let ctx = modelContext { repository.deleteMatchCache(context: ctx) }
        statusMessage = "⏳ Loading..."
        isLoaded = false
        await initialLoad()
    }
}

// MARK: - Advancement Status

enum AdvancementStatus: Sendable {
    case advancing   // green
    case tiedLast    // yellow
    case eliminated  // red
}

extension WorldCupViewModel {
    /// Compute advancement status for each team from group standings.
    /// Phase 2: now takes domain [StandingsGroup] instead of [ESPNStandingsGroup].
    static func computeAdvancementStatus(for groups: [StandingsGroup]) -> [Int: AdvancementStatus] {
        var status: [Int: AdvancementStatus] = [:]

        for group in groups {
            let entries = group.entries.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goalDiff != rhs.goalDiff { return lhs.goalDiff > rhs.goalDiff }
                return false
            }
            guard entries.count >= 3 else { continue }

            for (idx, entry) in entries.enumerated() {
                switch idx {
                case 0:
                    status[entry.teamId] = .advancing
                case 1:
                    if entries.count > 2,
                       entry.points == entries[2].points,
                       entry.goalDiff == entries[2].goalDiff {
                        status[entry.teamId] = .tiedLast
                    } else {
                        status[entry.teamId] = .advancing
                    }
                case 2:
                    if entry.points == entries[1].points {
                        status[entry.teamId] = .tiedLast
                    }
                default:
                    status[entry.teamId] = entry.points == entries[1].points ? .tiedLast : .eliminated
                }
            }
        }

        // Phase 2: collect all 3rd-place teams, top-8 advance
        var allThird: [(id: Int, points: Int, gd: Int)] = []
        for group in groups {
            let entries = group.entries.sorted { lhs, rhs in
                if lhs.points != rhs.points { return lhs.points > rhs.points }
                if lhs.goalDiff != rhs.goalDiff { return lhs.goalDiff > rhs.goalDiff }
                return false
            }
            guard entries.count >= 3 else { continue }
            let third = entries[2]
            allThird.append((third.teamId, third.points, third.goalDiff))
        }

        allThird.sort { a, b in
            if a.points != b.points { return a.points > b.points }
            if a.gd != b.gd { return a.gd > b.gd }
            return false
        }

        if allThird.count > 8 {
            let cutoffPts = allThird[7].points
            for (idx, tpt) in allThird.enumerated() {
                if idx < 8 {
                    status[tpt.id] = .advancing
                } else if tpt.points == cutoffPts {
                    status[tpt.id] = .tiedLast
                } else {
                    status[tpt.id] = .eliminated
                }
            }
        } else if !allThird.isEmpty {
            for tpt in allThird {
                status[tpt.id] = .advancing
            }
        }

        return status
    }
}
