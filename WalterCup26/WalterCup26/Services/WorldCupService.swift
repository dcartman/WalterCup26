@preconcurrency import Foundation
import SwiftData

// MARK: - Logger (print-based, no type constraints)

enum AppLog {
    nonisolated static func debug(_ tag: String, _ message: @autoclosure () -> Any) {
        print("[DBUG][\(tag)] \(message())")
    }
    nonisolated static func info(_ tag: String, _ message: @autoclosure () -> Any) {
        print("[INFO][\(tag)] \(message())")
    }
    nonisolated static func warning(_ tag: String, _ message: @autoclosure () -> Any) {
        print("[WARN][\(tag)] \(message())")
    }
    nonisolated static func error(_ tag: String, _ message: @autoclosure () -> Any) {
        print("[ERR!][\(tag)] \(message())")
    }
}

// MARK: - Errors

enum ServiceError: LocalizedError {
    case network(String)
    case noData
    case badResponse
    case rateLimited

    var errorDescription: String? {
        switch self {
        case .network(let msg): return msg
        case .noData: return "No data from API"
        case .badResponse: return "Bad response format"
        case .rateLimited: return "Rate limited (HTTP 429)"
        }
    }
}

// MatchStatus moved to Models/Domain/Match.swift

/// Compute match status from ESPN competition data.
/// Maps ESPN status state + detail to emoji-based display text.
func matchStatus(from competition: ESPNCompetition) -> MatchStatus {
    let status = competition.status
    let st = status.type

    switch st.state {
    case "pre":
        // Scheduled: show local kickoff time
        let localTime = formatUserLocalTime(fromISO: competition.date)
        let display = localTime ?? st.shortDetail
        return MatchStatus(text: "\u{1F550} \(display)", color: "#1a1a1a", backgroundColor: nil)

    case "in":
        // Live: show clock — fallback to type.shortDetail for summary endpoint (no displayClock field)
        let clock = status.displayClock ?? (st.shortDetail.isEmpty ? "Live" : st.shortDetail)
        return MatchStatus(text: "\u{1F534} \(clock)", color: "#e63946", backgroundColor: "#fff5f5")

    case "post":
        // Finished: show detail (FT, HT, etc.)
        let detail = st.detail.isEmpty ? st.shortDetail : st.detail
        return MatchStatus(text: "\u{2705} \(detail)", color: "#2d6a4f", backgroundColor: "#f0f7f0")

    default:
        return MatchStatus(text: st.shortDetail, color: "#1a1a1a", backgroundColor: nil)
    }
}

// MARK: - ISO Date Formatting

/// Parse ESPN ISO 8601 dates. Handles formats:
///   "2026-06-18T16:00Z", "2026-06-18T16:00:00Z", "2026-06-18T16:00:00.000Z"
private let isoParsers: [DateFormatter] = {
    let fmts = [
        "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'",
        "yyyy-MM-dd'T'HH:mm:ss'Z'",
        "yyyy-MM-dd'T'HH:mm'Z'",
        "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
        "yyyy-MM-dd'T'HH:mm:ssZ",
        "yyyy-MM-dd'T'HH:mmZ"
    ]
    return fmts.map { format in
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(abbreviation: "UTC")
        fmt.dateFormat = format
        return fmt
    }
}()

/// Parse an ISO 8601 date string, trying multiple format patterns.
func parseISODate(_ iso: String) -> Date? {
    for parser in isoParsers {
        if let date = parser.date(from: iso) { return date }
    }
    return nil
}

/// Format an ISO 8601 date string to user's local time for display.
func formatUserLocalTime(fromISO iso: String) -> String? {
    guard let date = parseISODate(iso) else { return nil }
    let fmt = DateFormatter()
    fmt.locale = Locale.current
    fmt.dateFormat = "hh:mm a"
    return fmt.string(from: date)
}

/// Format ISO 8601 to user's local date (MM/dd/yyyy) and time strings.
func formatUserDateTime(fromISO iso: String) -> (date: String, time24: String, time12h: String)? {
    guard let date = parseISODate(iso) else { return nil }
    let fmt = DateFormatter()
    fmt.locale = Locale.current
    fmt.dateFormat = "MM/dd/yyyy"
    let dateStr = fmt.string(from: date)
    fmt.dateFormat = "HH:mm"
    let t24 = fmt.string(from: date)
    fmt.dateFormat = "hh:mm a"
    let t12 = fmt.string(from: date)
    return (dateStr, t24, t12)
}

/// Extract ISO date portion for sorting (YYYY-MM-DD).
func extractISODate(_ iso: String) -> String? {
    guard let date = parseISODate(iso) else { return nil }
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyy-MM-dd"
    return fmt.string(from: date)
}

// MARK: - Group Extraction

/// Extract group letter from altGameNote like "FIFA World Cup, Group A" → "A"
func extractGroup(from altGameNote: String?) -> String {
    guard let note = altGameNote else { return "" }
    // Patterns: "FIFA World Cup, Group A", "Group A", "Group stage - Group A"
    if let range = note.range(of: "Group ") {
        let afterGroup = note[range.upperBound...].trimmingCharacters(in: .whitespaces)
        // Take first word/letter
        return afterGroup.components(separatedBy: CharacterSet.whitespaces).first ?? ""
    }
    return ""
}

