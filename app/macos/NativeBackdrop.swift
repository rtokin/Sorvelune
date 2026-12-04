import AppKit
import Darwin

// Only window geometry is needed. Window titles and screen pixels are not used.
private struct ClientWindow {
    let number: Int
    let frame: NSRect
    let portraitIsAbove: Bool

    @MainActor
    static func front(of pid: pid_t, panelNumber: Int? = nil) -> ClientWindow? {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                      kCGNullWindowID) as? [[String: Any]],
              let originY = NSScreen.screens.first?.frame.maxY else { return nil }
        var portraitIsAbove = false
        for item in windows {
            if let panelNumber, (item[kCGWindowNumber as String] as? Int) == panelNumber {
                portraitIsAbove = true
                continue
            }
            guard (item[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid else { continue }
            guard let box = item[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = box["X"], let y = box["Y"], let w = box["Width"], let h = box["Height"],
                  w > 1, h > 1, let layer = item[kCGWindowLayer as String] as? Int,
                  let number = item[kCGWindowNumber as String] as? Int else { continue }
            if (item[kCGWindowAlpha as String] as? Double ?? 1) < 0.02 { continue }
            // Menus, floating dialogs, and small front windows do not get a portrait.
            if layer != 0 {
                if w > 60 && h > 30 { return nil }
                continue
            }
            guard w >= 640, h >= 390 else { return nil }
            return ClientWindow(number: number, frame: NSRect(x: x, y: originY - y - h, width: w, height: h),
                                portraitIsAbove: portraitIsAbove)
        }
        return nil
    }
}

private final class PortraitView: NSView {
    let artwork: NSImage
    init(_ artwork: NSImage) {
        self.artwork = artwork
        super.init(frame: .zero)
        setAccessibilityElement(false)
    }
    required init?(coder: NSCoder) { return nil }

    override func draw(_ dirtyRect: NSRect) {
        let w = bounds.width, h = bounds.height, image = artwork.size
        guard w > 0, h > 0, let context = NSGraphicsContext.current?.cgContext else { return }
        let scale = max(w / image.width, h / image.height)
        let sw = w / scale, sh = h / scale
        let sx = min(max(image.width * 0.77 - sw * 0.67, 0), image.width - sw)
        let sy = (image.height - sh) * 0.5
        let source = NSRect(x: sx, y: sy, width: sw, height: sh)
        context.saveGState()
        defer { context.restoreGState() }
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        artwork.draw(in: bounds, from: source, operation: .sourceOver, fraction: 1)
        if let fade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [CGColor(gray: 1, alpha: 0), CGColor(gray: 1, alpha: 1)] as CFArray,
                                 locations: [0, 1]) {
            context.saveGState()
            context.setBlendMode(.destinationIn)
            for (p, q) in [(CGPoint(x: 0, y: 0), CGPoint(x: w * 0.46, y: 0)),
                           (CGPoint(x: w, y: 0), CGPoint(x: w - 24, y: 0)),
                           (CGPoint(x: 0, y: h), CGPoint(x: 0, y: h - 36)),
                           (CGPoint(x: 0, y: 0), CGPoint(x: 0, y: min(64, h * 0.14)))] {
                context.drawLinearGradient(fade, start: p, end: q, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            context.restoreGState()
        }
        context.endTransparencyLayer()
    }
}

private final class PortraitPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
private final class Portrait {
    let panel: PortraitPanel
    var lastNumber = 0

    init(image: NSImage) {
        panel = PortraitPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: false)
        panel.isFloatingPanel = false
        panel.level = .normal
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = .clear
        panel.alphaValue = 0.16
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isExcludedFromWindowsMenu = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary, .moveToActiveSpace]
        panel.contentView = PortraitView(image)
    }

    func hide() {
        if panel.isVisible { panel.orderOut(nil) }
        lastNumber = 0
    }

    func followForeground(_ client: NSRunningApplication?) {
        guard let client else { hide(); return }
        follow(ClientWindow.front(of: client.processIdentifier, panelNumber: panel.windowNumber))
    }

    private func follow(_ window: ClientWindow?) {
        guard let window else { hide(); return }
        let r = window.frame
        let leftInset = max(204, r.width * 0.27)
        let frame = NSRect(x: r.minX + leftInset, y: r.minY + 82, width: r.width - leftInset - 9, height: r.height - 132)
        let moved = frame != panel.frame
        if moved { panel.setFrame(frame, display: true) }
        if moved || !panel.isVisible || lastNumber != window.number || !window.portraitIsAbove {
            panel.order(.above, relativeTo: window.number)
            lastNumber = window.number
        }
    }
}

private let app = NSApplication.shared
private let workspace = NSWorkspace.shared
private let exe = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
private let codexIdentifier = "com.openai.codex"

@MainActor
private func runPortrait(image: NSImage, path: String) {
    // Lock this installation, without creating any files in the user's profile.
    let fd = open(exe.path, O_RDONLY)
    guard fd >= 0 else { exit(1) }
    defer { close(fd) }
    guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { return }
    _ = app.setActivationPolicy(.accessory)
    let portrait = Portrait(image: image)
    let start = ProcessInfo.processInfo.systemUptime
    var seen = false
    func refresh() {
        var runningBinary = stat(), installedBinary = stat()
        guard fstat(fd, &runningBinary) == 0, stat(exe.path, &installedBinary) == 0,
              installedBinary.st_ino == runningBinary.st_ino, installedBinary.st_dev == runningBinary.st_dev,
              FileManager.default.fileExists(atPath: path) else { app.terminate(nil); return }
        if let active = workspace.frontmostApplication, active.bundleIdentifier == codexIdentifier {
            seen = true
            portrait.followForeground(active)
        } else {
            portrait.hide()
            if NSRunningApplication.runningApplications(withBundleIdentifier: codexIdentifier).isEmpty {
                if seen || ProcessInfo.processInfo.systemUptime - start > 30 { app.terminate(nil) }
            } else { seen = true }
        }
    }
    let notifications = workspace.notificationCenter
    let activate = notifications.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                             object: nil, queue: .main) { _ in MainActor.assumeIsolated { refresh() } }
    let space = notifications.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification,
                                          object: nil, queue: .main) { _ in MainActor.assumeIsolated { portrait.hide() } }
    let timer = Timer.scheduledTimer(withTimeInterval: 0.30, repeats: true) { _ in MainActor.assumeIsolated { refresh() } }
    timer.tolerance = 0.06
    app.run()
    timer.invalidate()
    notifications.removeObserver(activate)
    notifications.removeObserver(space)
}

