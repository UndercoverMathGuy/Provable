import SwiftUI

struct LearnView: View {
    @Environment(AppState.self) private var appState
    
    /// All tiers with their lessons for the scrollable progress view
    private var allTierLessons: [(tier: Int, name: String, lessons: [ProofLesson])] {
        [
            (tier: 1, name: appState.allLessonsForTier(1).first?.tierName ?? "Tier 1", 
             lessons: appState.allLessonsForTier(1)),
            (tier: 2, name: appState.allLessonsForTier(2).first?.tierName ?? "Tier 2", 
             lessons: appState.allLessonsForTier(2)),
            (tier: 3, name: appState.allLessonsForTier(3).first?.tierName ?? "Tier 3", 
             lessons: appState.allLessonsForTier(3)),
        ]
    }

    var body: some View {
        @Bindable var appState = appState
        GeometryReader { geo in
            HStack(spacing: 0) {
                // Left side: All tiers in scrollable view
                TierProgressView(
                    allTierLessons: allTierLessons,
                    currentTier: appState.currentTier,
                    onSelectLesson: { lessonId in
                        appState.navigateToLesson(lessonId)
                    },
                    pendingTierScrollAnimation: $appState.pendingTierScrollAnimation
                )
                .frame(width: geo.size.width / 2)
                
                // Right side: Sierpiński triangle
                SierpinskiTriangleView(
                    completedTier1: appState.completedProofsInTier(1),
                    completedTier2: appState.completedProofsInTier(2),
                    completedTier3: appState.completedProofsInTier(3),
                    pendingAnimation: $appState.pendingTriangleAnimation,
                    onAnimationComplete: {
                        // Trigger tier scroll after triangle animation completes
                        if let pendingTier = appState.pendingTierAfterAnimation {
                            appState.pendingTierScrollAnimation = pendingTier
                            appState.pendingTierAfterAnimation = nil
                        }
                    }
                )
                .frame(width: geo.size.width / 2)
                .padding()
            }
        }
        .background(Color.appBackground)
        .navigationTitle("Proofs")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Int.self) { lessonId in
            ZStack {
                Color.appBackground
                    .ignoresSafeArea()
                WorkshopView(lessonId: lessonId)
            }
            .id(lessonId)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
