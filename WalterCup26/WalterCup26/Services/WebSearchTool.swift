import Foundation
import FoundationModels

// MARK: - Shared Web Search Logic

/// Perform a web search using DuckDuckGo Instant Answer API + Wikipedia fallback.
/// Used by both Apple Intelligence (FoundationModels) and MLX.
@Sendable
func performWebSearch(query: String) async throws -> String {
    AppLog.info("WebTool", "searching: \(query)")

    guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
          let url = URL(string: "https://api.duckduckgo.com/?q=\(encoded)&format=json&no_html=1&skip_disambig=1") else {
        throw WebSearchError.invalidQuery
    }

    var request = URLRequest(url: url)
    request.setValue("WorldCup26/1.0", forHTTPHeaderField: "User-Agent")
    request.timeoutInterval = 10

    let (data, response) = try await URLSession.shared.data(for: request)

    guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
        let code = (response as? HTTPURLResponse)?.statusCode ?? -1
        AppLog.warning("WebTool", "HTTP \(code) for query: \(query)")
        throw WebSearchError.httpError(code)
    }

    let result = try parseDuckDuckGoResponse(data: data)

    // If DuckDuckGo returned nothing useful, fallback to Wikipedia
    if result.contains("No results found") {
        AppLog.debug("WebTool", "DDG empty, trying Wikipedia fallback for: \(query)")
        if let wikiResult = try? await wikipediaFallbackSearch(query: query) {
            AppLog.info("WebTool", "Wikipedia result: \(wikiResult.count) chars")
            return wikiResult
        }
    }

    AppLog.info("WebTool", "result: \(result.count) chars for query: \(query)")
    return result
}

// MARK: - Wikipedia Fallback (standalone, Sendable-safe)

/// Reformulate a query into Wikipedia-friendly formats and try each.
/// Shared between Apple Intelligence and MLX paths.
@Sendable
func wikipediaFallbackSearch(query: String) async throws -> String? {
    let tries = wikipediaQueries(for: query)
    for alt in tries {
        AppLog.debug("WebTool", "wiki trying: \(alt)")
        if let result = try? await wikipediaLookup(query: alt) {
            return result
        }
    }
    return nil
}

/// Generate alternative query formulations for Wikipedia.
@Sendable
func wikipediaQueries(for query: String) -> [String] {
    let lower = query.lowercased()
    var alts: [String] = [query]

    if lower.contains("world cup") || lower.contains("wc") {
        alts.append("2026 FIFA World Cup")
        alts.append("FIFA World Cup")
    }

    let stripped = query
        .replacingOccurrences(of: "(?i)\\bWorld\\s*Cup\\s*2026\\b", with: "", options: .regularExpression)
        .replacingOccurrences(of: "(?i)\\bfifa\\b", with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)
    if !stripped.isEmpty && stripped != query {
        alts.append(stripped + " national football team")
        alts.append(stripped)
    }

    alts.append("2026 FIFA World Cup squads")
    alts.append("2026 FIFA World Cup qualification")

    return alts
}

/// Search Wikipedia with a single query and return formatted results.
@Sendable
func wikipediaLookup(query: String) async throws -> String? {
    guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
          let searchURL = URL(string: "https://en.wikipedia.org/w/api.php?action=opensearch&search=\(encoded)&limit=3&format=json") else {
        return nil
    }

    var req = URLRequest(url: searchURL)
    req.setValue("WorldCup26/1.0", forHTTPHeaderField: "User-Agent")
    req.timeoutInterval = 10

    let (data, resp) = try await URLSession.shared.data(for: req)
    guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return nil }

    guard let json = try JSONSerialization.jsonObject(with: data) as? [Any], json.count >= 4 else { return nil }
    guard let titles = json[1] as? [String],
          let descriptions = json[2] as? [String],
          json[3] is [String],
          !titles.isEmpty else { return nil }

    var results: [String] = []
    for idx in 0..<min(titles.count, 3) {
        let title = titles[idx]
        if idx < descriptions.count, !descriptions[idx].isEmpty {
            results.append("• \(title): \(descriptions[idx])")
        } else {
            results.append("• \(title)")
        }
        if idx == 0 {
            if let summary = try? await wikipediaSummary(title: title) {
                results.append("  \(summary)")
            }
        }
    }

    return "[Wikipedia] \(results.joined(separator: "\n"))"
}

