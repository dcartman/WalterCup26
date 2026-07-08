import Foundation

// MARK: - ESPNService: MatchDataSource Conformance (Phase 3)
// ESPNService now formally conforms to MatchDataSource.
// Swap ESPN for any other MatchDataSource without touching ViewModel or Views.

extension ESPNService: MatchDataSource {

    // MatchDataSource.fetchStandings() — returns domain type
    func fetchStandings() async throws -> [StandingsGroup] {
        let raw = try await fetchStandingsRaw()
        AppLog.info("ESPN", "fetchStandings (domain): \(raw.count) groups")
        return raw.map { mapToStandingsGroup($0) }
    }
}  // end MatchDataSource conformance

extension ESPNService {

    // MARK: - Public: Domain-returning methods

    /// Fetches all matches, returning both domain models AND raw ESPN events.
    /// Raw events are a Phase 2 bridge for BracketBuilder (removed in Phase 3).
    func fetchMatchesAndEvents() async throws -> (matches: [Match], events: [ESPNEvent]) {
        async let groupStage = fetchScoreboard(from: "20260611", to: "20260627")
        async let bracket = fetchScoreboard(from: "20260628", to: "20260719")
        let (gsEvents, brEvents) = try await (groupStage, bracket)
        let events = gsEvents + brEvents
        let stadiumMap = buildStadiumMap(from: events)
        AppLog.info("ESPN", "fetchMatchesAndEvents: \(events.count) events")
        return (events.map { mapToMatch($0, stadiumMap: stadiumMap) }, events)
    }

    /// Fetches all matches, returns domain Match array only.
    func fetchMatches() async throws -> [Match] {
        try await fetchMatchesAndEvents().matches
    }

    /// Fetches full match summary, returns domain MatchSummary.
    /// Uses label `id:` to distinguish from backward-compat `fetchMatchSummary(eventId:)`.
    func fetchMatchSummary(id: Int) async throws -> MatchSummary {
        let raw = try await fetchMatchSummaryESPNRaw(eventId: id)
        return mapToMatchSummary(raw)
    }

    // MARK: - Mapping: ESPNEvent → Match

    nonisolated func mapToMatch(_ event: ESPNEvent, stadiumMap: [String: StadiumInfo]) -> Match {
        guard let comp = event.competitions.first else {
            return emptyMatch(id: event.id, date: event.date)
        }
        return mapCompetitionToMatch(comp, stadiumMap: stadiumMap, seasonType: event.season.type)
    }

    // MARK: - Mapping: ESPNMatchSummary → MatchSummary

