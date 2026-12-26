import SwiftUI
import RewordCore

@main
struct RewordApp: App {
    @State private var prefs = SettingsStore.shared.preferences
    @State private var tab = 0
    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                Home(prefs: $prefs, tab: $tab).tabItem { Label("Home", systemImage: "house") }.tag(0)
                KeyboardSetup(p: $prefs).tabItem { Label("Keyboard",systemImage:"keyboard") }.tag(1)
                ProviderSetup(p: $prefs).tabItem { Label("AI",systemImage:"sparkles") }.tag(2)
                VoiceView(p: $prefs).tabItem { Label("Voice",systemImage:"waveform") }.tag(3)
                ScratchpadView(p: $prefs).tabItem { Label("Write",systemImage:"square.and.pencil") }.tag(4)
            }
            .tint(.indigo)
            .onChange(of: prefs) { _, value in SettingsStore.shared.preferences = value }
        }
    }
}

struct Home: View {
    @Binding var prefs: Preferences
    @Binding var tab: Int
    private let store = SettingsStore.shared
    @Environment(\.scenePhase) private var phase
    @State private var seen = SettingsStore.shared.lastKeyboard
    @State private var legacy = SettingsStore.shared.legacyKeyPresent
    @State private var draft = ""
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading,spacing: 12) {
                        HStack(spacing: 12) {
                            RewordLogo(size: 46)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Reword").font(.title3.bold())
                                Label(prefs.privateMode ? "Offline" : prefs.provider.rawValue, systemImage: prefs.privateMode ? "lock.fill" : "sparkles")
                                    .font(.caption.bold()).opacity(0.9)
                            }
                        }
                        Text("Write in your own voice.").font(.title2.bold())
                        Text("Type below and use the globe to choose Reword. Tap the sparkles for writing tools or the grid for shortcuts.").font(.subheadline)
                        TextField("Try your keyboard",text:$draft,axis:.vertical).padding(12)
                            .background(.white.opacity(0.18),in: RoundedRectangle(cornerRadius:12)).tint(.white)
                    }.foregroundStyle(.white).padding(18).frame(maxWidth:.infinity,alignment:.leading)
                        .background(LinearGradient(colors:[Color(hex:0x27245B),Color(hex:0x5541B9)],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .listRowInsets(EdgeInsets())
                }
                Section("Setup") {
                    Text("Settings → General → Keyboard → Keyboards → Add New Keyboard → Reword. Enable Allow Full Access for cloud requests.")
                    Label(store.group == nil ? "App Group missing. Check signing." : "Shared container available",
                          systemImage: store.group == nil ? "exclamationmark.triangle" : "checkmark.circle.fill")
                    if let seen { LabeledContent("Keyboard last connected") { Text(seen,style:.relative) } }
                    else { Text("Waiting for the keyboard to confirm sharing with Full Access.").foregroundStyle(.secondary) }
                    Button("Check again") { seen = store.lastKeyboard }
                    if legacy {
                        Text("A previous key was stored in preferences. Save it again under the correct provider, then remove the old copy.")
                        Button("Remove old copy",role:.destructive) { store.deleteLegacyKey(); legacy = store.legacyKeyPresent }
                    }
                }
                Section {
                    NavigationLink { WritingSetup(p:$prefs) } label: { Label("Writing Tools",systemImage:"wand.and.stars") }
                    Button { tab = 1 } label: { Label("Size and appearance",systemImage:"slider.horizontal.3") }
                    Button { tab = 2 } label: { Label("Providers and models",systemImage:"cpu") }
                    Button { tab = 3 } label: { Label("Transcribe voice notes",systemImage:"waveform") }
                }
                Section("Privacy") {
                    Toggle("Block cloud requests",isOn:$prefs.privateMode)
                    Text("Typing and suggestions stay on this device. Writing tools send the chosen text, instructions and style samples to your provider. Pasting in Writing Tools previews copied text. Choosing an action sends it to your provider. Reply in an empty field can also send clipboard text. Voice uploads only when you tap Transcribe. Blocking new requests cannot recall earlier uploads.").font(.footnote)
                    Button("Clear shared transcript") { store.transcript = "" }
                }
            }.navigationTitle("Reword")
            .onChange(of: phase) { _, value in
                if value == .active { seen = store.lastKeyboard; if store.transcript.isEmpty { store.transcript = "" } }
            }
        }
    }
}

