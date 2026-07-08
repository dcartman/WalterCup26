@preconcurrency import Foundation
import SwiftData

// MARK: - Match Repository
// Single source of truth: checks SwiftData cache first, fetches from ESPN when stale.
// Returns domain types (Match, MatchSummary, StandingsGroup) — never ESPN DTOs directly.

@MainActor
final class MatchRepository {

    private let espnService = ESPNService()

    // MARK: - Phase 2 bridge: ESPN raw caches for BracketBuilder
    // Populated only on live API fetch (not from SwiftData). Cleared at app restart.
    // Removed in Phase 3 when BracketBuilder migrates to domain types.
    private(set) var cachedESPNEvents: [ESPNEvent] = []
    private(set) var cachedESPNStandings: [ESPNStandingsGroup] = []

    // MARK: - Fetch Matches

    /// Always fetches fresh from ESPN, saves to SwiftData, and populates ESPN caches.
    /// Used by ViewModel on stale cache or refresh.
    func espnServiceFetchAndCache(context: ModelContext) async throws -> (matches: [Match], espnEvents: [ESPNEvent]) {
        let result = try await espnService.fetchMatchesAndEvents()
        cachedESPNEvents = result.events
        saveMatches(result.matches, context: context)
        return (matches: result.matches, espnEvents: result.events)
    }

    /// Returns matches from SwiftData if fresh, otherwise fetches from ESPN and saves.
    /// Also populates `cachedESPNEvents` on live fetch for BracketBuilder.
    func getMatches(context: ModelContext) async throws -> [Match] {
        let descriptor = FetchDescriptor<MatchRecord>()
        let records = (try? context.fetch(descriptor)) ?? []
        let age = records.compactMap { Date().timeIntervalSince($0.cachedAt) }.min() ?? .infinity

        if !records.isEmpty && age < CacheTTL.games {
            AppLog.info("Repo", "matches cache hit: \(records.count) records, \(Int(age))s old")
            return records.map { mapToDomain($0) }
        }

        AppLog.info("Repo", "matches cache miss/stale — fetching from ESPN")
        let result = try await espnService.fetchMatchesAndEvents()
        cachedESPNEvents = result.events
        saveMatches(result.matches, context: context)
        return result.matches
    }

    // MARK: - Fetch Match Summary

    /// Returns cached MatchSummary if fresh, otherwise fetches from ESPN and saves.
    func getMatchSummary(id: Int, context: ModelContext) async throws -> MatchSummary {
        let descriptor = FetchDescriptor<MatchSummaryRecord>(
            predicate: #Predicate { $0.matchId == id }
        )
        if let record = try? context.fetch(descriptor).first {
            let age = Date().timeIntervalSince(record.cachedAt)
            if age < CacheTTL.summaries {
                AppLog.info("Repo", "summary cache hit: match \(id), \(Int(age))s old")
                if let summary = mapSummaryToDomain(record) { return summary }
            }
        }

        AppLog.info("Repo", "summary cache miss/stale — fetching match \(id) from ESPN")
        let summary = try await espnService.fetchMatchSummary(id: id)
        saveMatchSummary(summary, context: context)
        return summary
    }

    // MARK: - Fetch Standings

    /// Returns standings from SwiftData if fresh, otherwise fetches from ESPN and saves.
    /// Also populates `cachedESPNStandings` on live fetch for BracketBuilder.
    func getStandings(context: ModelContext) async throws -> [StandingsGroup] {
        let descriptor = FetchDescriptor<StandingsGroupRecord>()
        let records = (try? context.fetch(descriptor)) ?? []
        let age = records.compactMap { Date().timeIntervalSince($0.cachedAt) }.min() ?? .infinity

        if !records.isEmpty && age < CacheTTL.standings {
            AppLog.info("Repo", "standings cache hit: \(records.count) groups, \(Int(age))s old")
            return records.map { mapToDomain($0) }
        }

        AppLog.info("Repo", "standings cache miss/stale — fetching from ESPN")
        let rawGroups = try await espnService.fetchStandingsRaw()  // [ESPNStandingsGroup]
        cachedESPNStandings = rawGroups
        let groups = rawGroups.map { espnService.mapToStandingsGroup($0) }
        saveStandings(groups, context: context)
        return groups
    }