@MainActor
private func fixture() {
    _ = app.setActivationPolicy(.regular)
    let window = NSWindow(contentRect: NSRect(x: 80, y: 90, width: 720, height: 440),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.backgroundColor = NSColor(srgbRed: 0.14, green: 0.12, blue: 0.16, alpha: 1)
    window.title = "Sorvelune portrait test"
    app.finishLaunching()
    window.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
    // An interrupted verification run must not leave the test window open.
    _ = Timer.scheduledTimer(withTimeInterval: 25, repeats: false) { _ in MainActor.assumeIsolated { app.terminate(nil) } }
    withExtendedLifetime(window) { app.run() }
}

private func check(_ condition: Bool, _ message: String) throws {
    if !condition { throw NSError(domain: "Sorvelune", code: 1, userInfo: [NSLocalizedDescriptionKey: message]) }
}

@MainActor
private func verify(_ image: NSImage) throws {
    _ = app.setActivationPolicy(.accessory)
    app.finishLaunching()
    let child = Process()
    child.executableURL = exe
    child.arguments = ["--fixture"]
    try child.run()
    defer { if child.isRunning { child.terminate() }; child.waitUntilExit() }
    let pid = child.processIdentifier
    let deadline = Date().addingTimeInterval(10)
    var target: ClientWindow?
    while Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.10))
        if workspace.frontmostApplication?.processIdentifier == pid, let found = ClientWindow.front(of: pid) {
            target = found; break
        }
    }
    guard let target else { try check(false, "Fixture did not get focus or its window geometry was unavailable."); return }
    let portrait = Portrait(image: image)
    portrait.followForeground(workspace.frontmostApplication)
    let panel = portrait.panel
    panel.displayIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.35))
    try check(panel.isVisible && target.frame.contains(panel.frame), "Portrait escaped the fixture bounds.")
    try check(!panel.canBecomeKey && !panel.canBecomeMain && panel.ignoresMouseEvents &&
              workspace.frontmostApplication?.processIdentifier == pid, "Portrait took focus.")
    let point = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
    try check(NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0) == target.number,
              "WindowServer did not pass the mouse hit to the fixture.")
    let frontToBack = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
    let ids = (frontToBack ?? []).compactMap { $0[kCGWindowNumber as String] as? Int }
    try check((ids.firstIndex(of: panel.windowNumber) ?? Int.max) < (ids.firstIndex(of: target.number) ?? 0),
              "Portrait was not above the fixture.")
    guard let view = panel.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)
    else { try check(false, "Portrait view could not render."); return }
    view.cacheDisplay(in: view.bounds, to: bitmap)
    let alpha = bitmap.colorAt(x: bitmap.pixelsWide * 3 / 4, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0
    try check(alpha > 0.65, "No artwork painted in the portrait area.")
    let edgeAlpha = bitmap.colorAt(x: 0, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 1
    try check(edgeAlpha < 0.15, "The portrait does not fade into the text column.")
    child.terminate()
    child.waitUntilExit()
    RunLoop.current.run(until: Date().addingTimeInterval(0.20))
    let foreground = workspace.frontmostApplication
    portrait.followForeground(foreground?.processIdentifier == pid ? foreground : nil)
    try check(!panel.isVisible, "Portrait remained on screen after closing the fixture.")
    print("Verified artwork drawing, native window order, mouse hit testing, focus and hide.")
}

MainActor.assumeIsolated {
    do {
        let args = Array(CommandLine.arguments.dropFirst())
        if args == ["--fixture"] { fixture() }
        else if args.count == 2, args[0] == "--verify", let image = NSImage(contentsOfFile: args[1]) { try verify(image) }
        else if args.count == 1, let image = NSImage(contentsOfFile: args[0]), image.size.width > 0, image.size.height > 0 {
            runPortrait(image: image, path: args[0])
        } else { exit(64) }
    } catch {
        FileHandle.standardError.write(Data(("Sorvelune: " + error.localizedDescription + "\n").utf8))
        exit(1)
    }
}