/// Fetch a short plain-text summary for a Wikipedia page.
@Sendable
func wikipediaSummary(title: String) async throws -> String? {
    guard let encoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
          let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)") else {
        return nil
    }

    var req = URLRequest(url: url)
    req.setValue("WorldCup26/1.0", forHTTPHeaderField: "User-Agent")
    req.timeoutInterval = 8

    let (data, resp) = try await URLSession.shared.data(for: req)
    guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return nil }

    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let extract = json["extract"] as? String, !extract.isEmpty else { return nil }

    let trimmed = extract.prefix(300).trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.count < extract.count {
        return trimmed + "…"
    }
    return trimmed
}

// MARK: - Parse DDG (standalone)

nonisolated func parseDuckDuckGoResponse(data: Data) throws -> String {
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw WebSearchError.badResponse
    }

    var parts: [String] = []

    if let abstract = json["AbstractText"] as? String, !abstract.isEmpty {
        if let source = json["AbstractURL"] as? String, !source.isEmpty {
            parts.append("[Summary] \(abstract)\nSource: \(source)")
        } else {
            parts.append("[Summary] \(abstract)")
        }
    }

    if let infobox = json["Infobox"] as? [String: Any], let content = infobox["content"] as? [[String: Any]] {
        var infoLines: [String] = []
        for entry in content {
            if let label = entry["label"] as? String,
               let value = entry["value"] as? String {
                infoLines.append("  \(label): \(value)")
            } else if let label = entry["label"] as? String,
                      let values = entry["value"] as? [String] {
                infoLines.append("  \(label): \(values.joined(separator: ", "))")
            }
        }
        if !infoLines.isEmpty {
            parts.append("[Info]\n\(infoLines.joined(separator: "\n"))")
        }
    }

    if let topics = json["RelatedTopics"] as? [[String: Any]] {
        var topicLines: [String] = []
        for topic in topics.prefix(5) {
            if let text = topic["Text"] as? String, !text.isEmpty {
                let clean = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                topicLines.append("  • \(clean)")
            }
            if let subTopics = topic["Topics"] as? [[String: Any]] {
                for sub in subTopics.prefix(3) {
                    if let text = sub["Text"] as? String, !text.isEmpty {
                        let clean = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                        topicLines.append("  • \(clean)")
                    }
                }
            }
        }
        if !topicLines.isEmpty {
            parts.append("[Related]\n\(topicLines.joined(separator: "\n"))")
        }
    }

    if let results = json["Results"] as? [[String: Any]] {
        var resultLines: [String] = []
        for result in results.prefix(3) {
            if let text = result["Text"] as? String, !text.isEmpty {
                let clean = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                resultLines.append("  • \(clean)")
            }
        }
        if !resultLines.isEmpty {
            parts.append("[Results]\n\(resultLines.joined(separator: "\n"))")
        }
    }

    if parts.isEmpty {
        return "No results found for query: \(String(describing: json["Query"] as? String ?? "unknown"))"
    }

    return parts.joined(separator: "\n\n")
}

// MARK: - Web Search Tool for SystemLanguageModel

/// Arguments for the web search tool.
@Generable(description: "Search query for finding current football/soccer information")
struct WebSearchArguments {
    let query: String
}

/// A tool that lets the on-device LLM search the web for current information
/// about teams, players, match history, standings, etc.
struct WebSearchTool: Tool {
    typealias Arguments = WebSearchArguments
    typealias Output = String

    let name: String = "web_search"
    let description: String = """
        Search the web for current football/soccer information. Use this to find \
        team histories, player stats, recent form, standings, and match results. \
        Keep queries specific and concise.
        """

    @concurrent
    func call(arguments: WebSearchArguments) async throws -> String {
        try await performWebSearch(query: arguments.query)
    }
}

// MARK: - Errors

enum WebSearchError: Error {
    case invalidQuery
    case httpError(Int)
    case badResponse
}
