import AppKit

/// Glass cards with the details. Exists only while the panel is open.
final class PanelView: NSView {
    static let processCount = 5
    private static let contentWidth: CGFloat = 260
    private static let padding: CGFloat = 14
    private static let cardWidth = contentWidth + 2 * padding
    private static let cardSpacing: CGFloat = 8
    private static let buttonHeight: CGFloat = 32
    /// Room around the cards for the shadow of the glass.
    private static let margin: CGFloat = 12

    private let percent = PanelView.label(size: 34, weight: .semibold, rounded: true)
    private let used = PanelView.label(weight: .medium)
    private let pressure = PanelView.label(size: 11)
    private let bar = MemoryBar()
    private let app = PanelView.label(weight: .medium)
    private let wired = PanelView.label(weight: .medium)
    private let compressed = PanelView.label(weight: .medium)
    private let swap = PanelView.label(weight: .medium)
    private let summary = PanelView.label(size: 11)
    private let battery = PanelView.label(weight: .medium)
    private let batteryIcon = PanelView.symbol("battery.100percent")
    private let chart = HistoryChart()
    private let metricControl = NSSegmentedControl(
        labels: Metric.allCases.map(\.title), trackingMode: .selectOne, target: nil, action: nil)
    private var history = History()
    private let processes = (0..<PanelView.processCount).map { _ in
        (name: PanelView.label(), value: PanelView.label(weight: .medium))
    }

    private let transparencySlider = NSSlider(value: 0, minValue: 0, maxValue: 1, target: nil, action: nil)
    /// The cards, to retint them while the slider moves.
    private var tinted: [NSView] = []

    let loginSwitch = NSSwitch()
    let monitorButton = PanelView.button(localized("Activity Monitor"))
    let quitButton = PanelView.button(localized("Quit"))

