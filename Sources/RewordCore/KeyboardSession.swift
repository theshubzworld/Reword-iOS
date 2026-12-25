import Foundation
import UIKit
import SwiftUI
// Both the iOS extension and the in-app tester drive this same session.
@MainActor public protocol KeyboardInput: AnyObject {
    var documentIdentifier: UUID { get }
    var documentContextBeforeInput: String? { get }
    var documentContextAfterInput: String? { get }
    var selectedText: String? { get }
    var keyboardType: UIKeyboardType? { get }
    var returnKeyType: UIReturnKeyType? { get }
    var autocapitalizationType: UITextAutocapitalizationType? { get }
    var autocorrectionType: UITextAutocorrectionType? { get }
    var hasFullAccess: Bool { get }
    var needsInputModeSwitchKey: Bool { get }
    func insertText(_ text: String)
    func deleteBackward()
    func move(_ offset: Int)
    func nextKeyboard()
    func hide()
}

@MainActor
public enum KeyFeedback {
    private static let generator = UIImpactFeedbackGenerator()

    static func prepare(_ strength: Double) {
        if strength > 0 { generator.prepare() }
    }
    public static func play(_ strength: Double) {
        guard strength > 0 else { return }
        generator.impactOccurred(intensity:min(1, strength))
        generator.prepare()
    }
}

enum Panel { case keys, tools, writing, result, emoji, snippets, settings, voice, vibe }
enum Page { case letters, numbers, symbols }

@MainActor
public final class KeyboardSession: ObservableObject {
    @Published var prefs = SettingsStore.shared.preferences {
        didSet { lastSnapshot = nil }
    }
    @Published var panel = Panel.keys
    @Published var page = Page.letters
    @Published var shifted = false
    @Published var locked = false
    @Published var globe = true
    @Published var wide = false
    @Published var candidates: [String] = []
    @Published private(set) var showingPreviousWord = false
    private var spacedWord: SpacedWord?
    @Published var tone: String?
    @Published var message = ""
    @Published var output = ""
    @Published var source = ""
    @Published var action = ""
    @Published var label = ""
    @Published var working = false
    @Published var compare = false
    @Published var canUndo = false
    @Published var ready = false
    @Published var recent = SettingsStore.shared.recentEmoji
    @Published var special = ""
    @Published var transcript = ""
    @Published var returnLabel = "return"
    let input: any KeyboardInput
    let isTest: Bool
    private var proxy: (any KeyboardInput)? { input }
    var full: Bool { input.hasFullAccess }
    public init(input: any KeyboardInput, testing: Bool = false) {
        self.input = input
        self.isTest = testing
    }
    public var height: CGFloat { prefs.layoutHeight(wide) }
    public func setWide(_ value: Bool) { if wide != value { wide = value } }
    func hide() {
        close()
        input.hide()
    }
    @Published private(set) var cursorActive = false
    func trackCursor(_ active: Bool) {
        guard active != cursorActive else { return }
        cursorActive = active
        lastSpace = nil
        correctionUndo = nil
        if active {
            deferredCheck?.cancel()
            lastSnapshot = nil
            haptic()
        } else { refresh() }
    }
    func move(_ offset: Int) {
        lastSpace = nil
        input.move(offset)
        correctionUndo = nil
        refresh()
    }
    @Published var pins: [String] = []
    @Published var clipboardStatus = ""
    func readClipboard(pin: Bool) {
        guard full else { clipboardStatus = "Enable Allow Full Access to paste."; return }
        guard let text = UIPasteboard.general.string, !text.trimmed.isEmpty else {
            clipboardStatus = "No text available to paste."
            return
        }
        if pin {
            guard text.utf8.count <= 4096 else { clipboardStatus = "Pin a shorter clip (up to 4 KB)."; return }
            guard pins.contains(text) || pins.count < 20 else { clipboardStatus = "Remove a pin first. You can keep 20 clips."; return }
            pins = [text] + pins.filter { $0 != text }
            if !isTest { store.pinnedClips = pins }
            clipboardStatus = isTest ? "Pinned for this test only." : "Pinned on this device."
        } else {
            type(text)
            close()
        }
    }
    func unpin(_ text: String) {
        pins.removeAll { $0 == text }
        if !isTest && full { store.pinnedClips = pins }
        clipboardStatus = ""
    }
    private lazy var checker = UITextChecker()
    private var deferredCheck: Task<Void,Never>?
    private var refreshQueued = false
    private var lastSnapshot: EditSnapshot?
    private var lastPage: Page?
    private var suspended = false
    private let store = SettingsStore.shared
    private var lastShift = Date.distantPast
    private var lastSpace: SpaceTap?
    private var pending: Task<Void,Never>?
    private var undo: (EditSnapshot, String)?
    private var target: EditSnapshot?
    private var requestPrefs: Preferences?
    private var generation = 0
    private var word = "", correction: String?
    private var correctionUndo: (UUID,String,String,String?)?
    var insertOnly: Bool { ["Reply","Explain","Answer","Explain code"].contains(action) }
    var actions: [String] { Writing.actions + Writing.saved(prefs).keys.sorted() }
    var canReplace: Bool {
        guard let now = snapshot(), let target else { return false }
        return target.canReplace(now)
    }

