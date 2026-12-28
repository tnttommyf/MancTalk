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
    }
}
