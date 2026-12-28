import Foundation

enum TypingPage {
    case letters, numbers, symbols
    var switched: Self { self == .letters ? .numbers : .letters }

    var characters: [String] {
        switch self {
        case .letters: return []
        case .numbers:
            return ["1","2","3","4","5","6","7","8","9","0","+",
                    "-","×","÷","=","%","€","$","£","¥","°","#",
                    ".",",",":","/","(",")","*"]
        case .symbols:
            return [".",",","!","?",":",";","'","\"","„","“","”",
                    "@","#","&","_","-","/","\\","(",")","[","]",
                    "{","}","<",">","|","~","…"]
        }
    }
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