    // MARK: - Delete

    func deleteMatchCache(context: ModelContext) {
        let descriptor = FetchDescriptor<MatchRecord>()
        if let records = try? context.fetch(descriptor) {
            records.forEach { context.delete($0) }
            try? context.save()
            AppLog.info("Repo", "match cache deleted")
        }
    }

    // MARK: - Save: Domain → SwiftData

    private func saveMatches(_ matches: [Match], context: ModelContext) {
        let descriptor = FetchDescriptor<MatchRecord>()
        let existing = (try? context.fetch(descriptor)) ?? []
        var byId = Dictionary(uniqueKeysWithValues: existing.map { ($0.matchId, $0) })
        let now = Date()

        for match in matches {
            let record: MatchRecord
            if let ex = byId[match.id] {
                record = ex
            } else {
                record = MatchRecord(matchId: match.id)
                context.insert(record)
                byId[match.id] = record
            }
            populateMatchRecord(record, from: match, cachedAt: now, context: context)
        }
        try? context.save()
        AppLog.info("Repo", "saved \(matches.count) match records")
    }

    private func saveMatchSummary(_ summary: MatchSummary, context: ModelContext) {
        let matchId = summary.match.id
        let descriptor = FetchDescriptor<MatchSummaryRecord>(
            predicate: #Predicate { $0.matchId == matchId }
        )
        let record: MatchSummaryRecord
        if let existing = try? context.fetch(descriptor).first {
            // Clear old children before replacing
            existing.events.forEach { context.delete($0) }
            existing.stats.forEach { context.delete($0) }
            existing.leaders.forEach { context.delete($0) }
            if let o = existing.odds { context.delete(o) }
            existing.newsItems.forEach { context.delete($0) }
            existing.teamForm.forEach { context.delete($0) }
            existing.events = []; existing.stats = []; existing.leaders = []
            existing.odds = nil; existing.newsItems = []; existing.teamForm = []
            record = existing
        } else {
            record = MatchSummaryRecord(matchId: matchId)
            context.insert(record)
        }
        record.cachedAt = Date()
        populateSummaryRecord(record, from: summary)
        try? context.save()
        AppLog.info("Repo", "saved summary for match \(matchId)")
    }

    private func saveStandings(_ groups: [StandingsGroup], context: ModelContext) {
        let descriptor = FetchDescriptor<StandingsGroupRecord>()
        let existing = (try? context.fetch(descriptor)) ?? []
        var byName = Dictionary(uniqueKeysWithValues: existing.map { ($0.groupName, $0) })
        let now = Date()

        for group in groups {
            let record: StandingsGroupRecord
            if let ex = byName[group.name] {
                ex.entries.forEach { context.delete($0) }
                ex.entries = []
                record = ex
            } else {
                record = StandingsGroupRecord(groupName: group.name)
                context.insert(record)
                byName[group.name] = record
            }
            record.cachedAt = now
            for entry in group.entries {
                let er = StandingsEntryRecord(
                    teamId: entry.teamId,
                    teamName: entry.team.name,
                    teamAbbrev: entry.team.abbreviation,
                    played: entry.played, wins: entry.wins,
                    draws: entry.draws, losses: entry.losses,
                    goalsFor: entry.goalsFor, goalsAgainst: entry.goalsAgainst,
                    goalDiff: entry.goalDiff, points: entry.points
                )
                record.entries.append(er)
            }
        }
        try? context.save()
        AppLog.info("Repo", "saved \(groups.count) standings groups")
    }

    // MARK: - Populate Helpers

