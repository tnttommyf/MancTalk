@main
struct TypingWordTests {
    static func main() {
        precondition(TypingWord.last(in: "Hallo\nGrüße") == "Grüße")
        precondition(TypingWord.last(in: "Eins\tzwei") == "zwei")
        precondition(TypingWord.last(in: "Hallo ") == nil)
        precondition(TypingWord.last(in: "name@example.com") == nil)
        precondition(TypingWord.last(in: "Hallo!") == nil)
        precondition(TypingWord.last(in: String(repeating: "a", count: 41)) == nil)
        precondition(TypingWord.isCloseCorrection("Hlalo", "Hallo"))
        precondition(TypingWord.isCloseCorrection("Hllo", "Hallo"))
        precondition(!TypingWord.isCloseCorrection("Haus", "Mausi"))
    }
}
