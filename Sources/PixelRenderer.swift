import AppKit
import CoreGraphics
import Foundation

struct RGBA {
    let r: UInt8
    let g: UInt8
    let b: UInt8
    let a: UInt8

    init(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 255) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let val = UInt32(s, radix: 16) else { return nil }
        self.r = UInt8((val >> 16) & 0xFF)
        self.g = UInt8((val >> 8) & 0xFF)
        self.b = UInt8(val & 0xFF)
        self.a = 255
    }

    // Authentic Minecraft Java FontRenderer drop shadow = (color & 0xFCFCFC) >> 2
    var mcShadow: RGBA {
        RGBA(r / 4, g / 4, b / 4, 255)
    }
}

struct RenderedToast {
    let normalImage: CGImage
    let hoverCloseImage: CGImage
    let logicalWidth: Int
    let logicalHeight: Int
    let scale: CGFloat
    let closeRectPoints: CGRect
}

enum PixelRenderer {
    static let displayScale: CGFloat = 2.0

    // Canonical Mojangles 5x7 / 5x8 proportional bitmap font (switch compiles in <1s vs dict literal)
    static func glyph(for ch: Character) -> [String] {
        switch ch {
        case "A": return ["01110","10001","10001","11111","10001","10001","10001"]
        case "B": return ["11110","10001","10001","11110","10001","10001","11110"]
        case "C": return ["01110","10001","10000","10000","10000","10001","01110"]
        case "D": return ["11100","10010","10001","10001","10001","10010","11100"]
        case "E": return ["11111","10000","10000","11110","10000","10000","11111"]
        case "F": return ["11111","10000","10000","11110","10000","10000","10000"]
        case "G": return ["01110","10001","10000","10011","10001","10001","01111"]
        case "H": return ["10001","10001","10001","11111","10001","10001","10001"]
        case "I": return ["111","010","010","010","010","010","111"]
        case "J": return ["00111","00010","00010","00010","10010","10010","01100"]
        case "K": return ["10001","10010","10100","11000","10100","10010","10001"]
        case "L": return ["10000","10000","10000","10000","10000","10000","11111"]
        case "M": return ["10001","11011","10101","10101","10001","10001","10001"]
        case "N": return ["10001","11001","10101","10011","10001","10001","10001"]
        case "O": return ["01110","10001","10001","10001","10001","10001","01110"]
        case "P": return ["11110","10001","10001","11110","10000","10000","10000"]
        case "Q": return ["01110","10001","10001","10001","10101","10010","01101"]
        case "R": return ["11110","10001","10001","11110","10100","10010","10001"]
        case "S": return ["01111","10000","10000","01110","00001","00001","11110"]
        case "T": return ["11111","00100","00100","00100","00100","00100","00100"]
        case "U": return ["10001","10001","10001","10001","10001","10001","01110"]
        case "V": return ["10001","10001","10001","10001","10001","01010","00100"]
        case "W": return ["10001","10001","10001","10101","10101","11011","10001"]
        case "X": return ["10001","10001","01010","00100","01010","10001","10001"]
        case "Y": return ["10001","10001","01010","00100","00100","00100","00100"]
        case "Z": return ["11111","00001","00010","00100","01000","10000","11111"]

        case "a": return ["00000","00000","01110","00001","01111","10001","01111"]
        case "b": return ["10000","10000","11110","10001","10001","10001","11110"]
        case "c": return ["00000","00000","01111","10000","10000","10000","01111"]
        case "d": return ["00001","00001","01111","10001","10001","10001","01111"]
        case "e": return ["00000","00000","01110","10001","11111","10000","01110"]
        case "f": return ["0011","0100","1111","0100","0100","0100","0100"]
        case "g": return ["00000","00000","01111","10001","10001","01111","00001","01110"]
        case "h": return ["10000","10000","10110","11001","10001","10001","10001"]
        case "i": return ["1","0","1","1","1","1","1"]
        case "j": return ["0001","0000","0001","0001","0001","1001","1001","0110"]
        case "k": return ["1000","1000","1001","1010","1100","1010","1001"]
        case "l": return ["10","10","10","10","10","10","01"]
        case "m": return ["00000","00000","11010","10101","10101","10101","10001"]
        case "n": return ["00000","00000","10110","11001","10001","10001","10001"]
        case "o": return ["00000","00000","01110","10001","10001","10001","01110"]
        case "p": return ["00000","00000","11110","10001","10001","11110","10000","10000"]
        case "q": return ["00000","00000","01111","10001","10001","01111","00001","00001"]
        case "r": return ["00000","00000","10110","11001","10000","10000","10000"]
        case "s": return ["00000","00000","01111","10000","01110","00001","11110"]
        case "t": return ["010","010","111","010","010","010","001"]
        case "u": return ["00000","00000","10001","10001","10001","10001","01111"]
        case "v": return ["00000","00000","10001","10001","10001","01010","00100"]
        case "w": return ["00000","00000","10001","10001","10101","10101","01010"]
        case "x": return ["00000","00000","10001","01010","00100","01010","10001"]
        case "y": return ["00000","00000","10001","10001","10001","01111","00001","01110"]
        case "z": return ["00000","00000","11111","00010","00100","01000","11111"]

        case "0": return ["01110","10011","10101","10101","11001","10001","01110"]
        case "1": return ["0010","0110","0010","0010","0010","0010","0111"]
        case "2": return ["01110","10001","00001","00110","01000","10000","11111"]
        case "3": return ["01110","10001","00001","00110","00001","10001","01110"]
        case "4": return ["00010","00110","01010","10010","11111","00010","00010"]
        case "5": return ["11111","10000","11110","00001","00001","10001","01110"]
        case "6": return ["01110","10000","11110","10001","10001","10001","01110"]
        case "7": return ["11111","00001","00010","00100","01000","01000","01000"]
        case "8": return ["01110","10001","10001","01110","10001","10001","01110"]
        case "9": return ["01110","10001","10001","01111","00001","00010","01100"]

        case " ": return ["000","000","000","000","000","000","000"]
        case "!": return ["1","1","1","1","1","0","1"]
        case "?": return ["01110","10001","00010","00100","00100","00000","00100"]
        case ".": return ["0","0","0","0","0","0","1"]
        case "·": return ["0","0","0","1","0","0","0"]
        case ",": return ["00","00","00","00","00","01","01","10"]
        case ":": return ["0","0","1","0","0","1","0"]
        case ";": return ["00","00","01","00","00","01","01","10"]
        case "'", "’": return ["1","1","0","0","0","0","0"]
        case "\"": return ["101","101","000","000","000","000","000"]
        case "(": return ["010","100","100","100","100","100","010"]
        case ")": return ["010","001","001","001","001","001","010"]
        case "[": return ["110","100","100","100","100","100","110"]
        case "]": return ["011","001","001","001","001","001","011"]
        case "-": return ["0000","0000","0000","1111","0000","0000","0000"]
        case "_": return ["00000","00000","00000","00000","00000","00000","11111"]
        case "+": return ["00000","00100","00100","11111","00100","00100","00000"]
        case "=": return ["0000","0000","1111","0000","1111","0000","0000"]
        case "/": return ["00001","00010","00010","00100","01000","01000","10000"]
        case "%": return ["11001","11010","00010","00100","01000","01011","10011"]
        case "&": return ["01100","10010","10100","01000","10101","10010","01101"]
        case "#": return ["01010","11111","01010","01010","11111","01010","00000"]
        case "*": return ["00000","10101","01110","11111","01110","10101","00000"]
        case "$": return ["00100","01111","10100","01110","00101","11110","00100"]
        default:  return ["01110","10001","00010","00100","00100","00000","00100"]
        }
    }

