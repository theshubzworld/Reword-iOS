import SwiftUI
import UIKit
import RewordCore

struct ScratchpadView: View {
    @Binding var p: Preferences
    @State private var input = ""
    @State private var output = ""
    @State private var action = "Improve"
    @State private var message = ""
    @State private var loading = false
    @State private var previous: String?
    @State private var work: Task<Void,Never>?
    @State private var generation = 0
    var body: some View {
        NavigationStack {
            Form {
                Section("Draft") {
                    TextEditor(text:$input).frame(minHeight:120).disabled(loading)
                    if let warning = LocalToneRadar.analyze(input).badgeLabel { Text(warning).foregroundStyle(.orange) }
                    HStack {
                        Button("Paste") { input = UIPasteboard.general.string ?? "" }
                        Spacer()
                        if let previous { Button("Undo") { input = previous; self.previous = nil } }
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
                    Section("Result") {
                        Text(output).textSelection(.enabled)
                        HStack {
                            Button("Use result") { previous = input; input = output; output = "" }
                            Spacer()
                            Button("Copy") { UIPasteboard.general.string = output; message = "Copied" }
                        }.buttonStyle(.borderless).disabled(loading)
                    }
                }
                NavigationLink("Writing Tools") { WritingSetup(p:$p) }
            }.navigationTitle("Scratchpad")
            .onChange(of: input) { _,_ in output = ""; message = "" }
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
        let id = generation, text = input, prefs = p, name = action
        message = ""
        loading = true
        work = Task {
            do {
                let result = try await AIClient.shared.write(name,text:text,prefs:prefs) { part in
                    if id == generation { output = part }
                }
                guard id == generation else { return }
                output = result.0
                message = result.1
            } catch {
                guard id == generation else { return }
                output = name == "Fix" ? LocalToneRadar.quickClean(text) : ""
                message = error.localizedDescription + (output.isEmpty ? "" : " Offline cleanup shown.")
            }
            loading = false
        }
    }
}
