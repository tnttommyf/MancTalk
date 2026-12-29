import Foundation

enum TypingPage {
    case letters, numbers, symbols
    var switched: Self { self == .letters ? .numbers : .letters }

    // Keep the 11/11/7 letter slots, collapsing unused keys on the 10/10/5 pages.
    var characters: [String] {
        let punctuation = [".", ",", "?", "!", "'", "", ""]
        switch self {
        case .letters: return []
        case .numbers:
            return ["1","2","3","4","5","6","7","8","9","0","",
                    "-","/",":",";","(",")","€","&","@","\"",""] + punctuation
        case .symbols:
            return ["[","]","{","}","#","%","^","*","+","=","",
                    "_","\\","|","~","<",">","$","£","¥","•",""] + punctuation
        }
    }

    static let alternatives: [String: [String]] = [
        "0": ["°"], "1": ["¹", "½", "⅓", "¼"], "2": ["²", "⅔"], "3": ["³", "¾"],
        "-": ["–", "—", "•"], "/": ["\\", "÷"], "*": ["×", "·"], "=": ["≠", "≈"],
        "€": ["$", "£", "¥", "₩", "₹"], "$": ["€", "£", "¥", "₩", "₹"],
        ".": ["…"], "?": ["¿"], "!": ["¡"], "%": ["‰"], "&": ["§"],
        "\"": ["„", "“", "”", "«", "»"], "'": ["‘", "’", "‚", "`"], "<": ["≤"], ">": ["≥"]
    ]
}

enum TypingWord {
    static let colloquial = ["Samma", "borh"]
    // Explicit spellings only. Pairs like Masse/Maße and Busse/Buße need context.
    private static let germanSpellings: [String: String] = {
        let words = """
        weiß weißt weißer weiße weißes weißen weißem Weißwein Weißbrot
        heiß heißt heiße heißen heißer heißes heißem heißesten
        groß großartig große großer großes großen großem größer größere größeren größter größte Größe Größen Großeltern
        Straße Straßen Straßenbahn Fußball Fuß Füße Füßen barfuß draußen außen außer außerdem äußerst
        Spaß Späße süß süße süßer süßen süßes süßem fleißig fleißige fleißiger fleißigen
        Gruß grüße grüßen grüßt begrüßen begrüßt begrüße
        schließlich schließen schließt schließe abschließen anschließend ausschließlich regelmäßig gemäß
        genießen genießt genieße fließen fließt schießen schießt schieße
        scheiße scheiß scheißegal beißen beißt reißen reißt stoßen stößt stoße dreißig dreißigste
        """
        var result = [String: String]()
        for token in words.split(whereSeparator: { $0.isWhitespace }) {
            let word = String(token)
            result[word.lowercased().replacingOccurrences(of: "ß", with: "ss")] = word
        }
        return result
    }()

    static func germanSpelling(_ original: String) -> String? {
        let lower = original.lowercased()
        guard let spelling = germanSpellings[lower],
              original == lower || original == original.capitalized else { return nil }
        return original.first?.isUppercase == true ? spelling.capitalized : spelling
    }

    private static let protectedWords = ["Movie","Muvy","Navy","Ruxy","Ruxxy","Cherry","Nicegram","MancTalk","Jürgen","Pocketwanker","Lisa","Mr","Mrs","Mrs Boobs"] + colloquial

    static func isProtected(_ word: String, custom: [String]) -> Bool {
        let matches: (String) -> Bool = { $0.caseInsensitiveCompare(word) == .orderedSame }
        return protectedWords.contains(where: matches) || custom.contains { entry in
            entry.split(whereSeparator: { $0.isWhitespace }).contains { matches(String($0)) }
        }
    }

    static func isBoundary(_ value: String) -> Bool {
        [" ", "\n", ",", "!", "?", ":", ";", "."].contains(value)
    }

