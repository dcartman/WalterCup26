import Foundation

// MARK: - Historical Match

struct HistoricalMatch: Codable, Sendable {
    let tournamentId: String
    let tournamentName: String
    let matchId: String
    let matchName: String
    let stageName: String
    let groupName: String
    let matchDate: String
    let matchTime: String
    let stadiumName: String
    let cityName: String
    let countryName: String
    let homeTeamName: String
    let awayTeamName: String
    let homeTeamScore: String
    let awayTeamScore: String
    let score: String
    let result: String
    let homeTeamWin: String
    let awayTeamWin: String
    let draw: String
    let extraTime: String
    let penaltyShootout: String
    let homeTeamScorePenalties: String
    let awayTeamScorePenalties: String
    let knockoutStage: String

    enum CodingKeys: String, CodingKey {
        case tournamentId = "tournament_id"
        case tournamentName = "tournament_name"
        case matchId = "match_id"
        case matchName = "match_name"
        case stageName = "stage_name"
        case groupName = "group_name"
        case matchDate = "match_date"
        case matchTime = "match_time"
        case stadiumName = "stadium_name"
        case cityName = "city_name"
        case countryName = "country_name"
        case homeTeamName = "home_team_name"
        case awayTeamName = "away_team_name"
        case homeTeamScore = "home_team_score"
        case awayTeamScore = "away_team_score"
        case score
        case result
        case homeTeamWin = "home_team_win"
        case awayTeamWin = "away_team_win"
        case draw
        case extraTime = "extra_time"
        case penaltyShootout = "penalty_shootout"
        case homeTeamScorePenalties = "home_team_score_penalties"
        case awayTeamScorePenalties = "away_team_score_penalties"
        case knockoutStage = "knockout_stage"
    }

    /// Year extracted from match_date (first 4 chars).
    var year: Int { Int(matchDate.prefix(4)) ?? 0 }

    /// True if this match involved the given team (home or away).
    func involves(team name: String) -> Bool {
        homeTeamName == name || awayTeamName == name
    }
}

// MARK: - Historical Team

struct HistoricalTeam: Codable, Sendable {
    let teamName: String
    let teamCode: String
    let federationName: String
    let regionName: String

    enum CodingKeys: String, CodingKey {
        case teamName = "team_name"
        case teamCode = "team_code"
        case federationName = "federation_name"
        case regionName = "region_name"
    }
}

// MARK: - Historical Tournament

struct HistoricalTournament: Codable, Sendable {
    let tournamentId: String
    let tournamentName: String
    let year: String
    let hostCountry: String
    let winner: String

    enum CodingKeys: String, CodingKey {
        case tournamentId = "tournament_id"
        case tournamentName = "tournament_name"
        case year
        case hostCountry = "host_country"
        case winner
    }
}

// MARK: - Team Name Resolver

/// Maps historical team name variants to canonical names.
/// Loads bundled mapping and builds a full search index from teams.json.
struct TeamSearchIndex: Sendable {
    private let canonical: [String: String]  // lowercase variant → canonical name
    private let allNames: [String]

    init(teams: [HistoricalTeam], mapping: [String: String]) {
        var canon = [String: String]()
        // Seed with identity mappings for all known teams
        for team in teams {
            let normalized = team.teamName.lowercased()
            canon[normalized] = team.teamName
        }
        // Apply manual mappings (e.g. "Korea Republic" → "South Korea")
        for (variant, canonicalName) in mapping {
            canon[variant.lowercased()] = canonicalName
            // Also add code-based lookups
            if let code = teams.first(where: { $0.teamName == canonicalName })?.teamCode.lowercased() {
                canon[code] = canonicalName
            }
        }
        // Add inverted mappings for coverage
        for (variant, canonicalName) in mapping {
            let resolved = canon[canonicalName.lowercased()] ?? canonicalName
            canon[variant.lowercased()] = resolved
        }
        self.canonical = canon
        self.allNames = Array(Set(canon.values)).sorted()
    }

    /// Resolve any name variant to its canonical team name.
    func resolve(_ name: String) -> String? {
        let lowered = name.lowercased().trimmingCharacters(in: .whitespaces)
        // Direct hit
        if let match = canonical[lowered] { return match }
        // Prefix match (handles partial names like "Korea" → "South Korea")
        for (variant, name) in canonical {
            if lowered.hasPrefix(variant) || variant.hasPrefix(lowered) { return name }
        }
        // Substring match (handles "United States" vs "USA" in text)
        // Only use this if the input is short (likely a team name, not prose)
        if lowered.count < 30 && !lowered.contains(" ") {
            for (variant, name) in canonical {
                if variant.contains(lowered) || lowered.contains(variant) {
                    return name
                }
            }
        }
        return nil
    }