    private func populateMatchRecord(_ record: MatchRecord, from match: Match, cachedAt: Date, context: ModelContext) {
        record.homeTeamId = match.homeTeamId
        record.homeTeamName = match.homeTeam
        record.homeTeamAbbrev = match.homeAbbrev
        record.homeTeamColor = match.homeColor
        record.awayTeamId = match.awayTeamId
        record.awayTeamName = match.awayTeam
        record.awayTeamAbbrev = match.awayAbbrev
        record.awayTeamColor = match.awayColor
        record.homeScore = match.homeScore
        record.awayScore = match.awayScore
        record.statusState = match.status.state == .post ? "post" :
                             match.status.state == .live ? "in" : "pre"
        record.statusText = match.status.text
        record.statusColor = match.status.color
        record.statusBgColor = match.status.backgroundColor
        record.venueId = match.venue.id
        record.venueName = match.venue.name
        record.venueCity = match.venue.city
        record.venueCountry = match.venue.country
        record.group = match.group
        record.kickoffISO = match.kickoffISO
        record.userLocalDate = match.userLocalDate
        record.userLocalTime = match.userLocalTime
        record.userLocalTime12h = match.userLocalTime12h
        record.cachedAt = cachedAt
        record.seasonType = match.seasonType

        // Replace scorers
        record.scorers.forEach { context.delete($0) }; record.scorers = []
        for s in match.homeScorers {
            record.scorers.append(ScorerRecord(playerName: s.playerName,
                minuteDisplay: s.minuteDisplay, timeValue: s.timeValue, isHome: true, isOwnGoal: false))
        }
        for s in match.awayScorers {
            record.scorers.append(ScorerRecord(playerName: s.playerName,
                minuteDisplay: s.minuteDisplay, timeValue: s.timeValue, isHome: false, isOwnGoal: false))
        }

        // Replace cards
        record.cards.forEach { context.delete($0) }; record.cards = []
        for card in match.homeCards {
            record.cards.append(CardRecord(playerName: card.playerName,
                minuteDisplay: card.minuteDisplay, timeValue: card.timeValue,
                isHome: true, cardType: card.cardType.rawValue))
        }
        for card in match.awayCards {
            record.cards.append(CardRecord(playerName: card.playerName,
                minuteDisplay: card.minuteDisplay, timeValue: card.timeValue,
                isHome: false, cardType: card.cardType.rawValue))
        }
    }

    private func populateSummaryRecord(_ record: MatchSummaryRecord, from summary: MatchSummary) {
        let isoFmt = ISO8601DateFormatter()
        isoFmt.formatOptions = [.withInternetDateTime]

        for (i, event) in summary.events.enumerated() {
            let er = MatchEventRecord(
                timeValue: event.timeValue,
                minuteDisplay: event.minuteDisplay,
                eventType: event.type.storageKey,
                teamId: event.teamId ?? 0,
                playerName: event.playerName,
                description: event.description,
                isHome: event.isHome,
                substitutionOutName: event.substitutionOutName,
                source: event.source.rawValue,
                wallclockISO: event.wallclockDate.map { isoFmt.string(from: $0) },
                phaseLabel: event.analysisPhaseLabel
            )
            _ = i  // suppress unused warning
            record.events.append(er)
        }
        for stat in summary.stats {
            record.stats.append(MatchStatRecord(
                statName: stat.name, displayName: stat.displayName,
                abbreviation: stat.abbreviation,
                homeValue: stat.homeValue, awayValue: stat.awayValue))
        }
        for leader in summary.leaders {
            record.leaders.append(MatchLeaderRecord(
                playerName: leader.playerName, teamName: leader.teamName,
                isHome: leader.isHome, statType: leader.statType, statValue: leader.statValue))
        }
        if let odds = summary.odds {
            let or2 = MatchOddsRecord()
            or2.provider = odds.provider; or2.homeWinOdds = odds.homeWinOdds
            or2.drawOdds = odds.drawOdds; or2.awayWinOdds = odds.awayWinOdds
            or2.homeWinPct = odds.homeWinPct; or2.drawPct = odds.drawPct
            or2.awayWinPct = odds.awayWinPct
            record.odds = or2
        }
        for item in summary.news {
            record.newsItems.append(MatchNewsRecord(
                headline: item.headline, description: item.description,
                publishedISO: item.publishedISO, isHomeTeam: item.isHomeTeam))
        }
        for form in summary.teamForm {
            for entry in form.entries {
                record.teamForm.append(TeamFormRecord(
                    teamId: form.teamId, isHome: form.isHome,
                    opponentName: entry.opponentName, result: entry.result,
                    score: entry.score, gameDate: entry.gameDate))
            }
        }
    }

