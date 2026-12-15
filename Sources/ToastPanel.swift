import AppKit
import QuartzCore

struct ToastPayload: Codable {
    var action: String?   // "show" (default), "clear", "quit", "ping", "netwatch", "syswatch", "dailywatch", "browserwatch", "extrawatch"
    var title: String?
    var desc: String?
    var icon: String?
    var color: String?
    var style: String?    // "normal", "error", "epic", "success", "gold"
    var tag: String?      // optional deduplication tag
    var sound: Bool?
    var ttl: Double?      // auto-dismiss seconds (default 6.0; <= 0 means pinned until x clicked)
    var enabled: Bool?    // for watcher toggles
}

func mcLog(_ msg: String) {
    let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(msg)\n"
    let path = "/tmp/mc-toast.log"
    if let data = line.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: path),
           let fh = FileHandle(forWritingAtPath: path) {
            fh.seekToEndOfFile()
            fh.write(data)
            fh.closeFile()
        } else {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}

final class ToastContentView: NSView {
    private let rendered: RenderedToast
    private let onClose: () -> Void
    private let onCloseAll: () -> Void
    private var isHoveringClose = false
    private var trackingAreaRef: NSTrackingArea?

    init(rendered: RenderedToast, onClose: @escaping () -> Void, onCloseAll: @escaping () -> Void) {
        self.rendered = rendered
        self.onClose = onClose
        self.onCloseAll = onCloseAll
        let size = NSSize(
            width: CGFloat(rendered.logicalWidth) * rendered.scale,
            height: CGFloat(rendered.logicalHeight) * rendered.scale
        )
        super.init(frame: NSRect(origin: .zero, size: size))
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isOpaque: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        let img = isHoveringClose ? rendered.hoverCloseImage : rendered.normalImage
        ctx.draw(img, in: bounds)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingAreaRef {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    private func updateHover(at point: NSPoint) {
        let hit = rendered.closeRectPoints.contains(point)
        if hit != isHoveringClose {
            isHoveringClose = hit
            needsDisplay = true
            if hit {
                NSCursor.pointingHand.set()
            } else {
                NSCursor.arrow.set()
            }
        }
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        updateHover(at: pt)
    }

    override func mouseEntered(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        updateHover(at: pt)
    }

    override func mouseExited(with event: NSEvent) {
        if isHoveringClose {
            isHoveringClose = false
            needsDisplay = true
            NSCursor.arrow.set()
        }
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if rendered.closeRectPoints.contains(pt) {
            NSCursor.arrow.set()
            onClose()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        let dismissItem = NSMenuItem(title: "Dismiss", action: #selector(handleDismiss), keyEquivalent: "")
        dismissItem.target = self
        let dismissAllItem = NSMenuItem(title: "Dismiss All", action: #selector(handleDismissAll), keyEquivalent: "")
        dismissAllItem.target = self
        menu.addItem(dismissItem)
        menu.addItem(dismissAllItem)
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func handleDismiss() { onClose() }
    @objc private func handleDismissAll() { onCloseAll() }
}

final class ToastPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class ToastManager {
    static let shared = ToastManager()
    static let defaultTTL: Double = 6.0

    private struct Entry {
        let id: UUID
        let tag: String?
        let panel: ToastPanel
        let width: CGFloat
        let height: CGFloat
    }

    private var entries: [Entry] = []
    private let rightMargin: CGFloat = 14.0
    private let topMargin: CGFloat = 12.0
    private let stackGap: CGFloat = 6.0

    private func targetScreen() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        if let hit = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
            return hit
        }
        return NSScreen.screens.first ?? NSScreen.main!
    }

    private func slotOrigin(index: Int, width: CGFloat, height: CGFloat, on screen: NSScreen) -> NSPoint {
        let vf = screen.visibleFrame
        let x = vf.maxX - width - rightMargin
        var y = vf.maxY - topMargin - height
        for i in 0..<index {
            y -= (entries[i].height + stackGap)
        }
        return NSPoint(x: x, y: y)
    }

    func hasTag(_ tag: String) -> Bool {
        return entries.contains { $0.tag == tag }
    }

    func dismiss(tag: String) {
        let matching = entries.filter { $0.tag == tag }.map { $0.id }
        for id in matching {
            dismiss(id: id, fadeOut: false)
        }
    }

    func show(_ payload: ToastPayload) {
        let style = (payload.style ?? "normal").lowercased()
        let defaultIcon: String
        let defaultColor: String
        switch style {
        case "error":   defaultIcon = "barrier";     defaultColor = "red"
        case "epic":    defaultIcon = "nether_star"; defaultColor = "purple"
        case "success": defaultIcon = "emerald";     defaultColor = "green"
        case "gold":    defaultIcon = "gold_ingot";  defaultColor = "gold"
        default:        defaultIcon = "diamond";     defaultColor = "yellow"
        }

        let title = payload.title ?? (style == "error" ? "Connection Lost" : "Advancement Made!")
        let desc = payload.desc ?? ""
        let icon = payload.icon ?? defaultIcon
        let color = payload.color ?? defaultColor
        let playSound = payload.sound ?? true
        let ttl = payload.ttl ?? ToastManager.defaultTTL

        if let tag = payload.tag, !tag.isEmpty, hasTag(tag) {
            dismiss(tag: tag)
        }

        guard let rendered = PixelRenderer.render(
            title: title,
            desc: desc,
            icon: icon,
            colorName: color,
            style: style
        ) else {
            mcLog("ERROR: PixelRenderer.render returned nil")
            return
        }

        let screen = targetScreen()
        let w = CGFloat(rendered.logicalWidth) * rendered.scale
        let h = CGFloat(rendered.logicalHeight) * rendered.scale
        let id = UUID()

        let targetOrigin = slotOrigin(index: entries.count, width: w, height: h, on: screen)
        let targetFrame = NSRect(origin: targetOrigin, size: NSSize(width: w, height: h))
        let startFrame = NSRect(x: targetOrigin.x + 48.0, y: targetOrigin.y, width: w, height: h)

        mcLog("SHOW '\(title)' | '\(desc)' icon=\(icon) color=\(color) style=\(style) ttl=\(ttl)")

        let panel = ToastPanel(contentRect: startFrame)
        let view = ToastContentView(
            rendered: rendered,
            onClose: { [weak self] in self?.dismiss(id: id, fadeOut: false) },
            onCloseAll: { [weak self] in self?.dismissAll() }
        )
        panel.contentView = view
        panel.alphaValue = 0.0
        panel.setFrame(startFrame, display: true)
        panel.orderFrontRegardless()

        entries.append(Entry(id: id, tag: payload.tag, panel: panel, width: w, height: h))

        if playSound {
            let (_, resolvedKind) = PixelRenderer.resolveColor(color)
            let chimeKind: String
            switch style {
            case "error":   chimeKind = "error"
            case "epic":    chimeKind = "challenge"
            case "success": chimeKind = "goal"
            default:        chimeKind = resolvedKind
            }
            ChimePlayer.shared.play(kind: chimeKind)
        }

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            panel.animator().setFrame(targetFrame, display: true)
            panel.animator().alphaValue = 1.0
        }, completionHandler: {
            panel.setFrame(targetFrame, display: true)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
        })

        // Default 6-second smooth fade-out (pass ttl <= 0 or --pin to stay forever)
        if ttl > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + ttl) { [weak self] in
                self?.dismiss(id: id, fadeOut: true)
            }
        }
    }

