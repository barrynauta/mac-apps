// prepare.swift <outdir> <knee> <frame.png>...
//
// Turns cut-out figures (facing left, from upright-ish to the deepest bow) into puppet parts on one
// canvas: legs.png (the lower legs of the first frame) and upper-1.png ... upper-N.png (each frame above
// the knees, with a soft lower edge), plus parts.json with the canvas size and the knee point.
// <knee> is the knee height as a fraction of the first figure's height, measured from the floor (0.18
// for the grizzly): pick a height below the lowest point the paws reach, where the trousers are plain.
// Every frame is placed with its feet on one floor line and its legs centred at the knee height.
// A frame can carry a scale: frame.png@0.95 (smaller), or frame.png@w0.92 (narrower only).
import AppKit
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 4 else { print("usage: prepare <outdir> <knee> <frame.png>[@scale|@wscale]..."); exit(1) }
let out = URL(fileURLWithPath: args[1]), knee = Double(args[2])!
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

struct Bitmap {
    var w: Int, h: Int, px: [UInt8]   // premultiplied RGBA, row 0 = top
    init(w: Int, h: Int) { self.w = w; self.h = h; px = [UInt8](repeating: 0, count: w * h * 4) }
    init(_ im: CGImage, sx: Double, sy: Double) {
        w = Int((Double(im.width) * sx).rounded()); h = Int((Double(im.height) * sy).rounded())
        px = [UInt8](repeating: 0, count: w * h * 4)
        let (ww, hh) = (w, h)
        px.withUnsafeMutableBytes { b in
            let c = CGContext(data: b.baseAddress, width: ww, height: hh, bitsPerComponent: 8, bytesPerRow: ww * 4, space: cs,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.interpolationQuality = .high
            c.draw(im, in: CGRect(x: 0, y: 0, width: ww, height: hh))
        }
    }
    func opaque(_ x: Int, _ y: Int) -> Bool { px[(y * w + x) * 4 + 3] > 128 }
    var bottom: Int { var y = h - 1; while y > 0 && !(0..<w).contains(where: { opaque($0, y) }) { y -= 1 }; return y }
    var top: Int { var y = 0; while y < h - 1 && !(0..<w).contains(where: { opaque($0, y) }) { y += 1 }; return y }
    /// centre of the opaque span, averaged over 7 rows around y
    func centre(_ y: Int) -> Double {
        var s = 0.0, n = 0.0
        for yy in (y - 3)...(y + 3) where yy >= 0 && yy < h {
            let xs = (0..<w).filter { opaque($0, yy) }
            if let l = xs.first, let r = xs.last { s += Double(l + r) / 2; n += 1 }
        }
        return s / max(n, 1)
    }
    func save(_ name: String) {
        var p = px
        let im = p.withUnsafeMutableBytes { b in
            CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        }
        let d = CGImageDestinationCreateWithURL(out.appendingPathComponent(name) as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(d, im, nil); CGImageDestinationFinalize(d)
    }
}

let frames: [Bitmap] = args.dropFirst(3).map { arg in
    let parts = arg.split(separator: "@")
    var sx = 1.0, sy = 1.0
    if parts.count > 1 { if parts[1].hasPrefix("w") { sx = Double(parts[1].dropFirst())! } else { sx = Double(parts[1])!; sy = sx } }
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: String(parts[0])) as CFURL, nil)!
    return Bitmap(CGImageSourceCreateImageAtIndex(src, 0, nil)!, sx: sx, sy: sy)
}
let kneeUp = Int(knee * Double(frames[0].bottom - frames[0].top))   // pixels above the floor
// where each frame's floor and leg centre are, then one canvas that holds them all
let anchors = frames.map { f in (floor: f.bottom, x: f.centre(f.bottom - kneeUp)) }
let left = zip(frames, anchors).map { $1.x }.max()!, right = zip(frames, anchors).map { Double($0.w) - $1.x }.max()!
let above = anchors.map { $0.floor }.max()!
let W = Int(left + right) + 40, H = above + 1 + 12
let X = left + 20, floorY = H - 13, kneeY = floorY - kneeUp

func place(_ f: Bitmap, _ a: (floor: Int, x: Double)) -> Bitmap {
    var c = Bitmap(w: W, h: H)
    let dx = Int((X - a.x).rounded()), dy = floorY - a.floor
    for y in 0..<f.h { for x in 0..<f.w {
        let cx = x + dx, cy = y + dy
        guard cx >= 0, cx < W, cy >= 0, cy < H else { continue }
        for k in 0..<4 { c.px[(cy * W + cx) * 4 + k] = f.px[(y * f.w + x) * 4 + k] }
    } }
    return c
}
let placed = zip(frames, anchors).map { place($0, $1) }

var legs = Bitmap(w: W, h: H)
for y in max(0, kneeY - 14)..<H { for x in 0..<W { for k in 0..<4 { legs.px[(y * W + x) * 4 + k] = placed[0].px[(y * W + x) * 4 + k] } } }
legs.save("legs.png")
for (i, p) in placed.enumerated() {
    var up = p
    for y in 0..<H {
        let keep = min(1, max(0, Double(kneeY + 4 - y) / 12))   // full above the knee line - 8, gone below + 4
        if keep < 1 { for x in 0..<W { for k in 0..<4 { up.px[(y * W + x) * 4 + k] = UInt8((Double(up.px[(y * W + x) * 4 + k]) * keep).rounded()) } } }
    }
    up.save("upper-\(i + 1).png")
}
let json = #"{ "canvas": [\#(W), \#(H)], "knee": [\#(String(format: "%.1f", X)), \#(kneeY)] }"#
try! (json + "\n").write(to: out.appendingPathComponent("parts.json"), atomically: true, encoding: .utf8)
print("canvas \(W) x \(H), knee at x \(String(format: "%.1f", X)) y \(kneeY); wrote legs.png, upper-1 ... upper-\(placed.count).png, parts.json")
