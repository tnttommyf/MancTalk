import Foundation

@main struct EmojiSuggestionsTests {
    static func main() {
        func expect(_ before: String, _ emoji: String, suffix: String? = nil, trailing: String = "") {
            let match = EmojiSuggestions.match(before: before)
            precondition(match?.emoji == emoji, "Unexpected emoji for \(before)")
            if let suffix { precondition(match?.suffix == suffix) }
            precondition(match?.replacement == emoji + trailing)
        }
        expect("Augen", "👀", suffix: "Augen")
        expect("Ich habe Augen ", "👀", suffix: "Augen ", trailing: " ")
        expect("Boxen", "🥊")
        expect("Weihnachtsbaum", "🎄")
        expect("I love boxing", "🥊", suffix: "boxing")
        expect("a Christmas tree", "🎄", suffix: "Christmas tree")
        expect("a tree", "🌳", suffix: "tree")
        expect("cake", "🍰")
        expect("Birthday cake", "🎂", suffix: "Birthday cake")
        expect("EYES", "👀")
        precondition(EmojiSuggestions.match(before: "Aug") == nil)
        precondition(EmojiSuggestions.match(before: "Augen", after: "arzt") == nil)
        precondition(EmojiSuggestions.match(before: "Augen", selected: "text") == nil)
        precondition(EmojiSuggestions.match(before: "@Augen") == nil)
        precondition(EmojiSuggestions.match(before: "Samma") == nil)
        precondition(EmojiSuggestions.match(before: "borh") == nil)
        print("Emoji suggestions tests passed")
    }
}
