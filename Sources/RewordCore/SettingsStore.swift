import Foundation
import Security
import SwiftUI

public enum RewordProvider: String, CaseIterable, Codable, Identifiable, Sendable {
    case groq = "Groq", openAI = "OpenAI", gemini = "Gemini", claude = "Claude"
    case router = "OpenRouter", cerebras = "Cerebras", mistral = "Mistral"
    case ollama = "Ollama", custom = "Custom"
    public var id: String { rawValue }
    public var endpoint: String {
        switch self {
        case .groq: return "https://api.groq.com/openai/v1"
        case .openAI: return "https://api.openai.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .claude: return "https://api.anthropic.com/v1"
        case .router: return "https://openrouter.ai/api/v1"
        case .cerebras: return "https://api.cerebras.ai/v1"
        case .mistral: return "https://api.mistral.ai/v1"
        case .custom, .ollama: return ""
        }
    }
    public var defaultModel: String {
        switch self {
        case .groq: return "openai/gpt-oss-20b"
        case .gemini: return "gemini-flash-latest"
        case .openAI: return "gpt-5-mini"
        case .mistral: return "mistral-small-latest"
        case .router: return "openrouter/free"
        default: return ""
        }
    }
    public var speechModel: String {
        switch self {
        case .groq: return "whisper-large-v3-turbo"
        case .openAI: return "gpt-transcribe"
        case .gemini: return defaultModel
        default: return ""
        }
    }
}

public enum RewordPersona: String, CaseIterable, Codable, Identifiable, Sendable {
    case auto = "Auto", boss = "Boss", client = "Client", friend = "Friend", bae = "Bae"
    public var id: String { rawValue }
}

public struct Preferences: Codable, Equatable, Sendable {
    public init() {}
    public var theme = RewordThemeID.auto
    public var height = 270.0, gap = 5.0, radius = 7.0, font = 22.0, feedback = HapticPreset.balanced.strength
    public var bold = false, numbers = false, previews = true, caps = true, period = false
    public var suggestions = true, autocorrect = false, smartPunctuation = true, hinglish = true
    public var hand = "Full", accent = "Theme", dictionary = "", shortcuts = "", snippets = ""
    public var persona = RewordPersona.auto
    public var samples = "", avoidCliches = true, privateMode = false
    public var toolbar = ToolbarActions.defaults
    public var visibleToolbar: [String] {
        ToolbarActions.visible(toolbar, available: Writing.actions + Writing.saved(self).keys.sorted())
    }
    private var responseSettings: TypingResponse?
    public var response: TypingResponse {
        get { responseSettings ?? TypingResponse() }
        set { responseSettings = newValue }
    }
    public var prompts = "", instruction = "", language = "English", tone = "Friendly"
    public var provider = RewordProvider.groq, speech = RewordProvider.groq
    public var models = [String:String](), speechModels = [String:String](), endpoints = [String:String]()
    public var speechLanguage = "Auto", fallback = false, backup = RewordProvider.openAI
    // Optional so existing preferences decode without losing saved settings.
    private var quickToolsEnabled: Bool?
    private var soundEnabled: Bool?
    private var punctuationEnabled: Bool?
    private var letterSymbolsEnabled: Bool?
    private var favoriteOne: String?
    // Build 5 stored two keys. Keep its second favorite as a nearby hold choice.
    private var favoriteTwo: String?
    public var punctuation: Bool {
        get { punctuationEnabled ?? true }
        set { punctuationEnabled = newValue }
    }
    public var letterSymbols: Bool {
        get { letterSymbolsEnabled ?? false }
        set { letterSymbolsEnabled = newValue }
    }
    private var punctuationOrder: [String]?
    public var firstSymbol: String {
        get { favoriteOne ?? "." }
        set {
            if let order = punctuationOrder {
                punctuationOrder = SymbolKeys.menu(key:newValue, order:order, oldKey:firstSymbol)
            }
            favoriteOne = newValue
        }
    }
    public var popupSymbols: [String] {
        get { SymbolKeys.menu(key:firstSymbol, order:punctuationOrder, secondary:favoriteTwo) }
        set { punctuationOrder = SymbolKeys.menu(key:firstSymbol, order:newValue) }
    }
    func popupSymbols(for key: String) -> [String] {
        SymbolKeys.menu(key:key, order:popupSymbols, oldKey:firstSymbol)
    }
    private var cursorSpeedSetting: Int?
    public var keyClicks: Bool {
        get { soundEnabled ?? true }
        set { soundEnabled = newValue }
    }
    // 0 = precise, 1 = balanced, 2 = fast.
    public var cursorSpeed: Int {
        get { min(2, max(0, cursorSpeedSetting ?? 1)) }
        set { cursorSpeedSetting = min(2, max(0, newValue)) }
    }
    public var quickTools: Bool {
        get { quickToolsEnabled ?? true }
        set { quickToolsEnabled = newValue }
    }
    public var streaming = true
    public var modelLists = [String:[String]]()
    public func model(_ p: RewordProvider, audio: Bool = false) -> String {
        let value = (audio ? speechModels : models)[p.rawValue]?.trimmed ?? ""
        return value.isEmpty ? (audio ? p.speechModel : p.defaultModel) : value
    }
    public func base(_ p: RewordProvider) -> String {
        p.endpoint.isEmpty ? (endpoints[p.rawValue]?.trimmed ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/")) : p.endpoint
    }
    public func palette(_ scheme: ColorScheme) -> ThemePalette {
        var result = theme.resolved(for: scheme)
        let colors: [String:UInt32] = ["Ocean":0x0861D9, "Iris":0x7041CA, "Forest":0x007660, "Rose":0xBE3059]
        if let hex = colors[accent] {
            result.accent = Color(hex: hex)
            result.accentInk = .white
        }
        return result
    }
    public func layoutHeight(_ wide: Bool) -> CGFloat {
        let keys = wide ? min(225, height * 0.8) : height
        let extra: Double = numbers ? (wide ? 32 : 42) : 0
        return keys + extra + (quickTools && !wide ? 38 : 0)
    }
}

public extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var lines: [String] { components(separatedBy: .newlines).map { $0.trimmed }.filter { !$0.isEmpty } }
}

