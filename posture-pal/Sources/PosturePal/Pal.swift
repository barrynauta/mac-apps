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

    /// The whole visit, about 9 seconds. Returns early when the task is cancelled.
    func play() async {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { visible = true }
        guard await pause(0.8) else { return }
        withAnimation(.easeInOut(duration: 1.0)) { bow = 32 }
        guard await pause(1.6) else { return }
        withAnimation(.easeInOut(duration: 0.9)) { bow = 0 }
        guard await pause(0.9) else { return }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.45)) { tall = 1.04; bubble = true }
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
    private static var keep: PalPresenter?

    /// One visit, then quit (`--show`).
    static func once() {
        let p = PalPresenter(); keep = p; p.show()
        Task { try? await Task.sleep(for: .seconds(11)); exit(0) }
    }

    func show() {
        guard !isShowing else { return }
        isShowing = true
        let model = PalModel()
        let size = NSSize(width: 300, height: 280)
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
                .scaleEffect(model.bubble ? 1 : 0.6, anchor: .trailing)
                .padding(.trailing, 150)
                .padding(.bottom, 200)
            PalFigure(bow: model.bow, tall: model.tall)
                .padding(.trailing, 4)
                .offset(x: model.visible ? 0 : 200)
                .opacity(model.visible ? 1 : 0)
        }
        .frame(width: 300, height: 280)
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

// MARK: - Snapshot (for the README and for checking the drawing)

enum Snapshot {
    /// `PosturePal --snapshot <dir>` writes PNGs of the key poses and quits.
    @MainActor static func render(to dir: String) {
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let poses: [(String, Double, CGFloat, Bool)] = [
            ("1-arrive", 0, 1, false),
            ("2-half-bow", 19.2, 1, false),   // exactly on a drawing, no crossfade in the still
            ("3-bow", 32, 1, false),
            ("4-stand-tall", 0, 1.04, true),
        ]
        var scenes: [PalModel] = []
        for (name, bow, tall, bubble) in poses {
            let model = PalModel(line: "Sit tall")
            model.visible = true
            model.bow = bow
            model.tall = tall
            model.bubble = bubble
            scenes.append(model)
            let view = PalScene(model: model).background(Color(white: 0.93))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url.appendingPathComponent("\(name).png"))
            }
        }
        // the README strip: arrive, bow, deep bow, stand tall, side by side
        let strip = HStack(spacing: 0) { ForEach(scenes.indices, id: \.self) { PalScene(model: scenes[$0]) } }
            .background(Color(white: 0.93))
        let renderer = ImageRenderer(content: strip)
        renderer.scale = 2
        if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url.appendingPathComponent("poses.png"))
        }
        // for checking the motion: the figure alone at 13 bow angles (PAL_STEPS + 1), then standing tall
        let n = Int(ProcessInfo.processInfo.environment["PAL_STEPS"] ?? "") ?? 12
        let steps: [(Double, CGFloat)] = (0...n).map { (Double($0) * 32 / Double(n), 1) } + [(0, 1.02), (0, 1.04)]
        let motion = HStack(spacing: 0) { ForEach(steps.indices, id: \.self) { PalFigure(bow: steps[$0].0, tall: steps[$0].1) } }
            .background(Color(white: 0.93))
        let mr = ImageRenderer(content: motion)
        mr.scale = 2
        if let image = mr.nsImage, let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: url.appendingPathComponent("motion.png"))
        }
    }
}
