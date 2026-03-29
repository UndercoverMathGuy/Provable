import SwiftUI

private let badgeGold = Color.adaptive(light: "C89E10", dark: "F5C518")

struct ProofCompleteBadge: View {
    let onDismiss: () -> Void

    @State private var badgeGlowPhase: CGFloat = 0

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(badgeGold)
                .shadow(color: badgeGold.opacity(0.6), radius: 16)

            Text("Proof Complete!")
                .font(.title.weight(.bold))
                .foregroundStyle(badgeGold)

            Text("Returning to lessons...")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Proof Complete! You've successfully proven the statement.")
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(badgeGold, lineWidth: 2)
                    .opacity(0.6 + 0.4 * badgeGlowPhase)
                RoundedRectangle(cornerRadius: 20)
                    .stroke(badgeGold, lineWidth: 6)
                    .blur(radius: 6)
                    .opacity(0.2 + 0.1 * badgeGlowPhase)
                RoundedRectangle(cornerRadius: 20)
                    .stroke(badgeGold, lineWidth: 12)
                    .blur(radius: 12)
                    .opacity(0.08 + 0.04 * badgeGlowPhase)
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground).opacity(0.85))
                RoundedRectangle(cornerRadius: 20)
                    .fill(.ultraThinMaterial)
                    .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
            }
        )
        .padding(40)
        .contentShape(Rectangle())
        .onTapGesture { } // Block taps from passing through to background overlay
        .onAppear {
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) {
                badgeGlowPhase = 1.0
            }
        }
    }
}
