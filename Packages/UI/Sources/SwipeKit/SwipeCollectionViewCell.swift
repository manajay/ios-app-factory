#if canImport(UIKit)
import UIKit

/// Wrapper UICollectionViewCell that hosts a SwipeContentCell.
///
/// This cell bridges UICollectionView with the SwipeContentCell protocol,
/// managing the content cell's lifecycle and layout.
public class SwipeCollectionViewCell: UICollectionViewCell {
    private var hostedView: UIView?
    private(set) var contentCell: SwipeContentCell?

    override public func prepareForReuse() {
        super.prepareForReuse()
        contentCell?.prepareForReuse()
    }

    /// Set the content cell that this collection view cell will host
    func setContentCell(_ cell: SwipeContentCell) {
        // Remove existing hosted view
        hostedView?.removeFromSuperview()

        contentCell = cell

        guard let view = cell.contentView as? UIView ?? (cell as? UIView) else { return }

        view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(view)

        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: contentView.topAnchor),
            view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])

        hostedView = view
    }
}
#endif
