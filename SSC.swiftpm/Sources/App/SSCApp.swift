import SwiftUI

// MARK: - Debug Flags
/// Set to true to unlock all lessons for testing/bugfinding
let DEBUG_UNLOCK_ALL_LESSONS = false
/// Set to true to show tutorial splash on every lesson entry (not just first visit)
let DEBUG_SHOW_ALL_TUTORIALS = true // KEEP THIS ON EVEN FOR FINAL
/// Set to true to wipe all saved proof progress on next launch
private let DEBUG_RESET_SAVED_STATES = false
/// Set to true to always show the first-launch splash for testing
private let DEBUG_ALWAYS_SHOW_APP_SPLASH = false

private let APP_SPLASH_SEEN_KEY = "hasSeenAppSplash"

@main
struct SSCApp: App {
    @State private var appState = AppState()
    @State private var showAppSplash: Bool = {
        if DEBUG_ALWAYS_SHOW_APP_SPLASH { return true }
        return !UserDefaults.standard.bool(forKey: APP_SPLASH_SEEN_KEY)
    }()

    init() {
        // Check if we should reset saved states
        if DEBUG_RESET_SAVED_STATES {
            clearAllSavedProofProgress()
        }
    }
    
    /// Clears all saved proof progress and tutorial seen flags
    private func clearAllSavedProofProgress() {
        let defaults = UserDefaults.standard
        
        // Clear proof progress for all lessons (assuming max 20 lessons)
        for lessonId in 1...20 {
            defaults.removeObject(forKey: "proof_progress_\(lessonId)")
            defaults.removeObject(forKey: "completed_proof_\(lessonId)")
            defaults.removeObject(forKey: "tutorialSeen_lesson_\(lessonId)")
        }
        
        // Clear completed lessons - both possible keys
        defaults.removeObject(forKey: "completedLessons")
        defaults.removeObject(forKey: "completedLessonIDs")

        // Clear drag tutorial flag
        defaults.removeObject(forKey: "hasCompletedFirstDrag")
        defaults.removeObject(forKey: "hasSeenAppSplash")
        
        // Synchronize to ensure changes are written immediately
        defaults.synchronize()
        
        print("[DEBUG] Cleared all saved proof progress. Set DEBUG_RESET_SAVED_STATES to false.")
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                TabView {
                    Tab("Learning Modules", systemImage: "book.fill") {
                        NavigationStack(path: $appState.lessonNavigationPath) {
                            LearnView()
                        }
                    }

                    Tab("Reference Guide", systemImage: "books.vertical.fill") {
                        NavigationStack {
                            ReferenceView()
                        }
                    }
                }
                #if os(iOS)
                .tabBarMinimizeBehavior(.onScrollDown)
                #endif
                .environment(appState)
                .background(WindowBackgroundSetter())
                .geometryGroup() // Ensures child views animate together during rotation

                if showAppSplash {
                    AppSplashView {
                        UserDefaults.standard.set(true, forKey: APP_SPLASH_SEEN_KEY)
                        withAnimation(.easeInOut(duration: 0.35)) {
                            showAppSplash = false
                        }
                        // First-launch onboarding: briefly land on the menu, then
                        // auto-open Lesson 1. If the user beats the timer by tapping
                        // a lesson themselves, skip — their nav takes precedence.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            guard appState.lessonNavigationPath.isEmpty else { return }
                            appState.navigateToLesson(1)
                        }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
        }
    }
}

// MARK: - Window Background Fix for Rotation
/// Sets the UIKit window background color to prevent black/white flash during rotation
private struct WindowBackgroundSetter: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isHidden = true
        view.isUserInteractionEnabled = false
        
        DispatchQueue.main.async {
            if let window = view.window {
                // Match system background color to prevent flash
                window.backgroundColor = UIColor.appBackground
                window.rootViewController?.view.backgroundColor = UIColor.appBackground
            }
        }
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        if let window = uiView.window {
            window.backgroundColor = UIColor.appBackground
            window.rootViewController?.view.backgroundColor = UIColor.appBackground
        }
    }
}
