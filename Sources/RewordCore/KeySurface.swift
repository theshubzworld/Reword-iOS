import SwiftUI

public struct KeySurface: View, Equatable {
    // KeyboardWorkspace routes every action to the same session throughout its
    // lifetime. Candidate changes alone should not lay out every letter again.
    nonisolated public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.page == rhs.page && lhs.upper == rhs.upper && lhs.locked == rhs.locked &&
        lhs.globe == rhs.globe && lhs.wide == rhs.wide && lhs.extra == rhs.extra &&
        lhs.enter == rhs.enter && lhs.prefs == rhs.prefs
    }
    nonisolated public let prefs: Preferences
    nonisolated public let page: Int
    nonisolated public let upper: Bool, locked: Bool, globe: Bool, wide: Bool
    nonisolated public let extra: String, enter: String
    public var tap: (String) -> Void
    public var move: (Int) -> Void
    public var tracking: (Bool) -> Void
    @State private var popups = PopupState()
    @Environment(\.colorScheme) private var scheme
    private var palette: ThemePalette { prefs.palette(scheme) }
    @State private var alternatives = [String]()
    public init(_ prefs: Preferences, page: Int = 0, upper: Bool = false, locked: Bool = false,
                globe: Bool = true, wide: Bool = false, extra: String = "", enter: String = "return",
                tap: @escaping (String) -> Void = { _ in }, move: @escaping (Int) -> Void = { _ in },
                tracking: @escaping (Bool) -> Void = { _ in }) {
        self.prefs = prefs
        self.page = page
        self.upper = upper
        self.locked = locked
        self.globe = globe
        self.wide = wide
        self.extra = extra
        self.enter = enter
        self.tap = tap
        self.move = move
        self.tracking = tracking
    }
    private var rows: [String] {
        switch page {
        case 1: return ["1234567890","-/:;()$&@\"",".,?!'"]
        case 2: return ["[]{}#%^*+=","_\\|~<>€£₹•",".,?!'"]
        default: return upper ? ["QWERTYUIOP","ASDFGHJKL","ZXCVBNM"] : ["qwertyuiop","asdfghjkl","zxcvbnm"]
        }
    }
    private func key(_ token: String, icon: String = "", width: CGFloat? = nil, secondary: Bool = false, quick: Bool = false) -> some View {
        TouchKey(label: token == "enter" ? enter : token, icon: icon, alternate: secondary,
                 palette: palette, prefs: prefs, active: token == "shift" && upper,
                 tap: { if !alternatives.isEmpty { alternatives = [] }; tap(token) }, move: move,
                 tracking: tracking, popups: popups,
                 hint: page == 0 && prefs.letterSymbols ? SymbolKeys.hints[token.lowercased()] : nil,
                 quick: quick, insert: tap,
                 show: { alternatives = $0 })
            .frame(width: width)
    }
    private func row(_ letters: String) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in key(String(letter)) }
        }
    }
    public var body: some View {
        GeometryReader { bounds in
            let margin = prefs.hand == "Full" || wide ? 0.0 : min(bounds.size.width * 0.16, max(0, bounds.size.width - 310))
            let unit = (bounds.size.width - margin) / 10
            let symbol = SymbolKeys.besideSpace(enabled:page == 0 && prefs.punctuation,
                first:prefs.firstSymbol,context:extra)
            let metrics = BottomRowMetrics(width:bounds.size.width - margin,hasSymbol:symbol != nil)
            VStack(spacing: 0) {
                if prefs.numbers { row(page == 0 ? "1234567890" : "₹€£¥¢°©®™§") }
                row(rows[0])
                row(rows[1]).padding(.horizontal, page == 0 ? unit * 0.5 : 0)
                HStack(spacing: 0) {
                    if page == 0 {
                        key("shift", icon: locked ? "capslock.fill" : (upper ? "shift.fill" : "shift"), width: unit * 1.4, secondary: true)
                    } else { key(page == 1 ? "#+=" : "123", width: unit * 1.4, secondary: true) }
                    row(rows[2]).padding(.horizontal, unit * 0.1)
                    key("delete", icon: "delete.left", width: unit * 1.4, secondary: true)
                }
                HStack(spacing: 0) {
                    key(page == 0 ? "123" : "ABC", width:metrics.mode, secondary:true)
                    if globe { key("globe", icon:"globe", width:metrics.utility, secondary:true) }
                    key("emoji", icon:"face.smiling", width:metrics.utility, secondary:true)
                    key("space")
                    if let symbol {
                        key(symbol,width:metrics.symbol,quick:page == 0 && prefs.punctuation)
                    }
                    key("enter",width:metrics.enter,secondary:true)
                }
            }
            .padding(.leading, prefs.hand == "Right" ? margin : 0)
            .padding(.trailing, prefs.hand == "Left" ? margin : 0)
            .coordinateSpace(name: "reword.keyGrid")
            .overlay { PopupLayer(state:popups,palette:palette) }
            .onChange(of:bounds.size.width,initial:true) { _, width in popups.gridWidth = width }
            .onDisappear { popups.clear() }
            .overlay(alignment: .top) {
                if !alternatives.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(alternatives, id: \.self) { char in
                            Button(char) { tap(char); alternatives = [] }.frame(maxWidth: .infinity, minHeight: 44)
                        }
                        Button { alternatives = [] } label: { Image(systemName: "xmark").frame(width: 36,height: 44) }
                    }
                    .foregroundStyle(palette.ink)
                    .background(palette.trayTop, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 4)
                }
            }
        }
    }
}

