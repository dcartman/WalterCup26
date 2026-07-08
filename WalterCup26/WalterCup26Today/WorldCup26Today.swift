import WidgetKit
import SwiftUI

// MARK: - Timeline Entry

struct GameEntry: TimelineEntry {
    let date: Date
    let games: [WidgetGame]
    let errorMessage: String?
}

// MARK: - Timeline Provider

struct Provider: TimelineProvider {
    private let client = WGAPIClient()

    func placeholder(in context: Context) -> GameEntry {
        GameEntry(date: Date(), games: [
            WidgetGame(id: "0", homeTeam: "USA", awayTeam: "Canada",
                       homeScore: "2", awayScore: "1",
                       statusText: "\u{2705} FT", stadiumName: "MetLife Stadium")
        ], errorMessage: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GameEntry) -> Void) {
        Task {
            if let cached = Self.loadCache() {
                completion(GameEntry(date: Date(), games: cached, errorMessage: nil))
                return
            }
            if let fresh = try? await client.fetchTodayGames() {
                Self.saveCache(fresh)
                completion(GameEntry(date: Date(), games: fresh, errorMessage: nil))
                return
            }
            completion(GameEntry(date: Date(), games: [], errorMessage: "Could not load"))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GameEntry>) -> Void) {
        Task {
            var entries: [GameEntry] = []
            var lastGames: [WidgetGame] = []

            // Entry 1: cache immediately (if exists)
            if let cached = Self.loadCache() {
                lastGames = cached
                entries.append(GameEntry(date: Date(), games: cached, errorMessage: nil))
            }

            // Entry 2: fresh data — fetch now, schedule +5s after latest entry
            let baseTime = Date()
            do {
                let fresh = try await client.fetchTodayGames()
                Self.saveCache(fresh)
                lastGames = fresh
                let freshDate = baseTime.addingTimeInterval(entries.isEmpty ? 0 : 5)
                entries.append(GameEntry(date: freshDate, games: fresh, errorMessage: nil))
            } catch {
                WGLog.error("Provider", "background fetch: \(error.localizedDescription)")
            }

            // No entries at all: error fallback
            if entries.isEmpty {
                entries.append(GameEntry(date: baseTime, games: [], errorMessage: "Could not load"))
            }

            let nextReload = nextReloadDate(games: lastGames)
            let timeline = Timeline(entries: entries, policy: .after(nextReload))
            completion(timeline)
        }
    }

    // MARK: - Cache

    private static var cacheURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(".wc_games_cache.json")
    }

    private static func saveCache(_ games: [WidgetGame]) {
        guard let data = try? JSONEncoder().encode(games) else { return }
        try? data.write(to: cacheURL, options: .atomic)
        WGLog.debug("Provider", "saved \(games.count) games to cache")
    }

    private static func loadCache() -> [WidgetGame]? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        let games = try? JSONDecoder().decode([WidgetGame].self, from: data)
        if let cached = games { WGLog.debug("Provider", "loaded \(cached.count) games from cache") }
        return games
    }

    // MARK: - Refresh Schedule

    private func nextReloadDate(games: [WidgetGame]) -> Date {
        // If live games exist → refresh every 5 min
        let hasLive = games.contains { $0.statusText.contains("\u{1F534}") }
        if hasLive { return Date().addingTimeInterval(300) }

        // If any game is upcoming (clock emoji) → refresh every 15 min
        if games.contains(where: { $0.statusText.contains("\u{1F550}") }) {
            return Date().addingTimeInterval(900)
        }

        // All finished or no games → refresh at midnight
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return cal.startOfDay(for: tomorrow)
    }
}

// MARK: - Widget View

struct WorldCup26TodayEntryView: View {
    var entry: GameEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("\u{26BD} World Cup 2026")
                    .font(.system(size: fontSize(for: family), weight: .bold))
                    .foregroundColor(Color(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255))
                Spacer()
            }
            .padding(.bottom, 4)

            if let err = entry.errorMessage, entry.games.isEmpty {
                Spacer()
                Text("\u{26A0} \(err)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
            } else if entry.games.isEmpty {
                Spacer()
                Text("No matches today")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
            } else {
                gameList
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var gameList: some View {
        let maxShow = family == .systemSmall ? 3 : (family == .systemMedium ? 5 : 8)
        let shown = Array(entry.games.prefix(maxShow))

        ForEach(Array(shown.enumerated()), id: \.element.id) { idx, game in
            HStack(spacing: 4) {
                // Home team
                Text(game.homeTeam)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                // Score / status
                if game.statusText.contains("\u{1F550}") || game.statusText.contains("\u{1F534}") {
                    // Upcoming or Live: show status as main text
                    Text(game.statusText)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(game.statusText.contains("\u{1F534}") ? .red : .primary)
                        .frame(minWidth: 44)
                } else {
                    // Finished: show score
                    Text("\(game.homeScore)-\(game.awayScore)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(red: 0x2D/255, green: 0x6A/255, blue: 0x4F/255))
                        .frame(minWidth: 44)
                }

                // Away team
                Text(game.awayTeam)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 2)

            if idx < shown.count - 1 {
                Divider()
                    .padding(.leading, 8)
            }
        }
    }

    // MARK: - Font Size

    private func fontSize(for family: WidgetFamily) -> CGFloat {
        switch family {
        case .systemSmall: return 12
        case .systemMedium: return 14
        case .systemLarge: return 16
        default: return 14
        }
    }
}

// MARK: - Widget Configuration

struct WorldCup26Today: Widget {
    let kind: String = "WorldCup26Today"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOS 17.0, *) {
                WorldCup26TodayEntryView(entry: entry)
                    .containerBackground(Color(.systemGroupedBackground), for: .widget)
            } else {
                WorldCup26TodayEntryView(entry: entry)
                    .padding()
                    .background(Color(.systemGroupedBackground))
            }
        }
        .configurationDisplayName("World Cup '26")
        .description("Today's World Cup matches, scores and times.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
