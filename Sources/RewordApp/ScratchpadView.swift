import SwiftUI
import UIKit
import RewordCore

// UITextView exposes the selection on all supported iOS versions.
private struct ScratchpadEditor: UIViewRepresentable {
    @Binding var text: String
    let selection: Selection
    final class Selection {
        var range = NSRange(location:0, length:0)
    }
    final class Coordinator: NSObject, UITextViewDelegate {
        var editor: ScratchpadEditor
        init(_ editor: ScratchpadEditor) { self.editor = editor }
        func textViewDidChange(_ view: UITextView) {
            editor.text = view.text
            editor.selection.range = view.selectedRange
        }
        func textViewDidChangeSelection(_ view: UITextView) {
            editor.selection.range = view.selectedRange
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.font = .preferredFont(forTextStyle:.body)
        view.adjustsFontForContentSizeCategory = true
        view.backgroundColor = .clear
        view.accessibilityLabel = "Draft"
        view.delegate = context.coordinator
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.editor = self
        if view.text != text {
            view.text = text
            view.selectedRange = NSRange(location:text.utf16.count, length:0)
            selection.range = view.selectedRange
        }
    }
}

struct ScratchpadView: View {
    @Binding var p: Preferences
    @State private var input = ""
    @State private var output = ""
    @State private var action = "Improve"
    @State private var message = ""
    @State private var loading = false
    @State private var selection = ScratchpadEditor.Selection()
    @State private var capture: DraftExcerpt?
    @State private var summary = ""
    @State private var previous: (original: String, replacement: String)?
    @State private var work: Task<Void,Never>?
    @State private var generation = 0
    var body: some View {
        NavigationStack {
            Form {
                Section("Draft") {
                    ScratchpadEditor(text:$input, selection:selection).frame(minHeight:120).disabled(loading)
                    if let warning = LocalToneRadar.analyze(input).badgeLabel { Text(warning).foregroundStyle(.orange) }
                    HStack {
                        Button("Paste") { input = UIPasteboard.general.string ?? "" }
                        Spacer()
                        if let previous, input == previous.replacement {
                            Button("Undo") { input = previous.original; self.previous = nil }
                        }
                    }.buttonStyle(.borderless).disabled(loading)
                }
                Section {
                    Picker("Action",selection:$action) {
                        ForEach(Writing.actions + Writing.saved(p).keys.sorted(),id:\.self) { Text($0) }
                    }.disabled(loading)
                    if action == "Custom" { TextField("Your instruction",text:$p.instruction,axis:.vertical) }
                    if action == "Translate" { TextField("Language",text:$p.language) }
                    if ["Tone","Reply"].contains(action) { TextField("Tone",text:$p.tone) }
                    Button(loading ? "Cancel" : (output.isEmpty ? action : "Regenerate")) {
                        if loading { cancel() } else { rewrite() }
                    }.disabled(input.trimmed.isEmpty)
                    if !message.isEmpty { Text(message).font(.caption) }
                }
                if !output.isEmpty {
                    Section {
                        Text(summary).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(output).textSelection(.enabled)
                        HStack {
                            Button("Use result") {
                                guard let updated = capture?.replacing(in:input, with:output) else {
                                    message = "Draft changed. Generate a new result."
                                    return
                                }
                                previous = (input, updated)
                                input = updated
                                output = ""
                            }
                            Spacer()
                            Button("Copy") { UIPasteboard.general.string = output; message = "Copied" }
                        }.buttonStyle(.borderless).disabled(loading)
                    }
                }
                NavigationLink("Writing Tools") { WritingSetup(p:$p) }
            }.navigationTitle("Scratchpad")
            .onChange(of: input) { _,value in
                if loading { cancel() }
                if previous?.replacement != value { previous = nil }
                capture = nil
                output = ""
                message = ""
            }
            .onDisappear { if loading { cancel() } }
        }
    }
    private func cancel() {
        generation += 1
        work?.cancel()
        loading = false
        output = ""
    }
    private func rewrite() {
        cancel()
        guard let excerpt = DraftExcerpt(input, selection:selection.range), !excerpt.text.trimmed.isEmpty else {
            message = "Select text or use Select All to include the entire draft."
            return
        }
        capture = excerpt
        let id = generation, text = excerpt.text, prefs = p, name = action
        summary = DraftExcerpt.summary(action:name, text:text, provider:prefs.provider.rawValue)
        message = ""
        loading = true
        work = Task {
            do {
                let result = try await AIClient.shared.write(name,text:text,prefs:prefs) { part in
                    if id == generation { output = part }
                }
                guard id == generation else { return }
                output = result.0
                summary = DraftExcerpt.summary(action:name, text:text, provider:result.1)
            } catch {
                guard id == generation else { return }
                output = name == "Fix" ? LocalToneRadar.quickClean(text) : ""
                summary = DraftExcerpt.summary(action:name, text:text, provider:"Offline")
                message = error.localizedDescription + (output.isEmpty ? "" : " Offline cleanup shown.")
            }
            loading = false
        }
    }
}
