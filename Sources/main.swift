import AppKit

if CommandLine.arguments.contains("--once") {
    // Command-line self-check: print one sample and exit.
    guard let memory = MemorySampler().sample() else {
        print("failed to read memory statistics")
        exit(1)
    }
    let format = PanelView.format
    print("used \(format(memory.used)) / \(format(memory.total)) (\(memory.percent)%), pressure \(memory.pressure)")
    print("app \(format(memory.app)), wired \(format(memory.wired)), compressed \(format(memory.compressed)), swap \(format(memory.swapUsed))")
    for process in ProcessSampler.top(PanelView.processCount) {
        print("\(format(process.footprint))\t\(process.name)")
    }
    exit(0)
}

let controller = StatusController()
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.delegate = controller
NSApplication.shared.run()
