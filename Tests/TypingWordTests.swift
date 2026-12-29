import Foundation
@main
struct TypingWordTests {
    static func main() {
        for (input, expected) in [("weiss", "weiß"),
                                  ("Weisst", "Weißt"), ("strasse", "Straße"), ("spass", "Spaß"),
                                  ("heisst", "heißt"), ("gross", "groß"), ("süss", "süß"),
                                  ("Grüsse", "Grüße"), ("draussen", "draußen")] {
            precondition(TypingWord.germanSpelling(input) == expected, input)
        }
        for word in ["dass", "muss", "Kuss", "Masse", "Busse", "weisslich", "weiß", "MOTT", "Motto", "Samma"] {
            precondition(TypingWord.germanSpelling(word) == nil, word)
        }
        precondition(TypingWord.isProtected("Mott", custom: ["Mott"]))
        for (text, expected) in [("Mot", "Mit"), ("komm mot", "mit"), ("mott", "mit"), ("mor", "mir"),
                                 ("er Nuss", "muss"), ("Ich nuss", "muss"), ("du nusst", "musst"), ("wir nüssen", "müssen")] {
            precondition(TypingWord.contextCorrection(TypingWord.last(in: text)!, in: text) == expected, text)
        }
        for text in ["eine Nuss", "Nuss", "MOT", "Mut", "gut", "er muss", "wir sind", "ich, Nuss", "wir sollen", "ihr wollt", "sie sollen", "wir wollen"] {
            precondition(TypingWord.contextCorrection(TypingWord.last(in: text)!, in: text) == nil, text)
        }
        for (input, expected) in [("jezzz", "jetzt"), ("macjen", "machen"), ("kannn", "kann"),
                                  ("halen", "hallen"), ("Fussballplatz", "Fußballplatz"), ("Kalendder", "Kalender")] {
            precondition(TypingWord.bestCorrection(input, [expected], german: true) == expected, input)
        }
        precondition(TypingWord.bestCorrection("jezzz", [], german: true) == "jetzt")
        for (text, expected) in [("Jezzez", "Jetzt"), ("nin", "nein"), ("hallo nin", "nein"),
                                 ("ich nin", "bin"), ("Jezut", "Jetzt"), ("geht such", "auch"),
                                 ("nicjt", "nicht"), ("gejt", "geht"), ("dnke", "danke"),
                                 ("btte", "bitte"), ("klappt such", "auch"), ("heutee", "heute")] {
            let word = TypingWord.last(in: text)!
            precondition((TypingWord.localCorrection(word, in: text) ?? TypingWord.burstCorrection(word)) == expected, text)
        }
        for text in ["ich such", "Such", "eine Nuss", "bin", "nein", "nun", "Jezabc", "NIN", "hallo",
                     "ich leide", "ich hin", "geht Koch", "glich", "Filter", "bitten", "macht auch", "auch", "Samma", "Jürgen", "heute", "jetzt", "danke"] {
            precondition(TypingWord.localCorrection(TypingWord.last(in: text)!, in: text) == nil, text)
        }
        var sentence = ""
        for word in ["Jezut", "geht", "such", "nicjt"] {
            let draft = sentence + word
            let corrected = TypingWord.germanSpelling(word) ?? TypingWord.contextCorrection(word, in: draft)
                ?? TypingWord.localCorrection(word, in: draft) ?? TypingWord.burstCorrection(word) ?? word
            sentence += corrected + " "
        }
        precondition(sentence == "Jetzt geht auch nicht ")
        let draft = String(repeating: "🐝", count: 100) + " wie du siejst"
        let (context, range) = TypingWord.spellingContext(draft, word: "siejst")
        precondition(context.count == 96 && (context as NSString).substring(with: range) == "siejst")
        precondition(TypingWord.precedingWord(in: draft, word: "siejst") == "du")
        precondition(TypingWord.shortCompletion("wi", after: "gucken", suggestions: ["wie","wir"]) == "wir")
        precondition(TypingWord.shortCompletion("wi", after: "fahren", suggestions: []) == "wir")
        precondition(TypingWord.shortCompletion("ic", after: "komme", suggestions: ["ich"]) == "ich")
        precondition(TypingWord.shortCompletion("ih", after: "fahrt", suggestions: ["ihr"]) == "ihr")
        precondition(TypingWord.shortCompletion("wi", after: nil, suggestions: ["wir"]) == nil)
        for word in ["in", "am", "er", "du", "da", "so", "WI", "zu", "ich", "es", "ja"] {
            precondition(TypingWord.shortCompletion(word, after: "gehen", suggestions: ["wir","sie"]) == nil)
        }
        for (input, expected) in [("Hucken", "Gucken"), ("jezuz", "jetzt"), ("siejst", "siehst"),
                                  ("dazen", "Daten"), ("gebn", "geben")] {
            precondition(TypingWord.bestCorrection(input, [], german: true) == expected, input)
        }
        precondition(TypingWord.bestCorrection("Hsus", ["Haus", "Hdus"], lexicon: ["haus"]) == "Haus")
        precondition(TypingWord.bestCorrection("Hsus", [], lexicon: ["haus"]) == nil)
        precondition(TypingWord.bestCorrection("gebn", Array(repeating: "Start", count: 7) + ["geben"]) == "geben")
        for (input, expected) in [
            ("Woe hjtw dir", "Wie gehts dir"), ("Wiw gehts dit", "Wie gehts dir"),
            ("Wie gehts dkr", "Wie gehts dir"), ("Wie geht’s dkr", "Wie geht’s dir"),
            ("Wie geht es di", "Wie geht es dir"), ("Das ist ein tsz", "Das ist ein Test"),
            ("du sollst soch nicht", "du sollst doch nicht"), ("Wo hejsz dk", "Wo gehst du"),
            ("Was szejt heute an", "Was steht heute an"), ("Heut ist ei guter zah", "Heut ist ein guter Tag"),
            ("Schlner tah heute", "Schöner Tag heute"), ("Paar klekne fehlet", "Paar kleine Fehler"),
            ("jetzt rwapireirwn", "jetzt reparieren"), ("Wann konmst du", "Wann kommst du"),
            ("Guten Abemd", "Guten Abend"), ("bei mor", "bei mir")
        ] {
            var output = ""
            for token in input.split(separator: " ") {
                if !output.isEmpty { output += " " }
                let word = String(token)
                let previous = TypingWord.precedingWord(in: output + word, word: word)
                output += TypingWord.contextualMatch(word, after: previous) ?? word
            }
            precondition(output == expected, input + " -> " + output)
        }
        for text in ["Wie genau", "Wie heute", "Alles fit", "Was hast", "ist Ei", "die mopsen",
                     "gehst du", "Wie gehts", "gehts dir", "sind wir", "gehts DKR", "gehts 123"] {
            let word = String(text.split(separator: " ").last!)
            let previous = TypingWord.precedingWord(in: text, word: word)
            precondition(TypingWord.contextualMatch(word, after: previous) == nil, text)
        }
        precondition(TypingWord.accidentalSpace(before: "Heut ist ein ", elapsed: 0.06))
        precondition(!TypingWord.accidentalSpace(before: "Hallo ", elapsed: 0.3))
        precondition(!TypingWord.accidentalSpace(before: "  ", elapsed: 0.05))
        precondition(!TypingWord.accidentalSpace(before: "Hallo. ", elapsed: 0.05))
        let joined = TypingWord.joinedWord(in: "Das ist ein wrfah", custom: [], learned: [:])
        precondition(joined?.source == "ein wrfah" && joined?.result == "einfach")
        precondition(TypingWord.joinedWord(in: "Ein wrfah", custom: [], learned: [:])?.result == "Einfach")
        precondition(TypingWord.joinedWord(in: "ein fch", custom: [], learned: [:])?.result == "einfach")
        precondition(TypingWord.joinedWord(in: "sch reiben", custom: [], learned: [:])?.result == "schreiben")
        for sample in ["ein Fach", "ein Dach", "ein Fisch", "eine ab", "ein  wrfah", "ein\nwrfah", "ein, wrfah", "Samma wrfah"] {
            precondition(TypingWord.joinedWord(in: sample, custom: [], learned: [:]) == nil)
        }
        precondition(TypingWord.joinedWord(in: "ein wrfah", custom: ["wrfah"], learned: [:]) == nil)
        precondition(TypingWord.joinedWord(in: "ein wrfah", custom: [], learned: ["wrfah": 2]) == nil)
        precondition(TypingWord.isFragment("Sch") && !TypingWord.isFragment("ein"))
        precondition(TypingWord.joinedWord(in: "Sch reiben", custom: [], learned: ["reiben": 3])?.result == "Schreiben")
        precondition(TypingWord.joinedWord(in: "sch reiben", custom: ["reiben"], learned: [:]) == nil)
        var edit = CorrectionRevision()
        edit.record(beforeWord: "Das ist ", corrected: "nicht")
        edit.inserted(" ")
        edit.willDelete(before: "Das ist nicht ")
        edit.willDelete(before: "Das ist nicht")
        edit.willDelete(before: "Das ist nich")
        edit.inserted("j")
        edit.inserted("t")
        precondition(edit.skipCorrection(before: "Das ist nicjt"))
        precondition(!edit.skipCorrection(before: "Das ist nicjt nciht"))
        edit.record(beforeWord: "", corrected: "Biene")
        edit.inserted(".")
        precondition(!edit.skipCorrection(before: "Biene."))
        edit.inserted(" ")
        edit.willDelete(before: "Biene. ")
        edit.willDelete(before: "Biene.")
        for n in (1...5).reversed() { edit.willDelete(before: String("Biene".prefix(n))) }
        edit.inserted("Bienchen")
        precondition(edit.skipCorrection(before: "Bienchen"))
        edit.record(beforeWord: "Vor ", corrected: "Wort")
        edit.inserted(" ")
        edit.willDelete(before: "Anderes Wort ")
        precondition(!edit.active)
        edit.record(beforeWord: "", corrected: "Hallo")
        edit.inserted(" ")
        edit.inserted("Hllo")
        precondition(!edit.skipCorrection(before: "Hallo Hllo"))
        precondition(TypingWord.last(in: "eine ab") == "ab")
        for word in ["Samma", "samma", "SAMMA", "borh", "Borh", "MancTalk", "Jürgen", "Lisa"] {
            precondition(TypingWord.isProtected(word, custom: []))
        }
        precondition(TypingWord.isProtected("TOMMY", custom: ["Tommy"]))
        precondition(TypingWord.isProtected("Müller", custom: ["Frau Müller"]))
        precondition(!TypingWord.isProtected("nocjt", custom: ["nicht"]))
        precondition(!TypingWord.isProtected("Sam", custom: []))
        precondition(TypingWord.joinedWord(in: "ein wrfah", custom: [], learned: ["ein": 8])?.result == "einfach")
        precondition(TypingPage.alternatives["0"] == ["°"])
        precondition(TypingPage.alternatives["*"]?.contains("×") == true)
        precondition(TypingPage.letters.switched == .numbers)
        precondition(TypingPage.numbers.switched == .letters)
        precondition(TypingPage.symbols.switched == .letters)
        for page in [TypingPage.numbers, .symbols] {
            precondition(page.characters.count == 29)
            let keys = page.characters
            precondition(keys.prefix(11).filter { !$0.isEmpty }.count == 10)
            precondition(keys.dropFirst(11).prefix(11).filter { !$0.isEmpty }.count == 10)
            precondition(keys.suffix(7).filter { !$0.isEmpty } == [".", ",", "?", "!", "'"])
        }
        precondition(TypingPage.numbers.characters.prefix(10).joined() == "1234567890")
        precondition(TypingWord.isBoundary(" ") && TypingWord.isBoundary("!"))
        precondition(!TypingWord.isBoundary("@"))
        precondition(TypingWord.bestCorrection("nocjt", ["nicht"]) == "nicht")
        precondition(TypingWord.bestCorrection("naxht", ["nicht"]) == nil)
        for (input, expected) in [("nkcjt", "nicht"), ("Novjmal", "Nochmal"), ("fie", "die"),
                                  ("qiw", "wie"), ("svjbell", "schnell"), ("svvriben", "schreiben"),
                                  ("wwcjseln", "wechseln"), ("aitokrekktu", "Autokorrektur")] {
            precondition(TypingWord.bestCorrection(input, [], german: true) == expected, input)
        }
        precondition(TypingWord.bestCorrection("nIcHt", ["nicht"], german: true) == nil)
        precondition(TypingWord.bestCorrection("Hsus", ["Haus", "Hdus"]) == nil)
        precondition(TypingWord.bestCorrection("svvriben", [], german: false) == nil)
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