    // A standalone initial consonant cluster is not a word to spell-correct.
    static func isFragment(_ text: String) -> Bool {
        text.lowercased() == "sch"
    }

    // Consider just one accidental space, never a line break or punctuation.
    static func joinedWord(in text: String, custom: [String], learned: [String: Int]) -> (source: String, result: String)? {
        let tail = String(text.suffix(96))
        guard let last = last(in: tail), last.count >= 3, last == last.lowercased(),
              !isProtected(last, custom: custom) else { return nil }
        let preceding = tail.dropLast(last.count)
        guard preceding.last == " ", let first = self.last(in: String(preceding.dropLast())),
              first.count >= 2, !isProtected(first, custom: custom),
              first == first.lowercased() || first == first.capitalized else { return nil }
        let source = first + " " + last
        let prefix = first.lowercased()
        if !isFragment(first) && (learned[last.lowercased()] ?? 0) >= 2 { return nil }
        let combined = prefix + last
        let frequent = ["einfach", "eigentlich", "vielleicht", "schreiben", "schnell", "wieder",
                        "machen", "wirklich", "zusammen", "genau", "gerade", "morgen", "heute"]
        let valid = frequent.filter { candidate in
            guard candidate.count >= 6, candidate.hasPrefix(prefix),
                  candidate.allSatisfy({ $0.isLetter }), candidate.last == last.last else { return false }
            if combined == candidate || isCloseCorrection(combined, candidate) { return true }
            // A short burst of stray keys at the split, plus one missed inner letter.
            let ending = String(candidate.dropFirst(prefix.count))
            guard ending.count >= 4, last.count == ending.count + 1,
                  let start = ending.first, !last.hasPrefix(String(start)) else { return false }
            let trimmed = String(last.dropFirst(2))
            return trimmed.first == start && isCloseCorrection(trimmed, ending)
        }
        let results = Set(valid)
        guard results.count == 1, let match = results.first else { return nil }
        return (source, first.first?.isUppercase == true ? match.capitalized : match)
    }

    // The third row is inset by two letter widths on the German keyboard.
    private static let positions: [Character: (Int, Int)] = {
        var result: [Character: (Int, Int)] = [:]
        for (row, letters) in ["qwertzuiopü", "asdfghjklöä", "yxcvbnm"].enumerated() {
            for (column, letter) in letters.enumerated() {
                result[letter] = (column + (row == 2 ? 2 : 0), row)
            }
        }
        return result
    }()

    private static let frequent = """
    nicht jetzt schon noch nochmal doch heute morgen gestern immer wieder machen wirklich einfach
    eigentlich vielleicht auch aber wenn dann kann kannst soll muss willst möchte bitte danke
    hallo liebe schön gerne zusammen alles deine meine haben können kommen bleiben später gerade
    schreiben geschrieben schreibst schnell schneller langsam funktioniert klappt wechseln auswählen
    Finger scrollen Tastatur Übersetzung Autokorrektur Korrektur Buchstaben Wörter Nachricht
    verbessern genau natürlich richtig falsch zurück drücken löschen sehen sieht geht
    gucken schauen testen gehen fahren spielen treffen reden warten essen holen nehmen
    hören finden wissen verstehen lesen suchen sagen geben denken arbeiten helfen laden
    reparieren korrigieren ausprobieren installieren herunterladen funktioniert überprüfen verbessern
    schöner schöne schönen kleine kleiner kleinen große größere Fehler Problem Probleme
    stehen steht gehst kommst machst bist fährst willst spielst siehst weißt meinst machst schreibst sagst hast gehts scheint andere leider Daten Wörterbuch
    """
    private static let vocabulary = Dictionary(grouping: Set(frequent.split(whereSeparator: { $0.isWhitespace }).map(String.init)),
                                               by: { $0.lowercased().first! })

    private static func nearby(_ a: Character, _ b: Character) -> Bool {
        guard let x = positions[a], let y = positions[b] else { return false }
        return abs(x.0 - y.0) <= 1 && abs(x.1 - y.1) <= 1
    }

