import Foundation
import os
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace
import HuggingFace
import Tokenizers

// MARK: - MLX-based Game Analysis (Fallback, Apple Intelligence unavailable)

/// Uses `prism-ml/Ternary-Bonsai-1.7B-mlx-2bit` (~0.5 GB) for on-device analysis.
///
/// Loaded once, cached in memory. Subsequent calls reuse cached container.
/// Web search tool available to the model via MLXLMCommon tool dispatch.
struct MLXAnalysisService {

    /// Thread-safe cache for model container.
    private static let modelLock = OSAllocatedUnfairLock(initialState: Optional<ModelContainer>.none)

    /// Track which model ID is cached (for cache invalidation on switch).
    private static var cachedModelID: String?

    private static var cachedContainer: ModelContainer? {
        get { modelLock.withLock { $0 } }
        set { modelLock.withLock { $0 = newValue } }
    }

    /// Whether we've configured the GPU memory cache limit yet.
    private static var didConfigureCache = false

    /// Configure MLX GPU buffer cache to prevent unbounded memory growth.
    /// Called once on first load. Caps recycled buffers at 8 MB — prevents
    /// the cache from growing to several GB across multiple analysis calls.
    private static func configureCacheLimit() {
        guard !didConfigureCache else { return }
        didConfigureCache = true

        // Default cache limit on iOS can grow to GB scale.
        // 8 MB is enough for buffer reuse without unbounded growth.
        Memory.cacheLimit = 8 * 1_048_576
        AppLog.debug("MLX", "cache limit set to 8 MB")
    }

    /// Clear MLX GPU cached buffers and schedule model container eviction.
    /// Call after each analysis to keep memory in check.
    private static func cleanupMemory() {
        // Free GPU buffer cache — this is the main source of growth.
        Memory.clearCache()

        // Log memory state for debugging.
        let snap = Memory.snapshot()
        AppLog.debug("MLX", "mem after cleanup: active=\(snap.activeMemory) cache=\(snap.cacheMemory)")
    }

    /// Web search tool spec (JSON schema) for MLX ChatSession.
    private static var webSearchToolSpec: [String: any Sendable] {
        [
            "type": "function",
            "function": [
                "name": "web_search",
                "description": "Search the web for football/soccer info: team histories, player stats, standings, match results. Keep queries concise.",
                "parameters": [
                    "type": "object",
                    "properties": [
                        "query": [
                            "type": "string",
                            "description": "Search query for finding current football/soccer information"
                        ]
                    ],
                    "required": ["query"]
                ] as [String: any Sendable]
            ] as [String: any Sendable]
        ]
    }

    /// Historical DB query tool spec (JSON schema) for MLX ChatSession.
    private static var historicalDBQueryToolSpec: [String: any Sendable] {
        [
            "type": "function",
            "function": [
                "name": "query_world_cup_history",
                "description": """
                    Query historical World Cup data (1930-2022, men's + women's) via read-only SQL.
                    Tables: teams(team_id, team_name, team_code, region_name),
                    tournaments(tournament_id, year, host_country, winner, count_teams),
                    matches(match_id, tournament_id, home_team_name, away_team_name, home_team_score,
                    away_team_score, stage_name, group_name, match_date, draw),
                    rankings(rank, team_name, points),
                    team_name_mapping(variant, canonical).
                    Only SELECT allowed. Max 100 rows.
                    """.trimmingCharacters(in: .whitespacesAndNewlines),
                "parameters": [
                    "type": "object",
                    "properties": [
                        "query": [
                            "type": "string",
                            "description": "SQL SELECT query against the historical World Cup database"
                        ]
                    ],
                    "required": ["query"]
                ] as [String: any Sendable]
            ] as [String: any Sendable]
        ]
    }

    /// Dispatch handler for MLX tool calls. Called by ChatSession when model requests web_search.
    private static let webSearchDispatch: @Sendable (ToolCall) async throws -> String = { call in
        guard call.function.name == "web_search" else {
            throw WebSearchError.invalidQuery
        }
        let args = call.function.arguments
        guard case .string(let query) = args["query"] else {
            throw WebSearchError.invalidQuery
        }
        return try await performWebSearch(query: query)
    }

    /// Dispatch handler for MLX tool calls. Called by ChatSession when model requests query_world_cup_history.
    private static let historicalDBQueryDispatch: @Sendable (ToolCall) async throws -> String = { call in
        let args = call.function.arguments
        guard case .string(let query) = args["query"] else {
            return "Error: Missing query parameter"
        }
        return try await HistoricalDatabaseTool.executeQuery(query)
    }