struct KeyboardSetup: View {
    @Binding var p: Preferences
    @FocusState private var editingWords: Bool
    private func slider(_ name: String,_ value: Binding<Double>,_ range: ClosedRange<Double>,step: Double = 1) -> some View {
        VStack(alignment:.leading) {
            LabeledContent(name,value: value.wrappedValue.formatted(.number.precision(.fractionLength(0...2))))
            Slider(value:value,in:range,step:step)
        }
    }
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                if !editingWords { KeyboardTester(p) }
                Form {
                    Section("Toolbar") {
                        NavigationLink { ToolbarEditor(p:$p) } label: {
                            LabeledContent("Customize Toolbar", value:String(p.visibleToolbar.count))
                        }
                        Toggle("Quick tools above suggestions",isOn:$p.quickTools)
                        Text("Tap the sparkles for writing tools, the grid for shortcuts or the keyboard arrow to hide. The tester uses local text and never sends cloud requests.").font(.footnote)
                    }
                    ResponseSection(response:$p.response)
                    Section("Layout") {
                        slider("Height", $p.height, 228...340,step:4)
                        slider("Key spacing", $p.gap, 2...10)
                        slider("Key corners", $p.radius, 2...16)
                        slider("Letter size", $p.font, 16...28)
                        Toggle("Bold letters",isOn:$p.bold)
                        Toggle("Dedicated number row",isOn:$p.numbers)
                        Picker("One-handed",selection:$p.hand) {
                            ForEach(["Left","Full","Right"],id:\.self) { Text($0) }
                        }.pickerStyle(.segmented)
                    }
                    Section("Appearance") {
                        Picker("Theme",selection:$p.theme) {
                            ForEach(RewordThemeID.allCases) { t in Text(t.displayName).tag(t) }
                        }
                        Picker("Accent",selection:$p.accent) {
                            ForEach(["Theme","Ocean","Iris","Forest","Rose"],id:\.self) { Text($0) }
                        }
                        Toggle("Key popups",isOn:$p.previews)
                    }
                    Section("Typing feedback") {
                        HapticControls(strength:$p.feedback)
                        Toggle("Key clicks",isOn:$p.keyClicks)
                        if p.keyClicks {
                            Text("Clicks follow iPhone Keyboard Feedback → Sound. Test them in the Home text field with Reword selected.").font(.caption)
                        }
                    }
                    Section("Spacebar shortcuts") {
                        Toggle("Punctuation right of Space",isOn:$p.punctuation)
                        if p.punctuation {
                            FavoriteSymbolPicker(symbol:$p.firstSymbol)
                            responseDelay("Punctuation hold", $p.response.punctuationMS, 10...300, step:10)
                            NavigationLink { PunctuationEditor(prefs:$p) } label: {
                                LabeledContent("Popup symbols",value:p.popupSymbols.joined(separator:" "))
                            }
                            Text("Swipe left, right or up without waiting. Lift on the highlighted mark or drag down to cancel. Very short delays can show the popup on a tap.").font(.caption)
                        }
                        Toggle("Symbols on letter keys",isOn:$p.letterSymbols)
                        if p.letterSymbols {
                            Text("Hold a letter and release for its corner symbol. Slide to an accent before lifting.").font(.caption)
                        }
                    }
                    Section("Spacebar cursor") {
                        CursorSpeedControl(speed:$p.cursorSpeed)
                        Text("Slide left or right on Space, or hold until the arrows appear. Lift to stop. Tap normally for a space.").font(.caption)
                    }
                    Section("Typing") {
                        Toggle("Auto-capitalization",isOn:$p.caps)
                        Toggle("Double space for period",isOn:$p.period)
                        Toggle("Smart ellipsis",isOn:$p.smartPunctuation)
                        Toggle("Suggestions",isOn:$p.suggestions)
                        Toggle("Hinglish suggestions",isOn:$p.hinglish)
                        Toggle("English autocorrection",isOn:$p.autocorrect).disabled(p.hinglish)
                        Text("Hinglish keeps English autocorrection off to protect mixed-language typing. Press Backspace after an automatic correction to revert.").font(.caption)
                        TextField("Personal words, one per line",text:$p.dictionary,axis:.vertical).focused($editingWords)
                        TextField("Shortcuts, one per line\nomw=On my way",text:$p.shortcuts,axis:.vertical).textInputAutocapitalization(.never).focused($editingWords)
                    }
                }
            }.navigationTitle("Keyboard").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if editingWords {
                    ToolbarItem(placement:.topBarTrailing) { Button("Done") { editingWords = false } }
                }
            }
        }
    }
}