public final class SettingsStore: @unchecked Sendable {
    public static let shared = SettingsStore()
    private static let groups = ["group.XTL-PG9D4D3985.reword.shubz.shared", "group.reword.shubz.shared"]
    public let group: String?
    private let defaults: UserDefaults
    private let prefsKey = "reword.preferences.v2"

    private init() {
        let authorized = Self.groups.first { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }
        group = authorized
        defaults = authorized.flatMap { UserDefaults(suiteName: $0) } ?? .standard
    }
    public var preferences: Preferences {
        get {
            if let d = defaults.data(forKey: prefsKey), let p = try? JSONDecoder().decode(Preferences.self, from: d) { return p }
            var p = Preferences()
            p.theme = RewordThemeID(rawValue: defaults.string(forKey: "reword.theme") ?? "") ?? .auto
            p.samples = (defaults.stringArray(forKey: "reword.voiceSamples") ?? []).joined(separator: "\n")
            p.persona = RewordPersona(rawValue: defaults.string(forKey: "reword.persona") ?? "") ?? .auto
            if defaults.object(forKey: "reword.haptics") as? Bool == false { p.feedback = 0 }
            p.avoidCliches = defaults.object(forKey: "reword.blockAICliches") as? Bool ?? true
            if let old = defaults.string(forKey: "reword.provider") {
                p.provider = old == "geminiFlash" ? .gemini : (old == "openAIMini" ? .openAI : .groq)
                p.models[p.provider.rawValue] = defaults.string(forKey: "reword.modelOverride")
            }
            return p
        }
        set { if let d = try? JSONEncoder().encode(newValue) { defaults.set(d, forKey: prefsKey) } }
    }
    public var legacyKeyPresent: Bool { [defaults, UserDefaults.standard].contains { !($0.string(forKey: "reword.apiKey") ?? "").isEmpty } }
    public func deleteLegacyKey() { for d in [defaults, UserDefaults.standard] { d.removeObject(forKey: "reword.apiKey") } }

    // Bind custom tokens to the actual server, even if the user later changes the URL.
    private func query(_ provider: RewordProvider, _ prefs: Preferences) -> [String:Any] {
        var q: [String:Any] = [kSecClass as String:kSecClassGenericPassword,
            kSecAttrService as String:"com.shubzworld.reword.tokens",
            kSecAttrAccount as String:provider.rawValue + "|" + prefs.base(provider)]
        if let group { q[kSecAttrAccessGroup as String] = group }
        return q
    }
    public func token(_ p: RewordProvider, _ prefs: Preferences) throws -> String {
        var q = query(p, prefs)
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = item as? Data else { throw RewordError("Keychain read failed (\(status)). Check sharing in Setup.") }
        return String(decoding: data, as: UTF8.self)
    }
    public func save(_ key: String, for p: RewordProvider, prefs: Preferences) throws {
        var q = query(p, prefs)
        let status: OSStatus
        if key.trimmed.isEmpty {
            status = SecItemDelete(q as CFDictionary)
            if status == errSecItemNotFound { return }
        } else {
            let attributes: [String:Any] = [kSecValueData as String:Data(key.trimmed.utf8),
                kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
            let updated = SecItemUpdate(q as CFDictionary, attributes as CFDictionary)
            if updated == errSecItemNotFound {
                q.merge(attributes) { _, new in new }
                status = SecItemAdd(q as CFDictionary, nil)
            } else { status = updated }
        }
        guard status == errSecSuccess else { throw RewordError("Keychain update failed (\(status)). Check signing.") }
    }
    public func markKeyboard(fullAccess: Bool) {
        if fullAccess && group != nil { defaults.set(Date(), forKey: "keyboard.seen") }
    }
    public var lastKeyboard: Date? { defaults.object(forKey: "keyboard.seen") as? Date }
    public var pinnedClips: [String] {
        get { defaults.stringArray(forKey: "clipboard.pinned") ?? [] }
        set { defaults.set(Array(newValue.prefix(20)), forKey: "clipboard.pinned") }
    }
    public var recentEmoji: [String] {
        get { defaults.stringArray(forKey: "recentEmoji") ?? [] }
        set { defaults.set(Array(newValue.prefix(16)), forKey: "recentEmoji") }
    }
    public var transcript: String {
        get {
            guard let date = defaults.object(forKey: "voice.time") as? Date, Date().timeIntervalSince(date) < 600 else { return "" }
            return defaults.string(forKey: "voice.result") ?? ""
        }
        set {
            if newValue.isEmpty { defaults.removeObject(forKey: "voice.result"); defaults.removeObject(forKey: "voice.time") }
            else { defaults.set(newValue, forKey: "voice.result"); defaults.set(Date(), forKey: "voice.time") }
        }
    }
}