    // A neighbouring initial on a finite verb is more likely after its subject
    // than after an article. Do not use this override for arbitrary nouns.
    private static let verbForms = [
        "ich": ["muss", "will", "darf", "soll", "möchte", "werde"],
        "du": ["musst", "willst", "darfst", "sollst", "möchtest", "wirst"],
        "er": ["muss", "will", "darf", "soll", "möchte", "wird"],
        "sie": ["muss", "will", "darf", "soll", "möchte", "wird", "müssen", "wollen", "sollen"],
        "es": ["muss", "will", "darf", "soll", "wird"],
        "man": ["muss", "darf", "soll", "möchte", "wird"],
        "wir": ["müssen", "wollen", "dürfen", "sollen", "möchten", "werden"],
        "ihr": ["müsst", "wollt", "dürft", "sollt", "möchtet", "werdet"]
    ]

    static func contextCorrection(_ word: String, in text: String) -> String? {
        let lower = word.lowercased()
        guard (3...8).contains(word.count), word == lower || word == word.capitalized,
              let initial = lower.first, let end = lower.last else { return nil }
        let prefix = text.suffix(64).dropLast(word.count)
        let previous = prefix.last == " " ? last(in: String(prefix.dropLast()))?.lowercased() : nil
        if let previous, let verbs = verbForms[previous], !verbs.contains(lower),
           let verb = verbs.first(where: { $0.dropFirst() == lower.dropFirst() && nearby(initial, $0.first!) && initial != $0.first }) {
            return verb
        }
        // Short function words can pass the second-language dictionary.
        // Match both anchors and allow only an adjacent vowel or a repeated final tap.
        guard lower != "mut", lower.count == 3 || (lower.count == 4 && lower.dropLast().last == end),
              "aeiou".contains(lower.dropFirst().first!) else { return nil }
        let matches = ["mit", "mir", "wir", "dir", "für", "nur", "vom", "zum", "zur"].filter {
            $0.first == initial && $0.last == end &&
            nearby(lower.dropFirst().first!, $0.dropFirst().first!) && $0 != lower
        }
        guard matches.count == 1, let match = matches.first else { return nil }
        return previous == nil && word.first?.isUppercase == true ? match.capitalized : match
    }

    // Index omissions once. Only unambiguous forms of common replies qualify.
    private static let missingVowels: [String: Set<String>] = {
        var index = [String: Set<String>]()
        for word in ["nein", "danke", "bitte", "hallo", "gerne", "super", "genau", "wirklich", "schon", "heute"] {
            var letters = Array(word)
            for i in 1..<(letters.count - 1) where "aeiou".contains(letters[i]) {
                let dropped = letters.remove(at: i)
                index[String(letters), default: []].insert(word)
                letters.insert(dropped, at: i)
            }
        }
        return index
    }()

    // Evaluate high-confidence local matches before bilingual dictionary vetoes.
    static func localCorrection(_ word: String, in text: String) -> String? {
        let lower = word.lowercased()
        guard (3...16).contains(word.count), word == lower || word == word.capitalized,
              let first = lower.first else { return nil }
        let prefix = text.suffix(64).dropLast(word.count)
        let previous = prefix.last == " " ? last(in: String(prefix.dropLast()))?.lowercased() : nil
        func styled(_ result: String) -> String {
            word.first?.isUppercase == true ? result.capitalized : result
        }
        if previous == "ich", ["nin", "vin"].contains(lower) {
            return "bin"
        }
        if let options = missingVowels[lower], options.count == 1, let match = options.first {
            return styled(match)
        }
        // A verb followed by an adverb, e.g. "geht auch". Keep imperatives
        // intact outside that context, even when the first keys are adjacent.
        if let previous, ["geht", "klappt", "funktioniert", "ist", "war", "gehts", "sind", "wird", "kann", "könnte", "macht"].contains(previous) {
            let adverbs = ["auch", "schon", "immer"]
            if !adverbs.contains(lower), let match = adverbs.first(where: {
                $0.dropFirst() == lower.dropFirst() && nearby(first, $0.first!)
            }) { return styled(match) }
        }
        return nil
    }

