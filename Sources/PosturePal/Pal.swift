import AppKit
import SwiftUI

// MARK: - Animation state

@MainActor
final class PalModel: ObservableObject {
    @Published var visible = false
    @Published var bow: Double = 0          // degrees of forward tilt
    @Published var tall: CGFloat = 1        // vertical stretch when standing tall
    @Published var bubble = false
    let line: String

    nonisolated static let lines = [
        "Sit tall",
        "Shoulders back, chest open",
        "Long neck, chin in",
        "Feet flat, sit tall",
        "Breathe in, grow tall",
    ]

    init(line: String = PalModel.lines.randomElement()!) { self.line = line }

    /// The whole visit, about 8.5 seconds. Returns early when the task is cancelled.
    func play() async {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { visible = true }
        guard await pause(0.8) else { return }
        withAnimation(.easeInOut(duration: 0.7)) { bow = 40 }
        guard await pause(1.3) else { return }
        withAnimation(.easeInOut(duration: 0.6)) { bow = 0 }
        guard await pause(0.6) else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.45)) { tall = 1.08; bubble = true }
        guard await pause(4.4) else { return }
        await leave()
    }

    func leave() async {
        withAnimation(.easeInOut(duration: 0.3)) { tall = 1; bubble = false }
        withAnimation(.easeIn(duration: 0.45)) { visible = false }
        _ = await pause(0.5)
    }

    private func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }
}

// MARK: - Window

private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Shows the Pal in a small transparent panel at the bottom right of the screen,
/// above other windows, without taking focus from the app you are working in.
@MainActor
final class PalPresenter {
    private var panel: NSPanel?
    private var visit: Task<Void, Never>?
    private(set) var isShowing = false

    func show() {
        guard !isShowing else { return }
        isShowing = true
        let model = PalModel()
        let size = NSSize(width: 260, height: 270)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = ClickThroughHostingView(rootView: PalScene(model: model) { [weak self] in
            self?.dismissEarly(model)
        })
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: f.maxX - size.width - 12, y: f.minY + 4))
        }
        panel.orderFrontRegardless()
        self.panel = panel
        visit = Task { [weak self] in
            await model.play()
            if !Task.isCancelled { self?.close() }
        }
    }

    private func dismissEarly(_ model: PalModel) {
        guard isShowing, let visit, !visit.isCancelled else { return }
        visit.cancel()
        Task { [weak self] in
            await model.leave()
            self?.close()
        }
    }

    private func close() {
        panel?.orderOut(nil)
        panel = nil
        visit = nil
        isShowing = false
    }
}

// MARK: - Scene: the Pal plus the speech bubble

struct PalScene: View {
    @ObservedObject var model: PalModel
    var onTap: () -> Void = {}

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
            SpeechBubble(text: model.line)
                .opacity(model.bubble ? 1 : 0)
                .scaleEffect(model.bubble ? 1 : 0.6, anchor: .bottomTrailing)
                .padding(.trailing, 118)
                .padding(.bottom, 190)
            PalFigure(bow: model.bow, tall: model.tall)
                .padding(.trailing, 8)
                .offset(y: model.visible ? 0 : 280)
                .opacity(model.visible ? 1 : 0)
        }
        .frame(width: 260, height: 270)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}

struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(white: 0.12))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 130)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.white)
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2))
            .overlay(alignment: .bottomTrailing) {
                Triangle().fill(.white).frame(width: 14, height: 12).offset(x: -10, y: 10)
            }
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

// MARK: - The Pal: an original, style-neutral martial artist

/// Front view, 140 x 210 points. Wrap jacket, dark trousers, belt, topknot.
/// `bow` tilts the upper body forward around the hips; `tall` stretches upwards.
struct PalFigure: View {
    var bow: Double = 0
    var tall: CGFloat = 1

    private let skin = Color(red: 0.95, green: 0.79, blue: 0.64)
    private let hair = Color(red: 0.23, green: 0.17, blue: 0.13)
    private let jacket = Color.white
    private let seam = Color(white: 0.78)
    private let trousers = Color(red: 0.17, green: 0.23, blue: 0.34)
    private let ink = Color(white: 0.13)

    private var eyesClosed: Bool { bow > 12 }
    private let hip = UnitPoint(x: 0.5, y: 140.0 / 210.0)

    var body: some View {
        ZStack {
            lowerBody
            upperBody
                .rotation3DEffect(.degrees(-bow), axis: (x: 1, y: 0, z: 0), anchor: hip, perspective: 0.6)
                .offset(y: bow * 0.45)
        }
        .frame(width: 140, height: 210)
        .scaleEffect(x: 1, y: tall, anchor: .bottom)
        .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
    }

