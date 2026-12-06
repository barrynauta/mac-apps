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

/// The Pal: an original martial artist in side profile, facing left.
/// Blue gi, black belt, bare feet, short dark hair. 160 x 240 points.
/// `bow` (degrees) bends the upper body forward at the hips, `tall` (1...1.06) lifts the chest.
struct PalFigure: View {
    var bow: Double = 0
    var tall: CGFloat = 1

    // palette
    private let giLight = Color(red: 0.26, green: 0.47, blue: 0.86)
    private let giDark = Color(red: 0.13, green: 0.27, blue: 0.60)
    private let giLine = Color(red: 0.06, green: 0.13, blue: 0.33)
    private let collar = Color(red: 0.42, green: 0.62, blue: 0.95)
    private let skinLight = Color(red: 0.96, green: 0.79, blue: 0.64)
    private let skinDark = Color(red: 0.84, green: 0.62, blue: 0.47)
    private let skinLine = Color(red: 0.47, green: 0.29, blue: 0.19)
    private let hair = Color(red: 0.11, green: 0.09, blue: 0.09)
    private let belt = Color(red: 0.07, green: 0.07, blue: 0.08)

    private let hip = UnitPoint(x: 80.0 / 160.0, y: 118.0 / 240.0)
    private let shoulder = UnitPoint(x: 80.0 / 160.0, y: 62.0 / 240.0)
    private let neck = UnitPoint(x: 77.0 / 160.0, y: 46.0 / 240.0)

    private var eyesClosed: Bool { bow > 10 }
    /// Head tilts up a little when standing tall.
    private var chinUp: Double { Double(tall - 1) * -60 }

    var body: some View {
        ZStack {
            Ellipse().fill(.black.opacity(0.18)).frame(width: 78, height: 9).position(x: 74, y: 233)
            legs
            skirt
            upperBody
                .rotationEffect(.degrees(-bow), anchor: hip)
        }
        .frame(width: 160, height: 240)
        .scaleEffect(x: 1, y: tall, anchor: .bottom)
    }

    // MARK: legs and feet