    func dismiss(id: UUID, fadeOut: Bool = false) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        let entry = entries.remove(at: idx)
        let slideDelta: CGFloat = fadeOut ? 18.0 : 48.0
        let duration: TimeInterval = fadeOut ? 0.42 : 0.18
        let exitFrame = NSRect(x: entry.panel.frame.origin.x + slideDelta, y: entry.panel.frame.origin.y, width: entry.width, height: entry.height)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: fadeOut ? .easeInEaseOut : .easeIn)
            entry.panel.animator().setFrame(exitFrame, display: true)
            entry.panel.animator().alphaValue = 0.0
        }, completionHandler: {
            entry.panel.orderOut(nil)
            entry.panel.close()
        })

        reflow()
    }

    func dismissAll() {
        let copy = entries
        entries.removeAll()
        for entry in copy {
            let exitFrame = NSRect(x: entry.panel.frame.origin.x + 48.0, y: entry.panel.frame.origin.y, width: entry.width, height: entry.height)
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                entry.panel.animator().setFrame(exitFrame, display: true)
                entry.panel.animator().alphaValue = 0.0
            }, completionHandler: {
                entry.panel.orderOut(nil)
                entry.panel.close()
            })
        }
    }

    private func reflow() {
        let screen = targetScreen()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            for (i, entry) in entries.enumerated() {
                let target = slotOrigin(index: i, width: entry.width, height: entry.height, on: screen)
                let rect = NSRect(origin: target, size: NSSize(width: entry.width, height: entry.height))
                entry.panel.animator().setFrame(rect, display: true)
            }
        }
    }
}