    nonisolated func mapToMatchSummary(_ summary: ESPNMatchSummary) -> MatchSummary {
        let comp = summary.header.competitions.first
        let homeComp = comp?.competitors?.first { $0.homeAway == "home" }
        let awayComp = comp?.competitors?.first { $0.homeAway == "away" }
        let homeId = homeComp?.team.id ?? 0
        let awayId = awayComp?.team.id ?? 0

        let gv = summary.gameInfo.venue
        let venue = MatchVenue(
            id: gv.id, name: gv.fullName,
            city: gv.address.city, country: gv.address.country
        )
        let dateStr = comp?.date ?? ""
        let dateInfo = formatUserDateTime(fromISO: dateStr)
        let status = comp.map { matchStatus(from: $0) }
            ?? MatchStatus(text: "", color: "#1a1a1a", backgroundColor: nil)

        let match = Match(
            id: comp?.id ?? summary.header.id,
            home: MatchTeam(
                id: homeId,
                name: homeComp?.team.displayName ?? "?",
                abbreviation: homeComp?.team.abbreviation ?? "?",
                color: homeComp?.team.color
            ),
            away: MatchTeam(
                id: awayId,
                name: awayComp?.team.displayName ?? "?",
                abbreviation: awayComp?.team.abbreviation ?? "?",
                color: awayComp?.team.color
            ),
            homeScore: homeComp?.score ?? "?",
            awayScore: awayComp?.score ?? "?",
            status: status,
            venue: venue,
            group: extractGroup(from: comp?.altGameNote),
            kickoffISO: dateStr,
            kickoffDate: parseISODate(dateStr),
            userLocalDate: dateInfo?.date,
            userLocalTime: dateInfo?.time24,
            userLocalTime12h: dateInfo?.time12h,
            homeScorers: extractScorers(from: comp?.details, forTeamId: homeId),
            awayScorers: extractScorers(from: comp?.details, forTeamId: awayId),
            homeCards: extractCards(from: comp?.details, forTeamId: homeId),
            awayCards: extractCards(from: comp?.details, forTeamId: awayId),
            seasonType: summary.header.season.type
        )

        let events = buildUnifiedEvents(
            details: comp?.details,
            keyEvents: summary.keyEvents,
            commentary: summary.commentary,
            homeTeamId: homeId,
            awayTeamId: awayId
        )

        return MatchSummary(
            match: match,
            events: events,
            stats: buildStats(from: summary.boxscore),
            leaders: mapToLeaders(summary.leaders, homeTeamId: homeId),
            odds: summary.pickcenter.first.map { mapToOdds($0) },
            news: mapToNews(summary.news),
            teamForm: mapToTeamForm(summary.lastFiveGames, homeTeamId: homeId),
            attendance: summary.gameInfo.attendance,
            officials: summary.gameInfo.officials?.map {
                MatchOfficial(fullName: $0.fullName, role: $0.position.displayName)
            } ?? []
        )
    }

    // MARK: - Mapping: ESPNStandingsGroup → StandingsGroup

    nonisolated func mapToStandingsGroup(_ group: ESPNStandingsGroup) -> StandingsGroup {
        let entries = (group.standings?.entries ?? []).map { entry -> StandingsEntry in
            func sv(_ name: String) -> Int {
                Int(entry.stats?.first { $0.name == name }?.displayValue ?? "0") ?? 0
            }
            return StandingsEntry(
                teamId: entry.team.id,
                team: StandingsTeam(
                    id: entry.team.id,
                    name: entry.team.displayName,
                    abbreviation: entry.team.abbreviation
                ),
                played: sv("gamesPlayed"),
                wins: sv("wins"),
                draws: sv("ties"),
                losses: sv("losses"),
                goalsFor: sv("pointsFor"),
                goalsAgainst: sv("pointsAgainst"),
                goalDiff: sv("pointDifferential"),
                points: sv("points")
            )
        }
        return StandingsGroup(id: group.id, name: group.name, entries: entries)
    }

    // MARK: - Private Helpers

    nonisolated private func mapCompetitionToMatch(
        _ comp: ESPNCompetition,
        stadiumMap: [String: StadiumInfo],
        seasonType: Int = 0
    ) -> Match {
        let homeComp = comp.competitors?.first { $0.homeAway == "home" }
        let awayComp = comp.competitors?.first { $0.homeAway == "away" }
        let homeId = homeComp?.team.id ?? 0
        let awayId = awayComp?.team.id ?? 0

        let venue: MatchVenue
        if let v = comp.venue {
            let info = stadiumMap[String(v.id)]
            venue = MatchVenue(
                id: v.id,
                name: info?.fullName ?? v.fullName,
                city: info?.city ?? v.address.city,
                country: info?.country ?? v.address.country
            )
        } else {
            venue = MatchVenue(id: nil, name: "TBD", city: nil, country: nil)
        }

        let dateInfo = formatUserDateTime(fromISO: comp.date)
        return Match(
            id: comp.id,
            home: MatchTeam(
                id: homeId,
                name: homeComp?.team.displayName ?? "?",
                abbreviation: homeComp?.team.abbreviation ?? "?",
                color: homeComp?.team.color
            ),
            away: MatchTeam(
                id: awayId,
                name: awayComp?.team.displayName ?? "?",
                abbreviation: awayComp?.team.abbreviation ?? "?",
                color: awayComp?.team.color
            ),
            homeScore: homeComp?.score ?? "?",
            awayScore: awayComp?.score ?? "?",
            status: matchStatus(from: comp),
            venue: venue,
            group: extractGroup(from: comp.altGameNote),
            kickoffISO: comp.date,
            kickoffDate: parseISODate(comp.date),
            userLocalDate: dateInfo?.date,
            userLocalTime: dateInfo?.time24,
            userLocalTime12h: dateInfo?.time12h,
            homeScorers: extractScorers(from: comp.details, forTeamId: homeId),
            awayScorers: extractScorers(from: comp.details, forTeamId: awayId),
            homeCards: extractCards(from: comp.details, forTeamId: homeId),
            awayCards: extractCards(from: comp.details, forTeamId: awayId),
            seasonType: seasonType
        )
    }

