import SwiftUI

/// Left side of the learn view - paged slideshow with one tier per page.
/// Snaps to each tier with smooth paging behavior.
struct TierProgressView: View {
    let allTierLessons: [(tier: Int, name: String, lessons: [ProofLesson])]
    let currentTier: Int
    let onSelectLesson: (Int) -> Void
    @Binding var pendingTierScrollAnimation: Int?
    
    private let buttonSize: CGFloat = 86
    @State private var scrolledTier: Int?
    
    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(allTierLessons, id: \.tier) { tierData in
                            TierPage(
                                tier: tierData.tier,
                                tierName: tierData.name,
                                lessons: tierData.lessons,
                                buttonSize: buttonSize,
                                isCurrentTier: tierData.tier == currentTier,
                                onSelectLesson: onSelectLesson
                            )
                            .frame(height: geo.size.height)
                            .id(tierData.tier)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $scrolledTier)
                .onAppear {
                    if let targetTier = pendingTierScrollAnimation {
                        runTierScroll(to: targetTier)
                    } else if scrolledTier == nil {
                        // Only set initial position if not already set (first load).
                        // Don't auto-jump when returning from reviewing a past proof.
                        scrolledTier = currentTier
                    }
                }
                .onChange(of: pendingTierScrollAnimation) { _, target in
                    // Fires when the Sierpinski animation finishes and LearnView promotes
                    // pendingTierAfterAnimation → pendingTierScrollAnimation. onAppear
                    // alone misses this because TierProgressView is already on screen.
                    if let target { runTierScroll(to: target) }
                }
            }
        }
    }

    private func runTierScroll(to targetTier: Int) {
        // Start at previous tier (or current if we're already there), then animate up
        if scrolledTier != targetTier - 1 {
            scrolledTier = max(1, targetTier - 1)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.easeInOut(duration: 0.6)) {
                scrolledTier = targetTier
            }
        }
        pendingTierScrollAnimation = nil
    }
}

/// A single tier page - fills the entire page height with centered content
private struct TierPage: View {
    let tier: Int
    let tierName: String
    let lessons: [ProofLesson]
    let buttonSize: CGFloat
    let isCurrentTier: Bool
    let onSelectLesson: (Int) -> Void
    
    @State private var lockedMessageLessonId: Int? = nil
    @State private var hasEntered: Bool = false
    
    var body: some View {
        // Use GeometryReader to truly center content vertically
        GeometryReader { geo in
            VStack(spacing: 0) {
                // Tier header
                VStack(spacing: 10) {
                    Text("TIER \(tier)")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        .foregroundStyle(isCurrentTier ? Color.accentColor : Color.secondary)
                        .tracking(2)

                    Text(tierName)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .foregroundStyle(.primary)
                }
                .padding(.bottom, 48)
                
                // Proof buttons - centered with spacing
                VStack(spacing: 24) {
                    ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                        VStack(spacing: 0) {
                            // Button row - button centered, title to the right
                            HStack(spacing: 24) {
                                Spacer()
                                
                                ProofButtonView(
                                    lesson: lesson,
                                    isNext: isNextProof(lesson),
                                    isFutureTier: !isCurrentTier && lesson.status != .completed,
                                    onTap: {
                                        if lesson.status == .locked {
                                            // Show locked message
                                            withAnimation(.easeOut(duration: 0.2)) {
                                                lockedMessageLessonId = lesson.id
                                            }
                                            // Auto-dismiss after 2 seconds
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                                withAnimation(.easeIn(duration: 0.2)) {
                                                    if lockedMessageLessonId == lesson.id {
                                                        lockedMessageLessonId = nil
                                                    }
                                                }
                                            }
                                        } else {
                                            onSelectLesson(lesson.id)
                                        }
                                    },
                                    buttonSize: buttonSize
                                )
                                
                                // Title or locked message on the right
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(lesson.title)
                                        .font(.system(.body, design: .rounded).weight(.semibold))
                                        .foregroundStyle(lesson.status == .completed ? .secondary : .primary)
                                        .lineLimit(2)
                                    
                                    // Show locked message when tapped
                                    if lockedMessageLessonId == lesson.id {
                                        Text("Complete earlier proofs first")
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                            .transition(.opacity.combined(with: .move(edge: .top)))
                                    }
                                }
                                .frame(width: 190, alignment: .leading)
                                
                                Spacer()
                            }

                        }
                        .opacity(hasEntered ? 1 : 0)
                        .animation(.easeOut(duration: 0.35).delay(Double(index) * 0.06), value: hasEntered)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .padding(.horizontal, 24)
            .onAppear {
                hasEntered = true
            }
        }
    }
    
    private func isNextProof(_ lesson: ProofLesson) -> Bool {
        if let firstAvailable = lessons.first(where: { $0.status == .available }) {
            return firstAvailable.id == lesson.id
        }
        return false
    }
    
}

#Preview {
    @Previewable @State var pendingAnimation: Int? = nil
    TierProgressView(
        allTierLessons: [
            (tier: 1, name: "Fundamentals", lessons: [
                ProofLesson(id: 1, title: "Sum of Even Numbers is Even", tier: 1, tierName: "Fundamentals", status: .completed),
                ProofLesson(id: 2, title: "Product of Odd Numbers is Odd", tier: 1, tierName: "Fundamentals", status: .completed),
                ProofLesson(id: 3, title: "Product of Consecutive Numbers is Even", tier: 1, tierName: "Fundamentals", status: .completed),
            ]),
            (tier: 2, name: "Squares", lessons: [
                ProofLesson(id: 5, title: "Even Numbers Have Even Squares", tier: 2, tierName: "Squares", status: .available),
                ProofLesson(id: 6, title: "Odd Numbers Have Odd Squares", tier: 2, tierName: "Squares", status: .locked),
                ProofLesson(id: 7, title: "Even Square Implies Even Number", tier: 2, tierName: "Squares", status: .locked),
            ]),
            (tier: 3, name: "Advanced", lessons: [
                ProofLesson(id: 4, title: "Chain of Division", tier: 3, tierName: "Advanced", status: .locked),
                ProofLesson(id: 8, title: "Dividing a Sum", tier: 3, tierName: "Advanced", status: .locked),
                ProofLesson(id: 9, title: "Square Root of 2 is Irrational", tier: 3, tierName: "Advanced", status: .locked),
            ]),
        ],
        currentTier: 2,
        onSelectLesson: { _ in },
        pendingTierScrollAnimation: $pendingAnimation
    )
    .frame(width: 300)
    .background(Color.appBackground)
}
