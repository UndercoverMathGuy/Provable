import SwiftUI

@MainActor
@Observable
final class AppState {
    var lessons: [ProofLesson] = allLessons
    var lessonNavigationPath = NavigationPath()
    
    /// Set to the new tier when leveling up, cleared after animation plays
    var pendingTierScrollAnimation: Int? = nil
    
    /// Pending tier scroll that waits for triangle animation to complete
    var pendingTierAfterAnimation: Int? = nil
    
    /// Pending triangle animation: (tier, triangleIndex) - triggered when returning to main screen
    var pendingTriangleAnimation: (tier: Int, index: Int)? = nil

    private let completedKey = "completedLessonIDs"

    init() {
        loadProgress()
        if DEBUG_UNLOCK_ALL_LESSONS {
            unlockAllLessons()
        }
    }
    
    private func unlockAllLessons() {
        for i in lessons.indices {
            if lessons[i].status == .locked {
                lessons[i].status = .available
            }
        }
    }
    
    // MARK: - Tier-based Progress
    
    /// The current tier the user is working on (first tier with incomplete proofs)
    var currentTier: Int {
        for tier in 1...3 {
            if !isTierComplete(tier) {
                return tier
            }
        }
        return 3  // All complete, show tier 3
    }
    
    /// Check if all proofs in a tier are completed
    func isTierComplete(_ tier: Int) -> Bool {
        lessons.filter { $0.tier == tier }.allSatisfy { $0.status == .completed }
    }
    
    /// Count of completed proofs in a tier (0-3)
    func completedProofsInTier(_ tier: Int) -> Int {
        lessons.filter { $0.tier == tier && $0.status == .completed }.count
    }
    
    /// Get lessons for a specific tier (only available/completed, not locked)
    func lessonsForTier(_ tier: Int) -> [ProofLesson] {
        lessons.filter { $0.tier == tier && $0.status != .locked }
    }
    
    /// Get all lessons for a tier regardless of status
    func allLessonsForTier(_ tier: Int) -> [ProofLesson] {
        lessons.filter { $0.tier == tier }
    }

    func completeLesson(_ lessonId: Int) {
        guard let idx = lessons.firstIndex(where: { $0.id == lessonId }) else { return }
        // Skip if already completed — re-completing a past proof shouldn't refire the triangle animation
        guard lessons[idx].status != .completed else { return }
        let completedLesson = lessons[idx]
        let oldTier = currentTier
        lessons[idx].status = .completed
        
        // Tier-based unlock: unlock next lesson in same tier, or first lesson of next tier
        let tierLessons = lessons.filter { $0.tier == completedLesson.tier }
        let completedInTier = tierLessons.filter { $0.status == .completed }.count
        
        // Set pending triangle animation (will play when returning to main screen)
        // completedInTier is the new count after completion
        pendingTriangleAnimation = (tier: completedLesson.tier, index: completedInTier - 1)
        
        if completedInTier < 3 {
            // Unlock next lesson in same tier
            if let nextInTier = tierLessons.first(where: { $0.status == .locked }),
               let nextIdx = lessons.firstIndex(where: { $0.id == nextInTier.id }) {
                lessons[nextIdx].status = .available
            }
        } else {
            // Tier complete - unlock first lesson of next tier
            let nextTier = completedLesson.tier + 1
            if let firstOfNextTier = lessons.first(where: { $0.tier == nextTier && $0.status == .locked }),
               let nextIdx = lessons.firstIndex(where: { $0.id == firstOfNextTier.id }) {
                lessons[nextIdx].status = .available
            }
            // Set pending tier scroll to happen AFTER triangle animation completes
            if currentTier > oldTier {
                pendingTierAfterAnimation = currentTier
            }
        }
        
        saveProgress()
    }
    
    /// Navigate to a lesson, replacing the current navigation stack
    func navigateToLesson(_ lessonId: Int) {
        lessonNavigationPath = NavigationPath()
        lessonNavigationPath.append(lessonId)
    }

    private func saveProgress() {
        let ids = lessons.filter { $0.status == .completed }.map { $0.id }
        UserDefaults.standard.set(ids, forKey: completedKey)
    }

    private func loadProgress() {
        let completedIDs = Set(UserDefaults.standard.array(forKey: completedKey) as? [Int] ?? [])
        guard !completedIDs.isEmpty else { return }
        
        // Mark completed lessons
        for i in lessons.indices {
            if completedIDs.contains(lessons[i].id) {
                lessons[i].status = .completed
            }
        }
        
        // Tier-based unlock logic
        for tier in 1...3 {
            let tierLessons = lessons.filter { $0.tier == tier }
            let completedInTier = tierLessons.filter { $0.status == .completed }.count
            
            if tier == 1 {
                // Tier 1: first lesson always available, unlock subsequent based on completion
                for (index, lesson) in tierLessons.enumerated() {
                    if lesson.status == .locked && index <= completedInTier {
                        if let idx = lessons.firstIndex(where: { $0.id == lesson.id }) {
                            lessons[idx].status = .available
                        }
                    }
                }
            } else {
                // Later tiers: only unlock if previous tier is complete
                let prevTierComplete = isTierComplete(tier - 1)
                if prevTierComplete {
                    for (index, lesson) in tierLessons.enumerated() {
                        if lesson.status == .locked && index <= completedInTier {
                            if let idx = lessons.firstIndex(where: { $0.id == lesson.id }) {
                                lessons[idx].status = .available
                            }
                        }
                    }
                }
            }
        }
    }
}
