import Foundation
@preconcurrency import FoundationModels
import SwiftData

// MARK: - Game Analysis via Apple Intelligence (SystemLanguageModel)

enum AnalysisType: Sendable, Comparable {
    case preGame        // match not started — team comparison, past matches, players to watch
    case inProgress     // match live — facts about teams and players
    case postGame       // match finished — summary with highlights

    private var order: Int {
        switch self {
        case .preGame:    return 0
        case .inProgress: return 1
        case .postGame:   return 2
        }
    }

    static func < (lhs: AnalysisType, rhs: AnalysisType) -> Bool {
        lhs.order < rhs.order
    }
}

// MARK: - Live Sub-Phases (in-progress game analysis variants)

/// Sub-phase of a live match for targeted AI analysis.
enum LiveSubPhase: String, CaseIterable, Comparable {
    case midFirstHalf, halfTime, midSecondHalf

    /// Human-readable label.
    var label: String {
        switch self {
        case .midFirstHalf:  return "Mid First Half"
        case .halfTime:      return "Half Time"
        case .midSecondHalf: return "Mid Second Half"
        }
    }

    private var order: Int {
        switch self {
        case .midFirstHalf:  return 0
        case .halfTime:      return 1
        case .midSecondHalf: return 2
        }
    }

    static func < (lhs: LiveSubPhase, rhs: LiveSubPhase) -> Bool {
        lhs.order < rhs.order
    }
}

