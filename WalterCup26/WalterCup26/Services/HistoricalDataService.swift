import Foundation

// MARK: - Historical Data Service

/// Thread-safe query interface over bundled historical World Cup data.
/// Provides match queries, head-to-head, team history, entity extraction,
/// and formatted context strings for AI prompt injection.
struct HistoricalDataService: Sendable {
    static let shared = HistoricalDataService()
    private let db = HistoricalDatabase.shared

    private init() {}

    // MARK: - Match Queries

    /// All matches involving a specific team.
    func matches(team name: String) -> [HistoricalMatch] {
        let resolved = db.searchIndex.resolve(name) ?? name
        return db.matches.filter { $0.involves(team: resolved) }
    }

    /// Head-to-head matches between two teams, optionally filtered by year.
    func matches(teamA: String, teamB: String, year: Int? = nil) -> [HistoricalMatch] {
        let resolvedA = db.searchIndex.resolve(teamA) ?? teamA
        let resolvedB = db.searchIndex.resolve(teamB) ?? teamB

        var results = db.matches.filter { match in
            (match.homeTeamName == resolvedA && match.awayTeamName == resolvedB) ||
            (match.homeTeamName == resolvedB && match.awayTeamName == resolvedA)
        }

        if let yr = year {
            results = results.filter { $0.year == yr }
        }

        return results
    }

    /// All matches in a specific tournament year.
    func matches(tournamentYear: Int) -> [HistoricalMatch] {
        db.matches.filter { $0.year == tournamentYear }
    }

    /// All matches at a specific stage (e.g. "semi-finals", "final").
    func matches(stage: String) -> [HistoricalMatch] {
        let lower = stage.lowercased()
        return db.matches.filter { $0.stageName.lowercased().contains(lower) }
    }

    // MARK: - Tournament Queries

    /// Look up a tournament by year.
    func tournament(byYear year: Int) -> HistoricalTournament? {
        db.tournaments.first { Int($0.year) == year }
    }

    /// Look up a tournament by ID (e.g. "WC-2014").
    func tournament(byId id: String) -> HistoricalTournament? {
        db.tournaments.first { $0.tournamentId == id }
    }

    /// All tournaments sorted by year descending.
    func allTournaments() -> [HistoricalTournament] {
        db.tournaments.sorted { Int($0.year) ?? 0 > Int($1.year) ?? 0 }
    }

    // MARK: - Head-to-Head

    /// Build head-to-head record between two teams.
    func headToHead(_ teamA: String, _ teamB: String) -> HeadToHeadRecord {
        let all = matches(teamA: teamA, teamB: teamB)
        let resolvedA = db.searchIndex.resolve(teamA) ?? teamA
        let resolvedB = db.searchIndex.resolve(teamB) ?? teamB
        let aWins = all.filter { $0.homeTeamName == resolvedA && $0.homeTeamWin == "1" ||
                                   $0.awayTeamName == resolvedA && $0.awayTeamWin == "1" }.count
        let bWins = all.filter { $0.homeTeamName == resolvedB && $0.homeTeamWin == "1" ||
                                   $0.awayTeamName == resolvedB && $0.awayTeamWin == "1" }.count
        let draws = all.filter { $0.draw == "1" }.count

        return HeadToHeadRecord(
            teamA: teamA, teamB: teamB, matches: all,
            teamAWins: aWins, teamBWins: bWins, draws: draws
        )
    }

    // MARK: - Team History

    /// Build a summary of a team's World Cup history.
    func teamHistory(_ teamName: String) -> TeamWorldCupHistory? {
        let teamMatches = matches(team: teamName)
        guard !teamMatches.isEmpty else { return nil }

        let resolved = db.searchIndex.resolve(teamName) ?? teamName

        // Tournament appearances
        let tournamentYears: [(year: Int, stage: String)] = {
            var result: [(year: Int, stage: String)] = []
            var seen = Set<String>()
            for match in teamMatches {
                let tid = match.tournamentId
                guard !seen.contains(tid) else { continue }
                seen.insert(tid)
                result.append((year: match.year, stage: match.stageName))
            }
            return result.sorted { $0.year > $1.year }
        }()

        let bestFinish = bestFinishName(from: teamMatches)
        let lastThree = Array(tournamentYears.prefix(3))

        let wins = teamMatches.filter {
            ($0.homeTeamName == resolved && $0.homeTeamWin == "1") ||
            ($0.awayTeamName == resolved && $0.awayTeamWin == "1")
        }.count
        let losses = teamMatches.filter {
            ($0.homeTeamName == resolved && $0.homeTeamWin == "0" && $0.draw == "0") ||
            ($0.awayTeamName == resolved && $0.awayTeamWin == "0" && $0.draw == "0")
        }.count
        let draws = teamMatches.filter { $0.draw == "1" }.count

        let lastResult: String? = teamMatches
            .sorted { $0.matchDate > $1.matchDate }
            .first.map { match in
                let isHome = match.homeTeamName == resolved
                let opp = isHome ? match.awayTeamName : match.homeTeamName
                if match.draw == "1" { return "Drew \(match.score) vs \(opp)" }
                if (isHome && match.homeTeamWin == "1") || (!isHome && match.awayTeamWin == "1") {
                    return "Won \(match.score) vs \(opp)"
                }
                return "Lost \(match.score) vs \(opp)"
            }

        return TeamWorldCupHistory(
            teamName: teamName, appearances: tournamentYears.count,
            bestFinish: bestFinish, lastThreeTournaments: lastThree,
            lastResult: lastResult, totalWins: wins,
            totalLosses: losses, totalDraws: draws
        )
    }

