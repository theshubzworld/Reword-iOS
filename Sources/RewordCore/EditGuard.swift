import Foundation

// Replace only a visible selection or the exact suffix captured when the request started.
public struct EditSnapshot: Equatable {
    public let document: UUID
    public let before: String?
    public let after: String?
    public let selected: String
    public init(_ document: UUID, _ before: String?, _ after: String?, _ selected: String?) {
        self.document = document
        self.before = before
        self.after = after
        self.selected = selected ?? ""
    }
    public var source: String { selected.isEmpty ? (before ?? "") : selected }
    public func canReplace(_ now: EditSnapshot) -> Bool {
        guard self == now, !source.isEmpty else { return false }
        if !selected.isEmpty { return true }
        // Limit repeated deletes to simple short drafts. Composed/complex text requires selection.
        return (after ?? "").isEmpty && source.utf16.count <= 160 && source.allSatisfy { $0.utf16.count == 1 }
    }
    public func canUndo(in now: EditSnapshot, inserted: String) -> Bool {
        guard document == now.document, !inserted.isEmpty, inserted.utf16.count <= 160,
              inserted.allSatisfy({ $0.utf16.count == 1 }), now.selected.isEmpty,
              let left = now.before, left.hasSuffix(inserted), after == now.after else { return false }
        let prefix = selected.isEmpty ? "" : (before ?? "")
        return String(left.dropLast(inserted.count)) == prefix
    }
}

public enum Typing {
    public static func word(_ text: String) -> String {
        String(text.reversed().prefix { $0.isLetter || $0 == "'" }.reversed())
    }
    public static func shortcut(_ word: String, _ list: String) -> String? {
        guard !word.isEmpty else { return nil }
        for line in list.components(separatedBy: .newlines) {
            let parts = line.split(separator: "=", maxSplits: 1)
            if parts.count == 2, parts[0].lowercased() == word.lowercased() { return String(parts[1]) }
        }
        return nil
    }
    public static func capitalize(_ before: String) -> Bool {
        before.isEmpty || before.hasSuffix("\n") || (before.last == " " && ".!?".contains(before.dropLast().last ?? " "))
    }
}

// Position the test caret between two grapheme-safe strings.
struct PracticeBuffer {
    private(set) var left = ""
    private(set) var right = ""
    mutating func insert(_ value: String) { left += value }
    mutating func delete() { if !left.isEmpty { left.removeLast() } }
    mutating func move(_ offset: Int) {
        if offset < 0 {
            let count = -max(offset,-left.count)
            right = String(left.suffix(count)) + right
            left.removeLast(count)
        } else if offset > 0 {
            let count = min(offset,right.count)
            left += String(right.prefix(count))
            right.removeFirst(count)
        }
    }
}

/// A short, horizontal gesture enters cursor mode without waiting for the hold timer.
/// Accumulate sub-character distance and discard old momentum on reversal.
struct SpacebarCursor {
    private(set) var active = false
    private var lastX = 0.0
    private var remainder = 0.0
    private var lastDirection = 0
    mutating func engage() { active = true }

    mutating func drag(x: Double, y: Double, speed: Int) -> Int {
        guard x.isFinite && y.isFinite else { return 0 }
        let step: Double = speed == 0 ? 11 : (speed == 2 ? 4.5 : 7)
        if !active {
            lastX = x
            guard abs(x) >= 9, abs(x) >= abs(y) * 1.3 else { return 0 }
            active = true
            // Consume the activation distance, including on a fast, single-event swipe.
            lastX = x > 0 ? 9 - step : step - 9
        }
        let dx = x - lastX
        lastX = x
        if dx * remainder < 0 { remainder = 0 }
        remainder += dx
        let direction = remainder < 0 ? -1 : 1
        // A slight dead band suppresses jitter when stopping at a letter boundary.
        let threshold = lastDirection != 0 && lastDirection != direction ? step + 1 : step
        guard abs(remainder) >= threshold else { return 0 }
        let count = Int(abs(remainder) / step)
        remainder -= Double(direction * count) * step
        lastDirection = direction
        return direction * count
    }
}

