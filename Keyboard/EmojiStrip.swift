import UIKit

// The collection view distinguishes a tap from a pan and only renders visible cells.
final class EmojiStrip: UICollectionView, UICollectionViewDataSource, UICollectionViewDelegate {
    private let symbols: [String]
    private let current: String?
    private let onPick: (String) -> Void
    private var initialIndex: Int?

    init(symbols: [String], current: String?, onPick: @escaping (String) -> Void) {
        self.symbols = symbols
        self.current = current
        self.onPick = onPick
        initialIndex = current.flatMap { symbols.firstIndex(of: $0) }
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 46, height: 46)
        layout.minimumLineSpacing = 4
        layout.minimumInteritemSpacing = 12
        super.init(frame: .zero, collectionViewLayout: layout)
        backgroundColor = .clear
        alwaysBounceHorizontal = true
        showsVerticalScrollIndicator = false
        indicatorStyle = .white
        register(SymbolCell.self, forCellWithReuseIdentifier: "symbol")
        dataSource = self
        delegate = self
        let height = heightAnchor.constraint(equalToConstant: 56)
        height.priority = .defaultHigh
        height.isActive = true
    }

    required init?(coder: NSCoder) { fatalError("Programmatic use only") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height >= 46, let index = initialIndex else { return }
        initialIndex = nil
        scrollToItem(at: IndexPath(item: index, section: 0), at: .centeredHorizontally, animated: false)
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        symbols.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = dequeueReusableCell(withReuseIdentifier: "symbol", for: indexPath) as! SymbolCell
        let symbol = symbols[indexPath.item]
        cell.label.text = symbol
        cell.accessibilityLabel = current == nil ? symbol : MenuEmoji.saved(symbol).accessibilityName
        cell.accessibilityTraits = symbol == current ? [.button, .selected] : .button
        cell.layer.borderWidth = symbol == current ? 2 : 0
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        deselectItem(at: indexPath, animated: false)
        onPick(symbols[indexPath.item])
    }
}

private final class SymbolCell: UICollectionViewCell {
    let label = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        label.frame = contentView.bounds
        label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 28)
        contentView.addSubview(label)
        isAccessibilityElement = true
        backgroundColor = UIColor(white: 0.26, alpha: 1)
        layer.cornerRadius = 9
        layer.borderColor = UIColor.white.cgColor
    }
    required init?(coder: NSCoder) { fatalError("Programmatic use only") }
}
