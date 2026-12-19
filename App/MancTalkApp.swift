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
    @State private var connectionStatus = ""
    @State private var checking = false
    @AppStorage("endpoint", store: UserDefaults(suiteName: "group.com.manctalk.shared")) private var endpoint = "https://tommyf.prod.page/translate"
    @AppStorage("token", store: UserDefaults(suiteName: "group.com.manctalk.shared")) private var token = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Tastatur") {
                    Text("Einstellungen → Allgemein → Tastatur → Tastaturen → MancTalk. Für Online-Übersetzung vollen Zugriff erlauben.")
                }
                Section("Wörterbuch") { NavigationLink("Eigene Wörter verwalten") { DictionaryView(endpoint: endpoint, token: token) } }
                Section("Server") {
                    TextField("HTTPS Übersetzungs-URL", text: $endpoint).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("MancTalk Zugangscode", text: $token).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button(checking ? "Prüfe …" : "Verbindung testen") { Task { await checkConnection() } }.disabled(checking || token.isEmpty)
                    Button("Verbindung für Tastatur kopieren") {
                        guard let data = try? JSONSerialization.data(withJSONObject: ["type": "MancTalkConnectionV1", "endpoint": endpoint, "token": token]),
                              let config = String(data: data, encoding: .utf8) else { return }
                        UIPasteboard.general.setItems([["public.utf8-plain-text": config]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(90)])
                        connectionStatus = "Kopiert. Tastatur öffnen → 🐝 → Einstellungen → Verbinden. 90 Sekunden gültig."
                    }.disabled(token.isEmpty)
                    Text(connectionStatus).font(.caption)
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
                .tint(.orange)
        }
    }
    @MainActor private func checkConnection() async {
        guard let url = URL(string: endpoint), url.scheme == "https" else { connectionStatus = "Ungültige Serveradresse"; return }
        checking = true
        defer { checking = false }
        do {
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.timeoutInterval = 15
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            req.httpBody = try JSONSerialization.data(withJSONObject: ["text":"Guten Morgen!", "target":"en", "style":"Manchester Slang", "tone":"Natürlich"])
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], let result = obj["translation"] as? String {
                connectionStatus = "Verbunden ✓ – " + result
            } else { connectionStatus = code == 401 ? "Zugangscode prüfen" : "Serverfehler: " + String(code) }
        } catch { connectionStatus = "Verbindung fehlgeschlagen" }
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
    let endpoint: String
    let token: String
    private let store = UserDefaults.standard
    private let shared = UserDefaults(suiteName: "group.com.manctalk.shared")
    @State private var words = UserDefaults.standard.stringArray(forKey: "dictionaryWords") ?? UserDefaults(suiteName: "group.com.manctalk.shared")?.stringArray(forKey: "protectedWords") ?? []
    @State private var entry = ""
    @State private var status = ""
    @State private var syncing = false
    var body: some View {
        List {
            Section("Geschützte Wörter") {
                TextField("Wort oder Name", text: $entry).autocorrectionDisabled().textInputAutocapitalization(.never)
                Button("Hinzufügen") {
                    let word = entry.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !word.isEmpty, word.count <= 80, words.count < 100,
                          !words.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) else { return }
                    words.append(word)
                    entry = ""
                    save()
                    Task { await sync() }
                }.disabled(syncing)
                ForEach(words, id: \.self) { word in Text(word) }
                    .onDelete { offsets in
                        guard !syncing else { return }
                        words.remove(atOffsets: offsets)
                        save()
                        Task { await sync() }
                    }
            }
            Section {
                Text(status).font(.footnote)
                Button("Jetzt synchronisieren") { Task { await sync() } }.disabled(syncing || token.isEmpty)
            } footer: {
                Text("Eigene Wörter werden über deinen MancTalk-Server an die Tastatur übertragen. Samma und borh sind bereits fest geschützt.")
            }
        }.navigationTitle("Wörterbuch").toolbar { EditButton() }
            .task { await sync() }
    }
    private func persist() {
        store.set(words, forKey: "dictionaryWords")
        shared?.set(words, forKey: "protectedWords")
    }
    private func save() {
        persist()
        store.set(true, forKey: "dictionaryDirty")
        status = "Lokal gespeichert – Synchronisierung ausstehend"
    }
    @MainActor private func sync() async {
        guard !syncing else { return }
        guard !token.isEmpty, let base = URL(string: endpoint), base.scheme == "https", base.host != nil else {
            status = "Bitte zuerst die Serververbindung einrichten."
            return
        }
        syncing = true
        status = "Synchronisiere …"
        defer { syncing = false }
        let url = base.deletingLastPathComponent().appendingPathComponent("dictionary")
        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 10
            req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let remote = obj["words"] as? [String], let initialized = obj["initialized"] as? Bool else {
                status = "Synchronisierung fehlgeschlagen – lokale Wörter bleiben erhalten."
                return
            }
            let migrated = store.string(forKey: "dictionarySyncedEndpoint") == endpoint
            let dirty = store.bool(forKey: "dictionaryDirty")
            if !migrated && initialized {
                for word in remote where !words.contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) {
                    if words.count < 100 { words.append(word) }
                }
            }
            if dirty || !initialized || !migrated {
                save()
                req.httpMethod = "PUT"
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.httpBody = try JSONSerialization.data(withJSONObject: ["words": words])
                let (_, putResponse) = try await URLSession.shared.data(for: req)
                guard (putResponse as? HTTPURLResponse)?.statusCode == 200 else {
                    status = "Lokal gespeichert – Server-Synchronisierung ausstehend."
                    return
                }
            } else {
                words = remote
                persist()
            }
            store.set(false, forKey: "dictionaryDirty")
            store.set(endpoint, forKey: "dictionarySyncedEndpoint")
            status = "Synchronisiert ✓"
        } catch {
            status = "Synchronisierung ausstehend – lokale Wörter bleiben erhalten."
        }
    }
}