    private var lowerBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9).fill(trousers).frame(width: 24, height: 64).position(x: 57, y: 168)
            RoundedRectangle(cornerRadius: 9).fill(trousers).frame(width: 24, height: 64).position(x: 83, y: 168)
            Ellipse().fill(skin).frame(width: 30, height: 12).position(x: 53, y: 203)
            Ellipse().fill(skin).frame(width: 30, height: 12).position(x: 87, y: 203)
        }
    }

    private var upperBody: some View {
        ZStack {
            // arms behind the jacket
            RoundedRectangle(cornerRadius: 10).fill(jacket).overlay(RoundedRectangle(cornerRadius: 10).stroke(seam, lineWidth: 1.5))
                .frame(width: 20, height: 64).rotationEffect(.degrees(8)).position(x: 36, y: 108)
            RoundedRectangle(cornerRadius: 10).fill(jacket).overlay(RoundedRectangle(cornerRadius: 10).stroke(seam, lineWidth: 1.5))
                .frame(width: 20, height: 64).rotationEffect(.degrees(-8)).position(x: 104, y: 108)
            Circle().fill(skin).frame(width: 17).position(x: 32, y: 142)
            Circle().fill(skin).frame(width: 17).position(x: 108, y: 142)

            // jacket
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(jacket)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(seam, lineWidth: 1.5))
                .frame(width: 66, height: 76).position(x: 70, y: 106)
            Path { p in  // neck opening and wrap
                p.move(to: CGPoint(x: 56, y: 70))
                p.addLine(to: CGPoint(x: 72, y: 102))
                p.addLine(to: CGPoint(x: 84, y: 70))
            }.fill(skin)
            Path { p in
                p.move(to: CGPoint(x: 56, y: 70))
                p.addLine(to: CGPoint(x: 72, y: 102))
                p.addLine(to: CGPoint(x: 80, y: 136))
                p.move(to: CGPoint(x: 84, y: 70))
                p.addLine(to: CGPoint(x: 72, y: 102))
            }.stroke(seam, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

            // belt with knot and tails
            Rectangle().fill(ink).frame(width: 68, height: 9).position(x: 70, y: 135)
            RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 13, height: 11).position(x: 70, y: 135)
            RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 6, height: 18).rotationEffect(.degrees(12)).position(x: 66, y: 147)
            RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 6, height: 18).rotationEffect(.degrees(-12)).position(x: 75, y: 147)

            head
        }
        .frame(width: 140, height: 210)
    }

    private var head: some View {
        ZStack {
            // topknot
            Capsule().fill(hair).frame(width: 14, height: 8).position(x: 70, y: 17)
            Circle().fill(hair).frame(width: 17).position(x: 70, y: 9)

            Circle().fill(skin).frame(width: 56).position(x: 70, y: 42)
            Circle().trim(from: 0.5, to: 1.0).fill(hair).frame(width: 58).position(x: 70, y: 37)
            Path { p in  // fringe
                p.move(to: CGPoint(x: 44, y: 37))
                p.addQuadCurve(to: CGPoint(x: 70, y: 31), control: CGPoint(x: 56, y: 40))
                p.addQuadCurve(to: CGPoint(x: 96, y: 37), control: CGPoint(x: 84, y: 40))
                p.closeSubpath()
            }.fill(hair)

            if eyesClosed {
                Capsule().fill(ink).frame(width: 9, height: 2.5).position(x: 60, y: 48)
                Capsule().fill(ink).frame(width: 9, height: 2.5).position(x: 80, y: 48)
            } else {
                Circle().fill(ink).frame(width: 6.5).position(x: 60, y: 47)
                Circle().fill(ink).frame(width: 6.5).position(x: 80, y: 47)
            }
            Circle().fill(Color.pink.opacity(0.35)).frame(width: 9).position(x: 53, y: 55)
            Circle().fill(Color.pink.opacity(0.35)).frame(width: 9).position(x: 87, y: 55)
            Path { p in
                p.addArc(center: CGPoint(x: 70, y: 53), radius: 7,
                         startAngle: .degrees(25), endAngle: .degrees(155), clockwise: false)
            }.stroke(ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }
}

// MARK: - Snapshot (for the README and for checking the drawing)

enum Snapshot {
    /// `PosturePal --snapshot <dir>` writes PNGs of the key poses and quits.
    @MainActor static func render(to dir: String) {
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let poses: [(String, Double, CGFloat, Bool)] = [
            ("1-arrive", 0, 1, false),
            ("2-bow", 40, 1, false),
            ("3-stand-tall", 0, 1.08, true),
        ]
        for (name, bow, tall, bubble) in poses {
            let model = PalModel(line: "Sit tall")
            model.visible = true
            model.bow = bow
            model.tall = tall
            model.bubble = bubble
            let view = PalScene(model: model).background(Color(white: 0.93))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url.appendingPathComponent("\(name).png"))
            }
        }
    }
}
