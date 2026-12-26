import Foundation
import UIKit
import SwiftUI
// Both the iOS extension and the in-app tester drive this same session.
@MainActor public protocol KeyboardInput: AnyObject {
    var documentIdentifier: UUID { get }
    var documentContextBeforeInput: String? { get }
    var documentContextAfterInput: String? { get }
    var selectedText: String? { get }
    var hasText: Bool { get }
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
    @Published var showUndoHint = false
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
    // If UIKit dismisses the keyboard mid-edit, offer the pre-edit text only
    // when this same field returns. Never persist it or write it automatically.
    private var interrupted: (document: UUID, text: String)?
    private var target: EditSnapshot?
    @Published private(set) var capture: WritingCapture?
    @Published private(set) var pastedDraft: WritingCapture?
    @Published private(set) var reading = false
    @Published private(set) var committing = false
    @Published private(set) var recoveryText = ""
    @Published private(set) var needsSelection = false
    @Published private var resultContext: EditSnapshot?
    @Published private var resultProvider = ""
    var captureSummary: String? {
        guard let capture else { return nil }
        return capture.summary(action:action, provider:resultProvider)
    }
    private var requestPrefs: Preferences?
    private(set) var generation = 0
    private var word = "", correction: String?
    private var correctionUndo: (UUID,String,String,String?)?
    var insertOnly: Bool { ["Reply","Explain","Answer","Explain code"].contains(action) }
    var actions: [String] { Writing.actions + Writing.saved(prefs).keys.sorted() }
    var editPlan: WritingCapture.Edit? {
        guard ready, !working, let resultContext, let capture else { return nil }
        return capture.edit(at:resultContext,insertOnly:insertOnly,
                            hasText:capture.scope != .clipboard || input.hasText)
    }
    var canReplace: Bool { editPlan != nil }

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
        capture = nil
        pastedDraft = nil
        recoveryText = ""
        resultProvider = ""
        resultContext = nil
        needsSelection = false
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
        guard !suspended, !cursorActive, !reading, !refreshQueued else { return }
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
        guard !suspended, !cursorActive, !reading, let proxy, let now = snapshot() else { return }
        if !transcript.isEmpty && store.transcript.isEmpty { transcript = "" }
        if let target, target.document != now.document {
            self.target = nil
            close()
            return
        }
        if panel == .keys, let backup = interrupted, backup.document == now.document {
            interrupted = nil
            target = now
            panel = .result
            action = "Interrupted edit"
            recoveryText = backup.text
            message = "Check your draft. The text from before the interruption is below."
        }
        if panel == .result && resultContext != now { resultContext = now }
        if let (prior, inserted) = undo {
            // Keep Undo discoverable when the host clips a long result.
            // restore() still requires the exact text and surrounding context.
            let enabled = prior.document == now.document
            if enabled != canUndo { canUndo = enabled }
            if !enabled { undo = nil }
            if showUndoHint && (!enabled || prior.canUndo(in:now, inserted:inserted)) { showUndoHint = false }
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
    func beginSymbolGesture() { cadence.beginSymbolGesture() }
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
    private func invalidateRewriteUndo() {
        guard undo != nil else { return }
        undo = nil
        canUndo = false
        showUndoHint = false
    }
    func type(_ text: String, symbol: Bool = false) {
        guard let proxy else { return }
        invalidateRewriteUndo()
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
        invalidateRewriteUndo()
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
        invalidateRewriteUndo()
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
        invalidateRewriteUndo()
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
        invalidateRewriteUndo()
        if let (doc, left, old, right) = correctionUndo, doc == proxy.documentIdentifier,
           proxy.documentContextBeforeInput == left, proxy.documentContextAfterInput == right,
           (proxy.selectedText ?? "").isEmpty {
            for _ in 0..<correctedCount { proxy.deleteBackward() }
            proxy.insertText(old)
        } else { proxy.deleteBackward() }
        keyFeedback(repeating ? .deleteRepeat : .delete)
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
        run("Custom", reuseClipboard:true)
        prefs.instruction = previous
    }
    func vibe(serious: Double, detailed: Double) {
        let style = prefs.instruction
        prefs.instruction = "Rewrite naturally. Formality \(Int(serious * 100))/100. Detail \(Int(detailed * 100))/100."
        run("Custom")
        prefs.instruction = style
    }
    // Proxy context changes may arrive a few frames after a cursor movement.
    private func settled(after previous: EditSnapshot, slow: Bool = false) async throws -> EditSnapshot {
        let attempts = slow ? 10 : 5
        for attempt in 1...attempts {
            if !isTest {
                // Even on cancellation, first observe any move already sent to UIKit
                // so the verified path can be reversed before returning to typing.
                await withCheckedContinuation { (continuation: CheckedContinuation<Void,Never>) in
                    DispatchQueue.main.asyncAfter(deadline:.now() + 0.014) { continuation.resume() }
                }
            }
            guard !suspended, let now = snapshot(), now.document == previous.document,
                  now.selected.isEmpty else { throw DraftScan.Failure.incomplete }
            if isTest || now != previous || attempt == attempts { return now }
        }
        throw DraftScan.Failure.incomplete
    }

    private func readDraft(_ origin: EditSnapshot, parkingFor expected: String? = nil,
                           retry: Bool = false) async throws -> DraftScan {
        var scan = DraftScan(origin, stopAtEnd:expected != nil)
        let start = ProcessInfo.processInfo.systemUptime
        do {
            guard var now = snapshot(), now == origin else { throw DraftScan.Failure.incomplete }
            while let offset = try scan.advance(now) {
                try Task.checkCancellation()
                guard !suspended, ProcessInfo.processInfo.systemUptime - start < scan.timeBudget,
                      snapshot() == now else { throw DraftScan.Failure.incomplete }
                input.move(offset)
                now = try await settled(after:now, slow:retry)
            }
            guard !Task.isCancelled, let text = scan.text, snapshot() == scan.position,
                  expected?.utf8.elementsEqual(text.utf8) ?? (scan.position == origin) else {
                throw DraftScan.Failure.incomplete
            }
            return scan
        } catch {
            await retrace(scan)
            // Retry one stalled read only after the original context returns.
            // An edit, field switch or cancellation must never restart the scan.
            if case DraftScan.Failure.stalled = error, !retry, !suspended, snapshot() == origin {
                try await Task.sleep(nanoseconds:90_000_000)
                guard !suspended, snapshot() == origin else { throw error }
                return try await readDraft(origin, parkingFor:expected, retry:true)
            }
            throw error
        }
    }

    private func retrace(_ scan: DraftScan) async {
        guard !suspended, var now = snapshot() else { return }
        for step in scan.recoverySteps(at:now) {
            guard !suspended, snapshot() == now else { break }
            input.move(step.offset)
            guard let restored = try? await settled(after:now), restored == step.origin else { break }
            now = restored
        }
    }

    private func startReading() {
        reading = true
        deferredCheck?.cancel()
        deferredCheck = nil
        lastSnapshot = nil
        working = true
    }

    private func finishReading() {
        committing = false
        reading = false
        working = false
        refresh()
    }

    // Paste stages text locally. Only a subsequent writing action may submit
    // it. Never insert it into the editor, pin it or read it back from there.
    func stagePaste(_ items: [String], generation id: Int) {
        guard generation == id, !working, !reading, !suspended, full,
              panel == .writing || panel == .result || panel == .snippets,
              let now = snapshot(), target == nil || target?.document == now.document else { return }
        guard let draft = WritingCapture.pasted(items, at:now) else {
            if panel == .snippets { clipboardStatus = "Copy some text first." }
            else { message = "Copy some text first." }
            return
        }
        close()
        target = now
        pastedDraft = draft
        panel = .writing
        tone = nil
    }

    func useField() {
        close()
        panel = .writing
        analyzeTone()
    }

    func run(_ name: String, retry: Bool = false, reuseClipboard: Bool = false) {
        guard !reading, let now = snapshot() else { return }
        let options = retry ? (requestPrefs ?? prefs) : prefs
        let previous = (retry || reuseClipboard) && capture?.scope == .clipboard ? capture : nil
        let copied = pastedDraft ?? previous
        if let copied, copied.origin.document != now.document { close(); return }
        close()
        panel = .result
        action = name
        target = now
        requestPrefs = options
        resultContext = now
        if let copied {
            submit(WritingCapture(origin:now, text:copied.text, scope:.clipboard), options:options)
            return
        }
        if !now.selected.isEmpty {
            submit(WritingCapture(origin:now,text:now.selected,scope:.selected),options:options)
            return
        }
        if name == "Reply" && now.source.isEmpty && !input.hasText && !isTest {
            guard full, !options.privateMode else {
                message = "Reply needs Full Access and cloud requests enabled."
                return
            }
            let clipboard = UIPasteboard.general.string ?? ""
            submit(WritingCapture(origin:now,text:clipboard,scope:.clipboard),options:options)
            return
        }
        guard !now.source.isEmpty else {
            message = "Type a draft or use Select All if this app hides the text."
            needsSelection = true
            return
        }
        let id = generation
        startReading()
        pending = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let scan = try await readDraft(now)
                guard let text = scan.text, snapshot() == now else { throw DraftScan.Failure.incomplete }
                finishReading()
                guard id == generation, !Task.isCancelled else { return }
                submit(WritingCapture(origin:now,text:text,scope:.draft),options:options)
            } catch {
                finishReading()
                guard id == generation, !Task.isCancelled else { return }
                needsSelection = true
                message = "Couldn’t verify the entire draft. Nothing was sent. In your app, use Select All → Copy. Tap Paste here, then choose your action."
            }
        }
    }

    private func submit(_ captured: WritingCapture, options: Preferences) {
        let input = captured.text
        let name = action
        guard !input.trimmed.isEmpty else {
            message = name == "Reply" ? "Select a message or copy it first." : "Select or type some text first."
            return
        }
        capture = captured
        source = input
        resultProvider = options.provider.rawValue
        if isTest || !full || options.privateMode || store.group == nil {
            resultProvider = "Offline"
            if isTest { message = "Test mode keeps typing local. Use the installed keyboard for cloud writing." }
            else {
                message = options.privateMode ? "Privacy mode is on." : (!full ? "Enable Allow Full Access for cloud tools." : "Sharing unavailable. Check Setup in Reword.")
            }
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
                resultProvider = answer.1
                label = String(format: "%.1f s", Date().timeIntervalSince(start))
                ready = true
                working = false
            } catch {
                guard let self, generation == id else { return }
                working = false
                message = error.localizedDescription
                output = ""
                if name == "Fix" { output = LocalToneRadar.quickClean(input); resultProvider = "Offline"; label = "Offline cleanup"; ready = true }
            }
        }
    }

    private func completeEdit(original: EditSnapshot, result: String, undoing: Bool) {
        showUndoHint = false
        undo = undoing ? nil : (original, result)
        correctionUndo = nil
        close()
    }

    func apply() {
        guard !working, ready, !output.trimmed.isEmpty, let capture, let now = snapshot(),
              let plan = capture.edit(at:now,insertOnly:insertOnly,
                                      hasText:capture.scope != .clipboard || input.hasText) else {
            message = "Draft changed. Copy the result or start again."
            return
        }
        switch plan {
        case .insert:
            input.insertText(output)
            undo = nil
            close()
        case .replaceSelection:
            input.insertText(output)
            completeEdit(original:now, result:output, undoing:false)
        case .verifyDraft:
            // Undo needs the full original even if the visible window was clipped.
            let original = EditSnapshot(now.document, capture.text, "", nil)
            performEdit(at:now, original:original, result:output, undoing:false)
        }
    }

    func restore() {
        guard !working, !reading, let (original, inserted) = undo, let now = snapshot(),
              original.document == now.document else { return }
        if !now.selected.isEmpty {
            guard original.canUndo(in:now, inserted:inserted) else {
                showUndoHint = true
                return
            }
            input.insertText(original.source)
            completeEdit(original:original, result:inserted, undoing:true)
            return
        }
        showUndoHint = false
        panel = .result
        action = "Undo"
        target = now
        performEdit(at:now, original:original, result:inserted, undoing:true)
    }

    // An edit has two phases. Cancellation is safe while scanning. Once the
    // first delete is sent, finish or recover before accepting new key taps.
    private func performEdit(at now: EditSnapshot, original: EditSnapshot, result: String, undoing: Bool) {
        let removing = undoing ? result : original.source
        let inserting = undoing ? original.source : result
        let selection = original.selected.isEmpty ? nil : original
        let id = generation
        startReading()
        pending = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let scan = try await readDraft(now, parkingFor:selection == nil ? removing : nil)
                guard id == generation, !Task.isCancelled, !suspended,
                      let plan = DraftEdit(scan, removing:removing, selection:selection),
                      snapshot() == scan.position, plan.matches(scan.position, hasText:input.hasText) else {
                    await retrace(scan)
                    throw DraftScan.Failure.incomplete
                }
                committing = true
                interrupted = (now.document, removing)
                let outcome = await commit(plan, at:scan.position, inserting:inserting)
                if case .restored = outcome { await retrace(scan) }
                if !Task.isCancelled, id == generation, snapshot()?.document == now.document {
                    interrupted = nil
                }
                finishReading()
                guard generation == id, !Task.isCancelled else { return }
                switch outcome {
                case .applied:
                    completeEdit(original:original, result:result, undoing:undoing)
                case .restored:
                    if undoing { close(); showUndoHint = true }
                    else { message = "The editor stopped responding. The original is intact. Use Select All, then Replace." }
                case .uncertain:
                    // No automatic writes after an unrecognized edit. Keep a
                    // local copy of the pre-edit text for manual recovery.
                    invalidateRewriteUndo()
                    ready = false
                    compare = false
                    recoveryText = removing
                    if undoing { output = inserting }
                    message = "Editing stopped. Check your draft before continuing. The text from before this edit is below."
                }
            } catch {
                finishReading()
                guard generation == id, !Task.isCancelled else { return }
                if undoing { close(); showUndoHint = true }
                else { message = "Couldn’t verify the draft. Use Select All on the original, then tap Replace." }
            }
        }
    }

    private enum EditOutcome { case applied, restored, uncertain }

    private func commit(_ initial: DraftEdit, at start: EditSnapshot, inserting replacement: String) async -> EditOutcome {
        var edit = initial
        var current = start
        var confirmed = 0
        var attemptedInsertion = false
        do {
            while !edit.finished {
                guard !suspended, !Task.isCancelled, snapshot() == current,
                      edit.matches(current, hasText:input.hasText) else { throw DraftScan.Failure.incomplete }
                let size = edit.batchSize(at:current)
                for _ in 0..<size {
                    // Synchronous proxies may already reflect this batch.
                    // Asynchronous proxies can still show its starting window.
                    guard !suspended, !Task.isCancelled, let live = snapshot(),
                          live.document == edit.document, live.selected.isEmpty,
                          (live.after ?? "") == edit.rightWindow else {
                        throw DraftScan.Failure.incomplete
                    }
                    if live != current && !edit.matches(live, hasText:input.hasText) {
                        // Let a partial acknowledgement catch up before sending more.
                        guard edit.sent > confirmed else { throw DraftScan.Failure.incomplete }
                        break
                    }
                    input.deleteBackward()
                    edit.recordDelete()
                }
                current = try await confirmBatch(edit, previous:current)
                confirmed = edit.sent
                if !edit.finished { await Task.yield() }
            }
            guard !suspended, !Task.isCancelled, snapshot() == current,
                  edit.matches(current, hasText:input.hasText) else { throw DraftScan.Failure.incomplete }
            attemptedInsertion = true
            input.insertText(replacement)
            let live = try await readAfterWrite(in:edit.document)
            if edit.resultMatches(before:live.leading, after:live.trailing, replacement:replacement) {
                return .applied
            }
        } catch {
            // No further deletes. Recover only after a separate full read.
        }
        guard edit.sent > 0 else { return .restored }
        return await recover(edit, confirmed:confirmed, replacement:attemptedInsertion ? replacement : nil)
    }

    private func confirmBatch(_ edit: DraftEdit, previous: EditSnapshot) async throws -> EditSnapshot {
        for attempt in 0..<12 {
            if !isTest && attempt > 0 { try await Task.sleep(nanoseconds:12_000_000) }
            guard !suspended, !Task.isCancelled, let live = snapshot(),
                  live.document == edit.document, live.selected.isEmpty,
                  (live.after ?? "") == edit.rightWindow else { throw DraftScan.Failure.incomplete }
            if live != previous && edit.matches(live, hasText:input.hasText) { return live }
            if isTest { break }
        }
        throw DraftScan.Failure.incomplete
    }

    // Verify both sides of the caret, including clipped or paragraph-only
    // windows. An empty visible window alone does not establish an empty field.
    private func readAfterWrite(in document: UUID) async throws -> (leading: String, trailing: String, anchor: EditSnapshot) {
        if !isTest { try await Task.sleep(nanoseconds:60_000_000) }
        guard !suspended, !Task.isCancelled, let live = snapshot(), live.document == document,
              live.selected.isEmpty else { throw DraftScan.Failure.incomplete }
        if live.source.isEmpty && !input.hasText { return ("", "", live) }
        let scan = try await readDraft(live)
        guard snapshot() == live else { throw DraftScan.Failure.incomplete }
        return (scan.leading, scan.trailing, live)
    }

    private func recover(_ edit: DraftEdit, confirmed: Int, replacement: String?) async -> EditOutcome {
        guard let live = try? await readAfterWrite(in:edit.document) else { return .uncertain }
        if let replacement, edit.resultMatches(before:live.leading, after:live.trailing, replacement:replacement) { return .applied }
        if live.leading == edit.originalLeft && live.trailing == edit.right { return .restored }
        guard let missing = edit.repair(before:live.leading, after:live.trailing, confirmed:confirmed),
              !suspended, !Task.isCancelled, snapshot() == live.anchor,
              input.hasText == (!live.leading.isEmpty || !live.trailing.isEmpty) else { return .uncertain }
        input.insertText(missing)
        guard let restored = try? await readAfterWrite(in:edit.document),
              restored.leading == edit.originalLeft, restored.trailing == edit.right else { return .uncertain }
        return .restored
    }
}
