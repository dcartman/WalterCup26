import Foundation
import FoundationModels
import SQLite3

// MARK: - Historical Database Tool for AI

/// Arguments for querying the historical World Cup database.
@Generable(description: "SQL SELECT query against the historical World Cup database")
struct HistoricalDBQueryArguments {
    let query: String
}

/// Lets the on-device LLM query historical World Cup data via read-only SQL.
///
/// Tables:
///   teams(team_id, team_name, team_code, region_name, confederation_name)
///   tournaments(tournament_id, year, host_country, winner, count_teams, group_stage, ...)
///   matches(match_id, tournament_id FK, home_team_name, away_team_name,
///           home_team_score, away_team_score, stage_name, group_name,
///           match_date, extra_time, penalty_shootout, draw)
///   rankings(rank, team_name, change, points)
///   team_name_mapping(variant, canonical) -- use to normalize historical team names
///
/// Only SELECT statements are allowed. Results are returned as JSON array of rows.
/// Max 100 rows per query to control response size.
///
/// Example queries:
///   SELECT * FROM tournaments WHERE winner = 'Brazil' ORDER BY year
///   SELECT * FROM matches WHERE home_team_name = 'Brazil' OR away_team_name = 'Brazil' ORDER BY match_date
///   SELECT t.year, t.winner FROM tournaments t WHERE t.year >= 2000
///   SELECT * FROM matches WHERE tournament_id = 'WC-2022' AND stage_name LIKE '%final%'
///   SELECT m.* FROM matches m JOIN teams t ON m.home_team_id = t.team_id WHERE t.team_code = 'ARG'
///   SELECT m.stage_name, m.group_name, m.score, m.match_date
///     FROM matches m JOIN tournaments t ON m.tournament_id = t.tournament_id
///     WHERE t.year = 2014 AND (m.home_team_name = 'Germany' OR m.away_team_name = 'Germany')
///   SELECT canonical FROM team_name_mapping WHERE variant = 'West Germany'
struct HistoricalDatabaseTool: Tool {
    typealias Arguments = HistoricalDBQueryArguments
    typealias Output = String

    let name: String = "query_world_cup_history"
    let description: String = """
        Query historical World Cup data (1930-2022, men's + women's) via read-only SQL. \
        Tables: teams, tournaments, matches, rankings, team_name_mapping. \
        See table schema above. Only SELECT allowed. 100 row max.
        """

    @concurrent
    func call(arguments: HistoricalDBQueryArguments) async throws -> String {
        try await Self.executeQuery(arguments.query)
    }

    /// Shared SQL execution — usable by both Apple Intelligence and MLX paths.
    /// Validates SELECT, opens DB (builds from JSON on first use),
    /// executes query, returns JSON array string (max 100 rows).
    static func executeQuery(_ query: String) async throws -> String {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate: only SELECT queries
        let upper = cleaned.uppercased().trimmingCharacters(in: .whitespaces)
        guard upper.hasPrefix("SELECT") else {
            return "Error: Only SELECT queries are allowed."
        }

        // Open database (builds from JSON on first access)
        guard let db = Self.openDatabase() else {
            return "Error: Could not open historical database."
        }

        // Prepare statement
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, cleaned, -1, &stmt, nil) == SQLITE_OK else {
            let err = String(cString: sqlite3_errmsg(db))
            return "SQL error: \(err)"
        }
        defer { sqlite3_finalize(stmt) }

        // Fetch column info
        let colCount = Int(sqlite3_column_count(stmt))
        var colNames: [String] = []
        for i in 0..<colCount {
            colNames.append(String(cString: sqlite3_column_name(stmt, Int32(i))))
        }

        // Fetch rows (max 100)
        var rows: [[String: Any]] = []
        var rowCount = 0
        while sqlite3_step(stmt) == SQLITE_ROW {
            var row: [String: Any] = [:]
            for i in 0..<colCount {
                let name = colNames[Int(i)]
                let type = sqlite3_column_type(stmt, Int32(i))
                switch type {
                case SQLITE_INTEGER:
                    row[name] = sqlite3_column_int64(stmt, Int32(i))
                case SQLITE_FLOAT:
                    row[name] = sqlite3_column_double(stmt, Int32(i))
                case SQLITE_TEXT:
                    if let ptr = sqlite3_column_text(stmt, Int32(i)) {
                        row[name] = String(cString: ptr)
                    }
                case SQLITE_NULL:
                    row[name] = NSNull()
                default:
                    if let ptr = sqlite3_column_text(stmt, Int32(i)) {
                        row[name] = String(cString: ptr)
                    }
                }
            }
            rows.append(row)
            rowCount += 1
            if rowCount >= 100 { break }
        }

