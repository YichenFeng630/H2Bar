import AppKit

/// Borderless, transparent window below the menu bar item. Only the cards of its
/// content view are visible. Showing it does not activate the app.
final class PanelWindow: NSPanel {
    /// Called on Escape or when the user turns to something else.
    var onDismiss: (() -> Void)?

    private var anchor = NSRect.zero
    private var clickMonitor: Any?
    private var spaceObserver: Any?

    init(content: NSView) {
        super.init(contentRect: content.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        contentView = content
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .popUpMenu
        animationBehavior = .none
        collectionBehavior = [.fullScreenAuxiliary, .transient, .ignoresCycle]
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    func show(below button: NSStatusBarButton) {
        guard let item = button.window?.convertToScreen(button.convert(button.bounds, to: nil)),
              let screen = button.window?.screen ?? NSScreen.main else { return }
        anchor = item
        let area = screen.visibleFrame
        let x = min(max(anchor.midX - frame.width / 2, area.minX), area.maxX - frame.width)
        setFrameOrigin(NSPoint(x: x, y: anchor.minY - frame.height))
        makeKeyAndOrderFront(nil)

        clickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.dismissUnlessOverItem() }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) {
                [weak self] _ in self?.onDismiss?()
            }
    }

    /// Clicks on the menu bar item are left to its action, which toggles the panel.
    private func dismissUnlessOverItem() {
        if !anchor.contains(NSEvent.mouseLocation) { onDismiss?() }
    }

    override func resignKey() {
        super.resignKey()
        dismissUnlessOverItem()
    }

    override func close() {
        onDismiss = nil  // closing resigns key, which must not dismiss again
        clickMonitor.map(NSEvent.removeMonitor)
        clickMonitor = nil
        spaceObserver.map(NSWorkspace.shared.notificationCenter.removeObserver)
        spaceObserver = nil
        super.close()
    }

    override func cancelOperation(_ sender: Any?) { onDismiss?() }
}