// GoalScorer moved to Models/Domain/Match.swift

// MARK: - Scorer Extraction

/// Extract goal scorers from ESPN details array, filtered by team ID.
/// Returns scorers sorted by the clock value (ascending).
func extractScorers(from details: [ESPNDetail]?, forTeamId teamId: Int) -> [GoalScorer] {
    guard let details = details else { return [] }
    let scorers: [GoalScorer] = details.compactMap { detail -> GoalScorer? in
        // Determine if this is a scoring event: scoreboard uses type.text, summary uses scoringPlay
        guard detail.scoringPlay == true,
              detail.team.id == teamId else {
            return nil
        }

        // Get athlete: scoreboard uses athletesInvolved, summary uses participants
        let firstAthlete: ESPNAthlete?
        if let athletes = detail.athletesInvolved, let first = athletes.first {
            firstAthlete = first
        } else if let participants = detail.participants, let first = participants.first {
            firstAthlete = first.athlete
        } else {
            firstAthlete = nil
        }
        guard let athlete = firstAthlete else { return nil }

        let baseName = athlete.shortName ?? athlete.displayName ?? "?"
        let isOwnGoal = detail.type?.text == "Own Goal" || (
            ((detail.type?.text.isEmpty) != nil) && detail.ownGoal == true
        )
        let name = isOwnGoal ? "\(baseName) (OG)" : baseName
        let minuteDisplay = detail.clock.displayValue
        let timeValue = detail.clock.value
        return GoalScorer(playerName: name, minuteDisplay: minuteDisplay, timeValue: timeValue)
    }
    return scorers.sorted { $0.timeValue < $1.timeValue }
}

// CardEvent moved to Models/Domain/Match.swift

/// Extract card events from ESPN details array, filtered by team ID.
func extractCards(from details: [ESPNDetail]?, forTeamId teamId: Int) -> [CardEvent] {
    guard let details = details else { return [] }
    let cards: [CardEvent] = details.compactMap { detail -> CardEvent? in
        // Summary endpoint: yellowCard/redCard booleans
        if detail.yellowCard == true || detail.redCard == true {
            let isRed = detail.redCard == true
            guard detail.team.id == teamId else { return nil }
            let firstAthlete: ESPNAthlete?
            if let athletes = detail.athletesInvolved, let first = athletes.first {
                firstAthlete = first
            } else if let participants = detail.participants, let first = participants.first {
                firstAthlete = first.athlete
            } else {
                firstAthlete = nil
            }
            guard let athlete = firstAthlete else { return nil }
            let name = athlete.shortName ?? athlete.displayName ?? "?"
            return CardEvent(
                id: "\(teamId)-\(detail.clock.value)-\(name)",
                playerName: name,
                minuteDisplay: detail.clock.displayValue,
                timeValue: detail.clock.value,
                cardType: isRed ? .red : .yellow
            )
        }
        // Scoreboard endpoint: type.text == "Yellow Card" or "Red Card"
        if detail.type?.text == "Yellow Card" || detail.type?.text == "Red Card" {
            guard detail.team.id == teamId,
                  let athletes = detail.athletesInvolved,
                  let first = athletes.first else { return nil }
            let name = first.shortName ?? first.displayName ?? "?"
            return CardEvent(
                id: "\(teamId)-\(detail.clock.value)-\(name)",
                playerName: name,
                minuteDisplay: detail.clock.displayValue,
                timeValue: detail.clock.value,
                cardType: detail.type?.text == "Red Card" ? .red : .yellow
            )
        }
        return nil
    }
    return cards.sorted { $0.timeValue < $1.timeValue }
}

// MARK: - Match Statistics

/// Build MatchStatRow array from ESPN boxscore.
/// Moved here from MatchDetailView so it can be shared with ESPNService mapping layer.
func buildStats(from boxscore: ESPNBoxscore) -> [MatchStatRow] {
    guard let teams = boxscore.teams, teams.count >= 2 else { return [] }
    let homeStats = teams[0].statistics
    let awayStats = teams[1].statistics
    let homeValMap = Dictionary(uniqueKeysWithValues: homeStats.map { ($0.name, $0.displayValue) })
    let awayValMap = Dictionary(uniqueKeysWithValues: awayStats.map { ($0.name, $0.displayValue) })
    let labelMap = Dictionary(uniqueKeysWithValues: homeStats.map { ($0.name, $0.label ?? $0.name) })
    let abbrevMap: [String: String] = [
        "possessionPct": "POS", "totalShots": "SH", "shotsOnTarget": "SOT",
        "totalPasses": "PASS", "passPct": "PASS%", "accurateCrosses": "CRS",
        "totalCrosses": "CRS-A", "foulsCommitted": "F", "yellowCards": "YC",
        "redCards": "RC", "wonCorners": "CK", "offsides": "OFF", "saves": "SV",
        "totalTackles": "TKL", "interceptions": "INT", "totalClearance": "CLR",
        "blockedShots": "BLK", "totalLongBalls": "LNG", "accurateLongBalls": "LNG-A",
        "shotPct": "SOT%", "penaltyKickGoals": "PKG", "penaltyKickShots": "PK",
        "accuratePasses": "PASS-A"
    ]
    let order = ["possessionPct", "totalShots", "shotsOnTarget", "totalPasses", "passPct",
                 "accurateCrosses", "totalCrosses", "foulsCommitted", "yellowCards", "redCards",
                 "wonCorners", "offsides", "saves", "totalTackles", "interceptions",
                 "totalClearance", "blockedShots", "totalLongBalls", "accurateLongBalls"]
    let allNames = Set(homeValMap.keys).intersection(awayValMap.keys).sorted {
        (order.firstIndex(of: $0) ?? 999) < (order.firstIndex(of: $1) ?? 999)
    }
    return allNames.map { name in
        MatchStatRow(
            name: name,
            displayName: labelMap[name] ?? name,
            abbreviation: abbrevMap[name] ?? labelMap[name] ?? name,
            homeValue: Int(homeValMap[name] ?? 0.0),
            awayValue: Int(awayValMap[name] ?? 0.0)
        )
    }
}

