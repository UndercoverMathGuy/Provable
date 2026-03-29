import SwiftUI

/// A Scratch-style block shape.
///
/// Layout: The shape is drawn within `rect` plus an extra `notchDepth` below
/// when `hasBottomTab` is true.  The *caller* is responsible for adding
/// `notchDepth` of bottom padding so the tab has room to draw without
/// being clipped.
///
/// When blocks stack, the bottom-tab of block N and the top-notch of
/// block N+1 occupy the *same vertical space* — they tessellate perfectly
/// with zero gap.  Achieve this by placing blocks with
/// `.padding(.top, -notchDepth)` on every block after the first.
struct ScratchBlockShape: Shape, @unchecked Sendable {
    var hasTopNotch: Bool
    var hasBottomTab: Bool
    var cornerRadius: CGFloat = 6
    var notchOffset: CGFloat = 36
    var notchWidth: CGFloat = 20
    var notchDepth: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let cr = cornerRadius
        let hw = notchWidth / 2

        // Body occupies the full rect height.
        // The bottom tab hangs *below* the rect.
        let top = rect.minY
        let bot = rect.maxY
        let tabBot = bot + (hasBottomTab ? notchDepth : 0)
        let left = rect.minX
        let right = rect.maxX

        var p = Path()

        // ── Start top-left ──
        p.move(to: CGPoint(x: left + cr, y: top))

        // ── Top edge (with optional notch) ──
        if hasTopNotch {
            let ns = left + notchOffset - hw
            let ne = left + notchOffset + hw
            p.addLine(to: CGPoint(x: ns, y: top))
            // Notch dips down into the block body
            p.addLine(to: CGPoint(x: ns + 4, y: top + notchDepth))
            p.addLine(to: CGPoint(x: ne - 4, y: top + notchDepth))
            p.addLine(to: CGPoint(x: ne, y: top))
        }
        p.addLine(to: CGPoint(x: right - cr, y: top))

        // ── Top-right corner ──
        p.addArc(center: CGPoint(x: right - cr, y: top + cr),
                 radius: cr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)

        // ── Right edge ──
        p.addLine(to: CGPoint(x: right, y: bot - cr))

        // ── Bottom-right corner ──
        p.addArc(center: CGPoint(x: right - cr, y: bot - cr),
                 radius: cr, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)

        // ── Bottom edge (with optional tab) ──
        if hasBottomTab {
            let ns = left + notchOffset + hw
            let ne = left + notchOffset - hw
            p.addLine(to: CGPoint(x: ns, y: bot))
            // Tab extends below
            p.addLine(to: CGPoint(x: ns - 4, y: tabBot))
            p.addLine(to: CGPoint(x: ne + 4, y: tabBot))
            p.addLine(to: CGPoint(x: ne, y: bot))
        }
        p.addLine(to: CGPoint(x: left + cr, y: bot))

        // ── Bottom-left corner ──
        p.addArc(center: CGPoint(x: left + cr, y: bot - cr),
                 radius: cr, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)

        // ── Left edge ──
        p.addLine(to: CGPoint(x: left, y: top + cr))

        // ── Top-left corner ──
        p.addArc(center: CGPoint(x: left + cr, y: top + cr),
                 radius: cr, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)

        p.closeSubpath()
        return p
    }
}
