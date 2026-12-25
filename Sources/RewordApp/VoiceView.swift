import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import UIKit
import RewordCore

@MainActor
final class VoiceNote: ObservableObject {
    @Published var recording = false
    @Published var busy = false
    @Published var authorizing = false
    @Published var message = ""
    @Published var raw = ""
    @Published var text = ""
    @Published var name = ""
    @Published var elapsed = 0
    private var recorder: AVAudioRecorder?
    private var audio = Data(), ext = "m4a"
    private var timer: Task<Void,Never>?
    private var request: Task<Void,Never>?
    private var revision = 0
    private let session = AVAudioSession.sharedInstance()
    var available: Bool { !audio.isEmpty }

    func record() async {
        guard !authorizing && !recording && !busy else { return }
        authorizing = true
        defer { authorizing = false }
        guard await AVAudioApplication.requestRecordPermission() else {
            message = "Allow microphone access for Reword in Settings."
            return
        }
        guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { return }
        do {
            try session.setCategory(.record,mode:.default)
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("reword-" + UUID().uuidString + ".m4a")
            let settings: [String:Any] = [AVFormatIDKey:kAudioFormatMPEG4AAC, AVSampleRateKey:24000.0,
                                           AVNumberOfChannelsKey:1, AVEncoderBitRateKey:64000]
            let device = try AVAudioRecorder(url:url,settings:settings)
            guard device.record() else { throw RewordError("The microphone is unavailable.") }
            recorder = device
            elapsed = 0
            recording = true
            message = ""
            timer = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    guard !Task.isCancelled, let self, let device = self.recorder else { return }
                    self.elapsed = Int(device.currentTime)
                    if !device.isRecording || self.elapsed >= 1200 { self.stop(); return }
                }
            }
        } catch {
            try? session.setActive(false)
            message = error.localizedDescription
        }
    }
    func stop() {
        guard let recorder else { return }
        timer?.cancel()
        recorder.stop()
        self.recorder = nil
        recording = false
        try? session.setActive(false,options:.notifyOthersOnDeactivation)
        defer { try? FileManager.default.removeItem(at: recorder.url) }
        load(recorder.url, recorded:true)
    }
    func load(_ url: URL, recorded: Bool = false) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
            guard size > 0 && size <= 14_000_000 else { throw RewordError("Choose a nonempty audio file up to 14 MB.") }
            let file = try Data(contentsOf:url)
            clear()
            ext = url.pathExtension.lowercased()
            audio = file
            name = recorded ? "Voice note · \(elapsed) s" : url.lastPathComponent
        } catch { message = error.localizedDescription }
    }
    func cancel() {
        revision += 1
        request?.cancel()
        busy = false
    }
    func clear() {
        cancel()
        name = ""
        raw = ""
        text = ""
        message = ""
        audio = Data()
    }
    func run(_ options: Preferences, polish: String? = nil) {
        cancel()
        let id = revision, input = text, data = audio, suffix = ext
        busy = true
        message = ""
        request = Task {
            do {
                if let polish {
                    let result = try await AIClient.shared.write(polish,text:input,prefs:options)
                    guard revision == id else { return }
                    text = result.0
                    message = result.1
                } else {
                    let result = try await AIClient.shared.transcribe(data,ext:suffix,prefs:options)
                    guard revision == id else { return }
                    text = result
                    raw = result
                    message = "Review before inserting."
                }
            } catch { if revision == id { message = error.localizedDescription } }
            if revision == id { busy = false }
        }
    }
}

struct VoiceView: View {
    @Binding var p: Preferences
    @StateObject private var note = VoiceNote()
    @State private var importing = false
    @State private var permissionTask: Task<Void,Never>?
    @Environment(\.scenePhase) private var phase
    private var model: Binding<String> {
        Binding(get:{ p.speechModels[p.speech.rawValue] ?? "" },set:{ p.speechModels[p.speech.rawValue] = $0 })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Speech recognition") {
                    Picker("Provider",selection:$p.speech) {
                        ForEach([RewordProvider.groq,.openAI,.gemini,.custom]) { Text($0.rawValue).tag($0) }
                    }
                    TextField(p.speech.speechModel.isEmpty ? "Speech model ID" : p.speech.speechModel,text:model)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Picker("Language",selection:$p.speechLanguage) {
                        ForEach(["Auto","English","Hindi","Punjabi","Hinglish"],id:\.self) { Text($0) }
                    }
                }.disabled(note.busy || note.recording)
                Section {
                    Button { if note.recording { note.stop() } else { permissionTask = Task { await note.record() } } } label: {
                        Label(note.recording ? "Stop · \(note.elapsed) s" : "Record voice note",systemImage:note.recording ? "stop.circle.fill" : "mic.circle.fill")
                            .font(.headline).foregroundStyle(.red)
                    }.disabled(note.busy || note.authorizing)
                    if !note.recording {
                        Button("Import audio") { importing = true }.disabled(note.busy || note.authorizing)
                        if note.available {
                            Text(note.name).font(.caption)
                            if note.busy { Button("Cancel") { note.cancel() } }
                            else { Button("Transcribe with " + p.speech.rawValue) { note.run(p) }.disabled(p.privateMode) }
                        }
                    }
                    if !note.message.isEmpty { Text(note.message).font(.footnote) }
                    if note.busy { ProgressView() }
                } footer: {
                    Text("Record up to 20 minutes or import up to 14 MB. Transcribe uploads audio to the selected provider. Rewriting sends text to your writing provider.")
                }
                if !note.raw.isEmpty {
                    Section("Transcript") {
                        TextEditor(text:$note.text).frame(minHeight:120)
                        HStack {
                            Button("Original") { note.text = note.raw }
                            Spacer()
                            Button("Clean up") { note.run(p,polish:"Fix") }.disabled(p.privateMode)
                            Spacer()
                            Button("Professional") { note.run(p,polish:"Professional") }.disabled(p.privateMode)
                        }.buttonStyle(.borderless)
                        Button("Send to keyboard") {
                            SettingsStore.shared.transcript = note.text
                            note.message = "Return to your chat and tap the waveform on Reword within 10 minutes."
                        }.disabled(note.text.trimmed.isEmpty || SettingsStore.shared.group == nil)
                        Button("Copy") { UIPasteboard.general.string = note.text; note.message = "Copied" }
                    }.disabled(note.busy || note.recording)
                }
                if note.available && !note.recording { Button("Clear note and transcript",role:.destructive) { note.clear(); SettingsStore.shared.transcript = "" } }
            }
            .navigationTitle("Voice")
            .fileImporter(isPresented:$importing,allowedContentTypes:[.audio,.mpeg4Movie]) { result in
                do { note.load(try result.get()) } catch { note.message = error.localizedDescription }
            }
            .onChange(of: phase) { _, value in if value == .background { note.stop() } }
            .onDisappear { permissionTask?.cancel(); note.stop() }
        }
    }
}
