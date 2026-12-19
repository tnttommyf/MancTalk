import UIKit
final class KeyboardController: UIInputViewController {
    private let stack = UIStackView()
    private let preview = UILabel()
    private var uppercase = false
    private var style = "Manchester Slang"
    private var tone = "Natürlich"
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.12, alpha: 1)
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4), stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4), stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5), stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        preview.text = "Auf Englisch …"
        preview.textColor = .white
        preview.numberOfLines = 2
        let header = UIStackView(arrangedSubviews: [key("🐝") { [weak self] in self?.menu() }, preview, key("⇄", orange: true) { [weak self] in self?.preview.text = "Backend noch nicht verbunden" }])
        header.spacing = 6
        stack.addArrangedSubview(header)
        for letters in ["qwertzuiopü", "asdfghjklöä", "yxcvbnmß"] {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = 3
            for letter in letters {
                let s = String(letter)
                row.addArrangedSubview(key(s.uppercased()) { [weak self] in
                    guard let self else { return }
                    self.textDocumentProxy.insertText(self.uppercase ? s.uppercased() : s)
                    self.uppercase = false
                })
            }
            stack.addArrangedSubview(row)
        }
        let bottom = UIStackView(arrangedSubviews: [
            key("🌐") { [weak self] in self?.advanceToNextInputMode() },
            key("⇧") { [weak self] in self?.uppercase.toggle() },
            key(",") { [weak self] in self?.textDocumentProxy.insertText(",") },
            key("DE EN") { [weak self] in self?.textDocumentProxy.insertText(" ") },
            key(".") { [weak self] in self?.textDocumentProxy.insertText(".") },
            key("⌫") { [weak self] in self?.textDocumentProxy.deleteBackward() },
            key("↵") { [weak self] in self?.textDocumentProxy.insertText("\n") },
            key("🎙") { [weak self] in self?.preview.text = "Diktat noch nicht verfügbar" }
        ])
        bottom.distribution = .fillEqually
        bottom.spacing = 3
        stack.addArrangedSubview(bottom)
    }
    private func key(_ title: String, orange: Bool = false, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = orange ? .systemOrange : UIColor(white: 0.28, alpha: 1)
        button.layer.cornerRadius = 7
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }
    private func menu() {
        preview.text = "Sprachstil · Kopiert · Einstellungen (in Arbeit)"
    }
}
