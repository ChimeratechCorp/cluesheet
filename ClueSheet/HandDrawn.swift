import SwiftUI

/// A mark the player makes on a card name, the way they would with a pen
/// on the paper pad.
enum NameMark: String, Codable {
    case crossedOut, circled

    /// Tapping a name goes: crossed out, then circled, then clear again.
    static func next(after mark: NameMark?) -> NameMark? {
        switch mark {
        case nil: return .crossedOut
        case .crossedOut: return .circled
        case .circled: return nil
        }
    }
}

/// Draws a name mark over a card name in a loose, hand-drawn stroke. Each
/// card gets its own slight wobble, the same every time it's drawn, so the
/// sheet doesn't look stamped.
struct NameMarkView: View {
    let mark: NameMark
    let seed: String

    @State private var drawn: CGFloat = 0

    var body: some View {
        shape
            .trim(from: 0, to: drawn)
            .stroke(color, style: StrokeStyle(lineWidth: ScribbledLoop.lineWidth, lineCap: .round, lineJoin: .round))
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.3)) { drawn = 1 }
            }
    }

    private var shape: AnyShape {
        let jitter = Jitter(seed)
        switch mark {
        case .crossedOut: return AnyShape(ScribbledLine(jitter: jitter))
        case .circled: return AnyShape(ScribbledLoop(jitter: jitter))
        }
    }

    private var color: Color {
        mark == .circled ? Theme.accent : Theme.primaryText.opacity(0.75)
    }
}

/// Repeatable "random" numbers from a card name. String.hashValue changes
/// from launch to launch, so this rolls its own.
struct Jitter {
    private var values: [CGFloat] = []

    init(_ seed: String) {
        var state: UInt64 = 1469598103934665603
        for byte in seed.utf8 {
            state = (state ^ UInt64(byte)) &* 1099511628211
        }
        for _ in 0..<8 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            values.append(CGFloat(state >> 33) / CGFloat(UInt32.max >> 1) * 2 - 1)
        }
    }

    /// A value between -1 and 1.
    subscript(i: Int) -> CGFloat { values[i % values.count] }
}

/// A quick pen stroke through the text: starts a little before it, ends a
/// little after, slightly tilted and never quite straight. A name on two
/// lines gets a stroke through each.
struct ScribbledLine: Shape {
    let jitter: Jitter

    func path(in rect: CGRect) -> Path {
        let lines: [CGFloat] = rect.height > 28 ? [0.25, 0.75] : [0.5]
        var path = Path()
        for line in lines {
            let y = rect.minY + rect.height * line + 1
            let start = CGPoint(x: rect.minX - 4 - 2 * jitter[0], y: y + 2.5 * jitter[1])
            let end = CGPoint(x: rect.maxX + 4 + 2 * jitter[2], y: y + 2.5 * jitter[3])
            path.move(to: start)
            path.addCurve(to: end,
                          control1: CGPoint(x: rect.minX + rect.width * 0.3, y: y + 3 * jitter[4]),
                          control2: CGPoint(x: rect.minX + rect.width * 0.7, y: y + 3 * jitter[5]))
        }
        return path
    }
}

/// A loop drawn around the text in one go: a little lopsided, tilted, and
/// overshooting where it started rather than closing neatly.
///
/// It reaches at most `overshoot` points past each side of the text, so the
/// name column keeps that much space clear and the loop never touches the
/// first square.
struct ScribbledLoop: Shape {
    let jitter: Jitter

    static let lineWidth: CGFloat = 2
    /// The farthest the loop reaches past the left or right of the text,
    /// stroke included: (half width + 7) × the widest wobble (1 + 0.035 +
    /// 0.05), plus tilt and half the stroke, for names up to 120 pt wide.
    /// Wider names wobble no more than that.
    static let overshoot: CGFloat = 15

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2 + 7
        // A name on two lines nearly fills its row, so stay inside it.
        let ry = min(rect.height / 2 + 6, 19)
        let tilt = 0.04 * jitter[0]
        let start = -2.4 + 0.4 * jitter[1]
        let sweep = 2 * CGFloat.pi + 0.5 + 0.2 * jitter[2]
        let phase = 3 * jitter[3]
        let steps = 48

        var path = Path()
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let angle = start + sweep * t
            // Wobble a little, and widen as the pen goes round so the end
            // passes outside the start.
            let r = 1 + 0.035 * sin(3 * angle + phase) + 0.05 * t
            let x = (rx + min(rx, 67) * (r - 1)) * cos(angle)
            let y = ry * r * sin(angle)
            let point = CGPoint(x: center.x + x * cos(tilt) - y * sin(tilt),
                                y: center.y + x * sin(tilt) + y * cos(tilt))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}
