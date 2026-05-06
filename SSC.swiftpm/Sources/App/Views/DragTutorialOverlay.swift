import SwiftUI

/// A one-time animated overlay showing a ghost hand dragging a block from the palette to the workspace.
/// Loops until the user completes their first drag, then never shows again.
struct DragTutorialOverlay: View {
    let paletteWidth: CGFloat
    let sidebarWidth: CGFloat
    let isPortrait: Bool

    // Animation timeline driven by a repeating timer
    @State private var phase: CGFloat = 0
    @State private var loopTimer: Timer?

    private let animationDuration: CGFloat = 1.5
    private let pauseDuration: CGFloat = 0.5

    private let blockColor = WorkspaceBlockType.algebra.color

    var body: some View {
        GeometryReader { geo in
            let origin = paletteOrigin(in: geo.size)
            let target = workspaceTarget(in: geo.size)
            let pos = currentPosition(from: origin, to: target)

            ZStack {
                // Ghost block
                ghostBlock
                    .position(pos)

                // Hand icon
                Image(systemName: "hand.point.up.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.white.opacity(handOpacity))
                    .position(x: pos.x + 15, y: pos.y + 28)

                // Instructional label
                Text("Drag blocks from the palette to build your proof")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 240)
                    .position(x: target.x, y: target.y + 55)
                    .opacity(labelOpacity)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear { startLoop() }
        .onDisappear { loopTimer?.invalidate() }
    }

    // MARK: - Position Computation

    private func paletteOrigin(in size: CGSize) -> CGPoint {
        if isPortrait {
            // Horizontal palette at bottom (120pt tall)
            // Algebra is the 3rd block in the horizontal scroll
            return CGPoint(x: size.width * 0.35, y: size.height - 60 + 44)
        } else {
            // Vertical palette on left — "BLOCKS" header ~40pt, each block ~54pt (44+10 spacing)
            // Algebra is index 2: y ≈ 40 + 2*54 + 22 = 170pt from top of palette
            return CGPoint(x: paletteWidth / 2, y: 170 + 44)
        }
    }

    private func workspaceTarget(in size: CGSize) -> CGPoint {
        if isPortrait {
            // Workspace occupies the top portion (above the 120pt palette)
            return CGPoint(x: (size.width - sidebarWidth) / 2, y: 200 + 44)
        } else {
            // Workspace is between palette and sidebar — slightly below palette origin
            let workspaceCenter = paletteWidth + (size.width - paletteWidth - sidebarWidth) / 2
            return CGPoint(x: workspaceCenter, y: 230 + 44)
        }
    }

    // MARK: - Ghost Block

    private var ghostBlock: some View {
        HStack(spacing: 6) {
            Image(systemName: WorkspaceBlockType.algebra.icon)
                .font(.system(size: 12, weight: .bold))
            Text(WorkspaceBlockType.algebra.displayName.uppercased())
                .font(.caption2.weight(.heavy))
            Spacer()
        }
        .foregroundStyle(.white.opacity(0.6))
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            ScratchBlockShape(hasTopNotch: true, hasBottomTab: true, notchDepth: 6)
                .fill(blockColor.opacity(0.45))
        )
        .frame(width: 160)
        .scaleEffect(pressScale)
        .shadow(color: blockColor.opacity(shadowOpacity), radius: 4, y: 2)
        .opacity(blockOpacity)
    }

    // MARK: - Phase-driven properties

    // Phase mapping (0–1):
    //   0.00–0.10  appear + press down
    //   0.10–0.70  move along curve
    //   0.70–0.80  arrive + spring settle
    //   0.80–1.00  fade out

    private var moveT: CGFloat {
        max(0, min(1, (phase - 0.10) / 0.60))
    }

    private func currentPosition(from origin: CGPoint, to target: CGPoint) -> CGPoint {
        let ctrl = CGPoint(
            x: (origin.x + target.x) / 2,
            y: min(origin.y, target.y) - 40
        )
        return quadBezier(from: origin, control: ctrl, to: target, t: easeInOut(moveT))
    }

    private var pressScale: CGFloat {
        if phase < 0.10 {
            return 1.0 + 0.05 * (phase / 0.10)
        } else if phase > 0.70 && phase <= 0.80 {
            let t = (phase - 0.70) / 0.10
            return 1.05 - 0.05 * t
        } else if phase <= 0.70 {
            return 1.05
        }
        return 1.0
    }

    private var shadowOpacity: CGFloat {
        phase < 0.80 ? 0.3 : 0.3 * max(0, 1 - (phase - 0.80) / 0.20)
    }

    private var blockOpacity: CGFloat {
        if phase < 0.05 {
            return phase / 0.05 * 0.5
        } else if phase > 0.80 {
            return 0.5 * max(0, 1 - (phase - 0.80) / 0.15)
        }
        return 0.5
    }

    private var handOpacity: CGFloat {
        if phase < 0.05 {
            return phase / 0.05 * 0.6
        } else if phase > 0.80 {
            return 0.6 * max(0, 1 - (phase - 0.80) / 0.15)
        }
        return 0.6
    }

    private var labelOpacity: CGFloat {
        if phase < 0.15 {
            return phase / 0.15
        } else if phase > 0.85 {
            return max(0, 1 - (phase - 0.85) / 0.15)
        }
        return 1.0
    }

    // MARK: - Helpers

    private func quadBezier(from: CGPoint, control: CGPoint, to: CGPoint, t: CGFloat) -> CGPoint {
        let x = (1-t)*(1-t)*from.x + 2*(1-t)*t*control.x + t*t*to.x
        let y = (1-t)*(1-t)*from.y + 2*(1-t)*t*control.y + t*t*to.y
        return CGPoint(x: x, y: y)
    }

    private func easeInOut(_ t: CGFloat) -> CGFloat {
        t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
    }

    private func startLoop() {
        runOneCycle()
    }

    private func runOneCycle() {
        phase = 0
        let start = CACurrentMediaTime()
        let duration = animationDuration
        let pause = pauseDuration
        loopTimer?.invalidate()
        loopTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { timer in
            let elapsed = CACurrentMediaTime() - start
            let newPhase = CGFloat(elapsed) / duration
            if newPhase >= 1.0 {
                timer.invalidate()
                Task { @MainActor in
                    phase = 1.0
                    DispatchQueue.main.asyncAfter(deadline: .now() + pause) {
                        runOneCycle()
                    }
                }
            } else {
                Task { @MainActor in
                    phase = newPhase
                }
            }
        }
    }
}
