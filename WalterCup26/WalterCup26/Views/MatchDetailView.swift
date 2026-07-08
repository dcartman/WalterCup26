import SwiftUI
import SwiftData
@preconcurrency import FoundationModels

// MARK: - Match Detail View

struct MatchDetailView: View {
    let game: Match
    @Environment(\.modelContext) private var modelContext
    let viewModel: WorldCupViewModel

    // MARK: - Display Data

    @State private var summary: MatchSummary?
    @State private var summaryLoading = false
    @State private var livePollingTask: Task<Void, Never>?
    @State private var chatSession: LanguageModelSession?

    private var displayMatch: Match { summary?.match ?? game }
    private var displaySummary: MatchSummary? { summary }
    /// Phase 3 bridge — removed when GameAnalysisService fully migrated
    private var displayGame: EnrichedGame { EnrichedGame(match: displayMatch) }

    // MARK: - Scroll / Layout

    @State private var scrollOffset: CGFloat = 0
    private var headerHeight: CGFloat { MatchStickyHeader.headerHeight(for: scrollOffset) }

    // MARK: - Analysis Phase State

    @State private var pregameText: String?
    @State private var pregamePick: String?
    @State private var pregameTimestamp: Date?
    @State private var midFirstHalfText: String?
    @State private var halfTimeText: String?
    @State private var midSecondHalfText: String?
    @State private var midFirstHalfTimestamp: Date?
    @State private var halfTimeTimestamp: Date?
    @State private var midSecondHalfTimestamp: Date?
    @State private var ingamePick: String?
    @State private var postgameText: String?
    @State private var postgamePick: String?
    @State private var postgameTimestamp: Date?
    @State private var pregameCollapsed = false
    @State private var ingameCollapsed  = false
    @State private var errorMessage: String?
    @State private var analysisLoading = false
    @State private var reanalysisLoading = false
    @State private var needsReAnalysisForPick = false

    // MARK: - Chat State

    @State private var chatMessages: [ChatMessage] = []
    @State private var chatInputText = ""
    @State private var chatSending = false

    // MARK: - Phase Detection

    private var currentPhase: AnalysisType {
        if displayMatch.status.text.contains("\u{2705}") { return .postGame }
        if displayMatch.status.text.contains("\u{1F534}") { return .inProgress }
        return .preGame
    }

    private var activeSubPhase: LiveSubPhase? {
        guard currentPhase == .inProgress else { return nil }
        return currentLiveSubPhase(from: displayMatch)
    }

    private var currentSubPhaseText: String? {
        switch activeSubPhase {
        case .midFirstHalf:  return midFirstHalfText
        case .halfTime:      return halfTimeText
        case .midSecondHalf: return midSecondHalfText
        case nil:            return nil
        }
    }

    private var needsCurrentSubPhase: Bool {
        switch activeSubPhase {
        case .midFirstHalf:  return midFirstHalfText == nil
        case .halfTime:      return halfTimeText == nil
        case .midSecondHalf: return midSecondHalfText == nil
        case nil:            return false
        }
    }

    private var currentAnalysisText: String? {
        switch currentPhase {
        case .preGame:    return pregameText
        case .inProgress: return currentSubPhaseText
        case .postGame:   return postgameText
        }
    }

    private var currentPick: String? {
        switch currentPhase {
        case .preGame:    return pregamePick
        case .inProgress: return ingamePick
        case .postGame:   return postgamePick
        }
    }

    private var phaseWithData: AnalysisType? {
        if postgameText != nil { return .postGame }
        if midSecondHalfText != nil || halfTimeText != nil || midFirstHalfText != nil { return .inProgress }
        if pregameText != nil { return .preGame }
        return nil
    }

    // MARK: - Timeline Data

    private var analysisEntries: [(phase: String, timestamp: Date, text: String, pick: String?)] {
        var out: [(phase: String, timestamp: Date, text: String, pick: String?)] = []
        if let t = pregameText,      let ts = pregameTimestamp      { out.append(("Pre-Game",     ts, t, pregamePick)) }
        if let t = midFirstHalfText, let ts = midFirstHalfTimestamp { out.append(("Mid 1st Half", ts, t, nil)) }
        if let t = halfTimeText,     let ts = halfTimeTimestamp      { out.append(("Half Time",    ts, t, nil)) }
        if let t = midSecondHalfText, let ts = midSecondHalfTimestamp { out.append(("Mid 2nd Half", ts, t, nil)) }
        if let t = postgameText,     let ts = postgameTimestamp      { out.append(("Post-Game",    ts, t, postgamePick)) }
        return out
    }