public struct FavoriteSymbolPicker: View {
    @Binding private var symbol: String
    public init(symbol: Binding<String>) { _symbol = symbol }
    public var body: some View {
        Picker("Tap for",selection:$symbol) {
            ForEach(SymbolKeys.favorites,id:\.self) { value in Text(value).tag(value) }
        }
    }
}

public struct PunctuationEditor: View {
    @Binding private var prefs: Preferences
    public init(prefs: Binding<Preferences>) { _prefs = prefs }

    public var body: some View {
        let symbols = prefs.popupSymbols
        let limits = SymbolKeys.countRange
        List {
            Section {
                HStack(spacing:0) {
                    ForEach(symbols,id:\.self) { value in
                        Text(value).font(.title2.weight(.medium))
                            .frame(maxWidth:.infinity,minHeight:46)
                            .foregroundStyle(value == prefs.firstSymbol ? Color.white : Color.primary)
                            .background(value == prefs.firstSymbol ? Color.accentColor : Color.clear,
                                        in:RoundedRectangle(cornerRadius:8))
                    }
                }
            }
            Section {
                ForEach(symbols,id:\.self) { value in
                    HStack {
                        Text(value).font(.title2)
                        if value == prefs.firstSymbol {
                            Spacer()
                            Text("Tap key").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .deleteDisabled(value == prefs.firstSymbol || symbols.count <= limits.lowerBound)
                }
                .onMove { offsets, destination in
                    var order = symbols
                    order.move(fromOffsets:offsets,toOffset:destination)
                    prefs.popupSymbols = order
                }
                .onDelete { offsets in
                    var order = symbols
                    order.remove(atOffsets:offsets)
                    prefs.popupSymbols = order
                }
            } header: {
                Text("Popup symbols · \(symbols.count) of \(limits.upperBound)")
            } footer: {
                Text("Drag to reorder. Use minus to make room for a different symbol. Keep 6 to 8 symbols, including your tap key.")
            }
            if symbols.count < limits.upperBound {
                Section("Add a symbol") {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:42))]) {
                        ForEach(SymbolKeys.favorites.filter { !symbols.contains($0) },id:\.self) { value in
                            Button { prefs.popupSymbols = symbols + [value] } label: {
                                Text(value).font(.title2).frame(maxWidth:.infinity,minHeight:44)
                                    .contentShape(Rectangle())
                            }.buttonStyle(.borderless)
                        }
                    }
                }
            }
            Section {
                Button("Restore default symbols") { prefs.popupSymbols = SymbolKeys.defaults }
            }
        }
        .environment(\.editMode,.constant(.active))
        .navigationTitle("Punctuation")
        .navigationBarTitleDisplayMode(.inline)
    }
}

public struct CursorSpeedControl: View {
    @Binding private var speed: Int
    public init(speed: Binding<Int>) { _speed = speed }
    public var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text("Cursor speed").font(.subheadline)
            Picker("Cursor speed", selection:$speed) {
                Text("Precise").tag(0)
                Text("Balanced").tag(1)
                Text("Fast").tag(2)
            }.pickerStyle(.segmented)
        }
    }
}

private struct KeyPopup {
    let owner: UUID
    let text: String
    let frame: CGRect
}

