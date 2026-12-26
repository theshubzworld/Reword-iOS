import Foundation

// Each movement must be observed in the same field. Retrace each side to the
// exact starting context before reading the other side or accepting a draft.
struct DraftScan {
    enum Failure: Error { case incomplete, stalled }
    private struct Hop {
        let origin: EditSnapshot
        let offset: Int
    }
    private enum Phase { case start, outward, returning, done }
    let anchor: EditSnapshot
    private(set) var position: EditSnapshot
    private var phase = Phase.start
    private var left = true
    private var path: [Hop] = []
    private var pending = ""
    private(set) var leading = ""
    private(set) var trailing = ""
    private(set) var hidesPrecedingBreaks = false
    private var moves = 0
    private let stopAtEnd: Bool
    private(set) var text: String?
    // Extend the budget as new windows are discovered. A slow or unresponsive
    // editor must not leave the keyboard busy indefinitely.
    var timeBudget: TimeInterval { min(10, 2 + Double(moves) * 0.055) }

    init(_ origin: EditSnapshot, stopAtEnd: Bool = false) {
        anchor = origin
        position = origin
        self.stopAtEnd = stopAtEnd
    }

    // A context can stop at a paragraph or sentence boundary. A blank side
    // needs a one-character probe, even when the other side looks complete.
    private func ahead(_ s: EditSnapshot) -> String {
        (left ? s.before : s.after) ?? ""
    }
    private func behind(_ s: EditSnapshot) -> String {
        (left ? s.after : s.before) ?? ""
    }

    private func agrees(_ a: String, _ b: String, prefix: Bool) -> Bool {
        let n = min(a.count,b.count)
        guard n > 0 else { return a.isEmpty && b.isEmpty }
        return prefix ? a.prefix(n) == b.prefix(n) : a.suffix(n) == b.suffix(n)
    }

    // Cross line breaks alone. Some editors expose the newline on only one
    // side of a paragraph boundary. Keep multi-unit graphemes separate too.
    private func chunk(_ context: String) -> String {
        let part = left ? String(context.suffix(256)) : String(context.prefix(256))
        func simple(_ c: Character) -> Bool { c.utf16.count == 1 && !c.isNewline }
        if left {
            let run = part.reversed().prefix(while: simple)
            return run.isEmpty ? String(part.suffix(1)) : String(run.reversed())
        }
        let run = part.prefix(while: simple)
        return run.isEmpty ? String(part.prefix(1)) : String(run)
    }

    private mutating func record(_ next: EditSnapshot) throws {
        let incoming = behind(next)
        var crossed = pending
        if crossed.isEmpty {
            // Only infer a hidden separator when the host actually exposes it.
            guard let separator = left ? incoming.first : incoming.last,
                  separator.isWhitespace else { throw Failure.incomplete }
            crossed = String(separator)
        }
        let expected = left ? crossed + behind(position) : behind(position) + crossed
        // Only a previously visible, isolated line break may disappear on
        // crossing. The reverse hop must still reproduce the entire origin.
        let hiddenBreak = incoming.isEmpty && pending.count == 1 && pending.first?.isNewline == true
        guard hiddenBreak || agrees(expected,incoming,prefix:left) else { throw Failure.incomplete }
        if (left && pending.isEmpty && crossed.first?.isNewline == true) || (!left && hiddenBreak) {
            hidesPrecedingBreaks = true
        }
        let known = ahead(position)
        let remaining = left ? String(known.dropLast(crossed.count)) : String(known.dropFirst(crossed.count))
        if !remaining.isEmpty && !agrees(remaining,ahead(next),prefix:!left) { throw Failure.incomplete }
        path.append(Hop(origin:position,offset:(left ? -1 : 1) * crossed.count))
        if left { leading = crossed + leading }
        else { trailing += crossed }
        position = next
    }

