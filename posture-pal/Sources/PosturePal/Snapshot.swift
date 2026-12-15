import AppKit
import Pal
import SwiftUI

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
        // each built-in sheet: the first frame, two later ones, the last with the bubble
        for name in Sheets.names() where !Sheets.url(name)!.path.contains("Application Support") {
            let models: [PalModel] = [(0.0, false), (6.0 / 15, false), (10.0 / 15, true)].map { step, bubble in
                let m = PalModel(line: "Sit tall", character: .sheet(name))
                m.visible = true; m.step = step; m.bubble = bubble
                return m
            }
            let strip = HStack(spacing: 0) { ForEach(models.indices, id: \.self) { PalScene(model: models[$0]) } }
                .background(Color(white: 0.93))
            let r = ImageRenderer(content: strip)
            r.scale = 2
            if let image = r.nsImage, let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url.appendingPathComponent("\(name).png"))
            }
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