// Only the overlay observes popup changes. A quick tap never waits for its preview to fade.
@MainActor
private final class PopupState: ObservableObject {
    var gridWidth: CGFloat = 320
    @Published var item: KeyPopup?
    @Published var strip: SymbolStrip?
    @Published var selected = 0
    func options(_ key: KeyPopup, extras: [String], punctuation: Bool = false) {
        present(key)
        let options = SymbolStrip(preferred:key.text,extras:extras,center:key.frame.midX,available:gridWidth,punctuation:punctuation)
        lastTick = ProcessInfo.processInfo.systemUptime
        selected = options.initial
        strip = options
    }
    private var lastTick: TimeInterval = 0
    func highlight(_ owner: UUID, _ dx: CGFloat, location: CGPoint, feedback: Double) {
        guard let item, item.owner == owner, let strip else { return }
        let x = location.y <= -3 ? Double(item.frame.minX + location.x) : nil
        let index = strip.selection(dx, insideAt:x)
        guard index != selected else { return }
        selected = index
        if strip.punctuation && feedback > 0 {
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastTick >= 0.04 {
                KeyFeedback.play(feedback * 0.45)
                lastTick = now
            }
        }
    }
    func symbol(_ owner: UUID) -> String? {
        guard item?.owner == owner, let strip else { return nil }
        return strip.items[selected]
    }
    private var pending: Task<Void,Never>?
    func present(_ item: KeyPopup) {
        pending?.cancel()
        if strip != nil { strip = nil }
        self.item = item
    }
    func release(_ owner: UUID, delayMS: Int) {
        guard item?.owner == owner else { return }
        if strip != nil { clear(); return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delayMS) * 1_000_000)
            guard !Task.isCancelled, self?.item?.owner == owner else { return }
            self?.item = nil
        }
    }
    func clear() {
        pending?.cancel()
        if strip != nil { strip = nil }
        if item != nil { item = nil }
    }
}

