import AppKit
import Darwin
import Foundation

/// Native zero-polling macOS Daily RPG Triggers (6s smooth fade-out):
/// 1. Downloads Completed (`~/Downloads`): "Loot Acquired!" with file-type-matched MC icon
/// 2. Trash Emptied (`~/.Trash`): "Into the Void!" with official Lava Bucket icon
/// 3. Wake / Morning Respawn (`NSWorkspace.didWakeNotification`): "Respawned!" after long sleep
final class DailyWatcher {
    static let shared = DailyWatcher()

    private let queue = DispatchQueue(label: "com.mc-toast.daily", qos: .utility)
    private var enabled = true

    private var downloadsFD: Int32 = -1
    private var downloadsSource: DispatchSourceFileSystemObject?
    private var knownDownloads: Set<String> = []
    private var downloadsDebounce: DispatchWorkItem?
    private let downloadsDir = (NSHomeDirectory() as NSString).appendingPathComponent("Downloads")

    private var trashFD: Int32 = -1
    private var trashSource: DispatchSourceFileSystemObject?
    private var lastTrashCount: Int = 0
    private var trashDebounce: DispatchWorkItem?
    private let trashDir = (NSHomeDirectory() as NSString).appendingPathComponent(".Trash")

    private var sleepStartDate: Date? = nil

    func start() {
        setupDownloadsWatcher()
        setupTrashWatcher()
        setupSleepWakeWatcher()
    }

    func setEnabled(_ on: Bool) {
        queue.async { [weak self] in
            self?.enabled = on
        }
    }

    private func isIgnoredDownload(_ name: String) -> Bool {
        if name.hasPrefix(".") { return true }
        let lower = name.lowercased()
        let tempExts = [".crdownload", ".download", ".part", ".tmp", ".opdownload", ".partial", ".filepart"]
        return tempExts.contains { lower.hasSuffix($0) }
    }

    private func iconForExtension(_ ext: String) -> String {
        switch ext.lowercased() {
        case "pdf": return "enchanted_book"
        case "doc", "docx", "txt", "md", "rtf", "epub", "pages": return "writable_book"
        case "zip", "tar", "gz", "tgz", "bz2", "xz", "7z", "rar", "dmg", "pkg": return "bundle"
        case "png", "jpg", "jpeg", "webp", "gif", "svg", "heic", "tiff", "psd", "ai": return "painting"
        case "mp4", "mov", "mkv", "avi", "webm", "mp3", "wav", "m4a", "flac", "aac": return "music_disc"
        case "py", "js", "ts", "tsx", "jsx", "swift", "c", "cpp", "rs", "go", "html", "css", "json", "csv", "xlsx": return "laptop"
        default: return "paper"
        }
    }

    private func formatBytes(_ size: Int64) -> String {
        if size <= 0 { return "" }
        if size < 1024 { return "\(size) B" }
        let kb = Double(size) / 1024.0
        if kb < 1024.0 { return String(format: "%.0f KB", kb) }
        let mb = kb / 1024.0
        if mb < 1024.0 { return String(format: "%.1f MB", mb) }
        return String(format: "%.2f GB", mb / 1024.0)
    }

    private func asciiSafeDownloadDesc(name: String, ext: String, sizeStr: String) -> String {
        let isPureASCII = name.unicodeScalars.allSatisfy { $0.value >= 32 && $0.value <= 126 }
        let suffix = sizeStr.isEmpty ? "" : " (\(sizeStr))"
        if isPureASCII {
            let maxBase = max(12, 34 - suffix.count)
            let clipped = name.count > maxBase ? String(name.prefix(maxBase - 3)) + "..." : name
            return "\(clipped)\(suffix)"
        } else {
            let extLabel = ext.isEmpty ? "file" : ".\(ext.lowercased()) file"
            return "Saved \(extLabel)\(suffix)"
        }
    }