    // Only rank these broader matches after the primary spell checker has
    // rejected the original, including its capitalized German noun form.
    static func burstCorrection(_ word: String) -> String? {
        let lower = word.lowercased()
        let input = Array(lower)
        guard (4...16).contains(input.count), word == lower || word == word.capitalized,
              let first = lower.first, let candidates = vocabulary[first] else { return nil }
        var result: String?
        for candidate in candidates {
            let key = candidate.lowercased()
            if key == lower { return nil }
            guard key.count >= 4, key.prefix(2) == lower.prefix(2) else { continue }
            let letters = Array(key)
            func aligned(_ taps: [Character]) -> Bool {
                var differences = 0
                for i in letters.indices where letters[i] != taps[i] {
                    differences += 1
                    if differences > 2 || !nearby(letters[i], taps[i]) { return false }
                }
                return true
            }
            if input.count == letters.count {
                guard input.last == letters.last, aligned(input) else { continue }
            } else if input.count == letters.count + 1, letters.count >= 5 {
                // In a rapid burst, allow one extra tap plus neighbouring keys.
                // Require a repeated tap and keep the first two letters fixed.
                guard zip(input, input.dropFirst()).contains(where: { $0 == $1 }),
                      input.indices.dropFirst(2).contains(where: { index in
                          var shorter = input
                          shorter.remove(at: index)
                          return aligned(shorter)
                      }) else { continue }
            } else { continue }
            guard result == nil else { return nil }
            result = candidate
        }
        return result.map { word.first?.isUppercase == true ? $0.capitalized : $0 }
    }

    // Weighted edit distance: an adjacent tap or swapped pair costs less than a missing key.
    static func typingCost(_ a: [Character], _ b: [Character]) -> Int {
        var previous = (0...b.count).map { $0 * 10 }
        var older = previous
        for i in a.indices {
            var row = [(i + 1) * 10]
            for j in b.indices {
                let substitution = a[i] == b[j] ? 0 : (nearby(a[i], b[j]) ? 4 : 13)
                // Repeated taps and missing halves of double letters are common.
                let extra = i > 0 && a[i] == a[i - 1] ? 5 : 10
                let missing = j > 0 && b[j] == b[j - 1] ? 6 : 10
                var cost = min(row[j] + missing, previous[j + 1] + extra, previous[j] + substitution)
                if i > 0, j > 0, a[i] == b[j - 1], a[i - 1] == b[j] {
                    cost = min(cost, older[j - 1] + 5)
                }
                row.append(cost)
            }
            older = previous
            previous = row
        }
        return previous[b.count]
    }

    // The string passed to UITextChecker must use the same UTF-16 offsets
    // as its word range, including after emoji or a decomposed umlaut.
    static func spellingContext(_ text: String, word: String) -> (String, NSRange) {
        let context = String(text.suffix(96))
        return (context, NSRange(context.index(context.endIndex, offsetBy: -word.count)..., in: context))
    }

    static func precedingWord(in text: String, word: String) -> String? {
        let prefix = text.suffix(80).dropLast(word.count)
        guard prefix.last == " " else { return nil }
        let preceding = prefix.dropLast()
        let token = String(preceding.reversed().prefix(32).prefix { !$0.isWhitespace }.reversed())
        return token.isEmpty ? nil : token.lowercased().replacingOccurrences(of: "'", with: "’")
    }

    private static let intactWords = Set(frequent.lowercased().split(whereSeparator: { $0.isWhitespace }).map(String.init))
        .union(["der", "die", "das", "wie", "wer", "was", "wir", "mir", "dir", "den", "dem", "mit", "ist", "ich", "und", "ein", "tag"])

