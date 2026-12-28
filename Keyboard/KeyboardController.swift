import UIKit
import Security
import NaturalLanguage
// Let hit testing reach the keys in the eight-point gaps between rows.
private final class InputRow: UIStackView {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -2.5, dy: -4).contains(point)
    }
}
private final class MatteKey: UIButton {
    var restingColor = UIColor(red: 0.19, green: 0.20, blue: 0.22, alpha: 1)
    var typingHitPadding: CGFloat = 0
    private var accentGradient: CAGradientLayer?
    // Ordinary typing keys accept every finger-down, rather than UIButton's
    // single tracked touch. A second thumb never has to wait for the first.
    var quickTap: (() -> Void)? {
        didSet { isMultipleTouchEnabled = quickTap != nil }
    }
    private var activeTouches = Set<UITouch>()
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let quickTap else { super.touchesBegan(touches, with: event); return }
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            if activeTouches.insert(touch).inserted { quickTap() }
        }
        isHighlighted = !activeTouches.isEmpty
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if quickTap == nil { super.touchesMoved(touches, with: event) }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard quickTap != nil else { super.touchesEnded(touches, with: event); return }
        activeTouches.subtract(touches)
        isHighlighted = !activeTouches.isEmpty
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard quickTap != nil else { super.touchesCancelled(touches, with: event); return }
        activeTouches.subtract(touches)
        isHighlighted = !activeTouches.isEmpty
    }
    override func accessibilityActivate() -> Bool {
        guard let quickTap else { return super.accessibilityActivate() }
        quickTap()
        return true
    }

    func setAccent(_ color: UIColor, foreground: UIColor, gradient colors: [UIColor]? = nil) {
        restingColor = color
        backgroundColor = isHighlighted ? color.withAlphaComponent(0.65) : color
        setTitleColor(foreground, for: .normal)
        accentGradient?.removeFromSuperlayer()
        accentGradient = nil
        if let colors {
            let gradient = CAGradientLayer()
            gradient.colors = colors.map { $0.cgColor }
            gradient.startPoint = CGPoint(x: 0.5, y: 0)
            gradient.endPoint = CGPoint(x: 0.5, y: 1)
            gradient.frame = bounds
            gradient.cornerRadius = layer.cornerRadius
            gradient.opacity = isHighlighted ? 0.65 : 1
            layer.insertSublayer(gradient, at: 0)
            accentGradient = gradient
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        accentGradient?.frame = bounds
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard typingHitPadding > 0 else { return super.point(inside: point, with: event) }
        return bounds.insetBy(dx: -typingHitPadding, dy: -4).contains(point)
    }
    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? restingColor.withAlphaComponent(0.65) : restingColor
            accentGradient?.opacity = isHighlighted ? 0.65 : 1
        }
    }
}
final class KeyboardController: UIInputViewController {
    private let stack = UIStackView()
    private var preferredHeight: NSLayoutConstraint?
    private var deleteTimer: Timer?
    private var typingRows: [UIStackView] = []
    private let preview = UILabel()
    private var emojiSuggestionKey: UIButton?
    private enum ButtonColor: String, CaseIterable {
        case orange = "Orange"
        case pink = "Pink"
        case metallicBlue = "Metallic Blau"
        case red = "Rot"
    }
    private var buttonColor = ButtonColor(rawValue: UserDefaults.standard.string(forKey: "translationButtonColor") ?? "") ?? .orange
    private weak var translationKey: MatteKey?
    private enum MenuEmoji: String, CaseIterable {
        case bee = "🐝"
        case santa = "🎅"
        case spring = "🌸"
        case snowman = "⛄"
        case halloween = "🎃"
        case easter = "🐣"
        case summer = "☀️"
        case autumn = "🍂"

        var accessibilityName: String {
            switch self {
            case .bee: return "Biene"
            case .santa: return "Weihnachtsmann"
            case .spring: return "Frühlingsblüte"
            case .snowman: return "Schneemann"
            case .halloween: return "Halloween-Kürbis"
            case .easter: return "Osterküken"
            case .summer: return "Sonne"
            case .autumn: return "Herbstlaub"
            }
        }
    }
    private var menuEmoji = MenuEmoji(rawValue: UserDefaults.standard.string(forKey: "menuButtonEmoji") ?? "") ?? .bee
    private weak var menuEmojiKey: MatteKey?

    private func applyMenuEmoji() {
        menuEmojiKey?.setTitle(menuEmoji.rawValue, for: .normal)
        menuEmojiKey?.accessibilityLabel = "MancTalk-Menü, " + menuEmoji.accessibilityName
    }

    private func menuEmojiPicker() {
        let emojis = MenuEmoji.allCases
        options(emojis.map { $0.rawValue }) { [weak self] value in
            guard let self, let emoji = MenuEmoji(rawValue: value) else { return }
            self.menuEmoji = emoji
            UserDefaults.standard.set(emoji.rawValue, forKey: "menuButtonEmoji")
            self.applyMenuEmoji()
            self.menuRow.isHidden = true
            self.menuTitle.isHidden = true
        }
        for (index, view) in menuRow.arrangedSubviews.enumerated() {
            guard let button = view as? UIButton, index < emojis.count else { continue }
            let emoji = emojis[index]
            button.titleLabel?.font = .systemFont(ofSize: 22)
            button.accessibilityLabel = emoji.accessibilityName
            if emoji == menuEmoji {
                button.layer.borderWidth = 2
                button.layer.borderColor = UIColor.white.withAlphaComponent(0.7).cgColor
                button.accessibilityTraits.insert(.selected)
            }
        }
    }