    public func appear() {
        suspended = false
        prefs = store.preferences
        KeyFeedback.prepare(prefs.feedback)
        globe = input.needsInputModeSwitchKey
        pins = full ? store.pinnedClips : []
        store.markKeyboard(fullAccess: full)
        transcript = store.transcript
        if transcript.isEmpty && full { store.transcript = "" }
        recent = store.recentEmoji
        page = .letters
        locked = false
        refresh()
    }
    public func disappear() {
        suspended = !isTest
        deferredCheck?.cancel()
        cadence = FeedbackCadence()
        lastSnapshot = nil
        word = ""
        correction = nil
        candidates = []
        spacedWord = nil
        showingPreviousWord = false
        tone = nil
        cursorActive = false
        pins = []
        close()
        undo = nil
        canUndo = false
        correctionUndo = nil
        transcript = ""
    }
    func close() {
        lastSpace = nil
        generation += 1
        pending?.cancel()
        pending = nil
        working = false
        ready = false
        panel = .keys
        clipboardStatus = ""
        target = nil
        requestPrefs = nil
        output = ""
        source = ""
        label = ""
        message = ""
        compare = false
        refresh()
    }
    func snapshot() -> EditSnapshot? {
        guard let proxy else { return nil }
        return EditSnapshot(proxy.documentIdentifier, proxy.documentContextBeforeInput, proxy.documentContextAfterInput, proxy.selectedText)
    }
    // UIKit sends text and selection callbacks for the same edit. Let the insert
    // finish first, then read the document once on the next main queue turn.
    public func queueRefresh() {
        guard !suspended, !cursorActive, !refreshQueued else { return }
        refreshQueued = true
        DispatchQueue.main.async { [weak self] in
            self?.refreshQueued = false
            self?.refresh()
        }
    }
    func analyzeTone() {
        let text = snapshot()?.source ?? ""
        tone = LocalToneRadar.analyze(String(text.suffix(500))).badgeLabel
    }
    public func refresh() {
        guard !suspended, !cursorActive, let proxy, let now = snapshot() else { return }
        if !transcript.isEmpty && store.transcript.isEmpty { transcript = "" }
        if let target, target.document != now.document {
            self.target = nil
            close()
            return
        }
        if let (prior, inserted) = undo {
            let enabled = prior.canUndo(in:now, inserted:inserted)
            if enabled != canUndo { canUndo = enabled }
            if prior.document != now.document { undo = nil }
        } else if canUndo { canUndo = false }

        guard now != lastSnapshot || page != lastPage else { return }
        lastSnapshot = now
        lastPage = page
        deferredCheck?.cancel()
        deferredCheck = nil
        let before = now.before ?? ""
        let type = proxy.keyboardType ?? UIKeyboardType.default
        let extra = type == .emailAddress ? "@" : (type == .URL || type == .webSearch ? "/" : "")
        if extra != special { special = extra }
        let enter: String
        switch proxy.returnKeyType ?? .default {
        case .send: enter = "send"
        case .search, .google, .yahoo: enter = "search"
        case .go: enter = "go"
        case .done: enter = "done"
        case .next: enter = "next"
        default: enter = "return"
        }
        if enter != returnLabel { returnLabel = enter }
        let autoShift = locked || (prefs.caps && special.isEmpty && Typing.capitalize(before) && proxy.autocapitalizationType != UITextAutocapitalizationType.none)
        if shifted != autoShift { shifted = autoShift }
        correction = nil
        word = Typing.word(before)
        if spacedWord?.matches(now) != true || !prefs.suggestions || !special.isEmpty || page != .letters {
            spacedWord = nil
            if showingPreviousWord {
                showingPreviousWord = false
                candidates = []
            }
        }
        guard special.isEmpty, now.selected.isEmpty, now.after?.first?.isLetter != true, page == .letters,
              prefs.suggestions || (prefs.autocorrect && !prefs.hinglish) else {
            if !candidates.isEmpty { candidates = [] }
            return
        }
        if let previous = spacedWord {
            if !showingPreviousWord { showingPreviousWord = true }
            let items = previous.choices(previous.options)
            if candidates != items { candidates = items }
            // Space can beat the delayed checker. Finish the lookup for the
            // completed word without delaying insertion of the space.
            if previous.options.isEmpty { scheduleCheck(for:previous) }
            return
        }
        if word.isEmpty {
            let prev = before.suffix(48).split(whereSeparator: { $0.isWhitespace }).last?.lowercased() ?? ""
            let next = ["i":["am","will","can"],"thank":["you","you!","everyone"],"how":["are","about","much"],"see":["you","the","how"],"kya":["hai","kar","hua"],"aap":["kaise","ko","bhi"]]
            let items = next[prev] ?? []
            if items != candidates { candidates = items }
            return
        }
        guard word.utf16.count < 40, word.allSatisfy({ $0.isASCII }) else {
            if !candidates.isEmpty { candidates = [] }
            return
        }
        // Retain only matching completions. Keep the suggestion row in place
        // while new results arrive so the writing toolbar cannot flash between taps.
        if prefs.suggestions {
            let prefix = word.lowercased()
            let matching = candidates.filter { $0.lowercased().hasPrefix(prefix) }
            let immediate = matching.isEmpty ? [word] : matching
            if candidates != immediate { candidates = immediate }
        } else if !candidates.isEmpty { candidates = [] }
        scheduleCheck()
    }