    // Possible continuations, not a table of misspellings. Compare the
    // actual key sequence and abstain when two readings score alike.
    private static let continuations: [String: [String]] = [
        "was": ["steht", "geht", "machst", "hast", "willst", "kann", "soll"],
        "wo": ["gehst", "bist", "kommst", "fährst", "steht", "ist", "sind"],
        "wohin": ["gehst", "fährst", "willst", "geht"],
        "wann": ["gehst", "kommst", "fährst", "geht", "ist"],
        "wie": ["gehts", "geht", "hast", "bist", "machst", "lange", "viel", "genau"],
        "gehts": ["dir", "euch", "ihnen", "heute", "weiter"],
        "geht’s": ["dir", "euch", "ihnen", "heute", "weiter"],
        "es": ["dir", "euch", "ist", "war", "geht", "klappt"],
        "bei": ["dir", "mir", "uns", "euch"], "mit": ["dir", "mir", "uns", "euch"],
        "sollst": ["doch", "nicht", "auch", "noch"], "kannst": ["doch", "auch", "noch"],
        "ein": ["Test", "Tag", "Fehler", "Problem", "guter", "schöner", "kleiner"],
        "guter": ["Tag", "Test", "Freund", "Mann"],
        "schöner": ["Tag", "Abend", "Morgen", "Urlaub"],
        "guten": ["Tag", "Abend", "Morgen", "Appetit"],
        "paar": ["kleine", "kleinen", "Minuten", "Tage", "Fragen", "Fehler"],
        "kleine": ["Fehler", "Probleme", "Sachen", "Kinder"],
        "jetzt": ["reparieren", "korrigieren", "testen", "machen", "schreiben", "installieren"]
    ]

    static func contextualMatch(_ word: String, after previous: String?) -> String? {
        let lower = word.lowercased()
        guard !intactWords.contains(lower), (2...20).contains(word.count), word == lower || word == word.capitalized else { return nil }
        if lower.count == 2 {
            guard let previous, word == lower else { return nil }
            if previous.hasSuffix("st"), lower.first == "d", let last = lower.last,
               last != "u", nearby(last, "u") { return "du" }
            if ["ist", "war", "wird"].contains(previous), "ein".hasPrefix(lower) { return "ein" }
            if ["gehts", "geht’s", "es", "bei", "mit"].contains(previous), "dir".hasPrefix(lower) { return "dir" }
            return nil
        }
        let options: [String]
        if let previous {
            guard let group = continuations[previous] else { return nil }
            options = group
        } else {
            guard word.first?.isUppercase == true else { return nil }
            options = ["wie", "was", "wer", "wann", "warum", "wohin", "schöner", "schönen", "guten", "hallo"]
        }
        let taps = Array(lower)
        let noVowel = !lower.contains(where: { "aeiouäöü".contains($0) })
        var best = Int.max, second = Int.max
        var winner: String?
        for candidate in options {
            let key = candidate.lowercased()
            if key == lower { return nil }
            guard abs(key.count - taps.count) <= 1 else { continue }
            let letters = Array(key)
            let cost = typingCost(taps, letters)
            let limit: Int
            if taps.count >= 10 && taps.first == letters.first && taps.last == letters.last {
                limit = min(32, taps.count * 3)
            } else if noVowel && letters.count == taps.count + 1 {
                // A missing vowel plus a short run of adjacent keys.
                limit = 10 + (taps.count == 3 ? 4 : 12)
            } else if taps.count == letters.count {
                limit = previous == nil ? 4 : (taps.count < 5 ? 8 : 12)
            } else { continue }
            guard cost <= limit else { continue }
            // Preserve a matching consonant sequence when a vowel is missing.
            let score = noVowel && letters.count == taps.count + 1 && cost <= 14 ? cost - 10 : cost
            if score < best {
                second = best
                best = score
                winner = candidate
            } else { second = min(second, score) }
        }
        guard let winner, second - best >= 3 else { return nil }
        return word.first?.isUppercase == true ? winner.capitalized : winner
    }