    private func applyButtonColor() {
        guard let button = translationKey else { return }
        let dark = UIColor(white: 0.10, alpha: 1)
        switch buttonColor {
        case .orange:
            button.setAccent(UIColor(red: 1, green: 0.65, blue: 0.21, alpha: 1), foreground: dark)
        case .pink:
            button.setAccent(UIColor(red: 1, green: 0.36, blue: 0.65, alpha: 1), foreground: dark)
        case .metallicBlue:
            button.setAccent(UIColor(red: 0.38, green: 0.61, blue: 0.86, alpha: 1), foreground: dark,
                             gradient: [
                                UIColor(red: 0.68, green: 0.84, blue: 0.98, alpha: 1),
                                UIColor(red: 0.40, green: 0.64, blue: 0.88, alpha: 1),
                                UIColor(red: 0.25, green: 0.46, blue: 0.72, alpha: 1)
                             ])
        case .red:
            button.setAccent(UIColor(red: 0.86, green: 0.16, blue: 0.23, alpha: 1), foreground: .white)
        }
    }

    private func buttonColorMenu() {
        let colors = ButtonColor.allCases
        let labels = colors.map { color in
            (color == buttonColor ? "✓ " : "") + color.rawValue
        }
        options(labels) { [weak self] label in
            guard let self, let index = labels.firstIndex(of: label) else { return }
            self.buttonColor = colors[index]
            UserDefaults.standard.set(self.buttonColor.rawValue, forKey: "translationButtonColor")
            self.applyButtonColor()
            self.menuRow.isHidden = true
            self.menuTitle.isHidden = true
        }
    }
    private var swipeEnabled = UserDefaults.standard.object(forKey: "swipeEnabled") as? Bool ?? false
    private var uppercase = false
    private var displayedUppercase = false
    private enum KeyPage: Equatable {
        case letters, numbers, symbols

        var next: KeyPage {
            switch self {
            case .letters: return .numbers
            case .numbers: return .symbols
            case .symbols: return .letters
            }
        }

        var switchTitle: String {
            switch self {
            case .letters: return "123"
            case .numbers: return "#+="
            case .symbols: return "ABC"
            }
        }