struct WritingSetup: View {
    @Binding var p: Preferences
    var body: some View {
        Form {
            Section("Writing style") {
                Picker("Audience",selection:$p.persona) { ForEach(RewordPersona.allCases) { Text($0.rawValue).tag($0) } }
                TextField("Default tone",text:$p.tone)
                TextField("Translation language",text:$p.language)
                Toggle("Avoid AI clichés",isOn:$p.avoidCliches)
                TextField("Style examples, one per line",text:$p.samples,axis:.vertical).lineLimit(3...7)
                Text("Up to five examples accompany writing requests. Omit private information.").font(.caption)
            }
            Section("Custom instructions") {
                TextField("Custom action",text:$p.instruction,axis:.vertical)
                TextField("Saved actions, one per line\nPolish=Make this polite and brief",text:$p.prompts,axis:.vertical).lineLimit(3...8)
                TextField("Pinned snippets, one per line",text:$p.snippets,axis:.vertical).lineLimit(2...8)
            }
            Section {
                NavigationLink("Customize Toolbar") { ToolbarEditor(p:$p) }
            }
        }.navigationTitle("Writing Tools").navigationBarTitleDisplayMode(.inline)
        .onDisappear { p.toolbar = p.visibleToolbar }
    }
}

@MainActor
private func responseDelay(_ label: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, step: Double) -> some View {
    let milliseconds = Binding<Double>(get: { Double(value.wrappedValue) },
                                       set: { value.wrappedValue = Int($0.rounded()) })
    return VStack(alignment: .leading) {
        LabeledContent(label, value:"\(value.wrappedValue) ms")
        Slider(value:milliseconds, in:Double(range.lowerBound)...Double(range.upperBound), step:step)
            .accessibilityLabel(label).accessibilityValue("\(value.wrappedValue) milliseconds")
    }
}

private struct ResponseSection: View {
    @Binding var response: TypingResponse

    var body: some View {
        Section("Typing & Response") {
            Toggle("Fast typing",isOn:$response.fast)
            if response.fast {
                Text("Popups clear sooner and suggestions wait for a brief pause. Letter holds default to 400 ms. Backspace has its own delay.").font(.caption)
            }
            responseDelay("Long press on letters", $response.holdMS, 150...600, step:25)
            responseDelay("Hold Space for cursor", $response.cursorMS, 100...400, step:10)
            responseDelay("Hold Backspace to repeat", $response.backspaceMS, 100...500, step:10)
            Picker("Backspace repeat",selection:$response.deleteSpeed) {
                Text("Slow (60 ms)").tag(0)
                Text("Normal (50 ms)").tag(1)
                Text("Fast (40 ms)").tag(2)
            }
            Button("Reset response settings") { response = TypingResponse() }
        }
    }
}

private struct ToolbarEditor: View {
    @Binding var p: Preferences
    private var available: [String] { Writing.actions + Writing.saved(p).keys.sorted() }
    private var shown: [String] { p.visibleToolbar }

    var body: some View {
        List {
            Section {
                ForEach(shown,id:\.self) { name in
                    Text(name)
                }
                .onMove { offsets, destination in
                    var order = shown
                    order.move(fromOffsets:offsets, toOffset:destination)
                    p.toolbar = order
                }
                .onDelete { offsets in
                    var order = shown
                    order.remove(atOffsets:offsets)
                    p.toolbar = order
                }
                if shown.isEmpty { Text("Writing Tools will appear instead.").foregroundStyle(.secondary) }
            } header: {
                Text("On the toolbar")
            } footer: {
                Text("Drag to reorder or tap minus to hide. Swipe the keyboard toolbar for more actions.")
            }
            Section("Available actions") {
                ForEach(available.filter { !shown.contains($0) },id:\.self) { name in
                    Button { p.toolbar = shown + [name] } label: {
                        Label(name,systemImage:"plus.circle.fill")
                    }
                }
            }
            Section {
                Button("Restore default actions") { p.toolbar = ToolbarActions.defaults }
            }
        }
        .environment(\.editMode,.constant(.active))
        .navigationTitle("Customize Toolbar")
        .navigationBarTitleDisplayMode(.inline)
    }
}