    // MARK: - Team Stats

    /// Aggregated statistics for a team across all World Cup matches.
    func teamStats(_ teamName: String) -> TeamStats? {
        let teamMatches = matches(team: teamName)
        guard !teamMatches.isEmpty else { return nil }

        let resolved = db.searchIndex.resolve(teamName) ?? teamName

        var goalsFor = 0
        var goalsAgainst = 0
        var wins = 0
        var losses = 0
        var draws = 0
        var biggestWinDiff = 0
        var biggestLossDiff = 0
        var biggestWin: String?
        var biggestLoss: String?

        for match in teamMatches {
            let isHome = match.homeTeamName == resolved
            let gf = Int(isHome ? match.homeTeamScore : match.awayTeamScore) ?? 0
            let ga = Int(isHome ? match.awayTeamScore : match.homeTeamScore) ?? 0
            goalsFor += gf
            goalsAgainst += ga

            if match.draw == "1" {
                draws += 1
            } else if (isHome && match.homeTeamWin == "1") || (!isHome && match.awayTeamWin == "1") {
                wins += 1
                let diff = gf - ga
                if diff > biggestWinDiff {
                    biggestWinDiff = diff
                    let opp = isHome ? match.awayTeamName : match.homeTeamName
                    biggestWin = "\(resolved) \(match.score) vs \(opp) (\(match.year))"
                }
            } else {
                losses += 1
                let diff = ga - gf
                if diff > biggestLossDiff {
                    biggestLossDiff = diff
                    let opp = isHome ? match.awayTeamName : match.homeTeamName
                    biggestLoss = "\(opp) \(match.score) vs \(resolved) (\(match.year))"
                }
            }
        }

        return TeamStats(
            teamName: teamName, totalMatches: teamMatches.count,
            totalWins: wins, totalDraws: draws, totalLosses: losses,
            goalsFor: goalsFor, goalsAgainst: goalsAgainst,
            biggestWin: biggestWin, biggestLoss: biggestLoss
        )
    }

    // MARK: - Recent Champions

    /// Get the last N World Cup winners.
    func recentWinners(limit: Int = 3) -> [(year: Int, winner: String)] {
        db.tournaments
            .filter { !$0.winner.isEmpty }
            .compactMap { tw -> (year: Int, winner: String)? in
                guard let yr = Int(tw.year) else { return nil }
                return (yr, tw.winner)
            }
            .sorted { $0.year > $1.year }
            .prefix(limit)
            .map { $0 }
    }

    /// All past World Cup winners.
    func pastWinners() -> [(year: Int, host: String, winner: String)] {
        db.tournaments
            .filter { !$0.winner.isEmpty }
            .compactMap { tournament -> (year: Int, host: String, winner: String)? in
                guard let yr = Int(tournament.year) else { return nil }
                return (yr, tournament.hostCountry, tournament.winner)
            }
            .sorted { $0.year > $1.year }
    }

    // MARK: - Entity Extraction from Free Text

    /// Detect year mentions in a query string (e.g. "2014", "1998").
    func extractYear(from query: String) -> Int? {
        // swiftlint:disable force_try
        let pattern = try! NSRegularExpression(pattern: "\\b(19[3-9]\\d|20[0-2]\\d)\\b")
        // swiftlint:enable force_try
        let range = NSRange(query.startIndex..., in: query)
        let matches = pattern.matches(in: query, range: range)
        // Return the first 4-digit year found
        for match in matches {
            if let range = Range(match.range, in: query) {
                return Int(query[range])
            }
        }
        return nil
    }

    /// Extract team names from free-text query using the search index.
    func extractTeams(from query: String) -> [String] {
        db.searchIndex.extractTeams(from: query)
    }

