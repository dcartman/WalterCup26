import Foundation

/// Parse AI response text that may contain `<think>...</think>` blocks
/// (used by reasoning models like MiniCPM5).
///
/// Returns the thinking content and the cleaned response separately.
struct AnalysisTextParser {
    /// Extract `<think>...</think>` block from text.
    /// Returns `nil` for thinking if no block found.
    static func parse(_ text: String) -> (thinking: String?, response: String) {
        guard let start = text.range(of: "<think>"),
              let end = text.range(of: "</think>"),
              start.upperBound < end.lowerBound else {
            return (nil, text)
        }
        let thinking = String(text[start.upperBound..<end.lowerBound])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var response = text
        response.removeSubrange(start.lowerBound..<end.upperBound)
        response = response.trimmingCharacters(in: .whitespacesAndNewlines)
        return (thinking.isEmpty ? nil : thinking, response)
    }
}
