import SwiftUI
import UIKit

// MARK: - App Background Palette
//
// In **light** mode we use a warm, paper-like off-white instead of pure white —
// gives the app a calmer, less corporate-sterile feel.
// In **dark** mode we fall back to the standard system colors so nothing looks
// washed-out.

extension Color {
    /// Primary app background (replaces `Color(.systemBackground)`).
    /// Light: warm cream off-white. Dark: system default.
    static let appBackground = Color(UIColor.appBackground)

    /// Canvas/grouped background (replaces `Color(.systemGroupedBackground)`).
    /// Slightly warmer/darker than `.appBackground` to preserve hierarchy.
    static let appGroupedBackground = Color(UIColor.appGroupedBackground)
}

extension UIColor {
    /// Warm off-white in light, warm near-black in dark — same character on both.
    static let appBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.085, blue: 0.07, alpha: 1.0)
            : UIColor(red: 248/255, green: 243/255, blue: 230/255, alpha: 1.0)
    }

    /// Alias — kept the same as `appBackground` so palette, workspace,
    /// menu, and reference pages all match exactly.
    static let appGroupedBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.10, green: 0.085, blue: 0.07, alpha: 1.0)
            : UIColor(red: 248/255, green: 243/255, blue: 230/255, alpha: 1.0)
    }
}
