import AppKit
import Foundation

struct SiteRule: Codable {
    let id: String
    let match: String
    let title: String
    let desc: String
    let icon: String?
    let color: String?
    let style: String?
    let cooldownSeconds: Double?
    let ttl: Double?
}

/// Optional Google Chrome active-tab URL watcher (0% CPU when Chrome is not frontmost).
/// Reads user-defined rules from `~/.config/mc-toast/sites.json` (hot-reloaded on edit).
/// Does nothing if no `sites.json` is configured.
final class BrowserWatcher {
    static let shared = BrowserWatcher()

    private let queue = DispatchQueue(label: "com.mc-toast.browser", qos: .utility)
    private let configPath = (NSHomeDirectory() as NSString).appendingPathComponent(".config/mc-toast/sites.json")

    private var enabled = true
    private var isChromeFrontmost = false
    private var pollTimer: DispatchSourceTimer?

    private var rules: [SiteRule] = []
    private var lastConfigMTime: Date? = nil
    private var lastMatchedRuleID: String? = nil
    private var lastFiredAt: [String: Date] = [:]

    func start() {
        reloadRulesIfNeeded()
        isChromeFrontmost = (NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.google.Chrome")

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self else { return }
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let isChrome = (app?.bundleIdentifier == "com.google.Chrome")
            self.queue.async {
                self.isChromeFrontmost = isChrome
                if isChrome { self.checkChromeURL() }
            }
        }

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 1.5, repeating: 1.5, leeway: .milliseconds(250))
        timer.setEventHandler { [weak self] in
            guard let self, self.enabled, self.isChromeFrontmost else { return }
            self.checkChromeURL()
        }
        timer.resume()
        pollTimer = timer
    }

    func setEnabled(_ on: Bool) {
        queue.async { [weak self] in
            self?.enabled = on
        }
    }

    private func reloadRulesIfNeeded() {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: configPath),
              let mtime = attrs[.modificationDate] as? Date else {
            rules = []
            lastConfigMTime = nil
            return
        }
        if lastConfigMTime == mtime { return }
        if let data = try? Data(contentsOf: URL(fileURLWithPath: configPath)),
           let parsed = try? JSONDecoder().decode([SiteRule].self, from: data) {
            rules = parsed
            lastConfigMTime = mtime
        }
    }

    private func queryChromeActiveURL() -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = [
            "-e",
            "if application \"Google Chrome\" is running then tell application \"Google Chrome\" to if (count of windows) > 0 then return URL of active tab of front window"
        ]
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice
        proc.standardInput = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return nil
        }
        guard proc.terminationStatus == 0 else { return nil }
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let url = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return url.isEmpty ? nil : url
    }

    private func checkChromeURL() {
        guard enabled else { return }
        reloadRulesIfNeeded()
        guard !rules.isEmpty else { return }
        guard let url = queryChromeActiveURL() else { return }

        let lowerURL = url.lowercased()
        guard let rule = rules.first(where: { lowerURL.contains($0.match.lowercased()) }) else {
            lastMatchedRuleID = nil
            return
        }

        if lastMatchedRuleID == rule.id { return }
        lastMatchedRuleID = rule.id

        let cooldown = rule.cooldownSeconds ?? 15.0
        let now = Date()
        if let prev = lastFiredAt[rule.id], now.timeIntervalSince(prev) < cooldown { return }
        lastFiredAt[rule.id] = now

        let ttlVal = rule.ttl ?? ToastManager.defaultTTL
        DispatchQueue.main.async {
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: rule.title,
                desc: rule.desc,
                icon: rule.icon ?? "diamond",
                color: rule.color ?? "purple",
                style: rule.style ?? "epic",
                tag: "site-\(rule.id)",
                sound: true,
                ttl: ttlVal
            ))
        }
    }
}
