import AppKit
import CoreAudio
import Foundation
import IOKit.ps

/// Native zero-polling macOS Hardware & System HUD Watcher:
/// 1. Battery Health (IOKit.ps): Low Health (<=20%), Critical Health (<=10%), Charging, Full HP (100%)
/// 2. Audio / Bluetooth Output Gear (CoreAudio): Equipped! (AirPods, headphones, external speakers)
/// 3. External Display Connect/Disconnect (NSScreen): New Dimension! / Returned to Overworld
/// 4. External USB / Removable Drive Mounted (NSWorkspace): Loot Found!
final class SystemWatcher {
    static let shared = SystemWatcher()

    private var enabled = true
    private var powerRunLoopSource: CFRunLoopSource?
    private var lastOnAC: Bool? = nil
    private var alertedLow20 = false
    private var alertedCrit10 = false
    private var alertedFull100 = false
    private var lastAudioDeviceID: AudioDeviceID = 0
    private var lastScreenCount: Int = 0

    func start() {
        setupBatteryWatcher()
        setupAudioWatcher()
        setupDisplayWatcher()
        setupDriveWatcher()
    }

    func setEnabled(_ on: Bool) {
        enabled = on
    }

    private func setupBatteryWatcher() {
        readBattery(initial: true)
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        if let src = IOPSNotificationCreateRunLoopSource({ rawCtx in
            guard let rawCtx else { return }
            let watcher = Unmanaged<SystemWatcher>.fromOpaque(rawCtx).takeUnretainedValue()
            watcher.readBattery(initial: false)
        }, ctx)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
            powerRunLoopSource = src
        }
    }

    private func readBattery(initial: Bool) {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              let first = list.first,
              let desc = IOPSGetPowerSourceDescription(blob, first)?.takeUnretainedValue() as? [String: Any] else {
            return
        }

        let capacity = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
        let maxCap = max(1, desc[kIOPSMaxCapacityKey] as? Int ?? 100)
        let pct = min(100, max(0, (capacity * 100) / maxCap))
        let powerState = desc[kIOPSPowerSourceStateKey] as? String ?? ""
        let onAC = (powerState == kIOPSACPowerValue)
        let isCharged = (desc[kIOPSIsChargedKey] as? Bool ?? false) || (onAC && pct >= 100)

        if initial {
            lastOnAC = onAC
            if !onAC && pct <= 20 { alertedLow20 = true }
            if !onAC && pct <= 10 { alertedCrit10 = true }
            if isCharged { alertedFull100 = true }
            return
        }

        guard enabled else { return }

        if let prevAC = lastOnAC, prevAC != onAC {
            lastOnAC = onAC
            if onAC {
                alertedLow20 = false
                alertedCrit10 = false
                DispatchQueue.main.async {
                    ToastManager.shared.dismiss(tag: "battery-low")
                    if !isCharged {
                        ToastManager.shared.show(ToastPayload(
                            action: "show",
                            title: "Charging",
                            desc: "Power connected (\(pct)%)",
                            icon: "torch",
                            color: "gold",
                            style: "gold",
                            tag: "battery-charge",
                            sound: true,
                            ttl: ToastManager.defaultTTL
                        ))
                    }
                }
            } else {
                alertedFull100 = false
                DispatchQueue.main.async {
                    ToastManager.shared.dismiss(tag: "battery-charge")
                    ToastManager.shared.dismiss(tag: "battery-full")
                }
            }
        } else {
            lastOnAC = onAC
        }

        if !onAC && pct <= 10 && !alertedCrit10 {
            alertedCrit10 = true
            alertedLow20 = true
            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Critical Health!",
                    desc: "Battery at \(pct)% · Save your work!",
                    icon: "barrier",
                    color: "red",
                    style: "error",
                    tag: "battery-low",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
            return
        }

        if !onAC && pct <= 20 && !alertedLow20 {
            alertedLow20 = true
            DispatchQueue.main.async {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Low Health!",
                    desc: "Battery at \(pct)% · Plug in soon",
                    icon: "heart",
                    color: "red",
                    style: "error",
                    tag: "battery-low",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
            return
        }

        if onAC && isCharged && !alertedFull100 {
            alertedFull100 = true
            DispatchQueue.main.async {
                ToastManager.shared.dismiss(tag: "battery-charge")
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Full HP Restored!",
                    desc: "Battery 100% · Ready to unplug",
                    icon: "gapple",
                    color: "green",
                    style: "success",
                    tag: "battery-full",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    private func currentDefaultOutputDevice() -> (id: AudioDeviceID, name: String)? {
        var deviceID: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let st = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID
        )
        guard st == noErr, deviceID != 0 else { return nil }

        var unmanagedName: Unmanaged<CFString>? = nil
        var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var nameAddr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let nst = AudioObjectGetPropertyData(deviceID, &nameAddr, 0, nil, &nameSize, &unmanagedName)
        let name = (nst == noErr) ? ((unmanagedName?.takeRetainedValue() as String?) ?? "Audio Device") : "Audio Device"
        return (deviceID, name)
    }

    private func isBuiltInOrVirtualAudio(_ name: String) -> Bool {
        let lower = name.lowercased()
        let skip = ["macbook", "built-in", "internal", "blackhole", "loopback", "virtual", "zoom", "teams", "aggregate"]
        return skip.contains { lower.contains($0) }
    }

    private func setupAudioWatcher() {
        if let cur = currentDefaultOutputDevice() {
            lastAudioDeviceID = cur.id
        }
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &addr,
            DispatchQueue.main
        ) { [weak self] _, _ in
            guard let self, self.enabled else { return }
            guard let dev = self.currentDefaultOutputDevice(), dev.id != self.lastAudioDeviceID else { return }
            self.lastAudioDeviceID = dev.id
            if self.isBuiltInOrVirtualAudio(dev.name) { return }
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: "Equipped!",
                desc: dev.name,
                icon: "diamond_helmet",
                color: "cyan",
                style: "normal",
                tag: "audio-equip",
                sound: false,
                ttl: ToastManager.defaultTTL
            ))
        }
    }

    private func setupDisplayWatcher() {
        lastScreenCount = NSScreen.screens.count
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.enabled else { return }
            let count = NSScreen.screens.count
            guard count != self.lastScreenCount else { return }
            let added = count > self.lastScreenCount
            self.lastScreenCount = count

            if added {
                let extra = NSScreen.screens.last
                let w = Int(extra?.frame.width ?? 0)
                let h = Int(extra?.frame.height ?? 0)
                let res = (w > 0 && h > 0) ? "Display connected (\(w)x\(h))" : "External display connected"
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "New Dimension!",
                    desc: res,
                    icon: "ender_pearl",
                    color: "purple",
                    style: "epic",
                    tag: "display-change",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            } else {
                ToastManager.shared.show(ToastPayload(
                    action: "show",
                    title: "Returned to Overworld",
                    desc: "External display disconnected",
                    icon: "compass",
                    color: "yellow",
                    style: "normal",
                    tag: "display-change",
                    sound: true,
                    ttl: ToastManager.defaultTTL
                ))
            }
        }
    }

    private func setupDriveWatcher() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, self.enabled else { return }
            guard let url = note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else { return }
            let vals = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeIsRemovableKey, .volumeIsEjectableKey, .volumeIsInternalKey])
            let isRemovable = vals?.volumeIsRemovable ?? false
            let isEjectable = vals?.volumeIsEjectable ?? false
            let isInternal = vals?.volumeIsInternal ?? true
            guard isRemovable || isEjectable || !isInternal else { return }

            let name = vals?.volumeName ?? url.lastPathComponent
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: "Loot Found!",
                desc: "Mounted: \(name)",
                icon: "gold_ingot",
                color: "gold",
                style: "gold",
                tag: "drive-mount",
                sound: true,
                ttl: ToastManager.defaultTTL
            ))
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didUnmountNotification,
            object: nil,
            queue: .main
        ) { _ in
            ToastManager.shared.dismiss(tag: "drive-mount")
        }
    }
}
