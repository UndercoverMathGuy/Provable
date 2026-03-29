import SwiftUI
import UIKit

/// Bright gold yellow glow color used for success outlines — adaptive for light/dark.
private let glowGold = Color.adaptive(light: "C89E10", dark: "F5C518")

struct GlowingOutline: ViewModifier {
    let isExecuted: Bool
    let isFailure: Bool
    let isProofComplete: Bool
    let blockShape: ScratchBlockShape

    @State private var pulsePhase: CGFloat = 0
    @State private var glowMultiplier: CGFloat = 1.0
    @State private var blockScale: CGFloat = 1.0
    @State private var ringScale: CGFloat = 1.0
    @State private var ringOpacity: CGFloat = 0.0

    func body(content: Content) -> some View {
        content
            .scaleEffect(blockScale)
            // Failure: red glow
            .overlay(failureOverlay)
            // Success: layered gold glow
            .overlay(glowLayer1)
            .overlay(glowLayer2)
            .overlay(glowLayer3)
            // Sonar ring (completion phase 2)
            .overlay(sonarRing)
            .onAppear {
                if isExecuted && !isFailure {
                    startPulse()
                }
            }
            .onChange(of: isExecuted) { _, executed in
                if executed && !isFailure {
                    startPulse()
                } else {
                    pulsePhase = 0
                }
            }
            .onChange(of: isProofComplete) { _, complete in
                if complete {
                    triggerBulgeSequence()
                }
            }
    }

    // MARK: - Failure Overlay (red glow)

    @ViewBuilder
    private var failureOverlay: some View {
        if isFailure {
            // Layer 1: Sharp red outline
            blockShape
                .stroke(Color.red, lineWidth: 2.0)
                .opacity(0.9)
            // Layer 2: Inner glow
            blockShape
                .stroke(Color.red, lineWidth: 4)
                .blur(radius: 3)
                .opacity(0.4)
            // Layer 3: Outer glow
            blockShape
                .stroke(Color.red, lineWidth: 8)
                .blur(radius: 6)
                .opacity(0.2)
        }
    }

    // MARK: - Glow Layers (gold, only when executed successfully)

    @ViewBuilder
    private var glowLayer1: some View {
        if isExecuted && !isFailure {
            blockShape
                .stroke(glowGold, lineWidth: 2 * glowMultiplier)
                .opacity(0.7 + 0.3 * pulsePhase)
        }
    }

    @ViewBuilder
    private var glowLayer2: some View {
        if isExecuted && !isFailure {
            blockShape
                .stroke(glowGold, lineWidth: 6 * glowMultiplier)
                .blur(radius: 4)
                .opacity(0.3 + 0.1 * pulsePhase)
        }
    }

    @ViewBuilder
    private var glowLayer3: some View {
        if isExecuted && !isFailure {
            blockShape
                .stroke(glowGold, lineWidth: 12 * glowMultiplier)
                .blur(radius: 8)
                .opacity(0.1 + 0.05 * pulsePhase)
        }
    }

    // MARK: - Sonar Ring

    @ViewBuilder
    private var sonarRing: some View {
        if isExecuted && !isFailure {
            blockShape
                .stroke(glowGold, lineWidth: 2)
                .scaleEffect(ringScale)
                .opacity(ringOpacity)
        }
    }

    // MARK: - Pulse Animation

    private func startPulse() {
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            pulsePhase = 1.0
        }
    }

    // MARK: - Bulge Sequence

    private func triggerBulgeSequence() {
        // Phase 1: Swell
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            glowMultiplier = 2.0
            blockScale = 1.03
        }

        // Phase 2: Sonar ring
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            ringOpacity = 0.6
            ringScale = 1.0
            withAnimation(.easeOut(duration: 0.3)) {
                ringScale = 1.15
                ringOpacity = 0.0
            }
        }

        // Phase 3: Settle back
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                glowMultiplier = 1.0
                blockScale = 1.0
            }
        }
    }
}

extension View {
    func glowingOutline(
        isExecuted: Bool,
        isFailure: Bool,
        isProofComplete: Bool,
        blockShape: ScratchBlockShape
    ) -> some View {
        self.modifier(GlowingOutline(
            isExecuted: isExecuted,
            isFailure: isFailure,
            isProofComplete: isProofComplete,
            blockShape: blockShape
        ))
    }
}

// MARK: - RoundedRectangle variant for CasesBlockView

struct RoundedGlowingOutline: ViewModifier {
    let isExecuted: Bool
    let isFailure: Bool
    let isProofComplete: Bool
    let cornerRadius: CGFloat

    @State private var pulsePhase: CGFloat = 0
    @State private var glowMultiplier: CGFloat = 1.0
    @State private var blockScale: CGFloat = 1.0

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius) }

    func body(content: Content) -> some View {
        content
            .scaleEffect(blockScale)
            .overlay(failureGlow)
            .overlay(glowLayer1)
            .overlay(glowLayer2)
            .onAppear {
                if isExecuted && !isFailure { startPulse() }
            }
            .onChange(of: isExecuted) { _, executed in
                if executed && !isFailure { startPulse() } else { pulsePhase = 0 }
            }
            .onChange(of: isProofComplete) { _, complete in
                if complete { triggerBulge() }
            }
    }

    @ViewBuilder
    private var failureGlow: some View {
        if isFailure {
            shape.stroke(Color.red, lineWidth: 2.0).opacity(0.9)
            shape.stroke(Color.red, lineWidth: 4).blur(radius: 3).opacity(0.4)
            shape.stroke(Color.red, lineWidth: 8).blur(radius: 6).opacity(0.2)
        }
    }
    
    @ViewBuilder
    private var glowLayer1: some View {
        if isExecuted && !isFailure {
            shape
                .stroke(glowGoldColor, lineWidth: 2 * glowMultiplier)
                .opacity(0.7 + 0.3 * pulsePhase)
        }
    }

    @ViewBuilder
    private var glowLayer2: some View {
        if isExecuted && !isFailure {
            shape
                .stroke(glowGoldColor, lineWidth: 6 * glowMultiplier)
                .blur(radius: 4)
                .opacity(0.3 + 0.1 * pulsePhase)
        }
    }

    private var glowGoldColor: Color { .adaptive(light: "C89E10", dark: "F5C518") }

    private func startPulse() {
        withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
            pulsePhase = 1.0
        }
    }

    private func triggerBulge() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            glowMultiplier = 2.0
            blockScale = 1.02
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) {
                glowMultiplier = 1.0
                blockScale = 1.0
            }
        }
    }
}

extension View {
    func roundedGlowingOutline(
        isExecuted: Bool,
        isFailure: Bool,
        isProofComplete: Bool,
        cornerRadius: CGFloat = 8
    ) -> some View {
        self.modifier(RoundedGlowingOutline(
            isExecuted: isExecuted,
            isFailure: isFailure,
            isProofComplete: isProofComplete,
            cornerRadius: cornerRadius
        ))
    }
}
