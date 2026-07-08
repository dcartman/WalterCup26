import Foundation

// MARK: - Roster Athlete
struct RosterAthlete: Codable, Sendable, Identifiable {
    let id: String
    let displayName: String
    let shortName: String
    let position: RosterPosition?
    let jersey: String?
    let age: Int?
    let height: Double?
    let weight: Double?
    let headshot: RosterImage?
    let flag: RosterImage?
    let injuries: [RosterInjury]?
    let statistics: RosterStatistics?
}

struct RosterPosition: Codable, Sendable {
    let name: String?
    let displayName: String?
    let abbreviation: String?
}

struct RosterImage: Codable, Sendable {
    let href: String?
    let alt: String?
}

struct RosterInjury: Codable, Sendable {
    let id: String?
    let status: String?
    let date: String?
    let type: String?
    let detail: String?
    let returnDate: String?
}

struct RosterStatistics: Codable, Sendable {
    let splits: RosterSplit?
}

struct RosterSplit: Codable, Sendable {
    let categories: [RosterStatCategory]?
}

struct RosterStatCategory: Codable, Sendable {
    let name: String?
    let displayName: String?
    let stats: [RosterStat]?
}

struct RosterStat: Codable, Sendable {
    let name: String
    let displayName: String?
    let shortDisplayName: String?
    let abbreviation: String?
    let value: Double?
    let displayValue: String?
    let description: String?
}

// MARK: - Schedule / Recent Form Models

struct TeamScheduleResponse: Codable, Sendable {
    let events: [ScheduleEvent]
}

struct ScheduleEvent: Codable, Sendable {
    let id: String
    let name: String
    let shortName: String?
    let date: String
    let competitions: [ScheduleCompetition]
}

struct ScheduleCompetition: Codable, Sendable {
    let competitors: [ScheduleCompetitor]
    let status: ScheduleStatus
}

struct ScheduleCompetitor: Codable, Sendable {
    let homeAway: String
    let winner: Bool?          // winner is on competitor, NOT inside score
    let team: ScheduleTeamRef
}

struct ScheduleTeamRef: Codable, Sendable {
    let id: Int
    let displayName: String?
    let abbreviation: String?

    // ESPN returns id as String — convert to Int
    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let idStr = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? "0"
        id = Int(idStr) ?? 0
        displayName  = try? c.decodeIfPresent(String.self, forKey: .displayName)
        abbreviation = try? c.decodeIfPresent(String.self, forKey: .abbreviation)
    }
    enum CodingKeys: CodingKey { case id, displayName, abbreviation }
}

struct ScheduleStatus: Codable, Sendable {
    let type: ScheduleStatusType
}

struct ScheduleStatusType: Codable, Sendable {
    let state: String
    let description: String?
}

// MARK: - Form Match (parsed)
struct FormMatch: Codable, Sendable {
    let opponent: String
    let score: String          // event.shortName, e.g. "MEX @ CZE"
    let isHome: Bool
    let won: Bool
    let isDraw: Bool           // neither competitor won
    let date: String
}

// MARK: - Roster Response
struct RosterResponse: Codable, Sendable {
    let athletes: [RosterAthlete]
}

// MARK: - Service

actor ESPNScheduleService {
    private let baseURL = "https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world/teams"

    func fetchRoster(teamId: Int) async throws -> [RosterAthlete] {
        let url = URL(string: "\(baseURL)/\(teamId)/roster")!
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(RosterResponse.self, from: data)
        return decoded.athletes
    }

    func fetchBothRosters(homeTeamId: Int, awayTeamId: Int) async throws -> (
        home: [RosterAthlete],
        away: [RosterAthlete]
    ) {
        async let home = fetchRoster(teamId: homeTeamId)
        async let away = fetchRoster(teamId: awayTeamId)
        return try await (home, away)
    }

    // MARK: - Schedule / Recent Form

    func fetchSchedule(teamId: Int) async throws -> [FormMatch] {
        let url = URL(string: "\(baseURL)/\(teamId)/schedule")!
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(TeamScheduleResponse.self, from: data)
        return decoded.events.compactMap { event -> FormMatch? in
            guard let comp = event.competitions.first else { return nil }
            // Only completed matches
            guard comp.status.type.state == "post" else { return nil }
            let home = comp.competitors.first { $0.homeAway == "home" }
            let away = comp.competitors.first { $0.homeAway == "away" }
            // ESPN schedule returns score as $ref link with no embedded values;
            // use competitor.winner directly and derive score from event.name
            guard let homeComp = home, let awayComp = away else { return nil }

            let isHome = (homeComp.team.id == teamId)
            let ourComp  = isHome ? homeComp : awayComp
            let theirComp = isHome ? awayComp : homeComp
            let won = ourComp.winner == true
            let isDraw = homeComp.winner != true && awayComp.winner != true
            let opponent = theirComp.team.displayName ?? theirComp.team.abbreviation ?? "?"
            // Score not embedded; use event.shortName as display (e.g. "MEX @ CZE")
            return FormMatch(
                opponent: opponent,
                score: event.shortName ?? "",
                isHome: isHome,
                won: won,
                isDraw: isDraw,
                date: event.date
            )
        }
        .sorted { $0.date > $1.date }
    }

    func fetchBothSchedules(homeTeamId: Int, awayTeamId: Int) async throws -> (
        home: [FormMatch],
        away: [FormMatch]
    ) {
        async let home = fetchSchedule(teamId: homeTeamId)
        async let away = fetchSchedule(teamId: awayTeamId)
        return try await (home, away)
    }
}
