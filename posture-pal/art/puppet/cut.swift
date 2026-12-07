// cut.swift <sheet.png> <outdir> [--mirror] [--rows N]
//
// Cuts every figure out of a sprite sheet separately (Apple Vision subject lifting), in reading order
// (rows top to bottom, then left to right; --rows is the number of rows on the sheet, default 2), as
// frame-01.png, frame-02.png, ... Each cut-out loses one pixel of edge, so no light rim from the sheet's
// background stays behind. --mirror flips them: the Pal faces left.
import AppKit
import CoreImage
import Vision

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: cut <sheet.png> <outdir> [--mirror] [--rows N]"); exit(1) }
let mirror = args.contains("--mirror")
let rows = args.firstIndex(of: "--rows").map { Int(args[$0 + 1])! } ?? 2
let out = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

let input = CIImage(contentsOf: URL(fileURLWithPath: args[1]))!
let handler = VNImageRequestHandler(ciImage: input)
let req = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([req])
guard let obs = req.results?.first else { print("no figures found"); exit(1) }

// bounding box of each figure, top-left origin, for the reading order
var found: [(i: Int, box: CGRect)] = []
for i in obs.allInstances {
    let m = try obs.generateMaskedImage(ofInstances: [i], from: handler, croppedToInstancesExtent: false)
    let rep = NSBitmapImageRep(ciImage: CIImage(cvPixelBuffer: m))
    var minX = rep.pixelsWide, minY = rep.pixelsHigh, maxX = 0, maxY = 0
    for y in stride(from: 0, to: rep.pixelsHigh, by: 2) { for x in stride(from: 0, to: rep.pixelsWide, by: 2) {
        if let c = rep.colorAt(x: x, y: y), c.alphaComponent > 0.5 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
    } }
    found.append((i, CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)))
}
let rowH = input.extent.height / CGFloat(rows)
found.sort { a, b in
    let ra = Int(a.box.midY / rowH), rb = Int(b.box.midY / rowH)
    return ra != rb ? ra < rb : a.box.minX < b.box.minX
}

let ctx = CIContext(), cs = CGColorSpace(name: CGColorSpace.sRGB)!
for (n, f) in found.enumerated() {
    var img = CIImage(cvPixelBuffer: try obs.generateMaskedImage(ofInstances: [f.i], from: handler, croppedToInstancesExtent: true))
    img = img.transformed(by: CGAffineTransform(translationX: -img.extent.minX, y: -img.extent.minY))
    if mirror { img = img.transformed(by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -img.extent.width, y: 0)) }
    // the alpha channel as a grey mask, one pixel thinner, used to cut the picture again
    let alpha = img.applyingFilter("CIColorMatrix", parameters: [
        "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 1),
        "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 1), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
        "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 1)])
    let thinner = alpha.applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": 1.2]).cropped(to: img.extent)
    let clean = img.applyingFilter("CIBlendWithMask", parameters: [
        "inputBackgroundImage": CIImage(color: .clear).cropped(to: img.extent), "inputMaskImage": thinner])
    let url = out.appendingPathComponent(String(format: "frame-%02d.png", n + 1))
    try ctx.writePNGRepresentation(of: clean, to: url, format: .RGBA8, colorSpace: cs)
    print(String(format: "frame-%02d: %d x %d px", n + 1, Int(f.box.width), Int(f.box.height)))
}
