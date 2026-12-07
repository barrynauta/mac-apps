import AppKit
import SwiftUI

// MARK: - Menu-bar icon: the bear's head as a template image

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
        let head = NSRect(x: 2.4, y: 3.6, width: 13.2, height: 13.2)

        // outlined ears (solid ears read as a panda), then cut the head disc out of them
        for x in [1.4, 11.0] {
            let ear = NSBezierPath(ovalIn: NSRect(x: x + 0.6, y: 2.0, width: 4.4, height: 4.4))
            ear.lineWidth = 1.3
            ear.stroke()
        }
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(ovalIn: head).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver

        // head outline
        let outline = NSBezierPath(ovalIn: head.insetBy(dx: 0.7, dy: 0.7))
        outline.lineWidth = 1.4
        outline.stroke()

        // eyes
        if snoozed {
            for x in [5.3, 10.7] {
                let lid = NSBezierPath()
                lid.move(to: NSPoint(x: x, y: 8.9))
                lid.curve(to: NSPoint(x: x + 2, y: 8.9), controlPoint1: NSPoint(x: x + 0.5, y: 9.9), controlPoint2: NSPoint(x: x + 1.5, y: 9.9))
                lid.lineWidth = 1.1
                lid.lineCapStyle = .round
                lid.stroke()
            }
        } else {
            NSBezierPath(ovalIn: NSRect(x: 5.4, y: 7.8, width: 2, height: 2.2)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.6, y: 7.8, width: 2, height: 2.2)).fill()
        }

        // snout with nose
        let snout = NSBezierPath(ovalIn: NSRect(x: 6.0, y: 10.4, width: 6.0, height: 4.6))
        snout.lineWidth = 1.1
        snout.stroke()
        NSBezierPath(ovalIn: NSRect(x: 7.6, y: 10.9, width: 2.8, height: 1.9)).fill()
    }
}

// MARK: - App icon: the bear's head and shoulders in the forest, on a rounded square

/// 1024 x 1024 canvas with the 824-point rounded square of the macOS icon grid. The picture is a
/// square crop of art/gemini-kamae.png (only used by make_icon.sh, from the build folder).
struct AppIconView: View {
    private let corner: CGFloat = 185
    static let crop = CGRect(x: 520, y: 10, width: 400, height: 400)

    private var picture: NSImage {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../art/gemini-kamae.png").standardizedFileURL
        guard let img = NSImage(contentsOf: url),
              let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let part = cg.cropping(to: Self.crop) else { return NSImage() }
        return NSImage(cgImage: part, size: NSSize(width: part.width, height: part.height))
    }

    var body: some View {
        Image(nsImage: picture)
            .resizable()
            .interpolation(.high)
            .frame(width: 824, height: 824)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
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