    /// Without a battery, its row is left out.
    init(hasBattery: Bool) {
        super.init(frame: .zero)

        loginSwitch.controlSize = .mini
        loginSwitch.setAccessibilityLabel(localized("Launch at Login"))
        quitButton.keyEquivalent = "q"
        quitButton.keyEquivalentModifierMask = .command
        metricControl.segmentDistribution = .fillEqually
        metricControl.selectedSegment = metric.rawValue
        metricControl.selectedSegmentBezelColor = Self.selectionColor
        metricControl.target = self
        metricControl.action = #selector(selectMetric)

        transparencySlider.controlSize = .mini
        transparencySlider.trackFillColor = Self.captionColor
        transparencySlider.doubleValue = Self.transparency
        transparencySlider.target = self
        transparencySlider.action = #selector(changeTransparency)
        transparencySlider.setAccessibilityLabel(localized("Transparency"))
        transparencySlider.widthAnchor.constraint(equalToConstant: 110).isActive = true

        let parts = NSStackView(views: [
            part("App", app, shade: MemoryBar.shades[0]),
            part("Wired", wired, shade: MemoryBar.shades[1]),
            part("Compressed", compressed, shade: MemoryBar.shades[2]),
            part("Swap", swap, shade: nil),
        ])
        parts.distribution = .equalSpacing
        let batteryRow = row(batteryIcon, Self.label(localized("Battery")), battery)
        batteryRow.isHidden = !hasBattery
        let transparencyRow = row(
            Self.symbol("circle.lefthalf.filled"), Self.label(localized("Transparency")), transparencySlider)
        if #unavailable(macOS 26.0) { transparencyRow.isHidden = true }  // only glass can be tinted
        let buttons = NSStackView(views: [monitorButton, quitButton].map {
            glass($0, cornerRadius: Self.buttonHeight / 2)
        })
        buttons.distribution = .fillEqually
        buttons.spacing = Self.cardSpacing

        let cards = NSStackView(views: [
            card([row(percent, Self.column([used, pressure], .trailing)), bar, parts], spacing: 10),
            card([metricControl, row(Self.caption(localized("Last hour")), summary), chart], spacing: 8),
            card(processes.map { row($0.name, $0.value) }, spacing: 6),
            card([batteryRow, transparencyRow, row(Self.symbol("power"), Self.label(localized("Launch at Login")), loginSwitch)],
                 spacing: 10),
            buttons,
        ])
        cards.orientation = .vertical
        cards.spacing = Self.cardSpacing

        let root = Self.glassContainer(cards)
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            root.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            root.topAnchor.constraint(equalTo: topAnchor, constant: Self.margin),
            root.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.margin),
            buttons.widthAnchor.constraint(equalToConstant: Self.cardWidth),
            chart.heightAnchor.constraint(equalToConstant: 56),
        ])
        setFrameSize(fittingSize)
        chart.onSummaryChange = { [summary] in summary.stringValue = $0 }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The charted metric, remembered across launches.
    private var metric: Metric {
        get { Metric(rawValue: UserDefaults.standard.integer(forKey: "chartMetric")) ?? .memory }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "chartMetric") }
    }

    /// 0 is almost solid, 1 is as clear as text stays readable. Remembered across launches.
    private static var transparency: Double {
        get { min(max(UserDefaults.standard.object(forKey: "transparency") as? Double ?? 0.65, 0), 1) }
        set { UserDefaults.standard.set(newValue, forKey: "transparency") }
    }

    @objc private func changeTransparency() {
        Self.transparency = transparencySlider.doubleValue
        guard #available(macOS 26.0, *) else { return }
        let tint = Self.glassTint(transparency: Self.transparency)
        for case let glass as NSGlassEffectView in tinted { glass.tintColor = tint }
    }

    @objc private func selectMetric() {
        metric = Metric(rawValue: metricControl.selectedSegment) ?? .memory
        chart.update(history, metric)
    }

    func update(_ memory: MemorySnapshot, _ history: History, _ power: Battery?, _ top: [ProcessUsage]) {
        self.history = history
        chart.update(history, metric)
        percent.stringValue = "\(memory.percent)%"
        percent.textColor = memory.pressure.color ?? .labelColor
        used.stringValue = "\(Self.format(memory.used)) / \(Self.format(memory.total))"
        pressure.stringValue = String(format: localized("Pressure: %@"), memory.pressure.label)
        pressure.textColor = memory.pressure.color ?? .labelColor
        battery.stringValue = power?.text ?? "—"
        if let power {
            batteryIcon.image = NSImage(systemSymbolName: power.symbolName, accessibilityDescription: nil)
        }
        bar.fractions = [memory.app, memory.wired, memory.compressed].map { Double($0) / Double(memory.total) }
        app.stringValue = Self.format(memory.app)
        wired.stringValue = Self.format(memory.wired)
        compressed.stringValue = Self.format(memory.compressed)
        swap.stringValue = Self.format(memory.swapUsed)
        for (index, labels) in processes.enumerated() {
            let process = index < top.count ? top[index] : nil
            labels.name.stringValue = process?.name ?? "—"
            labels.value.stringValue = process.map { Self.format($0.footprint) } ?? ""
        }
    }

    static func format(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824
        return gb >= 1 ? String(format: "%.1f GB", gb) : String(format: "%.0f MB", gb * 1024)
    }

    // MARK: Building blocks

    /// The last view is pushed to the trailing edge.
    private func row(_ views: NSView...) -> NSStackView {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let row = NSStackView(views: views.dropLast() + [spacer, views[views.count - 1]])
        row.spacing = 6
        return row
    }

    private func part(_ name: String, _ value: NSTextField, shade: CGFloat?) -> NSView {
        let caption = NSStackView(views: [Self.caption(localized(name), size: 10)])
        caption.spacing = 4
        if let shade { caption.insertArrangedSubview(LegendDot(shade: shade), at: 0) }
        return Self.column([value, caption], .leading)
    }

    private static func column(_ views: [NSView], _ alignment: NSLayoutConstraint.Attribute) -> NSStackView {
        let column = NSStackView(views: views)
        column.orientation = .vertical
        column.alignment = alignment
        column.spacing = 2
        return column
    }

    private static func label(_ text: String = "", size: CGFloat = 12, weight: NSFont.Weight = .regular,
                              rounded: Bool = false) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        label.font = rounded
            ? font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
            : font
        label.lineBreakMode = .byTruncatingTail
        // Long process names give way, values do not.
        label.setContentCompressionResistancePriority(weight == .regular ? .defaultLow : .required, for: .horizontal)
        return label
    }

    private static func caption(_ text: String, size: CGFloat = 11) -> NSTextField {
        let caption = label(text, size: size)
        caption.textColor = captionColor
        caption.setContentCompressionResistancePriority(.required, for: .horizontal)
        return caption
    }

    private static func symbol(_ name: String) -> NSImageView {
        let view = NSImageView()
        view.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        view.symbolConfiguration = .init(pointSize: 12, weight: .medium)
        view.contentTintColor = .labelColor
        view.widthAnchor.constraint(equalToConstant: 20).isActive = true
        return view
    }

    // MARK: Glass (macOS 26), with a blurred background on older systems

    private func card(_ rows: [NSView], spacing: CGFloat) -> NSView {
        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.spacing = spacing
        stack.edgeInsets = NSEdgeInsets(top: 12, left: Self.padding, bottom: 12, right: Self.padding)
        for row in rows { row.widthAnchor.constraint(equalToConstant: Self.contentWidth).isActive = true }
        stack.widthAnchor.constraint(equalToConstant: Self.cardWidth).isActive = true
        return glass(stack, cornerRadius: 20)
    }

    private func glass(_ content: NSView, cornerRadius: CGFloat) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.tintColor = Self.glassTint(transparency: Self.transparency)
            glass.contentView = content
            tinted.append(glass)
            return glass
        }
        let blur = NSVisualEffectView()
        blur.material = .popover
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = cornerRadius
        blur.layer?.masksToBounds = true
        content.translatesAutoresizingMaskIntoConstraints = false
        blur.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: blur.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: blur.trailingAnchor),
            content.topAnchor.constraint(equalTo: blur.topAnchor),
            content.bottomAnchor.constraint(equalTo: blur.bottomAnchor),
        ])
        return blur
    }

    /// Lets the system render all cards in one pass.
    private static func glassContainer(_ content: NSView) -> NSView {
        guard #available(macOS 26.0, *) else { return content }
        let container = NSGlassEffectContainerView()
        container.contentView = content
        return container
    }

    private static func button(_ title: String) -> NSButton {
        let button = NSButton(title: title, target: nil, action: nil)
        button.isBordered = false  // its glass comes from glass(_:cornerRadius:)
        button.font = .systemFont(ofSize: 12, weight: .medium)
        button.contentTintColor = .labelColor  // not dimmed while another app is active
        button.heightAnchor.constraint(equalToConstant: buttonHeight).isActive = true
        return button
    }

    // MARK: Colors

    /// White text on a white page needs more help than black text on a dark one, so the
    /// dark tint is stronger and never fades out completely.
    private static func glassTint(transparency: Double) -> NSColor {
        let opacity = 1 - transparency
        return dynamicColor(light: .white.withAlphaComponent(opacity * opacity),
                            dark: NSColor(white: 0.12, alpha: 0.07 + 0.8 * opacity))
    }

    private static let selectionColor = dynamicColor(
        light: .black.withAlphaComponent(0.25), dark: .white.withAlphaComponent(0.25))

    /// Stronger than secondaryLabelColor, which is too faint on glass.
    private static let captionColor = dynamicColor(
        light: .black.withAlphaComponent(0.65), dark: .white.withAlphaComponent(0.75))

    /// Follows the appearance. Calling withAlphaComponent on a system color would not:
    /// it freezes the light or dark variant that is current at that moment.
    private static func dynamicColor(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light }
    }
}

extension MemoryPressure {
    /// nil means the default text color.
    var color: NSColor? {
        switch self {
        case .normal: return nil
        case .warning: return .systemOrange
        case .critical: return .systemRed
        }
    }
}
