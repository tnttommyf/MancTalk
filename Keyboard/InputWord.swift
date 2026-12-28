import Foundation

enum InputWord {
    static func suffix(_ text: String) -> String? {
        let word = String(text.reversed().prefix { $0.isLetter }.reversed())
        return word.isEmpty ? nil : word
    }

    // Staggered German QWERTZ rows: nearby keys are more plausible than distant keys.
    private static let positions: [Character: (Double, Double)] = {
        var result: [Character: (Double, Double)] = [:]
        for (row, letters) in ["qwertzuiopü", "asdfghjklöä", "yxcvbnm"].enumerated() {
            let offset = [0.0, 0.25, 0.85][row]
            for (column, letter) in letters.enumerated() {
                result[letter] = (Double(column) + offset, Double(row))
            }
        }
        return result
    }()

    static func distance(_ original: String, _ candidate: String) -> Double {
        let a = Array(original.lowercased()), b = Array(candidate.lowercased())
        var previous = Array(0...b.count).map(Double.init)
        var twoBack = previous
        for i in 1..<(a.count + 1) {
            var current = [Double(i)] + Array(repeating: 0.0, count: b.count)
            for j in 1..<(b.count + 1) {
                let x = a[i-1], y = b[j-1]
                var substitution = x == y ? 0.0 : 1.0
                if x != y, let p = positions[x], let q = positions[y],
                   hypot(p.0-q.0, p.1-q.1) <= 1.55 {
                    substitution = 0.45
                }
                current[j] = min(previous[j]+1, current[j-1]+1, previous[j-1]+substitution)
                if i > 1, j > 1, a[i-1] == b[j-2], a[i-2] == b[j-1] {
                    current[j] = min(current[j], twoBack[j-2]+0.65)
                }
            }
            twoBack = previous
            previous = current
        }
        return previous[b.count]
    }

    static func isCloseCorrection(_ original: String, _ candidate: String) -> Bool {
        let n = original.count
        guard n >= 3, candidate.count >= 3, abs(n - candidate.count) <= 2 else { return false }
        let limit: Double = n <= 4 ? 1.05 : n <= 6 ? 1.95 : n <= 9 ? 3.05 : 3.25
        return distance(original, candidate) <= limit
    }

    // A compact offline supplement to the system spelling dictionary for common chat words.
    static let commonGerman = """
    aber alle alles also andere anders antwort antworten arbeiten auch auf aus aussehen
    bald besser bin bist bitte bleiben bringen brauchen dabei dafür dagegen dann danke
    dass deine dem denn der dich diese dieser doch dort drauf drücken durch
    einfach eigentlich einmal endlich euch etwas fahren falsch fertig finden fragen
    funktioniert ganz gar geben geht genau gerne gerade gestern gleich groß gut haben
    hallo hast heute hier hilft hinter hoffe ich immer irgendwie jetzt jeder jemand
    kann kannst kein kleine kommt komisch können korrekt klappt langsam lassen
    leider leicht lesen letzte lieber liegt läuft machen manchmal meine mehr
    morgen muss musst natürlich nicht nichts noch nochmal normal nur oder ohne
    okay perfekt plötzlich richtig sagen sagt schauen schon schreiben schreibe schreibt
    geschrieben schnell schneller schön sehen seid sein seit selber sehr sicher
    sind soll sollte sonst später sprechen stehen stimmt tastatur text tippen
    trotzdem über übersetzen und uns unser unten viele vielleicht vorher
    warum warten was weg weil weiter welche wenn wer werden wieder wirklich
    wissen wollen wort würde zusammen zurück zwischen
    """.split(whereSeparator: { $0.isWhitespace }).map(String.init)

    static func bestCorrection(_ original: String, guesses: [String], german: Bool) -> String? {
        var seen = Set<String>()
        var ranked: [(word: String, score: Double)] = []
        let word = original.lowercased()
        let candidates = guesses.prefix(24).map { ($0, 0.0) } +
            (german ? commonGerman.map { ($0, 0.18) } : [])
        for (index, item) in candidates.enumerated() {
            let (candidate, penalty) = item
            let normalized = candidate.lowercased()
            guard normalized != word, seen.insert(normalized).inserted,
                  candidate.allSatisfy({ $0.isLetter }),
                  isCloseCorrection(original, candidate) else { continue }
            let score = distance(original, candidate) + penalty + (penalty == 0 ? Double(min(index, 12)) * 0.025 : 0)
            ranked.append((candidate, score))
        }
        ranked.sort { $0.score < $1.score }
        guard let best = ranked.first else { return nil }
        // Do not guess wildly between similarly plausible short words.
        if ranked.count > 1, ranked[1].score - best.score < (best.score > 1.6 ? 0.35 : original.count <= 4 ? 0.15 : 0.0) { return nil }
        if original == original.uppercased() { return best.word.uppercased() }
        if original.first?.isUppercase == true {
            return best.word.prefix(1).uppercased() + String(best.word.dropFirst())
        }
        return best.word
    }
}