    static func accidentalSpace(before: String, elapsed: TimeInterval) -> Bool {
        guard elapsed >= 0, elapsed < 0.18, before.last == " " else { return false }
        return before.dropLast().last?.isLetter == true
    }

    // Complete two-letter fragments only when verb agreement disambiguates
    // a personal pronoun. Never expand ordinary short words or initials.
    static func shortCompletion(_ word: String, after previous: String?,
                                suggestions: @autoclosure () -> [String]) -> String? {
        guard word.count == 2, word == word.lowercased(), let previous else { return nil }
        let pronouns: [String]
        if previous.hasSuffix("en") || ["sind", "tun"].contains(previous) {
            pronouns = ["wir", "sie"]
        } else if previous.hasSuffix("t") && !previous.hasSuffix("st") {
            pronouns = ["ihr", "sie"]
        } else if previous.hasSuffix("e") {
            pronouns = ["ich"]
        } else { return nil }
        guard let match = pronouns.first(where: { $0.hasPrefix(word) }) else { return nil }
        // Only ask iOS for completions on a plausible, incomplete pronoun.
        let results = suggestions()
        guard results.contains(match) || (previous.hasSuffix("en") && match == "wir") else { return nil }
        return match
    }

    // Look for a sequence of neighbouring taps rather than accepting an
    // arbitrary edit at the start or end of a word.
    private static func nearbyRun(_ input: [Character], _ letters: [Character]) -> Bool {
        guard input.count >= 5, input.count == letters.count,
              input.prefix(2) == letters.prefix(2) else { return false }
        let changes = input.indices.filter { input[$0] != letters[$0] }
        return changes.count <= 3 && changes.allSatisfy { nearby(input[$0], letters[$0]) }
    }

    static func bestCorrection(_ original: String, _ guesses: [String], german: Bool = false, lexicon: Set<String> = [], previous: String? = nil) -> String? {
        let lower = original.lowercased()
        let input = Array(lower)
        guard (3...40).contains(input.count), let initial = input.first,
              input.allSatisfy({ $0.isLetter }) else { return nil }
        guard original == lower || original == original.capitalized else { return nil }
        if german, intactWords.contains(lower) { return nil }
        // The system dictionary supplies inflected forms and compounds as well.
        if german, lower.contains("ss") {
            let sharp = guesses.filter { $0.contains("ß") && $0.lowercased().replacingOccurrences(of: "ß", with: "ss") == lower }
            if let match = sharp.first { return original.first?.isUppercase == true ? match.capitalized : match }
        }
        let systemOptions = Array(guesses.prefix(12))
        var options = systemOptions
        if german {
            options += vocabulary[initial] ?? []
            // A slipped initial never reaches the original first-letter bucket.
            if input.count >= 5 {
                for (letter, group) in vocabulary where letter != initial && nearby(letter, initial) {
                    options += group.filter { $0.lowercased().dropFirst() == lower.dropFirst() }
                }
            }
            if input.count == 3 { options += ["wie", "die", "der", "das", "den", "und", "ich", "mit"] }
        }
        var seen = Set<String>()
        var winner: String?
        var best = Int.max, second = Int.max
        for candidate in options {
            let key = candidate.lowercased()
            guard seen.insert(key).inserted, key != lower, candidate.allSatisfy({ $0.isLetter }),
                  key.count >= 2, abs(input.count - key.count) <= (input.count >= 10 ? 3 : 2) else { continue }
            let letters = Array(key)
            let cost = typingCost(input, letters)
            let system = systemOptions.contains(candidate)
            let run = german && cost <= 12 && nearbyRun(input, letters)
            let limit: Int
            switch input.count {
            case 3: limit = system ? 10 : 8
            case 4...5: limit = 10
            case 6...7: limit = 20
            case 8...10: limit = 20
            default: limit = 37
            }
            guard cost <= limit || run else { continue }
            let droppedEnd = input.count >= 10 && letters.dropLast().last == input.last
            if cost > 14 && (key.first != initial || (key.last != input.last && !droppedEnd)) { continue }
            if cost >= 20 && input.count < 8 && key.prefix(2) != lower.prefix(2) { continue }
            let repeatedEnd = input.count >= 5 && input.last == input.dropLast().last &&
                key.prefix(2) == lower.prefix(2) && cost <= 10
            if !system && input.count > 3 && key.last != input.last && !droppedEnd && !repeatedEnd && !run && cost > 5 { continue }
            // Only boost words independently proposed by the checker or vocabulary.
            // Never enumerate or insert contacts and text shortcuts as guesses.
            var score = cost
            if system && lexicon.contains(key) { score -= 3 }
            if german, previous == "du", key.hasSuffix("st") { score -= 3 }
            if german, let previous, ["wir", "sie"].contains(previous), key.hasSuffix("en") { score -= 3 }
            if score < best {
                second = best
                best = score
                winner = candidate
            } else { second = min(second, score) }
        }
        guard let winner, second - best >= 3 else { return nil }
        return original.first?.isUppercase == true ? winner.capitalized : winner
    }