    private var legs: some View {
        ZStack {
            // back leg (further away, darker)
            part(Figure { p in
                p.m(77, 136); p.l(97, 134); p.q(92, 214, 99, 176); p.l(80, 216); p.q(77, 136, 79, 176)
                p.closeSubpath()
            }, giDark, giDark.opacity(0.9))
            part(Figure { p in
                p.m(80, 212); p.l(92, 212); p.l(94, 225); p.q(95, 231, 97, 229)
                p.l(70, 232); p.q(68, 226, 64, 230); p.q(80, 212, 70, 220); p.closeSubpath()
            }, skinDark, skinDark, line: skinLine)

            // front leg
            part(Figure { p in
                p.m(62, 136); p.l(84, 136); p.q(79, 216, 86, 178); p.l(65, 216); p.q(62, 136, 60, 176)
                p.closeSubpath()
            }, giLight, giDark)
            // trouser fold
            Figure { p in p.m(72, 150); p.q(71, 200, 75, 175) }
                .stroke(giLine.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            part(Figure { p in
                p.m(66, 213); p.l(79, 213); p.l(81, 226); p.q(82, 232, 84, 230)
                p.l(52, 233); p.q(48, 229, 50, 232); p.q(55, 225, 50, 226); p.q(66, 213, 60, 220)
                p.closeSubpath()
            }, skinLight, skinDark, line: skinLine)
        }
    }

    // MARK: upper body (bends at the hips)

    private var upperBody: some View {
        ZStack {
            // jacket: chest, back and the skirt below the belt
            part(Figure { p in
                p.m(66, 52); p.q(57, 72, 59, 57); p.q(61, 121, 54, 96); p.l(97, 119)
                p.q(98, 64, 101, 92); p.q(84, 50, 97, 52)
                p.closeSubpath()
            }, giLight, giDark)
            // back seam
            Figure { p in p.m(92, 66); p.q(93, 112, 96, 90) }
                .stroke(giLine.opacity(0.25), lineWidth: 1.2)

            neckAndHead
                .rotationEffect(.degrees(chinUp), anchor: neck)

            // collar band crossing the chest
            Figure { p in p.m(72, 52); p.q(66, 104, 65, 76) }
                .stroke(collar, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            Figure { p in p.m(75, 54); p.q(69, 104, 68, 78) }
                .stroke(giLine.opacity(0.45), style: StrokeStyle(lineWidth: 1, lineCap: .round))

            arm
                .rotationEffect(.degrees(bow * 0.55), anchor: shoulder)
        }
    }

    /// Lower jacket and belt: they stay at the hips during the bow.
    private var skirt: some View {
        ZStack {
            part(Figure { p in
                p.m(61, 114); p.l(58, 144); p.q(99, 144, 80, 148); p.l(97, 112); p.closeSubpath()
            }, giLight, giDark)
            Figure { p in p.m(80, 128); p.l(81, 145) }
                .stroke(giLine.opacity(0.4), lineWidth: 1.2)
            beltView
        }
    }

    private var neckAndHead: some View {
        ZStack {
            // neck
            part(Figure { p in
                p.m(69, 34); p.l(84, 34); p.l(87, 56); p.l(68, 56); p.closeSubpath()
            }, skinDark, skinDark, line: skinLine)
            // head in profile: forehead, nose, lips, chin, jaw, back of skull
            part(Figure { p in
                p.m(76, 8); p.q(94, 26, 93, 9); p.q(86, 42, 95, 37); p.l(73, 46)
                p.q(63, 41, 66, 47); p.l(62, 37); p.q(60, 33, 59, 36); p.l(60, 31)
                p.q(55, 27, 57, 30); p.l(54, 26); p.q(60, 21, 56, 22); p.q(61, 12, 59, 16)
                p.q(76, 8, 66, 8); p.closeSubpath()
            }, skinLight, skinDark, line: skinLine)
            // ear
            Ellipse().fill(skinDark).overlay(Ellipse().stroke(skinLine, lineWidth: 1.2))
                .frame(width: 7, height: 10).position(x: 82, y: 27)
            // short hair, swept back
            Figure { p in
                p.m(60, 15); p.q(76, 4, 63, 5); p.q(95, 22, 94, 4); p.q(90, 36, 97, 31)
                p.l(86, 33); p.q(84, 20, 86, 23); p.q(64, 17, 75, 14); p.closeSubpath()
            }
            .fill(hair)
            // brow and eye
            Figure { p in p.m(61, 18); p.q(69, 18, 65, 16) }
                .stroke(hair, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            if eyesClosed {
                Figure { p in p.m(62, 24); p.q(68, 24, 65, 26) }
                    .stroke(hair, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            } else {
                Ellipse().fill(hair).frame(width: 3.6, height: 4.4).position(x: 64.5, y: 23.5)
            }
            // mouth, a calm half smile
            Figure { p in p.m(60, 35); p.q(65, 35, 62.5, 36.5) }
                .stroke(skinLine, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
        }
    }

    private var beltView: some View {
        ZStack {
            Figure { p in p.m(60, 114); p.l(97, 111); p.l(97, 121); p.l(61, 124); p.closeSubpath() }
                .fill(belt)
            // knot at the front and the two tails
            RoundedRectangle(cornerRadius: 2).fill(belt).frame(width: 11, height: 11)
                .rotationEffect(.degrees(-5)).position(x: 61, y: 119)
            Figure { p in p.m(59, 122); p.q(55, 146, 54, 133); p.l(59, 146); p.q(63, 124, 59, 133) }
                .fill(belt)
            Figure { p in p.m(62, 123); p.q(63, 145, 61, 134); p.l(67, 144); p.q(65, 123, 66, 133) }
                .fill(belt)
        }
    }

    private var arm: some View {
        ZStack {
            // sleeve
            part(Figure { p in
                p.m(72, 58); p.q(91, 63, 84, 52); p.l(90, 104); p.l(88, 135); p.l(72, 136)
                p.l(70, 104); p.q(72, 58, 67, 74); p.closeSubpath()
            }, giLight, giDark)
            Figure { p in p.m(73, 101); p.q(88, 102, 80, 105) }
                .stroke(giLine.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            // open hand resting along the thigh
            part(Figure { p in
                p.m(74, 134); p.l(86, 134); p.q(85, 156, 89, 147); p.q(74, 154, 79, 161)
                p.q(74, 134, 70, 144); p.closeSubpath()
            }, skinLight, skinDark, line: skinLine)
        }
    }

    // MARK: helpers

    private func part(_ shape: Figure, _ light: Color, _ dark: Color, line: Color? = nil) -> some View {
        shape
            .fill(LinearGradient(colors: [light, dark], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(shape.stroke(line ?? giLine, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round)))
    }
}