    // The caller waits for UIKit to settle between steps. A nil move signals
    // success only after both edge probes and all reverse checks passed.
    mutating func advance(_ now: EditSnapshot) throws -> Int? {
        guard now.document == anchor.document, now.selected.isEmpty,
              anchor.selected.isEmpty, phase != .done else { throw Failure.incomplete }
        switch phase {
        case .start:
            guard now == anchor, !anchor.source.isEmpty else { throw Failure.incomplete }
            phase = .outward
        case .outward:
            if now == position {
                guard pending.isEmpty else { throw Failure.stalled }
                // Identical lone newlines on adjacent blank lines look like
                // a stationary probe. They don't prove a document boundary.
                if behind(position).count == 1, behind(position).first?.isNewline == true {
                    throw Failure.incomplete
                }
                // Only the final pre-edit check parks at the verified right
                // edge. Keep its return path until the caller accepts the text.
                if !left && stopAtEnd { return try complete() }
                phase = .returning
            } else {
                try record(now)
            }
        case .returning:
            guard let last = path.last, now == last.origin else { throw Failure.incomplete }
            path.removeLast()
            position = now
        case .done:
            throw Failure.incomplete
        }

        if phase == .returning {
            if let last = path.last { return -last.offset }
            guard now == anchor else { throw Failure.incomplete }
            if !left { return try complete() }
            left = false
            phase = .outward
        }

        moves += 1
        guard moves <= 256, leading.utf16.count + trailing.utf16.count <= 16384 else {
            throw Failure.incomplete
        }
        pending = chunk(ahead(position))
        return (left ? -1 : 1) * max(1,pending.count)
    }

    private mutating func complete() throws -> Int? {
        guard leading.hasSuffix(anchor.before ?? ""), trailing.hasPrefix(anchor.after ?? "") else {
            throw Failure.incomplete
        }
        text = leading + trailing
        phase = .done
        return nil
    }

    // On timeout or cancellation never move an unrelated field or selection.
    func recoverySteps(at now: EditSnapshot) -> [(offset: Int, origin: EditSnapshot)] {
        guard now == position, now != anchor else { return [] }
        return path.reversed().map { (-$0.offset, $0.origin) }
    }
}

struct WritingCapture {
    enum Scope: String { case selected = "Selection", draft = "Full draft", clipboard = "Clipboard" }
    enum Edit: Equatable {
        case replaceSelection
        case verifyDraft
        case insert
    }
    let origin: EditSnapshot
    let text: String
    let scope: Scope

    // Pasted text is an explicit input, independent of the proxy's potentially
    // abbreviated selection. Never trim it or impose the pinned-clip size limit.
    static func pasted(_ items: [String], at origin: EditSnapshot) -> WritingCapture? {
        let text = items.joined(separator:"\n")
        guard !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
        return WritingCapture(origin:origin, text:text, scope:.clipboard)
    }

    func summary(action: String, provider: String) -> String {
        DraftExcerpt.summary(action:action, text:text, provider:provider)
    }

    func edit(at now: EditSnapshot, insertOnly: Bool, hasText: Bool = true) -> Edit? {
        guard origin.document == now.document, !text.isEmpty else { return nil }
        if scope == .clipboard {
            if !now.selected.isEmpty {
                return now.selected.utf8.elementsEqual(text.utf8) ? .replaceSelection : nil
            }
            // Clipboard input cannot authorize a delete or append to a draft.
            return !hasText && now.source.isEmpty && now == origin ? .insert : nil
        }
        if scope == .selected {
            return origin.canReplace(now) && text == now.selected ? .replaceSelection : nil
        }
        if insertOnly {
            return now == origin && now.selected.isEmpty && (now.after ?? "").isEmpty ? .insert : nil
        }
        guard scope == .draft else { return nil }
        if !now.selected.isEmpty {
            // Allow the user to select the full original after a result arrives.
            guard now.selected == text, (now.before ?? "").isEmpty, (now.after ?? "").isEmpty else { return nil }
            return .replaceSelection
        }
        // This authorizes a fresh scan only. The visible window may be clipped.
        guard now == origin else { return nil }
        return .verifyDraft
    }
}

// Constructed only from an independently completed scan, never a visible tail.
// The original stays in memory until insertion or recovery has finished.
struct DraftEdit {
    let document: UUID
    let originalLeft: String
    let right: String
    let rightWindow: String
    private let hidesPrecedingBreaks: Bool
    private let boundary: String.Index
    private(set) var left: Substring
    private(set) var sent = 0
    var finished: Bool { left.endIndex == boundary }

