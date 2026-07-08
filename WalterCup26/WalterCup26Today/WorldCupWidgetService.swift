import Foundation
import WidgetKit

// MARK: - Logger

enum WGLog {
    static func debug(_ tag: String, _ msg: Any) { print("[DBUG][\(tag)] \(msg)") }
    static func info(_ tag: String, _ msg: Any)  { print("[INFO][\(tag)] \(msg)") }
    static func warning(_ tag: String, _ msg: Any) { print("[WARN][\(tag)] \(msg)") }
    static func error(_ tag: String, _ msg: Any) { print("[ERR!][\(tag)] \(msg)") }
}

// MARK: - Widget Game Model

struct WidgetGame: Identifiable, Equatable, Sendable, Codable {
    let id: String
    let homeTeam: String
    let awayTeam: String
    let homeScore: String
    let awayScore: String
    let statusText: String
    let stadiumName: String
}

// MARK: - ESPN Models (minimal, widget-only copy)

private struct WGScoreboardResponse: Decodable {
    let events: [WGEvent]
}

private struct WGEvent: Decodable {
    let id: String
    let date: String
    let competitions: [WGCompetition]
}

private struct WGCompetition: Decodable {
    let date: String
    let status: WGStatus
    let venue: WGVenue?
    let competitors: [WGCompetitor]
}

private struct WGStatus: Decodable {
    let displayClock: String?
    let type: WGStatusType
}

private struct WGStatusType: Decodable {
    let state: String
    let detail: String
    let shortDetail: String
    let completed: Bool?
}

private struct WGVenue: Decodable {
    let fullName: String?
    let address: WGAddress?
}

private struct WGAddress: Decodable {
    let city: String?
}

private struct WGCompetitor: Decodable {
    let homeAway: String
    let score: String?
    let team: WGTeam
}

private struct WGTeam: Decodable {
    let displayName: String
}

// MARK: - Date Formatting

private func formatWidgetTime(fromISO iso: String) -> String {
    let isoF = ISO8601DateFormatter()
    isoF.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    guard let date = isoF.date(from: iso) ?? {
        let isoForm = ISO8601DateFormatter()
        isoForm.formatOptions = [.withInternetDateTime]
        return isoForm.date(from: iso)
    }() else { return "?" }

    let df = DateFormatter()
    df.locale = Locale.current
    df.dateFormat = "MM/dd"
    let dateStr = df.string(from: date)
    df.dateFormat = "hh:mm a"
    let timeStr = df.string(from: date)
    return "\(dateStr) \(timeStr)"
}

private func matchStatus(from competition: WGCompetition) -> String {
    let st = competition.status.type
    switch st.state {
    case "pre":
        return "\u{1F550} \(formatWidgetTime(fromISO: competition.date))"
    case "in":
        let clock = competition.status.displayClock ?? "Live"
        return "\u{1F534} \(clock)"
    case "post":
        let detail = st.detail.isEmpty ? st.shortDetail : st.detail
        return "\u{2705} \(detail)"
    default:
        return st.shortDetail
    }
}

// MARK: - API Client

actor WGAPIClient {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        self.session = URLSession(configuration: config)
    }

    func fetchTodayGames() async throws -> [WidgetGame] {
        let todayStr = dateStringForAPI(Date())
        let url = URL(string: "https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world/scoreboard?dates=\(todayStr)")!
        WGLog.info("Widget", "fetching: \(url.absoluteString)")

        let (data, _) = try await session.data(from: url)
        let response = try JSONDecoder().decode(WGScoreboardResponse.self, from: data)
        WGLog.info("Widget", "got \(response.events.count) events")

        let today = Date()
        let df = DateFormatter()
        df.locale = Locale.current
        df.dateFormat = "MM/dd"
        let todayStrCompare = df.string(from: today)

        return response.events.compactMap { event -> WidgetGame? in
            guard let comp = event.competitions.first else { return nil }
            let home = comp.competitors.first { $0.homeAway == "home" }
            let away = comp.competitors.first { $0.homeAway == "away" }
            guard let homeTeam = home, let awayTeam = away else { return nil }

            let statusText = matchStatus(from: comp)
            let stadium = comp.venue?.fullName ?? (comp.venue?.address?.city ?? "")

            return WidgetGame(
                id: event.id,
                homeTeam: homeTeam.team.displayName,
                awayTeam: awayTeam.team.displayName,
                homeScore: homeTeam.score ?? "?",
                awayScore: awayTeam.score ?? "?",
                statusText: statusText,
                stadiumName: stadium
            )
        }
    }

    private func dateStringForAPI(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd"
        return df.string(from: date)
    }
}
