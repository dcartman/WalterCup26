@preconcurrency import Foundation
import SwiftData

// MARK: - Roster Repository
// Normalized SwiftData cache for team rosters. Returns domain RosterAthlete objects.

@MainActor
final class RosterRepository {

    private let scheduleService = ESPNScheduleService()

    // MARK: - Fetch Roster

    func getRoster(teamId: Int, context: ModelContext) async throws -> [RosterAthlete] {
        let descriptor = FetchDescriptor<RosterRecord>(
            predicate: #Predicate { $0.teamId == teamId }
        )
        if let record = try? context.fetch(descriptor).first {
            let age = Date().timeIntervalSince(record.cachedAt)
            if age < CacheTTL.rosters {
                AppLog.info("RosterRepo", "cache hit: team \(teamId), \(record.athletes.count) players, \(Int(age))s old")
                return record.athletes.map { mapToDomain($0) }
            }
        }

        AppLog.info("RosterRepo", "cache miss/stale — fetching team \(teamId)")
        let athletes = try await scheduleService.fetchRoster(teamId: teamId)
        save(athletes, teamId: teamId, context: context)
        return athletes
    }

    // MARK: - Save

    private func save(_ athletes: [RosterAthlete], teamId: Int, context: ModelContext) {
        let descriptor = FetchDescriptor<RosterRecord>(
            predicate: #Predicate { $0.teamId == teamId }
        )
        let record: RosterRecord
        if let existing = try? context.fetch(descriptor).first {
            existing.athletes.forEach { context.delete($0) }
            existing.athletes = []
            record = existing
        } else {
            record = RosterRecord(teamId: teamId)
            context.insert(record)
        }
        record.cachedAt = Date()
        for athlete in athletes {
            record.athletes.append(AthleteRecord(from: athlete))
        }
        try? context.save()
        AppLog.info("RosterRepo", "saved \(athletes.count) athletes for team \(teamId)")
    }

    // MARK: - Map: AthleteRecord → RosterAthlete

    func mapToDomain(_ record: AthleteRecord) -> RosterAthlete {
        RosterAthlete(
            id: record.athleteId,
            displayName: record.displayName,
            shortName: record.shortName,
            position: buildPosition(record),
            jersey: record.jersey,
            age: record.age,
            height: record.heightInches,
            weight: record.weightPounds,
            headshot: record.headshotURL.map { RosterImage(href: $0, alt: nil) },
            flag: record.flagURL.map { RosterImage(href: $0, alt: nil) },
            injuries: buildInjuries(record),
            statistics: buildStatistics(record)
        )
    }

    private func buildPosition(_ r: AthleteRecord) -> RosterPosition? {
        guard r.positionAbbrev != nil || r.positionName != nil else { return nil }
        return RosterPosition(name: r.positionName,
                              displayName: r.positionDisplayName,
                              abbreviation: r.positionAbbrev)
    }

    private func buildInjuries(_ r: AthleteRecord) -> [RosterInjury]? {
        guard let status = r.injuryStatus else { return nil }
        return [RosterInjury(id: nil, status: status, date: nil,
                             type: nil, detail: r.injuryDetail, returnDate: nil)]
    }

    private func buildStatistics(_ r: AthleteRecord) -> RosterStatistics? {
        var stats: [RosterStat] = []
        func add(_ name: String, _ disp: String, _ abbr: String, _ val: Int?) {
            guard let v = val else { return }
            stats.append(RosterStat(name: name, displayName: disp, shortDisplayName: abbr,
                                    abbreviation: abbr, value: Double(v),
                                    displayValue: "\(v)", description: nil))
        }
        add("gamesPlayed",  "Games Played", "GP", r.statsAppearances)
        add("goals",        "Goals",        "G",  r.statsGoals)
        add("assists",      "Assists",      "A",  r.statsAssists)
        add("yellowCards",  "Yellow Cards", "YC", r.statsYellowCards)
        add("redCards",     "Red Cards",    "RC", r.statsRedCards)
        guard !stats.isEmpty else { return nil }
        let category = RosterStatCategory(name: "general", displayName: "General", stats: stats)
        return RosterStatistics(splits: RosterSplit(categories: [category]))
    }
}
