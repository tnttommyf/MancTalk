import SwiftUI
@main struct MancTalkApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Form {
                    Section("MancTalk") {
                        Text("Deutsch ↔ Englisch")
                        Text("Aktiviere MancTalk unter Einstellungen → Allgemein → Tastatur → Tastaturen.")
                        Text("Für Online-Übersetzung ist voller Zugriff erforderlich.")
                    }
                    Section("Sprache zu Text") {
                        Text("Diktat-Prototyp folgt. iOS-Tastaturerweiterungen haben keinen direkten Mikrofonzugriff.")
                    }
                }.navigationTitle("🐝 MancTalk")
            }
        }
    }
}