    // A selection rewrite may have untouched text on either side. Undo is
    // scoped to the inserted suffix immediately before the caret in that case.
    init?(_ scan: DraftScan, removing text: String, selection: EditSnapshot? = nil) {
        guard let full = scan.text, !text.isEmpty else { return nil }
        // With paragraph-only context, deleting across two hidden line breaks
        // can leave the *same empty window*. Fall back before the first write.
        if scan.hidesPrecedingBreaks {
            var previousBreak = false
            for c in text {
                if previousBreak && c.isNewline { return nil }
                previousBreak = c.isNewline
            }
        }
        let prior: String
        let following: String
        let start: String.Index
        if let selection {
            guard selection.document == scan.anchor.document, !selection.selected.isEmpty,
                  scan.position == scan.anchor, scan.leading.hasSuffix(text),
                  (scan.anchor.after ?? "") == (selection.after ?? "") else { return nil }
            prior = scan.leading
            following = scan.trailing
            start = prior.index(prior.endIndex, offsetBy: -text.count)
            let prefix = prior[..<start]
            let known = selection.before ?? ""
            guard (known.isEmpty ? prefix.isEmpty : prefix.hasSuffix(known)),
                  !(selection.after ?? "").isEmpty || following.isEmpty else { return nil }
        } else {
            guard full.utf8.elementsEqual(text.utf8), (scan.position.after ?? "").isEmpty else { return nil }
            prior = full
            following = ""
            start = prior.startIndex
        }
        document = scan.anchor.document
        originalLeft = prior
        right = following
        rightWindow = scan.position.after ?? ""
        hidesPrecedingBreaks = scan.hidesPrecedingBreaks
        left = prior[...]
        boundary = start
    }

    func matches(_ now: EditSnapshot, hasText: Bool) -> Bool {
        guard now.document == document, now.selected.isEmpty,
              (now.after ?? "") == rightWindow, hasText == (!left.isEmpty || !right.isEmpty) else { return false }
        let visible = now.before ?? ""
        // Paragraph-scoped hosts can hide the preceding newline.
        if visible.isEmpty { return left.isEmpty || (hidesPrecedingBreaks && left.last?.isNewline == true) }
        return left.hasSuffix(visible)
    }

    // Never send more deletes than the verified visible run, and always
    // observe the host after one complex grapheme or paragraph separator.
    func batchSize(at now: EditSnapshot) -> Int {
        guard !finished else { return 0 }
        let window = (now.before ?? "").suffix(16)
        let limit = max(1, window.count)
        var count = 0
        for character in left[boundary...].reversed().prefix(limit) {
            if character.isNewline || character.utf16.count != 1 { break }
            count += 1
        }
        return max(1, count)
    }

    mutating func recordDelete() {
        precondition(!finished)
        left.removeLast()
        sent += 1
    }

    func resultMatches(before: String, after: String, replacement: String) -> Bool {
        finished && before == String(left) + replacement && after == right
    }

    // Only repair a freshly re-read, exact prefix of the original. An editor
    // can acknowledge fewer deletes than we sent. Never overwrite other edits.
    func repair(before: String, after: String, confirmed: Int) -> String? {
        guard after == right, originalLeft.utf8.starts(with:before.utf8) else { return nil }
        let removed = originalLeft.count - before.count
        guard removed > 0, removed >= confirmed, removed <= sent,
              originalLeft.dropLast(removed).utf8.elementsEqual(before.utf8) else { return nil }
        return String(originalLeft.suffix(removed))
    }
}

// In the companion app we have the complete string and UIKit's UTF-16 range.
// Bind the result to that original range even if the editor later loses focus.
public struct DraftExcerpt {
    private let original: String
    private let range: Range<String.Index>
    public let text: String

    public init?(_ draft: String, selection: NSRange) {
        guard let selected = Range(selection, in:draft) else { return nil }
        let target = selected.isEmpty ? draft.startIndex..<draft.endIndex : selected
        original = draft
        range = target
        text = String(draft[target])
    }

    public func replacing(in current: String, with result: String) -> String? {
        guard original.utf8.elementsEqual(current.utf8),
              !result.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
        return original.replacingCharacters(in:range, with:result)
    }

    public static func summary(action: String, text: String, provider: String) -> String {
        let count = text.count
        return "\(action) · \(count) \(count == 1 ? "character" : "characters") · \(provider)"
    }
}