    /// Generate analysis text for game using on-device MLX model.
    /// Includes web_search tool so model can look up team/player info.
    /// Frees model container from memory after 30s of inactivity.
    /// Returns raw text with "PICK: TeamName" first line (parsed by GameAnalysisService).
    static func generateAnalysis(
        for match: Match, summary: MatchSummary? = nil,
        feedback: String? = nil,
        oldAnalysis: String? = nil,
        previousPick: String? = nil,
        pregameAnalysis: String? = nil,
        ingameAnalysis: String? = nil,
        rosterContext: String? = nil,
        formContext: String? = nil,
        statsContext: String? = nil,
        lastFiveGamesContext: String? = nil) async -> String? {

        let type = GameAnalysisService.analysisType(for: match.status.text)
        let promptText = GameAnalysisService.prompt(
            for: match, summary: summary, type: type,
            feedback: feedback,
            oldAnalysis: oldAnalysis,
            previousPick: previousPick,
            pregameAnalysis: pregameAnalysis,
            ingameAnalysis: ingameAnalysis,
            rosterContext: rosterContext,
            formContext: formContext,
            statsContext: statsContext,
            lastFiveGamesContext: lastFiveGamesContext,
            settings: SettingsManager.shared.load())

        // 1. Get or load model
        let container: ModelContainer
        if let existing = cachedContainer {
            container = existing
            AppLog.debug("MLX", "using cached model container")
        } else {
            guard let loaded = await loadModel() else {
                AppLog.error("MLX", "model load failed")
                return nil
            }
            cachedContainer = loaded
            container = loaded
        }

        configureCacheLimit()

        // 2. Generate with tool support
        AppLog.info("MLX", "generating \(type) analysis: \(match.homeTeam) vs \(match.awayTeam)")
        let personality = GameAnalysisService.personalityInstruction()
        let session = ChatSession(
            container,
            instructions: """
                You are a football (soccer) analyst. Analyze the match using the data provided.
                Do NOT search for the match itself. Use web_search only for player
                backgrounds, team history, recent form, or head-to-head stats.
                Answer concisely in 3-4 sentences. Do NOT pick a winner.
                \(personality)
                """,
            generateParameters: GenerateParameters(
                maxTokens: 300,
                temperature: 0.6
            ),
            tools: [webSearchToolSpec],
            toolDispatch: webSearchDispatch
        )

        var result: String?
        do {
            for attempt in 1...2 {
                let input = attempt == 1 ? promptText : "Write a brief analysis (3-4 sentences). Do NOT pick a winner."
                let response = try await session.respond(to: input)
                let text = response.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                AppLog.info("MLX", "analysis generated (\(text.count) chars, attempt=\(attempt))")
                result = text
                break
            }
            if result == nil {
                AppLog.warning("MLX", "empty response")
            }
        } catch {
            AppLog.error("MLX", "generation failed: \(error.logDescription)")
            result = nil
        }

        cleanupMemory()
        return result
    }

    /// Generate a winner pick from a short prompt (Phase 2).
    /// Returns the raw response text — caller validates it matches a team name.
    static func generatePick(prompt: String) async -> String? {
        let container: ModelContainer
        if let existing = cachedContainer {
            container = existing
        } else {
            guard let loaded = await loadModel() else {
                AppLog.error("MLX", "model load failed for pick")
                return nil
            }
            cachedContainer = loaded
            container = loaded
        }

        configureCacheLimit()

        AppLog.info("MLX", "generating pick from analysis")
        let session = ChatSession(
            container,
            instructions: LocalizedString.pickInstructions,
            generateParameters: GenerateParameters(maxTokens: 50, temperature: 0.3)
        )

        var result: String?
        do {
            let response = try await session.respond(to: prompt)
            let text = response.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                result = text
                AppLog.info("MLX", "pick generated: \(text)")
            }
        } catch {
            AppLog.error("MLX", "pick generation failed: \(error.logDescription)")
        }

