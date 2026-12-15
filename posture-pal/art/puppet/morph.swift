// morph.swift <partsdir> <outdir> [frames] [--upright degrees] [--tall degrees]
//
// Renders the Pal's bow from puppet parts: <partsdir> holds legs.png, upper-1.png ... upper-N.png (the
// body above the knees, from a slight bow to the deepest bow, facing left, all on one canvas) and
// parts.json ({"canvas": [w, h], "knee": [x, y]}, optionally "hems" and "backs", see below), as
// written by prepare.swift. Writes to <outdir>: legs.png, upper-00.png ... (default 40 frames, from
// upright to the deepest bow) and puppet.json, which PalFigure reads. Copy <outdir> to ../shared/Pal/Resources/Bear.
//
// How a frame is made:
// - The head of each drawing (centroid of its top 14%) is a point on the head's path. Upright is drawing 1
//   swung back around the knee by --upright degrees (default 4.4), at the same distance from the knee;
//   standing tall is --tall degrees back (default 6.8) and 1% further away. The path is a Catmull-Rom curve
//   through upright and the drawings' heads; frame i has its head at point i/(frames-1) of the curve's length,
//   so the head moves at an even pace.
// - Each drawing is bent to put its head on that point: a shear proportional to the height above the knee
//   line, and a vertical stretch that keeps the knee line still and puts fixed body parts on fixed rows:
//   the belt (found automatically: the top edge of near-black, near-neutral pixels; skipped when a drawing
//   has none) and, if parts.json lists "hems", the bottom edge of the jacket, so neither seems to slide
//   when one drawing hands over to the next.
// - If parts.json lists "backs" (pixels per drawing, + = down), the back of the hips of that drawing is
//   pushed down: fully at the back edge, fading out toward the front of the body, toward the knees and
//   toward the shoulders. For a drawing whose hips sit higher at the back than in the others, which looks
//   as if the figure throws its backside up.
// - Between two drawings, both are bent to the same head point and morphed with optical flow (Apple
//   Vision): each is warped part of the way toward the other and the two are blended, so details move
//   instead of dissolving.
import AppKit
import Vision
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 3 else { print("usage: morph <partsdir> <outdir> [frames] [--upright deg] [--tall deg]"); exit(1) }
let parts = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[2])
let N = args.count > 3 && !args[3].hasPrefix("--") ? Int(args[3])! : 40
func option(_ name: String, _ def: Double) -> Double { args.firstIndex(of: name).map { Double(args[$0 + 1])! } ?? def }
let uprightBack = option("--upright", 4.4), tallBack = option("--tall", 6.8)

struct Parts: Decodable { var canvas: [Int]; var knee: [Double]; var hems: [Double]?; var backs: [Double]? }
let spec = try! JSONDecoder().decode(Parts.self, from: Data(contentsOf: parts.appendingPathComponent("parts.json")))
let W = spec.canvas[0], H = spec.canvas[1]
let kneeX = spec.knee[0], kneeY = spec.knee[1]
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