// MARK: - Unified Match Event (all event types from all sources)

enum UnifiedEventType: Sendable, Equatable {
    case goal(ownGoal: Bool)
    case penalty
    case card(CardEvent.CardType)
    case substitution
    case corner
    case foul
    case shot
    case shotOnTarget
    case offside
    case save
    case freeKick
    case miss
    case period(period: String)
    case other(String)

    var emoji: String {
        switch self {
        case .goal(let og): return og ? "\u{26BD}\u{200D}\u{1F4A5}" : "\u{26BD}"
        case .penalty: return "\u{2B1C}"
        case .card(.yellow): return "\u{1F7E8}"
        case .card(.red): return "\u{1F7E5}"
        case .substitution: return "\u{1F504}"
        case .corner: return "\u{1F6A9}"
        case .foul: return "\u{1F9B6}"
        case .shot: return "\u{1F45F}"
        case .shotOnTarget: return "\u{1F3AF}"
        case .offside: return "\u{1F6AB}"
        case .save: return "\u{1F9E4}"
        case .freeKick: return "\u{26A1}"
        case .miss: return "\u{274C}"
        case .period: return "\u{23F1}\u{FE0F}"
        case .other: return "\u{1F4CB}"
        }
    }

    var label: String {
        switch self {
        case .goal: return "Goal"
        case .penalty: return "Penalty"
        case .card(.yellow): return "YC"
        case .card(.red): return "RC"
        case .substitution: return "Sub"
        case .corner: return "CK"
        case .foul: return "Foul"
        case .shot: return "Shot"
        case .shotOnTarget: return "SOT"
        case .offside: return "Offside"
        case .save: return "Save"
        case .freeKick: return "FK"
        case .miss: return "Miss"
        case .period: return ""
        case .other(let txt): return txt
        }
    }

    /// Classify from commentary/keyEvent type text.
    static func classify(from typeText: String?) -> UnifiedEventType {
        guard let txt = typeText?.lowercased() else { return .other("") }
        if txt.contains("goal") { return .goal(ownGoal: txt.contains("own")) }
        if txt.contains("penalty") { return .penalty }
        if txt.contains("yellow") { return .card(.yellow) }
        if txt.contains("red") { return .card(.red) }
        if txt.contains("substitut") { return .substitution }
        if txt.contains("corner") { return .corner }
        if txt.contains("foul") { return .foul }
        if txt.contains("on target") || txt.contains("shot-target") { return .shotOnTarget }
        if txt.contains("shot") { return .shot }
        if txt.contains("offside") { return .offside }
        if txt.contains("save") { return .save }
        if txt.contains("free-kick") || txt.contains("free kick") { return .freeKick }
        if txt.contains("miss") { return .miss }
        if txt.contains("halftime") || txt.contains("half time") { return .period(period: "HT") }
        if txt.contains("1st half") || txt.contains("first half") { return .period(period: "1st") }
        if txt.contains("2nd half") || txt.contains("second half") { return .period(period: "2nd") }
        return .other(txt)
    }
}

/// Source of a match event for UI distinction (keyEvent = important, commentary = play-by-play).
enum EventSource: String, Sendable {
    case detail
    case keyEvent
    case commentary
    case paired
    case aiAnalysis
    case chatMessage
    case chatResponse
}

struct UnifiedMatchEvent: Identifiable, Sendable, Hashable {
    let id: Int
    let minuteDisplay: String
    let timeValue: Double
    let type: UnifiedEventType
    let teamId: Int?
    let playerName: String?
    let description: String?
    let isHome: Bool?
    let substitutionOutName: String?
    let source: EventSource
    let wallclockDate: Date?
    let analysisPhaseLabel: String?

// swiftlint:disable:next line_length cyclomatic_complexity function_body_length
    init(
        id: Int,
        minuteDisplay: String,
        timeValue: Double,
        type: UnifiedEventType,
        teamId: Int? = nil,
        playerName: String? = nil,
        description: String? = nil,
        isHome: Bool? = nil,
        substitutionOutName: String? = nil,
        source: EventSource = .commentary,
        wallclockDate: Date? = nil,
        analysisPhaseLabel: String? = nil
    ) {
        self.id = id
        self.minuteDisplay = minuteDisplay
        self.timeValue = timeValue
        self.type = type
        self.teamId = teamId
        self.playerName = playerName
        self.description = description
        self.isHome = isHome
        self.substitutionOutName = substitutionOutName
        self.source = source
        self.wallclockDate = wallclockDate
        self.analysisPhaseLabel = analysisPhaseLabel
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(wallclockDate)
    }
    static func == (lhs: UnifiedMatchEvent, rhs: UnifiedMatchEvent) -> Bool {
        lhs.id == rhs.id && lhs.wallclockDate == rhs.wallclockDate
    }
}


