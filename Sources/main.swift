import AppKit
import Darwin
import Foundation

let SOCKET_PATH = "/tmp/mc-toast.sock"
let DROP_DIR = "/tmp/mc-toast-drop"
let PID_PATH = "/tmp/mc-toast.pid"

func makeSockAddr(_ path: String) -> sockaddr_un {
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let pathBytes = Array(path.utf8)
    let maxLen = MemoryLayout.size(ofValue: addr.sun_path) - 1
    withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
        ptr.withMemoryRebound(to: CChar.self, capacity: maxLen + 1) { cptr in
            for i in 0..<min(pathBytes.count, maxLen) {
                cptr[i] = CChar(bitPattern: pathBytes[i])
            }
            cptr[min(pathBytes.count, maxLen)] = 0
        }
    }
    return addr
}

enum SendResult {
    case sent
    case noDaemon
    case permissionDenied
}

func sendViaSocket(_ data: Data) -> SendResult {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return .noDaemon }
    defer { close(fd) }

    var tv = timeval(tv_sec: 1, tv_usec: 500_000)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

    var addr = makeSockAddr(SOCKET_PATH)
    let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
    let rc = withUnsafePointer(to: &addr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sptr in
            Darwin.connect(fd, sptr, addrLen)
        }
    }

    if rc != 0 {
        if errno == EPERM || errno == EACCES { return .permissionDenied }
        return .noDaemon
    }

    var packet = data
    packet.append(0x0A)
    let wrote = packet.withUnsafeBytes { rawBuf -> Int in
        guard let base = rawBuf.baseAddress else { return -1 }
        return Darwin.write(fd, base, packet.count)
    }
    guard wrote == packet.count else { return .noDaemon }

    shutdown(fd, SHUT_WR)
    var ack = [UInt8](repeating: 0, count: 16)
    let n = Darwin.read(fd, &ack, ack.count)
    if n > 0, let reply = String(bytes: ack[0..<n], encoding: .utf8), reply.hasPrefix("OK") {
        return .sent
    }
    return .noDaemon
}

func sendViaDropFile(_ data: Data) -> Bool {
    let fm = FileManager.default
    try? fm.createDirectory(atPath: DROP_DIR, withIntermediateDirectories: true)
    let tmpPath = "\(DROP_DIR)/.\(UUID().uuidString).tmp"
    let finalPath = "\(DROP_DIR)/\(UUID().uuidString).json"
    do {
        try data.write(to: URL(fileURLWithPath: tmpPath))
        try fm.moveItem(atPath: tmpPath, toPath: finalPath)
        return true
    } catch {
        return false
    }
}

func isDaemonAlive() -> Bool {
    guard let str = try? String(contentsOfFile: PID_PATH, encoding: .utf8),
          let pid = pid_t(str.trimmingCharacters(in: .whitespacesAndNewlines)),
          pid > 0 else { return false }
    return kill(pid, 0) == 0 || errno == EPERM
}

final class DaemonDelegate: NSObject, NSApplicationDelegate {
    private var serverFD: Int32 = -1
    private var dropTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        mcLog("DAEMON STARTED pid=\(getpid()) screens=\(NSScreen.screens.count)")
        try? "\(getpid())\n".write(toFile: PID_PATH, atomically: true, encoding: .utf8)
        try? FileManager.default.createDirectory(atPath: DROP_DIR, withIntermediateDirectories: true)

