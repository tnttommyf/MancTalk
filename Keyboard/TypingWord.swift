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

    static func bestCorrection(_ original: String, _ guesses: [String]) -> String? {
        let options = guesses.prefix(5).filter { candidate in
            candidate != original && candidate.count > 1 && candidate.allSatisfy { $0.isLetter }
        }
        // Prefer a close spelling to an unrelated first result.
        if let match = options.first(where: { isCloseCorrection(original, $0) }) { return match }
        if let first = guesses.first, options.contains(first), neighboringTypos(original, first) {
            return first
        }
        guard original.count >= 6, let first = guesses.first, options.contains(first),
              first.prefix(2).lowercased() == original.prefix(2).lowercased(),
              first.suffix(1).lowercased() == original.suffix(1).lowercased(),
              distance(original, first) <= 2 else { return nil }
        return first
    }

    private static let rows = ["qwertzuiopü", "asdfghjklöä", "yxcvbnm"].map { Array($0) }
    static func neighboringTypos(_ original: String, _ candidate: String) -> Bool {
        let a = original.lowercased(), b = candidate.lowercased()
        guard a.count >= 5, a.count == b.count, a.first == b.first, a.last == b.last else { return false }
        let differences = zip(a, b).filter { $0.0 != $0.1 }
        return differences.count == 2 && differences.allSatisfy { left, right in
            rows.contains { row in
                guard let x = row.firstIndex(of: left), let y = row.firstIndex(of: right) else { return false }
                return abs(x - y) == 1
            }
        }
    }

    private static func distance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs.lowercased()), b = Array(rhs.lowercased())
        var previous = Array(0...b.count)
        for i in a.indices {
            var row = [i + 1]
            for j in b.indices {
                row.append(min(row[j] + 1, previous[j + 1] + 1, previous[j] + (a[i] == b[j] ? 0 : 1)))
            }
            previous = row
        }
        return previous[b.count]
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
