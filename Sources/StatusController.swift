import AppKit
import ServiceManagement

final class StatusController: NSObject, NSApplicationDelegate {
    private static let interval: TimeInterval = 5

    private let sampler = MemorySampler()
    private let load = LoadSampler()
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var history = History()
    private var window: PanelWindow?
    private var panel: PanelView?
    private var timer: Timer?
    private var shown: (percent: Int, pressure: MemoryPressure)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.autosaveName = "H2Bar"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.sendAction(on: .leftMouseDown)

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(pause),
                           name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(resume),
                           name: NSWorkspace.screensDidWakeNotification, object: nil)
        resume()
    }

    // MARK: Sampling

    @objc private func resume() {
        guard timer == nil else { return }
        refresh(recording: true)
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            self?.refresh(recording: true)
        }
        timer.tolerance = 1  // lets the system coalesce wakeups
        RunLoop.main.add(timer, forMode: .common)  // also during event tracking
        self.timer = timer
    }

    @objc private func pause() {
        timer?.invalidate()
        timer = nil
        load.reset()
    }

    private func refresh(recording: Bool) {
        guard let memory = sampler.sample() else {
            shown = nil
            statusItem.button?.title = "--"
            return
        }
        if recording { history.append(memory, cpu: load.cpu(), gpu: load.gpu()) }
        if needsTitleUpdate(memory) {
            shown = (memory.percent, memory.pressure)
            showTitle("\(memory.percent)%", color: memory.pressure.color)
        }
        panel?.update(memory, history, Battery.current(), ProcessSampler.top(PanelView.processCount))
    }

    /// Redrawing the menu bar item is by far the largest cost of this app, so changes
    /// of up to one point are skipped. While the panel is open, both show the same number.
    private func needsTitleUpdate(_ memory: MemorySnapshot) -> Bool {
        guard let shown, shown.pressure == memory.pressure else { return true }
        if panel != nil { return shown.percent != memory.percent }
        return abs(memory.fraction * 100 - Double(shown.percent)) > 1
    }

    private func showTitle(_ text: String, color: NSColor?) {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        ]
        attributes[.foregroundColor] = color
        statusItem.button?.attributedTitle = NSAttributedString(string: text, attributes: attributes)
        statusItem.button?.setAccessibilityLabel("\(localized("Memory used")) \(text)")
    }

    // MARK: Panel

    @objc private func togglePanel() {
        if window == nil { openPanel() } else { closePanel() }
    }

    private func openPanel() {
        guard let button = statusItem.button else { return }
        let panel = PanelView(hasBattery: Battery.current() != nil)
        panel.loginSwitch.state = SMAppService.mainApp.status == .enabled ? .on : .off
        panel.loginSwitch.target = self
        panel.loginSwitch.action = #selector(toggleLogin)
        panel.monitorButton.target = self
        panel.monitorButton.action = #selector(openActivityMonitor)
        panel.quitButton.target = NSApp
        panel.quitButton.action = #selector(NSApplication.terminate)
        self.panel = panel
        refresh(recording: false)

        let window = PanelWindow(content: panel)
        window.onDismiss = { [weak self] in self?.closePanel() }
        window.show(below: button)
        self.window = window
    }

    private func closePanel() {
        window?.close()
        window = nil
        panel = nil
    }

    @objc private func openActivityMonitor() {
        closePanel()
        NSWorkspace.shared.open(
            URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
    }

    @objc private func toggleLogin() {
        do {
            switch SMAppService.mainApp.status {
            case .enabled:
                try SMAppService.mainApp.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try SMAppService.mainApp.register()
            }
        } catch {
            closePanel()
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
        panel?.loginSwitch.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
}
