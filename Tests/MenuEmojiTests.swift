@main
struct MenuEmojiTests {
    static func main() {
        let symbols = MenuEmoji.all.map { $0.rawValue }
        precondition(Set(symbols).count == symbols.count && symbols.count == 95)
        precondition(MenuEmoji.saved(nil).rawValue == "🐝")
        precondition(MenuEmoji.saved("⛄").accent == 0xA9DEFF)
        for emoji in MenuEmoji.all {
            precondition(emoji.rawValue.count == 1 && !emoji.accessibilityName.isEmpty)
            precondition(MenuEmoji.saved(emoji.rawValue).accent == emoji.accent)
            precondition(MenuEmoji.chat.contains(emoji.rawValue))
        }
        let additions = ["🎆","🥊","🍾","🎇","🥋","🦅","🐅","🛡️","🪩","🎯"]
        precondition(Array(symbols[1...10]) == additions)
        precondition(MenuEmoji.chat.count == Set(MenuEmoji.chat).count)
        precondition(!symbols.contains("➡") && !MenuEmoji.chat.contains("➡"))
        print("Menu: \(symbols.count), chat: \(MenuEmoji.chat.count)")
    }
}