    static let closeGlyph: [String] = [
        "10001",
        "01010",
        "00100",
        "01010",
        "10001"
    ]

    static func resolveColor(_ raw: String) -> (fg: RGBA, chimeKind: String) {
        let s = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        switch s {
        case "purple", "magenta", "pink", "challenge":
            return (RGBA(0xE0, 0x3C, 0xE0), "challenge")
        case "yellow", "task", "normal", "":
            return (RGBA(0xFF, 0xFF, 0x00), "task")
        case "cyan", "aqua", "blue", "goal":
            return (RGBA(0x55, 0xFF, 0xFF), "goal")
        case "green", "lime", "success":
            return (RGBA(0x55, 0xFF, 0x55), "goal")
        case "red", "error", "danger":
            return (RGBA(0xFF, 0x55, 0x55), "error")
        case "gold", "orange":
            return (RGBA(0xFF, 0xAA, 0x00), "task")
        case "white":
            return (RGBA(0xFF, 0xFF, 0xFF), "task")
        default:
            if let custom = RGBA(hex: s) {
                return (custom, "task")
            }
            return (RGBA(0xFF, 0xFF, 0x00), "task")
        }
    }

    static func measureText(_ str: String) -> Int {
        var w = 0
        for ch in str {
            let g = glyph(for: ch)
            w += g[0].count + 1
        }
        return max(0, w - 1)
    }