    /// Extract all team names found in a free-text query string.
    func extractTeams(from query: String) -> [String] {
        let lowered = query.lowercased()
        var found = [String]()
        // Sort by length descending so "South Korea" matches before "Korea"
        let sorted = canonical.keys.sorted { $0.count > $1.count }
        for variant in sorted where lowered.contains(variant) {
            found.append(canonical[variant]!)
        }
        // Deduplicate while preserving order
        var seen = Set<String>()
        return found.filter { seen.insert($0).inserted }
    }

    /// All canonical team names for UI / routing reference.
    var allTeamNames: [String] { allNames }
}

// MARK: - Team Statistics

struct TeamStats: Sendable {
    let teamName: String
    let totalMatches: Int
    let totalWins: Int
    let totalDraws: Int
    let totalLosses: Int
    let goalsFor: Int
    let goalsAgainst: Int
    let biggestWin: String?    // e.g. "Hungary 10-1 El Salvador (1982)"
    let biggestLoss: String?   // e.g. "Brazil 1-7 Germany (2014)"
}

// MARK: - Team World Cup History

struct TeamWorldCupHistory: Sendable {
    let teamName: String
    let appearances: Int
    let bestFinish: String
    let lastThreeTournaments: [(year: Int, stage: String)]
    let lastResult: String?
    let totalWins: Int
    let totalLosses: Int
    let totalDraws: Int
}

// MARK: - Head-to-Head

struct HeadToHeadRecord: Sendable {
    let teamA: String
    let teamB: String
    let matches: [HistoricalMatch]
    let teamAWins: Int
    let teamBWins: Int
    let draws: Int

    var hasHistory: Bool { !matches.isEmpty }
}

// MARK: - Search Results

struct SearchResults: Sendable {
    let matches: [HistoricalMatch]
    let teams: [HistoricalTeam]
    let tournaments: [HistoricalTournament]
    let detectedYear: Int?
    let detectedTeams: [String]
}

// MARK: - FIFA World Ranking

struct FIFARanking: Codable, Sendable {
    let rank: Int
    let team: String
    let change: Int
    let points: Double

    var changeString: String {
        if change > 0 { return "+\(change)" }
        if change < 0 { return "\(change)" }
        return "0"
    }
}

// MARK: - Historical Database (bundled JSON)

/// Singleton that loads historical World Cup data from bundled JSON files.
/// All data is immutable after init — thread-safe by design.
struct HistoricalDatabase: Sendable {
    static let shared = HistoricalDatabase()

    let matches: [HistoricalMatch]
    let teams: [HistoricalTeam]
    let tournaments: [HistoricalTournament]
    let rankings: [FIFARanking]
    let searchIndex: TeamSearchIndex

    private init() {
        let bundle = Bundle.main
        let decoder = JSONDecoder()
        let emptyData = Data("[]".utf8)

        func load<T: Decodable>(_ filename: String) -> T {
            guard let url = bundle.url(forResource: filename, withExtension: "json", subdirectory: "Data/historical") ?? bundle.url(forResource: filename, withExtension: "json") else {
                AppLog.warning("Data", "\(filename).json not found in bundle")
                // swiftlint:disable force_cast
                return (try? decoder.decode(T.self, from: emptyData)) ?? ([] as! T)
                // swiftlint:enable force_cast
            }
            do {
                let data = try Data(contentsOf: url)
                return try decoder.decode(T.self, from: data)
            } catch {
                AppLog.error("Data", "failed to decode \(filename).json: \(error)")
                // swiftlint:disable force_cast
                return (try? decoder.decode(T.self, from: emptyData)) ?? ([] as! T)
                // swiftlint:enable force_cast
            }
        }

        let matches: [HistoricalMatch] = load("matches")
        let teams: [HistoricalTeam] = load("teams")
        let tournaments: [HistoricalTournament] = load("tournaments")
        let rankings: [FIFARanking] = load("rankings")

        // Load name mapping
        let nameMapping: [String: String] = {
            if let url = bundle.url(forResource: "team_name_mapping", withExtension: "json", subdirectory: "Data/historical") ?? bundle.url(forResource: "team_name_mapping", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let map = try? decoder.decode([String: String].self, from: data) {
                return map
            }
            return [:]
        }()

        self.matches = matches
        self.teams = teams
        self.tournaments = tournaments
        self.rankings = rankings
        self.searchIndex = TeamSearchIndex(teams: teams, mapping: nameMapping)

        AppLog.info("Data", "historical database loaded: \(matches.count) matches, \(teams.count) teams, "
            + "\(tournaments.count) tournaments, \(rankings.count) rankings, \(nameMapping.count) name mappings")
    }
}