typealias Img = [Float]   // premultiplied RGBA, 0...1, row 0 = top
func load(_ url: URL) -> Img {
    let s = CGImageSourceCreateWithURL(url as CFURL, nil)!, im = CGImageSourceCreateImageAtIndex(s, 0, nil)!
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
func save(_ img: Img, _ name: String) {
    let d = CGImageDestinationCreateWithURL(out.appendingPathComponent(name) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, cg(img, grey: false), nil); CGImageDestinationFinalize(d)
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

// MARK: measuring the drawings

func opaque(_ img: Img, _ x: Int, _ y: Int) -> Bool { img[(y * W + x) * 4 + 3] > 0.5 }
/// centroid of the top 14% of the figure
func head(of img: Img) -> CGPoint {
    var top = 0; while top < H && !(0..<W).contains(where: { opaque(img, $0, top) }) { top += 1 }
    var sx = 0.0, sy = 0.0, n = 0.0
    for y in top..<min(H, top + Int(Double(H) * 0.14)) { for x in 0..<W where opaque(img, x, y) { sx += Double(x); sy += Double(y); n += 1 } }
    return CGPoint(x: sx / n, y: sy / n)
}
/// top edge of the belt: for every column, the first row between 45% and 70% of the canvas height that
/// starts a run of 3 near-black, near-neutral pixels; the median over the columns (nil: no belt)
func beltTop(_ img: Img) -> Double? {
    func dark(_ x: Int, _ y: Int) -> Bool {
        let i = y * W + x, r = img[i * 4], g = img[i * 4 + 1], b = img[i * 4 + 2], al = img[i * 4 + 3]
        guard al > 0.8 else { return false }
        let mx = max(r, g, b) / al, mn = min(r, g, b) / al
        return mx < 0.28 && mx - mn < 0.06
    }
    var tops: [Int] = []
    for x in 0..<W { if let y = (Int(Double(H) * 0.45)..<Int(Double(H) * 0.7)).first(where: { dark(x, $0) && dark(x, $0 + 1) && dark(x, $0 + 2) }) { tops.append(y) } }
    guard tops.count >= 20 else { return nil }
    tops.sort()
    return Double(tops[tops.count / 2])
}

let legs = load(parts.appendingPathComponent("legs.png"))
var uppers: [Img] = []
while FileManager.default.fileExists(atPath: parts.appendingPathComponent("upper-\(uppers.count + 1).png").path) {
    uppers.append(load(parts.appendingPathComponent("upper-\(uppers.count + 1).png")))
}
guard uppers.count >= 2 else { print("need upper-1.png and upper-2.png at least"); exit(1) }
let heads = uppers.map(head(of:))

/// A point at `angle` degrees forward of vertical, `length` from the knee.
func fromKnee(_ angle: Double, _ length: Double) -> CGPoint {
    let r = angle * .pi / 180
    return CGPoint(x: kneeX - length * sin(r), y: kneeY - length * cos(r))
}
let len1 = hypot(heads[0].x - kneeX, heads[0].y - kneeY)
let angle1 = atan2(kneeX - heads[0].x, kneeY - heads[0].y) * 180 / .pi
let upright = fromKnee(angle1 - uprightBack, len1)
let standTall = fromKnee(angle1 - tallBack, len1 * 1.01)

// The fixed rows: knee, then the hem and the belt if known (from low to high); the head comes last and
// differs per frame. The belt goes to the drawings' average row, the hem to the average distance below it.
let tops = uppers.map(beltTop)
let beltRows: [Double]? = tops.contains(where: { $0 == nil }) ? nil : tops.map { $0! }
let beltTarget = beltRows.map { $0.reduce(0, +) / Double($0.count) }
var hemTarget: Double? = nil
if let hems = spec.hems, let belts = beltRows, let bt = beltTarget, hems.count == uppers.count {
    let below = zip(hems, belts).map { $0 - $1 }
    hemTarget = bt + below.reduce(0, +) / Double(below.count)
}
print("heads:", heads.map { String(format: "(%.1f, %.1f)", $0.x, $0.y) }.joined(separator: " "))
print("belt rows:", beltRows.map { $0.map { String(Int($0)) }.joined(separator: " ") } ?? "none found, not anchored",
      beltTarget.map { String(format: "-> %.1f", $0) } ?? "")
if let ht = hemTarget { print("hem rows:", spec.hems!.map { String(Int($0)) }.joined(separator: " "), String(format: "-> %.1f", ht)) }

/// Bend drawing k so its head lands on `t`: piecewise-linear vertical mapping through the anchors
/// (inverse: frame row -> drawing row) and a shear proportional to the height above the knee line.
func bend(_ k: Int, to t: CGPoint) -> Img {
    let img = uppers[k], h = heads[k]
    var src: [Double] = [kneeY], dst: [Double] = [kneeY]
    if let ht = hemTarget { src.append(spec.hems![k]); dst.append(ht) }
    if let bt = beltTarget { src.append(beltRows![k]); dst.append(bt) }
    src.append(Double(h.y)); dst.append(Double(t.y))
    func sourceRow(_ y: Double) -> Double {
        // dst runs from the knee (largest row) up to the head (smallest); extrapolate past either end
        var i = 0
        while i < dst.count - 2 && y < dst[i + 1] { i += 1 }
        return src[i] + (y - dst[i]) * (src[i + 1] - src[i]) / (dst[i + 1] - dst[i])
    }
    let dx = Double(t.x - h.x), l = kneeY - Double(h.y)
    // the push on the back of the hips: full from 90 px behind the knee point backwards, nothing from 20 px
    // in front of it; full between 90 px above the belt and 25 px above the knee line, fading to nothing
    // 60 px further up and at the knee line itself
    let back = spec.backs.map { $0[k] } ?? 0, belt = beltTarget ?? kneeY - 130
    func push(_ x: Double, _ y: Double) -> Double {
        guard back != 0 else { return 0 }
        let wx = min(1, max(0, (x - (kneeX - 20)) / 110))
        let top = belt - 90, low = kneeY - 25
        let wy = y < top ? max(0, 1 - (top - y) / 60) : y > low ? max(0, (kneeY - y) / 25) : 1
        return back * wx * wy
    }
    var o = Img(repeating: 0, count: W * H * 4)
    for y in 0..<H {
        for x in 0..<W {
            let sy = sourceRow(Double(y) - push(Double(x), Double(y)))
            let shift = dx * (kneeY - sy) / l
            sample(img, Double(x) - shift, sy, &o, (y * W + x) * 4, 1)
        }
    }
    return o
}
/// optical flow from the first picture to the second, x right, y down, one vector per pixel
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

// MARK: the head's path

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
func pathPoint(_ f: Double) -> CGPoint {
    guard let i = path.firstIndex(where: { $0.1 >= f }), i > 0 else { return path[0].0 }
    let (p, a) = path[i - 1], (q, b) = path[i]; let t = b > a ? (f - a) / (b - a) : 0
    return CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t)
}

// MARK: render

try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
save(legs, "legs.png")
var frameHeads: [CGPoint] = []
for i in 0..<N {
    let f = Double(i) / Double(N - 1), h = pathPoint(f)
    let k = min(nodeAt.lastIndex(where: { $0 <= f }) ?? 0, nodes.count - 2)
    let t = (f - nodeAt[k]) / (nodeAt[k + 1] - nodeAt[k])
    // segment k runs from node k to node k + 1; node 0 (upright) and node 1 are both drawing 0
    let a = max(k - 1, 0), b = k
    let img = (a == b || t < 0.001) ? bend(a, to: h) : t > 0.999 ? bend(b, to: h) : morph(bend(a, to: h), bend(b, to: h), t)
    save(img, String(format: "upper-%02d.png", i))
    frameHeads.append(h)
}

// MARK: puppet.json for PalFigure

// the shadow: under both feet (bottom 10% of the legs), its centre line a little above the lowest pixel
var bottom = H - 1; while bottom > 0 && !(0..<W).contains(where: { opaque(legs, $0, bottom) }) { bottom -= 1 }
var fl = W, fr = 0
for y in (bottom - H / 10)...bottom { for x in 0..<W where opaque(legs, x, y) { fl = min(fl, x); fr = max(fr, x) } }
func pt(_ p: CGPoint) -> String { String(format: "[%.1f, %.1f]", p.x, p.y) }
let json = """
{
  "canvas": [\(W), \(H)],
  "knee": [\(kneeX), \(kneeY)],
  "feet": { "x": \(Double(fl + fr) / 2), "width": \(fr - fl), "floor": \(bottom - 5) },
  "standTall": \(pt(standTall)),
  "heads": [\(frameHeads.map(pt).joined(separator: ", "))]
}

"""
try! json.write(to: out.appendingPathComponent("puppet.json"), atomically: true, encoding: .utf8)
print("wrote legs.png, upper-00 ... upper-\(String(format: "%02d", N - 1)).png and puppet.json to \(out.path)")