    // Raw 32-bit RGBA pixel buffer (top-left origin)
    private struct PixelBuffer {
        let width: Int
        let height: Int
        var bytes: [UInt8]

        init(width: Int, height: Int) {
            self.width = width
            self.height = height
            self.bytes = [UInt8](repeating: 0, count: width * height * 4)
        }

        mutating func setPixel(x: Int, y: Int, color: RGBA) {
            guard x >= 0, x < width, y >= 0, y < height, color.a > 0 else { return }
            let idx = (y * width + x) * 4
            if color.a == 255 {
                bytes[idx] = color.r
                bytes[idx + 1] = color.g
                bytes[idx + 2] = color.b
                bytes[idx + 3] = 255
            } else {
                // Blend over existing pixel (premultiplied output)
                let a = Int(color.a)
                let inv = 255 - a
                let dstA = Int(bytes[idx + 3])
                if dstA == 0 {
                    bytes[idx] = UInt8((Int(color.r) * a) / 255)
                    bytes[idx + 1] = UInt8((Int(color.g) * a) / 255)
                    bytes[idx + 2] = UInt8((Int(color.b) * a) / 255)
                    bytes[idx + 3] = color.a
                } else {
                    bytes[idx] = UInt8((Int(color.r) * a + Int(bytes[idx]) * inv) / 255)
                    bytes[idx + 1] = UInt8((Int(color.g) * a + Int(bytes[idx + 1]) * inv) / 255)
                    bytes[idx + 2] = UInt8((Int(color.b) * a + Int(bytes[idx + 2]) * inv) / 255)
                    bytes[idx + 3] = 255
                }
            }
        }

        mutating func fillRect(x: Int, y: Int, w: Int, h: Int, color: RGBA) {
            for py in y..<(y + h) {
                for px in x..<(x + w) {
                    setPixel(x: px, y: py, color: color)
                }
            }
        }

        mutating func drawText(_ str: String, startX: Int, startY: Int, fg: RGBA, shadow: RGBA) {
            var cx = startX
            for ch in str {
                let glyph = PixelRenderer.glyph(for: ch)
                // Drop shadow (+1, +1)
                for (r, row) in glyph.enumerated() {
                    for (c, bit) in row.enumerated() where bit == "1" {
                        setPixel(x: cx + c + 1, y: startY + r + 1, color: shadow)
                    }
                }
                // Foreground
                for (r, row) in glyph.enumerated() {
                    for (c, bit) in row.enumerated() where bit == "1" {
                        setPixel(x: cx + c, y: startY + r, color: fg)
                    }
                }
                cx += glyph[0].count + 1
            }
        }

