import SwiftUI

/// A path in the figure's own 160 x 240 point space (the rect is ignored on purpose).
struct Figure: Shape {
    let build: @Sendable (inout Path) -> Void
    func path(in rect: CGRect) -> Path {
        var p = Path()
        build(&p)
        return p
    }
}

private extension Path {
    mutating func m(_ x: CGFloat, _ y: CGFloat) { move(to: CGPoint(x: x, y: y)) }
    mutating func l(_ x: CGFloat, _ y: CGFloat) { addLine(to: CGPoint(x: x, y: y)) }
    mutating func q(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
        addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
    }
}

/// The Pal: an original bear-cub martial artist in side profile, facing left.
/// Blue gi, black belt, big round head, short legs. 160 x 240 points.
/// `bow` (degrees) bends the upper body forward at the hips, `tall` (1...1.06) lifts the chest.
struct PalFigure: View {
    var bow: Double = 0
    var tall: CGFloat = 1

    // palette
    private let giLight = Color(red: 0.27, green: 0.50, blue: 0.90)
    private let giDark = Color(red: 0.14, green: 0.29, blue: 0.64)
    private let giLine = Color(red: 0.06, green: 0.13, blue: 0.33)
    private let collar = Color(red: 0.47, green: 0.67, blue: 0.98)
    private let furLight = Color(red: 0.70, green: 0.48, blue: 0.29)
    private let furDark = Color(red: 0.52, green: 0.33, blue: 0.19)
    private let furLine = Color(red: 0.28, green: 0.16, blue: 0.08)
    private let cream = Color(red: 0.98, green: 0.90, blue: 0.76)
    private let earInner = Color(red: 0.90, green: 0.64, blue: 0.58)
    private let nose = Color(red: 0.17, green: 0.10, blue: 0.07)
    private let belt = Color(red: 0.07, green: 0.07, blue: 0.08)

    private let hip = UnitPoint(x: 84.0 / 160.0, y: 146.0 / 240.0)
    private let shoulder = UnitPoint(x: 86.0 / 160.0, y: 104.0 / 240.0)
    private let neck = UnitPoint(x: 84.0 / 160.0, y: 94.0 / 240.0)

    private var eyesClosed: Bool { bow > 10 }
    /// Head tilts up a little when standing tall.
    private var chinUp: Double { Double(tall - 1) * -70 }

    var body: some View {
        ZStack {
            Ellipse().fill(.black.opacity(0.18)).frame(width: 84, height: 10).position(x: 80, y: 224)
            legs
            skirt
            upperBody
                .rotationEffect(.degrees(-bow), anchor: hip)
        }
        .frame(width: 160, height: 240)
        .scaleEffect(x: 1, y: tall, anchor: .bottom)
    }

    // MARK: legs, paws and tail (they stay put)