// TODO:: Read this function to check the logic, data access and efficiency
/// Build unified events array from all available sources.
/// Deduplicates: same clock + team + type produces one entry.
func buildUnifiedEvents(
    details: [ESPNDetail]?,
    keyEvents: [ESPNKeyEvent]?,
    commentary: [ESPNCommentary]?,
    homeTeamId: Int,
    awayTeamId: Int
) -> [UnifiedMatchEvent] {
    var result: [UnifiedMatchEvent] = []
    var seenKeys = Set<String>()

    func dedupKey(_ event: UnifiedMatchEvent) -> String {
        "\(Int(event.timeValue))-\(event.teamId, default: "?")-\(event.type.label)"
    }
    
    // 1. Parse details[] for goals + cards
    if let details = details {
        for detail in details {
            let isGoal = detail.type?.text.contains("Goal") == true ||
                detail.type?.text == "Penalty - Scored" ||
                detail.type?.text == "Own Goal"
            let isSummaryGoal = detail.type == nil && detail.scoringPlay
            
            if isGoal || isSummaryGoal {
                let athlete = detail.athletesInvolved?.first ?? detail.participants?.first?.athlete
                let name = athlete?.shortName ?? athlete?.displayName ?? "?"
                let isOG = detail.type?.text == "Own Goal" || detail.ownGoal == true
                let teamId = detail.team.id
                let event = UnifiedMatchEvent(
                    id: Int(detail.clock.value),
                    minuteDisplay: detail.clock.displayValue,
                    timeValue: detail.clock.value,
                    type: .goal(ownGoal: isOG),
                    teamId: teamId,
                    playerName: name,
                    description: isOG ? "\(name) (OG)" : "\(name) scores",
                    isHome: teamId == homeTeamId,
                    source: .detail
                )
                let key = dedupKey(event)
                if !seenKeys.contains(key) {
                    seenKeys.insert(key)
                    result.append(event)
                }
                continue
            }

            // Cards from details
            let isYellowCard = detail.type?.text == "Yellow Card" || detail.yellowCard == true
            let isRedCard = detail.type?.text == "Red Card" || detail.redCard == true
            if isYellowCard || isRedCard {
                guard detail.team.id == homeTeamId || detail.team.id == awayTeamId else {
                    continue
                }
                let athlete = detail.athletesInvolved?.first ?? detail.participants?.first?.athlete
                let name = athlete?.shortName ?? athlete?.displayName ?? "?"
                let teamId = detail.team.id
                let cardType: CardEvent.CardType = isRedCard ? .red : .yellow
                let event = UnifiedMatchEvent(
                    id: Int(detail.clock.value),
                    minuteDisplay: detail.clock.displayValue,
                    timeValue: detail.clock.value,
                    type: .card(cardType),
                    teamId: teamId,
                    playerName: name,
                    description: "\(name) (\(cardType == .yellow ? "YC" : "RC"))",
                    isHome: teamId == homeTeamId,
                    source: .detail
                )
                let key = dedupKey(event)
                if !seenKeys.contains(key) {
                    seenKeys.insert(key)
                    result.append(event)
                }
            }
        }
    }

    // 2. Build keyEvent lookup by id for commentary matching
    let keyEventsById: Dictionary<Int, ESPNKeyEvent> = Dictionary<Int, ESPNKeyEvent>(
        uniqueKeysWithValues: ( keyEvents ?? [] ).compactMap { keyEvent in
            (keyEvent.id, keyEvent) }
    )
    print("== KEY EVENT BY ID == \n\(keyEventsById)")

    // 3. Parse commentary, merging with matched keyEvents
    if let commentary = commentary {
        for entry in commentary {
            let matchedKeyEvent = entry.play.flatMap { play in keyEventsById[play.id] }

            let eventType = matchedKeyEvent.map {
                UnifiedEventType.classify(from: $0.type.text)
            }
            ?? UnifiedEventType.classify(from: entry.play?.type.text)

            let teamId = matchedKeyEvent?.team?.id ?? entry.team?.id ?? 0
            let athletes = [matchedKeyEvent?.participants?.first!.athlete] ?? entry.athletes ?? []
            let playerName = athletes?.first??.shortName ?? athletes?.first??.displayName

            // For subs: second athlete is going OUT
            var subOutName: String?
            if case .substitution = eventType, athletes!.count > 1 {
                subOutName = athletes?.last??.shortName ?? athletes?.last??.displayName
            }

            let clock = matchedKeyEvent?.clock ?? entry.clock
            // Display text priority for paired: keyEvent.text → keyEvent.shortText → keyEvent.type.text → commentary.text → play.text → play.shortText → play.type.text
            // For pure commentary: commentary.text → play.text → play.shortText → play.type.text
            let displayText: String = {
                if let ke = matchedKeyEvent {
                    if let txt = ke.text, !txt.isEmpty { return txt }
                    if let txt = ke.shortText, !txt.isEmpty { return txt }
                    return ke.type.text
                }
                if let txt = entry.text, !txt.isEmpty { return txt }
                if let play = entry.play {
                    if let txt = play.shortText, !txt.isEmpty { return txt }
                    return play.text
                }
                return ""
            }()

            let isPaired = matchedKeyEvent != nil
            // Carry wallclock so mergedTimeline can build refs without raw ESPN types
            let wallclock: Date? = (
                matchedKeyEvent.flatMap { parseESPNWallclock($0.wallclock)
                })
                ?? entry.play?.wallclock.flatMap { parseESPNWallclock($0) }
            let event = UnifiedMatchEvent(
                id: Int(clock?.value ?? 0),
                minuteDisplay: clock?.displayValue ?? "",
                timeValue: clock?.value ?? 0,
                type: eventType,
                teamId: teamId,
                playerName: playerName,
                description: displayText,
                isHome: teamId == homeTeamId ? true : (teamId == awayTeamId ? false : nil),
                substitutionOutName: subOutName,
                source: isPaired ? .paired : .commentary,
                wallclockDate: wallclock
            )
            let key = dedupKey(event)
            if !seenKeys.contains(key) {
                seenKeys.insert(key)
                result.append(event)
            }
        }
    }

    // 4. Any keyEvents not matched via commentary
    if let keyEvents: [ESPNKeyEvent] = keyEvents {
        for keyEvent in keyEvents {
            let eventType = UnifiedEventType.classify(from: keyEvent.type.text)
            let teamId = keyEvent.team?.id ?? 0
            let athlete = keyEvent.participants?.first?.athlete
            let clock = keyEvent.clock
            let descText: String = {
                if let txt = keyEvent.text, !txt.isEmpty { return txt }
                if let txt = keyEvent.shortText, !txt.isEmpty { return txt }
                return keyEvent.type.text
            }()
            let event = UnifiedMatchEvent(
                id: Int(clock.value),
                minuteDisplay: clock.displayValue,
                timeValue: clock.value,
                type: eventType,
                teamId: teamId,
                playerName: athlete?.shortName ?? athlete?.displayName,
                description: descText,
                isHome: teamId == homeTeamId ? true : (teamId == awayTeamId ? false : nil),
                source: .keyEvent,
                wallclockDate: parseESPNWallclock(keyEvent.wallclock)
            )
            let key = dedupKey(event)
            if !seenKeys.contains(key) {
                seenKeys.insert(key)
                result.append(event)
            }
        }
    }

    return result.sorted { $0.timeValue < $1.timeValue }
}
// swiftlint:enable cyclomatic_complexity function_body_length