        guard !rows.isEmpty else {
            return "[]"
        }

        // Serialize to JSON string
        let jsonData = try JSONSerialization.data(withJSONObject: rows, options: [.withoutEscapingSlashes])
        let jsonString = String(data: jsonData, encoding: .utf8) ?? "[]"

        AppLog.info("DBTool", "query returned \(rows.count) rows: \(cleaned.prefix(80))...")
        return jsonString
    }

    // MARK: - Database lifecycle

    private static nonisolated(unsafe) let dbLock = NSLock()
    private static nonisolated(unsafe) var cachedDbPointer: OpaquePointer?

    /// Open (and build if needed) the historical database.
    /// On first access, builds SQLite from bundled JSONs into Caches directory.
    /// Subsequent accesses use the cached file.
    static func openDatabase() -> OpaquePointer? {
        dbLock.lock()
        defer { dbLock.unlock() }

        if let cached = cachedDbPointer { return cached }

        let dbURL = Self.dbFileURL()

        // Build if not exists
        if !FileManager.default.fileExists(atPath: dbURL.path) {
            guard Self.buildDatabase(at: dbURL) else {
                AppLog.warning("DBTool", "failed to build historical db")
                return nil
            }
        }

        var db: OpaquePointer?
        guard sqlite3_open_v2(dbURL.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            AppLog.warning("DBTool", "failed to open historical db")
            return nil
        }

        cachedDbPointer = db
        AppLog.info("DBTool", "opened historical db at \(dbURL.lastPathComponent)")
        return db
    }

    /// Path to the cached database file in Caches directory.
    private static func dbFileURL() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches.appendingPathComponent("waltercup_history.sqlite")
    }

    // MARK: - Database builder (JSON → SQLite)

    /// Build the SQLite database from bundled JSON files.
    /// Called once on first tool use.
    private static func buildDatabase(at url: URL) -> Bool {
        AppLog.info("DBTool", "building historical db from bundled JSONs...")

        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE, nil) == SQLITE_OK,
              let db else {
            return false
        }
        defer { sqlite3_close(db) }

        sqlite3_exec(db, "PRAGMA journal_mode=WAL", nil, nil, nil)
        sqlite3_exec(db, "PRAGMA synchronous=OFF", nil, nil, nil)

        // ── Schema ──
        let schema = """
        CREATE TABLE IF NOT EXISTS teams (
            team_id TEXT PRIMARY KEY, team_name TEXT NOT NULL, team_code TEXT,
            mens_team INTEGER DEFAULT 0, womens_team INTEGER DEFAULT 0,
            federation_name TEXT, region_name TEXT, confederation_id TEXT,
            confederation_name TEXT, confederation_code TEXT
        );
        CREATE TABLE IF NOT EXISTS tournaments (
            tournament_id TEXT PRIMARY KEY, tournament_name TEXT NOT NULL, year INTEGER,
            start_date TEXT, end_date TEXT, host_country TEXT, winner TEXT,
            host_won INTEGER DEFAULT 0, count_teams INTEGER DEFAULT 0,
            group_stage INTEGER DEFAULT 0, second_group_stage INTEGER DEFAULT 0,
            final_round INTEGER DEFAULT 0, round_of_16 INTEGER DEFAULT 0,
            quarter_finals INTEGER DEFAULT 0, semi_finals INTEGER DEFAULT 0,
            third_place_match INTEGER DEFAULT 0, final INTEGER DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS matches (
            match_id TEXT PRIMARY KEY, tournament_id TEXT NOT NULL,
            tournament_name TEXT, match_name TEXT, stage_name TEXT, group_name TEXT,
            group_stage INTEGER DEFAULT 0, knockout_stage INTEGER DEFAULT 0,
            replayed INTEGER DEFAULT 0, replay INTEGER DEFAULT 0,
            match_date TEXT, match_time TEXT, stadium_id TEXT, stadium_name TEXT,
            city_name TEXT, country_name TEXT,
            home_team_id TEXT, home_team_name TEXT, home_team_code TEXT,
            away_team_id TEXT, away_team_name TEXT, away_team_code TEXT,
            score TEXT, home_team_score INTEGER DEFAULT 0, away_team_score INTEGER DEFAULT 0,
            home_team_score_margin INTEGER DEFAULT 0, away_team_score_margin INTEGER DEFAULT 0,
            extra_time INTEGER DEFAULT 0, penalty_shootout INTEGER DEFAULT 0,
            score_penalties TEXT, home_team_score_penalties INTEGER DEFAULT 0,
            away_team_score_penalties INTEGER DEFAULT 0,
            result TEXT, home_team_win INTEGER DEFAULT 0, away_team_win INTEGER DEFAULT 0,
            draw INTEGER DEFAULT 0,
            FOREIGN KEY (tournament_id) REFERENCES tournaments(tournament_id),
            FOREIGN KEY (home_team_id) REFERENCES teams(team_id),
            FOREIGN KEY (away_team_id) REFERENCES teams(team_id)
        );
        CREATE TABLE IF NOT EXISTS rankings (
            rank INTEGER PRIMARY KEY, team_name TEXT NOT NULL,
            change INTEGER DEFAULT 0, points REAL DEFAULT 0.0
        );
        CREATE TABLE IF NOT EXISTS team_name_mapping (
            variant TEXT PRIMARY KEY, canonical TEXT NOT NULL
        );
        """
        guard exec(sql: schema, db: db) else { return false }

        // Helper to load JSON from bundle
        func loadJSONDicts(_ name: String) -> [[String: Any]]? {
            let bundle = Bundle.main
            guard let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Data/historical")
                      ?? bundle.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
                AppLog.warning("DBTool", "missing JSON: \(name)")
                return nil
            }
            return json
        }

        func loadJSONMap(_ name: String) -> [String: String]? {
            let bundle = Bundle.main
            guard let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Data/historical")
                      ?? bundle.url(forResource: name, withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
                AppLog.warning("DBTool", "missing JSON: \(name)")
                return nil
            }
            return json
        }

        // team_name_mapping
        if let map = loadJSONMap("team_name_mapping") {
            for (variant, canonical) in map.sorted(by: { $0.key < $1.key }) {
                _ = exec(sql: "INSERT OR REPLACE INTO team_name_mapping (variant, canonical) VALUES (?, ?)",
                        db: db, args: variant, canonical)
            }
        }

        // ── teams ──
        if let teams = loadJSONDicts("teams") {
            for t in teams {
                exec(sql: """
                    INSERT OR REPLACE INTO teams (team_id, team_name, team_code, mens_team, womens_team,
                        federation_name, region_name, confederation_id, confederation_name, confederation_code)
                    VALUES (?,?,?,?,?,?,?,?,?,?)
                    """, db: db,
                    args: t["team_id"] as? String ?? "",
                    t["team_name"] as? String ?? "",
                    t["team_code"] as? String ?? "",
                    intVal(t["mens_team"]),
                    intVal(t["womens_team"]),
                    t["federation_name"] as? String ?? "",
                    t["region_name"] as? String ?? "",
                    t["confederation_id"] as? String ?? "",
                    t["confederation_name"] as? String ?? "",
                    t["confederation_code"] as? String ?? "")
            }
        }

        // ── tournaments ──
        if let tournaments = loadJSONDicts("tournaments") {
            for t in tournaments {
                exec(sql: """
                    INSERT OR REPLACE INTO tournaments (tournament_id, tournament_name, year,
                        start_date, end_date, host_country, winner, host_won, count_teams,
                        group_stage, second_group_stage, final_round, round_of_16,
                        quarter_finals, semi_finals, third_place_match, final)
                    VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                    """, db: db,
                    args: t["tournament_id"] as? String ?? "",
                    t["tournament_name"] as? String ?? "",
                    intVal(t["year"]),
                    t["start_date"] as? String ?? "",
                    t["end_date"] as? String ?? "",
                    t["host_country"] as? String ?? "",
                    t["winner"] as? String ?? "",
                    intVal(t["host_won"]),
                    intVal(t["count_teams"]),
                    intVal(t["group_stage"]),
                    intVal(t["second_group_stage"]),
                    intVal(t["final_round"]),
                    intVal(t["round_of_16"]),
                    intVal(t["quarter_finals"]),
                    intVal(t["semi_finals"]),
                    intVal(t["third_place_match"]),
                    intVal(t["final"]))
            }
        }

        // ── matches ──
        if let matches = loadJSONDicts("matches") {
            for m in matches {
                exec(sql: """
                    INSERT OR REPLACE INTO matches (match_id, tournament_id, tournament_name,
                        match_name, stage_name, group_name, group_stage, knockout_stage,
                        replayed, replay, match_date, match_time, stadium_id, stadium_name,
                        city_name, country_name, home_team_id, home_team_name, home_team_code,
                        away_team_id, away_team_name, away_team_code, score,
                        home_team_score, away_team_score, home_team_score_margin, away_team_score_margin,
                        extra_time, penalty_shootout, score_penalties, home_team_score_penalties,
                        away_team_score_penalties, result, home_team_win, away_team_win, draw)
                    VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                    """, db: db,
                    args: m["match_id"] as? String ?? "",
                    m["tournament_id"] as? String ?? "",
                    m["tournament_name"] as? String ?? "",
                    m["match_name"] as? String ?? "",
                    m["stage_name"] as? String ?? "",
                    m["group_name"] as? String ?? "",
                    intVal(m["group_stage"]),
                    intVal(m["knockout_stage"]),
                    intVal(m["replayed"]),
                    intVal(m["replay"]),
                    m["match_date"] as? String ?? "",
                    m["match_time"] as? String ?? "",
                    m["stadium_id"] as? String ?? "",
                    m["stadium_name"] as? String ?? "",
                    m["city_name"] as? String ?? "",
                    m["country_name"] as? String ?? "",
                    m["home_team_id"] as? String ?? "",
                    m["home_team_name"] as? String ?? "",
                    m["home_team_code"] as? String ?? "",
                    m["away_team_id"] as? String ?? "",
                    m["away_team_name"] as? String ?? "",
                    m["away_team_code"] as? String ?? "",
                    m["score"] as? String ?? "",
                    intVal(m["home_team_score"]),
                    intVal(m["away_team_score"]),
                    intVal(m["home_team_score_margin"]),
                    intVal(m["away_team_score_margin"]),
                    intVal(m["extra_time"]),
                    intVal(m["penalty_shootout"]),
                    m["score_penalties"] as? String ?? "",
                    intVal(m["home_team_score_penalties"]),
                    intVal(m["away_team_score_penalties"]),
                    m["result"] as? String ?? "",
                    intVal(m["home_team_win"]),
                    intVal(m["away_team_win"]),
                    intVal(m["draw"]))
            }
        }

        // ── rankings ──
        if let rankings = loadJSONDicts("rankings") {
            for r in rankings {
                exec(sql: "INSERT OR REPLACE INTO rankings (rank, team_name, change, points) VALUES (?,?,?,?)",
                     db: db,
                     args: intVal(r["rank"]),
                     r["team"] as? String ?? "",
                     intVal(r["change"]),
                     r["points"] as? Double ?? 0.0)
            }
        }

        // ── Indexes ──
        let indexes = """
        CREATE INDEX IF NOT EXISTS idx_matches_tournament ON matches(tournament_id);
        CREATE INDEX IF NOT EXISTS idx_matches_home_team ON matches(home_team_id);
        CREATE INDEX IF NOT EXISTS idx_matches_away_team ON matches(away_team_id);
        CREATE INDEX IF NOT EXISTS idx_matches_date ON matches(match_date);
        CREATE INDEX IF NOT EXISTS idx_matches_stage ON matches(stage_name);
        CREATE INDEX IF NOT EXISTS idx_matches_group ON matches(group_name);
        CREATE INDEX IF NOT EXISTS idx_rankings_points ON rankings(points DESC);
        CREATE INDEX IF NOT EXISTS idx_teams_name ON teams(team_name);
        CREATE INDEX IF NOT EXISTS idx_teams_code ON teams(team_code);
        """
        guard exec(sql: indexes, db: db) else { return false }

        AppLog.info("DBTool", "historical db built successfully")
        return true
    }

    // MARK: - SQL helpers

    /// Destructor constant telling SQLite to copy the string.
    private static let SQLITE_TRANSIENT = unsafeBitCast(OpaquePointer(bitPattern: -1), to: (@convention(c) (UnsafeMutableRawPointer?) -> Void).self)

    /// Execute a SQL statement with optional variadic arguments.
    @discardableResult
    private static func exec(sql: String, db: OpaquePointer, args: Any?...) -> Bool {
        guard !args.isEmpty else {
            return sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return false
        }
        defer { sqlite3_finalize(stmt) }

        for (idx, arg) in args.enumerated() {
            let i = Int32(idx + 1)
            switch arg {
            case let val as String:
                val.withCString { cStr in
                    sqlite3_bind_text(stmt, i, cStr, -1, SQLITE_TRANSIENT)
                }
            case let val as Int:
                sqlite3_bind_int64(stmt, i, Int64(val))
            case let val as Int64:
                sqlite3_bind_int64(stmt, i, val)
            case let val as Double:
                sqlite3_bind_double(stmt, i, val)
            case let val as Bool:
                sqlite3_bind_int64(stmt, i, val ? 1 : 0)
            default:
                sqlite3_bind_null(stmt, i)
            }
        }

        return sqlite3_step(stmt) == SQLITE_DONE
    }

    /// Parse int from JSON value (could be String "4" or NSNumber).
    private static func intVal(_ val: Any?) -> Int {
        guard let val else { return 0 }
        if let n = val as? Int { return n }
        if let n = val as? Int64 { return Int(n) }
        if let s = val as? String { return Int(s) ?? 0 }
        if let n = val as? Double { return Int(n) }
        return 0
    }
}
