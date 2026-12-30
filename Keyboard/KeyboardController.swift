import UIKit
import Security
import NaturalLanguage
// Include the gaps in touch targets without changing key frames.
private final class TypingRow: UIStackView {
    var verticalPadding: CGFloat = 5
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -spacing / 2, dy: -verticalPadding).contains(point)
    }
}
private final class MatteKey: UIButton {
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard let row = superview as? TypingRow else { return super.point(inside: point, with: event) }
        return bounds.insetBy(dx: -row.spacing / 2, dy: -row.verticalPadding).contains(point)
    }
    var restingColor = UIColor(red: 0.19, green: 0.20, blue: 0.22, alpha: 1)
    private var accentGradient: CAGradientLayer?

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
    private var leftInset: NSLayoutConstraint?
    private var rightInset: NSLayoutConstraint?
    private var lastScale: CGFloat = 0
    private var deleteTimer: Timer?
    private var typingRows: [TypingRow] = []
    private let preview = UILabel()
    private enum ButtonColor: String, CaseIterable {
        case automatic = "Auto"
        case orange = "Orange"
        case pink = "Pink"
        case metallicBlue = "Metallic Blau"
        case red = "Rot"
    }
    private var buttonColor = ButtonColor(rawValue: UserDefaults.standard.string(forKey: "menuAccentMode") ?? "") ?? .automatic
    private weak var translationKey: UIButton?
    private var menuEmoji = MenuEmoji.saved(UserDefaults.standard.string(forKey: "menuButtonEmoji"))
    private weak var menuEmojiKey: UIButton?

    private func applyButtonColor() {
        guard let button = translationKey as? MatteKey else { return }
        let dark = UIColor(white: 0.10, alpha: 1)
        switch buttonColor {
        case .automatic:
            let rgb = menuEmoji.accent
            let color = UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                                green: CGFloat((rgb >> 8) & 255) / 255,
                                blue: CGFloat(rgb & 255) / 255, alpha: 1)
            button.setAccent(color, foreground: dark)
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
            UserDefaults.standard.set(self.buttonColor.rawValue, forKey: "menuAccentMode")
            self.applyButtonColor()
            self.menuRow.isHidden = true
            self.menuTitle.isHidden = true
        }
    }
    private func applyMenuEmoji() {
        applyButtonColor()
        menuTitle.text = menuEmoji.rawValue + " MancTalk"
        menuEmojiKey?.setTitle(menuEmoji.rawValue, for: .normal)
        menuEmojiKey?.accessibilityLabel = "MancTalk-Menü, " + menuEmoji.accessibilityName
    }

    private func showEmojiStrip(forMenu: Bool) {
        resetMenuRow()
        menuTitle.isHidden = true
        let symbols = forMenu ? MenuEmoji.all.map { $0.rawValue } : MenuEmoji.chat
        let strip = EmojiStrip(symbols: symbols, current: forMenu ? menuEmoji.rawValue : nil) { [weak self] value in
            guard let self else { return }
            if !forMenu {
                self.commitTap()
                self.insert(value)
                return
            }
            self.menuEmoji = MenuEmoji.saved(value)
            UserDefaults.standard.set(value, forKey: "menuButtonEmoji")
            self.applyMenuEmoji()
            self.menuRow.isHidden = true
        }
        let close = key("✕") { [weak self] in self?.menuRow.isHidden = true }
        close.accessibilityLabel = "Schließen"
        close.widthAnchor.constraint(equalToConstant: 42).isActive = true
        menuRow.distribution = .fill
        menuRow.addArrangedSubview(strip)
        menuRow.addArrangedSubview(close)
    }

    private var page = TypingPage.letters
    private weak var pageKey: UIButton?
    private var displayedUppercase: Bool?
    private var uppercase = false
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
        translations.resetConnection()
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
    private var rejectedWords = Set(UserDefaults.standard.stringArray(forKey: "rejectedCorrections") ?? [])
    private var learned = UserDefaults.standard.dictionary(forKey: "learnedWords") as? [String: Int] ?? [:]
    private var revisionEdit = CorrectionRevision()
    private var lastCorrection: (original: String, corrected: String)?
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
    // Keep system lexicon entries local. They are never appended to translation requests.
    private var systemWords = Set<String>()
    private var requestedLexicon = false

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        translationVisible = true
        if !requestedLexicon {
            requestedLexicon = true
            requestSupplementaryLexicon { [weak self] lexicon in
                var terms = Set<String>()
                for entry in lexicon.entries {
                    for text in [entry.userInput, entry.documentText] {
                        for word in text.split(whereSeparator: { !$0.isLetter }) where word.count >= 2 {
                            terms.insert(word.lowercased())
                        }
                    }
                }
                let localTerms = terms
                DispatchQueue.main.async { self?.systemWords = localTerms }
            }
        }
        syncCase()
        fetchDictionary(force: true)
    }
    private var live = UserDefaults.standard.object(forKey: "live") as? Bool ?? true
    private let translations = LiveTranslation()
    private var lastKeyTime = ContinuousClock.now
    private var translationVisible = false
    private var undo: (source: String, result: String)?
    private let menuRow = UIStackView()
    private let menuTitle = UILabel()
    private var typed = ""
    private var draftDocument: UUID?
    private var draftActive = false
    private var changingDraft = false
    private var clipboardMode = false
    private var clipboardTranslation: String?
    override func viewDidLoad() {
        super.viewDidLoad()
        restoreConnection()
        view.backgroundColor = UIColor(white: 0.118, alpha: 1)
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let left = stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6)
        let right = stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6)
        leftInset = left
        rightInset = right
        NSLayoutConstraint.activate([left, right,
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        let height = view.heightAnchor.constraint(equalToConstant: 250)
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
        let translate = key("⇄", orange: true) { [weak self] in self?.applyTranslation() }
        bee.widthAnchor.constraint(equalToConstant: 40).isActive = true
        translate.widthAnchor.constraint(equalToConstant: 48).isActive = true
        let header = UIStackView(arrangedSubviews: [bee, preview, translate])
        header.spacing = 6
        header.heightAnchor.constraint(equalToConstant: 42).isActive = true
        stack.addArrangedSubview(header)
        menuRow.axis = .horizontal
        menuRow.distribution = .fillEqually
        menuRow.isHidden = true
        translationKey = translate
        menuEmojiKey = bee
        applyMenuEmoji()
        menuTitle.textAlignment = .center
        menuTitle.font = .boldSystemFont(ofSize: 20)
        menuTitle.textColor = .white
        menuTitle.isHidden = true
        stack.addArrangedSubview(menuTitle)
        stack.addArrangedSubview(menuRow)
        stack.setCustomSpacing(8, after: header)
        for letters in ["qwertzuiopü", "asdfghjklöä"] {
            let row = TypingRow()
            row.distribution = .fillEqually
            row.spacing = 5.5
            for letter in letters { row.addArrangedSubview(letterKey(String(letter))) }
            typingRows.append(row)
            stack.addArrangedSubview(row)
        }
        let third = TypingRow()
        third.spacing = 5.5
        let shift = key("⇧", typing: true) { [weak self] in self?.toggleShift() }
        shiftKey = shift
        third.addArrangedSubview(shift)
        let leftGap = UIView(), rightGap = UIView()
        leftGap.isUserInteractionEnabled = false
        rightGap.isUserInteractionEnabled = false
        third.addArrangedSubview(leftGap)
        let middle = "yxcvbnm".map { letterKey(String($0)) }
        for item in middle { third.addArrangedSubview(item) }
        let back = key("⌫", typing: true) { [weak self] in self?.erase() }
        let holdDelete = UILongPressGestureRecognizer(target: self, action: #selector(holdDelete(_:)))
        holdDelete.minimumPressDuration = 0.32
        holdDelete.cancelsTouchesInView = true
        back.addGestureRecognizer(holdDelete)
        third.addArrangedSubview(rightGap)
        third.addArrangedSubview(back)
        setIcon("delete.left", on: back, label: "Löschen")
        if let first = middle.first {
            // Local constraints keep all 11 column units inside this row.
            for gap in [leftGap, rightGap] {
                gap.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: 0.5).isActive = true
            }
            for item in middle.dropFirst() {
                let width = item.widthAnchor.constraint(equalTo: first.widthAnchor)
                width.priority = UILayoutPriority(999)
                width.isActive = true
            }
            shift.widthAnchor.constraint(equalTo: first.widthAnchor, multiplier: 1.5).isActive = true
            back.widthAnchor.constraint(equalTo: shift.widthAnchor).isActive = true
        }
        typingRows.append(third)
        stack.addArrangedSubview(third)
        let nums = key("123", typing: true) { [weak self] in self?.switchPage() }
        pageKey = nums
        let emoji = key("😊") { [weak self] in self?.emojiMenu() }
        let space = key("DE EN", typing: true) { [weak self] in self?.insert(" ") }
        let enter = key("↵", typing: true) { [weak self] in self?.insert("\n") }
        nums.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        nums.titleLabel?.adjustsFontSizeToFitWidth = true
        emoji.titleLabel?.font = .systemFont(ofSize: 19)
        space.titleLabel?.font = .systemFont(ofSize: 11, weight: .regular, width: .condensed)
        space.contentHorizontalAlignment = .right
        space.contentVerticalAlignment = .bottom
        space.contentEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 3, right: 5)
        space.setTitleColor(UIColor.white.withAlphaComponent(0.35), for: .normal)
        space.accessibilityLabel = "Leerzeichen"
        setIcon("face.smiling.inverse", on: emoji, label: "Emoji")
        setIcon("return", on: enter, label: "Zeilenumbruch")
        enter.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
        let bottom = TypingRow(arrangedSubviews: [nums, emoji, space, enter])
        bottom.distribution = .fill
        bottom.spacing = 6
        nums.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.113).isActive = true
        emoji.widthAnchor.constraint(equalTo: nums.widthAnchor).isActive = true
        enter.widthAnchor.constraint(equalTo: bottom.widthAnchor, multiplier: 0.24).isActive = true
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        typingRows.append(bottom)
        stack.addArrangedSubview(bottom)
        if let first = typingRows.first {
            for row in typingRows.dropFirst() { row.heightAnchor.constraint(equalTo: first.heightAnchor).isActive = true }
        }
        syncCase()
    }
    private func setIcon(_ name: String, on button: UIButton, label: String) {
        let config = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        button.accessibilityLabel = label
        guard let image = UIImage(systemName: name, withConfiguration: config) else { return }
        button.setTitle(nil, for: .normal)
        button.tintColor = .white
        button.setImage(image, for: .normal)
    }
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let compact = traitCollection.verticalSizeClass == .compact
        let menuVisible = !menuRow.isHidden
        // The portrait reference spans 1280 units, with 619 from the first to last key edge.
        // Leave the system globe and dictation area to iOS.
        let width = view.bounds.width
        guard width > 0, typingRows.count == 4 else { return }
        let scale = (compact ? 391 : min(max(width, 320), 440)) / 1280
        if scale != lastScale {
            lastScale = scale
            leftInset?.constant = 19 * scale
            rightInset?.constant = -19 * scale
            stack.spacing = 32.5 * scale
            for row in typingRows {
                row.spacing = 17.5 * scale
                row.verticalPadding = stack.spacing / 2
                for case let key as UIButton in row.arrangedSubviews {
                    key.layer.cornerRadius = 25 * scale
                }
            }
            for (key, _) in letterKeys {
                key.titleLabel?.font = .systemFont(ofSize: 64 * scale, weight: .regular)
            }
        }
        // Two 5pt insets, the 42pt translation header and its 8pt gap.
        let menuHeight: CGFloat = menuTitle.isHidden ? 56 + stack.spacing : (compact ? 66 : 106)
        let desired: CGFloat = 60 + 619 * scale + (menuVisible ? menuHeight : 0)
        if preferredHeight?.constant != desired { preferredHeight?.constant = desired }
    }
    private func isCapitalStart() -> Bool {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let trimmed = before.trimmingCharacters(in: .whitespacesAndNewlines)
        return capitalization && (trimmed.isEmpty || before.hasSuffix("\n") || (before.last?.isWhitespace == true && [".", "!", "?"].contains(String(trimmed.last ?? " "))))
    }
    private var activeUppercase: Bool { uppercase != isCapitalStart() }
    private func syncCase(upperOverride: Bool? = nil) {
        let upper = page == .letters && (upperOverride ?? activeUppercase)
        guard displayedUppercase != upper else { return }
        displayedUppercase = upper
        let characters = page.characters
        for (index, pair) in letterKeys.enumerated() {
            let (button, letter) = pair
            let title = characters.indices.contains(index) ? characters[index] : (upper ? letter.uppercased() : letter)
            button.isHidden = title.isEmpty
            button.setTitle(title, for: .normal)
        }
        let shift = page == .letters ? (upper ? "⬆" : "⇧") : (page == .numbers ? "#+=" : "123")
        if let button = shiftKey {
            button.setImage(nil, for: .normal)
            button.setTitle(shift, for: .normal)
            if page == .letters {
                setIcon(upper ? "shift.fill" : "shift", on: button, label: upper ? "Großschreibung aktiv" : "Umschalten")
            } else {
                button.accessibilityLabel = shift
            }
        }
        shiftKey?.titleLabel?.font = .systemFont(ofSize: page == .letters ? 20 : 15, weight: .medium)
        shiftKey?.setTitleColor(upper ? UIColor(red: 1, green: 0.73, blue: 0.32, alpha: 1) : .white, for: .normal)
        pageKey?.setTitle(page == .letters ? "123" : "ABC", for: .normal)
    }
    private func switchPage() {
        menuRow.isHidden = true
        menuTitle.isHidden = true
        page = page.switched
        displayedUppercase = nil
        syncCase()
    }
    private func toggleShift() {
        if page == .letters { uppercase.toggle() }
        else { page = page == .numbers ? .symbols : .numbers }
        displayedUppercase = nil
        syncCase()
    }
    private func letterKey(_ letter: String) -> UIButton {
        let index = letterKeys.count
        let button = key(letter, typing: true) { [weak self] in
            guard let self else { return }
            if self.page != .letters {
                let characters = self.page.characters
                if characters.indices.contains(index), !characters[index].isEmpty { self.insert(characters[index]) }
                return
            }
            let value = self.displayedUppercase == true ? letter.uppercased() : letter
            self.uppercase = false
            self.insert(value)
        }
        button.titleLabel?.font = .systemFont(ofSize: 21, weight: .regular)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        letterKeys.append((button, letter))
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(holdKey(_:)))
        hold.minimumPressDuration = 0.4
        hold.cancelsTouchesInView = false
        button.addGestureRecognizer(hold)
        return button
    }
    @objc private func holdKey(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let button = recognizer.view as? UIButton,
              pendingKey === button, pendingTap != nil else { return }
        cancelTap()
        if page == .letters {
            uppercase = false
            insert("ß")
            return
        }
        guard let variants = TypingPage.alternatives[button.currentTitle ?? ""] else { return }
        options(variants + ["✕"]) { [weak self] value in
            self?.menuRow.isHidden = true
            self?.menuTitle.isHidden = true
            if value != "✕" { self?.insert(value) }
        }
        for case let option as UIButton in menuRow.arrangedSubviews {
            option.titleLabel?.font = .systemFont(ofSize: 21)
        }
    }
    @objc private func expandPreview() {
        preview.numberOfLines = preview.numberOfLines == 0 ? 3 : 0
    }
    // A single, non-interactive overlay. It never participates in row layout.
    private lazy var letterPreview: UILabel = {
        let label = UILabel()
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        label.textAlignment = .center
        label.textColor = .white
        label.layer.backgroundColor = UIColor(white: 0.33, alpha: 1).cgColor
        label.layer.cornerCurve = .continuous
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.24
        label.layer.shadowRadius = 3
        label.layer.shadowOffset = CGSize(width: 0, height: 2)
        return label
    }()
    private var previewDismissal: Task<Void, Never>?

    private static func previewFrame(for key: CGRect, in bounds: CGRect) -> CGRect {
        let height = min(key.height * 1.45, key.minY - bounds.minY - 5)
        let width = min(key.width * 1.75, key.height * 1.35, bounds.width - 6)
        let left = min(max(bounds.minX + 3, key.midX - width / 2), bounds.maxX - width - 3)
        return CGRect(x: left, y: key.minY - height - 3, width: width, height: height)
    }

    private func showLetterPreview(_ button: UIButton) {
        let frame = Self.previewFrame(for: button.convert(button.bounds, to: view), in: view.bounds)
        guard frame.width > 0, frame.height > 0 else { return }
        previewDismissal?.cancel()
        let label = letterPreview
        label.frame = frame
        label.layer.cornerRadius = frame.width * 0.24
        label.font = .systemFont(ofSize: min(frame.width * 0.6, frame.height * 0.58), weight: .regular)
        // Capture the displayed case before insertion changes the shift state.
        label.text = button.title(for: .normal)
        if label.superview == nil { view.addSubview(label) }
        previewDismissal = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 120_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            self?.hideLetterPreview()
        }
    }

    private func hideLetterPreview() {
        guard let dismissal = previewDismissal else { return }
        dismissal.cancel()
        previewDismissal = nil
        letterPreview.removeFromSuperview()
        letterPreview.text = nil
    }

    private func key(_ title: String, orange: Bool = false, typing: Bool = false, action: @escaping () -> Void) -> UIButton {
        let button = MatteKey(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(orange ? UIColor(white: 0.10, alpha: 1) : .white, for: .normal)
        let modifier = ["⇧", "⌫", "123", "😊", "↵", "DE EN", "🐝"].contains(title)
        button.restingColor = orange ? UIColor(red: 1, green: 0.65, blue: 0.21, alpha: 1)
            : modifier ? UIColor(red: 0.15, green: 0.16, blue: 0.19, alpha: 1)
            : UIColor(red: 0.20, green: 0.21, blue: 0.23, alpha: 1)
        let keyboardKey = typing || title == "😊"
        if keyboardKey { button.restingColor = UIColor(white: 0.26, alpha: 1) }
        button.backgroundColor = button.restingColor
        button.layer.cornerRadius = keyboardKey ? 8 : 7
        button.layer.cornerCurve = .continuous
        button.layer.borderWidth = orange || keyboardKey ? 0 : 0.7
        button.layer.borderColor = UIColor(white: 1, alpha: 0.08).cgColor
        button.titleLabel?.font = .systemFont(ofSize: 20, weight: .medium)
        let minimum = button.heightAnchor.constraint(greaterThanOrEqualToConstant: 39)
        minimum.priority = .defaultHigh
        minimum.isActive = true
        button.isExclusiveTouch = false
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button else { return }
            self.commitTap()
            self.lastKeyTime = .now
            self.translations.keyPressed()
            if typing, self.page == .letters, title.count == 1, title.first?.isLetter == true {
                self.showLetterPreview(button)
            } else {
                self.hideLetterPreview()
            }
            guard typing else { return }
            let hasVariant = self.page == .letters ? title == "s"
                : TypingPage.alternatives[button.currentTitle ?? ""] != nil
            if hasVariant {
                self.pendingKey = button
                self.pendingTap = action
            } else {
                action()
            }
        }, for: .touchDown)
        if !typing {
            button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        } else {
            button.addAction(UIAction { [weak self, weak button] _ in
                if self?.pendingKey === button { self?.commitTap() }
            }, for: [.touchUpInside, .touchUpOutside])
            button.addAction(UIAction { [weak self, weak button] _ in
                if self?.pendingKey === button { self?.cancelTap() }
            }, for: .touchCancel)
        }
        return button
    }
    // A second thumb commits a pending tap before entering the next character.
    private weak var pendingKey: UIButton?
    private var pendingTap: (() -> Void)?
    private func cancelTap() {
        pendingTap = nil
        pendingKey = nil
    }
    private func commitTap() {
        let tap = pendingTap
        cancelTap()
        tap?()
    }
    // Import a visible draft explicitly, including text entered by system dictation.
    // Never delete text outside the verified visible context.
    private func ensureDocument() {
        let id = textDocumentProxy.documentIdentifier
        guard draftDocument != id else { return }
        draftDocument = id
        draftActive = false
        translations.invalidate()
        typed = ""
        undo = nil
        lastCorrection = nil
        revisionEdit = CorrectionRevision()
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
    private func beginEditing() {
        ensureDocument()
        draftActive = true
        translations.invalidate()
        lastKeyTime = .now
        changingDraft = true
        undo = nil
        clipboardMode = false
    }
    private var previewTask: Task<Void, Never>?
    private func finishEditing(letter: Bool = false) {
        changingDraft = false
        syncCase(upperOverride: letter ? false : nil)
        // Keep host reads and translation setup out of bursts of key events.
        previewTask?.cancel()
        previewTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 80_000_000) } catch { return }
            guard let self, !self.clipboardMode else { return }
            self.syncCase()
            self.fetchDictionary()
            self.refresh(editedAt: self.lastKeyTime)
        }
    }
    private var previousSpace: (time: TimeInterval, document: UUID, suffix: String)?
    private func insert(_ value: String) {
        let prior = previousSpace
        previousSpace = nil
        if correction, value == " ", let prior,
           prior.document == textDocumentProxy.documentIdentifier, cursorAtEnd,
           (textDocumentProxy.selectedText ?? "").isEmpty,
           let before = textDocumentProxy.documentContextBeforeInput,
           before.hasSuffix(prior.suffix),
           TypingWord.accidentalSpace(before: before, elapsed: ProcessInfo.processInfo.systemUptime - prior.time) {
            return
        }
        beginEditing()
        if (correction || learning), TypingWord.isBoundary(value), cursorAtEnd, (textDocumentProxy.selectedText ?? "").isEmpty,
           let before = textDocumentProxy.documentContextBeforeInput {
            typed = before
            if !revisionEdit.skipCorrection(before: before) {
                if !correction || correctLastWord() { learnLastWord() }
            }
        }
        if value == " ", correction, typed.last?.isLetter == true {
            previousSpace = (ProcessInfo.processInfo.systemUptime, textDocumentProxy.documentIdentifier,
                             String(typed.suffix(24)) + " ")
        }
        revisionEdit.inserted(value)
        textDocumentProxy.insertText(value)
        finishEditing(letter: value.first?.isLetter == true)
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
        translationVisible = false
        translations.stop()
        hideLetterPreview()
        cancelTap()
        revisionEdit = CorrectionRevision()
        previewTask?.cancel()
        previewTask = nil
        stopDeleting()
        super.viewWillDisappear(animated)
    }
    private func erase() {
        beginEditing()
        if revisionEdit.active {
            if cursorAtEnd, (textDocumentProxy.selectedText ?? "").isEmpty,
               let before = textDocumentProxy.documentContextBeforeInput {
                revisionEdit.willDelete(before: before)
            } else {
                revisionEdit = CorrectionRevision()
            }
        }
        textDocumentProxy.deleteBackward()
        finishEditing()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        guard !changingDraft else { return }
        if previewTask != nil {
            if draftDocument == textDocumentProxy.documentIdentifier { lastKeyTime = .now; return }
            previewTask?.cancel()
            previewTask = nil
        }
        ensureDocument()
        syncCase()
        guard draftActive, !clipboardMode else { return }
        guard visibleDraft() != typed else { return }
        undo = nil
        refresh()
    }
    private func refresh(editedAt: ContinuousClock.Instant = .now) {
        previewTask?.cancel()
        previewTask = nil
        translations.invalidate()
        ensureDocument()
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
        request(current, mode: .live, editedAt: editedAt)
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
    private func request(_ source: String, mode: LiveTranslation.Mode,
                         editedAt: ContinuousClock.Instant = .now) {
        let document = textDocumentProxy.documentIdentifier
        guard translationVisible, !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            translations.invalidate()
            preview.text = "Auf Englisch …"; return
        }
        preview.text = mode == .live ? "Auf Englisch …" : "Übersetze …"
        translations.schedule(mode, editedAt: editedAt) { [weak self] in
            guard let self, self.translationVisible, self.textDocumentProxy.documentIdentifier == document else { return }
            if mode != .clipboard, self.visibleDraft() != source {
                self.refresh()
                return
            }
            self.resolveTranslation(source, mode: mode, document: document)
        }
    }

    private func resolveTranslation(_ source: String, mode: LiveTranslation.Mode, document: UUID) {
        let clipboard = mode == .clipboard
        guard hasFullAccess, let url = URL(string: endpoint), url.scheme == "https", url.host != nil else {
            preview.text = "Backend noch nicht verbunden"; return
        }
        guard !token.isEmpty else { preview.text = menuEmoji.rawValue + " → Einstellungen → Verbinden"; return }
        let key = LiveTranslation.Key(source: source, target: clipboard ? clipboardTarget(source) : target,
            style: style, tone: tone, endpoint: endpoint, protectedWords: customWords + TypingWord.colloquial)
        translations.resolve(key, mode: mode, valid: { [weak self] in
            guard let self, self.translationVisible, self.hasFullAccess,
                  self.textDocumentProxy.documentIdentifier == document,
                  self.clipboardMode == clipboard, self.endpoint == key.endpoint,
                  self.style == key.style, self.tone == key.tone,
                  self.customWords + TypingWord.colloquial == key.protectedWords else { return false }
            if clipboard { return true }
            return self.draftActive && self.target == key.target && self.visibleDraft() == source &&
                (mode == .live ? self.live : self.cursorAtEnd)
        }, load: { [weak self] key in
            guard let self else { return .failure("Übersetzung nicht verfügbar") }
            self.preview.text = "Übersetze …"
            do {
                var req = URLRequest(url: url)
                req.httpMethod = "POST"
                req.timeoutInterval = 15
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
                req.setValue("Bearer " + self.token, forHTTPHeaderField: "Authorization")
                req.httpBody = try JSONSerialization.data(withJSONObject: ["text": key.source, "target": key.target,
                    "style": key.style, "tone": key.tone, "protectedWords": key.protectedWords])
                let (data, response) = try await URLSession.shared.data(for: req)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200 else {
                    return .failure((status == 401 || status == 403) ? "Zugangscode prüfen" : "Serverfehler (\(status))")
                }
                guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let result = obj["translation"] as? String, !result.isEmpty else {
                    return .failure("Übersetzung fehlgeschlagen")
                }
                return .success(result)
            } catch { return .failure("Übersetzung nicht verfügbar") }
        }, deliver: { [weak self] response in
            guard let self else { return }
            switch response {
            case .failure(let message): self.preview.text = message
            case .success(let result):
                let output = !self.apostrophes && key.target == "en" ? result.replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "’", with: "") : result
                self.preview.text = output
                if mode == .insert {
                    self.insertTranslation(source: source, output: output)
                } else if clipboard {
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
            }
        })
    }

    private func applyTranslation() {
        ensureDocument()
        guard !clipboardMode else { return }
        guard cursorAtEnd else { preview.text = "Cursor ans Textende setzen"; return }
        guard let actual = visibleDraft() else { return }
        previewTask?.cancel()
        previewTask = nil
        draftActive = true
        typed = actual
        revisionEdit = CorrectionRevision()
        if let old = undo, actual == old.result {
            translations.invalidate()
            changingDraft = true
            for _ in old.result { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(old.source)
            changingDraft = false
            undo = nil
            typed = old.source
            refresh()
            return
        }
        request(actual, mode: .insert)
    }

    private func insertTranslation(source: String, output: String) {
        guard cursorAtEnd, visibleDraft() == source,
              textDocumentProxy.documentContextBeforeInput == source else { return }
        translations.invalidate()
        changingDraft = true
        for _ in source { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(output)
        changingDraft = false
        typed = output
        undo = (source, output)
        preview.text = "⇄ Original wiederherstellen"
    }
    private func resetMenuRow() {
        menuRow.arrangedSubviews.forEach { menuRow.removeArrangedSubview($0); $0.removeFromSuperview() }
        menuRow.isHidden = false
        menuRow.spacing = 5
    }
    private func options(_ values: [String], select: @escaping (String) -> Void) {
        resetMenuRow()
        menuRow.distribution = .fillEqually
        menuTitle.isHidden = false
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
    private func emojiMenu() {
        showEmojiStrip(forMenu: false)
    }
    private func learnLastWord() {
        guard learning, let word = TypingWord.last(in: typed), word.count <= 40, word.allSatisfy({ $0.isLetter }) else { return }
        let normalized = word.lowercased()
        if learned.count < 2000 || learned[normalized] != nil {
            learned[normalized, default: 0] += 1
            UserDefaults.standard.set(learned, forKey: "learnedWords")
        }
    }
    private func spellingLanguage(_ code: String) -> String? {
        let available = UITextChecker.availableLanguages
        let preferred = code == "de" ? "de_DE" : "en_GB"
        return available.first { $0.replacingOccurrences(of: "-", with: "_") == preferred }
            ?? available.first { $0 == code || $0.hasPrefix(code + "_") || $0.hasPrefix(code + "-") }
    }

    // Do not teach the dictionary an unresolved misspelling.
    private func correctLastWord() -> Bool {
        guard let word = TypingWord.last(in: typed), word.count >= 2 else { return false }
        let custom = customWords
        guard !rejectedWords.contains(word.lowercased()), !systemWords.contains(word.lowercased()), !TypingWord.isProtected(word, custom: custom),
              !TypingWord.isFragment(word) else { return false }
        let german = target == "en"
        let previous = TypingWord.precedingWord(in: typed, word: word)
        let contextual = german ? TypingWord.contextualMatch(word, after: previous) : nil
        // A lowercase consonant cluster in a matching phrase can otherwise
        // pass the system checker as an abbreviation. Respect explicit opt-outs above.
        if let contextual, word.count == 2 || (word == word.lowercased() &&
            !word.contains(where: { "aeiouäöüy".contains($0) })) {
            return replaceEnding(word, with: contextual)
        }
        if word.count == 2 {
            guard german, previous != nil else { return false }
            let (context, range) = TypingWord.spellingContext(typed, word: word)
            guard let completion = TypingWord.shortCompletion(word, after: previous,
                suggestions: checker.completions(forPartialWordRange: range, in: context,
                    language: spellingLanguage("de") ?? "de_DE") ?? []) else { return false }
            return replaceEnding(word, with: completion)
        }
        // Run before learned counts and bilingual spell checks can accept the typo.
        if target == "en", let spelling = TypingWord.germanSpelling(word) ?? TypingWord.contextCorrection(word, in: typed)
            ?? TypingWord.localCorrection(word, in: typed) {
            return replaceEnding(word, with: spelling)
        }
        let joined = target == "en" ? TypingWord.joinedWord(in: typed, custom: custom, learned: learned).flatMap { pair in
            pair.source.split(separator: " ").contains { systemWords.contains($0.lowercased()) } ? nil : pair
        } : nil
        if let joined, let prefix = joined.source.split(separator: " ").first,
           TypingWord.isFragment(String(prefix)),
           joined.source.replacingOccurrences(of: " ", with: "") == joined.result {
            return replaceEnding(joined.source, with: joined.result)
        }
        let burst = contextual ?? (german ? TypingWord.burstCorrection(word) : nil)
        let known = (learned[word.lowercased()] ?? 0) >= 2
        if known && burst == nil { return false }
        let (context, range) = TypingWord.spellingContext(typed, word: word)
        guard let primary = spellingLanguage(german ? "de" : "en") else { return false }
        let miss = checker.rangeOfMisspelledWord(in: context, range: range, startingAt: range.location, wrap: false, language: primary)
        if miss.location == NSNotFound {
            // A noun expected after an adjective can also be a rare verb form.
            if let contextual, contextual.first?.isUppercase == true,
               word == word.lowercased(), let previous, previous.hasSuffix("e"),
               word.dropLast() == contextual.lowercased().dropLast(), word.count >= 6 {
                return replaceEnding(word, with: contextual)
            }
            return !known
        }
        guard miss == range else { return false }
        if let burst {
            let noun = word.capitalized
            if noun != word, checker.rangeOfMisspelledWord(in: noun, range: NSRange(noun.startIndex..., in: noun),
                startingAt: 0, wrap: false, language: primary).location == NSNotFound { return !known }
            return replaceEnding(word, with: burst)
        }
        if let other = spellingLanguage(german ? "en" : "de"),
           checker.rangeOfMisspelledWord(in: context, range: range, startingAt: range.location, wrap: false, language: other).location == NSNotFound { return true }
        // An intact German or English second word has already returned above.
        if primary.hasPrefix("de"), let joined {
            let noun = word.capitalized
            let nounRange = NSRange(noun.startIndex..., in: noun)
            if checker.rangeOfMisspelledWord(in: noun, range: nounRange, startingAt: 0, wrap: false,
                                             language: primary).location != NSNotFound {
                return replaceEnding(joined.source, with: joined.result)
            }
        }
        var candidates = checker.guesses(forWordRange: range, in: context, language: primary) ?? []
        if german, candidates.isEmpty, (4...16).contains(word.count) {
            let completions = checker.completions(forPartialWordRange: range, in: context, language: primary) ?? []
            candidates = Array(completions.prefix(12).filter { $0.count == word.count + 1 })
        }
        guard let guess = TypingWord.bestCorrection(word, candidates, german: german, lexicon: systemWords, previous: previous) else {
            return false
        }
        return replaceEnding(word, with: guess)
    }
    private func replaceEnding(_ word: String, with guess: String) -> Bool {
        guard typed.hasSuffix(word), textDocumentProxy.documentContextBeforeInput == typed,
              cursorAtEnd, (textDocumentProxy.selectedText ?? "").isEmpty else { return false }
        let shared = zip(word, guess).prefix { $0.0 == $0.1 }.count
        for _ in word.dropFirst(shared) { textDocumentProxy.deleteBackward() }
        let suffix = String(guess.dropFirst(shared))
        if !suffix.isEmpty { textDocumentProxy.insertText(suffix) }
        typed = String(typed.dropLast(word.count)) + guess
        revisionEdit.record(beforeWord: String(typed.dropLast(guess.count)), corrected: guess)
        lastCorrection = (word, guess)
        return true
    }
    private func menu() {
        if !menuRow.isHidden { menuRow.isHidden = true; menuTitle.isHidden = true; return }
        options(["Sprachstil", "Kopiert", "Einstellungen"]) { [weak self] choice in
            guard let self else { return }
            if choice == "Sprachstil" {
                self.options(["Manchester Slang", "Normal Britisch", "Formell"]) { [weak self] style in
                    guard let self else { return }
                    self.translations.invalidate()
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
                self.previewTask?.cancel()
                self.previewTask = nil
                self.clipboardMode = true
                self.request(text, mode: .clipboard)
            } else {
                self.options(["Verbinden", "Diktat", "Live", "Farbe", "Emoji", "➡"]) { [weak self] value in
                    guard let self else { return }
                    if value == "Verbinden" { self.menuRow.isHidden = true; self.menuTitle.isHidden = true; self.importConnection(); return }
                    if value == "Diktat" { self.menuRow.isHidden = true; self.menuTitle.isHidden = true; self.captureDraft(); return }
                    if value == "Farbe" { self.buttonColorMenu(); return }
                    if value == "Emoji" { self.showEmojiStrip(forMenu: true); return }
                    if value == "➡" { self.extraSettings(); return }
                    if value == "Live" { self.live.toggle(); UserDefaults.standard.set(self.live, forKey: "live") }
                    self.menuRow.isHidden = true; self.menuTitle.isHidden = true
                    self.refresh()
                }
            }
        }
    }
    private func extraSettings() {
        options(["Apostroph", "Korrektur", "Wörter", "Großschrift", "Lernen"]) { [weak self] value in
            guard let self else { return }
                    if value == "Großschrift" { self.capitalization.toggle(); UserDefaults.standard.set(self.capitalization, forKey: "capitalization") } else if value == "Lernen" { self.learning.toggle(); UserDefaults.standard.set(self.learning, forKey: "learning") } else if value == "Wörter" { self.options(["Lernen löschen", "Korrektur zurück"]) { [weak self] option in
                        guard let self else { return }
                        if option == "Lernen löschen" { self.rejectedWords.removeAll(); UserDefaults.standard.removeObject(forKey: "rejectedCorrections"); self.learned.removeAll(); UserDefaults.standard.removeObject(forKey: "learnedWords") }
                        else if let last = self.lastCorrection, self.typed.hasSuffix(last.corrected + " "), self.textDocumentProxy.documentContextBeforeInput?.hasSuffix(last.corrected + " ") == true {
                            for _ in last.corrected + " " { self.textDocumentProxy.deleteBackward() }
                            self.textDocumentProxy.insertText(last.original + " ")
                            self.typed = String(self.typed.dropLast(last.corrected.count + 1)) + last.original + " "
                            self.rejectedWords.insert(last.original.lowercased())
                            UserDefaults.standard.set(Array(self.rejectedWords), forKey: "rejectedCorrections")
                            self.learned[last.original.lowercased()] = 2
                            UserDefaults.standard.set(self.learned, forKey: "learnedWords")
                            self.revisionEdit = CorrectionRevision()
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