        // Match the existing letter slots: 11 + 11 + 7.
        var characters: [String] {
            switch self {
            case .letters: return []
            case .numbers:
                return ["1","2","3","4","5","6","7","8","9","0","+",
                        "-","×","÷","=","%","€","$","£","¥","°","#",
                        ".",",",":","/","(",")","*"]
            case .symbols:
                return [".",",","!","?",":",";","'","\"","„","“","”",
                        "@","#","&","_","-","/","\\","(",")","[","]",
                        "{","}","<",">","|","~","…"]
            }
        }
    }
    private var keyPage: KeyPage = .letters
    private var pageSwitchKey: UIButton?
    private var longSRecognizer: UILongPressGestureRecognizer?
    private var letterKeys: [(UIButton, String)] = []
    private var shiftKey: UIButton?
    private var sessionConfig: (endpoint: String, token: String)?
    private let configService = "com.manctalk.keyboard.connection"
    private var style = UserDefaults.standard.string(forKey: "style") ?? "Manchester Slang"
    private var tone = UserDefaults.standard.string(forKey: "tone") ?? "Natürlich"
    private var target = "en"
    private var capitalization = UserDefaults.standard.object(forKey: "capitalization") as? Bool ?? true
    private var learning = UserDefaults.standard.object(forKey: "learning") as? Bool ?? true
    private var endpoint: String { sessionConfig?.endpoint ?? UserDefaults(suiteName: "group.com.manctalk.shared")?.string(forKey: "endpoint") ?? "https://tommyf.prod.page/translate" }
    private var token: String { sessionConfig?.token ?? UserDefaults(suiteName: "group.com.manctalk.shared")?.string(forKey: "token") ?? "" }
    private func restoreConnection() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: configService, kSecAttrAccount as String: "connection", kSecReturnData as String: true]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let endpoint = obj["endpoint"], let token = obj["token"], !token.isEmpty else { return }
        sessionConfig = (endpoint, token)
    }
    private func importConnection() {
        guard hasFullAccess else { preview.text = "Vollen Zugriff erlauben"; return }
        guard let raw = UIPasteboard.general.string, let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              obj["type"] == "MancTalkConnectionV1", let endpoint = obj["endpoint"],
              let url = URL(string: endpoint), url.scheme == "https", url.host != nil,
              let token = obj["token"], !token.isEmpty else { preview.text = "In MancTalk Verbindung kopieren"; return }
        sessionConfig = (endpoint, token)
        UIPasteboard.general.items = []
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: configService, kSecAttrAccount as String: "connection"]
        let value: [String: Any] = [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let updated = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        let saved = updated == errSecSuccess || (updated == errSecItemNotFound && SecItemAdd(query.merging(value) { _, new in new } as CFDictionary, nil) == errSecSuccess)
        preview.text = saved ? "Verbindung gespeichert" : "Nur für diese Sitzung verbunden"
        fetchDictionary(force: true)
    }
    private var apostrophes = UserDefaults.standard.object(forKey: "apostrophes") as? Bool ?? true
    private var correction = UserDefaults.standard.object(forKey: "correction") as? Bool ?? true
    private let checker = UITextChecker()
    private var learned = UserDefaults.standard.dictionary(forKey: "learnedWords") as? [String: Int] ?? [:]
    private var lastCorrection: (original: String, corrected: String)?
    private var rejectedCorrections = Set(UserDefaults.standard.stringArray(forKey: "rejectedCorrections") ?? [])
    private var customWords: [String] {
        UserDefaults.standard.stringArray(forKey: "syncedProtectedWords") ?? UserDefaults(suiteName: "group.com.manctalk.shared")?.stringArray(forKey: "protectedWords") ?? []
    }
    private var dictionaryTask: Task<Void, Never>?
    private var lastDictionaryFetch = Date.distantPast
    private func fetchDictionary(force: Bool = false) {
        guard hasFullAccess, !token.isEmpty, dictionaryTask == nil,
              force || Date().timeIntervalSince(lastDictionaryFetch) > 15,
              let base = URL(string: endpoint), base.scheme == "https", base.host != nil else { return }
        lastDictionaryFetch = Date()
        let currentEndpoint = endpoint
        let currentToken = token
        var req = URLRequest(url: base.deletingLastPathComponent().appendingPathComponent("dictionary"))
        req.timeoutInterval = 5
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("Bearer " + currentToken, forHTTPHeaderField: "Authorization")
        dictionaryTask = Task { [weak self] in
            guard let self else { return }
            defer { self.dictionaryTask = nil }
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                guard self.endpoint == currentEndpoint, self.token == currentToken,
                      (response as? HTTPURLResponse)?.statusCode == 200,
                      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      obj["initialized"] as? Bool == true,
                      let words = obj["words"] as? [String] else { return }
                UserDefaults.standard.set(words, forKey: "syncedProtectedWords")
            } catch { /* Retain the last successful offline dictionary. */ }
        }
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        fetchDictionary(force: true)
        syncCase()
        updateEmojiSuggestion()
    }
    private let protectedWords = ["Movie","Muvy","Navy","Ruxy","Ruxxy","Cherry","Nicegram","MancTalk","Jürgen","Pocketwanker","Lisa","Samma","borh","Mr","Mrs","Mrs Boobs"]
    private var live = UserDefaults.standard.object(forKey: "live") as? Bool ?? true
    private var pending: Task<Void, Never>?
    private var translated: (source: String, result: String)?
    private var undo: (source: String, result: String)?
    private let menuRow = UIStackView()
    private let menuTitle = UILabel()
    private var typed = ""
    private var draftDocument: UUID?
    private var draftActive = false
    private var changingDraft = false
    private var requestRevision = UUID()
    private var clipboardMode = false
    private var clipboardTranslation: String?
    override func viewDidLoad() {
        super.viewDidLoad()
        restoreConnection()
        view.backgroundColor = UIColor(red: 0.075, green: 0.08, blue: 0.095, alpha: 1)
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5), stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5), stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5), stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        let height = view.heightAnchor.constraint(equalToConstant: 270)
        height.priority = UILayoutPriority(999)
        height.isActive = true
        preferredHeight = height
        preview.text = "Auf Englisch …"
        preview.textColor = .white
        preview.numberOfLines = 2
        preview.font = .systemFont(ofSize: 15)
        preview.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        preview.setContentHuggingPriority(.defaultLow, for: .horizontal)
        preview.isUserInteractionEnabled = true
        preview.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(expandPreview)))
        let bee = key("🐝") { [weak self] in self?.menu() }
        menuEmojiKey = bee
        applyMenuEmoji()
        let translate = key("⇄", orange: true) { [weak self] in self?.applyTranslation() }
        translationKey = translate
        applyButtonColor()
        bee.widthAnchor.constraint(equalToConstant: 40).isActive = true
        translate.widthAnchor.constraint(equalToConstant: 48).isActive = true
        let suggestion = key("🙂") { [weak self] in self?.acceptEmojiSuggestion() }
        suggestion.titleLabel?.font = .systemFont(ofSize: 24)
        suggestion.accessibilityLabel = "Emoji-Vorschlag"
        suggestion.isHidden = true
        let suggestionWidth = suggestion.widthAnchor.constraint(equalToConstant: 42)
        suggestionWidth.priority = UILayoutPriority(999)
        suggestionWidth.isActive = true
        emojiSuggestionKey = suggestion
        let header = UIStackView(arrangedSubviews: [bee, preview, suggestion, translate])
        header.spacing = 6
        header.heightAnchor.constraint(equalToConstant: 39).isActive = true
        stack.addArrangedSubview(header)
        menuRow.axis = .horizontal
        menuRow.distribution = .fillEqually
        menuRow.isHidden = true
        menuTitle.text = "🐝 MancTalk"
        menuTitle.textAlignment = .center
        menuTitle.font = .boldSystemFont(ofSize: 20)
        menuTitle.textColor = .white
        menuTitle.isHidden = true
        stack.addArrangedSubview(menuTitle)
        stack.addArrangedSubview(menuRow)
        for letters in ["qwertzuiopü", "asdfghjklöä"] {
            let row = InputRow()
            row.distribution = .fillEqually
            row.spacing = 5
            for letter in letters { row.addArrangedSubview(letterKey(String(letter))) }
            typingRows.append(row)
            stack.addArrangedSubview(row)
        }
        let third = InputRow()
        third.spacing = 5
        let shift = key("⇧") { [weak self] in self?.toggleShift() }
        shiftKey = shift
        third.addArrangedSubview(shift)
        let middle = "yxcvbnm".map { letterKey(String($0)) }
        for item in middle { third.addArrangedSubview(item) }
        let back = key("⌫") { [weak self] in self?.erase() }
        let holdDelete = UILongPressGestureRecognizer(target: self, action: #selector(holdDelete(_:)))
        holdDelete.minimumPressDuration = 0.32
        holdDelete.cancelsTouchesInView = true
        back.addGestureRecognizer(holdDelete)
        third.addArrangedSubview(back)
        if let first = middle.first {
            for item in middle.dropFirst() { item.widthAnchor.constraint(equalTo: first.widthAnchor).isActive = true }
            shift.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: 1.5).isActive = true
            back.widthAnchor.constraint(equalTo: shift.widthAnchor).isActive = true
        }
        typingRows.append(third)
        stack.addArrangedSubview(third)
        let nums = key("123") { [weak self] in self?.symbols() }
        pageSwitchKey = nums
        let emoji = key("😊") { [weak self] in self?.emojiMenu() }
        let space = key("DE EN") { [weak self] in self?.insert(" ") }
        let enter = key("↵") { [weak self] in self?.insert("\n") }
        nums.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
        emoji.titleLabel?.font = .systemFont(ofSize: 19)
        space.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        enter.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
        let bottom = InputRow(arrangedSubviews: [nums, emoji, space, enter])
        bottom.distribution = .fill
        bottom.spacing = 6
        nums.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.105).isActive = true
        emoji.widthAnchor.constraint(equalTo: nums.widthAnchor).isActive = true
        enter.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.22).isActive = true
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        bottom.heightAnchor.constraint(equalToConstant: 43).isActive = true
        stack.addArrangedSubview(bottom)
        if let first = typingRows.first {
            for row in typingRows.dropFirst() { row.heightAnchor.constraint(equalTo: first.heightAnchor).isActive = true }
        }
        let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swipeSpace(_:)))
        swipe.direction = .right
        swipe.cancelsTouchesInView = false
        space.addGestureRecognizer(swipe)
        swipe.isEnabled = swipeEnabled
        spaceSwipe = swipe
        syncCase()
    }
    private weak var spaceSwipe: UISwipeGestureRecognizer?
    @objc private func swipeSpace(_ gesture: UISwipeGestureRecognizer) {
        guard swipeEnabled, gesture.state == .ended, deferredKey === gesture.view else { return }
        commitTap()
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let compact = traitCollection.verticalSizeClass == .compact
        let menuVisible = !menuRow.isHidden
        let desired: CGFloat = compact ? (menuVisible ? 312 : 246) : (menuVisible ? 376 : 270)
        if preferredHeight?.constant != desired { preferredHeight?.constant = desired }
    }
    private func isCapitalStart() -> Bool {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let trimmed = before.trimmingCharacters(in: .whitespacesAndNewlines)
        return capitalization && (trimmed.isEmpty || before.hasSuffix("\n") || (before.last?.isWhitespace == true && [".", "!", "?"].contains(String(trimmed.last ?? " "))))
    }
    private var activeUppercase: Bool { uppercase != isCapitalStart() }
    private func syncCase() {
        renderCase(keyPage == .letters && activeUppercase)
    }
    private func renderCase(_ showUppercase: Bool) {
        let characters = keyPage.characters
        let lettersVisible = keyPage == .letters
        displayedUppercase = showUppercase
        for (index, entry) in letterKeys.enumerated() {
            let (button, letter) = entry
            let title = lettersVisible ? (showUppercase ? letter.uppercased() : letter) : characters[index]
            if button.title(for: .normal) != title { button.setTitle(title, for: .normal) }
        }
        let shiftTitle = showUppercase ? "⬆" : "⇧"
        if shiftKey?.title(for: .normal) != shiftTitle {
            shiftKey?.setTitle(shiftTitle, for: .normal)
            shiftKey?.setTitleColor(showUppercase ? UIColor(red: 1, green: 0.73, blue: 0.32, alpha: 1) : .white, for: .normal)
        }
        if shiftKey?.isEnabled != lettersVisible { shiftKey?.isEnabled = lettersVisible }
        if pageSwitchKey?.title(for: .normal) != keyPage.switchTitle {
            pageSwitchKey?.setTitle(keyPage.switchTitle, for: .normal)
        }
    }
    private func toggleShift() {
        guard keyPage == .letters else { return }
        uppercase.toggle()
        syncCase()
    }
    private func letterKey(_ letter: String) -> UIButton {
        let index = letterKeys.count
        let button = key(letter, typing: true) { [weak self] in
            guard let self else { return }
            if self.keyPage == .letters {
                let value = self.displayedUppercase ? letter.uppercased() : letter
                self.uppercase = false
                self.insert(value, fastLetter: true)
            } else {
                self.insert(self.keyPage.characters[index])
            }
        }
        button.titleLabel?.font = .systemFont(ofSize: 24, weight: .regular)
        letterKeys.append((button, letter))
        if letter == "s" {
            let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(longS(_:)))
            longSRecognizer = recognizer
            recognizer.cancelsTouchesInView = false
            button.addGestureRecognizer(recognizer)
        }
        return button
    }
    @objc private func longS(_ recognizer: UILongPressGestureRecognizer) {
        guard keyPage == .letters, recognizer.state == .began, deferredKey === recognizer.view else { return }
        discardTap()
        uppercase = false
        insert("ß", fastLetter: true)
    }
    @objc private func expandPreview() {
        preview.numberOfLines = preview.numberOfLines == 0 ? 3 : 0
    }
    private func key(_ title: String, orange: Bool = false, typing: Bool = false, action: @escaping () -> Void) -> MatteKey {
        let button = MatteKey(type: .system)
        // Allow independent keys to be touched while typing with both thumbs.
        button.isExclusiveTouch = false
        // Use the existing 5-point gaps as forgiving hit targets, without changing layout.
        if typing || ["⇧", "⌫", "DE EN", "↵"].contains(title) { button.typingHitPadding = 2.5 }
        button.setTitle(title, for: .normal)
        button.setTitleColor(orange ? UIColor(white: 0.10, alpha: 1) : .white, for: .normal)
        let modifier = ["⇧", "⌫", "123", "😊", "↵", "DE EN", "🐝"].contains(title)
        button.restingColor = orange ? UIColor(red: 1, green: 0.65, blue: 0.21, alpha: 1)
            : modifier ? UIColor(red: 0.15, green: 0.16, blue: 0.19, alpha: 1)
            : UIColor(red: 0.20, green: 0.21, blue: 0.23, alpha: 1)
        button.backgroundColor = button.restingColor
        button.layer.cornerRadius = 7
        button.layer.cornerCurve = .continuous
        button.layer.borderWidth = orange ? 0 : 0.7
        button.layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        button.titleLabel?.font = .systemFont(ofSize: 20, weight: .medium)
        let minimum = button.heightAnchor.constraint(greaterThanOrEqualToConstant: 39)
        minimum.priority = .defaultHigh
        minimum.isActive = true
        let immediate = typing || ["⇧", "⌫", "DE EN", "↵"].contains(title)
        if typing && title != "s" {
            button.quickTap = { [weak self] in
                self?.commitTap()
                action()
            }
            return button
        }
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button else { return }
            self.commitTap()
            guard immediate else { return }
            // Only defer keys that can still turn into a different gesture.
            if (title == "s" && self.keyPage == .letters) || (title == "DE EN" && self.swipeEnabled) {
                self.deferredKey = button
                self.deferredAction = action
            } else {
                action()
            }
        }, for: .touchDown)
        if !immediate {
            button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        } else if title == "s" || title == "DE EN" {
            button.addAction(UIAction { [weak self, weak button] _ in
                if self?.deferredKey === button { self?.commitTap() }
            }, for: [.touchUpInside, .touchUpOutside])
            button.addAction(UIAction { [weak self, weak button] _ in
                if self?.deferredKey === button { self?.discardTap() }
            }, for: .touchCancel)
        }
        return button
    }
    // Import a visible draft explicitly, including text entered by system dictation.
    // Never delete text outside the verified visible context.
    private weak var deferredKey: UIButton?
    private var deferredAction: (() -> Void)?
    private func discardTap() {
        deferredKey = nil
        deferredAction = nil
    }
    private func commitTap() {
        let action = deferredAction
        discardTap()
        action?()
    }
    private func ensureDocument() {
        let id = textDocumentProxy.documentIdentifier
        guard draftDocument != id else { return }
        draftDocument = id
        draftActive = false
        pending?.cancel()
        requestRevision = UUID()
        typed = ""
        translated = nil
        undo = nil
        lastCorrection = nil
        clipboardMode = false
        preview.text = "Auf Englisch …"
    }
    private func visibleDraft() -> String? {
        let proxy = textDocumentProxy
        if let selected = proxy.selectedText, !selected.isEmpty { return nil }
        let before = proxy.documentContextBeforeInput
        let after = proxy.documentContextAfterInput
        if before == nil && after == nil && proxy.hasText { return nil }
        return (before ?? "") + (after ?? "")
    }
    private var cursorAtEnd: Bool {
        (textDocumentProxy.documentContextAfterInput ?? "").isEmpty
    }
    private func captureDraft() {
        ensureDocument()
        draftActive = true
        clipboardMode = false
        undo = nil
        refresh()
    }
    private func beginEditing(captureCurrentDraft: Bool = false) {
        ensureDocument()
        draftActive = true
        pending?.cancel()
        requestRevision = UUID()
        changingDraft = true
        if captureCurrentDraft { typed = textDocumentProxy.documentContextBeforeInput ?? "" }
        undo = nil
        clipboardMode = false
    }
    private func currentEmojiSuggestion() -> EmojiSuggestions.Match? {
        guard let before = textDocumentProxy.documentContextBeforeInput else { return nil }
        return EmojiSuggestions.match(before: before,
                                      after: textDocumentProxy.documentContextAfterInput ?? "",
                                      selected: textDocumentProxy.selectedText)
    }
    private var wordChoice: (prefix: String, replacement: String, document: UUID)?
    private func wordSuggestion() -> (String, String, UUID)? {
        let proxy = textDocumentProxy
        guard correction, cursorAtEnd, (proxy.selectedText ?? "").isEmpty,
              let before = proxy.documentContextBeforeInput,
              let word = InputWord.suffix(before), (2...40).contains(word.count) else { return nil }
        let range = NSRange(word.startIndex..., in: word)
        let code = target == "en" ? "de" : "en"
        guard let language = UITextChecker.availableLanguages.first(where: { $0.prefix(2) == code }) else { return nil }
        let completions = checker.completions(forPartialWordRange: range, in: word, language: language) ?? []
        let miss = checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language)
        let guesses = miss == range ? checker.guesses(forWordRange: range, in: word, language: language) ?? [] : []
        guard let result = (completions + guesses).first(where: {
            $0 != word && !$0.isEmpty && $0.allSatisfy { $0.isLetter }
        }) else { return nil }
        return (word, result, proxy.documentIdentifier)
    }
    private func updateEmojiSuggestion() {
        guard let button = emojiSuggestionKey else { return }
        wordChoice = nil
        guard !clipboardMode, let match = currentEmojiSuggestion() else {
            if !clipboardMode, let choice = wordSuggestion() {
                wordChoice = choice
                button.titleLabel?.adjustsFontSizeToFitWidth = true
                button.titleLabel?.minimumScaleFactor = 0.42
                button.setTitle(choice.1, for: .normal)
                button.accessibilityLabel = "Wortvorschlag " + choice.1
                button.isHidden = false
                return
            }
            button.isHidden = true
            return
        }
        button.setTitle(match.emoji, for: .normal)
        button.accessibilityLabel = "Emoji-Vorschlag " + match.emoji
        button.isHidden = false
    }
    private func acceptEmojiSuggestion() {
        if let choice = wordChoice {
            let proxy = textDocumentProxy
            guard !clipboardMode, correction, proxy.documentIdentifier == choice.document,
                  cursorAtEnd, (proxy.selectedText ?? "").isEmpty,
                  InputWord.suffix(proxy.documentContextBeforeInput ?? "") == choice.prefix else {
                updateEmojiSuggestion()
                return
            }
            beginEditing()
            for _ in choice.prefix { proxy.deleteBackward() }
            proxy.insertText(choice.replacement)
            finishEditing()
            return
        }
        guard !clipboardMode, let match = currentEmojiSuggestion(),
              emojiSuggestionKey?.title(for: .normal) == match.emoji,
              textDocumentProxy.documentContextBeforeInput?.hasSuffix(match.suffix) == true else {
            updateEmojiSuggestion()
            return
        }
        beginEditing()
        guard textDocumentProxy.documentContextBeforeInput?.hasSuffix(match.suffix) == true else {
            finishEditing()
            return
        }
        for _ in match.suffix { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(match.replacement)
        finishEditing()
    }
    private func finishEditing(fastLetter: Bool = false) {
        changingDraft = false
        translated = nil
        if fastLetter {
            // After a letter the next key is lowercase; no synchronous proxy
            // reads or 29-key relayouts on the ordinary fast path.
            if displayedUppercase { renderCase(false) }
        } else {
            syncCase()
        }
        scheduleRefresh()
    }
    private var refreshTask: Task<Void, Never>?
    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 220_000_000) } catch { return }
            self?.syncCase()
            self?.fetchDictionary()
            self?.refresh()
        }
    }
    private func insert(_ value: String, fastLetter: Bool = false) {
        // Only space-driven correction/learning requires the draft before insertion.
        beginEditing(captureCurrentDraft: value == " ")
        if value == " ", cursorAtEnd, (textDocumentProxy.selectedText ?? "").isEmpty {
            if correction { correctLastWord() }
            learnLastWord()
        }
        textDocumentProxy.insertText(value)
        finishEditing(fastLetter: fastLetter)
    }
    @objc private func holdDelete(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            stopDeleting()
            repeatDelete()
            let timer = Timer(timeInterval: 0.09, target: self, selector: #selector(repeatDelete), userInfo: nil, repeats: true)
            deleteTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        case .changed:
            if let button = gesture.view, !button.bounds.contains(gesture.location(in: button)) { stopDeleting() }
        case .ended, .cancelled, .failed:
            stopDeleting()
        default: break
        }
    }
    @objc private func repeatDelete() {
        guard textDocumentProxy.hasText, textDocumentProxy.documentContextBeforeInput?.isEmpty != true else { stopDeleting(); return }
        erase()
    }
    private func stopDeleting() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }
    override func viewWillDisappear(_ animated: Bool) {
        discardTap()
        stopDeleting()
        super.viewWillDisappear(animated)
    }
    private func erase() {
        beginEditing()
        textDocumentProxy.deleteBackward()
        finishEditing()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // Our own editing path already synchronizes case and refreshes once after insertion.
        guard !changingDraft else { return }
        if refreshTask != nil { return }
        ensureDocument()
        syncCase()
        guard draftActive, !clipboardMode, visibleDraft() != typed else {
            updateEmojiSuggestion()
            return
        }
        undo = nil
        refresh()
    }
    private func refresh() {
        refreshTask?.cancel()
        refreshTask = nil
        pending?.cancel()
        requestRevision = UUID()
        translated = nil
        ensureDocument()
        updateEmojiSuggestion()
        guard draftActive else { preview.text = "Auf Englisch …"; return }
        guard let current = visibleDraft() else {
            preview.text = "Textauswahl aufheben"; return
        }
        typed = current
        guard live, !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            preview.text = "Auf Englisch …"; return
        }
        if let undo, current == undo.result {
            preview.text = "⇄ Original wiederherstellen"; return
        }
        request(current, clipboard: false)
    }
    // Copied messages can be either German or English. Detect locally, then translate to the other language.
    private func clipboardTarget(_ source: String) -> String {
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.german, .english]
        recognizer.processString(source)
        let probabilities = recognizer.languageHypotheses(withMaximum: 2)
        if let german = probabilities[.german], german > (probabilities[.english] ?? 0) { return "en" }
        // Keep the original incoming English-to-German behavior if there is no clear language signal.
        return recognizer.dominantLanguage == .german ? "en" : "de"
    }
    private func request(_ source: String, clipboard: Bool) {
        pending?.cancel()
        translated = nil
        let revision = UUID()
        requestRevision = revision
        let document = textDocumentProxy.documentIdentifier
        guard hasFullAccess, let url = URL(string: endpoint), url.scheme == "https", url.host != nil else {
            preview.text = "Backend noch nicht verbunden"; return
        }
        guard !token.isEmpty else { preview.text = menuEmoji.rawValue + " → Einstellungen → Verbinden"; return }
        preview.text = "Übersetze …"
        let language = clipboard ? clipboardTarget(source) : target
        let currentStyle = style, currentTone = tone
        pending = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 350_000_000)
                guard let self, self.requestRevision == revision, self.textDocumentProxy.documentIdentifier == document else { return }
                if !clipboard, self.visibleDraft() != source { self.refresh(); return }
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.timeoutInterval = 15
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.setValue("Bearer " + self.token, forHTTPHeaderField: "Authorization")
                req.httpBody = try JSONSerialization.data(withJSONObject: ["text": source, "target": language, "style": currentStyle, "tone": currentTone, "protectedWords": self.customWords + ["Samma", "borh"]])
                let (data, response) = try await URLSession.shared.data(for: req)
                guard !Task.isCancelled, self.requestRevision == revision, self.textDocumentProxy.documentIdentifier == document else { return }
                if !clipboard, self.visibleDraft() != source { self.refresh(); return }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200 else {
                    self.preview.text = (status == 401 || status == 403) ? "Zugangscode prüfen" : "Serverfehler (\(status))"
                    return
                }
                guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let result = obj["translation"] as? String, !result.isEmpty else {
                    self.preview.text = "Übersetzung fehlgeschlagen"; return
                }
                let output = !self.apostrophes && language == "en" ? result.replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "’", with: "") : result
                self.preview.text = output
                if !clipboard { self.translated = (source, output) } else {
                    self.clipboardTranslation = output
                    self.options(["Kopieren", "Schließen"]) { [weak self] choice in
                        guard let self else { return }
                        if choice == "Kopieren" { UIPasteboard.general.string = self.clipboardTranslation }
                        self.clipboardMode = false
                        self.clipboardTranslation = nil
                        self.menuRow.isHidden = true
                        self.menuTitle.isHidden = true
                        self.refresh()
                    }
                }
            } catch {
                if !Task.isCancelled, self?.requestRevision == revision { self?.preview.text = "Übersetzung nicht verfügbar" }
            }
        }
    }
    private func applyTranslation() {
        ensureDocument()
        guard !clipboardMode, draftActive else { return }
        guard cursorAtEnd else { preview.text = "Cursor ans Textende setzen"; return }
        guard let actual = visibleDraft() else { return }
        if let old = undo, actual == old.result {
            pending?.cancel()
            requestRevision = UUID()
            changingDraft = true
            for _ in old.result { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(old.source)
            changingDraft = false
            undo = nil
            typed = old.source
            refresh()
            return
        }
        guard let value = translated, actual == value.source,
              textDocumentProxy.documentContextBeforeInput == value.source else { refresh(); return }
        pending?.cancel()
        requestRevision = UUID()
        changingDraft = true
        for _ in value.source { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(value.result)
        changingDraft = false
        typed = value.result
        undo = value
        translated = nil
        preview.text = "⇄ Original wiederherstellen"
    }
    private func options(_ values: [String], select: @escaping (String) -> Void) {
        menuRow.arrangedSubviews.forEach { menuRow.removeArrangedSubview($0); $0.removeFromSuperview() }
        menuRow.isHidden = false
        menuTitle.isHidden = false
        menuRow.spacing = 5
        let main = values == ["Sprachstil", "Kopiert", "Einstellungen"]
        for value in values {
            let labels = ["Sprachstil": "🇬🇧\nSprachstil\nStil & Stimmung", "Kopiert": "📋\nKopiert\nText übersetzen", "Einstellungen": "⚙️\nEinstellungen\nTastatur anpassen"]
            let button = key(main ? (labels[value] ?? value) : value, orange: main && value == "Sprachstil") { select(value) }
            button.titleLabel?.numberOfLines = 0
            button.titleLabel?.textAlignment = .center
            button.titleLabel?.font = .systemFont(ofSize: main ? 13 : 11, weight: .semibold)
            if main {
                let menuHeight = button.heightAnchor.constraint(greaterThanOrEqualToConstant: 76)
                menuHeight.priority = .defaultHigh
                menuHeight.isActive = true
            }
            menuRow.addArrangedSubview(button)
        }
    }
    private func symbols() {
        // Reuse the same buttons and constraints; never open a menu or resize the keyboard.
        keyPage = keyPage.next
        longSRecognizer?.isEnabled = keyPage == .letters
        syncCase()
    }
    private func emojiMenu() {
        options(["😂","❤️","😘","🥰","👍","🐝","😊","➡"]) { [weak self] value in
            if value == "➡" {
                self?.options(["🔥","😎","🙈","🤣","😢","😍","🎬","✕"]) { [weak self] emoji in
                    if emoji == "✕" { self?.menuRow.isHidden = true; self?.menuTitle.isHidden = true } else { self?.insert(emoji) }
                }
            } else { self?.insert(value) }
        }
    }
    private func learnLastWord() {
        guard learning, let word = InputWord.suffix(typed), word.count <= 40, word.allSatisfy({ $0.isLetter }) else { return }
        let normalized = word.lowercased()
        // Never train the dictionary on uncorrected misspellings.
        let range = NSRange(word.startIndex..., in: word)
        guard (protectedWords + customWords).contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) ||
            UITextChecker.availableLanguages.filter({ $0.hasPrefix("de") || $0.hasPrefix("en") }).contains(where: {
                checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: $0).location == NSNotFound
            }) else { return }
        if (learned[normalized] ?? 0) < 2, learned.count < 2000 || learned[normalized] != nil {
            learned[normalized, default: 0] += 1
            UserDefaults.standard.set(learned, forKey: "learnedWords")
        }
    }
    private func correctLastWord() {
        guard let word = InputWord.suffix(typed),
              word.count > 2, word.count <= 40, word.allSatisfy({ $0.isLetter }),
              EmojiSuggestions.match(before: word) == nil,
              !(protectedWords + customWords).contains(where: { $0.caseInsensitiveCompare(word) == .orderedSame }),
              textDocumentProxy.documentContextBeforeInput?.hasSuffix(word) == true else { return }
        let range = NSRange(location: 0, length: (word as NSString).length)
        let otherPrefix = target == "en" ? "en" : "de"
        let primaryPrefix = target == "en" ? "de" : "en"
        let available = UITextChecker.availableLanguages
        // Do not autocorrect a valid English word while composing German, or vice versa.
        if let other = available.first(where: { $0 == otherPrefix || $0.hasPrefix(otherPrefix + "_") || $0.hasPrefix(otherPrefix + "-") }),
           checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: other).location == NSNotFound { return }
        guard let primary = available.first(where: { $0 == primaryPrefix || $0.hasPrefix(primaryPrefix + "_") || $0.hasPrefix(primaryPrefix + "-") }) else { return }
        let miss = checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: primary)
        guard miss.location != NSNotFound, !rejectedCorrections.contains(word.lowercased()) else { return }
        let guesses = miss == range ? checker.guesses(forWordRange: range, in: word, language: primary) ?? [] : []
        guard let guess = InputWord.bestCorrection(word, guesses: guesses, german: primaryPrefix == "de"),
              textDocumentProxy.documentContextBeforeInput?.hasSuffix(word) == true else { return }
        for _ in word { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(guess)
        typed = String(typed.dropLast(word.count)) + guess
        lastCorrection = (word, guess)
    }
    private func menu() {
        if !menuRow.isHidden { menuRow.isHidden = true; menuTitle.isHidden = true; return }
        options(["Sprachstil", "Kopiert", "Einstellungen"]) { [weak self] choice in
            guard let self else { return }
            if choice == "Sprachstil" {
                self.options(["Manchester Slang", "Normal Britisch", "Formell"]) { [weak self] style in
                    guard let self else { return }
                    self.style = style
                    UserDefaults.standard.set(style, forKey: "style")
                    self.options(["Natürlich", "Flirty", "Banter", "Romantisch", "Frech & direkt"]) { [weak self] tone in
                        self?.tone = tone
                        UserDefaults.standard.set(tone, forKey: "tone")
                        self?.menuRow.isHidden = true; self?.menuTitle.isHidden = true
                        self?.refresh()
                    }
                }
            } else if choice == "Kopiert" {
                self.menuRow.isHidden = true; self.menuTitle.isHidden = true
                guard let text = UIPasteboard.general.string, !text.isEmpty else { self.preview.text = "Zwischenablage leer"; return }
                if let data = text.data(using: .utf8), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String], obj["type"] == "MancTalkConnectionV1" {
                    self.preview.text = "Zugangscode: Einstellungen → Verbinden"; return
                }
                self.refreshTask?.cancel()
                self.refreshTask = nil
                self.clipboardMode = true
                self.updateEmojiSuggestion()
                self.request(text, clipboard: true)
            } else {
                self.options(["Verbinden", "Diktat", "Live", "Button-Farbe", "Emoji", "➡"]) { [weak self] value in
                    guard let self else { return }
                    if value == "Verbinden" { self.menuRow.isHidden = true; self.menuTitle.isHidden = true; self.importConnection(); return }
                    if value == "Diktat" { self.menuRow.isHidden = true; self.menuTitle.isHidden = true; self.captureDraft(); return }
                    if value == "Button-Farbe" { self.buttonColorMenu(); return }
                    if value == "Emoji" { self.menuEmojiPicker(); return }
                    if value == "➡" { self.extraSettings(); return }
                    if value == "Live" { self.live.toggle(); UserDefaults.standard.set(self.live, forKey: "live") }
                    self.menuRow.isHidden = true; self.menuTitle.isHidden = true
                    self.refresh()
                }
            }
        }
    }
    private func extraSettings() {
        options(["Apostroph", "Korrektur", "Wörter", "Großschrift", "Lernen", swipeEnabled ? "Swipe an" : "Swipe aus"]) { [weak self] value in
            guard let self else { return }
                    if value.hasPrefix("Swipe ") { self.swipeEnabled.toggle(); UserDefaults.standard.set(self.swipeEnabled, forKey: "swipeEnabled"); self.spaceSwipe?.isEnabled = self.swipeEnabled } else if value == "Großschrift" { self.capitalization.toggle(); UserDefaults.standard.set(self.capitalization, forKey: "capitalization") } else if value == "Lernen" { self.learning.toggle(); UserDefaults.standard.set(self.learning, forKey: "learning") } else if value == "Wörter" { self.options(["Lernen löschen", "Korrektur zurück"]) { [weak self] option in
                        guard let self else { return }
                        if option == "Lernen löschen" { self.learned.removeAll(); self.rejectedCorrections.removeAll(); UserDefaults.standard.removeObject(forKey: "learnedWords"); UserDefaults.standard.removeObject(forKey: "rejectedCorrections") }
                        else if let last = self.lastCorrection, self.typed.hasSuffix(last.corrected + " "), self.textDocumentProxy.documentContextBeforeInput?.hasSuffix(last.corrected + " ") == true {
                            for _ in last.corrected + " " { self.textDocumentProxy.deleteBackward() }
                            self.textDocumentProxy.insertText(last.original + " ")
                            self.typed = String(self.typed.dropLast(last.corrected.count + 1)) + last.original + " "
                            self.rejectedCorrections.insert(last.original.lowercased())
                            UserDefaults.standard.set(Array(self.rejectedCorrections), forKey: "rejectedCorrections")
                            self.lastCorrection = nil
                            self.refresh()
                        }
                        self.menuRow.isHidden = true; self.menuTitle.isHidden = true
                    }; return } else if value == "Live" { self.live.toggle(); UserDefaults.standard.set(self.live, forKey: "live") } else if value == "Apostroph" { self.apostrophes.toggle(); UserDefaults.standard.set(self.apostrophes, forKey: "apostrophes") } else if value == "Korrektur" { self.correction.toggle(); UserDefaults.standard.set(self.correction, forKey: "correction") } 
                    self.menuRow.isHidden = true; self.menuTitle.isHidden = true
                    self.refresh()
        }
    }
}
