import Foundation

public enum ToneFlag: String, Codable, Sendable {
    case empty
    case clean
    case passive
    case cold
    case robotic

    public var badgeLabel: String? {
        switch self {
        case .empty: nil
        case .clean: nil
        case .passive: "Sounds passive-aggressive"
        case .cold: "Reads a bit cold"
        case .robotic: "Sounds like AI"
        }
    }
}

public enum LocalToneRadar {
    private static let passivePatterns = [
        "whatever",
        "do it your way",
        "fine.",
        "if you say so",
        "no worries at all",
        "as per my last",
        "per my previous",
        "just checking in again",
    ]

    private static let roboticPhrases = [
        "i hope this finds you well",
        "i hope this email finds you",
        "delve",
        "kindly",
        "certainly",
        "at your earliest convenience",
        "i regret to inform you",
        "leverage",
        "utilize",
        "rest assured",
    ]

    private static let hinglishMarkers = [
        "bhai", "yaar", "kal", "aaj", "subah", "shaam", "kar", "karna", "kardo",
        "hai", "hain", "nahi", "nhi", "bhej", "milte", "batana", "hojayega",
        "theek", "acha", "matlab", "baat", "abhi", "thoda", "zyada", "bol",
    ]

    public static func analyze(_ text: String) -> ToneFlag {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        let lower = trimmed.lowercased()

        if roboticPhrases.contains(where: { lower.contains($0) }) {
            return .robotic
        }
        if passivePatterns.contains(where: { lower.contains($0) }) || lower == "fine" || lower == "k" || lower == "k." {
            return .passive
        }
        if trimmed.count <= 8 && lower.hasSuffix(".") && !lower.contains("?") {
            return .cold
        }
        return .clean
    }

    public static func looksHinglish(_ text: String) -> Bool {
        let words = text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let matches = words.filter { hinglishMarkers.contains($0) }.count
        return matches >= 2
    }

    /// 0ms offline cleanup used when no API key is configured or offline.
    public static func quickClean(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for (src, dst) in [("tmrw","tomorrow"), ("cant","can't"), ("dont","don't"), ("wont","won't"), ("im","I'm"), ("u","you"), ("pls","please")] {
            result = result.replacingOccurrences(of: "\\b" + src + "\\b", with: dst, options: .regularExpression)
        }
        if let first = result.first {
            result = first.uppercased() + result.dropFirst()
        }
        return result
    }
}

public enum DiffSegment: Equatable, Sendable {
    case same(String)
    case changed(String)
}

public enum WordDiff {
    public static func compute(original: String, updated: String) -> [DiffSegment] {
        let oldSet = Set(
            original.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
        )
        let tokens = updated.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        return tokens.map { token in
            let normalized = token.lowercased().trimmingCharacters(in: CharacterSet.punctuationCharacters)
            if normalized.isEmpty || oldSet.contains(normalized) {
                return .same(token)
            }
            return .changed(token)
        }
    }
}