        mutating func drawGlyph(_ glyph: [String], x: Int, y: Int, fg: RGBA, shadow: RGBA?) {
            if let sh = shadow {
                for (r, row) in glyph.enumerated() {
                    for (c, bit) in row.enumerated() where bit == "1" {
                        setPixel(x: x + c + 1, y: y + r + 1, color: sh)
                    }
                }
            }
            for (r, row) in glyph.enumerated() {
                for (c, bit) in row.enumerated() where bit == "1" {
                    setPixel(x: x + c, y: y + r, color: fg)
                }
            }
        }

        mutating func drawPNGData(_ data: Data, ox: Int, oy: Int) {
            guard let nsImage = NSImage(data: data),
                  let cgImg = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

            let sw = 16, sh = 16
            var tmp = [UInt8](repeating: 0, count: sw * sh * 4)
            let cs = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: &tmp,
                width: sw,
                height: sh,
                bitsPerComponent: 8,
                bytesPerRow: sw * 4,
                space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }

            ctx.interpolationQuality = .none
            ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: sw, height: sh))

            for py in 0..<sh {
                for px in 0..<sw {
                    let idx = (py * sw + px) * 4
                    let a = tmp[idx + 3]
                    if a > 0 {
                        // Un-premultiply cleanly
                        let r = UInt8(min(255, Int(tmp[idx]) * 255 / Int(a)))
                        let g = UInt8(min(255, Int(tmp[idx + 1]) * 255 / Int(a)))
                        let b = UInt8(min(255, Int(tmp[idx + 2]) * 255 / Int(a)))
                        setPixel(x: ox + px, y: oy + py, color: RGBA(r, g, b, a))
                    }
                }
            }
        }

        mutating func drawSprite(named rawIcon: String, ox: Int, oy: Int) {
            // 1) Check if rawIcon is a local PNG path
            if (rawIcon.contains("/") || rawIcon.hasSuffix(".png")),
               let fileData = try? Data(contentsOf: URL(fileURLWithPath: (rawIcon as NSString).expandingTildeInPath)) {
                drawPNGData(fileData, ox: ox, oy: oy)
                return
            }

            // 2) Built-in sprite lookup (fallback to diamond)
            let asset = SpritesData.resolve(rawIcon) ?? SpritesData.byKey["diamond"]!
            if let b64 = asset.pngBase64, let data = Data(base64Encoded: b64) {
                drawPNGData(data, ox: ox, oy: oy)
            } else if let palette = asset.palette, let grid = asset.grid {
                for (py, row) in grid.enumerated() {
                    for (px, ch) in row.enumerated() where ch != "." {
                        if let hex = palette[ch], let col = RGBA(hex: hex) {
                            setPixel(x: ox + px, y: oy + py, color: col)
                        }
                    }
                }
            }
        }

        func makeCGImage() -> CGImage? {
            let cs = CGColorSpaceCreateDeviceRGB()
            let data = Data(bytes)
            guard let provider = CGDataProvider(data: data as CFData) else { return nil }
            return CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: cs,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        }
    }

    static func render(title: String, desc: String, icon: String, colorName: String, style: String = "normal") -> RenderedToast? {
        let st = style.lowercased()
        let defaultColor: String
        switch st {
        case "error":   defaultColor = "red"
        case "epic":    defaultColor = "purple"
        case "success": defaultColor = "green"
        case "gold":    defaultColor = "gold"
        default:        defaultColor = "yellow"
        }
        let (titleColor, _) = resolveColor(colorName.isEmpty ? defaultColor : colorName)
        let titleShadow = titleColor.mcShadow
        let white = RGBA(0xFF, 0xFF, 0xFF)
        let whiteShadow = RGBA(0x3F, 0x3F, 0x3F)

        let titleText = title.isEmpty ? (st == "error" ? "Connection Lost" : "Advancement Made!") : title
        let descText = desc

        let titleW = measureText(titleText)
        let descW = measureText(descText)
        // Reserve 16 mc-px on the right for the crisp pixel 'x' close button
        let textMaxW = max(titleW + 8, descW)
        let W = max(168, min(286, 30 + textMaxW + 12))
        let H = 32

        var base = PixelBuffer(width: W, height: H)

        // 1) Outer #000000 1px silhouette with 2-step notched corners
        let black = RGBA(0x00, 0x00, 0x00)
        base.fillRect(x: 2, y: 0, w: W - 4, h: H, color: black)
        base.fillRect(x: 1, y: 1, w: W - 2, h: H - 2, color: black)
        base.fillRect(x: 0, y: 2, w: W, h: H - 4, color: black)

        // 2) Uniform 2px solid pixel rim by semantic style (strictly zero gradients)
        let rim: RGBA
        switch st {
        case "error":   rim = RGBA(0x8F, 0x26, 0x26) // Crimson error
        case "epic":    rim = RGBA(0x7D, 0x3C, 0xE8) // Enchanted purple
        case "success": rim = RGBA(0x2E, 0x8B, 0x44) // Emerald green
        case "gold":    rim = RGBA(0xB8, 0x8A, 0x1E) // Golden
        default:        rim = RGBA(0x55, 0x55, 0x55) // Classic MC gray
        }
        base.fillRect(x: 2, y: 1, w: W - 4, h: H - 2, color: rim)
        base.fillRect(x: 1, y: 2, w: W - 2, h: H - 4, color: rim)

        // 3) Interior #212121 solid dark charcoal with matching 1px inner corner notch
        let bg = RGBA(0x21, 0x21, 0x21)
        base.fillRect(x: 4, y: 3, w: W - 8, h: H - 6, color: bg)
        base.fillRect(x: 3, y: 4, w: W - 6, h: H - 8, color: bg)

        // 4) Floating 16x16 item sprite at exact (8, 8)
        base.drawSprite(named: icon, ox: 8, oy: 8)

        // 5) Mojangles bitmap text at exact (30, 7) & (30, 18)
        if descText.isEmpty {
            base.drawText(titleText, startX: 30, startY: 12, fg: titleColor, shadow: titleShadow)
        } else {
            base.drawText(titleText, startX: 30, startY: 7, fg: titleColor, shadow: titleShadow)
            base.drawText(descText, startX: 30, startY: 18, fg: white, shadow: whiteShadow)
        }

        // 6) Crisp 5x5 pixel 'x' close button in top-right interior corner (W - 10, 5)
        let closeX = W - 10
        let closeY = 5

        var normalBuf = base
        normalBuf.drawGlyph(closeGlyph, x: closeX, y: closeY, fg: RGBA(0x70, 0x70, 0x70), shadow: nil)

        var hoverBuf = base
        hoverBuf.drawGlyph(closeGlyph, x: closeX, y: closeY, fg: RGBA(0xFF, 0x55, 0x55), shadow: RGBA(0x3F, 0x15, 0x15))

        guard let normalImg = normalBuf.makeCGImage(),
              let hoverImg = hoverBuf.makeCGImage() else { return nil }

        // Generous clickable hit box around top-right close glyph (in AppKit bottom-left points!)
        let ptW = CGFloat(W) * displayScale
        let ptH = CGFloat(H) * displayScale
        let hitSize: CGFloat = 26.0
        let closeRectPoints = CGRect(
            x: ptW - hitSize - 4.0,
            y: ptH - hitSize - 2.0,
            width: hitSize,
            height: hitSize
        )

        return RenderedToast(
            normalImage: normalImg,
            hoverCloseImage: hoverImg,
            logicalWidth: W,
            logicalHeight: H,
            scale: displayScale,
            closeRectPoints: closeRectPoints
        )
    }
}
