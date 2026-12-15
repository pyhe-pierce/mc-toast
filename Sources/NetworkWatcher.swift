import Darwin
import Foundation
import Network

/// Watches macOS network connectivity + VPN/Proxy tunnel transitions:
/// 1. Native `NWPathMonitor` (0% CPU kernel event for instant Wi-Fi/Ethernet drops & VPN toggles).
/// 2. Lightweight non-blocking TCP reachability probe every 8s to 1.1.1.1:53 and 223.5.5.5:53
///    to catch "Wi-Fi connected but upstream internet dead".
final class NetworkWatcher {
    static let shared = NetworkWatcher()

    private let queue = DispatchQueue(label: "com.mc-toast.netwatch", qos: .utility)
    private var monitor: NWPathMonitor?
    private var probeTimer: DispatchSourceTimer?
    private var debounceWork: DispatchWorkItem?
    private var proxyDebounceWork: DispatchWorkItem?

    private var enabled = true
    private var interfaceSatisfied = true
    private var isCurrentlyOffline = false
    private var lastTunnelActive: Bool? = nil
    private var consecutiveProbeFails = 0
    private var hasSeenInitialPath = false

    func start() {
        queue.async { [weak self] in
            self?.setupMonitor()
            self?.setupProbeTimer()
        }
    }

    func setEnabled(_ on: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.enabled = on
            mcLog("NETWATCH enabled=\(on)")
            if !on {
                self.debounceWork?.cancel()
                self.proxyDebounceWork?.cancel()
                self.isCurrentlyOffline = false
                self.consecutiveProbeFails = 0
            }
        }
    }

    private func setupMonitor() {
        let m = NWPathMonitor()
        m.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let satisfied = (path.status == .satisfied)
            let tunnelActive = path.usesInterfaceType(.other)
            self.interfaceSatisfied = satisfied

            if !self.hasSeenInitialPath {
                self.hasSeenInitialPath = true
                self.lastTunnelActive = tunnelActive
                if !satisfied {
                    self.scheduleOfflineAlert(reason: "Disconnected · No network")
                }
                return
            }

            if !satisfied {
                self.proxyDebounceWork?.cancel()
                self.scheduleOfflineAlert(reason: "Disconnected · Network offline")
            } else {
                self.debounceWork?.cancel()
                self.consecutiveProbeFails = 0
                if self.isCurrentlyOffline {
                    self.lastTunnelActive = tunnelActive
                    self.checkUpstreamAndRecover()
                } else if let prev = self.lastTunnelActive, prev != tunnelActive {
                    self.lastTunnelActive = tunnelActive
                    self.scheduleProxyAlert(active: tunnelActive)
                }
            }
        }
        m.start(queue: queue)
        monitor = m
    }

    private func setupProbeTimer() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 8.0, repeating: 8.0, leeway: .seconds(1))
        t.setEventHandler { [weak self] in
            guard let self, self.enabled, self.interfaceSatisfied else { return }
            if self.probeInternet() {
                self.consecutiveProbeFails = 0
                if self.isCurrentlyOffline {
                    self.transitionToOnline()
                }
            } else {
                self.consecutiveProbeFails += 1
                if self.consecutiveProbeFails >= 2 && !self.isCurrentlyOffline {
                    self.transitionToOffline(reason: "Timed out · No internet access")
                }
            }
        }
        t.resume()
        probeTimer = t
    }

    private func scheduleOfflineAlert(reason: String) {
        guard enabled else { return }
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.enabled, !self.interfaceSatisfied else { return }
            if !self.isCurrentlyOffline {
                self.transitionToOffline(reason: reason)
            }
        }
        debounceWork = work
        queue.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    private func scheduleProxyAlert(active: Bool) {
        guard enabled else { return }
        proxyDebounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.enabled, self.interfaceSatisfied, !self.isCurrentlyOffline else { return }
            DispatchQueue.main.async {
                if active {
                    ToastManager.shared.show(ToastPayload(
                        action: "show",
                        title: "Entered The Nether",
                        desc: "VPN / Proxy tunnel active",
                        icon: "ender_pearl",
                        color: "purple",
                        style: "epic",
                        tag: "network-tunnel",
                        sound: true,
                        ttl: ToastManager.defaultTTL
                    ))
                } else {
                    ToastManager.shared.show(ToastPayload(
                        action: "show",
                        title: "Back to Overworld",
                        desc: "Direct network connection",
                        icon: "oak_sapling",
                        color: "green",
                        style: "normal",
                        tag: "network-tunnel",
                        sound: true,
                        ttl: ToastManager.defaultTTL
                    ))
                }
            }
        }
        proxyDebounceWork = work
        queue.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    private func checkUpstreamAndRecover() {
        queue.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.enabled, self.interfaceSatisfied else { return }
            if self.probeInternet() {
                self.transitionToOnline()
            }
        }
    }

    private func transitionToOffline(reason: String) {
        isCurrentlyOffline = true
        DispatchQueue.main.async {
            ToastManager.shared.dismiss(tag: "network-online")
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: "Connection Lost",
                desc: reason,
                icon: "barrier",
                color: "red",
                style: "error",
                tag: "network-offline",
                sound: true,
                ttl: ToastManager.defaultTTL
            ))
        }
    }

    private func transitionToOnline() {
        isCurrentlyOffline = false
        DispatchQueue.main.async {
            ToastManager.shared.dismiss(tag: "network-offline")
            ToastManager.shared.show(ToastPayload(
                action: "show",
                title: "Back Online!",
                desc: "Internet connection restored",
                icon: "emerald",
                color: "green",
                style: "success",
                tag: "network-online",
                sound: true,
                ttl: ToastManager.defaultTTL
            ))
        }
    }

    private func probeInternet() -> Bool {
        if tcpConnectCheck(ip: "1.1.1.1", port: 53, timeoutMs: 1800) { return true }
        if tcpConnectCheck(ip: "223.5.5.5", port: 53, timeoutMs: 1800) { return true }
        return false
    }

    private func tcpConnectCheck(ip: String, port: UInt16, timeoutMs: Int32) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        let flags = fcntl(fd, F_GETFL, 0)
        _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        guard inet_pton(AF_INET, ip, &addr.sin_addr) == 1 else { return false }

        let rc = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sptr in
                Darwin.connect(fd, sptr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        if rc == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
        let prc = Darwin.poll(&pfd, 1, timeoutMs)
        guard prc > 0 else { return false }

        var soError: Int32 = 0
        var len = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(fd, SOL_SOCKET, SO_ERROR, &soError, &len)
        return soError == 0
    }
}
