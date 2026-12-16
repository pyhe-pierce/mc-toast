import AppKit
import Darwin
import Foundation

/// Additional zero-permission native macOS triggers (6s smooth fade-out):
/// 1. App Crash Reporter (`~/Library/Logs/DiagnosticReports`): "Wasted! · <App> crashed"
/// 2. Thermal State (`ProcessInfo.thermalState`): "Hot Stuff!" <-> "Cooled Down!"
/// 3. Memory Pressure (`DispatchSource.makeMemoryPressureSource`): "Inventory Full!"
/// 4. Low Disk Space (`/` < 15 GB): "No Room Left!"
/// 5. Dark / Light Mode (`AppleInterfaceThemeChangedNotification`): "Night Falls" <-> "Dawn Breaks"
/// 6. Midnight New Day (`NSCalendarDayChanged`): "New Day · Day XXX"
/// 7. Local Dev Server Ports (`3000, 5173, 8000, 8080, 8787`): "Portal Opened! · localhost:<port> is live"
final class ExtraWatcher {
    static let shared = ExtraWatcher()

    private let queue = DispatchQueue(label: "com.mc-toast.extra", qos: .utility)
    private var enabled = true

    // 1. Crash reports
    private var crashFD: Int32 = -1
    private var crashSource: DispatchSourceFileSystemObject?
    private var knownCrashes: Set<String> = []
    private var crashDebounce: DispatchWorkItem?
    private let crashDir = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Logs/DiagnosticReports")

    // 2. Thermal state
    private var wasOverheating = false

    // 3. Memory pressure
    private var memorySource: DispatchSourceMemoryPressure?
    private var lastMemoryAlert: Date? = nil

    // 4. Disk space
    private var diskTimer: DispatchSourceTimer?
    private var alertedLowDisk = false

    // 5. Appearance
    private var lastIsDark: Bool? = nil

    // 7. Local dev ports
    private let devPorts: [UInt16] = [3000, 5173, 8000, 8080, 8787]
    private var activeDevPorts: Set<UInt16> = []
    private var portTimer: DispatchSourceTimer?

    func start() {
        setupCrashWatcher()
        setupThermalWatcher()
        setupMemoryWatcher()
        setupDiskWatcher()
        setupAppearanceWatcher()
        setupMidnightWatcher()
        setupDevPortWatcher()
        mcLog("EXTRAWATCH started (crash + thermal + memory + disk + theme + midnight + devports)")
    }

    func setEnabled(_ on: Bool) {
        queue.async { [weak self] in
            self?.enabled = on
            mcLog("EXTRAWATCH enabled=\(on)")
        }
    }