    /// Combined search: detect teams + year, return everything relevant.
    func search(_ query: String) -> SearchResults {
        let teams = extractTeams(from: query)
        let year = extractYear(from: query)
        var matches = [HistoricalMatch]()

        if teams.count >= 2 {
            matches = self.matches(teamA: teams[0], teamB: teams[1], year: year)
        } else if teams.count == 1 {
            if let yr = year {
                matches = self.matches(team: teams[0]).filter { $0.year == yr }
            } else {
                matches = self.matches(team: teams[0])
            }
        } else if let yr = year {
            matches = self.matches(tournamentYear: yr)
        }

        let matchedTeams = db.teams.filter { team in
            teams.contains { $0 == team.teamName }
        }

        let matchedTournaments = year.flatMap { yr in
            db.tournaments.first { Int($0.year) == yr }
        }.map { [$0] } ?? []

        return SearchResults(
            matches: matches, teams: matchedTeams,
            tournaments: matchedTournaments,
            detectedYear: year, detectedTeams: teams
        )
    }

    // MARK: - Team Names

    /// All canonical team names for autocomplete / routing.
    var allTeamNames: [String] { db.searchIndex.allTeamNames }

    /// Resolve a possibly-variant team name to canonical form.
    func resolveTeamName(_ name: String) -> String? {
        db.searchIndex.resolve(name)
    }

    // MARK: - FIFA World Rankings

    /// Look up a team's FIFA World Ranking by name.
    /// Uses search index to resolve name variants.
    func ranking(for teamName: String) -> FIFARanking? {
        let resolved = resolveTeamName(teamName) ?? teamName
        return db.rankings.first { $0.team.lowercased() == resolved.lowercased() }
    }

    /// Top N ranked teams.
    func topRankings(limit: Int = 10) -> [FIFARanking] {
        Array(db.rankings.prefix(limit))
    }

    // MARK: - Formatted Context for AI Prompt

    /// Build a concise historical context string for a given match.
    func historicalContext(for match: (homeTeam: String, awayTeam: String)) -> String {
        var lines: [String] = []
        let home = match.homeTeam
        let away = match.awayTeam

        let h2h = headToHead(home, away)
        if h2h.hasHistory {
            let lastMatch = h2h.matches.sorted { $0.matchDate > $1.matchDate }.first!
            lines.append("Head-to-head in World Cups: \(h2h.teamAWins) wins for \(h2h.teamA), \(h2h.teamBWins) for \(h2h.teamB), \(h2h.draws) draws.")
            lines.append("Last meeting: \(lastMatch.matchDate) \(lastMatch.tournamentName) \u{2014} \(lastMatch.matchName) \(lastMatch.score).")
        } else {
            lines.append("\(home) and \(away) have never met in a World Cup.")
        }

        if let hist = teamHistory(home) {
            var hl = "\(home): \(hist.appearances) World Cup appearance(s)"
            if !hist.bestFinish.isEmpty { hl += ", best finish: \(hist.bestFinish)" }
            if let last = hist.lastResult { hl += ". Last match: \(last)" }
            lines.append(hl)
        } else {
            lines.append("\(home): Debut in 2026 \u{2014} first ever World Cup appearance.")
        }

        if let hist = teamHistory(away) {
            var hl = "\(away): \(hist.appearances) World Cup appearance(s)"
            if !hist.bestFinish.isEmpty { hl += ", best finish: \(hist.bestFinish)" }
            if let last = hist.lastResult { hl += ". Last match: \(last)" }
            lines.append(hl)
        } else {
            lines.append("\(away): Debut in 2026 \u{2014} first ever World Cup appearance.")
        }

        let winners = recentWinners(limit: 3)
        if !winners.isEmpty {
            let winnersStr = winners.map { "\($0.winner) (\($0.year))" }.joined(separator: ", ")
            lines.append("Recent champions: \(winnersStr).")
        }

        // FIFA World Rankings
        let homeRank = ranking(for: home)
        let awayRank = ranking(for: away)
        if let hr = homeRank {
            lines.append("FIFA Ranking: \(home) #\(hr.rank) (\(hr.points) pts, change \(hr.changeString))")
        }
        if let ar = awayRank {
            lines.append("FIFA Ranking: \(away) #\(ar.rank) (\(ar.points) pts, change \(ar.changeString))")
        }
        if let hr = homeRank, let ar = awayRank {
            let diff = abs(hr.rank - ar.rank)
            if diff > 0 {
                let higher = hr.rank < ar.rank ? home : away
                lines.append("Ranking difference: \(higher) ranked \(diff) positions higher.")
            }
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Helpers

    private func bestFinishName(from matches: [HistoricalMatch]) -> String {
        let stages = Set(matches.map { $0.stageName.lowercased() })
        if stages.contains("final") { return "Champion" }
        if stages.contains("third place match") || stages.contains("third place") { return "Third place" }
        if stages.contains("semi-finals") || stages.contains("semi final") { return "Semi-finals" }
        if stages.contains("quarter-finals") || stages.contains("quarter final") { return "Quarter-finals" }
        if stages.contains("round of 16") { return "Round of 16" }
        if stages.contains("second round") || stages.contains("group stage") { return "Group stage" }
        return ""
    }
}