/// Extract the current match minute from an ESPN live status text (e.g. "🔴 32'", "🔴 45'+3'").
/// Returns nil if status doesn't contain a minute value.
/// Handles first-half (no prefix) and second-half (includes "2nd" or "second") indicators.
func extractMatchMinute(from statusText: String) -> (minute: Int, isFirstHalf: Bool)? {
    // Strip emoji prefix
    let cleaned = statusText
        .replacingOccurrences(of: "\u{1F534}", with: "")
        .replacingOccurrences(of: "\u{1F550}", with: "")
        .trimmingCharacters(in: .whitespaces)

    // Detect half indicator
    let lower = cleaned.lowercased()
    let isFirstHalf = !lower.contains("2nd") && !lower.contains("second") && !lower.contains("ht")

    // Match pattern like "32'", "45'+3'", "90'+5'"
    let pattern = /(\d+)(?:'\+(\d+))?'/
    guard let match = try? pattern.firstMatch(in: cleaned) else { return nil }
    let baseMin = Int(match.1) ?? 0
    if baseMin == 0 { return nil }
    return (baseMin, isFirstHalf)
}

/// Determine the current live sub-phase based on match minute.
func currentLiveSubPhase(from match: Match) -> LiveSubPhase? {
    guard match.status.text.contains("\u{1F534}") else { return nil }
    guard let (minute, isFirstHalf) = extractMatchMinute(from: match.status.text) else {
        // Live but no clock yet — early first half
        return .midFirstHalf
    }

    if isFirstHalf {
        // 1-42 mins = mid first half, 43-50 = half time
        if minute <= 42 { return .midFirstHalf } else { return .halfTime }
    } else {
        // 0-50 mins (including half time) = half time catch, 51+ = second half
        // Actually for second half 46-90+
        if minute < 46 { return .halfTime }
        return .midSecondHalf
    }
}

// MARK: - Analysis Result

struct AnalysisResult: Sendable {
    let text: String
    let aiPredictedWinner: String?
}

struct GameAnalysisService {

    /// Determine analysis type from match status text.
    static func analysisType(for statusText: String) -> AnalysisType {
        if statusText.contains("\u{2705}") { return .postGame }
        if statusText.contains("\u{1F534}") { return .inProgress }
        return .preGame
    }

    /// Build a concise game context string from domain Match + events.
    static func gameContext(from match: Match, events: [UnifiedMatchEvent]) -> String {
        var parts: [String] = []
        parts.append("\(match.homeTeam) vs \(match.awayTeam)")
        if !match.group.isEmpty { parts.append("Group \(match.group)") }
        parts.append("Score: \(match.homeScoreDisplay)-\(match.awayScoreDisplay)")
        if !match.homeScorers.isEmpty {
            parts.append("\(match.homeTeam) scorers: \(match.homeScorers.map { $0.minuteDisplay.isEmpty ? $0.playerName : "\($0.playerName) (\($0.minuteDisplay))" }.joined(separator: ", "))")
        }
        if !match.awayScorers.isEmpty {
            parts.append("\(match.awayTeam) scorers: \(match.awayScorers.map { $0.minuteDisplay.isEmpty ? $0.playerName : "\($0.playerName) (\($0.minuteDisplay))" }.joined(separator: ", "))")
        }
        if !match.homeCards.isEmpty {
            let cp = match.homeCards.map { c -> String in
                let e = c.cardType == .red ? "\u{1F7E5}" : "\u{1F7E8}"
                let m = c.minuteDisplay.isEmpty ? "" : " (\(c.minuteDisplay))"
                return "\(e) \(c.playerName)\(m)"
            }.joined(separator: ", ")
            parts.append("\(match.homeTeam) cards: \(cp)")
        }
        if !match.awayCards.isEmpty {
            let cp = match.awayCards.map { c -> String in
                let e = c.cardType == .red ? "\u{1F7E5}" : "\u{1F7E8}"
                let m = c.minuteDisplay.isEmpty ? "" : " (\(c.minuteDisplay))"
                return "\(e) \(c.playerName)\(m)"
            }.joined(separator: ", ")
            parts.append("\(match.awayTeam) cards: \(cp)")
        }
        if !events.isEmpty {
            let timeline = events.map { ev -> String in
                let team = ev.teamId == match.homeTeamId ? match.homeAbbrev :
                           (ev.teamId == match.awayTeamId ? match.awayAbbrev : "")
                let sub = ev.substitutionOutName.map { " \u{2190} \($0)" } ?? ""
                return "[\(ev.minuteDisplay)] \(team) \(ev.type.emoji) \(ev.playerName ?? "")\(sub): \(ev.description ?? "")"
            }.joined(separator: "\n")
            parts.append("MATCH EVENTS:\n\(timeline)")
        }
        if let date = match.userLocalDate, let time = match.userLocalTime12h {
            parts.append("Date: \(date) \(time)")
        }
        parts.append("Stadium: \(match.stadiumName)")
        return parts.joined(separator: ". ")
    }

    /// Format team form from domain TeamForm for AI context.
    static func lastFiveGamesContext(from teamForms: [TeamForm]) -> String {
        guard !teamForms.isEmpty else { return "" }
        var result = ["\n--- LAST FIVE GAMES ---"]
        for form in teamForms {
            for entry in form.entries {
                result.append("[Last Game] \(entry.gameDate): vs \(entry.opponentName) \(entry.score) (\(entry.result))")
            }
        }
        result.append("--- END LAST FIVE GAMES ---")
        return result.joined(separator: "\n")
    }

    /// Format match stats from domain MatchStatRow for AI context.
    static func statsContext(from stats: [MatchStatRow]) -> String {
        guard !stats.isEmpty else { return "" }
        let lines = stats.map { "\($0.displayName): \($0.homeValue) - \($0.awayValue)" }
        return "\n--- MATCH STATS ---\n" + lines.joined(separator: "\n") + "\n--- END STATS ---"
    }

    /// Build a concise roster context string for AI injection.
    /// Includes key players (sorted by position) with their tournament stats.
    static func rosterContext(home: [RosterAthlete], away: [RosterAthlete], homeTeam: String, awayTeam: String) -> String {
        func formatTeam(athletes: [RosterAthlete], teamName: String) -> String {
            var lines = ["\(teamName) squad:"]
            // Group by position
            let grouped = Dictionary(grouping: athletes) { $0.position?.abbreviation ?? "U" }
            let posOrder = ["G", "D", "M", "F"]
            for pos in posOrder {
                let players = grouped[pos, default: []]
                if players.isEmpty { continue }
                let posName = players.first?.position?.displayName ?? pos
                let playerList = players.map { player -> String in
                    var info = "\(player.shortName)"
                    if let jersey = player.jersey { info += " (#\(jersey))" }
                    // Extract notable stats
                    if let stats = player.statistics?.splits?.categories {
                        for cat in stats {
                            for stat in cat.stats ?? [] {
                                if stat.shortDisplayName == "G" && (stat.value ?? 0) > 0 {
                                    info += " \(stat.displayValue ?? "0") goals"
                                }
                                if stat.shortDisplayName == "A" && (stat.value ?? 0) > 0 {
                                    info += " \(stat.displayValue ?? "0") assists"
                                }
                                if stat.shortDisplayName == "YC" && (stat.value ?? 0) > 0 {
                                    info += " \(stat.displayValue ?? "0") yellows"
                                }
                                if stat.shortDisplayName == "RC" && (stat.value ?? 0) > 0 {
                                    info += " \(stat.displayValue ?? "0") reds"
                                }
                                if stat.shortDisplayName == "APP" && (stat.value ?? 0) > 0 {
                                    info += " (\(stat.displayValue ?? "0") apps)"
                                }
                            }
                        }
                    }
                    return info
                }
                lines.append("  \(posName): \(playerList.joined(separator: ", "))")
            }
            return lines.joined(separator: "\n")
        }
        var result = ["\n--- ROSTERS ---"]
        result.append(formatTeam(athletes: home, teamName: homeTeam))
        result.append(formatTeam(athletes: away, teamName: awayTeam))
        result.append("--- END ROSTERS ---")
        return result.joined(separator: "\n\n")
    }

    /// Build recent form context string from team schedules.
    static func formContext(home: [FormMatch], away: [FormMatch], homeTeam: String, awayTeam: String) -> String {
        func formatForm(_ matches: [FormMatch], teamName: String) -> String {
            let limit = 3
            let recent = Array(matches.prefix(limit))
            if recent.isEmpty { return "\(teamName): no recent results" }
            let parts = recent.map { match -> String in
                let emoji = match.won ? "W" : "L"
                return "\(emoji) \(match.score) vs \(match.opponent)"
            }
            return "\(teamName) recent form: \(parts.joined(separator: ", "))"
        }
        var result = ["\n--- RECENT FORM ---"]
        result.append(formatForm(home, teamName: homeTeam))
        result.append(formatForm(away, teamName: awayTeam))
        result.append("--- END FORM ---")
        return result.joined(separator: "\n")
    }

    /// Format last five games data for AI context.
    static func lastFiveGamesContext(from games: [ESPNLastFiveGames]?, homeTeamId: Int, awayTeamId: Int) -> String {
        guard let games = games, !games.isEmpty else {
            return ""
        }

        var result = ["\n--- LAST FIVE GAMES ---"]
        
        for team in games {
            for event in team.events {
                let homeTeamName = team.team.displayName
                let awayTeamName = event.opponent.displayName
                let homeScore = event.homeTeamScore
                let awayScore = event.awayTeamScore
                let date = event.gameDate
                
                // Check if this game involves our teams
                let involvesHomeTeam = event.homeTeamId == homeTeamId
                let involvesAwayTeam = event.awayTeamId == awayTeamId
                
                if involvesHomeTeam || involvesAwayTeam {
                    let gameInfo = "[Last Game] \(date): \(homeTeamName) \(homeScore)-\(awayScore) \(awayTeamName)"
                    result.append(gameInfo)
                }
            }
        }
        

        result.append("--- END LAST FIVE GAMES ---")
        return result.joined(separator: "\n")
    }

    /// Format match statistics from boxscore for AI context.
    static func statsContext(from boxscore: ESPNBoxscore) -> String {
        guard let teams = boxscore.teams, teams.count >= 2 else { return "" }
        let homeStats = teams[0].statistics
        let awayStats = teams[1].statistics
        let homeValMap = Dictionary(uniqueKeysWithValues: homeStats.map { ($0.name, $0.displayValue) })
        let awayValMap = Dictionary(uniqueKeysWithValues: awayStats.map { ($0.name, $0.displayValue) })
        let labelMap = Dictionary(uniqueKeysWithValues: homeStats.map { ($0.name, $0.label ?? $0.name) })
        let allNames = Set(homeValMap.keys).intersection(awayValMap.keys).sorted { lhs, rhs in
            let order = ["possessionPct", "totalShots", "shotsOnTarget", "totalPasses", "passPct",
                         "accurateCrosses", "foulsCommitted", "yellowCards", "redCards", "wonCorners",
                         "offsides", "saves", "totalTackles", "interceptions", "blockedShots"]
            return (order.firstIndex(of: lhs) ?? 999) < (order.firstIndex(of: rhs) ?? 999)
        }
        let lines = allNames.map { name -> String in
            let label = labelMap[name] ?? name
            return "\(label): \(homeValMap[name] ?? 0.0) - \(awayValMap[name] ?? 0.0)"
        }
        if lines.isEmpty { return "" }
        return "\n--- MATCH STATS ---\n" + lines.joined(separator: "\n") + "\n--- END STATS ---"
    }

    /// Extract predicted winner from "PICK: TeamName" in analysis text.
    /// Returns clean text (without PICK line) and the picked team name.
    /// Falls back to heuristic scan if no "PICK:" line found.
    static func parsePredictedWinner(from text: String, homeTeam: String? = nil, awayTeam: String? = nil) -> (clean: String, winner: String?) {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        var winner: String?
        var cleanLines: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.uppercased().hasPrefix("PICK:") {
                let pick = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                if !pick.isEmpty {
                    // Reject picks that contain both teams (e.g. "France vs Brazil")
                    let separators = [" vs ", " versus ", " & ", " / ", " or "]
                    let hasSeparator = separators.contains { pick.lowercased().contains($0) }
                    // Also reject picks that don't match either team (e.g. "France" for Uzbekistan vs Colombia)
                    let matchesTeam: Bool
                    if let home = homeTeam, let away = awayTeam {
                        let pl = pick.lowercased()
                        matchesTeam = pl == home.lowercased() || pl == away.lowercased()
                    } else {
                        matchesTeam = true
                    }
                    if !hasSeparator && matchesTeam {
                        winner = pick
                    }
                }
            } else {
                cleanLines.append(String(line))
            }
        }

        let clean = cleanLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)

        // Fallback: no PICK line — scan for winner-indicating phrases
        if winner == nil, let home = homeTeam, let away = awayTeam {
            let lower = text.lowercased()
            let hl = home.lowercased()
            let al = away.lowercased()
            let phrases = [
                "\(hl) will win", "\(hl) is favored", "\(hl) should win", "\(hl) to win",
                "\(hl) wins", "favor \(hl) to", "pick \(hl)", "\(hl) are the better",
                "\(al) will win", "\(al) is favored", "\(al) should win", "\(al) to win",
                "\(al) wins", "favor \(al) to", "pick \(al)", "\(al) are the better"
            ]
            // Sort by length descending so longer/more specific matches get priority
            let sorted = phrases.sorted { $0.count > $1.count }
            // swiftlint:disable:next for_where
            for phrase in sorted {
                if lower.contains(phrase) {
                    if phrase.hasPrefix(hl) {
                        winner = home
                    } else if phrase.hasPrefix(al) {
                        winner = away
                    }
                    break
                }
            }
        }

        return (clean, winner)
    }

    /// Build the prompt for the on-device LLM based on analysis type.
    /// Match data is provided inline — LLM must write analysis from this data + its own knowledge.
    /// web_search is optional, for ONE team at a time background lookup.
    /// For post-game, previous analyses from pre-game and in-game are included for + mistake analysis.
    static func prompt(
        for match: Match,
        summary: MatchSummary? = nil,
        type: AnalysisType,
        feedback: String? = nil,
        oldAnalysis: String? = nil,
        previousPick: String? = nil,
        pregameAnalysis: String? = nil,
        ingameAnalysis: String? = nil,
        rosterContext: String? = nil,
        formContext: String? = nil,
        statsContext: String? = nil,
        lastFiveGamesContext: String? = nil,
        settings: SettingsModel? = nil) -> String {

        let context = gameContext(from: match, events: summary?.events ?? [])
        let settings = settings ?? SettingsManager.shared.load()

        // Debug: log which data sets are enabled
        AppLog.debug("AI", "Using settings with enabled data sets: \(settings.enabledDataSets.joined(separator: ", "))")
        AppLog.debug("AI", "Custom data sets: \(settings.customDataSets.count)")

        // Previous analyses section (included for post-game context)
        var previousSection = ""
        if type == .postGame {
            if let pg = pregameAnalysis, !pg.isEmpty {
                previousSection += "\nYOUR PRE-GAME ANALYSIS:\n\(pg)\n"
            }
            if let ig = ingameAnalysis, !ig.isEmpty {
                previousSection += "\nYOUR IN-GAME ANALYSIS:\n\(ig)\n"
            }
            if !previousSection.isEmpty {
                previousSection += "\nReview the analyses above. If your pick was wrong, explain what you missed. If correct, summarize why.\n"
            }
        }

        // Historical context section (bundled World Cup data)
        let historicalDb = HistoricalDataService.shared
        let histContext = historicalDb.historicalContext(for: (match.homeTeam, match.awayTeam))
        var historicalSection = ""
        if settings.enabledDataSets.contains("history") && !histContext.isEmpty {
            historicalSection = "\nHISTORICAL CONTEXT (World Cup data):\n" + histContext + "\n"
        }

        // Feedback section (correction / re-analysis)
        var feedbackSection = ""
        if let fb = feedback, !fb.isEmpty {
            var fbStr = "USER CORRECTION: \(fb)"
            if let old = oldAnalysis, !old.isEmpty {
                fbStr += """

            Your previous analysis (which may have errors):
            "\(old)"
            """
            }
            fbStr += """

            Please write a FRESH analysis correcting any mistakes. The game data above
            (scores, scorers, match status) is authoritative \u{2014} use it to verify your
            analysis. Do NOT just paraphrase your previous answer.
            """
            feedbackSection = "\n" + fbStr
        }

        // Roster section (team squads with stats)
        var rosterSection = ""
        if settings.enabledDataSets.contains("roster"), let rc = rosterContext, !rc.isEmpty {
            rosterSection = "Team Roster:\n" + rc + "\n"
        }

        // Last five games section
        var lastFiveSection = ""
        if settings.enabledDataSets.contains("lastFive"), let lfg = lastFiveGamesContext, !lfg.isEmpty {
            lastFiveSection = "Last Five Games:\n" + lfg + "\n"
        }

        // Form section (recent match results)
        var formSection = ""
        if settings.enabledDataSets.contains("schedule"), let fc = formContext, !fc.isEmpty {
            formSection = "Recent Match Results:\n" + fc + "\n"
        }

        // Stats section (match statistics from boxscore)
        var statsSection = ""
        if settings.enabledDataSets.contains("stats"), let sc = statsContext, !sc.isEmpty {
            statsSection = "Current Match Statistics:\n" + sc + "\n"
        }
        
        // Leaders (domain MatchLeader)
        var leadersSection = ""
        if settings.enabledDataSets.contains("leaders"), let leaders = summary?.leaders, !leaders.isEmpty {
            leadersSection = "Stat Leaders:\n"
            for leader in leaders {
                leadersSection += "  \(leader.teamName) - \(leader.statType): \(leader.playerName) = \(leader.statValue)\n"
            }
        }


        // Odds (domain MatchOdds)
        var oddsSection = ""
        if settings.enabledDataSets.contains("odds"), let odds = summary?.odds {
            oddsSection = "Odds:\n"
            if let h = odds.homeWinOdds { oddsSection += "  \(match.homeTeam): \(h)\n" }
            if let d = odds.drawOdds { oddsSection += "  Draw: \(d)\n" }
            if let a = odds.awayWinOdds { oddsSection += "  \(match.awayTeam): \(a)\n" }
        }

        // News section
        var newsSection = ""
        if settings.enabledDataSets.contains("news"), let news = summary?.news, !news.isEmpty {
            newsSection = "World Cup News:\n"
            for item in news.prefix(3) {
                newsSection += "  • \(item.headline)\n"
                if let desc = item.description { newsSection += "    \(desc)\n" }
            }
        }

        // Custom data sets
        var customSections = ""
        for customSet in settings.customDataSets where !customSet.name.isEmpty {
                customSections += "\nCUSTOM DATA: \(customSet.name.uppercased())\n"
                if let url = customSet.url {
                    customSections += "Source: \(url)\n"
                }
                if !customSet.prompt.isEmpty {
                    customSections += "Prompt: \(customSet.prompt)\n"
                }
        }

        let body: String
        switch type {
        case .preGame:
            body = """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            Write a brief pre-match analysis (3-4 sentences). You can discuss aspects like:
            - Which team might have the edge and why
            - Key players who could make a difference
            - Notable injuries or absences
            - Likely tactical approach
            Do NOT include a winner prediction yet.
            Use the game data above plus your own football knowledge. You may reference previous World Cup
            results and tournament history. Do NOT search for this match. Search at most ONCE, and only
            for team background (e.g. "\(match.homeTeam) national football team").
            \(previousSection)
            \(rosterSection)
            \(lastFiveSection)
            \(formSection)
            \(statsSection)
            \(leadersSection)
            \(oddsSection)
            \(newsSection)
            \(historicalSection)
            \(feedbackSection)
            """
        case .inProgress:
            body = """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            Write a brief LIVE match analysis (3-4 sentences). You can discuss aspects like:
            - Players to watch \u{2014} who can change the game in the remaining time
            - Which team is expected to win and why (based on score + momentum + history)
            - What each team needs to do to win (tactical adjustments, key threats)
            - Star players who have already made an impact
            Do NOT include a winner prediction yet.
            Use the game data above plus your own football knowledge. You may reference previous World Cup
            results and tournament history. Do NOT search for this match. Search at most ONCE, and only
            for team background (e.g. "\(match.homeTeam) national football team").
            \(previousSection)
            \(rosterSection)
            \(lastFiveSection)
            \(formSection)
            \(statsSection)
            \(leadersSection)
            \(oddsSection)
            \(newsSection)
            \(feedbackSection)
            """
        case .postGame:
            body = """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            Write a brief post-match analysis (3-4 sentences). You can discuss aspects like:
            - Final score and whether the result was expected
            - Star players who made an impact
            - Key moments and turning points
            - If your previous pick was wrong, explain what you missed
            - If the match was a draw, discuss why neither team prevailed
            Do NOT include a winner prediction yet.
            Use the game data above plus your own football knowledge. You may reference previous World Cup
            results and tournament history. Do NOT search for this match. Search at most ONCE, and only
            for team background (e.g. "\(match.homeTeam) national football team").
            \(previousSection)
            \(rosterSection)
            \(lastFiveSection)
            \(formSection)
            \(statsSection)
            \(leadersSection)
            \(oddsSection)
            \(newsSection)
            \(historicalSection)
            \(feedbackSection)
            """
        }
        return body
    }

    /// Build a short prompt asking the model to pick a winner from its own analysis.
    static func pickPrompt(analysis: String, homeTeam: String, awayTeam: String, previousPick: String? = nil) -> String {
        var prompt = """
        Based on your analysis above, pick the winner.
        Your analysis:
        """
        prompt += analysis
        let prevLine: String
        if let prev = previousPick, !prev.isEmpty {
            prevLine = "\n\nYour previous pick was: \(prev)."
        } else {
            prevLine = ""
        }
        prompt += """
        \(prevLine)

        Pick ONE winner by writing EXACTLY one of these two names:
        "\(homeTeam)" or "\(awayTeam)"

        Write ONLY the team name. Nothing else.
        """
        return prompt
    }

    /// Build a quick sub-phase live update prompt.
    /// - phase: which sub-phase (midFirstHalf / halfTime / midSecondHalf)
    /// - minute: current match minute (if available)
    static func promptLiveSubphase(_ phase: LiveSubPhase, minute: Int? = nil, context: String) -> String {
        let minuteLine: String
        if let minute = minute, minute > 0 {
            minuteLine = "It is minute \(minute) of the match."
        } else {
            minuteLine = ""
        }

        switch phase {
        case .midFirstHalf:
            return """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            \(minuteLine)
            Write a VERY BRIEF 1-2 sentence mid-first-half update.
            Keep it quick and conversational — like a quick check-in.
            Mention any early goals, standout players, or surprising developments so far.
            """
        case .halfTime:
            return """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            It is half time.
            Write a brief 2-3 sentence half-time analysis.
            Summarize the first half: key moments, standout performers, and what each
            team should adjust in the second half.
            """
        case .midSecondHalf:
            return """
            TOURNAMENT: FIFA World Cup 2026
            GAME DATA (use this for analysis, do not search for the match):
            \(context)
            \(minuteLine)
            Write a VERY BRIEF 1-2 sentence second-half update.
            Quick and conversational — note any second-half changes, goals, cards,
            or substitutions that are shaping the outcome.
            """
        }
    }

    /// Generate analysis for a specific live sub-phase.
    /// Returns analysis text only (no pick — pick is handled separately via pickPrompt).
    static func generateLiveSubPhaseAnalysis(
        for match: Match, summary: MatchSummary? = nil, phase: LiveSubPhase, rosterContext: String? = nil,
        formContext: String? = nil, lastFiveGamesContext: String? = nil
    ) async -> String? {
        if resolvedModel() != .appleIntelligence {
            return await MLXAnalysisService.generateSubPhaseAnalysis(for: match, summary: summary, phase: phase, rosterContext: rosterContext, formContext: formContext, lastFiveGamesContext: lastFiveGamesContext)
        }

        let model = SystemLanguageModel.default
        let context = gameContext(from: match, events: summary?.events ?? [])
        let minute = extractMatchMinute(from: match.status.text)?.minute
        let promptText = promptLiveSubphase(phase, minute: minute, context: context)

        AppLog.info("AI", "generating \(phase.rawValue) analysis for \(match.homeTeam) vs \(match.awayTeam)")

        let instructions = """
            You are a football (soccer) analyst. Give a quick live update.
            Keep it short and conversational. Do NOT pick a winner.
            \(personalityInstruction())
            """

        let session = LanguageModelSession(model: model, instructions: instructions)
        do {
            let response = try await session.respond(to: promptText)
            let text = response.content.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !text.isEmpty {
                AppLog.info("AI", "\(phase.rawValue) analysis: \(text.count) chars")
                return text
            }
        } catch {
            AppLog.warning("AI", "\(phase.rawValue) generation failed: \(error.localizedDescription)")
        }
        return nil
    }

    /// Generate AI analysis for a game using on-device Apple Intelligence.
    /// Returns AnalysisResult (text + aiPredictedWinner) or nil if generation fails.
    /// For post-game, pass pregameAnalysis and ingameAnalysis for context + mistake analysis.
    static func generateAnalysis(
        for match: Match, summary: MatchSummary? = nil, feedback: String? = nil,
        oldAnalysis: String? = nil, previousPick: String? = nil,
        pregameAnalysis: String? = nil, ingameAnalysis: String? = nil,
        modelContext: ModelContext? = nil
    ) async -> AnalysisResult? {
        guard #available(iOS 26.0, *) else {
            AppLog.debug("AI", "iOS 26+ required for FoundationModels, skipping")
            return nil
        }

        // Fetch rosters + schedules for context (with cache)
        var rosterCtx: String?
        var formCtx: String?
        if match.homeTeamId != 0 && match.awayTeamId != 0 {
            let rosterRepo = await RosterRepository()
            let svc = ESPNScheduleService()

            @Sendable func getRoster(teamId: Int) async throws -> [RosterAthlete] {
                if let ctx = modelContext {
                    return try await rosterRepo.getRoster(teamId: teamId, context: ctx)
                }
                return try await svc.fetchRoster(teamId: teamId)
            }

            @Sendable func getSchedule(teamId: Int) async throws -> [FormMatch] {
                try await svc.fetchSchedule(teamId: teamId)
            }

            do {
                async let homeRoster = getRoster(teamId: match.homeTeamId)
                async let awayRoster = getRoster(teamId: match.awayTeamId)
                async let homeSched = getSchedule(teamId: match.homeTeamId)
                async let awaySched = getSchedule(teamId: match.awayTeamId)
                let (home, away, hSched, aSched) = try await (homeRoster, awayRoster, homeSched, awaySched)
                rosterCtx = rosterContext(home: home, away: away, homeTeam: match.homeTeam, awayTeam: match.awayTeam)
                formCtx = formContext(home: hSched, away: aSched, homeTeam: match.homeTeam, awayTeam: match.awayTeam)
                AppLog.info("AI", "roster context built: \(home.count)/\(away.count) players")
                AppLog.info("AI", "form context built: \(hSched.count)/\(aSched.count) recent matches")
            } catch {
                AppLog.warning("AI", "roster/schedule fetch failed: \(error.localizedDescription)")
            }
        }

        // Load current settings
        let settings = SettingsManager.shared.load()

        // Use pre-loaded summary data for stats and form context
        var statsCtx: String?
        var lastFiveCtx: String?
        if let sum = summary {
            let formatted = statsContext(from: sum.stats)
            if !formatted.isEmpty { statsCtx = formatted }
            let formattedLastFive = lastFiveGamesContext(from: sum.teamForm)
            if !formattedLastFive.isEmpty { lastFiveCtx = formattedLastFive }
        }

        if resolvedModel() != .appleIntelligence {
            AppLog.info("AI", "using \(resolvedModel().displayName) for analysis (\(match.homeTeam) vs \(match.awayTeam))")
            if let mlxAnalysis = await MLXAnalysisService.generateAnalysis(
                for: match, summary: summary,
                feedback: feedback,
                oldAnalysis: oldAnalysis,
                previousPick: previousPick,
                pregameAnalysis: pregameAnalysis,
                ingameAnalysis: ingameAnalysis,
                rosterContext: rosterCtx,
                formContext: formCtx,
                statsContext: statsCtx,
                lastFiveGamesContext: lastFiveCtx) {

                // Phase 2: pick from analysis
                let pickText = pickPrompt(analysis: mlxAnalysis, homeTeam: match.homeTeam, awayTeam: match.awayTeam, previousPick: previousPick)
                if let mlxPick = await MLXAnalysisService.generatePick(prompt: pickText) {
                    let cleaned = AnalysisTextParser.parse(mlxPick).response
                    let winner = [match.homeTeam, match.awayTeam].first { $0 == cleaned }
                    if winner != nil {
                        AppLog.info("AI", "MLX predicted winner: \(winner ?? "?")")
                        return AnalysisResult(text: mlxAnalysis, aiPredictedWinner: winner)
                    }
                }
            }
            return nil
        }

        let model = SystemLanguageModel.default
        let type = analysisType(for: match.status.text)
        let promptText = prompt(for: match, summary: summary, type: type, feedback: feedback,
            oldAnalysis: oldAnalysis, previousPick: previousPick,
            pregameAnalysis: pregameAnalysis, ingameAnalysis: ingameAnalysis,
            rosterContext: rosterCtx, formContext: formCtx, statsContext: statsCtx,
            settings: settings)

        AppLog.info("AI", "generating \(type) analysis for \(match.homeTeam) vs \(match.awayTeam)")

        let searchTool = WebSearchTool()
        let personality = personalityInstruction()
        let sharedInstructions = """
            You are a football (soccer) analyst. Analyze the match using the data provided.
            Do NOT search for the match itself. Use web_search only for player
            backgrounds, team history, recent form, or head-to-head stats.
            Answer concisely in 3-4 sentences. Do NOT pick a winner.
            \(personality)
            """

        // Phase 1: get analysis text
        var analysisText: String?
        let session = LanguageModelSession(model: model, tools: [searchTool], instructions: sharedInstructions)
        for useTool in [true, false] {
            guard analysisText == nil else { break }
            do {
                let currentSession = useTool
                    ? session
                    : LanguageModelSession(model: model, instructions: sharedInstructions)
                let response = try await currentSession.respond(to: promptText)
                let text = response.content.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                if !text.isEmpty {
                    analysisText = text
                    AppLog.info("AI", "Phase 1 analysis generated (\(text.count) chars, tool=\(useTool))")
                }
            } catch {
                AppLog.warning("AI", "Phase 1 attempt tool=\(useTool) failed: \(error.localizedDescription)")
            }
        }

        guard let analysisText = analysisText else {
            AppLog.error("AI", "Phase 1 failed to generate analysis")
            return nil
        }

        // Phase 2: pick winner from analysis
        let pickText = pickPrompt(analysis: analysisText, homeTeam: match.homeTeam, awayTeam: match.awayTeam, previousPick: previousPick)
        AppLog.info("AI", "Phase 2: asking model to pick winner")
        var winner: String?
        for attempt in 1...2 {
            let input = attempt == 1 ? pickText : "Pick exactly one: \"\(match.homeTeam)\" or \"\(match.awayTeam)\". Write ONLY the team name."
            do {
                let session2 = LanguageModelSession(model: model, instructions: "You must pick one team exactly as written.")
                let response = try await session2.respond(to: input)
                let text = response.content.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
                winner = [match.homeTeam, match.awayTeam].first { $0 == text }
                if winner != nil {
                    AppLog.info("AI", "Phase 2 winner: \(winner ?? "?")")
                    break
                }
                AppLog.warning("AI", "Phase 2 attempt \(attempt): invalid pick \"\(text)\", retrying")
            } catch {
                AppLog.warning("AI", "Phase 2 attempt \(attempt) failed: \(error.localizedDescription)")
            }
        }

        if let winnerName = winner {
            return AnalysisResult(text: analysisText, aiPredictedWinner: winnerName)
        }
        AppLog.warning("AI", "Phase 2 failed to produce valid pick, returning analysis without pick")
        return AnalysisResult(text: analysisText, aiPredictedWinner: nil)
    }

    // MARK: - Chat Response

    /// Check if MLX model should be used instead of Apple Intelligence.
    /// Returns true when: iOS < 26, user forced MLX in settings, or Apple Intelligence unavailable.
    private static func resolvedModel() -> AIModel {
        let settings = SettingsManager.shared.load()
        switch settings.aiModel {
        case .appleIntelligence:
            guard #available(iOS 26.0, *) else { return .bonsai }
            let model = SystemLanguageModel.default
            guard case .available = model.availability else { return .bonsai }
            return .appleIntelligence
        case .bonsai, .miniCPM5:
            return settings.aiModel
        }
    }

    /// Return personality instruction string from settings.
    /// For .neutral, uses customPersonalityPrompt; otherwise uses enum's systemPrompt.
    static func personalityInstruction() -> String {
        let settings = SettingsManager.shared.load()
        if settings.personality == .neutral {
            return settings.customPersonalityPrompt
        }
        return settings.personality.systemPrompt
    }

    /// Build persistent context string for chat instructions (match data + historical data).
    static func buildChatInstructions(for match: Match, summary: MatchSummary?) -> String {
        var context = "\(personalityInstruction())\n\n"

        // 1. CURRENT MATCH DATA
        let scoreLine = "\(match.homeTeam) \(match.homeScoreDisplay) - \(match.awayScoreDisplay) \(match.awayTeam)"
        context += """
        === CURRENT MATCH ===
        Match: \(match.homeTeam) vs \(match.awayTeam)
        Score: \(scoreLine)
        Status: \(match.status.text)
        Group: \(match.group)
        Stadium: \(match.stadiumName)
        """

        // 2. ALL MATCH EVENTS (complete timeline)
        if let evs = summary?.events, !evs.isEmpty {
            context += "\n\nMatch Events (chronological):\n"
            for ev in evs {
                if let desc = ev.description {
                    context += "[\(ev.minuteDisplay)] \(desc)\n"
                }
            }
        }

        // 3. MATCH LEADERS (top performers)
        if let leaders = summary?.leaders, !leaders.isEmpty {
            context += "\n\nMatch Leaders:\n"
            for leader in leaders {
                context += "  \(leader.teamName) - \(leader.statType): \(leader.playerName) = \(leader.statValue)\n"
            }
        }

        // 4. ODDS & BETTING CONTEXT
        if let odds = summary?.odds {
            context += "\n\nBetting Odds:\n"
            if let h = odds.homeWinOdds { context += "\(match.homeTeam): \(h)\n" }
            if let d = odds.drawOdds { context += "Draw: \(d)\n" }
            if let a = odds.awayWinOdds { context += "\(match.awayTeam): \(a)\n" }
        }

        // 5. TEAM NEWS
        if let newsItems = summary?.news, !newsItems.isEmpty {
            context += "\n\nLatest News:\n"
            for item in newsItems.prefix(3) {
                context += "- \(item.headline)\n"
                if let desc = item.description {
                    let truncated = desc.count > 100 ? String(desc.prefix(100)) : desc
                    context += "  \(truncated)\n"
                }
            }
        }

        // 6. HISTORICAL CONTEXT — available via query_world_cup_history tool
        context += "\n\nFor historical World Cup data (head-to-head, team history, past winners, rankings, etc.), use the `query_world_cup_history` tool with SQL SELECT queries.\n"
        context += "Tables: teams(tournament_id, team_name, team_code, region_name), tournaments(tournament_id, year, host_country, winner, count_teams), "
        context += "matches(match_id, tournament_id, home_team_name, away_team_name, home_team_score, away_team_score, stage_name, group_name, match_date, draw), "
        context += "rankings(rank, team_name, points), team_name_mapping(variant, canonical)."

        context += "\n\nUse the match data above (events, statistics, leaders) and query historical data via the tool when needed. Be conversational and accurate. Cite specific facts from the data when relevant. Keep responses to 2-3 sentences."

        return context
    }

    /// Create a persistent chat session with full match context as instructions.
    /// Session maintains conversation history internally across calls.
    static func buildChatSession(for match: Match, summary: MatchSummary?) -> LanguageModelSession? {
        guard #available(iOS 26.0, *), resolvedModel() == .appleIntelligence else { return nil }
        let model = SystemLanguageModel.default
        let instructions = buildChatInstructions(for: match, summary: summary)
        return LanguageModelSession(model: model, tools: [WebSearchTool(), HistoricalDatabaseTool()], instructions: instructions)
    }

    /// Send user message to existing session. Returns AI response text.
    /// Session maintains conversation history internally — do NOT pass previous messages.
    static func generateChatResponse(session: LanguageModelSession, userMessage: String) async -> String? {
        guard #available(iOS 26.0, *), !userMessage.isEmpty else { return nil }
        do {
            let response = try await session.respond(to: userMessage)
            let text = response.content.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !text.isEmpty {
                AppLog.info("AI", "chat: response generated (\(text.count) chars)")
                return text
            }
        } catch {
            AppLog.warning("AI", "chat response failed: \(error.localizedDescription)")
        }
        return nil
    }

    /// MLX fallback chat response — builds context and sends with user message.
    static func generateChatResponseMLX(for match: Match, summary: MatchSummary?, userMessage: String) async -> String? {
        let context = buildChatInstructions(for: match, summary: summary)
        return await MLXAnalysisService.generateChatResponse(context: context, conversation: "User: \(userMessage)")
    }
}
