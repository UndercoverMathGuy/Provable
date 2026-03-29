import Foundation

enum LessonStatus: Sendable {
    case locked
    case available
    case completed
}

struct ProofLesson: Identifiable, Sendable {
    let id: Int
    let title: String
    let tier: Int
    let tierName: String
    var status: LessonStatus
}

let allLessons: [ProofLesson] = [
    // Tier 1: Fundamentals (3 proofs) - only first is available initially
    ProofLesson(id: 1, title: "Sum of Even Numbers is Even", tier: 1, tierName: "Fundamentals", status: .available),
    ProofLesson(id: 2, title: "Product of Odd Numbers is Odd", tier: 1, tierName: "Fundamentals", status: .locked),
    ProofLesson(id: 3, title: "Product of Consecutive Numbers is Even", tier: 1, tierName: "Fundamentals", status: .locked),

    // Tier 2: Squares (3 proofs)
    ProofLesson(id: 5, title: "Even Numbers Have Even Squares", tier: 2, tierName: "Squares", status: .locked),
    ProofLesson(id: 6, title: "Odd Numbers Have Odd Squares", tier: 2, tierName: "Squares", status: .locked),
    ProofLesson(id: 7, title: "Even Square Implies Even Number", tier: 2, tierName: "Squares", status: .locked),

    // Tier 3: Advanced (3 proofs)
    ProofLesson(id: 4, title: "Chain of Division", tier: 3, tierName: "Advanced", status: .locked),
    ProofLesson(id: 8, title: "Dividing a Sum", tier: 3, tierName: "Advanced", status: .locked),
    ProofLesson(id: 9, title: "Square Root of 2 is Irrational", tier: 3, tierName: "Advanced", status: .locked),
]
