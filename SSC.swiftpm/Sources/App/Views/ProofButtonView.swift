import SwiftUI

/// A circular button representing a single proof in the tier progress view.
/// Uses PushButton for satisfying 3D press animation.
struct ProofButtonView: View {
    let lesson: ProofLesson
    let isNext: Bool  // Is this the next proof to complete?
    let isFutureTier: Bool  // Is this in a tier above the current tier?
    let onTap: () -> Void
    var buttonSize: CGFloat = 56
    
    @State private var glowAnimation = false
    @State private var pulseGlow = false

    var body: some View {
        // Just the button - no title (title handled by parent)
        ZStack {
            // Pulsing glow for available (next) proof
            if isNext && lesson.status == .available {
                Circle()
                    .fill(Color.accentColor.opacity(pulseGlow ? 0.55 : 0.1))
                    .frame(width: buttonSize + 23, height: buttonSize + 23)
                    .blur(radius: pulseGlow ? 12 : 8)
                    .scaleEffect(pulseGlow ? 1.12 : 0.97)
                    .offset(y: 3)
            }

            PushButton(color: buttonColor, size: buttonSize, action: onTap) {
                if lesson.status == .completed {
                    Image(systemName: "checkmark")
                } else if isFutureTier {
                    Image(systemName: "lock.fill")
                } else {
                    Text("\(lessonIndexInTier)")
                }
            }

            // Glow overlay for recently completed
            if glowAnimation {
                Circle()
                    .stroke(glowColor.opacity(0.6), lineWidth: 3)
                    .frame(width: buttonSize + 10, height: buttonSize + 10)
                    .scaleEffect(glowAnimation ? 1.4 : 1.0)
                    .opacity(glowAnimation ? 0 : 1)
            }
        }
        .frame(width: buttonSize + 10, height: buttonSize + 10)
        .onAppear {
            if lesson.status == .completed && !isNext {
                triggerGlow()
            }
            if isNext && lesson.status == .available {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    pulseGlow = true
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(lesson.status == .completed ? "Completed" : "Double tap to start this proof")
    }
    
    private var lessonIndexInTier: Int {
        let tierLessons = allLessons.filter { $0.tier == lesson.tier }
        if let index = tierLessons.firstIndex(where: { $0.id == lesson.id }) {
            return index + 1
        }
        return 1
    }
    
    private var buttonColor: Color {
        switch lesson.status {
        case .completed:
            return .green
        case .available, .locked:
            // Future tier proofs are grey, current tier proofs are blue
            return isFutureTier ? .gray : .accentColor
        }
    }
    
    private var glowColor: Color {
        lesson.status == .completed ? .green : .accentColor
    }
    
    private var accessibilityLabel: String {
        var label = "Proof \(lessonIndexInTier): \(lesson.title)"
        if lesson.status == .completed {
            label += ", completed"
        }
        return label
    }
    
    private func triggerGlow() {
        withAnimation(.easeInOut(duration: 0.6).repeatCount(2, autoreverses: true)) {
            glowAnimation = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            glowAnimation = false
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        ProofButtonView(
            lesson: ProofLesson(id: 1, title: "Sum of Even Numbers is Even", tier: 1, tierName: "Fundamentals", status: .completed),
            isNext: false,
            isFutureTier: false,
            onTap: {}
        )
        
        ProofButtonView(
            lesson: ProofLesson(id: 2, title: "Product of Odd Numbers is Odd", tier: 1, tierName: "Fundamentals", status: .available),
            isNext: true,
            isFutureTier: false,
            onTap: {}
        )
        
        ProofButtonView(
            lesson: ProofLesson(id: 3, title: "Product of Consecutive Numbers is Even", tier: 1, tierName: "Fundamentals", status: .locked),
            isNext: false,
            isFutureTier: false,
            onTap: {}
        )
        
        ProofButtonView(
            lesson: ProofLesson(id: 4, title: "Future tier proof", tier: 2, tierName: "Squares", status: .locked),
            isNext: false,
            isFutureTier: true,
            onTap: {}
        )
    }
    .padding()
}