private struct PopupLayer: View {
    @ObservedObject var state: PopupState
    let palette: ThemePalette
    var body: some View {
        GeometryReader { geo in
            if let key = state.item, let strip = state.strip {
                HStack(spacing:0) {
                    ForEach(Array(strip.items.enumerated()),id:\.offset) { index, text in
                        Text(text).font(.system(size:strip.punctuation ? 26 : 22,weight:.medium))
                            .foregroundStyle(state.selected == index ? palette.accentInk : palette.ink)
                            .frame(width:strip.width,height:strip.height)
                            .background(state.selected == index ? palette.accent : Color.clear,
                                        in:RoundedRectangle(cornerRadius:8))
                    }
                }
                .padding(3)
                .background(palette.isDark ? Color(white:0.22) : Color.white,in:RoundedRectangle(cornerRadius:11))
                .shadow(color:.black.opacity(0.25),radius:3,y:2)
                .position(x:strip.origin + strip.width * Double(strip.items.count) / 2,
                          y:max(-16,key.frame.minY - strip.height / 2 - 3))
            } else if let key = state.item {
                let width: CGFloat = max(48, min(62, key.frame.width + 18))
                let x = min(max(width / 2 + 1, key.frame.midX), geo.size.width - width / 2 - 1)
                let fill = palette.isDark ? Color(white:0.26) : palette.keyTop
                ZStack {
                    RoundedRectangle(cornerRadius:4)
                        .fill(fill).frame(width:16,height:16).rotationEffect(.degrees(45))
                        .offset(x:key.frame.midX - x,y:18)
                    Text(key.text).font(.system(size:31,weight:.medium))
                        .foregroundStyle(palette.ink)
                        .frame(width:width,height:46)
                        .background(fill,in:RoundedRectangle(cornerRadius:12,style:.continuous))
                }
                .shadow(color:.black.opacity(0.28),radius:3,y:2)
                .position(x:x,y:max(-15,key.frame.minY - 22))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct TouchKey: View {
    let label: String, icon: String, alternate: Bool, palette: ThemePalette, prefs: Preferences, active: Bool
    let tap: () -> Void, move: (Int) -> Void, tracking: (Bool) -> Void
    let popups: PopupState
    let hint: String?
    let quick: Bool
    let insert: (String) -> Void
    let show: ([String]) -> Void
    @GestureState private var touching = false
    @State private var pressed = false
    @State private var held = false
    @State private var repeating: Task<Void,Never>?
    @State private var cursor = SpacebarCursor()
    @State private var owner = UUID()
    private static let accents = ["a":"áàâäæãå","e":"éèëê","i":"íîïì","o":"óòöôøõ","u":"úùüû","n":"ñ","c":"ç","s":"ß","$":"₹€£¥¢",".":"…","?":"¿","!":"¡","-":"–—"]
    private var small: Bool { label.count > 1 && icon.isEmpty }
    private func openPunctuation(_ frame: CGRect) {
        guard pressed && !held else { return }
        held = true
        popups.options(KeyPopup(owner:owner,text:label,frame:frame),
                       extras:prefs.popupSymbols(for:label), punctuation:true)
        KeyFeedback.play(prefs.feedback * 0.65)
    }

    private func begin(_ frame: CGRect) {
        pressed = true
        held = false
        if label == "space" { cursor = SpacebarCursor() }
        if prefs.previews && !small && icon.isEmpty {
            popups.present(KeyPopup(owner:owner,text:label,frame:frame))
        }
        if label == "delete" { tap() }
        guard quick || hint != nil || label == "space" || label == "delete" || Self.accents[label.lowercased()] != nil else { return }
        repeating = Task { @MainActor in
            do {
                let delay = quick ? prefs.response.punctuationMS :
                    (label == "space" ? prefs.response.cursorMS : prefs.response.holdMS)
                try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000)
                guard pressed && !Task.isCancelled else { return }
                if label == "delete" {
                    while !Task.isCancelled && pressed {
                        tap()
                        try await Task.sleep(nanoseconds: UInt64(prefs.response.repeatMS) * 1_000_000)
                    }
                } else if label == "space" {
                    if !cursor.active { cursor.engage(); held = true; tracking(true) }
                } else if quick {
                    openPunctuation(frame)
                } else if let hint {
                    held = true
                    let chars = Self.accents[label.lowercased()] ?? ""
                    let more = chars.map { label == label.uppercased() ? String($0).uppercased() : String($0) }
                    popups.options(KeyPopup(owner:owner,text:hint,frame:frame), extras:more)
                    KeyFeedback.play(prefs.feedback)
                } else if let chars = Self.accents[label.lowercased()] {
                    held = true
                    popups.clear()
                    show((label == label.uppercased() ? chars.uppercased() : chars).map { String($0) })
                }
            } catch { return }
        }
    }

    private func slide(_ value: DragGesture.Value, in bounds: GeometryProxy) {
        let distance = value.translation
        if quick && !held && SymbolKeys.opensOnSwipe(vertical:distance.height) {
            repeating?.cancel()
            openPunctuation(bounds.frame(in:.named("reword.keyGrid")))
        }
        if held && (quick || hint != nil) {
            popups.highlight(owner,distance.width,location:value.location,feedback:prefs.feedback)
            return
        }
        guard label == "space" else { return }
        let wasActive = cursor.active
        let amount = cursor.drag(x:distance.width,y:distance.height,speed:prefs.cursorSpeed)
        if !wasActive && cursor.active {
            held = true
            tracking(true)
        }
        if amount != 0 { move(amount) }
    }
    private func end() {
        guard pressed else { return }
        repeating?.cancel()
        repeating = nil
        if cursor.active {
            cursor = SpacebarCursor()
            tracking(false)
        }
        popups.release(owner, delayMS:prefs.response.previewMS)
        pressed = false
        held = false
    }

    var body: some View {
        GeometryReader { bounds in
            face
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0)
                    .updating($touching) { _, state, _ in state = true }
                    .onChanged { value in
                        if !pressed { begin(bounds.frame(in:.named("reword.keyGrid"))) }
                        slide(value,in:bounds)
                    }.onEnded { value in
                        guard pressed else { return }
                        slide(value,in:bounds)
                        let choice = held && value.translation.height < 48 ? popups.symbol(owner) : nil
                        let send = !held && label != "delete" && abs(value.translation.height) < 55
                        end()
                        if let choice { insert(choice) }
                        else if send { tap() }
                    })
        }
        .onChange(of: touching) { _, down in
            if !down && pressed {
                // SwiftUI can reset the gesture state just before delivering onEnded.
                // Cancel holds now but allow the actual tap to finish first.
                repeating?.cancel()
                DispatchQueue.main.async { if !touching && pressed { end() } }
            }
        }
        .onDisappear { end() }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(Text(label))
        .accessibilityHint(Text(quick ? "Hold or swipe up, then slide to select punctuation" : (hint.map { "Hold for " + $0 } ?? "")))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { tap() }
    }
    private var face: some View {
        let shape = RoundedRectangle(cornerRadius: prefs.radius, style: .continuous)
        let color = active ? palette.accent : (alternate ? palette.keyAlt : palette.keyTop)
        return ZStack {
            shape.fill(color).shadow(color: .black.opacity(palette.isDark ? 0.42 : 0.24), radius: 0.6, y: 1)
            shape.strokeBorder(palette.keyRim, lineWidth: 0.5)
            if touching && (prefs.response.fast || pressed) { shape.fill(palette.ink.opacity(0.14)) }
            Group {
                if !icon.isEmpty { Image(systemName: icon).font(.system(size: 18)) }
                else {
                    Text(held && label == "space" ? "‹  cursor  ›" : label)
                        .font(.system(size: small ? 14 : prefs.font, weight: prefs.bold ? .semibold : .regular))
                        .minimumScaleFactor(0.65).lineLimit(1).padding(.horizontal, 2)
                }
            }.foregroundStyle(active ? palette.accentInk : palette.ink)
                .offset(y:hint == nil ? 0 : 3)
            if let hint {
                Text(hint).font(.system(size:10,weight:.semibold))
                    .foregroundStyle(palette.ink.opacity(0.68))
                    .padding(.top,1).padding(.trailing,3)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(prefs.gap * 0.5)
    }
}