// MARK: - AI Analysis Timeline Merging

/// Merge AI analysis entries into a unified event timeline, positioned by wallclock.
/// Commentary stays sorted by sequence. Key events slotted by wallclock cross-reference.
/// AI entries inserted at chronological position matching their analysis timestamp.
func mergeAIAnalysisEntries(
    into timeline: [UnifiedMatchEvent],
    commentary: [ESPNCommentary]?,
    keyEvents: [ESPNKeyEvent]?,
    analysisData: [(phase: String, timestamp: Date, text: String, pick: String?)]
) -> [UnifiedMatchEvent] {
    guard !analysisData.isEmpty else { return timeline }

    // Compute bounds from existing timeline
    let minTV = timeline.map(\.timeValue).min() ?? 0
    let maxTV = max(timeline.map(\.timeValue).max() ?? 0, 5400)

    // Build wallclock→matchClock lookup
    let refs = buildWallclockRefs(commentary: commentary, keyEvents: keyEvents)

    // Create AI analysis events with interpolated match clock
    var merged = timeline
    for entry in analysisData {
        let matchClock = interpolateMatchClock(
            for: entry.timestamp,
            refs: refs,
            minTimeValue: minTV - 1,
            maxTimeValue: maxTV + 1
        )
        let aiEvent = UnifiedMatchEvent(
            id: "ai-\(entry.phase)".hashValue,
            minuteDisplay: "",
            timeValue: matchClock,
            type: .other("AI Analysis"),
            teamId: nil,
            playerName: nil,
            description: entry.text,
            isHome: nil,
            substitutionOutName: nil,
            source: .aiAnalysis,
            wallclockDate: entry.timestamp,
            analysisPhaseLabel: entry.phase
        )
        merged.append(aiEvent)
    }

    // Sort by match clock (timeValue) primarily, then wallclock tiebreaker for AI entries
    merged.sort { a, b in
        // When both have wallclocks and different times, use wallclock
        if let da = a.wallclockDate, let db = b.wallclockDate, da != db {
            return da < db
        }
        // Otherwise sort by match clock (keyEvents exactly, AI entries interpolated)
        if a.timeValue != b.timeValue { return a.timeValue < b.timeValue }
        // Same clock: events before AI analysis
        return a.source.rawValue < b.source.rawValue
    }

    return merged
}

