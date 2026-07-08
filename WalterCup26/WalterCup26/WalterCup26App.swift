import SwiftUI
import SwiftData

@main
struct WalterCup26: App {
    var sharedModelContainer: ModelContainer = {
        // Phase 2: replaced GameCache + StadiumCache (JSON blobs) with 12 normalized @Model classes.
        // Schema version bump wipes existing cache on first launch (dev only).
        let schema = Schema([
            // Match list persistence
            MatchRecord.self,
            ScorerRecord.self,
            CardRecord.self,
            // Match detail persistence
            MatchSummaryRecord.self,
            MatchEventRecord.self,
            MatchStatRecord.self,
            MatchLeaderRecord.self,
            MatchOddsRecord.self,
            MatchNewsRecord.self,
            TeamFormRecord.self,
            // Standings persistence
            StandingsGroupRecord.self,
            StandingsEntryRecord.self,
            // Unchanged
            AnalysisCache.self,
            ChatMessage.self,
            // Roster (normalized, replaces RosterCache blob)
            RosterRecord.self,
            AthleteRecord.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(sharedModelContainer)
    }
}
