import Foundation

// MARK: - ESPN API Service Actor

actor ESPNService {
    private let session: URLSession
    private let decoder = JSONDecoder()

    static let baseURL = "https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world"
    static let standingsURL = "https://site.api.espn.com/apis/v2/sports/soccer/fifa.world/standings"

    struct MatchSummaryData: Sendable {
        let header: ESPNSummaryHeader?
        let venue: ESPNVenue?
        let boxscore: ESPNBoxscore?
        let lastFiveGames: [ESPNLastFiveGames]?
        let keyEvents: [ESPNKeyEvent]?
        let commentary: [ESPNCommentary]?
        let leaders: [ESPNStatTeamLeaders]?
        let pickcenter: [ESPNPickCenter]?
        let news: ESPNNews?
    }

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
        AppLog.info("ESPN", "service initialized")
    }

    // MARK: - Fetch Scoreboard (all events)

    /// Fetches scoreboard for a date range. Returns raw ESPNEvent array.
    /// Tries full date range first, falls back to all events.
    func fetchScoreboard(from startDate: String, to endDate: String) async throws -> [ESPNEvent] {
        let dateParam = "\(startDate)-\(endDate)"
        let url = URL(string: "\(Self.baseURL)/scoreboard?dates=\(dateParam)")!
        AppLog.info("ESPN", "fetching scoreboard range \(dateParam)")
        return try await fetchAllEvents(url: url)
    }

    /// Fetches scoreboard for a single day.
    func fetchScoreboard(date: String) async throws -> [ESPNEvent] {
        let url = URL(string: "\(Self.baseURL)/scoreboard?dates=\(date)")!
        return try await fetchAllEvents(url: url)
    }

    /// Fetches all events from scoreboard (no date filter).
    func fetchAllScoreboard() async throws -> [ESPNEvent] {
        let url = URL(string: "\(Self.baseURL)/scoreboard")!
        return try await fetchAllEvents(url: url)
    }

    // MARK: - Fetch Standings

    /// Internal ESPN-typed standings (used by MatchRepository).
    func fetchStandingsRaw() async throws -> [ESPNStandingsGroup] {
        guard let url = URL(string: Self.standingsURL) else {
            throw ServiceError.network("Invalid standings URL")
        }
        AppLog.info("ESPN", "fetching standings")
        let data = try await retryRequest(URLRequest(url: url), attempts: 2)
        let response = try decoder.decode(ESPNStandings.self, from: data)
        AppLog.info("ESPN", "standings received: \(response.children?.count ?? 0) groups")
        return response.children ?? []
    }

    // MARK: - Fetch Match Summary

    /// Internal: fetches raw ESPN summary response (all fields).
    /// Internal access so ESPNService+MatchDataSource extension can call it.
    func fetchMatchSummaryESPNRaw(eventId: Int) async throws -> ESPNMatchSummary {
        let url = URL(string: "\(Self.baseURL)/summary?event=\(eventId)")!
        let data = try await retryRequest(URLRequest(url: url), attempts: 2)
        let response = try decoder.decode(ESPNMatchSummary.self, from: data)
        let detail = response.header.competitions.first?.status.type.detail ?? "nil"
        AppLog.debug("ESPN", "summary for \(eventId): \(detail)")
        return response
    }

    /// Backward-compat ESPN-typed result — still used by MatchDetailView in Phase 1.
    /// Replaced by fetchMatchSummary(id:) in Phase 3.
    func fetchMatchSummary(eventId: Int) async throws -> MatchSummaryData {
        let response = try await fetchMatchSummaryESPNRaw(eventId: eventId)
        return MatchSummaryData(
            header: response.header,
            venue: response.gameInfo.venue,
            boxscore: response.boxscore,
            lastFiveGames: response.lastFiveGames,
            keyEvents: response.keyEvents,
            commentary: response.commentary,
            leaders: response.leaders,
            pickcenter: response.pickcenter,
            news: response.news
        )
    }

    // MARK: - Internal

    private func fetchAllEvents(url: URL) async throws -> [ESPNEvent] {
        let request = URLRequest(url: url)
        let data = try await retryRequest(request, attempts: 3)
        let response = try decoder.decode(ESPNScoreboard.self, from: data)
        AppLog.info("ESPN", "scoreboard: \(response.events.count) events")
        return response.events
    }

    // MARK: - HTTP

    private func retryRequest(_ request: URLRequest, attempts: Int) async throws -> Data {
        var lastError: Error?
        for attempt in 1...attempts {
            AppLog.debug("ESPN", "attempt \(attempt)/\(attempts): \(request.url?.absoluteString ?? "nil")")
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw ServiceError.network("No HTTP response")
                }
                let preview = String(data: data.prefix(200), encoding: .utf8) ?? "<non-utf8>"
                AppLog.debug("ESPN", "status=\(http.statusCode) body=\(preview)")

                if http.statusCode == 429 { throw ServiceError.rateLimited }
                if http.statusCode >= 400 {
                    let msg = HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
                    throw ServiceError.network("HTTP \(http.statusCode): \(msg)")
                }
                AppLog.debug("ESPN", "succeeded attempt \(attempt), \(data.count) bytes")
                return data
            } catch {
                lastError = error
                if attempt < attempts {
                    AppLog.debug("ESPN", "retrying in 2s... error=\(error.localizedDescription)")
                    try await Task.sleep(for: .seconds(2))
                }
            }
        }
        throw lastError ?? ServiceError.network("Request failed")
    }
}
