import SwiftUI

// MARK: - First-Launch App Splash
// Two-page full-screen splash shown once on first app open.
// Text lives in `Content/AppSplashContent.swift`.

struct AppSplashView: View {
    let onDismiss: () -> Void

    @State private var currentPage: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var background: Color {
        colorScheme == .dark
            ? Color(red: 0.13, green: 0.11, blue: 0.09)
            : Color(red: 247/255, green: 240/255, blue: 228/255)
    }

    private var accent: Color { WorkspaceBlockType.introduce.color }

    private var pageCount: Int { 2 }
    private var isLastPage: Bool { currentPage == pageCount - 1 }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()

            TabView(selection: $currentPage) {
                logoPage.tag(0)
                animationPage.tag(1)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()

            VStack {
                Spacer()
                pageIndicators
                    .padding(.bottom, 16)
                primaryButton
                    .padding(.bottom, 40)
            }
        }
        .transition(.opacity)
    }

    // MARK: Pages

    private var logoPage: some View {
        VStack(spacing: 24) {
            Spacer()
            SplashLogo()
                .frame(width: 320, height: 320)

            VStack(spacing: 12) {
                Text(AppSplashContent.logoTitle)
                    .font(.custom("Bodoni 72", size: 56))
                Text(AppSplashContent.logoTagline)
                    .font(.system(.title3, design: .rounded).weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(AppSplashContent.logoBody)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 40)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var animationPage: some View {
        VStack(spacing: 24) {
            Spacer()
            ProofConstructionAnimation()
                .frame(maxWidth: 380, maxHeight: 320)
                .padding(.horizontal, 24)

            VStack(spacing: 10) {
                Text(AppSplashContent.animationTitle)
                    .font(.custom("Bodoni 72", size: 32))
                    .multilineTextAlignment(.center)
                Text(AppSplashContent.animationBody)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 40)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Controls

    private var pageIndicators: some View {
        HStack(spacing: 10) {
            ForEach(0..<pageCount, id: \.self) { index in
                Capsule()
                    .fill(index == currentPage ? accent : Color.secondary.opacity(0.3))
                    .frame(width: index == currentPage ? 24 : 8, height: 8)
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: currentPage)
            }
        }
    }

    private var primaryButton: some View {
        Button {
            if isLastPage {
                onDismiss()
            } else {
                if reduceMotion {
                    currentPage += 1
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        currentPage += 1
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(isLastPage ? AppSplashContent.getStartedButtonTitle : AppSplashContent.continueButtonTitle)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                if !isLastPage {
                    Image(systemName: "arrow.right")
                        .font(.callout.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 40)
            .padding(.vertical, 14)
            .background(Capsule().fill(accent))
            .shadow(color: accent.opacity(0.4), radius: 12, y: 6)
        }
        .accessibilityLabel(isLastPage ? "Get started" : "Continue to next page")
    }
}

// MARK: - Splash Logo (dark/light variants)
//
// Light mode: original AppLogo PNG.
// Dark mode: SwiftUI-rendered Sierpiński triangle (k=2) using the *exact* color
// values the menu's `SierpinskiTriangleView` uses (accentColor + the deep-blue
// gradient stop). This avoids needing a separate dark-mode PNG.

private struct SplashLogo: View {
    var body: some View {
        SierpinskiLogo()
    }
}

/// Static k=2 Sierpiński drawn with the same gradient/glow as `SierpinskiTriangleView`.
private struct SierpinskiLogo: View {
    var body: some View {
        GeometryReader { geo in
            // Inset the triangle from the canvas edges so the layered blur glow
            // has room to bloom without being clipped by the bounding box.
            let inset: CGFloat = 24
            let size = min(geo.size.width, geo.size.height) - inset * 2
            let height = size * sqrt(3) / 2
            let xOffset = (geo.size.width - size) / 2
            let yOffset = (geo.size.height - height) / 2

            let top = CGPoint(x: xOffset + size / 2, y: yOffset)
            let bottomLeft = CGPoint(x: xOffset, y: yOffset + height)
            let bottomRight = CGPoint(x: xOffset + size, y: yOffset + height)

            Canvas { context, _ in
                let gradient = Gradient(colors: [
                    Color.accentColor.opacity(0.85),
                    Color.accentColor,
                    Color(red: 0.1, green: 0.3, blue: 0.8)
                ])
                let bounds = CGRect(x: bottomLeft.x, y: top.y,
                                    width: bottomRight.x - bottomLeft.x,
                                    height: bottomLeft.y - top.y)

                // Outer outline
                var outline = Path()
                outline.move(to: top)
                outline.addLine(to: bottomRight)
                outline.addLine(to: bottomLeft)
                outline.closeSubpath()
                context.stroke(outline, with: .color(Color.accentColor.opacity(0.5)), lineWidth: 3)

                // Draw k=2 (9 solid triangles) using the same recursion as the menu
                drawK2(context: context, top: top, bottomLeft: bottomLeft, bottomRight: bottomRight,
                       gradient: gradient, gradientBounds: bounds)
            }
            .shadow(color: Color.accentColor.opacity(0.35), radius: 24, y: 10)
        }
        .accessibilityLabel("Provable Sierpiński logo")
    }

    private func subPositions(_ top: CGPoint, _ bl: CGPoint, _ br: CGPoint)
        -> [(top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint)]
    {
        let mL = midpoint(top, bl)
        let mR = midpoint(top, br)
        let mB = midpoint(bl, br)
        return [
            (top, mL, mR),
            (mR, mB, br),
            (mL, bl, mB)
        ]
    }

    private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }

    private func drawSolid(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        var path = Path()
        path.move(to: top)
        path.addLine(to: bottomRight)
        path.addLine(to: bottomLeft)
        path.closeSubpath()

        var outerGlow = context
        outerGlow.addFilter(.blur(radius: 8))
        outerGlow.stroke(path, with: .color(Color.accentColor.opacity(0.25)), lineWidth: 12)

        var midGlow = context
        midGlow.addFilter(.blur(radius: 4))
        midGlow.stroke(path, with: .color(Color.accentColor.opacity(0.4)), lineWidth: 6)

        context.fill(path, with: .linearGradient(
            gradient,
            startPoint: CGPoint(x: gradientBounds.midX, y: gradientBounds.minY),
            endPoint: CGPoint(x: gradientBounds.midX, y: gradientBounds.maxY)
        ))
        context.stroke(path, with: .color(Color.white.opacity(0.5)), lineWidth: 1.5)
    }

    private func drawK1(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        for pos in subPositions(top, bottomLeft, bottomRight) {
            drawSolid(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight,
                      gradient: gradient, gradientBounds: gradientBounds)
        }
    }

    private func drawK2(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        for pos in subPositions(top, bottomLeft, bottomRight) {
            drawK1(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight,
                   gradient: gradient, gradientBounds: gradientBounds)
        }
    }
}

// MARK: - Proof Construction Animation
//
// Single-source-of-truth state machine driven by one `.task`. Auto-cancels on
// view disappear so it cannot double-schedule (the previous DispatchQueue-based
// version self-recursed and could spawn parallel loops).

private struct ProofConstructionAnimation: View {

    private struct MiniBlock: Identifiable {
        let id = UUID()
        let type: WorkspaceBlockType
        let label: String
        let icon: String
    }

    private let blocks: [MiniBlock] = [
        MiniBlock(type: .assume,    label: "Assume a is even → a = 2k",  icon: WorkspaceBlockType.assume.icon),
        MiniBlock(type: .algebra,   label: "3a = 3(2k)",     icon: WorkspaceBlockType.algebra.icon),
        MiniBlock(type: .algebra, label: "3a = 2(3k)",     icon: WorkspaceBlockType.algebra.icon),
        MiniBlock(type: .therefore, label: "3a is even", icon: WorkspaceBlockType.therefore.icon)
    ]

    @State private var visibleCount: Int = 0
    @State private var completed: Bool = false
    @State private var glowPhase: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let goldColor = Color.adaptive(light: "C89E10", dark: "F5C518")

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                ForEach(Array(blocks.enumerated()), id: \.element.id) { idx, block in
                    miniBlockView(block, index: idx, total: blocks.count)
                        .opacity(idx < visibleCount ? 1 : 0)
                        .offset(y: idx < visibleCount ? 0 : -16)
                        .scaleEffect(idx < visibleCount ? 1 : 0.95)
                }
            }
            .scaleEffect(completed ? 1.025 : 1.0)
            .animation(.spring(response: 0.45, dampingFraction: 0.55), value: completed)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                glowPhase = 1.0
            }
        }
        .task { await runLoop() }
    }

    private func miniBlockView(_ block: MiniBlock, index: Int, total: Int) -> some View {
        let hasTopNotch = index > 0
        let hasBottomTab = index < total - 1
        let notchDepth: CGFloat = 6
        let shape = ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: notchDepth
        )

        return HStack(spacing: 10) {
            Image(systemName: block.icon)
                .font(.system(size: 14, weight: .bold))
            Text(block.label)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
            if completed {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(goldColor)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .foregroundStyle(.white)
        .padding(.top, hasTopNotch ? notchDepth + 10 : 10)
        .padding(.bottom, 10)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .background(
            shape
                .fill(block.type.color)
                .shadow(color: .black.opacity(0.18), radius: 2, y: 2)
        )
        .overlay(
            shape
                .stroke(goldColor, lineWidth: completed ? 2 : 0)
                .opacity(completed ? (0.6 + 0.4 * glowPhase) : 0)
        )
        .padding(.bottom, hasBottomTab ? notchDepth : 0)
        .padding(.top, hasTopNotch ? -notchDepth : 0) // tessellate with block above
        .padding(.horizontal, 6)
    }

    // MARK: Loop

    @MainActor
    private func runLoop() async {
        // Single async loop; auto-cancelled on disappear.
        while !Task.isCancelled {
            // Reset
            withAnimation(.easeOut(duration: 0.25)) {
                visibleCount = 0
                completed = false
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return }

            // Drop in blocks one by one
            let stepNs: UInt64 = reduceMotion ? 350_000_000 : 550_000_000
            for i in 1...blocks.count {
                if Task.isCancelled { return }
                if reduceMotion {
                    visibleCount = i
                } else {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) {
                        visibleCount = i
                    }
                }
                try? await Task.sleep(nanoseconds: stepNs)
            }

            if Task.isCancelled { return }

            // Completion
            if reduceMotion {
                completed = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.5)) {
                    completed = true
                }
            }

            // Hold completed state, then loop
            try? await Task.sleep(nanoseconds: 2_200_000_000)
        }
    }
}

#Preview {
    AppSplashView(onDismiss: {})
}