enum SymbolKeys {
    static let favorites = [".", ",", "?", "!", "@", "#", ":", ";", "-", "_", "'", "\"", "/", "&", "%", "+", "=", "*", "₹", "$", "…"]
    static let hints = [
        "q":"@", "w":"#", "e":"₹", "r":"$", "t":"%", "y":"&", "u":"*", "i":"(", "o":")", "p":"+",
        "a":"!", "s":"?", "d":":", "f":";", "g":"-", "h":"_", "j":"'", "k":"\"", "l":"/",
        "z":"=", "x":"<", "c":">", "v":"[", "b":"]", "n":",", "m":"."
    ]
    static func besideSpace(enabled: Bool, first: String, context: String) -> String? {
        if !context.isEmpty { return context }
        guard enabled else { return nil }
        return favorites.contains(first) ? first : "."
    }

    static let defaults = ["!", "@", "#", ",", ".", "?", "'", "-"]
    static let countRange = 6...8

    // Keep the exact left-to-right order. A changed tap key takes the old
    // key's slot unless it already has its own place in a custom order.
    static func menu(key: String, order: [String]?, oldKey: String = ".", secondary: String? = nil) -> [String] {
        let primary = favorites.contains(key) ? key : "."
        var result: [String] = []
        for value in order ?? defaults where favorites.contains(value) && !result.contains(value) {
            result.append(value)
            if result.count == countRange.upperBound { break }
        }
        if order == nil, let secondary, secondary != primary, favorites.contains(secondary),
           !result.contains(secondary) {
            result[3] = secondary
        }
        if !result.contains(primary) {
            if let index = result.firstIndex(of:oldKey) {
                result[index] = primary
            } else if result.count == countRange.upperBound {
                result[result.count - 1] = primary
            } else {
                result.append(primary)
            }
        }
        for value in defaults where result.count < countRange.lowerBound && !result.contains(value) {
            result.append(value)
        }
        return result
    }

    static func opensOnSwipe(vertical: Double) -> Bool { vertical <= -10 }
}

// Keep both edges of Space fixed. Transfer only the width difference from Return.
struct BottomRowMetrics {
    let mode: Double
    let utility: Double
    let symbol: Double
    let enter: Double
    init(width: Double, hasSymbol: Bool = true) {
        let unit = width / 10
        mode = unit * 1.24
        utility = unit
        symbol = unit
        let extra = hasSymbol ? max(0, unit - max(30, unit * 0.90)) : 0
        enter = max(45, unit * 1.40) - extra
    }
}

// Only a manual first space can start the shortcut. Do not use a space
// supplied by autocomplete or an edit in a different field.
struct SpaceTap {
    let document: UUID
    let time: TimeInterval
    let suffix: String
    init?(document: UUID, before: String, time: TimeInterval) {
        guard let last = before.last, last.isLetter || last.isNumber else { return nil }
        self.document = document
        self.time = time
        suffix = String(before.suffix(12)) + " "
    }
    func matches(document: UUID, before: String, time: TimeInterval) -> Bool {
        let elapsed = time - self.time
        return document == self.document && elapsed >= 0 && elapsed < 0.28 && before.hasSuffix(suffix)
    }
}

struct SymbolStrip {
    let items: [String]
    let width: Double
    let origin: Double
    let initial: Int
    let punctuation: Bool
    var height: Double { punctuation ? 66 : 38 }

    init(preferred: String, extras: [String], center: Double, available: Double, punctuation: Bool = false) {
        self.punctuation = punctuation
        var options: [String] = []
        if punctuation {
            options = SymbolKeys.menu(key:preferred, order:extras)
        } else {
            for item in extras where item != preferred && !options.contains(item) {
                options.append(item)
            }
        }
        let count = Double(options.count + (punctuation ? 0 : 1))
        let cell = min(punctuation ? 46.0 : 38.0, max(1, available - 8) / count)
        let anchor = punctuation ? (options.firstIndex(of:preferred) ?? 0) : 0
        let ideal = center - (Double(anchor) + 0.5) * cell
        let start = min(max(4,ideal), max(4,available - 4 - count * cell))
        if punctuation {
            initial = anchor
        } else {
            let index = min(options.count, max(0, Int((center - start) / cell)))
            options.insert(preferred, at:index)
            initial = index
        }
        items = options
        width = cell
        origin = start
    }

