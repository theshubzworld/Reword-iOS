import SwiftUI
import UIKit


// A keyboard has no navigation bar. An automatic scroll-edge blur can cover
// the entire 39-point action strip when the host app overlays its controls.
private struct ClearKeyboardScrollEdges: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectHidden(true, for: .all)
        } else {
            content
        }
    }
}

public struct KeyboardWorkspace: View {
    public init(model: KeyboardSession) { self.model = model }
    @ObservedObject var model: KeyboardSession
    @Environment(\.colorScheme) private var scheme
    private var p: Preferences { model.prefs }
    private var colors: ThemePalette { p.palette(scheme) }
    private var expanded: Bool { p.quickTools && !model.wide }
    @State private var serious = 0.5
    @State private var detailed = 0.5
    private let columns = [GridItem(.adaptive(minimum: 92), spacing: 6)]
    private let emojis = "😀 😃 😄 😁 😆 😅 😂 🤣 🥲 😊 😇 🙂 🙃 😉 😌 😍 🥰 😘 😋 😜 🤪 🤗 🤔 🫡 😎 🥳 😏 😒 😞 😔 😢 😭 😤 😡 😱 😴 🤯 🤩 🥹 🫶 ❤️ 🧡 💛 💚 💙 💜 🖤 🤍 💔 💯 🔥 ✨ 👍 👎 👋 🙌 👏 🤝 🙏 💪 🤞 👌 ✌️ 🥂 🎉 🎂 🌹 ☀️ 🌙 ⭐ 🐶 🐱 🍕 ☕ 🚀 ✅ ⚡ 📍 👀"
    public var body: some View {
        VStack(spacing: 3) {
            if model.panel == .keys && expanded { quickBar.frame(height: 35).disabled(model.reading) }
            toolbar.frame(height: 39).zIndex(0).disabled(model.committing || (model.reading && model.panel == .keys))
            if model.panel == .keys {
                KeySurface(p, page: model.page == .letters ? 0 : (model.page == .numbers ? 1 : 2),
                           upper: model.shifted || model.locked, locked: model.locked, globe: model.globe,
                           wide: model.wide, extra: model.special, enter: model.returnLabel,
                           tap: key, move: model.move, tracking: model.trackCursor,
                           repeatedDelete: { model.delete(repeating:true) },
                           symbolBegan: model.beginSymbolGesture,
                           symbolChanged: { model.keyFeedback(.symbolMove) },
                           insertSymbol: { model.type($0, symbol:true) })
                    .equatable()
                    .disabled(model.reading)
                    .zIndex(1)
            } else {
                panel.padding(8).background(colors.cardBackground, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .foregroundStyle(colors.ink)
        .font(.system(size: 14, weight: .medium))
        .padding(.horizontal, 4).padding(.bottom, 4)
        .background(LinearGradient(colors: [colors.trayTop,colors.trayBottom], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .buttonStyle(.plain)
        .tint(colors.accent)
        .modifier(ClearKeyboardScrollEdges())
    }
    private func key(_ value: String) {
        switch value {
        case "shift": model.shift()
        case "delete": model.delete()
        case "space": model.space()
        case "enter": model.type("\n")
        case "globe": model.input.nextKeyboard()
        case "emoji": open(.emoji)
        case "123": model.keyFeedback(); model.page = .numbers; model.refresh()
        case "ABC": model.keyFeedback(); model.page = .letters; model.refresh()
        case "#+=": model.keyFeedback(); model.page = .symbols; model.refresh()
        default: model.type(value)
        }
    }
    private func icon(_ name: String, _ title: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Image(systemName: name).font(.system(size: 16,weight: .semibold)).frame(width: 35,height: 36)
                .contentShape(Rectangle())
        }.accessibilityLabel(Text(title))
    }
    private func pill(_ name: String, primary: Bool = false, compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                .padding(.horizontal, compact ? 7 : 10).frame(minWidth: 40,minHeight: 33)
                .foregroundStyle(primary ? colors.accentInk : colors.ink)
                .background(primary ? colors.accent : colors.keyAlt, in: Capsule())
        }
    }
    private var writingButtons: some View {
        let names = p.visibleToolbar
        return HStack(spacing: 4) {
            ForEach(names, id: \.self) { name in
                pill(name, primary: name == names.first, compact:true) {
                    model.run(name)
                }
            }
        }
        .fixedSize(horizontal: true, vertical: true)
    }

    private func open(_ panel: Panel) {
        model.haptic()
        model.close()
        if panel == .writing { model.analyzeTone() }
        model.panel = panel
    }
    private func toolIcon(_ image: String, _ label: String, _ panel: Panel) -> some View {
        Button { open(panel) } label: {
            Image(systemName: image).font(.system(size: 17, weight: .medium))
                .frame(maxWidth: .infinity,minHeight: 35).contentShape(Rectangle())
        }
        .accessibilityLabel(Text(label))
    }
    private var quickBar: some View {
        HStack(spacing: 0) {
            toolIcon("sparkles","Writing tools",.writing).foregroundStyle(colors.accent)
            toolIcon("face.smiling","Emoji",.emoji)
            toolIcon("doc.on.clipboard","Clipboard",.snippets)
            Button { model.run("Translate") } label: {
                Image(systemName:"character.bubble").font(.system(size:17))
                    .frame(maxWidth:.infinity,minHeight:35).contentShape(Rectangle())
            }.accessibilityLabel(Text("Translate to " + p.language))
            toolIcon("waveform","Voice",.voice)
                .foregroundStyle(model.transcript.isEmpty ? colors.ink : colors.accent)
            toolIcon("slider.horizontal.3","Quick settings",.settings)
            toolIcon("square.grid.2x2","All tools",.tools)
            hideButton
        }
        .overlay(alignment:.bottom) { Rectangle().fill(colors.trayBorder).frame(height:0.5) }
    }
    private var hideButton: some View {
        icon("keyboard.chevron.compact.down", "Hide keyboard") { model.hide() }
    }
    @ViewBuilder private var suggestions: some View {
        if model.cursorActive {
            Label("Slide to move cursor",systemImage:"arrow.left.and.right")
                .font(.subheadline.weight(.medium))
                .frame(maxWidth:.infinity)
        } else if model.showUndoHint && model.canUndo {
            Text("Select the exact rewrite, then tap Undo.")
                .font(.caption).lineLimit(2).frame(maxWidth:.infinity)
            icon("xmark","Dismiss Undo tip") { model.showUndoHint = false }
        } else if p.suggestions && !model.candidates.isEmpty {
            ForEach(model.candidates, id: \.self) { item in
                Button { model.chooseSuggestion(item) } label: {
                    Text(item).lineLimit(1).frame(maxWidth: .infinity,minHeight: 36).contentShape(Rectangle())
                }
            }
            if model.showingPreviousWord {
                icon("xmark", "Show writing toolbar") { model.dismissSuggestions() }
            }
        } else if p.visibleToolbar.isEmpty {
            Button("Writing tools") { open(.writing) }.frame(maxWidth:.infinity)
        } else {
            ViewThatFits(in: .horizontal) {
                writingButtons
                ScrollView(.horizontal, showsIndicators: false) {
                    writingButtons.frame(height: 39)
                }
            }.frame(maxWidth: .infinity,alignment:expanded ? .center : .leading)
        }
    }
    private var toolbar: some View {
        HStack(spacing: 3) {
            if model.panel == .keys {
                if !expanded {
                    icon("sparkles","Writing tools") { open(.writing) }.foregroundStyle(colors.accent)
                    if !model.transcript.isEmpty { icon("waveform","Transcript") { open(.voice) } }
                }
                if model.canUndo { icon("arrow.uturn.backward","Undo rewrite") { model.restore() } }
                suggestions
                if !expanded {
                    icon("square.grid.2x2","All tools") { open(.tools) }
                    hideButton
                }
            } else {
                icon("keyboard","Return to keys") { model.close() }
                Text(title).lineLimit(1).font(.headline).layoutPriority(1)
                Spacer(minLength:0)
                if model.working { ProgressView().scaleEffect(0.8) }
                if model.panel != .result || !model.label.isEmpty {
                    Text(model.label.isEmpty ? (model.isTest ? "Test" : (p.privateMode ? "Private" : p.provider.rawValue)) : model.label)
                        .font(.caption).foregroundStyle(colors.inkMuted).lineLimit(1)
                }
                if model.panel != .tools && !model.reading { icon("square.grid.2x2","All tools") { open(.tools) } }
                hideButton
            }
        }
    }
    private var title: String {
        switch model.panel {
        case .result: return model.capture?.scope.rawValue ?? model.action
        case .voice: return "Voice"
        case .vibe: return "Vibe Pad"
        case .settings: return "Quick settings"
        case .snippets: return "Clipboard"
        case .writing: return model.pastedDraft == nil ? "Writing tools" : "Copied text"
        case .tools: return "All tools"
        case .emoji: return "Emoji"
        default: return "Reword"
        }
    }
    private func tile(_ name: String, _ symbol: String, _ tap: @escaping () -> Void) -> some View {
        Button(action:tap) {
            VStack(spacing:5) {
                Image(systemName:symbol).font(.system(size:19,weight:.medium)).foregroundStyle(colors.accent)
                Text(name).font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth:.infinity,minHeight:55)
            .background(colors.keyAlt,in:RoundedRectangle(cornerRadius:11))
            .contentShape(Rectangle())
        }
    }
    private var allTools: some View {
        ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:4),spacing:6) {
                tile("Writing","sparkles") { open(.writing) }
                tile("Emoji","face.smiling") { open(.emoji) }
                tile("Clipboard","doc.on.clipboard") { open(.snippets) }
                tile("Settings","slider.horizontal.3") { open(.settings) }
                tile("Translate","character.bubble") { model.run("Translate") }
                tile("Hinglish","globe") { model.run("Hinglish") }
                tile("Vibe Pad","scope") { open(.vibe) }
                tile("Voice","waveform") { open(.voice) }
                tile("Undo","arrow.uturn.backward") { model.close(); model.restore() }
                    .disabled(!model.canUndo).opacity(model.canUndo ? 1 : 0.45)
                tile("Cursor ←","arrow.left") { model.move(-1) }
                tile("Cursor →","arrow.right") { model.move(1) }
                tile(p.quickTools ? "Compact" : "Expand",p.quickTools ? "chevron.up" : "chevron.down") {
                    model.prefs.quickTools.toggle()
                    model.close()
                }.disabled(model.wide)
            }
        }
    }
    private var pasteForWriting: some View {
        let generation = model.generation
        return PasteButton(payloadType:String.self) { items in
            Task { @MainActor in model.stagePaste(items, generation:generation) }
        }
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .accessibilityHint("Preview copied text in Writing Tools without inserting it.")
    }
    private var clipboard: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:8) {
                if model.full {
                    HStack {
                        pill("Paste into field",primary:true) { model.readClipboard(pin:false) }
                        pill("Pin clipboard") { model.readClipboard(pin:true) }
                    }
                    HStack {
                        pasteForWriting
                        Text("Use copied text in Writing Tools").font(.caption)
                    }
                    Text(model.isTest ? "Test pins disappear when you leave the tester." : "Only pinned clips are saved. Avoid pinning passwords or codes.")
                        .font(.caption)
                } else {
                    Text("Enable Allow Full Access to paste and pin clipboard text.").font(.caption)
                }
                if !model.clipboardStatus.isEmpty { Text(model.clipboardStatus).font(.caption).foregroundStyle(colors.accent) }
                ForEach(model.pins,id:\.self) { text in
                    HStack {
                        Button { model.type(text); model.close() } label: {
                            Text(text).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
                        }
                        icon("pin.slash","Remove pin") { model.unpin(text) }
                    }.padding(.leading,10).background(colors.keyAlt,in:RoundedRectangle(cornerRadius:10))
                }
                Divider()
                Text("Saved snippets").font(.subheadline.bold())
                ForEach(Array(p.snippets.lines.enumerated()),id:\.offset) { _, text in
                    Button { model.type(text); model.close() } label: {
                        Text(text).frame(maxWidth:.infinity,minHeight:33,alignment:.leading)
                    }
                }
                if p.snippets.lines.isEmpty { Text("Add snippets in Reword → Writing Tools.").font(.caption) }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    @ViewBuilder private var panel: some View {
        switch model.panel {
        case .tools: allTools
        case .writing:
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let draft = model.pastedDraft {
                        HStack(alignment:.top) {
                            DisclosureGroup {
                                Text(verbatim:draft.text).font(.caption)
                                    .frame(maxWidth:.infinity,alignment:.leading)
                                    .textSelection(.enabled)
                            } label: {
                                Text("Preview · \(draft.text.count) \(draft.text.count == 1 ? "character" : "characters")")
                                    .font(.caption.bold())
                            }
                            pill("Use field",compact:true) { model.useField() }
                        }
                        Text("Choose an action to use the copied text.").font(.caption)
                    } else {
                        if let tone = model.tone { Text(tone).foregroundStyle(.orange).font(.caption) }
                        if model.full {
                            HStack {
                                pasteForWriting
                                Text("Missing text? Select All → Copy in your app, then paste here.").font(.caption)
                            }
                        } else {
                            Text("Select part of a draft or leave the cursor anywhere for the whole draft.").font(.caption)
                        }
                    }
                    if !model.message.isEmpty { Text(model.message).font(.caption).foregroundStyle(.orange) }
                    if !model.full { Text("Cloud tools need Allow Full Access. Fix can work offline.").font(.caption) }
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(model.actions,id: \.self) { name in pill(name,primary:p.toolbar.contains(name)) { model.run(name) } }
                        pill("Vibe Pad") {
                            if model.pastedDraft != nil { model.panel = .vibe } else { open(.vibe) }
                        }
                    }
                    if model.pastedDraft == nil && model.full {
                        Text("Actions use your selection or the draft. In an empty field, Reply uses the clipboard.").font(.caption)
                    }
                }
            }
        case .vibe:
            VStack(spacing: 6) {
                Text("More detail").font(.caption)
                GeometryReader { geo in
                    ZStack {
                        RoundedRectangle(cornerRadius: 14).fill(colors.accent.opacity(0.12))
                        HStack { Text("Casual"); Spacer(); Text("Formal") }.padding(12)
                        Circle().fill(colors.accent).frame(width:24,height:24)
                            .position(x: serious * geo.size.width, y: (1 - detailed) * geo.size.height)
                    }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        serious = min(1,max(0,value.location.x / max(1,geo.size.width)))
                        detailed = min(1,max(0,1 - value.location.y / max(1,geo.size.height)))
                    })
                }
                Text("Brief").font(.caption)
                pill("Rewrite",primary:true) { model.vibe(serious: serious,detailed: detailed) }
            }
        case .result: result
        case .emoji:
            VStack(spacing: 2) {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 34),spacing: 2)], spacing: 4) {
                        let items = model.recent + emojis.split(separator: " ").map(String.init).filter { !model.recent.contains($0) }
                        ForEach(items,id: \.self) { item in
                            Button(item) { model.emoji(item) }.font(.system(size: 25)).frame(height: 36)
                        }
                    }
                }
                HStack { pill("ABC") { model.close() }; Spacer(); icon("delete.left","Delete") { model.delete() } }
            }
        case .snippets: clipboard
        case .voice:
            VStack {
                ScrollView { Text(model.transcript.isEmpty ? "Open the Reword app → Voice. Record or import audio, then send the transcript to this keyboard." : model.transcript).frame(maxWidth: .infinity, alignment: .leading) }
                if !model.transcript.isEmpty {
                    HStack {
                        pill("Dismiss") { clearVoice() }
                        pill("Insert", primary: true) {
                            if SettingsStore.shared.transcript == model.transcript { model.type(model.transcript) }
                            clearVoice()
                        }
                    }
                }
            }
        case .settings: settingsPanel
        case .keys: EmptyView()
        }
    }
    private var settingsPanel: some View {
        ScrollView {
            VStack(alignment: .leading,spacing: 8) {
                Text(model.isTest ? "Test settings only" : "For this keyboard session").font(.caption.bold())
                Toggle("Quick toolbar",isOn:$model.prefs.quickTools).disabled(model.wide)
                Toggle("Fast typing",isOn:$model.prefs.response.fast)
                Toggle("Number row",isOn:$model.prefs.numbers)
                Toggle("Word suggestions",isOn:$model.prefs.suggestions)
                Toggle("Key popups",isOn:$model.prefs.previews)
                HapticControls(strength:$model.prefs.feedback,palette:colors)
                Toggle("Key clicks",isOn:$model.prefs.keyClicks)
                Toggle("Punctuation right of Space",isOn:$model.prefs.punctuation)
                Toggle("Double space for period",isOn:$model.prefs.period)
                Toggle("Symbols on letters",isOn:$model.prefs.letterSymbols)
                CursorSpeedControl(speed:$model.prefs.cursorSpeed)
                choices(["Left","Full","Right"],active:p.hand) { model.prefs.hand = $0 }
                HStack {
                    Text("Height")
                    Slider(value:$model.prefs.height,in:228...340,step:4)
                }
                Text("Change defaults in Reword → Keyboard.").font(.caption)
                Divider()
                Text("Provider").font(.caption.bold())
                choices(RewordProvider.allCases.map { $0.rawValue }, active: p.provider.rawValue) { value in
                    if let provider = RewordProvider(rawValue: value) { model.prefs.provider = provider }
                }
                Text("Audience and tone").font(.caption.bold())
                choices(RewordPersona.allCases.map { $0.rawValue },active:p.persona.rawValue) { model.prefs.persona = RewordPersona(rawValue:$0) ?? .auto }
                choices(["Friendly","Direct","Diplomatic","Warm","Playful","Agree","Buy time","Decline"],active:p.tone) { model.prefs.tone = $0 }
                Text("Translate to").font(.caption.bold())
                choices(["English","Hindi","Punjabi","Hinglish","Spanish","French","German"],active:p.language) { model.prefs.language = $0 }
                Text("Model · " + p.model(p.provider)).font(.caption)
                if let models = p.modelLists[p.base(p.provider)], !models.isEmpty {
                    choices(models,active:p.model(p.provider)) { id in
                        let key = p.provider.rawValue
                        model.prefs.models[key] = id
                    }
                } else { Text("Refresh models in the Reword app to switch here.").font(.caption) }
            }
        }
    }
    private func choices(_ options: [String],active: String, choose: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal,showsIndicators: false) {
            HStack { ForEach(options,id: \.self) { name in pill(name,primary:name == active) { choose(name) } } }
        }
    }
    private func clearVoice() {
        if model.full { SettingsStore.shared.transcript = "" }
        model.transcript = ""
        model.close()
    }
    private var result: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.reading {
                Text(model.committing ? "Updating and checking your text…" :
                     (model.ready ? "Checking draft before replacement…" : "Reading draft…"))
                    .font(.caption.weight(.medium)).foregroundStyle(colors.inkMuted)
            } else if let summary = model.captureSummary {
                Text(summary).font(.caption.weight(.medium)).foregroundStyle(colors.inkMuted)
                    .lineLimit(2).minimumScaleFactor(0.85)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if !model.message.isEmpty { Text(model.message).font(.caption).foregroundStyle(.orange) }
                    if model.compare && model.full && model.capture?.scope != .clipboard {
                        Text("Text missing? Use Select All → Copy in your app, then tap Paste below.").font(.caption)
                    }
                    if model.compare || (model.working && !model.reading) {
                        Text(model.source).foregroundStyle(colors.inkMuted)
                        Divider()
                    }
                    if model.recoveryText.isEmpty {
                        Text(model.output).font(.system(size: 16))
                    } else {
                        Text(model.recoveryText).font(.system(size:16)).textSelection(.enabled)
                    }
                    if model.ready && !model.working && !model.canReplace && model.capture?.scope == .clipboard {
                        Text("Copy the result, then use Select All → Paste in your app. Reword couldn’t match the full selection.")
                            .font(.caption).foregroundStyle(colors.inkMuted)
                    } else if model.ready && !model.working && !model.canReplace {
                        Text(model.capture?.scope == .draft && !model.insertOnly
                             ? "Use Select All on the original to enable Replace, or copy the result."
                             : "The text or cursor changed. Try again or copy the result.")
                            .font(.caption).foregroundStyle(colors.inkMuted)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView(.horizontal,showsIndicators: false) {
                HStack(spacing: 5) {
                    if model.needsSelection && !model.working {
                        pill("Try again",primary:true) { model.run(model.action, retry:true) }
                    }
                    if model.ready && !model.working {
                        if let plan = model.editPlan {
                            pill(plan == .insert ? "Insert" : "Replace",primary:true) { model.apply() }
                        }
                        if model.full && !model.isTest {
                            pill(model.capture?.scope == .clipboard ? "Copy result" : "Copy",primary:!model.canReplace) {
                                UIPasteboard.general.string = model.output
                                model.label = "Copied"
                            }
                        }
                        if model.action == "Hinglish" { pill("Flip") { model.flipLanguage() } }
                        pill(model.compare ? "Hide original" : "Compare") { model.compare.toggle() }
                    }
                    if model.full && !model.working && model.recoveryText.isEmpty && model.capture?.scope != .clipboard {
                        pasteForWriting
                    }
                    if !model.recoveryText.isEmpty {
                        if model.full && !model.isTest {
                            pill("Copy original", primary:true) { UIPasteboard.general.string = model.recoveryText; model.label = "Copied" }
                            if !model.output.isEmpty { pill("Copy result") { UIPasteboard.general.string = model.output; model.label = "Copied" } }
                        }
                    } else if !model.working && !model.source.isEmpty {
                        pill("Retry") { model.run(model.action, retry: true) }
                    }
                    if model.working && !model.committing { pill("Cancel") { model.close() } }
                }
            }
        }
    }
}
