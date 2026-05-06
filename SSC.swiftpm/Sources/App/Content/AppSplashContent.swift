import Foundation

// MARK: - First-Launch Splash Content
// Edit all text shown on the first-launch splash screen here.
// The view in `AppSplashView.swift` reads from this file.

enum AppSplashContent {

    // MARK: Page 1 — Logo + intro

    /// Title shown directly under the app logo.
    static let logoTitle = "Provable"

    /// Tagline shown under the title.
    static let logoTagline = "Prove the world, your way"

    /// Optional supporting paragraph under the tagline.
    static let logoBody = "Proofs, built block by block. Real rigor."

    // MARK: Page 2 — Proof animation

    /// Headline for the animated-proof page.
    static let animationTitle = "This is what a proof feels like."

    /// Body shown under the animation.
    static let animationBody = "Each steps builds on the last and helps you map new frontiers."

    // MARK: Buttons

    static let continueButtonTitle = "Continue"
    static let getStartedButtonTitle = "Get Started"
}