        startSocketServer()
        startDropWatcher()
        NetworkWatcher.shared.start()
        SystemWatcher.shared.start()
        DailyWatcher.shared.start()
        BrowserWatcher.shared.start()
        ExtraWatcher.shared.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if serverFD >= 0 { close(serverFD) }
        unlink(SOCKET_PATH)
        unlink(PID_PATH)
    }

    private func handlePayloadData(_ data: Data) {
        guard let payload = try? JSONDecoder().decode(ToastPayload.self, from: data) else { return }
        DispatchQueue.main.async {
            switch payload.action ?? "show" {
            case "ping":
                break
            case "netwatch":
                NetworkWatcher.shared.setEnabled(payload.enabled ?? true)
            case "syswatch":
                SystemWatcher.shared.setEnabled(payload.enabled ?? true)
            case "dailywatch":
                DailyWatcher.shared.setEnabled(payload.enabled ?? true)
            case "browserwatch":
                BrowserWatcher.shared.setEnabled(payload.enabled ?? true)
            case "extrawatch":
                ExtraWatcher.shared.setEnabled(payload.enabled ?? true)
            case "clear":
                ToastManager.shared.dismissAll()
            case "quit":
                ToastManager.shared.dismissAll()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    NSApp.terminate(nil)
                }
            default:
                ToastManager.shared.show(payload)
            }
        }
    }

    private func startSocketServer() {
        unlink(SOCKET_PATH)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        serverFD = fd

        var addr = makeSockAddr(SOCKET_PATH)
        let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindRC = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sptr in
                Darwin.bind(fd, sptr, addrLen)
            }
        }
        guard bindRC == 0 else {
            close(fd)
            serverFD = -1
            return
        }
        chmod(SOCKET_PATH, 0o666)
        listen(fd, 16)

        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            while true {
                let clientFD = Darwin.accept(fd, nil, nil)
                if clientFD < 0 { break }
                var collected = Data()
                var buf = [UInt8](repeating: 0, count: 4096)
                while true {
                    let n = Darwin.read(clientFD, &buf, buf.count)
                    if n <= 0 { break }
                    collected.append(contentsOf: buf[0..<n])
                    if collected.contains(0x0A) { break }
                }
                let ok = "OK\n".data(using: .utf8)!
                ok.withUnsafeBytes { raw in
                    if let base = raw.baseAddress { _ = Darwin.write(clientFD, base, ok.count) }
                }
                close(clientFD)
                if !collected.isEmpty {
                    self?.handlePayloadData(collected)
                }
            }
        }
    }

    private func startDropWatcher() {
        dropTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            let fm = FileManager.default
            guard let files = try? fm.contentsOfDirectory(atPath: DROP_DIR) else { return }
            for name in files.sorted() where name.hasSuffix(".json") {
                let full = "\(DROP_DIR)/\(name)"
                if let data = try? Data(contentsOf: URL(fileURLWithPath: full)) {
                    try? fm.removeItem(atPath: full)
                    self?.handlePayloadData(data)
                }
            }
        }
    }
}

private var retainedDelegate: DaemonDelegate?

