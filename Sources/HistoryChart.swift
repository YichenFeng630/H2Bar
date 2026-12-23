import AppKit

/// One metric over the last hour on a fixed 0–100% scale.
/// Drawn in the text color, which stays readable on any glass. In the memory chart, stretches with elevated or critical pressure take the color of that state.
final class HistoryChart: NSView {
    private struct Point {
        let time: TimeInterval
        let fraction: Double
        let pressure: MemoryPressure

        var percent: Int { Int((fraction * 100).rounded()) }
    }

    /// Longer pauses between samples (screen asleep) are drawn as gaps.
    private static let maxGap: TimeInterval = 30

    /// Text for the hovered sample, or the range of the whole hour.
    var onSummaryChange: ((String) -> Void)?

    private var points: [Point] = []
    private var now: TimeInterval = 0
    private var hoverX: CGFloat?

    override init(frame: NSRect) {
        super.init(frame: frame)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self))
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(_ history: History, _ metric: Metric, now: TimeInterval = History.now) {
        self.now = now
        points = history.points.compactMap { point in
            guard point.time >= now - History.span, let value = point.value(metric) else { return nil }
            return Point(time: point.time, fraction: value,
                         pressure: metric == .memory ? point.pressure : .normal)
        }
        setAccessibilityLabel("\(metric.title), \(localized("Last hour")) \(rangeText)")
        refresh()
    }

    // MARK: Hover

    override func mouseEntered(with event: NSEvent) { hover(event) }
    override func mouseMoved(with event: NSEvent) { hover(event) }
    override func mouseExited(with event: NSEvent) {
        hoverX = nil
        refresh()
    }

    private func hover(_ event: NSEvent) {
        hoverX = convert(event.locationInWindow, from: nil).x
        refresh()
    }

    private func refresh() {
        needsDisplay = true
        onSummaryChange?(hovered.map(text) ?? rangeText)
    }

    private var hovered: Point? {
        guard let hoverX else { return nil }
        return points.min { abs(position($0).x - hoverX) < abs(position($1).x - hoverX) }
    }

    private func text(_ point: Point) -> String {
        let minutes = Int((now - point.time) / 60)
        let age = minutes == 0 ? localized("Now") : String(format: localized("%d min ago"), minutes)
        let value = "\(age) · \(point.percent)%"
        return point.pressure == .normal ? value : "\(value) · \(point.pressure.label)"
    }

    private var rangeText: String {
        let values = points.map(\.percent)
        guard let low = values.min(), let high = values.max() else { return "" }
        return low == high ? "\(low)%" : "\(low)–\(high)%"
    }

    // MARK: Drawing

    private func position(_ point: Point) -> NSPoint {
        let age = (now - point.time) / History.span
        let inset: CGFloat = 3  // room for the dot on the latest sample
        return NSPoint(x: (bounds.width - inset) * (1 - age),
                       y: 1 + (bounds.height - 2 - inset) * point.fraction)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.12).setFill()
        for y in [0, (bounds.height / 2).rounded()] {
            NSRect(x: 0, y: y, width: bounds.width, height: 1).fill()
        }

        var start = 0
        for index in points.indices.dropFirst() {
            if points[index].time - points[index - 1].time > Self.maxGap {
                drawRun(points[start..<index])
                start = index
            } else if points[index].pressure != points[start].pressure {
                drawRun(points[start...index])  // share the point so the line stays connected
                start = index
            }
        }
        drawRun(points[start...])

        guard let point = hovered ?? points.last else { return }
        let center = position(point)
        if hoverX != nil {
            NSColor.labelColor.withAlphaComponent(0.4).setFill()
            NSRect(x: center.x - 0.5, y: 0, width: 1, height: bounds.height).fill()
        }
        (point.pressure.color ?? .labelColor).setFill()
        NSBezierPath(ovalIn: NSRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)).fill()
    }

    private func drawRun(_ run: ArraySlice<Point>) {
        guard let first = run.first, let last = run.last, run.count > 1 else { return }
        let color = first.pressure.color ?? .labelColor
        let line = NSBezierPath()
        line.move(to: position(first))
        run.dropFirst().forEach { line.line(to: position($0)) }

        let area = line.copy() as! NSBezierPath
        area.line(to: NSPoint(x: position(last).x, y: 0))
        area.line(to: NSPoint(x: position(first).x, y: 0))
        area.close()
        NSGradient(starting: color.withAlphaComponent(0.05), ending: color.withAlphaComponent(0.3))?
            .draw(in: area, angle: 90)

        line.lineWidth = 1.5
        line.lineJoinStyle = .round
        color.setStroke()
        line.stroke()
    }
}
