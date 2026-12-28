@main
struct TypingWordTests {
    static func main() {
        for word in ["Samma", "samma", "SAMMA", "borh", "Borh", "MancTalk", "Jürgen", "Lisa"] {
            precondition(TypingWord.isProtected(word, custom: []))
        }
        precondition(TypingWord.isProtected("TOMMY", custom: ["Tommy"]))
        precondition(TypingWord.isProtected("Müller", custom: ["Frau Müller"]))
        precondition(!TypingWord.isProtected("nocjt", custom: ["nicht"]))
        precondition(!TypingWord.isProtected("Sam", custom: []))
        precondition(TypingPage.letters.switched == .numbers)
        precondition(TypingPage.numbers.switched == .letters)
        precondition(TypingPage.symbols.switched == .letters)
        for page in [TypingPage.numbers, .symbols] {
            precondition(page.characters.count == 29)
        }
        precondition(TypingPage.numbers.characters.prefix(10).joined() == "1234567890")
        precondition(TypingWord.isBoundary(" ") && TypingWord.isBoundary("!"))
        precondition(!TypingWord.isBoundary("@"))
        precondition(TypingWord.bestCorrection("nocjt", ["nicht"]) == "nicht")
        precondition(!TypingWord.neighboringTypos("naxht", "nicht"))
        precondition(TypingWord.bestCorrection("nciht", ["Norden", "nicht"]) == "nicht")
        precondition(TypingWord.bestCorrection("nciht", ["nicht"]) == "nicht")
        precondition(TypingWord.bestCorrection("schnebll", ["schnell"]) == "schnell")
        precondition(TypingWord.bestCorrection("schrebn", ["schreiben"]) == "schreiben")
        precondition(TypingWord.bestCorrection("abc", ["Haus"]) == nil)
        precondition(TypingWord.bestCorrection("kit", ["mit dir"]) == nil)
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