    private func setupDownloadsWatcher() {
        guard let initial = try? FileManager.default.contentsOfDirectory(atPath: downloadsDir) else { return }
        knownDownloads = Set(initial)

        let fd = open(downloadsDir, O_EVTONLY)
        guard fd >= 0 else { return }
        downloadsFD = fd

        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: queue)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            self.downloadsDebounce?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.scanDownloads() }
            self.downloadsDebounce = work
            self.queue.asyncAfter(deadline: .now() + 0.7, execute: work)
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        downloadsSource = src
    }

    private func scanDownloads() {
        guard let currentList = try? FileManager.default.contentsOfDirectory(atPath: downloadsDir) else { return }
        let currentSet = Set(currentList)
        let added = currentSet.subtracting(knownDownloads)
        knownDownloads = currentSet
        guard enabled else { return }

        let completed = added.filter { !isIgnoredDownload($0) }.sorted()
        guard !completed.isEmpty else { return }

        if completed.count > 2 {
            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Loot Acquired!",
                    desc: "\(completed.count) new items in Downloads",
                    icon: "bundle",
                    color: "gold",
                    style: "gold",
                    tag: "daily-download",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
            return
        }

        for name in completed {
            let fullPath = (downloadsDir as NSString).appendingPathComponent(name)
            let attrs = try? FileManager.default.attributesOfItem(atPath: fullPath)
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let ext = (name as NSString).pathExtension
            let icon = iconForExtension(ext)
            let desc = asciiSafeDownloadDesc(name: name, ext: ext, sizeStr: formatBytes(size))

            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Loot Acquired!",
                    desc: desc,
                    icon: icon,
                    color: "gold",
                    style: "gold",
                    tag: nil,
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    private func visibleTrashCount() -> Int? {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: trashDir) else { return nil }
        return items.filter { $0 != ".DS_Store" }.count
    }

    private func setupTrashWatcher() {
        guard let initialCount = visibleTrashCount() else { return }
        lastTrashCount = initialCount

        let fd = open(trashDir, O_EVTONLY)
        guard fd >= 0 else { return }
        trashFD = fd

        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: queue)
        src.setEventHandler { [weak self] in
            guard let self else { return }
            self.trashDebounce?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.scanTrash() }
            self.trashDebounce = work
            self.queue.asyncAfter(deadline: .now() + 0.5, execute: work)
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        trashSource = src
    }

    private func scanTrash() {
        guard let count = visibleTrashCount() else { return }
        let prev = lastTrashCount
        lastTrashCount = count
        guard enabled else { return }
        if prev > 0 && count == 0 {
            let itemWord = (prev == 1) ? "1 item burned" : "\(prev) items burned"
            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Into the Void!",
                    desc: "Trash emptied · \(itemWord)",
                    icon: "lava_bucket",
                    color: "gold",
                    style: "gold",
                    tag: "daily-trash",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    private func setupSleepWakeWatcher() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.sleepStartDate = Date()
        }
        nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.enabled, let sleptAt = self.sleepStartDate else { return }
            self.sleepStartDate = nil
            let elapsed = Date().timeIntervalSince(sleptAt)
            let mins = Int(elapsed / 60.0)
            let hours = mins / 60
            let remMins = mins % 60

            if elapsed >= 3.0 * 3600.0 {
                let hourOfDay = Calendar.current.component(.hour, from: Date())
                let greeting = hourOfDay < 12 ? "Good morning!" : (hourOfDay < 18 ? "Good afternoon!" : "Good evening!")
                let durStr = remMins > 0 ? "\(hours)h \(remMins)m" : "\(hours)h"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    ToastManager.shared.show(ToastPayload(
                        action: "show",
                        title: "Respawned!",
                        desc: "\(greeting) Slept \(durStr)",
                        icon: "clock",
                        color: "gold",
                        style: "gold",
                        tag: "daily-wake",
                        sound: true,
                        ttl: ToastManager.defaultTTL
                    ))
                }
            } else if elapsed >= 15.0 * 60.0 {
                let durStr = hours > 0 ? "\(hours)h \(remMins)m" : "\(mins)m"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    ToastManager.shared.show(ToastPayload(
                        action: "show",
                        title: "Welcome Back!",
                        desc: "Away for \(durStr)",
                        icon: "compass",
                        color: "yellow",
                        style: "normal",
                        tag: "daily-wake",
                        sound: true,
                        ttl: ToastManager.defaultTTL
                    ))
                }
            }
        }
    }
}