/// Interpolate a match clock (timeValue) for a wallclock date using bracketing refs.
/// Uses minTimeValue/maxTimeValue bounds so pre-game analysis lands before events
/// and post-game analysis lands after events.
private func interpolateMatchClock(
    for date: Date,
    refs: [(date: Date, timeValue: Double)],
    minTimeValue: Double,
    maxTimeValue: Double
) -> Double {
    guard !refs.isEmpty else { return minTimeValue }
    if refs.count == 1 {
        return date < refs[0].date ? minTimeValue : maxTimeValue
    }
    // Before first ref → pre-game → earliest slot
    if date <= refs[0].date { return minTimeValue }
    // After last ref → post-game → latest slot
    if date >= refs.last!.date { return maxTimeValue }

    // Binary search bracketing refs
    var lo = 0, hi = refs.count - 1
    while lo < hi - 1 {
        let mid = (lo + hi) / 2
        if refs[mid].date < date { lo = mid } else { hi = mid }
    }

    let t1 = refs[lo].timeValue, t2 = refs[hi].timeValue
    let d1 = refs[lo].date.timeIntervalSinceReferenceDate
    let d2 = refs[hi].date.timeIntervalSinceReferenceDate
    let d = date.timeIntervalSinceReferenceDate
    guard d2 > d1 else { return t1 }
    return t1 + (d - d1) / (d2 - d1) * (t2 - t1)
}

// MARK: - Wallclock Refs from Events

/// Derive wallclock→matchClock refs directly from unified events that carry wallclockDate.
/// Replaces buildWallclockRefs(commentary:keyEvents:) when raw ESPN types are unavailable.
func buildWallclockRefsFromEvents(_ events: [UnifiedMatchEvent]) -> [(date: Date, timeValue: Double)] {
    events.compactMap { e -> (Date, Double)? in
        guard let wc = e.wallclockDate else { return nil }
        return (wc, e.timeValue)
    }.sorted { $0.0 < $1.0 }
}

/// Merge AI analysis entries using pre-built wallclock refs (no raw ESPN types needed).
func mergeAIAnalysisEntries(
    into timeline: [UnifiedMatchEvent],
    wallclockRefs refs: [(date: Date, timeValue: Double)],
    analysisData: [(phase: String, timestamp: Date, text: String, pick: String?)]
) -> [UnifiedMatchEvent] {
    guard !analysisData.isEmpty else { return timeline }
    let minTV = timeline.map(\..timeValue).min() ?? 0
    let maxTV = max(timeline.map(\..timeValue).max() ?? 0, 5400)
    var merged = timeline
    for entry in analysisData {
        let matchClock = interpolateMatchClock(
            for: entry.timestamp, refs: refs,
            minTimeValue: minTV - 1, maxTimeValue: maxTV + 1
        )
        merged.append(UnifiedMatchEvent(
            id: "ai-\(entry.phase)".hashValue, minuteDisplay: "",
            timeValue: matchClock, type: .other("AI Analysis"),
            description: entry.text, source: .aiAnalysis,
            wallclockDate: entry.timestamp, analysisPhaseLabel: entry.phase
        ))
    }
    merged.sort { a, b in
        if let da = a.wallclockDate, let db = b.wallclockDate, da != db { return da < db }
        if a.timeValue != b.timeValue { return a.timeValue < b.timeValue }
        return a.source.rawValue < b.source.rawValue
    }
    return merged
}

// MARK: - Wallclock Utilities

/// Parse ESPN wallclock string (ISO 8601 with optional fractional seconds).
/// Internal (not private) so MatchRepository can use it for event record mapping.
func parseESPNWallclock(_ s: String) -> Date? {
    let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    let isoFormatterFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    return isoFormatter.date(from: s) ?? isoFormatterFrac.date(from: s)
}

/// Build wallclock→matchClock reference array from commentary and key events.
func buildWallclockRefs(commentary: [ESPNCommentary]?, keyEvents: [ESPNKeyEvent]?) -> [(date: Date, timeValue: Double)] {
    var refs: [(date: Date, timeValue: Double)] = []
    for entry in commentary ?? [] {
        if let wc = entry.play?.wallclock,
           let date = parseESPNWallclock(wc) {
            refs.append((date, Double(entry.time.value)))
        }
    }
    for ke in keyEvents ?? [] {
        if let date = parseESPNWallclock(ke.wallclock) {
            refs.append((date, ke.clock.value))
        }
    }
    refs.sort { $0.date < $1.date }
    return refs
}

