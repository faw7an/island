import CoreGraphics

/// Where the island sits, in screen coordinates.
struct NotchGeometry: Equatable, Sendable {
    let screenFrame: CGRect
    let notch: CGRect
    /// Whether it opens as a card of its own below the menu bar. Suits glass, which shows the menu bar
    /// and the window under it as two bands when joined to the notch.
    var floats = false
    static let gap: CGFloat = 8
    static let cardHeight: CGFloat = 122

    init?(screenFrame: CGRect, safeTop: CGFloat, leftArea: CGRect?, rightArea: CGRect?) {
        guard safeTop > 0, let leftArea, let rightArea, rightArea.minX > leftArea.maxX else { return nil }
        self.screenFrame = screenFrame
        notch = CGRect(x: leftArea.maxX, y: screenFrame.maxY - safeTop,
                       width: rightArea.minX - leftArea.maxX, height: safeTop)
    }

    func size(for presentation: Presentation) -> CGSize {
        switch presentation {
        case .hidden, .notch: notch.size
        case .closed: CGSize(width: notch.width + 88, height: notch.height)
        case .peek: CGSize(width: notch.width + 260, height: notch.height)
        case .open: CGSize(width: 360, height: floats ? notch.height + Self.gap + Self.cardHeight : 146)
        }
    }

    /// Where the pointer opens the island, or keeps it open. Never wider than the open island: the
    /// song banner is, and opening from its ends would leave the pointer outside.
    func hoverZone(for presentation: Presentation) -> CGRect {
        let frame = frame(for: presentation), open = self.frame(for: .open)
        let width = min(frame.width, open.width)
        // The pointer stops exactly on the screen's top edge, which CGRect does not count as inside.
        return CGRect(x: frame.midX - width / 2, y: frame.minY, width: width, height: frame.height + 2)
    }

    func frame(for presentation: Presentation) -> CGRect {
        let size = size(for: presentation)
        return CGRect(x: notch.midX - size.width / 2, y: screenFrame.maxY - size.height,
                      width: size.width, height: size.height)
    }
}
