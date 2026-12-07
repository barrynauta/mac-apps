import AppKit
import Vision
import ImageIO
import UniformTypeIdentifiers

// morph.swift <partsdir> <outdir> <N>  (from posture-pal: swiftc -O art/puppet/morph.swift -o /tmp/morph && /tmp/morph art/puppet Resources/Bear 40)
// render N upper-body frames from upright (0) to the deepest bow (N-1).
// Frame i has its head at point i/(N-1) of the head path (the same Catmull-Rom curve as PalFigure). Between
// two drawings both are bent to that head point, then morphed with optical flow: each is warped part of
// the way toward the other and the two are blended, so details move instead of dissolving.
let a = CommandLine.arguments
let parts = URL(fileURLWithPath: a[1]), out = URL(fileURLWithPath: a[2]), N = Int(a[3])!
let W = 325, H = 498
let kneeY = 405.0
let heads: [CGPoint] = [CGPoint(x: 122.5, y: 82.4), CGPoint(x: 117.7, y: 87.1), CGPoint(x: 115.0, y: 97.2),
                        CGPoint(x: 118.0, y: 114.0), CGPoint(x: 122.8, y: 124.2)]
let upright = CGPoint(x: 147.6, y: 78.2)   // drawing 1 swung back at the knees, same length
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

typealias Img = [Float]   // premultiplied RGBA, 0...1, row 0 = top
func load(_ name: String) -> Img {
    let s = CGImageSourceCreateWithURL(parts.appendingPathComponent(name) as CFURL, nil)!, im = CGImageSourceCreateImageAtIndex(s, 0, nil)!
    var px = [UInt8](repeating: 0, count: W * H * 4)
    px.withUnsafeMutableBytes { b in
        CGContext(data: b.baseAddress, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
    }
    return px.map { Float($0) / 255 }
}
func cg(_ img: Img, grey: Bool) -> CGImage {
    var px = [UInt8](repeating: 0, count: W * H * 4)
    for i in 0..<(W * H) {
        let al = img[i * 4 + 3]
        for k in 0..<4 {
            var v = img[i * 4 + k]
            if grey { v = k == 3 ? 1 : v + (1 - al) * 0.5 }
            px[i * 4 + k] = UInt8(max(0, min(255, (v * 255).rounded())))
        }
    }
    return px.withUnsafeMutableBytes { b in
        CGContext(data: b.baseAddress, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
    }
}
@inline(__always) func sample(_ img: Img, _ x: Double, _ y: Double, _ o: inout [Float], _ at: Int, _ wgt: Float) {
    let x0 = Int(floor(x)), y0 = Int(floor(y)); let fx = Float(x - Double(x0)), fy = Float(y - Double(y0))
    for (dx, dy, ww) in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)] {
        let xx = x0 + dx, yy = y0 + dy
        guard xx >= 0, xx < W, yy >= 0, yy < H, ww > 0 else { continue }
        let j = (yy * W + xx) * 4
        for k in 0..<4 { o[at + k] += img[j + k] * ww * wgt }
    }
}
/// bend at the knee line so the head moves from `h` to `t` (inverse mapping of PalFigure.bend)
func bend(_ img: Img, _ h: CGPoint, _ t: CGPoint) -> Img {
    let dx = Double(t.x - h.x), dy = Double(t.y - h.y), l = kneeY - Double(h.y)
    var o = Img(repeating: 0, count: W * H * 4)
    for y in 0..<H { for x in 0..<W {
        let sy = (Double(y) - dy * kneeY / l) / (1 - dy / l)
        let sx = Double(x) - dx * (kneeY - sy) / l
        sample(img, sx, sy, &o, (y * W + x) * 4, 1)
    } }
    return o
}
func flow(_ from: Img, _ to: Img) -> [Float] {
    let req = VNGenerateOpticalFlowRequest(targetedCGImage: cg(to, grey: true), options: [:])
    req.computationAccuracy = .veryHigh
    req.outputPixelFormat = kCVPixelFormatType_TwoComponent32Float
    try! VNImageRequestHandler(cgImage: cg(from, grey: true), options: [:]).perform([req])
    let pb = req.results!.first!.pixelBuffer
    CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
    precondition(CVPixelBufferGetWidth(pb) == W && CVPixelBufferGetHeight(pb) == H)
    let rb = CVPixelBufferGetBytesPerRow(pb), base = CVPixelBufferGetBaseAddress(pb)!
    var f = [Float](repeating: 0, count: W * H * 2)
    for y in 0..<H { let row = base.advanced(by: y * rb).assumingMemoryBound(to: Float.self)
        for x in 0..<(W * 2) { f[y * W * 2 + x] = row[x] } }
    return f
}
func morph(_ A: Img, _ B: Img, _ t: Double) -> Img {
    let fab = flow(A, B), fba = flow(B, A)
    var o = Img(repeating: 0, count: W * H * 4)
    for y in 0..<H { for x in 0..<W {
        let i = y * W + x
        sample(A, Double(x) - t * Double(fab[i * 2]), Double(y) - t * Double(fab[i * 2 + 1]), &o, i * 4, Float(1 - t))
        sample(B, Double(x) - (1 - t) * Double(fba[i * 2]), Double(y) - (1 - t) * Double(fba[i * 2 + 1]), &o, i * 4, Float(t))
    } }
    return o
}

// the head path, as in PalFigure
let nodes = [upright] + heads
var pts: [CGPoint] = []
for i in 0..<(nodes.count - 1) {
    let p0 = nodes[max(i - 1, 0)], p1 = nodes[i], p2 = nodes[i + 1], p3 = nodes[min(i + 2, nodes.count - 1)]
    for j in 0..<40 {
        let t = Double(j) / 40, t2 = t * t, t3 = t2 * t
        func c(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
            0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3)
        }
        pts.append(CGPoint(x: c(p0.x, p1.x, p2.x, p3.x), y: c(p0.y, p1.y, p2.y, p3.y)))
    }
}
pts.append(nodes.last!)
var len = [0.0]
for i in 1..<pts.count { len.append(len[i - 1] + hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)) }
let path = pts.indices.map { (pts[$0], len[$0] / len.last!) }
let nodeAt = nodes.indices.map { path[min($0 * 40, path.count - 1)].1 }
func head(_ f: Double) -> CGPoint {
    guard let i = path.firstIndex(where: { $0.1 >= f }), i > 0 else { return path[0].0 }
    let (p, a) = path[i - 1], (q, b) = path[i]; let t = b > a ? (f - a) / (b - a) : 0
    return CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
}

let uppers = (1...5).map { load("upper-\($0).png") }
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for i in 0..<N {
    let f = Double(i) / Double(N - 1), h = head(f)
    let k = min(nodeAt.lastIndex(where: { $0 <= f }) ?? 0, nodes.count - 2)
    let t = (f - nodeAt[k]) / (nodeAt[k + 1] - nodeAt[k])
    let img: Img
    if k == 0 { img = bend(uppers[0], heads[0], h) }
    else if t < 0.001 { img = bend(uppers[k - 1], heads[k - 1], h) }
    else if t > 0.999 { img = bend(uppers[k], heads[k], h) }
    else { img = morph(bend(uppers[k - 1], heads[k - 1], h), bend(uppers[k], heads[k], h), t) }
    let d = CGImageDestinationCreateWithURL(out.appendingPathComponent(String(format: "upper-%02d.png", i)) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, cg(img, grey: false), nil); CGImageDestinationFinalize(d)
    print(String(format: "frame %02d  f %.3f  segment %d  t %.2f  head %.1f %.1f", i, f, k, t, h.x, h.y))
}
