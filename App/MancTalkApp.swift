import SwiftUI
import Speech
import AVFoundation
import UIKit

@main struct MancTalkApp: App {
    var body: some Scene { WindowGroup { Home() } }
}
struct Home: View {
    @StateObject private var speech = Dictation()
    @State private var language = "de-DE"
    @AppStorage("endpoint", store: UserDefaults(suiteName: "group.com.manctalk.shared")) private var endpoint = "https://tommyf.prod.page/translate"
    @AppStorage("token", store: UserDefaults(suiteName: "group.com.manctalk.shared")) private var token = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Tastatur") {
                    Text("Einstellungen → Allgemein → Tastatur → Tastaturen → MancTalk. Für Online-Übersetzung vollen Zugriff erlauben.")
                }
                Section("Wörterbuch") { NavigationLink("Eigene Wörter verwalten") { DictionaryView() } }
                Section("Server") {
                    TextField("HTTPS Übersetzungs-URL", text: $endpoint).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("MancTalk Zugangscode", text: $token)
                }
                Section("Sprache zu Text") {
                    Picker("Sprache", selection: $language) {
                        Text("Deutsch").tag("de-DE")
                        Text("Englisch").tag("en-GB")
                    }.disabled(speech.recording)
                    TextEditor(text: $speech.text).frame(minHeight: 120)
                    Button(speech.recording ? "Diktat stoppen" : "Diktat starten") {
                        if speech.recording { speech.stop() } else { speech.start(language) }
                    }
                    Button("Text kopieren") { UIPasteboard.general.string = speech.text }
                    Text(speech.status).font(.caption)
                }
            }.navigationTitle("🐝 MancTalk")
        }
    }
}
@MainActor final class Dictation: ObservableObject {
    @Published var text = ""
    @Published var recording = false
    @Published var status = ""
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var tapped = false
    private var generation = UUID()
    func start(_ locale: String) {
        SFSpeechRecognizer.requestAuthorization { auth in
            Task { @MainActor in
                guard auth == .authorized else { self.status = "Sprachberechtigung fehlt"; return }
                AVAudioApplication.requestRecordPermission { allowed in
                    Task { @MainActor in
                        guard allowed else { self.status = "Mikrofonberechtigung fehlt"; return }
                        self.begin(locale)
                    }
                }
            }
        }
    }
    private func begin(_ locale: String) {
        stop()
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: locale)), r.isAvailable, r.supportsOnDeviceRecognition else { status = "Lokales Diktat nicht verfügbar"; return }
        recognizer = r
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.requiresOnDeviceRecognition = true
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        req.contextualStrings = ["Muvy", "Navy", "Ruxxy", "Cherry", "MancTalk", "Nicegram", "Pocketwanker"]
        request = req
        let session = generation
        do {
            try AVAudioSession.sharedInstance().setCategory(.record, mode: .measurement)
            try AVAudioSession.sharedInstance().setActive(true)
            let node = engine.inputNode
            node.installTap(onBus: 0, bufferSize: 1024, format: node.outputFormat(forBus: 0)) { buffer, _ in req.append(buffer) }
            tapped = true
            engine.prepare()
            try engine.start()
            recording = true
            status = "Diktat läuft"
            task = r.recognitionTask(with: req) { result, error in
                Task { @MainActor in
                    guard self.generation == session else { return }
                    if let result { self.text = result.bestTranscription.formattedString }
                    if error != nil || result?.isFinal == true { self.stop() }
                }
            }
        } catch { stop(); status = error.localizedDescription }
    }
    func stop() {
        generation = UUID()
        engine.stop()
        if tapped { engine.inputNode.removeTap(onBus: 0); tapped = false }
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        recording = false
        status = ""
        try? AVAudioSession.sharedInstance().setActive(false)
    }
}

struct DictionaryView: View {
    private let store = UserDefaults(suiteName: "group.com.manctalk.shared")
    @State private var words: [String] = UserDefaults(suiteName: "group.com.manctalk.shared")?.stringArray(forKey: "protectedWords") ?? []
    @State private var entry = ""
    var body: some View {
        List {
            Section("Geschützte Wörter") {
                TextField("Wort oder Name", text: $entry).autocorrectionDisabled()
                Button("Hinzufügen") {
                    let word = entry.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !word.isEmpty, word.count <= 80, !words.contains(word) else { return }
                    words.append(word)
                    save()
                    entry = ""
                }
                ForEach(words, id: \.self) { word in Text(word) }
                    .onDelete { offsets in words.remove(atOffsets: offsets); save() }
            }
        }.navigationTitle("Wörterbuch").toolbar { EditButton() }
    }
    private func save() { store?.set(words, forKey: "protectedWords") }
}
