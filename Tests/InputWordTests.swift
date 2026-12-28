@main
struct InputWordTests {
    static func main() {
        precondition(InputWord.nextWords("") == ["Ich", "Hallo", "Ja"])
        precondition(InputWord.nextWords("Ich ") == ["bin", "habe", "kann"])
        precondition(InputWord.nextWords("Guten ").first == "Morgen")
        precondition(InputWord.nextWords("Hallo! ") == InputWord.nextWords(""))
        precondition(InputWord.nextWords("Hallo!").isEmpty)
        precondition(InputWord.nextWords("Hallo\n") == InputWord.nextWords(""))
        precondition(InputWord.suffix("Hi\nGrüße") == "Grüße")
        precondition(InputWord.suffix("Hallo ") == nil)
        precondition(InputWord.suffix("Hallo!") == nil)
        precondition(InputWord.suffix("") == nil)
        precondition(InputWord.isCloseCorrection("Hlalo", "Hallo"))
        precondition(InputWord.isCloseCorrection("Hllo", "Hallo"))
        precondition(!InputWord.isCloseCorrection("Haus", "Mausi"))
    }
}