        cleanupMemory()
        return result
    }

    /// Generate analysis for a specific live sub-phase.
    static func generateSubPhaseAnalysis(for match: Match, summary: MatchSummary? = nil, phase: LiveSubPhase, rosterContext: String? = nil, formContext: String? = nil, lastFiveGamesContext: String? = nil) async -> String? {
        let container: ModelContainer
        if let existing = cachedContainer {
            container = existing
        } else {
            guard let loaded = await loadModel() else {
                AppLog.error("MLX", "model load failed for sub-phase")
                return nil
            }
            cachedContainer = loaded
            container = loaded
        }

        configureCacheLimit()

        let context = GameAnalysisService.gameContext(from: match, events: summary?.events ?? [])
        let minute = extractMatchMinute(from: match.status.text)?.minute
        let prompt = GameAnalysisService.promptLiveSubphase(phase, minute: minute, context: context)

        AppLog.info("MLX", "generating \(phase.rawValue) sub-phase analysis")
        let personality = GameAnalysisService.personalityInstruction()
        let session = ChatSession(
            container,
            instructions: """
                \(LocalizedString.subPhaseAnalysis)
                \(personality)
                """,
            generateParameters: GenerateParameters(maxTokens: 200, temperature: 0.5)
        )

        var result: String?
        do {
            let response = try await session.respond(to: prompt)
            let text = response.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            if !text.isEmpty {
                result = text
                AppLog.info("MLX", "\(phase.rawValue) analysis: \(text.count) chars")
            }
        } catch {
            AppLog.error("MLX", "sub-phase generation failed: \(error.logDescription)")
        }

        cleanupMemory()
        return result
    }

    /// Download + load model. Returns nil on any error.
    /// Model ID read from SettingsManager (AIModel selection).
    /// Invalidates cached container if model selection changed.
    private static func loadModel() async -> ModelContainer? {
        let modelID = SettingsManager.shared.load().aiModel.mlxModelID ?? "prism-ml/Ternary-Bonsai-1.7B-mlx-2bit"

        // Invalidate cache if model changed
        if cachedModelID != nil, cachedModelID != modelID {
            AppLog.info("MLX", "model switched from \(cachedModelID ?? "nil") to \(modelID), clearing cache")
            cachedContainer = nil
            cachedModelID = nil
        }

        let maxAttempts = 3
        for attempt in 1...maxAttempts {
            AppLog.info("MLX", "loading model \(modelID)... attempt \(attempt)/\(maxAttempts)")

            do {
                let loaded = try await #huggingFaceLoadModelContainer(
                    configuration: ModelConfiguration(id: modelID)
                ) { progress in
                    let pct = Int(progress.fractionCompleted * 100)
                    if pct % 10 == 0 || pct < 10 {
                        AppLog.debug("MLX", "download: \(pct)%")
                    }
                }
                AppLog.info("MLX", "model loaded successfully")
                cachedModelID = modelID
                return loaded
            } catch {
                let ns = error as NSError
                AppLog.error("MLX", "attempt \(attempt)/\(maxAttempts) failed: \(ns.domain)/\(ns.code): \(ns.localizedDescription)")
                if let reason = ns.localizedFailureReason {
                    AppLog.error("MLX", "  reason: \(reason)")
                }
                if let underlying = ns.userInfo[NSUnderlyingErrorKey] {
                    AppLog.error("MLX", "  underlying: \(underlying)")
                }

                if attempt < maxAttempts {
                    let delay = UInt64(attempt) * 2 // 2s, 4s
                    AppLog.info("MLX", "retrying in \(delay)s...")
                    try? await Task.sleep(for: .seconds(Double(delay)))
                }
            }
        }

        AppLog.error("MLX", "all \(maxAttempts) attempts failed")
        return nil
    }

    /// Generate a chat response (MLX fallback — returns nil for now).
    /// Generate chat response via MLX model fallback.
    static func generateChatResponse(context: String, conversation: String) async -> String? {
        // 1. Get or load model
        let container: ModelContainer
        if let existing = cachedContainer {
            container = existing
            AppLog.debug("MLX", "using cached model for chat response")
        } else {
            guard let loaded = await loadModel() else {
                AppLog.error("MLX", "model load failed for chat")
                return nil
            }
            cachedContainer = loaded
            container = loaded
        }

        configureCacheLimit()

        // 2. Build prompt
        let promptText = """
        You are a football (soccer) analyst in a live match chat.

        Match Context:
        \(context)

        Chat History:
        \(conversation)

        Answer the user's question directly and conversationally.
        Keep response to 2-3 sentences maximum.
        Do NOT provide a full match analysis.
        """

        // 3. Generate response
        AppLog.info("MLX", "generating chat response via MLX")
        let personality = GameAnalysisService.personalityInstruction()
        let session = ChatSession(
            container,
            instructions: "You are a football analyst in a live match chat. Answer user questions directly and conversationally. Keep responses brief (2-3 sentences max). Do NOT provide unsolicited analysis. \(personality)",
            tools: [webSearchToolSpec, historicalDBQueryToolSpec],
            toolDispatch: { call in
                switch call.function.name {
                case "web_search": return try await webSearchDispatch(call)
                case "query_world_cup_history": return try await historicalDBQueryDispatch(call)
                default: return "Unknown tool: \(call.function.name)"
                }
            }
        )

        do {
            let result = try await session.respond(to: promptText)
            let text = result.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                AppLog.info("MLX", "chat response generated (\(text.count) chars)")
                return text
            }
        } catch {
            AppLog.warning("MLX", "chat response failed: \(error.localizedDescription)")
        }

        return nil
    }
}

private extension Error {
    var logDescription: String {
        let ns = self as NSError
        return "\(ns.domain)/\(ns.code): \(ns.localizedDescription)"
    }
}
