struct MenuEmoji {
    let rawValue: String
    let accessibilityName: String
    let accent: Int

    private init(_ symbol: String, _ name: String, _ color: Int) {
        rawValue = symbol
        accessibilityName = name
        accent = color
    }

    static let all: [MenuEmoji] = [
        .init("🐝", "Biene", 0xFFA636),
        .init("🎆", "Neujahrsfeuerwerk", 0xC4ABFF),
        .init("🥊", "Boxhandschuh", 0xFF6066),
        .init("🍾", "Sektflasche", 0x83DBA2),
        .init("🎇", "Wunderkerze", 0xFFD355),
        .init("🥋", "Kampfsportanzug", 0xE2E5EB),
        .init("🦅", "Adler", 0xDEA779),
        .init("🐅", "Tiger", 0xFFA447),
        .init("🛡️", "Schild", 0x90C8FF),
        .init("🪩", "Discokugel", 0xBDCAFF),
        .init("🎯", "Zielscheibe", 0xFF7075),
        .init("🎅", "Weihnachtsmann", 0xFF7075),
        .init("🌸", "Frühlingsblüte", 0xFFA7CD),
        .init("⛄", "Schneemann", 0xA9DEFF),
        .init("🎃", "Halloween-Kürbis", 0xFF923D),
        .init("🐣", "Osterküken", 0xFFD355),
        .init("☀️", "Sonne", 0xFFD355),
        .init("🍂", "Herbstlaub", 0xF5A86B),
        .init("❤️", "Herz", 0xFF7075),
        .init("⭐", "Stern", 0xFFD355),
        .init("🌙", "Mond", 0xC4ABFF),
        .init("🌈", "Regenbogen", 0xC4ABFF),
        .init("🦋", "Schmetterling", 0x70BEFF),
        .init("🐞", "Marienkäfer", 0xFF7075),
        .init("🐱", "Katze", 0xF5A86B),
        .init("🐶", "Hund", 0xDEB28F),
        .init("🦊", "Fuchs", 0xFF923D),
        .init("🐼", "Panda", 0xE2E5EB),
        .init("👑", "Krone", 0xFFD355),
        .init("🎄", "Weihnachtsbaum", 0x64D39A),
        .init("😀", "Grinsen", 0xFFD355),
        .init("😍", "Herzaugen", 0xFFD355),
        .init("😂", "Freudentränen", 0xFFD355),
        .init("😘", "Kuss", 0xFFD355),
        .init("😎", "Sonnenbrille", 0xFFD355),
        .init("🥰", "Verliebt", 0xFFD355),
        .init("🤗", "Umarmung", 0xFFD355),
        .init("🥳", "Feiern", 0xFFD355),
        .init("🦁", "Löwe", 0xFFD355),
        .init("🌻", "Sonnenblume", 0xFFD355),
        .init("⚡", "Blitz", 0xFFD355),
        .init("🏆", "Pokal", 0xFFD355),
        .init("🐯", "Tigerkopf", 0xFFA447),
        .init("🦀", "Krebs", 0xFFA447),
        .init("🔥", "Feuer", 0xFFA447),
        .init("🏀", "Basketball", 0xFFA447),
        .init("🍊", "Orange", 0xFFA447),
        .init("🦒", "Giraffe", 0xFFA447),
        .init("🌹", "Rose", 0xFE8290),
        .init("🍓", "Erdbeere", 0xFE8290),
        .init("🍒", "Kirschen", 0xFE8290),
        .init("💋", "Kussmund", 0xFE8290),
        .init("🥀", "Blume", 0xFE8290),
        .init("🚗", "Auto", 0xFE8290),
        .init("🎈", "Ballon", 0xFE8290),
        .init("🎁", "Geschenk", 0xFE8290),
        .init("🍉", "Melone", 0xFE8290),
        .init("🦩", "Flamingo", 0xFFA7CD),
        .init("🐷", "Schwein", 0xFFA7CD),
        .init("🌷", "Tulpe", 0xFFA7CD),
        .init("💕", "Herzen", 0xFFA7CD),
        .init("🎀", "Schleife", 0xFFA7CD),
        .init("🧁", "Cupcake", 0xFFA7CD),
        .init("🦄", "Einhorn", 0xFFA7CD),
        .init("🪷", "Lotus", 0xFFA7CD),
        .init("🐬", "Delfin", 0x9DDDFF),
        .init("🐳", "Wal", 0x9DDDFF),
        .init("🧊", "Eis", 0x9DDDFF),
        .init("💎", "Diamant", 0x9DDDFF),
        .init("🌊", "Welle", 0x9DDDFF),
        .init("❄️", "Schneeflocke", 0x9DDDFF),
        .init("✈️", "Flugzeug", 0x9DDDFF),
        .init("💙", "Blaues Herz", 0x9DDDFF),
        .init("🐸", "Frosch", 0x80D99A),
        .init("🐢", "Schildkröte", 0x80D99A),
        .init("🦖", "Dinosaurier", 0x80D99A),
        .init("🐉", "Drache", 0x80D99A),
        .init("🍀", "Kleeblatt", 0x80D99A),
        .init("🌵", "Kaktus", 0x80D99A),
        .init("🌴", "Palme", 0x80D99A),
        .init("💚", "Grünes Herz", 0x80D99A),
        .init("😈", "Teufel", 0xCAB0FF),
        .init("👾", "Alien", 0xCAB0FF),
        .init("🔮", "Kristallkugel", 0xCAB0FF),
        .init("🍇", "Trauben", 0xCAB0FF),
        .init("💜", "Lila Herz", 0xCAB0FF),
        .init("🎶", "Musik", 0xCAB0FF),
        .init("👻", "Geist", 0xE1E5EE),
        .init("🐧", "Pinguin", 0xE1E5EE),
        .init("🐺", "Wolf", 0xE1E5EE),
        .init("🐰", "Hase", 0xE1E5EE),
        .init("⚽", "Fußball", 0xE1E5EE),
        .init("🚀", "Rakete", 0xE1E5EE),
        .init("💀", "Totenkopf", 0xE1E5EE),
        .init("🎧", "Kopfhörer", 0xE1E5EE),
    ]