    // Slide from the key by feel, or point directly at a visible symbol.
    // Near the right screen edge the popup cannot always center on its key.
    func selection(_ translation: Double, insideAt x: Double? = nil) -> Int {
        if punctuation, let x {
            return min(items.count - 1, max(0, Int(floor((x - origin) / width))))
        }
        return min(items.count - 1, max(0, initial + Int((translation / width).rounded())))
    }
}

// Timing values are stored in milliseconds. Manual choices take priority
// over the fast mode defaults, including on an existing install.
public struct TypingResponse: Codable, Equatable, Sendable {
    public init() {}
    public var fast = false
    private var hold: Int?
    private var punctuationHold: Int?
    public var punctuationMS: Int {
        get { min(300, max(80, punctuationHold ?? 120)) }
        set { punctuationHold = min(300, max(80, newValue)) }
    }
    private var cursor: Int?
    private var repeatRate: Int?
    public var holdMS: Int {
        get { min(600, max(150, hold ?? (fast ? 400 : 300))) }
        set { hold = min(600, max(150, newValue)) }
    }
    public var cursorMS: Int {
        get { min(400, max(100, cursor ?? 170)) }
        set { cursor = min(400, max(100, newValue)) }
    }
    public var deleteSpeed: Int {
        get { min(2, max(0, repeatRate ?? 1)) }
        set { repeatRate = min(2, max(0, newValue)) }
    }
    var repeatMS: Int { [120,80,45][deleteSpeed] }
    var previewMS: Int { fast ? 20 : 65 }
    var checkMS: Int { fast ? 95 : 55 }
}

public enum ToolbarActions {
    public static let defaults = ["Fix","Improve","Humanize","Reply","Shorten"]
    public static func visible(_ order: [String], available: [String]) -> [String] {
        let allowed = Set(available)
        var seen = Set<String>()
        return order.filter { allowed.contains($0) && seen.insert($0).inserted }
    }
}

// Keep corrections bound to a single completed word and its trailing space.
// A cursor move, a new selection or switching fields invalidates the edit.
struct SpacedWord {
    let expected: EditSnapshot
    let word: String
    let original: String
    let options: [String]
    init?(_ prior: EditSnapshot, inserted: String, options: [String]) {
        guard let left = prior.before, prior.selected.isEmpty, prior.after?.first?.isLetter != true else { return nil }
        let typed = Typing.word(left)
        guard !typed.isEmpty, typed.utf16.count < 40, typed.allSatisfy({ $0.isASCII }),
              !inserted.isEmpty, inserted.utf16.count < 40, inserted.allSatisfy({ $0.isASCII }),
              Typing.word(inserted) == inserted else { return nil }
        original = typed
        word = inserted
        let prefix = String(left.dropLast(typed.count))
        expected = EditSnapshot(prior.document, prefix + inserted + " ", prior.after, nil)
        self.options = options
    }
    func choices(_ suggestions: [String]) -> [String] {
        var result = original == word ? [String]() : [original]
        for value in suggestions where value != word && !result.contains(value) {
            result.append(value)
            if result.count == 3 { break }
        }
        return result.isEmpty ? [word] : result
    }
    func matches(_ now: EditSnapshot) -> Bool {
        if now == expected { return true }
        // Some editors cap the visible prefix. Inserting a space then drops
        // one leading character. Still require the rest of the context.
        guard now.document == expected.document, now.selected.isEmpty,
              now.after == expected.after, let before = now.before, let target = expected.before,
              before.count >= word.count + 12 else { return false }
        return target.dropFirst() == before[...]
    }
    func edit(in now: EditSnapshot, replacement: String) -> (deletions: Int, insertion: String)? {
        guard matches(now), !replacement.isEmpty, replacement != word else { return nil }
        return (word.count + 1, replacement + " ")
    }
}
