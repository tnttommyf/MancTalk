@main
struct InputWordTests {
    static func main() {
        precondition(InputWord.suffix("Hi\nGrüße") == "Grüße")
        precondition(InputWord.suffix("Hallo ") == nil)
        precondition(InputWord.suffix("Hallo!") == nil)
        precondition(InputWord.suffix("") == nil)
        precondition(InputWord.isCloseCorrection("Hlalo", "Hallo"))
        precondition(InputWord.isCloseCorrection("Hllo", "Hallo"))
        precondition(!InputWord.isCloseCorrection("Haus", "Mausi"))
        precondition(InputWord.isCloseCorrection("perdwkt", "perfekt"))
        precondition(InputWord.isCloseCorrection("scbrwibt", "schreibt"))
        precondition(InputWord.isCloseCorrection("scvriwbe", "schreibe"))
        precondition(InputWord.bestCorrection("scvriwbe", guesses: [], german: true) == "schreibe")
        precondition(InputWord.bestCorrection("perdwkt", guesses: [], german: true) == "perfekt")
        precondition(InputWord.bestCorrection("scbrwibt", guesses: ["schrieb", "schreibt"], german: true) == "schreibt")
        precondition(InputWord.bestCorrection("Hlalo", guesses: ["Hallo"], german: false) == "Hallo")
        precondition(InputWord.bestCorrection("zzzz", guesses: ["Hund"], german: false) == nil)
        precondition(InputWord.distance("", "abc") == 3)
        precondition(InputWord.distance("abc", "") == 3)
    }
}