    private var legs: some View {
        ZStack {
            // tail peeking out under the jacket
            part(Figure { p in p.addEllipse(in: CGRect(x: 104, y: 158, width: 16, height: 15)) }, furLight, furDark, line: furLine)
            // back leg, further away
            part(Figure { p in
                p.m(82, 164); p.l(108, 164); p.q(104, 212, 110, 190); p.l(86, 212); p.q(82, 164, 81, 190)
                p.closeSubpath()
            }, giDark, giDark)
            part(Figure { p in p.addRoundedRect(in: CGRect(x: 80, y: 204, width: 32, height: 16), cornerSize: CGSize(width: 8, height: 8)) },
                 furDark, furDark, line: furLine)
            // front leg
            part(Figure { p in
                p.m(58, 164); p.l(88, 164); p.q(84, 213, 89, 190); p.l(62, 213); p.q(58, 164, 56, 190)
                p.closeSubpath()
            }, giLight, giDark)
            Figure { p in p.m(72, 176); p.q(71, 206, 75, 190) }
                .stroke(giLine.opacity(0.35), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            part(Figure { p in p.addRoundedRect(in: CGRect(x: 52, y: 205, width: 38, height: 17), cornerSize: CGSize(width: 8.5, height: 8.5)) },
                 furLight, furDark, line: furLine)
        }
    }

    /// Lower jacket and belt: they stay at the hips during the bow.
    private var skirt: some View {
        ZStack {
            part(Figure { p in
                p.m(55, 142); p.l(51, 170); p.q(113, 170, 82, 176); p.l(110, 142); p.closeSubpath()
            }, giLight, giDark)
            Figure { p in p.m(84, 156); p.l(85, 171) }
                .stroke(giLine.opacity(0.4), lineWidth: 1.3)
            // belt, knot and tails
            Figure { p in p.m(53, 141); p.l(111, 139); p.l(111, 150); p.l(54, 152); p.closeSubpath() }
                .fill(belt)
            RoundedRectangle(cornerRadius: 2.5).fill(belt).frame(width: 13, height: 13)
                .rotationEffect(.degrees(-5)).position(x: 54, y: 146)
            Figure { p in p.m(51, 150); p.q(47, 176, 45, 162); p.l(52, 176); p.q(56, 152, 52, 162) }
                .fill(belt)
            Figure { p in p.m(55, 151); p.q(57, 174, 54, 163); p.l(62, 173); p.q(59, 151, 60, 162) }
                .fill(belt)
        }
    }

    // MARK: upper body (bends at the hips)

    private var upperBody: some View {
        ZStack {
            // chubby jacket
            part(Figure { p in
                p.m(64, 94); p.q(55, 146, 46, 120); p.l(111, 144); p.q(104, 96, 118, 118)
                p.q(64, 94, 86, 86); p.closeSubpath()
            }, giLight, giDark)
            // cream chest fur in the collar opening
            Figure { p in p.m(62, 96); p.l(76, 96); p.l(62, 122); p.closeSubpath() }
                .fill(cream)
            // collar band
            Figure { p in p.m(76, 96); p.q(57, 138, 60, 116) }
                .stroke(collar, style: StrokeStyle(lineWidth: 5, lineCap: .round))
            Figure { p in p.m(79, 97); p.q(60, 139, 63, 117) }
                .stroke(giLine.opacity(0.45), style: StrokeStyle(lineWidth: 1, lineCap: .round))

            head
                .rotationEffect(.degrees(chinUp), anchor: neck)

            arm
                .rotationEffect(.degrees(bow * 0.55), anchor: shoulder)
        }
    }

    private var head: some View {
        ZStack {
            // far ear, then the head, then the near ear
            part(Figure { p in p.addEllipse(in: CGRect(x: 66, y: 16, width: 22, height: 22)) }, furDark, furDark, line: furLine)
            part(Figure { p in p.addEllipse(in: CGRect(x: 44, y: 24, width: 78, height: 74)) }, furLight, furDark, line: furLine)
            part(Figure { p in p.addEllipse(in: CGRect(x: 88, y: 18, width: 26, height: 26)) }, furLight, furDark, line: furLine)
            Ellipse().fill(earInner).frame(width: 13, height: 13).position(x: 100, y: 31)

            // snout and nose
            part(Figure { p in p.addEllipse(in: CGRect(x: 26, y: 58, width: 40, height: 30)) }, cream, cream, line: furLine)
            Figure { p in p.addRoundedRect(in: CGRect(x: 23, y: 60, width: 15, height: 11), cornerSize: CGSize(width: 5.5, height: 5.5)) }
                .fill(nose)
            Ellipse().fill(.white.opacity(0.6)).frame(width: 4, height: 2.5).position(x: 28, y: 62.5)
            // smile
            Figure { p in p.m(33, 78); p.q(46, 79, 39, 84) }
                .stroke(furLine, style: StrokeStyle(lineWidth: 2, lineCap: .round))

            // big shiny eye, or a happy closed eye while bowing
            if eyesClosed {
                Figure { p in p.m(51, 52); p.q(63, 52, 57, 58) }
                    .stroke(nose, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            } else {
                Ellipse().fill(nose).frame(width: 11, height: 14).position(x: 57, y: 50)
                Circle().fill(.white).frame(width: 4.5).position(x: 55, y: 46.5)
                Circle().fill(.white.opacity(0.8)).frame(width: 2).position(x: 59.5, y: 53)
            }
            // eyebrow, determined but friendly
            Figure { p in p.m(50, 38); p.q(64, 38, 57, 34) }
                .stroke(furLine, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            // cheek
            Ellipse().fill(earInner.opacity(0.55)).frame(width: 13, height: 8).position(x: 68, y: 70)
        }
    }

    private var arm: some View {
        ZStack {
            part(Figure { p in
                p.m(76, 100); p.q(97, 104, 90, 94); p.l(99, 140); p.l(80, 146); p.l(73, 128)
                p.q(76, 100, 69, 112); p.closeSubpath()
            }, giLight, giDark)
            Figure { p in p.m(76, 127); p.q(96, 124, 86, 130) }
                .stroke(giLine.opacity(0.35), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            // round paw
            part(Figure { p in p.addEllipse(in: CGRect(x: 78, y: 138, width: 22, height: 22)) }, furLight, furDark, line: furLine)
        }
    }

    // MARK: helpers

    private func part(_ shape: Figure, _ light: Color, _ dark: Color, line: Color? = nil) -> some View {
        shape
            .fill(LinearGradient(colors: [light, dark], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.stroke(line ?? giLine, style: StrokeStyle(lineWidth: 2, lineJoin: .round)))
    }
}