    static func last(in text: String) -> String? {
        let reversed = text.reversed().prefix(41).prefix { !$0.isWhitespace }
        guard !reversed.isEmpty, reversed.count <= 40, reversed.allSatisfy({ $0.isLetter }) else { return nil }
        return String(reversed.reversed())
    }
    static func isCloseCorrection(_ original: String, _ candidate: String) -> Bool {
        let a = Array(original.lowercased()), b = Array(candidate.lowercased())
        guard abs(a.count - b.count) <= 1 else { return false }
        if a.count == b.count {
            let mismatch = a.indices.filter { a[$0] != b[$0] }
            if mismatch.count <= 1 { return true }
            return mismatch.count == 2 && mismatch[1] == mismatch[0] + 1 &&
                a[mismatch[0]] == b[mismatch[1]] && a[mismatch[1]] == b[mismatch[0]]
        }
        let short = a.count < b.count ? a : b
        let long = a.count < b.count ? b : a
        for index in long.indices {
            var copy = long
            copy.remove(at: index)
            if copy == short { return true }
        }
        return false
    }
}

// One correction, scoped to the current document and cleared on the next word.
// Only retain a short left anchor, never the whole draft.
struct CorrectionRevision {
    private var anchor = ""
    private var expected = ""
    private var editing = false
    private(set) var active = false

    mutating func record(beforeWord: String, corrected: String) {
        anchor = String(beforeWord.suffix(16))
        expected = corrected
        active = true
        editing = false
    }

    private func matches(_ before: String) -> Bool {
        anchor.isEmpty ? before == expected : before.hasSuffix(anchor + expected)
    }

    mutating func inserted(_ value: String) {
        guard active else { return }
        guard expected.count + value.count <= 64,
              value.allSatisfy({ $0.isLetter }) || TypingWord.isBoundary(value) else {
            self = Self()
            return
        }
        expected += value
    }

    mutating func willDelete(before: String) {
        guard active else { return }
        guard !expected.isEmpty, matches(before) else {
            self = Self()
            return
        }
        expected.removeLast()
        // Once the trailing separator is gone the user is revising this word.
        if expected.allSatisfy({ $0.isLetter }) { editing = true }
    }

    mutating func skipCorrection(before: String) -> Bool {
        guard active else { return false }
        guard matches(before) else { self = Self(); return false }
        if !editing && expected.last?.isLetter == false { return false }
        let skip = editing
        self = Self()
        return skip
    }
}
