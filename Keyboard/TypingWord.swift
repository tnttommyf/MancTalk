import Foundation

enum TypingWord {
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
