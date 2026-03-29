import SwiftUI

/// A satisfying 3D-style pushable button that looks like a physical button.
/// Inspired by Duolingo's "Start" button with its thick bottom shadow.
struct PushButton<Label: View>: View {
    let color: Color
    let size: CGFloat
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    
    @State private var isPressed = false
    
    // Haptic generators - prepared for instant response
    private let pressHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let releaseHaptic = UIImpactFeedbackGenerator(style: .light)
    
    // Animation constants - tuned for satisfying feel
    private let pressDepth: CGFloat = 4
    private let bottomThickness: CGFloat = 6
    private let pressedThickness: CGFloat = 1
    
    init(
        color: Color = .purple,
        size: CGFloat = 60,
        action: @escaping () -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.color = color
        self.size = size
        self.action = action
        self.label = label
    }
    
    // Computed colors for the button
    private var darkColor: Color {
        color.mix(with: .black, by: 0.25)
    }
    
    private var lightColor: Color {
        color.mix(with: .white, by: 0.12)
    }
    
    private var slightlyDarkColor: Color {
        color.mix(with: .black, by: 0.08)
    }
    
    private var pressedColor: Color {
        color.mix(with: .black, by: 0.1)
    }
    
    var body: some View {
        // The entire button assembly moves down when pressed
        ZStack {
            // Bottom "thickness" — darker circle behind, always at bottom
            Circle()
                .fill(darkColor)
                .frame(width: size, height: size)
                .offset(y: bottomThickness)
            
            // Main button face - moves down when pressed
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            isPressed ? pressedColor : lightColor,
                            isPressed ? darkColor : slightlyDarkColor
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    // Subtle edge highlight - brighter when not pressed
                    Circle()
                        .stroke(Color.white.opacity(isPressed ? 0.05 : 0.15), lineWidth: 1.5)
                        .frame(width: size - 2, height: size - 2)
                )
            
            // Center icon
            label()
                .foregroundStyle(.white)
                .font(.system(size: size * 0.4, weight: .bold))
                .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        // Move the entire button face down when pressed (top edge moves too)
        .offset(y: isPressed ? pressDepth : 0)
        .shadow(
            color: color.opacity(isPressed ? 0.15 : 0.35),
            radius: isPressed ? 2 : 8,
            y: isPressed ? 1 : 4
        )
        .scaleEffect(isPressed ? 0.98 : 1.0)
        .onAppear {
            // Prepare haptics for instant response
            pressHaptic.prepare()
            releaseHaptic.prepare()
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        // Instant press-down animation
                        withAnimation(.easeOut(duration: 0.06)) {
                            isPressed = true
                        }
                        pressHaptic.impactOccurred(intensity: 0.8)
                    }
                }
                .onEnded { _ in
                    // Springy bounce-back animation
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.4, blendDuration: 0)) {
                        isPressed = false
                    }
                    releaseHaptic.impactOccurred(intensity: 0.5)
                    action()
                }
        )
    }
}

#Preview {
    VStack(spacing: 30) {
        // Play button
        PushButton(color: .green, size: 60) {
            print("Play tapped")
        } label: {
            Image(systemName: "play.fill")
        }
        
        // Check button
        PushButton(color: .blue, size: 50) {
            print("Check tapped")
        } label: {
            Image(systemName: "checkmark")
        }
        
        // Large start button
        PushButton(color: .purple, size: 80) {
            print("Start tapped")
        } label: {
            Image(systemName: "arrow.right")
        }
        
        // Completed state
        PushButton(color: .orange, size: 60) {
            print("Star tapped")
        } label: {
            Image(systemName: "star.fill")
        }
    }
    .padding(40)
}
