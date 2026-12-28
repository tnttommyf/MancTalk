import Foundation

enum InputWord {
    static func nextWords(_ text: String) -> [String] {
        let start = ["Ich", "Hallo", "Ja"]
        guard let last = text.last else { return start }
        guard last.isWhitespace else { return [] }
        if last.isNewline { return start }
        let previous = text.split(whereSeparator: { $0.isWhitespace }).last ?? ""
        if previous.isEmpty || previous.last.map({ ".!?".contains($0) }) == true { return start }
        switch previous.lowercased() {
        case "ich": return ["bin", "habe", "kann"]
        case "du": return ["bist", "hast", "kannst"]
        case "wir": return ["sind", "haben", "können"]
        case "wie": return ["geht", "ist", "war"]
        case "guten": return ["Morgen", "Tag", "Abend"]
        case "hallo": return ["du", "mein", "zusammen"]
        default: return ["und", "ich", "das"]
        }
    }

    static func suffix(_ text: String) -> String? {
        let word = String(text.reversed().prefix { $0.isLetter }.reversed())
        return word.isEmpty ? nil : word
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