    private var wallclockRefs: [(date: Date, timeValue: Double)] {
        buildWallclockRefsFromEvents(displaySummary?.events ?? [])
    }

    private var mergedTimeline: [UnifiedMatchEvent] {
        let events = displaySummary?.events ?? []
        let refs   = wallclockRefs
        let minTV  = events.map(\.timeValue).min() ?? 0
        let maxTV  = max(events.map(\.timeValue).max() ?? 0, 5400)
        let withAI = mergeAIAnalysisEntries(into: events, wallclockRefs: refs, analysisData: analysisEntries)
        let chat   = chatMessagesToUnifiedEvents(chatMessages, refs: refs, minTimeValue: minTV, maxTimeValue: maxTV)
        return (withAI + chat).sorted { a, b in
            if let da = a.wallclockDate, let db = b.wallclockDate, da != db { return da < db }
            if a.timeValue != b.timeValue { return a.timeValue < b.timeValue }
            return a.source.rawValue < b.source.rawValue
        }
    }

    // MARK: - Pick Badge

    private static func pickIsValid(_ pick: String, homeTeam: String, awayTeam: String) -> Bool {
        let separators = [" vs ", " versus ", " & ", " / ", " or "]
        guard !separators.contains(where: { pick.lowercased().contains($0) }) else { return false }
        let lower = pick.lowercased()
        return lower == homeTeam.lowercased() || lower == awayTeam.lowercased()
    }