func runDaemon() {
    signal(SIGPIPE, SIG_IGN)
    if let oldStr = try? String(contentsOfFile: PID_PATH, encoding: .utf8),
       let oldPid = pid_t(oldStr.trimmingCharacters(in: .whitespacesAndNewlines)),
       oldPid > 0, oldPid != getpid() {
        _ = kill(oldPid, SIGTERM)
        usleep(120_000)
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = DaemonDelegate()
    retainedDelegate = delegate
    app.delegate = delegate
    withExtendedLifetime(delegate) {
        app.run()
    }
}

func spawnDetachedDaemon() {
    let exeURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
    let maybeBundle1 = exeURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let maybeBundle2 = exeURL.deletingLastPathComponent().appendingPathComponent("MCToast.app")
    let userAppsBundle = URL(fileURLWithPath: (NSHomeDirectory() as NSString).appendingPathComponent("Applications/MCToast.app"))

    let bundlePath: String?
    if maybeBundle1.pathExtension == "app" && FileManager.default.fileExists(atPath: maybeBundle1.path) {
        bundlePath = maybeBundle1.path
    } else if FileManager.default.fileExists(atPath: maybeBundle2.path) {
        bundlePath = maybeBundle2.path
    } else if FileManager.default.fileExists(atPath: userAppsBundle.path) {
        bundlePath = userAppsBundle.path
    } else {
        bundlePath = nil
    }

    if let appPath = bundlePath {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        proc.arguments = ["-g", "-a", appPath, "--args", "--daemon"]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()
        return
    }

    let proc = Process()
    proc.executableURL = exeURL
    proc.arguments = ["--daemon"]
    proc.standardInput = FileHandle.nullDevice
    proc.standardOutput = FileHandle.nullDevice
    proc.standardError = FileHandle.nullDevice
    try? proc.run()
}

func printHelp() {
    print("""
    mc-toast — Pixel-exact Minecraft 1.21.1 Advancement HUD for macOS

    USAGE:
      mc-toast <title> [desc] [options]
      mc-toast --title <text> --desc <text> --icon <name|path.png> --color <name|#hex>

    OPTIONS:
      -t, --title <text>       Achievement title (colored top line)
      -d, --desc <text>        Achievement description (white second line)
      -i, --icon <icon>        Built-in icon name or path to a PNG (default by style)
      -c, --color <color>      yellow|task, purple|challenge, cyan|goal, green, red, gold, white, or #RRGGBB
          --style <mode>       normal (gray), error (crimson), epic (purple), success (green), gold
          --error / --epic / --success / --gold   Style shorthand flags
          --ttl <seconds>      Auto-dismiss fade-out duration in seconds (default: 6)
          --pin, --sticky      Stay pinned until manually closed via pixel 'x' (same as --ttl 0)
      -s, --silent             Do not play chime sound (--no-sound)
          --net-watch on|off   Toggle network & VPN watcher (default: on)
          --sys-watch on|off   Toggle battery/audio/display/drive HUD (default: on)
          --daily-watch on|off Toggle downloads/trash/wake triggers (default: on)
          --browser-watch on|off Toggle Chrome site triggers (~/.config/mc-toast/sites.json)
          --extra-watch on|off   Toggle crash/thermal/memory/disk/theme/devport triggers (default: on)
          --test-offline       Preview the network disconnect error popup
          --list-icons         List all 36 built-in 16x16 icons
          --ping               Check whether the background overlay daemon is running
          --clear              Dismiss all visible toasts
          --quit               Stop the background overlay daemon
          --render-test <png>  Render toast to a 2x PNG file
      -h, --help               Show this help
    """)
}

func printIcons() {
    print("Built-in 16x16 Icons (\(SpritesData.all.count)):")
    for sp in SpritesData.all {
        let padded = sp.key.padding(toLength: 18, withPad: " ", startingAt: 0)
        print("  \(padded) \(sp.name)")
    }
    print("\nCustom: pass any local .png path to --icon")
}

func saveTestPNG(payload: ToastPayload, path: String) -> Bool {
    guard let rendered = PixelRenderer.render(
        title: payload.title ?? "Advancement Made!",
        desc: payload.desc ?? "",
        icon: payload.icon ?? "diamond",
        colorName: payload.color ?? "yellow",
        style: payload.style ?? "normal"
    ) else { return false }

    let w = rendered.logicalWidth * 2
    let h = rendered.logicalHeight * 2
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: w,
        pixelsHigh: h,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    ctx.cgContext.interpolationQuality = .none
    ctx.cgContext.draw(rendered.normalImage, in: CGRect(x: 0, y: 0, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()

    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    do {
        try png.write(to: URL(fileURLWithPath: path))
        return true
    } catch {
        return false
    }
}

let args = Array(CommandLine.arguments.dropFirst())
let launchedAsAppBundle = CommandLine.arguments[0].contains("MCToast.app/Contents/MacOS/MCToast")
if args.contains("--daemon") || (launchedAsAppBundle && args.isEmpty) {
    runDaemon()
    exit(0)
}

if args.isEmpty || args.contains("-h") || args.contains("--help") {
    printHelp()
    exit(0)
}

if args.contains("--list-icons") {
    printIcons()
    exit(0)
}

var payload = ToastPayload(action: "show", title: nil, desc: nil, icon: nil, color: nil, style: "normal", tag: nil, sound: true, ttl: ToastManager.defaultTTL, enabled: nil)
var positionals: [String] = []
var renderTestPath: String? = nil

var idx = 0
while idx < args.count {
    let a = args[idx]
    switch a {
    case "-t", "--title":
        idx += 1; if idx < args.count { payload.title = args[idx] }
    case "-d", "--desc", "--description", "--subtitle":
        idx += 1; if idx < args.count { payload.desc = args[idx] }
    case "-i", "--icon":
        idx += 1; if idx < args.count { payload.icon = args[idx] }
    case "-c", "--color", "--tier":
        idx += 1; if idx < args.count { payload.color = args[idx] }
    case "--style":
        idx += 1; if idx < args.count { payload.style = args[idx] }
    case "--error":   payload.style = "error"
    case "--epic":    payload.style = "epic"
    case "--success": payload.style = "success"
    case "--gold":    payload.style = "gold"
    case "--ttl":
        idx += 1; if idx < args.count, let v = Double(args[idx]) { payload.ttl = v }
    case "--pin", "--sticky":
        payload.ttl = 0
    case "--tag":
        idx += 1; if idx < args.count { payload.tag = args[idx] }
    case "--net-watch":
        idx += 1; payload.action = "netwatch"
        payload.enabled = (idx < args.count) ? ["on","true","1","yes"].contains(args[idx].lowercased()) : true
    case "--sys-watch":
        idx += 1; payload.action = "syswatch"
        payload.enabled = (idx < args.count) ? ["on","true","1","yes"].contains(args[idx].lowercased()) : true
    case "--daily-watch":
        idx += 1; payload.action = "dailywatch"
        payload.enabled = (idx < args.count) ? ["on","true","1","yes"].contains(args[idx].lowercased()) : true
    case "--browser-watch":
        idx += 1; payload.action = "browserwatch"
        payload.enabled = (idx < args.count) ? ["on","true","1","yes"].contains(args[idx].lowercased()) : true
    case "--extra-watch":
        idx += 1; payload.action = "extrawatch"
        payload.enabled = (idx < args.count) ? ["on","true","1","yes"].contains(args[idx].lowercased()) : true
    case "--test-offline":
        payload.action = "show"
        payload.title = "Connection Lost"
        payload.desc = "Disconnected · Network offline"
        payload.icon = "barrier"
        payload.color = "red"
        payload.style = "error"
        payload.tag = "network-offline"
    case "-s", "--silent", "--no-sound":
        payload.sound = false
    case "--clear": payload.action = "clear"
    case "--quit":  payload.action = "quit"
    case "--ping":  payload.action = "ping"
    case "--render-test":
        idx += 1; if idx < args.count { renderTestPath = args[idx] }
    default:
        if !a.hasPrefix("-") { positionals.append(a) }
    }
    idx += 1
}

if payload.action == "show" {
    if payload.title == nil, let first = positionals.first { payload.title = first }
    if payload.desc == nil, positionals.count >= 2 { payload.desc = positionals[1] }
    let st = (payload.style ?? "normal").lowercased()
    if payload.title == nil { payload.title = (st == "error") ? "Connection Lost" : "Advancement Made!" }
    if payload.icon == nil {
        switch st {
        case "error":   payload.icon = "barrier"
        case "epic":    payload.icon = "nether_star"
        case "success": payload.icon = "emerald"
        case "gold":    payload.icon = "gold_ingot"
        default:        payload.icon = "diamond"
        }
    }
    if payload.color == nil {
        switch st {
        case "error":   payload.color = "red"
        case "epic":    payload.color = "purple"
        case "success": payload.color = "green"
        case "gold":    payload.color = "gold"
        default:        payload.color = "yellow"
        }
    }
}

if let outPng = renderTestPath {
    if saveTestPNG(payload: payload, path: outPng) {
        print("Saved: \(outPng)")
        exit(0)
    } else {
        fputs("mc-toast: failed to render PNG\n", stderr)
        exit(1)
    }
}

guard let jsonData = try? JSONEncoder().encode(payload) else {
    fputs("mc-toast: failed to encode payload\n", stderr)
    exit(1)
}

if payload.action == "ping" {
    if sendViaSocket(jsonData) == .sent {
        print("OK: daemon alive")
        exit(0)
    } else if isDaemonAlive() {
        print("OK: daemon alive (via drop dir)")
        exit(0)
    } else {
        print("OFFLINE")
        exit(1)
    }
}

let firstTry = sendViaSocket(jsonData)
switch firstTry {
case .sent:
    exit(0)
case .permissionDenied:
    if sendViaDropFile(jsonData) { exit(0) }
    fputs("mc-toast: socket blocked and drop directory unavailable\n", stderr)
    exit(1)
case .noDaemon:
    if isDaemonAlive() && sendViaDropFile(jsonData) { exit(0) }
    if payload.action == "quit" || payload.action == "clear" { exit(0) }
    spawnDetachedDaemon()
    for _ in 0..<50 {
        usleep(50_000)
        if sendViaSocket(jsonData) == .sent { exit(0) }
    }
    if isDaemonAlive() && sendViaDropFile(jsonData) { exit(0) }
    fputs("mc-toast: could not reach overlay daemon. Launch MCToast.app once: open -g MCToast.app\n", stderr)
    exit(1)
}