    static func saved(_ symbol: String?) -> MenuEmoji {
        all.first { $0.rawValue == symbol } ?? all[0]
    }

    static let chat: [String] = {
        var seen = Set<String>()
        let common = "🎆🥊😂❤️😘🥰👍🐝😊🔥😎🙈🤣😢😍🎬"
        let faces = "😀😃😄😁😆😅🥹🙂🙃😉😌😇🤩😋😛😜🤪😝🤗🤭🫣🤫🤔🫡🤐🤨😐😑😶😏😒🙄😬😮‍💨🤥😔😪🤤😴🤒🤕🤢🤮🤧🥵🥶🥴😵🤯🤠🥳🥸🤓🧐😕🙁☹️😮😯😲😳🥺😟😥😭😱😖😣😞😓😩😫🥱😤😡🤬😈👿💩🤡👽🤖😺😻😹🙉🙊"
        let gestures = "👋🤚✋🖖👌🤌🤏✌️🤞🫶🤟🤘🤙👈👉👆👇☝️👎✊👊🤛🤜👏🙌🤝🙏💪👀🫂💋💌💘💝💖💗💓💞💕💟💔🧡💛💚💙💜🖤🤍🤎💯💢💥💫💦💨💬💤"
        let objects = "🌍🌞🌝🌟✨🌧️⛈️☔⛄🎉🎊🎂🍰🍕🍔🍟🍫🍎🍌☕🍻🥂🍷🍹🧸🎵🎤🎸🎮📱📷💡🔑⏰🏠🏖️🏝️🚲🚁✅❌❗❓🇩🇪🇬🇧"
        return ((common + faces + gestures + objects).map(String.init) + all.map { $0.rawValue })
            .filter { seen.insert($0).inserted }
    }()
}