    nonisolated private func mapToLeaders(
        _ leaders: [ESPNStatTeamLeaders],
        homeTeamId: Int
    ) -> [MatchLeader] {
        leaders.flatMap { teamLeaders -> [MatchLeader] in
            let isHome = teamLeaders.team.id == homeTeamId
            return teamLeaders.leaders.compactMap { statLeader -> MatchLeader? in
                guard let first = statLeader.leaders.first else { return nil }
                return MatchLeader(
                    playerName: first.athlete.shortName ?? first.athlete.displayName ?? "?",
                    teamName: teamLeaders.team.displayName,
                    isHome: isHome,
                    statType: statLeader.displayName,
                    statValue: first.displayValue
                )
            }
        }
    }

    nonisolated private func mapToOdds(_ pc: ESPNPickCenter) -> MatchOdds {
        let hml = pc.homeTeamOdds.moneyLine
        let aml = pc.awayTeamOdds.moneyLine
        return MatchOdds(
            homeWinOdds: hml > 0 ? "+\(hml)" : "\(hml)",
            drawOdds: pc.details.isEmpty ? nil : pc.details,
            awayWinOdds: aml > 0 ? "+\(aml)" : "\(aml)",
            homeWinPct: nil, drawPct: nil, awayWinPct: nil, provider: nil
        )
    }

    nonisolated private func mapToNews(_ news: ESPNNews) -> [MatchNewsItem] {
        news.articles?.map { article in
            MatchNewsItem(
                headline: article.headline,
                description: article.description,
                publishedISO: article.published,
                isHomeTeam: nil
            )
        } ?? []
    }

    nonisolated private func mapToTeamForm(
        _ lastFive: [ESPNLastFiveGames],
        homeTeamId: Int
    ) -> [TeamForm] {
        lastFive.map { lfg in
            let entries = lfg.events.map { event in
                FormEntry(
                    opponentName: event.opponent.displayName,
                    result: event.gameResult ?? "",
                    score: event.score,
                    gameDate: event.gameDate
                )
            }
            return TeamForm(teamId: lfg.team.id, isHome: lfg.team.id == homeTeamId, entries: entries)
        }
    }

    nonisolated private func emptyMatch(id: Int, date: String) -> Match {
        Match(
            id: id,
            home: MatchTeam(id: 0, name: "?", abbreviation: "?", color: nil),
            away: MatchTeam(id: 0, name: "?", abbreviation: "?", color: nil),
            homeScore: "?", awayScore: "?",
            status: MatchStatus(text: "", color: "#1a1a1a", backgroundColor: nil),
            venue: MatchVenue(id: nil, name: "TBD", city: nil, country: nil),
            group: "", kickoffISO: date, kickoffDate: nil,
            userLocalDate: nil, userLocalTime: nil, userLocalTime12h: nil,
            homeScorers: [], awayScorers: [], homeCards: [], awayCards: [],
            seasonType: 0
        )
    }
}
