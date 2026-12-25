import SwiftUI
import RewordCore

struct ProviderSetup: View {
    @Binding var p: Preferences
    @State private var key = ""
    @State private var status = ""
    @State private var search = ""
    @State private var busy = false
    @State private var showList = false
    @State private var hasKey = false
    @State private var models = [String]()
    private let store = SettingsStore.shared
    private var provider: RewordProvider { p.provider }
    private var model: Binding<String> {
        Binding(get: { p.models[provider.rawValue] ?? "" },set: { p.models[provider.rawValue] = $0 })
    }
    private var endpoint: Binding<String> {
        Binding(get: { p.endpoints[provider.rawValue] ?? "" },set: { p.endpoints[provider.rawValue] = $0 })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Writing provider") {
                    Picker("Provider",selection:$p.provider) {
                        ForEach(RewordProvider.allCases) { Text($0.rawValue).tag($0) }
                    }.disabled(busy)
                    if provider.endpoint.isEmpty {
                        TextField("https://your-server.example/v1",text:endpoint)
                            .keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never).disabled(busy)
                        Text("Use an HTTPS OpenAI-compatible endpoint. Keys are saved separately for each URL.").font(.caption)
                    }
                    SecureField(hasKey ? "Replace saved key" : "Paste API key",text:$key)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    HStack {
                        Button("Save key") { save(key) }.disabled(key.trimmed.isEmpty || busy || p.base(provider).isEmpty)
                        Spacer()
                        if hasKey { Button("Remove key",role:.destructive) { save("") }.disabled(busy) }
                    }.buttonStyle(.borderless)
                    if hasKey { Label("Saved in Keychain",systemImage:"lock.fill").font(.caption) }
                }
                Section("Writing model") {
                    TextField(provider.defaultModel.isEmpty ? "Enter model ID" : provider.defaultModel,text:model)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().disabled(busy)
                    Button("Refresh available models") { perform(list:true) }.disabled(busy || p.privateMode || !key.isEmpty)
                    if !models.isEmpty { Button("Choose from \(models.count) models") { showList = true } }
                    Button("Test connection") { perform(list:false) }.disabled(busy || p.privateMode || !key.isEmpty)
                    if busy { ProgressView() }
                    if !status.isEmpty { Text(status).font(.footnote).textSelection(.enabled) }
                    Text("Save the key before testing. Choose a text generation model. Providers may also list audio or embedding models. The test sends only a short example.").font(.caption)
                }
                Section("Requests") {
                    Toggle("Stream compatible responses",isOn:$p.streaming)
                    Toggle("Use backup provider",isOn:$p.fallback)
                    if p.fallback {
                        Picker("Backup",selection:$p.backup) {
                            ForEach(RewordProvider.allCases) { Text($0.rawValue).tag($0) }
                        }
                        Text("On timeouts, rate limits or server errors, the same writing request goes to your backup. Each provider may charge for requests.").font(.caption)
                    }
                    Toggle("Block cloud requests",isOn:$p.privateMode)
                }
                Section { Text("Voice uses the same saved keys. Select its provider and speech model in Voice.").font(.footnote) }
            }
            .navigationTitle("AI Engine")
            .onAppear { reload() }
            .onChange(of: provider) { _, _ in reload() }
            .onChange(of: p.base(provider)) { _, _ in reload() }
            .sheet(isPresented:$showList) {
                NavigationStack {
                    List(models.filter { search.isEmpty || $0.localizedCaseInsensitiveContains(search) },id:\.self) { id in
                        Button(id) { model.wrappedValue = id; showList = false; status = "" }
                    }.searchable(text:$search).navigationTitle(provider.rawValue)
                    .toolbar { Button("Done") { showList = false } }
                }
            }
        }
    }
    private func reload() {
        key = ""
        search = ""
        status = ""
        models = []
        do { hasKey = !(try store.token(provider,p)).isEmpty }
        catch { hasKey = false; status = error.localizedDescription }
    }
    private func save(_ value: String) {
        do {
            try store.save(value,for:provider,prefs:p)
            reload()
            status = value.isEmpty ? "Key removed." : "Key saved."
        } catch { status = error.localizedDescription }
    }
    private func perform(list: Bool) {
        busy = true
        status = ""
        var options = p
        options.samples = ""
        options.fallback = false
        let start = Date()
        Task {
            defer { busy = false }
            do {
                if list {
                    models = try await AIClient.shared.models(options.provider,options)
                    p.modelLists[options.base(options.provider)] = Array(models.prefix(500))
                    showList = true
                } else {
                    _ = try await AIClient.shared.write("Fix",text:"hello world",prefs:options)
                    status = "Connected · " + String(format:"%.2f s",Date().timeIntervalSince(start))
                }
            } catch { status = error.localizedDescription }
        }
    }
}
