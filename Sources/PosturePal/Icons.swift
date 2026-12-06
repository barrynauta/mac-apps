import AppKit
import SwiftUI

// MARK: - Menu-bar icon: the Pal's head as a template image

enum MenuIcon {
    /// 18 x 18 point template image (macOS tints it for light and dark menu bars).
    /// Snoozed: eyes closed.
    static func make(snoozed: Bool, scale: CGFloat = 1) -> NSImage {
        let side = 18 * scale
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            let t = NSAffineTransform()
            t.scale(by: scale)
            t.concat()
            draw(snoozed: snoozed)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func draw(snoozed: Bool) {
        NSColor.black.setFill()
        NSColor.black.setStroke()

        // topknot
        NSBezierPath(ovalIn: NSRect(x: 7.1, y: 0.6, width: 3.8, height: 3.8)).fill()
        NSBezierPath(rect: NSRect(x: 8.0, y: 3.4, width: 2.0, height: 1.4)).fill()

        // head outline
        let head = NSRect(x: 2.6, y: 4.3, width: 12.8, height: 12.8)
        let outline = NSBezierPath(ovalIn: head.insetBy(dx: 0.7, dy: 0.7))
        outline.lineWidth = 1.4
        outline.stroke()

        // hair: the top of the head, with a soft fringe
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(ovalIn: head).addClip()
        let hair = NSBezierPath()
        hair.move(to: NSPoint(x: 2, y: 4))
        hair.line(to: NSPoint(x: 16, y: 4))
        hair.line(to: NSPoint(x: 16, y: 9.4))
        hair.curve(to: NSPoint(x: 9, y: 8.3), controlPoint1: NSPoint(x: 13.5, y: 9.6), controlPoint2: NSPoint(x: 11, y: 8.3))
        hair.curve(to: NSPoint(x: 2, y: 9.4), controlPoint1: NSPoint(x: 7, y: 8.3), controlPoint2: NSPoint(x: 4.5, y: 9.6))
        hair.close()
        hair.fill()
        NSGraphicsContext.restoreGraphicsState()

        // eyes
        if snoozed {
            for x in [5.6, 10.4] {
                let lid = NSBezierPath()
                lid.move(to: NSPoint(x: x, y: 11.6))
                lid.line(to: NSPoint(x: x + 2, y: 11.6))
                lid.lineWidth = 1.2
                lid.lineCapStyle = .round
                lid.stroke()
            }
        } else {
            NSBezierPath(ovalIn: NSRect(x: 5.8, y: 10.4, width: 2, height: 2)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.2, y: 10.4, width: 2, height: 2)).fill()
        }

        // smile
        let smile = NSBezierPath()
        smile.move(to: NSPoint(x: 7.3, y: 13.6))
        smile.curve(to: NSPoint(x: 10.7, y: 13.6), controlPoint1: NSPoint(x: 8.2, y: 15), controlPoint2: NSPoint(x: 9.8, y: 15))
        smile.lineWidth = 1.1
        smile.lineCapStyle = .round
        smile.stroke()
    }
}

// MARK: - App icon: the Pal on a rounded square

/// 1024 x 1024 canvas with the 824-point rounded square of the macOS icon grid.
struct AppIconView: View {
    private let corner: CGFloat = 185
    private let figureScale: CGFloat = 5.2

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.55, green: 0.83, blue: 0.82), Color(red: 0.18, green: 0.45, blue: 0.62)],
                    startPoint: .top, endPoint: .bottom))
            PalFigure()
                .scaleEffect(figureScale)
                .frame(width: 140 * figureScale, height: 210 * figureScale)
                .offset(x: 30, y: 230)
                .frame(width: 824, height: 824)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.3), radius: 14, y: 8)
        .frame(width: 1024, height: 1024)
    }
}

enum IconExport {
    /// `PosturePal --icon <dir>` writes AppIcon-1024.png and menu-icon previews.
    @MainActor static func render(to dir: String) {
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let renderer = ImageRenderer(content: AppIconView())
        renderer.scale = 1
        if let image = renderer.nsImage { write(image, to: url.appendingPathComponent("AppIcon-1024.png")) }
        write(MenuIcon.make(snoozed: false, scale: 10), to: url.appendingPathComponent("menu-icon-large.png"))
        write(MenuIcon.make(snoozed: true, scale: 10), to: url.appendingPathComponent("menu-icon-snoozed-large.png"))
        write(MenuIcon.make(snoozed: false, scale: 2), to: url.appendingPathComponent("menu-icon@2x.png"))
    }

    private static func write(_ image: NSImage, to url: URL) {
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
}