    private func scheduleCheck(for previous: SpacedWord? = nil) {
        let delay = UInt64(prefs.response.checkMS) * 1_000_000
        deferredCheck = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: delay) } catch { return }
            guard let self, !Task.isCancelled, !cursorActive, !suspended else { return }
            self.deferredCheck = nil
            if let previous, self.spacedWord?.expected != previous.expected { return }
            self.lookupSuggestions(for:previous)
        }
    }

    private func lookupSuggestions(for previous: SpacedWord? = nil, correctionOnly: Bool = false) {
        let word = previous?.original ?? self.word
        let personal = prefs.dictionary.lines + (prefs.hinglish ? ["haan","nahi","bhai","yaar","acha","kya","kaise","theek","hai","kal","karna","aap","abhi","mujhe","tum","karo","ho","raha","tha","shukriya"] : [])
        let range = NSRange(location: 0, length: word.utf16.count)
        let lower = word.lowercased()
        var suggestions = personal.filter { $0.lowercased().hasPrefix(lower) }
        if let shortcut = Typing.shortcut(word, prefs.shortcuts) { suggestions.insert(shortcut, at: 0) }
        if word.count >= 3 && !personal.contains(where: { $0.lowercased() == lower }) {
            let wrong = checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: "en_US")
            if wrong.location == 0 && wrong.length == range.length {
                let guesses = checker.guesses(forWordRange: range, in: word, language: "en_US") ?? []
                suggestions += guesses
                if previous == nil && prefs.autocorrect && word == lower && !prefs.hinglish && input.autocorrectionType != UITextAutocorrectionType.no {
                    correction = guesses.first
                }
            }
        }
        guard prefs.suggestions && !correctionOnly else { return }
        if suggestions.count < 3 {
            suggestions += checker.completions(forPartialWordRange: range, in: word, language: "en_US") ?? []
        }
        var items = [String]()
        for item in suggestions where item != word && !items.contains(item) {
            items.append(item)
            if items.count == 3 { break }
        }
        if let previous { items = previous.choices(items) }
        if items.isEmpty { items = [word] }
        if items != candidates { candidates = items }
    }

    func haptic() { KeyFeedback.play(prefs.feedback) }
    private var cadence = FeedbackCadence()
    func keyFeedback(_ event: FeedbackEvent = .key) {
        let pulse = cadence.pulse(event, strength:prefs.feedback, clicks:prefs.keyClicks && !isTest,
                                  now:ProcessInfo.processInfo.systemUptime)
        KeyFeedback.play(pulse.strength)
        if pulse.click { UIDevice.current.playInputClick() }
    }
    func shift() {
        lastSpace = nil
        keyFeedback()
        if Date().timeIntervalSince(lastShift) < 0.32 { locked = true; shifted = true }
        else { shifted.toggle(); locked = false }
        lastShift = Date()
    }
    func type(_ text: String, symbol: Bool = false) {
        guard let proxy else { return }
        correctionUndo = nil
        lastSpace = nil
        keyFeedback(symbol ? .symbolCommit : (text == "\n" ? .spaceOrReturn : .key))
        if prefs.smartPunctuation && special.isEmpty && text == "." && proxy.documentContextBeforeInput?.hasSuffix("..") == true {
            proxy.deleteBackward()
            proxy.deleteBackward()
            proxy.insertText("…")
        } else { proxy.insertText(text) }
        if shifted && !locked { shifted = false }
        if text == "\n" { page = .letters }
        queueRefresh()
    }
    func dismissSuggestions() {
        deferredCheck?.cancel()
        deferredCheck = nil
        spacedWord = nil
        showingPreviousWord = false
        candidates = []
    }

    func chooseSuggestion(_ text: String) {
        guard candidates.contains(text), let now = snapshot(), now == lastSnapshot else {
            refresh()
            return
        }
        guard let previous = spacedWord else {
            accept(text)
            return
        }
        lastSpace = nil
        dismissSuggestions()
        guard let edit = previous.edit(in:now, replacement:text) else { return }
        keyFeedback()
        for _ in 0..<edit.deletions { input.deleteBackward() }
        input.insertText(edit.insertion)
        correctionUndo = nil
        queueRefresh()
    }

    private func accept(_ text: String, feedback: Bool = true) {
        lastSpace = nil
        guard let proxy, (proxy.selectedText ?? "").isEmpty, let before = proxy.documentContextBeforeInput,
              Typing.word(before) == word, word.allSatisfy({ $0.isASCII }) else { return }
        let old = word
        let prefix = String(before.dropLast(old.count))
        guard proxy.documentContextAfterInput?.first?.isLetter != true else { return }
        if feedback { keyFeedback() }
        if text.hasPrefix(old) {
            proxy.insertText(String(text.dropFirst(old.count)) + " ")
        } else {
            for _ in old { proxy.deleteBackward() }
            proxy.insertText(text + " ")
        }
        if text != old && text.utf16.count < 70 && text.allSatisfy({ $0.isASCII }) {
            correctionUndo = (proxy.documentIdentifier, prefix + text + " ", old, proxy.documentContextAfterInput)
            correctedCount = text.count + 1
        } else { correctionUndo = nil }
        queueRefresh()
    }
    private var correctedCount = 0
    func space() {
        guard let proxy else { return }
        keyFeedback(.spaceOrReturn)
        let timestamp = ProcessInfo.processInfo.systemUptime
        let previousTap = lastSpace
        lastSpace = nil
        let left = proxy.documentContextBeforeInput ?? ""
        let current = Typing.word(left)
        let canRetain = prefs.suggestions && page == .letters && special.isEmpty && !current.isEmpty
        let prior = canRetain ? EditSnapshot(proxy.documentIdentifier,left,proxy.documentContextAfterInput,proxy.selectedText) : nil
        let changed = current != word || (prior != nil && prior != lastSnapshot)
        // Only reuse finished suggestions for this exact input, never those of a prefix.
        let options = !changed && deferredCheck == nil ? candidates : []
        spacedWord = nil
        if changed { word = current; correction = nil }
        if prefs.autocorrect && !prefs.hinglish && !word.isEmpty && special.isEmpty &&
            word.utf16.count < 40 && word.allSatisfy({ $0.isASCII }) && (deferredCheck != nil || changed) {
            deferredCheck?.cancel()
            lookupSuggestions(correctionOnly: true)
        }
        let shortcut = Typing.shortcut(word, prefs.shortcuts)
        let canUsePeriod = prefs.period && special.isEmpty && (proxy.selectedText ?? "").isEmpty
        if canUsePeriod && previousTap?.matches(document:proxy.documentIdentifier, before:left, time:timestamp) == true {
            proxy.deleteBackward()
            proxy.insertText(". ")
            correctionUndo = nil
        } else if let replacement = shortcut ?? correction,
                  !word.isEmpty && special.isEmpty && (proxy.selectedText ?? "").isEmpty &&
                  proxy.documentContextAfterInput?.first?.isLetter != true && word.allSatisfy({ $0.isASCII }) {
            if let prior, shortcut == nil {
                spacedWord = SpacedWord(prior,inserted:replacement,options:options)
            }
            accept(replacement, feedback: false)
        } else {
            if canUsePeriod {
                lastSpace = SpaceTap(document:proxy.documentIdentifier, before:left, time:timestamp)
            }
            if let prior { spacedWord = SpacedWord(prior,inserted:current,options:options) }
            proxy.insertText(" ")
            correctionUndo = nil
        }
        if page != .letters { page = .letters }
        queueRefresh()
    }
    func delete(repeating: Bool = false) {
        lastSpace = nil
        guard let proxy else { return }
        keyFeedback(repeating ? .deleteRepeat : .delete)
        if let (doc, left, old, right) = correctionUndo, doc == proxy.documentIdentifier,
           proxy.documentContextBeforeInput == left, proxy.documentContextAfterInput == right,
           (proxy.selectedText ?? "").isEmpty {
            for _ in 0..<correctedCount { proxy.deleteBackward() }
            proxy.insertText(old)
        } else { proxy.deleteBackward() }
        correctionUndo = nil
        queueRefresh()
    }
    func emoji(_ value: String) {
        type(value)
        recent = Array(([value] + recent.filter { $0 != value }).prefix(16))
        if full && !isTest { store.recentEmoji = recent }
    }
    func flipLanguage() {
        guard action == "Hinglish", let target, target == snapshot() else {
            message = "Draft changed. Start again."
            return
        }
        let task = LocalToneRadar.looksHinglish(source) ? "Translate into casual Hinglish in Latin script." : "Translate into natural English."
        let previous = prefs.instruction
        prefs.instruction = task
        run("Custom")
        prefs.instruction = previous
    }
    func vibe(serious: Double, detailed: Double) {
        let style = prefs.instruction
        prefs.instruction = "Rewrite naturally. Formality \(Int(serious * 100))/100. Detail \(Int(detailed * 100))/100."
        run("Custom")
        prefs.instruction = style
    }
    func run(_ name: String, retry: Bool = false) {
        guard let now = snapshot() else { return }
        if isTest {
            close()
            action = name
            panel = .result
            source = now.source
            target = now
            if name == "Fix" && !source.trimmed.isEmpty {
                output = LocalToneRadar.quickClean(source)
                ready = true
                label = "Offline"
            }
            message = "Test mode keeps typing local. Use the installed keyboard for cloud writing."
            return
        }
        if !retry && name == "Reply" && now.selected.isEmpty && (!full || prefs.privateMode) {
            close()
            panel = .result
            action = name
            message = "Reply needs Full Access and cloud requests enabled."
            return
        }
        let input = retry ? source : (name == "Reply" && now.selected.isEmpty ? (full ? UIPasteboard.general.string ?? "" : "") : now.source)
        let options = retry ? (requestPrefs ?? prefs) : prefs
        let captured = retry ? target : now
        close()
        panel = .result
        action = name
        source = input
        target = captured
        guard !input.trimmed.isEmpty else {
            message = name == "Reply" ? "Select a message or copy it first. Clipboard access requires Full Access." : "Select text or type a draft before the cursor."
            return
        }
        requestPrefs = options
        if !full || options.privateMode || store.group == nil {
            message = options.privateMode ? "Privacy mode is on." : (!full ? "Enable Allow Full Access for cloud tools." : "Sharing unavailable. Check Setup in Reword.")
            if name == "Fix" { output = LocalToneRadar.quickClean(input); label = "Offline cleanup"; ready = true }
            return
        }
        let id = generation
        working = true
        let start = Date()
        pending = Task { [weak self] in
            do {
                let answer = try await AIClient.shared.write(name, text: input, prefs: options) { [weak self] partial in
                    if self?.generation == id { self?.output = partial }
                }
                guard let self, generation == id else { return }
                output = answer.0
                label = answer.1 + " · " + String(format: "%.1f s", Date().timeIntervalSince(start))
                ready = true
                working = false
            } catch {
                guard let self, generation == id else { return }
                working = false
                message = error.localizedDescription
                output = ""
                if name == "Fix" { output = LocalToneRadar.quickClean(input); label = "Offline cleanup"; ready = true }
            }
        }
    }
    func apply() {
        guard ready, !output.isEmpty, let proxy, let target, let now = snapshot(), now == target else {
            message = "Draft changed. Copy the result or start again."
            return
        }
        if insertOnly && now.selected.isEmpty {
            guard (now.after ?? "").isEmpty else { message = "Move to the end or use Copy."; return }
            proxy.insertText(output)
            undo = nil
        } else {
            guard target.canReplace(now) else { message = "Select the exact text first, or copy the result."; return }
            if target.selected.isEmpty { for _ in target.source { proxy.deleteBackward() } }
            proxy.insertText(output)
            undo = (target, output)
        }
        close()
    }
    func restore() {
        guard let (original, inserted) = undo, let proxy, let now = snapshot(), original.canUndo(in: now, inserted: inserted) else {
            undo = nil
            canUndo = false
            return
        }
        undo = nil
        for _ in inserted { proxy.deleteBackward() }
        proxy.insertText(original.source)
        refresh()
    }
}