/// Convert chat messages to UnifiedMatchEvent array with interpolated match clock positions.
func chatMessagesToUnifiedEvents(
    _ messages: [ChatMessage],
    refs: [(date: Date, timeValue: Double)],
    minTimeValue: Double,
    maxTimeValue: Double
) -> [UnifiedMatchEvent] {
    messages.map { msg in
        let clock = interpolateMatchClock(
            for: msg.timestamp,
            refs: refs,
            minTimeValue: minTimeValue - 1,
            maxTimeValue: maxTimeValue + 1
        )
        let source: EventSource = msg.role == "user" ? .chatMessage : .chatResponse
        let typeLabel = msg.role == "user" ? "You" : "AI Chat"
        return UnifiedMatchEvent(
            id: msg.id.hashValue,
            minuteDisplay: "",
            timeValue: clock,
            type: .other(typeLabel),
            teamId: nil,
            playerName: nil,
            description: msg.content,
            isHome: nil,
            substitutionOutName: nil,
            source: source,
            wallclockDate: msg.timestamp,
            analysisPhaseLabel: msg.role == "user" ? "You" : "AI Chat"
        )
    }
}

// MARK: - Stadium Info

struct StadiumInfo: Codable, Sendable {
    let id: Int
    let fullName: String
    let city: String?
    let country: String?

    var displayName: String {
        if let city = city, !city.isEmpty {
            return "\(fullName), \(city)"
        }
        return fullName
    }
}

/// Build stadium info map from ESPN events.
func buildStadiumMap(from events: [ESPNEvent]) -> [String: StadiumInfo] {
    var map: [String: StadiumInfo] = [:]
    for event in events {
        for comp in event.competitions {
            guard let venue = comp.venue else { continue }
            let vid = venue.id
            if map[String(vid)] != nil { continue }
            map[String(vid)] = StadiumInfo(
                id: vid,
                fullName: venue.fullName,
                city: venue.address.city,
                country: venue.address.country
            )
        }
    }
    AppLog.debug("Stadium", "built map with \(map.count) venues")
    return map
}

// MARK: - Enriched Game

struct EnrichedGame: Identifiable, Sendable {
    let id: Int
    let homeTeam: String
    let awayTeam: String
    let homeTeamId: Int
    let awayTeamId: Int
    let homeAbbrev: String
    let awayAbbrev: String
    let homeColor: String?
    let awayColor: String?
    let homeScoreDisplay: String
    let awayScoreDisplay: String
    let homeScoreRaw: String?       // raw score string for analysis
    let awayScoreRaw: String?
    let group: String
    let stadiumName: String
    let stadiumId: Int?
    let homeScorers: [GoalScorer]
    let awayScorers: [GoalScorer]
    let homeCards: [CardEvent]
    let awayCards: [CardEvent]
    let status: MatchStatus
    let userLocalDate: String?      // MM/dd/yyyy
    let userLocalTime: String?      // HH:mm for sorting
    let userLocalTime12h: String?   // hh:mm a for display
    let eventDate: String           // ISO 8601 original, for sorting
    let lastFiveGames: [ESPNLastFiveGames]?
    let unifiedEvents: [UnifiedMatchEvent]
    let keyEvents: [ESPNKeyEvent]?
    let commentary: [ESPNCommentary]?
    let leaders: [ESPNStatTeamLeaders]?
    let pickcenter: [ESPNPickCenter]?
    let news: ESPNNews?

// swiftlint:disable:next line_length
    init(
        competition: ESPNCompetition,
        stadiumMap: [String: StadiumInfo],
        venueOverride: ESPNVenue? = nil,
        lastFiveGames: [ESPNLastFiveGames]? = nil,
        keyEvents: [ESPNKeyEvent]? = nil,
        commentary: [ESPNCommentary]? = nil,
        leaders: [ESPNStatTeamLeaders]? = nil,
        pickcenter: [ESPNPickCenter]? = nil,
        news: ESPNNews? = nil
    ) {

        self.id = competition.id
        self.eventDate = competition.date

        // Find home/away competitors
        let homeComp = competition.competitors?.first { $0.homeAway == "home" }
        let awayComp = competition.competitors?.first { $0.homeAway == "away" }

        self.homeTeam = homeComp?.team.displayName ?? "?"
        self.awayTeam = awayComp?.team.displayName ?? "?"
        self.homeTeamId = homeComp?.team.id ?? 0
        self.awayTeamId = awayComp?.team.id ?? 0
        self.homeAbbrev = homeComp?.team.abbreviation ?? "?"
        self.awayAbbrev = awayComp?.team.abbreviation ?? "?"
        self.homeColor = homeComp?.team.color
        self.awayColor = awayComp?.team.color
        self.homeScoreDisplay = homeComp?.score ?? "?"
        self.awayScoreDisplay = awayComp?.score ?? "?"
        self.homeScoreRaw = homeComp?.score
        self.awayScoreRaw = awayComp?.score
        self.group = extractGroup(from: competition.altGameNote)

        // Venue — use competition venue, fall back to venueOverride (for summary endpoint)
        let venue = competition.venue ?? venueOverride
        let stadiumIdRaw = venue?.id
        self.stadiumId = stadiumIdRaw
        if let sid = stadiumIdRaw, let info = stadiumMap[String(sid)] {
            self.stadiumName = info.displayName
        } else if let vn = venue {
            let name = vn.fullName
            let city = vn.address.city
            self.stadiumName = city.isEmpty ? name : "\(name), \(city)"
        } else {
            self.stadiumName = "TBD"
        }

        // Scorers
        let details = competition.details
        self.homeScorers = homeComp.map { extractScorers(from: details, forTeamId: $0.id) } ?? []
        self.awayScorers = awayComp.map { extractScorers(from: details, forTeamId: $0.id) } ?? []

        // Cards
        self.homeCards = homeComp.map { extractCards(from: details, forTeamId: $0.id) } ?? []
        self.awayCards = awayComp.map { extractCards(from: details, forTeamId: $0.id) } ?? []

        // Status
        self.status = matchStatus(from: competition)

        // Date/time conversion
        if let fmt = formatUserDateTime(fromISO: competition.date) {
            self.userLocalDate = fmt.date
            self.userLocalTime = fmt.time24
            self.userLocalTime12h = fmt.time12h
        } else {
            self.userLocalDate = nil
            self.userLocalTime = nil
            self.userLocalTime12h = nil
        }

        self.lastFiveGames = lastFiveGames
        self.keyEvents = keyEvents
        self.commentary = commentary
        self.leaders = leaders
        self.pickcenter = pickcenter
        self.news = news
        self.unifiedEvents = buildUnifiedEvents(
            details: competition.details,
            keyEvents: keyEvents,
            commentary: commentary,
            homeTeamId: homeTeamId,
            awayTeamId: awayTeamId
        )

        AppLog.debug("Enrich", "\(self.homeTeam) vs \(self.awayTeam): date=\(self.userLocalDate ?? "nil") time=\(self.userLocalTime ?? "nil") events=\(self.unifiedEvents.count)")
    }