    // =========================================================================
    // 1. APP CRASH REPORTER ("Wasted!")
    // =========================================================================
    private func setupCrashWatcher() {
        guard let initial = try? FileManager.default.contentsOfDirectory(atPath: crashDir) else { return }
        knownCrashes = Set(initial)

        let fd = open(crashDir, O_EVTONLY)
        guard fd >= 0 else { return }
        crashFD = fd

        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: queue)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            self.crashDebounce?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.scanCrashes() }
            self.crashDebounce = work
            self.queue.asyncAfter(deadline: .now() + 0.6, execute: work)
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        crashSource = src
    }

    private func scanCrashes() {
        guard let currentList = try? FileManager.default.contentsOfDirectory(atPath: crashDir) else { return }
        let currentSet = Set(currentList)
        let added = currentSet.subtracting(knownCrashes)
        knownCrashes = currentSet
        guard enabled else { return }

        let ignoredPrefixes = ["excuserfault", "excresource", "jetsam", "analytics", "stacks", "retired", "panic", "sysdiagnose", "com.apple.", "mdworker", "spotlight", "cloudd", "bird", "cfprefsd", "diagnostic"]
        let ignoredSubstrings = ["viewservice", "xpcservice", "helper", "daemon", "agent", "extension", "service"]

        for name in added.sorted() {
            let lower = name.lowercased()
            guard lower.hasSuffix(".ips") || lower.hasSuffix(".crash") else { continue }
            if lower.hasPrefix(".") { continue }
            if ignoredPrefixes.contains(where: { lower.hasPrefix($0) || lower.contains($0) }) { continue }

            let fullPath = (crashDir as NSString).appendingPathComponent(name)
            var displayApp = name.components(separatedBy: "-").first ?? name

            // For macOS IPS v2 files, parse the JSON header (first line) and ONLY report true crashes (bug_type == "309")
            if lower.hasSuffix(".ips"),
               let content = try? String(contentsOfFile: fullPath, encoding: .utf8),
               let firstLine = content.components(separatedBy: .newlines).first,
               let headerData = firstLine.data(using: .utf8),
               let header = try? JSONSerialization.jsonObject(with: headerData) as? [String: Any] {
                if let bugType = header["bug_type"] as? String, bugType != "309" {
                    continue // Skip non-crash diagnostics (ExcUserFault, ExcResource, etc.)
                }
                if let appName = header["app_name"] as? String, !appName.isEmpty {
                    displayApp = appName
                }
            }

            let lowerApp = displayApp.lowercased()
            if ignoredSubstrings.contains(where: { lowerApp.contains($0) }) { continue }
            // Skip lowercase unix daemons ending in 'd' (e.g. nsurlsessiond, coreaudiod)
            if displayApp == lowerApp && displayApp.hasSuffix("d") && displayApp.count > 4 { continue }

            let cleanApp = String(displayApp.unicodeScalars.filter { $0.value >= 32 && $0.value <= 126 })
            let label = cleanApp.isEmpty ? "An app" : String(cleanApp.prefix(22))
            mcLog("EXTRAWATCH CRASH file='\(name)' app='\(label)'")

            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Wasted!",
                    desc: "\(label) crashed",
                    icon: "bone",
                    color: "red",
                    style: "error",
                    tag: "crash-\(label.lowercased())",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
            break // at most 1 toast per burst
        }
    }

    // =========================================================================
    // 2. THERMAL THROTTLE ("Hot Stuff!" <-> "Cooled Down!")
    // =========================================================================
    private func setupThermalWatcher() {
        let cur = ProcessInfo.processInfo.thermalState
        wasOverheating = (cur == .serious || cur == .critical)

        NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.enabled else { return }
            let state = ProcessInfo.processInfo.thermalState
            let hot = (state == .serious || state == .critical)
            if hot && !self.wasOverheating {
                self.wasOverheating = true
                let desc = (state == .critical) ? "Thermal critical · Throttling!" : "Mac is running hot!"
                mcLog("EXTRAWATCH THERMAL hot state=\(state.rawValue)")
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Hot Stuff!",
                    desc: desc,
                    icon: "lava_bucket",
                    color: "red",
                    style: "error",
                    tag: "sys-thermal",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            } else if !hot && self.wasOverheating {
                self.wasOverheating = false
                mcLog("EXTRAWATCH THERMAL cooled state=\(state.rawValue)")
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Cooled Down!",
                    desc: "Thermals back to normal",
                    icon: "diamond",
                    color: "cyan",
                    style: "normal",
                    tag: "sys-thermal",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    // =========================================================================
    // 3. MEMORY PRESSURE ("Inventory Full!")
    // =========================================================================
    private func setupMemoryWatcher() {
        let src = DispatchSource.makeMemoryPressureSource(eventMask: [.critical], queue: queue)
        src.setEventHandler { [weak self] in
            guard let self, self.enabled else { return }
            let now = Date()
            if let prev = self.lastMemoryAlert, now.timeIntervalSince(prev) < 600 { return }
            self.lastMemoryAlert = now
            mcLog("EXTRAWATCH MEMORY critical pressure")
            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Inventory Full!",
                    desc: "Memory pressure is critical",
                    icon: "bundle",
                    color: "red",
                    style: "error",
                    tag: "sys-memory",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
        src.resume()
        memorySource = src
    }

    // =========================================================================
    // 4. LOW DISK SPACE ("No Room Left!")
    // =========================================================================
    private func setupDiskWatcher() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 20.0, repeating: 900.0, leeway: .seconds(30))
        timer.setEventHandler { [weak self] in
            guard let self, self.enabled else { return }
            let url = URL(fileURLWithPath: "/")
            guard let vals = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
                  let bytes = vals.volumeAvailableCapacityForImportantUsage else { return }
            let gb = Double(bytes) / 1_000_000_000.0
            if gb < 15.0 && !self.alertedLowDisk {
                self.alertedLowDisk = true
                let fmt = String(format: "%.1f", gb)
                mcLog("EXTRAWATCH DISK low=\(fmt)GB")
                DispatchQueue.main.async {
                    ToastManager.shared.show(ToastPayload(
                        action: "show",
                        title: "No Room Left!",
                        desc: "Only \(fmt) GB disk space left",
                        icon: "barrier",
                        color: "red",
                        style: "error",
                        tag: "sys-disk",
                        sound: true,
                        ttl: ToastManager.defaultTTL
                    ))
                }
            } else if gb >= 20.0 && self.alertedLowDisk {
                self.alertedLowDisk = false
                DispatchQueue.main.async {
                    ToastManager.shared.dismiss(tag: "sys-disk")
                }
            }
        }
        timer.resume()
        diskTimer = timer
    }

    // =========================================================================
    // 5. DARK / LIGHT MODE ("Night Falls" <-> "Dawn Breaks")
    // =========================================================================
    private func currentIsDarkMode() -> Bool {
        let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        return style?.lowercased() == "dark"
    }

    private func setupAppearanceWatcher() {
        lastIsDark = currentIsDarkMode()
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.enabled else { return }
            let dark = self.currentIsDarkMode()
            guard dark != self.lastIsDark else { return }
            self.lastIsDark = dark
            mcLog("EXTRAWATCH THEME dark=\(dark)")
            if dark {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Night Falls",
                    desc: "Dark Mode enabled",
                    icon: "moon",
                    color: "purple",
                    style: "epic",
                    tag: "sys-theme",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            } else {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Dawn Breaks",
                    desc: "Light Mode enabled",
                    icon: "clock",
                    color: "gold",
                    style: "gold",
                    tag: "sys-theme",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    // =========================================================================
    // 6. MIDNIGHT NEW DAY ("New Day · Day XXX")
    // =========================================================================
    private func setupMidnightWatcher() {
        NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.enabled else { return }
            let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
            mcLog("EXTRAWATCH MIDNIGHT day=\(dayOfYear)")
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: "New Day · Day \(dayOfYear)",
                desc: "Midnight reached · get some rest!",
                icon: "moon",
                color: "gold",
                style: "gold",
                tag: "sys-day",
                sound: true,
                ttl: ToastManager.defaultTTL
            ))
        }
    }

    // =========================================================================
    // 7. LOCAL DEV SERVER PORTS ("Portal Opened!")
    // =========================================================================
    private func isLocalPortOpen(_ port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr)

        let rc = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sptr in
                Darwin.connect(fd, sptr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if rc == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let prc = Darwin.poll(&pfd, 1, 80)
        guard prc > 0 else { return false }
        var soError: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &soError, &len)
        return soError == 0
    }

    private func setupDevPortWatcher() {
        // Seed currently open ports silently so we only notify on newly started servers
        for p in devPorts {
            if isLocalPortOpen(p) { activeDevPorts.insert(p) }
        }

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 4.0, repeating: 4.0, leeway: .milliseconds(500))
        timer.setEventHandler { [weak self] in
            guard let self, self.enabled else { return }
            for p in self.devPorts {
                let openNow = self.isLocalPortOpen(p)
                if openNow && !self.activeDevPorts.contains(p) {
                    self.activeDevPorts.insert(p)
                    mcLog("EXTRAWATCH PORT opened localhost:\(p)")
                    DispatchQueue.main.async {
                        ToastManager.shared.show(ToastPayload(
                            action: "show",
                            title: "Portal Opened!",
                            desc: "localhost:\(p) is live",
                            icon: "ender_pearl",
                            color: "green",
                            style: "success",
                            tag: "dev-port-\(p)",
                            sound: true,
                            ttl: ToastManager.defaultTTL
                        ))
                    }
                } else if !openNow && self.activeDevPorts.contains(p) {
                    self.activeDevPorts.remove(p)
                    DispatchQueue.main.async {
                        ToastManager.shared.dismiss(tag: "dev-port-\(p)")
                    }
                }
            }
        }
        timer.resume()
        portTimer = timer
    }
}
