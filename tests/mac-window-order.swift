import AppKit

guard CommandLine.arguments.count == 2, let helper = Int(CommandLine.arguments[1]) else { exit(64) }
guard let client = NSWorkspace.shared.frontmostApplication,
      let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                              kCGNullWindowID) as? [[String: Any]] else { exit(1) }
let pid = Int(client.processIdentifier)
let ids = windows.compactMap { window -> Int? in
    guard let layer = window[kCGWindowLayer as String] as? Int, layer == 0,
          let rect = window[kCGWindowBounds as String] as? [String: CGFloat],
          (rect["Width"] ?? 0) > 160, (rect["Height"] ?? 0) > 150 else { return nil }
    return window[kCGWindowOwnerPID as String] as? Int
}
if client.bundleIdentifier == "com.openai.codex",
   let helperIndex = ids.firstIndex(of: helper), let clientIndex = ids.firstIndex(of: pid),
   helperIndex < clientIndex {
    print("Found Sorvelune above the active official app.")
    exit(0)
}
print("Foreground bundle: \(client.bundleIdentifier ?? "none"); client layer \(ids.contains(pid)), portrait layer \(ids.contains(helper)).")
exit(1)