    /// Phase 2 bridge: initialise from domain Match (ESPN-specific fields nil/empty).
    /// Removed in Phase 3 when MatchDetailView is updated to take Match directly.
    init(match: Match) {
        self.id = match.id
        self.homeTeam = match.homeTeam
        self.awayTeam = match.awayTeam
        self.homeTeamId = match.homeTeamId
        self.awayTeamId = match.awayTeamId
        self.homeAbbrev = match.homeAbbrev
        self.awayAbbrev = match.awayAbbrev
        self.homeColor = match.homeColor
        self.awayColor = match.awayColor
        self.homeScoreDisplay = match.homeScore
        self.awayScoreDisplay = match.awayScore
        self.homeScoreRaw = match.homeScore
        self.awayScoreRaw = match.awayScore
        self.group = match.group
        self.stadiumName = match.stadiumName
        self.stadiumId = match.venue.id
        self.homeScorers = match.homeScorers
        self.awayScorers = match.awayScorers
        self.homeCards = match.homeCards
        self.awayCards = match.awayCards
        self.status = match.status
        self.userLocalDate = match.userLocalDate
        self.userLocalTime = match.userLocalTime
        self.userLocalTime12h = match.userLocalTime12h
        self.eventDate = match.kickoffISO
        self.lastFiveGames = nil
        self.unifiedEvents = []
        self.keyEvents = nil
        self.commentary = nil
        self.leaders = nil
        self.pickcenter = nil
        self.news = nil
    }
}

// MARK: - Cache Manager
// Games + Stadiums removed (Phase 2) — now handled by MatchRepository.
// Roster cache retained: still used by GameAnalysisService.

// CacheManager removed — all caching now handled by MatchRepository and RosterRepository.
enum CacheManager {}

// MARK: - UnifiedEventType Serialization
// Used by MatchRepository to persist events in MatchEventRecord.

extension UnifiedEventType {
    /// Compact string key for SwiftData storage.
    var storageKey: String {
        switch self {
        case .goal(let og):          return og ? "goal_own" : "goal"
        case .penalty:               return "penalty"
        case .card(let t):           return t == .yellow ? "card_yellow" : "card_red"
        case .substitution:          return "substitution"
        case .corner:                return "corner"
        case .foul:                  return "foul"
        case .shot:                  return "shot"
        case .shotOnTarget:          return "sot"
        case .offside:               return "offside"
        case .save:                  return "save"
        case .freeKick:              return "free_kick"
        case .miss:                  return "miss"
        case .period(let p):         return "period_\(p)"
        case .other(let t):          return "other_\(t)"
        }
    }

    /// Reconstruct from storage key.
    static func fromKey(_ key: String) -> UnifiedEventType {
        switch key {
        case "goal":           return .goal(ownGoal: false)
        case "goal_own":       return .goal(ownGoal: true)
        case "penalty":        return .penalty
        case "card_yellow":    return .card(.yellow)
        case "card_red":       return .card(.red)
        case "substitution":   return .substitution
        case "corner":         return .corner
        case "foul":           return .foul
        case "shot":           return .shot
        case "sot":            return .shotOnTarget
        case "offside":        return .offside
        case "save":           return .save
        case "free_kick":      return .freeKick
        case "miss":           return .miss
        default:
            if key.hasPrefix("period_") { return .period(period: String(key.dropFirst(7))) }
            if key.hasPrefix("other_")  { return .other(String(key.dropFirst(6))) }
            return .other(key)
        }
    }
}

// MARK: - Cache TTL

enum CacheTTL {
    static let games: TimeInterval = 300        // 5 min
    static let summaries: TimeInterval = 120    // 2 min (live match data)
    static let standings: TimeInterval = 300    // 5 min
    static let rosters: TimeInterval = 3600     // 1 hour
}
