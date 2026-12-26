import SwiftUI

/// Native vector rendering of the finalized Reword (-5° Sweet Spot) brand mark.
/// Transparent freeform silhouette with exact geometry matching Support/AppIcon.png.
public struct RewordLogo: View {
    public var size: CGFloat

    public init(size: CGFloat = 52) {
        self.size = size
    }

    public var body: some View {
        let s = size / 512.0
        ZStack {
            // Subtle white backing rim so dark stem stays readable on dark hero banners
            RewordStemShape()
                .stroke(Color.white.opacity(0.28), style: StrokeStyle(lineWidth: 16 * s, lineCap: .round, lineJoin: .round))
            RewordStemShape()
                .fill(LinearGradient(
                    colors: [Color(red: 0.149, green: 0.129, blue: 0.259), Color(red: 0.055, green: 0.047, blue: 0.102)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))

            RewordArrowShape()
                .fill(LinearGradient(
                    colors: [Color(red: 0.690, green: 0.259, blue: 1.0), Color(red: 0.494, green: 0.086, blue: 0.941), Color(red: 0.318, green: 0.039, blue: 0.659)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .shadow(color: Color(red: 0.416, green: 0.063, blue: 0.863).opacity(0.45), radius: 10 * s, y: 6 * s)

            RewordRibbonShape()
                .fill(LinearGradient(
                    colors: [Color(red: 0.949, green: 0.941, blue: 0.984), Color(red: 0.831, green: 0.812, blue: 0.914), Color(red: 0.651, green: 0.627, blue: 0.769), Color(red: 0.247, green: 0.224, blue: 0.361), Color(red: 0.071, green: 0.063, blue: 0.122)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ))
                .shadow(color: Color.black.opacity(0.26), radius: 8 * s, y: 5 * s)

            Circle()
                .fill(RadialGradient(
                    colors: [Color(red: 0.737, green: 0.310, blue: 1.0), Color(red: 0.541, green: 0.078, blue: 0.961), Color(red: 0.365, green: 0.027, blue: 0.741)],
                    center: UnitPoint(x: 0.38, y: 0.3), startRadius: 0, endRadius: 36 * s
                ))
                .frame(width: 64 * s, height: 64 * s)
                .position(x: 404 * s, y: 102 * s)
                .shadow(color: Color(red: 0.541, green: 0.078, blue: 0.961).opacity(0.45), radius: 8 * s, y: 4 * s)
        }
        .frame(width: size, height: size)
        .scaleEffect(0.92)
        .rotationEffect(.degrees(-5))
        .accessibilityHidden(true)
    }
}

private struct RewordStemShape: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 512.0, sy = r.height / 512.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
        var path = Path()
        path.move(to: p(150, 132))
        path.addLine(to: p(210, 132))
        path.addLine(to: p(210, 262))
        path.addCurve(to: p(202, 277), control1: p(210, 268), control2: p(207, 273))
        path.addLine(to: p(166, 307))
        path.addCurve(to: p(150, 299), control1: p(157, 314), control2: p(150, 309))
        path.closeSubpath()
        return path
    }
}

private struct RewordArrowShape: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 512.0, sy = r.height / 512.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
        var path = Path()
        path.move(to: p(134, 348))
        path.addLine(to: p(194, 302))
        path.addCurve(to: p(211, 311), control1: p(202, 296), control2: p(211, 301))
        path.addLine(to: p(211, 332))
        path.addLine(to: p(358, 332))
        path.addCurve(to: p(374, 350), control1: p(368, 332), control2: p(374, 340))
        path.addLine(to: p(374, 364))
        path.addCurve(to: p(358, 382), control1: p(374, 374), control2: p(368, 382))
        path.addLine(to: p(211, 382))
        path.addLine(to: p(211, 407))
        path.addCurve(to: p(194, 416), control1: p(211, 417), control2: p(202, 422))
        path.addLine(to: p(134, 370))
        path.addCurve(to: p(134, 348), control1: p(127, 364), control2: p(127, 354))
        path.closeSubpath()
        return path
    }
}

private struct RewordRibbonShape: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 512.0, sy = r.height / 512.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
        var path = Path()
        path.move(to: p(172, 110))
        path.addLine(to: p(286, 110))
        path.addCurve(to: p(383, 196), control1: p(344, 110), control2: p(383, 148))
        path.addCurve(to: p(325, 273), control1: p(383, 233), control2: p(360, 262))
        path.addLine(to: p(385, 352))
        path.addCurve(to: p(372, 384), control1: p(394, 364), control2: p(388, 384))
        path.addLine(to: p(348, 384))
        path.addCurve(to: p(324, 371), control1: p(338, 384), control2: p(330, 379))
        path.addLine(to: p(241, 268))
        path.addCurve(to: p(245, 241), control1: p(234, 260), control2: p(236, 247))
        path.addCurve(to: p(262, 237), control1: p(250, 238), control2: p(256, 237))
        path.addLine(to: p(282, 237))
        path.addCurve(to: p(321, 196), control1: p(306, 237), control2: p(321, 221))
        path.addCurve(to: p(282, 157), control1: p(321, 172), control2: p(306, 157))
        path.addLine(to: p(172, 157))
        path.addCurve(to: p(149, 133.5), control1: p(159, 157), control2: p(149, 147))
        path.addCurve(to: p(172, 110), control1: p(149, 120), control2: p(159, 110))
        path.closeSubpath()
        return path
    }
}