    // MARK: - Map: SwiftData → Domain

    private func mapToDomain(_ record: MatchRecord) -> Match {
        let home = MatchTeam(id: record.homeTeamId, name: record.homeTeamName,
                             abbreviation: record.homeTeamAbbrev, color: record.homeTeamColor)
        let away = MatchTeam(id: record.awayTeamId, name: record.awayTeamName,
                             abbreviation: record.awayTeamAbbrev, color: record.awayTeamColor)
        let venue = MatchVenue(id: record.venueId, name: record.venueName,
                               city: record.venueCity, country: record.venueCountry)
        let state: MatchStatus.State = record.statusState == "post" ? .post :
                                       record.statusState == "in" ? .live : .pre
        _ = state
        let status = MatchStatus(text: record.statusText,
                                 color: record.statusColor,
                                 backgroundColor: record.statusBgColor)

        let homeScorers = record.scorers.filter(\.isHome)
            .sorted { $0.timeValue < $1.timeValue }
            .map { GoalScorer(playerName: $0.playerName,
                              minuteDisplay: $0.minuteDisplay, timeValue: $0.timeValue) }
        let awayScorers = record.scorers.filter { !$0.isHome }
            .sorted { $0.timeValue < $1.timeValue }
            .map { GoalScorer(playerName: $0.playerName,
                              minuteDisplay: $0.minuteDisplay, timeValue: $0.timeValue) }
        let homeCards = record.cards.filter(\.isHome)
            .sorted { $0.timeValue < $1.timeValue }
            .map { r -> CardEvent in
                let ct: CardEvent.CardType = r.cardType == "red" ? .red : .yellow
                return CardEvent(id: "\(record.matchId)-\(r.timeValue)-\(r.playerName)-h",
                                 playerName: r.playerName, minuteDisplay: r.minuteDisplay,
                                 timeValue: r.timeValue, cardType: ct)
            }
        let awayCards = record.cards.filter { !$0.isHome }
            .sorted { $0.timeValue < $1.timeValue }
            .map { r -> CardEvent in
                let ct: CardEvent.CardType = r.cardType == "red" ? .red : .yellow
                return CardEvent(id: "\(record.matchId)-\(r.timeValue)-\(r.playerName)-a",
                                 playerName: r.playerName, minuteDisplay: r.minuteDisplay,
                                 timeValue: r.timeValue, cardType: ct)
            }

        return Match(
            id: record.matchId, home: home, away: away,
            homeScore: record.homeScore, awayScore: record.awayScore,
            status: status, venue: venue, group: record.group,
            kickoffISO: record.kickoffISO,
            kickoffDate: parseISODate(record.kickoffISO),
            userLocalDate: record.userLocalDate,
            userLocalTime: record.userLocalTime,
            userLocalTime12h: record.userLocalTime12h,
            homeScorers: homeScorers, awayScorers: awayScorers,
            homeCards: homeCards, awayCards: awayCards,
            seasonType: record.seasonType
        )
    }

    private func mapSummaryToDomain(_ record: MatchSummaryRecord) -> MatchSummary? {
        // Reconstruct Match from the linked MatchRecord or return nil if not found
        // We don't store match fields in MatchSummaryRecord — we rebuild from MatchRecord.
        // For now: return nil (will cause re-fetch). Full implementation: fetch MatchRecord.
        // This is acceptable — summary cache is short-lived (2min).
        return nil   // TODO: reconstruct from linked MatchRecord in Phase 3
    }

    private func mapToDomain(_ record: StandingsGroupRecord) -> StandingsGroup {
        let entries = record.entries.map { e in
            StandingsEntry(
                teamId: e.teamId,
                team: StandingsTeam(id: e.teamId, name: e.teamName, abbreviation: e.teamAbbrev),
                played: e.played, wins: e.wins, draws: e.draws, losses: e.losses,
                goalsFor: e.goalsFor, goalsAgainst: e.goalsAgainst,
                goalDiff: e.goalDiff, points: e.points
            )
        }
        return StandingsGroup(id: record.groupName, name: record.groupName, entries: entries)
    }
}
