import AppKit

/// Used memory as one bar: app, wired and compressed, on a track for the total.
final class MemoryBar: NSView {
    /// Opacity of the text color for app, wired and compressed memory.
    static let shades: [CGFloat] = [0.9, 0.55, 0.3]

    var fractions: [Double] = [] { didSet { needsDisplay = true } }

    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 8) }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).addClip()
        NSColor.labelColor.withAlphaComponent(0.12).setFill()
        bounds.fill()

        var x: CGFloat = 0
        for (fraction, shade) in zip(fractions, Self.shades) {
            let width = bounds.width * fraction
            NSColor.labelColor.withAlphaComponent(shade).setFill()
            NSRect(x: x, y: 0, width: max(width - 1.5, 0), height: bounds.height).fill()
            x += width
        }
    }
}

/// Legend mark for one part of the memory bar.
final class LegendDot: NSView {
    private let shade: CGFloat

    init(shade: CGFloat) {
        self.shade = shade
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var intrinsicContentSize: NSSize { NSSize(width: 6, height: 6) }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(shade).setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }
}