    private var currentPickBadge: (text: String, color: Color)? {
        guard let predicted = currentPick else { return nil }
        let statusText  = displayGame.status.text
        let isCompleted = statusText.contains("\u{2705}")
        let isLive      = statusText.contains("\u{1F534}")
        if !isCompleted && !isLive { return ("AI Pick: \(predicted)", .blue) }
        if isLive                  { return ("AI Pick: \(predicted)", .blue) }
        let homeScore = Int(displayGame.homeScoreRaw ?? "") ?? 0
        let awayScore = Int(displayGame.awayScoreRaw ?? "") ?? 0
        if homeScore == awayScore  { return ("AI Pick: \(predicted) \u{2014} Draw", .gray) }
        let actual = homeScore > awayScore ? displayMatch.homeTeam : displayMatch.awayTeam
        return predicted == actual
            ? ("\u{2713} AI Pick: \(predicted)", .green)
            : ("\u{2717} AI Pick: \(predicted)", .red)
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            mainScrollContent
            MatchStickyHeader(
                match: displayMatch,
                game: displayGame,
                viewModel: viewModel,
                scrollOffset: scrollOffset
            )
        }
        .background(.regularMaterial)
        .safeAreaInset(edge: .bottom) {
            ChatInputBar(text: $chatInputText, isSending: chatSending, onSend: sendChatMessage)
        }
        .navigationTitle("Match Details")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            loadAllPhaseCache()
            loadChatMessages()
            summaryLoading = true
            summary = await viewModel.fetchMatchSummary(id: game.id)
            summaryLoading = false
            if chatSession == nil {
                chatSession = GameAnalysisService.buildChatSession(for: displayMatch, summary: displaySummary)
            }
            if displayMatch.status.text.contains("\u{1F534}") {
                startLocalLivePolling()
            }
            if currentAnalysisText == nil || needsReAnalysisForPick {
                await triggerPhaseAnalysis()
            }
        }
        .onDisappear {
            livePollingTask?.cancel()
            livePollingTask = nil
            viewModel.stopLivePolling()
        }
        .refreshable {
            livePollingTask?.cancel()
            livePollingTask = nil
            await viewModel.refresh()
            summaryLoading = true
            summary = await viewModel.fetchMatchSummary(id: game.id)
            summaryLoading = false
            if displayMatch.status.text.contains("\u{1F534}") {
                startLocalLivePolling()
            }
        }
        .onChange(of: summary?.match.status.text) { _, newStatus in
            guard let newStatus, newStatus.contains("\u{1F534}") else { return }
            if needsCurrentSubPhase { Task { await triggerPhaseAnalysis() } }
        }
    }

    // MARK: - Scroll Content

    private var mainScrollContent: some View {
        ScrollView {
            ScrollViewReader { proxy in
                VStack(spacing: 16) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: ScrollOffsetKey.self,
                            value: geo.frame(in: .named("scroll")).minY
                        )
                    }
                    .frame(height: 0)

                    Color.clear.frame(height: headerHeight)

                    MatchDetailsCard(game: displayGame, pickBadge: currentPickBadge)

                    MatchStatsCard(
                        stats: displaySummary?.stats ?? [],
                        isLoading: summaryLoading && displaySummary == nil
                    )

                    MatchTimelineCard(
                        events: mergedTimeline,
                        analysisLoading: analysisLoading,
                        chatMessages: chatMessages,
                        chatSending: chatSending,
                        homeAbbrev: displayGame.homeAbbrev,
                        awayAbbrev: displayGame.awayAbbrev,
                        homeColor:  displayGame.homeColor,
                        awayColor:  displayGame.awayColor
                    )

                    if reanalysisLoading {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Re-analyzing...").font(.caption).foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16)
                    }

                    if let err = errorMessage {
                        Text("\u{26A0} \(err)").font(.caption).foregroundColor(.red).padding(.horizontal)
                    }

                    Color.clear.frame(height: 60)
                        .id("bottom")
                }
                .onChange(of: chatMessages.count) { _, _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
        }
        .coordinateSpace(name: "scroll")
        .scrollDismissesKeyboard(.immediately)
        .onPreferenceChange(ScrollOffsetKey.self) { offset in scrollOffset = max(0, -offset) }
    }

    // MARK: - Phase Cache

    private func loadAllPhaseCache() {
        let gid = game.id
        let descriptor = FetchDescriptor<AnalysisCache>(predicate: #Predicate { $0.gameId == gid })
        guard let cached = try? modelContext.fetch(descriptor).first else {
            AppLog.debug("UI", "no cached analysis for game \(game.id)")
            return
        }
        let home = game.homeTeam
        let away = game.awayTeam

        pregameText      = cached.pregameAnalysis
        pregamePick      = cached.pregamePick.flatMap { Self.pickIsValid($0, homeTeam: home, awayTeam: away) ? $0 : nil }
        pregameTimestamp = cached.pregameTimestamp

        midFirstHalfText       = cached.midFirstHalfAnalysis
        midFirstHalfTimestamp  = cached.midFirstHalfTimestamp
        halfTimeText           = cached.halfTimeAnalysis
        halfTimeTimestamp      = cached.halfTimeTimestamp
        midSecondHalfText      = cached.midSecondHalfAnalysis
        midSecondHalfTimestamp = cached.midSecondHalfTimestamp

        ingamePick        = cached.ingamePick.flatMap  { Self.pickIsValid($0, homeTeam: home, awayTeam: away) ? $0 : nil }
        postgameText      = cached.postgameAnalysis
        postgamePick      = cached.postgamePick.flatMap { Self.pickIsValid($0, homeTeam: home, awayTeam: away) ? $0 : nil }
        postgameTimestamp = cached.postgameTimestamp

        AppLog.info("UI", "cache loaded for \(game.id): pre=\(pregamePick ?? "?") ht=\(halfTimeText != nil) post=\(postgamePick ?? "?")")

        if let cachedPhase = phaseWithData, cachedPhase < currentPhase {
            AppLog.info("UI", "phase advanced to \(currentPhase) — triggering re-analysis")
            needsReAnalysisForPick = true
        }
        if currentPhase == .inProgress, needsCurrentSubPhase { needsReAnalysisForPick = true }
        if !needsReAnalysisForPick {
            switch currentPhase {
            case .preGame:    if pregameText != nil && pregamePick == nil         { needsReAnalysisForPick = true }
            case .inProgress: if currentSubPhaseText != nil && ingamePick == nil  { needsReAnalysisForPick = true }
            case .postGame:   if postgameText != nil && postgamePick == nil       { needsReAnalysisForPick = true }
            }
        }
        if currentPhase >= .inProgress, pregameText != nil     { pregameCollapsed = false }
        if currentPhase == .postGame, midSecondHalfText != nil { ingameCollapsed  = false }
    }

    private func savePhaseAnalysis(text: String, pick: String?) {
        let gid = displayGame.id
        let descriptor = FetchDescriptor<AnalysisCache>(predicate: #Predicate { $0.gameId == gid })
        let cache: AnalysisCache
        if let existing = try? modelContext.fetch(descriptor).first {
            cache = existing
        } else {
            cache = AnalysisCache(gameId: displayGame.id)
            modelContext.insert(cache)
        }

        switch currentPhase {
        case .preGame:
            cache.pregameAnalysis = text; cache.pregamePick = pick; cache.pregameTimestamp = Date()
            pregameText = text; pregamePick = pick; pregameTimestamp = Date()

        case .inProgress:
            guard let sub = activeSubPhase else { return }
            switch sub {
            case .midFirstHalf:
                cache.midFirstHalfAnalysis = text; cache.midFirstHalfPick = pick; cache.midFirstHalfTimestamp = Date()
                midFirstHalfText = text; midFirstHalfTimestamp = Date()
            case .halfTime:
                cache.halfTimeAnalysis = text; cache.halfTimePick = pick; cache.halfTimeTimestamp = Date()
                halfTimeText = text; halfTimeTimestamp = Date()
            case .midSecondHalf:
                cache.midSecondHalfAnalysis = text; cache.midSecondHalfPick = pick; cache.midSecondHalfTimestamp = Date()
                midSecondHalfText = text; midSecondHalfTimestamp = Date()
            }
            cache.ingamePick = pick; cache.ingameTimestamp = Date()
            ingamePick = pick

        case .postGame:
            cache.postgameAnalysis = text; cache.postgamePick = pick; cache.postgameTimestamp = Date()
            postgameText = text; postgamePick = pick; postgameTimestamp = Date()
        }

        try? modelContext.save()
        AppLog.info("UI", "saved \(currentPhase) for \(displayGame.id): pick=\(pick ?? "none")")
    }

    // MARK: - Analysis Triggers

    private func triggerPhaseAnalysis() async {
        let phase = currentPhase
        analysisLoading = true

        if phase == .inProgress {
            guard let sub = activeSubPhase else { analysisLoading = false; return }
            AppLog.info("UI", "generating \(sub.rawValue) for \(displayGame.id)")
            if let subText = await GameAnalysisService.generateLiveSubPhaseAnalysis(
                for: displayMatch, summary: displaySummary, phase: sub,
                rosterContext: nil, formContext: nil
            ) {
                let pickText = GameAnalysisService.pickPrompt(
                    analysis: subText, homeTeam: game.homeTeam,
                    awayTeam: game.awayTeam, previousPick: currentPick
                )
                let winner = await resolvePick(prompt: pickText)
                await MainActor.run { savePhaseAnalysis(text: subText, pick: winner) }
            }
        } else {
            let pgText   = phase == .postGame ? pregameText : nil
            let subParts = [
                midFirstHalfText.map  { "Mid First Half: \($0)" },
                halfTimeText.map      { "Half Time: \($0)" },
                midSecondHalfText.map { "Mid Second Half: \($0)" }
            ].compactMap { $0 }
            let igContext = subParts.isEmpty ? nil : subParts.joined(separator: "\n")
            AppLog.info("UI", "generating \(phase) for \(displayGame.id)")
            if let result = await GameAnalysisService.generateAnalysis(
                for: displayMatch, summary: displaySummary,
                previousPick: currentPick,
                pregameAnalysis: pgText,
                ingameAnalysis: igContext,
                modelContext: modelContext
            ) {
                await MainActor.run { savePhaseAnalysis(text: result.text, pick: result.aiPredictedWinner) }
            }
        }
        await MainActor.run { analysisLoading = false }
    }

    private func triggerLiveSubPhase(phase: LiveSubPhase) async {
        AppLog.info("UI", "triggering \(phase.rawValue) for \(game.id)")
        if let subText = await GameAnalysisService.generateLiveSubPhaseAnalysis(
            for: displayMatch, summary: displaySummary, phase: phase
        ) {
            let pickText = GameAnalysisService.pickPrompt(
                analysis: subText, homeTeam: game.homeTeam,
                awayTeam: game.awayTeam, previousPick: ingamePick
            )
            let winner = await resolvePick(prompt: pickText)
            await MainActor.run { savePhaseAnalysis(text: subText, pick: winner) }
        }
    }

    private func reAnalyze(with feedback: String) async {
        reanalysisLoading = true
        AppLog.info("UI", "re-analyzing \(currentPhase) for \(game.id)")
        if let result = await GameAnalysisService.generateAnalysis(
            for: displayMatch, summary: displaySummary,
            feedback: feedback, oldAnalysis: currentAnalysisText,
            previousPick: currentPick, modelContext: modelContext
        ) {
            savePhaseAnalysis(text: result.text, pick: result.aiPredictedWinner)
        }
        reanalysisLoading = false
    }

    // MARK: - Local Live Polling

    /// Poll match summary every 60s while match is live.
    private func startLocalLivePolling() {
        livePollingTask?.cancel()
        let matchId = game.id
        livePollingTask = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(60))
                    guard !Task.isCancelled else { break }
                    let newSummary = await viewModel.fetchMatchSummary(id: matchId)
                    await MainActor.run { summary = newSummary }
                } catch {
                    break
                }
            }
        }
    }

    /// Two-attempt pick resolution: Apple Intelligence first, MLX fallback.
    private func resolvePick(prompt: String) async -> String? {
        let model = SystemLanguageModel.default
        if case .available = model.availability {
            for attempt in 1...2 {
                let input = attempt == 1 ? prompt
                    : "Pick exactly one: \"\(game.homeTeam)\" or \"\(game.awayTeam)\". Write ONLY the team name."
                do {
                    let session = LanguageModelSession(
                        model: model, instructions: "You must pick one team exactly as written.")
                    let response = try await session.respond(to: input)
                    let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let winner = [game.homeTeam, game.awayTeam].first(where: { $0 == text }) { return winner }
                } catch {
                    AppLog.warning("UI", "pick attempt \(attempt) failed: \(error.localizedDescription)")
                }
            }
            return nil
        } else {
            if let mlxPick = await MLXAnalysisService.generatePick(prompt: prompt) {
                return [game.homeTeam, game.awayTeam].first { $0 == mlxPick }
            }
            return nil
        }
    }

    // MARK: - Chat

    private func loadChatMessages() {
        let gid = displayGame.id
        let descriptor = FetchDescriptor<ChatMessage>(
            predicate: #Predicate { $0.gameId == gid },
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        chatMessages = (try? modelContext.fetch(descriptor)) ?? []
        AppLog.debug("UI", "loaded \(chatMessages.count) messages for \(gid)")
    }

    private func sendChatMessage() {
        let text = chatInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !chatSending else { return }
        chatInputText = ""
        chatSending   = true
        let userMsg = ChatMessage(gameId: displayGame.id, role: "user", content: text, timestamp: Date())
        modelContext.insert(userMsg)
        chatMessages.append(userMsg)
        try? modelContext.save()
        Task {
            let match = displayMatch
            let summ = displaySummary
            let session = chatSession
            let livePrefix = summ.map { "Live: \($0.match.homeTeam) \($0.match.homeScoreDisplay)-\($0.match.awayScoreDisplay) \($0.match.awayTeam) [\($0.match.status.text)]\n\n" } ?? ""
            let fullMessage = livePrefix + text

            let reply: String?
            if #available(iOS 26.0, *), let session {
                reply = await GameAnalysisService.generateChatResponse(session: session, userMessage: fullMessage)
            } else {
                reply = await GameAnalysisService.generateChatResponseMLX(for: match, summary: summ, userMessage: fullMessage)
            }

            if let reply {
                let aiMsg = ChatMessage(gameId: displayGame.id, role: "assistant", content: reply, timestamp: Date())
                modelContext.insert(aiMsg)
                chatMessages.append(aiMsg)
                try? modelContext.save()
            }
            chatSending = false
        }
    }
}

// MARK: - Preview

#Preview("Post-game") {
    NavigationStack {
        MatchDetailView(game: .preview, viewModel: WorldCupViewModel())
    }
}
