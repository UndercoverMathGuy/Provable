import SwiftUI
import ProofEngine

struct TutorialPage: Identifiable {
    let id = UUID()
    let animation: TutorialAnimation?
    let title: String
    let body: String
}

struct TutorialAnimation {
    let steps: [AnimationStep]
    let loopDelay: TimeInterval
    
    init(steps: [AnimationStep], loopDelay: TimeInterval = 1.0) {
        self.steps = steps
        self.loopDelay = loopDelay
    }
}

struct AnimationStep {
    let blockType: WorkspaceBlockType
    let expressionText: String?
    let condition: Condition?
    let delay: TimeInterval
    let duration: TimeInterval
    let isStatic: Bool
    let caseIndex: Int?  // For sub-blocks within a cases block (0-indexed)
    
    init(
        blockType: WorkspaceBlockType,
        expressionText: String? = nil,
        condition: Condition? = nil,
        delay: TimeInterval = 0,
        duration: TimeInterval = 0.6,
        isStatic: Bool = false,
        caseIndex: Int? = nil
    ) {
        self.blockType = blockType
        self.expressionText = expressionText
        self.condition = condition
        self.delay = delay
        self.duration = duration
        self.isStatic = isStatic
        self.caseIndex = caseIndex
    }
}

// MARK: - Tutorial Content

extension LessonPlan {
    var tutorialPages: [TutorialPage] {
        switch lessonId {
        case 1:
            return Self.lesson1TutorialPages()
        case 2:
            return Self.lesson2TutorialPages()
        case 3:
            return Self.lesson3TutorialPages()
        case 4:
            return Self.lesson4TutorialPages()
        case 5:
            return Self.lesson5TutorialPages()
        case 6:
            return Self.lesson6TutorialPages()
        case 7:
            return Self.lesson7TutorialPages()
        case 8:
            return Self.lesson8TutorialPages()
        case 9:
            return Self.lesson9TutorialPages()
        default:
            return []
        }
    }
    
    // MARK: - Lesson 1: Sum of Even Numbers is Even
    
    private static func lesson1TutorialPages() -> [TutorialPage] {
        [
            // Page 1: Even definition with simple examples
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "2 × 2 = 4", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "2 × 5 = 10", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "2 × 0 = 0", delay: 1.5),
                    ]
                ),
                title: "What Makes a Number Even?",
                body: """
                A number is even if you can write it as 2 times an integer.

                4 = 2×2, so 4 is even. 10 = 2×5, so 10 is even. Even 0 = 2×0!
                """
            ),
            // Page 2: Introduce the helper variable concept
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is even", delay: 0.5),
                        AnimationStep(blockType: .assume, expressionText: "b is even", delay: 1),
                    ]
                ),
                title: "Starting Our Proof",
                body: """
                We start by saying "Assume a and b are even."

                The app automatically creates helper variables (called witnesses): if a is even, then a = 2j for some integer j. Similarly for b = 2k.
                """
            ),
            // Page 3: Goal explanation
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is even", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is even", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a + b", delay: 0.5),
                    ]
                ),
                title: "What We Need to Prove",
                body: """
                Our goal: show that a + b is also even.

                That means we need to show a + b = 2 × (an integer). The Equations block lets us work with the math.
                """
            ),
            // Page 4: Substitution
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is even", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is even", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a + b = 2j + 2k", delay: 0.5),
                    ]
                ),
                title: "Plug In What We Know",
                body: """
                Since a = 2j and b = 2k, we can replace them:

                a + b = 2j + 2k

                Now we just need to show this equals 2 times an integer.
                """
            ),
            // Page 5: Factor and conclude
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is even", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is even", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a + b = 2j + 2k", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a + b = 2(j + k)", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "a + b is even", delay: 1),
                    ]
                ),
                title: "Factor Out the 2!",
                body: """
                Since there is a factor of 2 in both terms, we can factor it out and say that 2j + 2k = 2(j + k)

                Since j + k is an integer, we've shown a + b = 2 × (integer). That means a + b is even!

                Use CONCLUDE to finish the proof. You've got this!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 2: Product of Odd Numbers is Odd
    
    private static func lesson2TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "2×1 + 1 = 3", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "2×3 + 1 = 7", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "2×0 + 1 = 1", delay: 1.5),
                    ]
                ),
                title: "What Makes a Number Odd?",
                body: """
                A number is odd if it's one more than an even number.

                3 = 2×1 + 1, 7 = 2×3 + 1, even 1 = 2×0 + 1. They're all "2 times an integer, plus 1."
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is odd", delay: 0.5),
                        AnimationStep(blockType: .assume, expressionText: "b is odd", delay: 1),
                    ]
                ),
                title: "Starting Our Proof",
                body: """
                We assume a and b are both odd.

                So a = 2j + 1 and b = 2k + 1 for some whole numbers j and k.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is odd", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = (2j+1)(2k+1)", delay: 0.5),
                    ]
                ),
                title: "Multiply Them Together",
                body: """
                We want to show a × b is also odd.

                Let's plug in what we know: a × b = (2j+1) × (2k+1)
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is odd", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = (2j+1)(2k+1)", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = 4jk + 2j + 2k + 1", delay: 0.5),
                    ]
                ),
                title: "Expand It Out",
                body: """
                (2j + 1)(2k + 1) = 4jk + 2j + 2k + 1

                Notice: the first three terms (4jk, 2j, 2k) all have 2 as a factor!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a is odd", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b is odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = (2j+1)(2k+1)", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = 4jk + 2j + 2k + 1", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "a × b = 2(2jk + j + k) + 1", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "a × b is odd", delay: 1),
                    ]
                ),
                title: "Factor and Finish!",
                body: """
                Factoring this common factor of 2, 4jk + 2j + 2k + 1 = 2(2jk + j + k) + 1

                2jk + j + k is an integer as j and k are both integers.

                That's "2 times an integer, plus 1" — which means a × b is odd!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 3: Product of Consecutive Numbers is Even
    
    private static func lesson3TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "1×2 = 2", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "2×3 = 6", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "3×4 = 12", delay: 1.5),
                    ]
                ),
                title: "Spot the Pattern!",
                body: """
                Multiply any number by the next one: 1×2, 2×3, 3×4...

                They're ALL even! Why does this always work?
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", delay: 0.5),
                    ]
                ),
                title: "Two Possibilities",
                body: """
                Any whole number is either even OR odd — there's no third option.

                The What If block lets us check both possibilities separately.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", delay: 0.5, caseIndex: 0),
                    ]
                ),
                title: "If n is Even...",
                body: """
                If n is even, then n = 2j for some number j.

                Now let's substitute this into n×(n+1)...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2j(2j+1)", delay: 0.5, caseIndex: 0),
                    ]
                ),
                title: "Even Case: Substitution",
                body: """
                Substituing n = 2j, n(n+1) = 2j × (2j+1)

                Try and simplify further ...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2j(2j+1)", isStatic:true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2(j(2j+1))", delay: 0.5, caseIndex: 0),
                        AnimationStep(blockType: .therefore, expressionText: "n(n+1) is even", delay: 1, caseIndex: 0)
                    ]
                ),
                title: "Even Case: Factorisation",
                body: """
                Factorising out the 2 from 2j, 
                
                n(n+1) = 2j × (2j+1) = 2 × j × (2j+1)) = 2 × (j (2j+1))

                That's 2 times an integer — so it's even!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2j(2j+1)", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2(j(2j+1)) ✓", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .therefore, expressionText: "n(n+1) is even", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2k+1", delay: 0.5, caseIndex: 1),
                        
                    ]
                ),
                title: "If n is Odd...",
                body: """
                If n is odd, then n must be 2k+1 for some integer k.

                Try substituting this into n(n+1)...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2j(2j+1)", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2(j(2j+1)) ✓", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .therefore, expressionText: "n(n+1) is even", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2k+1", isStatic: true, caseIndex: 1),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = (2k+1)(2k+2)", delay: 0.5, caseIndex: 1),
                    ]
                ),
                title: "Odd Case: Substitution",
                body: """
                If n = 2k+1, n+1 = 2k+2.

                Substituting this into n(n+1), n(n+1) = (2k+1)(2k+2).

                Try simplifying this into the form of 2 × (integer) ...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .cases, expressionText: "n even | n odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n = 2j", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2j(2j+1)", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2(j(2j+1)) ✓", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .therefore, expressionText: "n(n+1) is even", isStatic: true, caseIndex: 0),
                        AnimationStep(blockType: .algebra, expressionText: "n+1 = 2k+2", isStatic: true, caseIndex: 1),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = (2k+1)(2k+2)", isStatic: true, caseIndex: 1),
                        AnimationStep(blockType: .algebra, expressionText: "n(n+1) = 2(k+1)(2k+1)", delay: 0.5, caseIndex: 1),
                        AnimationStep(blockType: .therefore, expressionText: "n(n+1) is even", delay: 1, caseIndex: 1),
                    ]
                ),
                title: "Odd Case: Factorisation",
                body: """
                We can factorise the common factor of 2 from n+1 = 2k+2 to get n+1 = 2(k+1).

                Substituting this into n(n+1), n(n+1) = 2(k+1)(2k+1).

                This is an even number too! It is 2 × (integer) as j and k are both integers.

                We've checked both cases and come to the same conclusion - hence, n(n+1) is always even.
                """
            ),
        ]
    }
    
    // MARK: - Lesson 4: a|b ∧ b|c → a|c (Transitivity of Divisibility)
    
    private static func lesson4TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "3|12 ⇒ 12 = 3×4", delay: 0.3),
                        AnimationStep(blockType: .algebra, expressionText: "5|20 ⇒ 20 = 5×4", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "2|8 ⇒ 8 = 2×4", delay: 0.5),
                    ]
                ),
                title: "A New Notation",
                body: """
                Conventionally, we say 12 / 3 = 4 - meaning 3 goes 4 times into 12.

                We use the mathematical notation of a|b to show that a perfectly divides b.

                This means that a goes n times into b with no remainder. 

                For example, 5|20 - we know that 5 × 4 = 20.
                Thus, 5 goes 4 times into 20 with no remainder.

                Another way to say it: b = a × (some integer - here, n).
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", delay: 0.5),
                        AnimationStep(blockType: .assume, expressionText: "b | c", delay: 1),
                    ]
                ),
                title: "What We're Given",
                body: """
                We know: a divides b, AND b divides c.

                So b = a×j for some number j, and c = b×k for some number k.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b | c", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b = a × j", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "c = b × k", delay: 1),
                    ]
                ),
                title: "Connect the Chain",
                body: """
                We know c = b×k. And we know b = a×j.

                What if we plug the second equation into the first?
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b | c", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b = a × j", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = b × k", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = (a×j) × k", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "c = a × (j × k)", delay: 1),
                    ]
                ),
                title: "Plug In and Simplify",
                body: """
                Substituting our value of b (b = a × j),

                c = b×k = (a×j)×k = a×(j×k)

                Since j×k is a whole number, c = a × (whole number)!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "b | c", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b = a × j", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = b × k", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = (a×j) × k", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = a × (j × k)", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "a | c", delay: 0.3)
                    ]
                ),
                title: "The Chain Works!",
                body: """
                c = a×(j×k) means a divides c as it means that a will go (j × k) times into c with no remainder.

                If a divides b, and b divides c, then a divides c. It's like a chain!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 5: Even Numbers Have Even Squares
    
    private static func lesson5TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "2² = 4", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "4² = 16", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "6² = 36", delay: 1.5),
                    ]
                ),
                title: "Square an Even Number",
                body: """
                2² = 4, 4² = 16, 6² = 36...

                They're all even! Let's prove this always works.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is even", delay: 0.5),
                    ]
                ),
                title: "Start with Even",
                body: """
                If n is even, then n = 2k for some integer k.

                What happens when we square it?
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is even", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = (2k)²", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 4k²", delay: 1),
                    ]
                ),
                title: "Square It!",
                body: """
                n² = (2k)² = 4k²

                4k² definitely has a factor of 2 in it...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is even", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = (2k)²", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 4k²", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 2(2k²)", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "n² is even", delay: 1),
                    ]
                ),
                title: "Factor Out the 2",
                body: """
                4k² = 2 × (2k²)

                That's 2 times an integer (k is an integer) — so n² is even!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 6: Odd Numbers Have Odd Squares
    
    private static func lesson6TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "3² = 9 ✓", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "5² = 25 ✓", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "7² = 49 ✓", delay: 1.5),
                    ]
                ),
                title: "Square an Odd Number",
                body: """
                3² = 9, 5² = 25, 7² = 49...

                They're all odd! This is like how we proved odd × odd = odd.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is odd", delay: 0.5),
                    ]
                ),
                title: "Start with Odd",
                body: """
                If n is odd, then n = 2k + 1 for some integer k.

                We want to show n² is also "2 times an integer, plus 1."
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = (2k+1)²", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 4k² + 4k + 1", delay: 1),
                    ]
                ),
                title: "Expand the Square",
                body: """
                (2k + 1)² = 4k² + 4k + 1

                The first two terms (4k² and 4k) both have 2 as a factor...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is odd", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = (2k+1)²", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 4k² + 4k + 1", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "n² = 2(2k² + 2k) + 1", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "n² is odd", delay: 1),
                    ]
                ),
                title: "Factor and Finish",
                body: """
                4k² + 4k + 1 = 2(2k² + 2k) + 1

                That's "2 times something, plus 1" — so n² is odd!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 7: Even Square Implies Even Number
    
    private static func lesson7TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "even(n) → even(n²) ✓", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "even(n²) → even(n) ?", delay: 1),
                    ]
                ),
                title: "The Reverse Question",
                body: """
                We proved: if n is even, then n² is even.

                But what about the other way? If n² is even, must n be even?
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .therefore, expressionText: "if NOT B, then NOT A", delay: 0.3),
                        AnimationStep(blockType: .therefore, expressionText: "if A, then B", delay: 0.5),
                    ]
                ),
                title: "Contrapositive: A Clever Trick",
                body: """
                It's not that easy to prove that if n² is even, n is even. 
                But we can try and prove the opposite...

                This is a trick called Contrapositive - think about it this way:
                If it rains, the ground is wet.
                Now if the ground isn't wet, it can't have rained.

                They both mean the same thing!

                We apply the same trick here.
                We prove that if n² is odd, then n is odd - hence, if n² is even, then n must be even.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n² is even", delay: 0.5),
                        AnimationStep(blockType: .assume, expressionText: "n is odd", delay: 1),
                    ]
                ),
                title: "Assume n is Odd",
                body: """
                Let's assume n is odd.

                What happens to n²? Remember that an odd number squared is always odd!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .use, expressionText: "Reference any other past theorem", delay: 0.5),
                    ]
                ),
                title: "Apply Past Theorems",
                body: """
                We can use the Apply Theorem block to apply any past theorem to our proof.
                
                In this case, we reference the theorem that an odd number squared is always odd.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n² is even", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "n is odd", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "Odd Numbers have Odd Squares", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "n² is odd", delay: 1),
                    ]
                ),
                title: "Use What We Already Proved",
                body: """
                Using the Apply Theorem Block, we can apply the theorem that an odd number squared is always odd.

                So n² is odd!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "n is odd", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "odd(n) → odd(n²)", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "n² is odd", isStatic: true),
                        AnimationStep(blockType: .contradiction, expressionText: "Assumption that when n² is even, n can be odd is false", delay: 0.3),
                        AnimationStep(blockType: .therefore, expressionText: "n must be even", delay: 1),
                    ]
                ),
                title: "Flip It Around!",
                body: """
                We assumed that n is odd, and n² is even.
                
                But we know that if n is odd, then n² is odd. So we have a contradiction!

                A contradiction is when based on an initial assumption, we find a result that clashes with the assumption.
                Both cannot be true at the same time. 

                Therefore, our initial assumption that n is odd was wrong, hence n must be even!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 8: a|b ∧ a|c → a|(b+c)
    
    private static func lesson8TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "3|6 and 3|9", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "6 + 9 = 15", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "15 = 3×5", delay: 1.5),
                    ]
                ),
                title: "Adding Divisible Numbers",
                body: """
                3 divides 6, and 3 divides 9.

                Does 3 divide 6 + 9 = 15? Yes! 15 = 3×5.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", delay: 0.5),
                        AnimationStep(blockType: .assume, expressionText: "a | c", delay: 1),
                    ]
                ),
                title: "What We're Given",
                body: """
                a divides b means b = a×j for some whole number j.

                a divides c means c = a×k for some whole number k.
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "a | c", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b = a×j", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "c = a×k", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "b + c = aj + ak", delay: 1.5),
                    ]
                ),
                title: "Add Them Together",
                body: """
                b + c = a×j + a×k

                Both parts have 'a' in them. We can factor it out!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "a | b", isStatic: true),
                        AnimationStep(blockType: .assume, expressionText: "a | c", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b = a×j", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "c = a×k", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b + c = aj + ak", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "b + c = a(j+k)", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "a | (b+c)", delay: 1)
                    ]
                ),
                title: "Factor and Finish",
                body: """
                Factoring out the common a term, a×j + a×k = a × (j + k)

                That's a times an integer, so a divides b + c!
                """
            ),
        ]
    }
    
    // MARK: - Lesson 9: Square Root of 2 is Irrational
    
    private static func lesson9TutorialPages() -> [TutorialPage] {
        [
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .algebra, expressionText: "√2 = 1.414...", delay: 0.5)
                    ]
                ),
                title: "Can √2 Be a Fraction?",
                body: """
                √2 = 1.41421356... — the decimals never end and never repeat.

                Can we write √2 as a fraction like 3/2 or 7/5? Let's find out!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "Assume it's possible", delay: 0.5),
                        AnimationStep(blockType: .contradiction, expressionText: "Find something impossible", delay: 1),
                        AnimationStep(blockType: .therefore, expressionText: "So it must be false", delay: 1.5),
                    ]
                ),
                title: "A Sneaky Strategy",
                body: """
                We'll assume √2 CAN be written as a fraction, then show this leads to something impossible - a contradiction!

                If that happens, our assumption must be wrong!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "√2 = p/q", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "2 = p²/q²", delay: 1),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = p²", delay: 1.5),
                        AnimationStep(blockType: .therefore, expressionText: "p² is even", delay: 2)
                    ]
                ),
                title: "Square Both Sides",
                body: """
                Assume √2 = p/q where the fraction is fully simplified. p and q do not have common factors - this is important!

                Square both sides: 2 = p²/q², so p² = 2q². This means p² is even!
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "√2 = p/q", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = p²", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "p² is even", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "even(p²) → even(p)", delay: 0.5),
                        AnimationStep(blockType: .therefore, expressionText: "p is even", delay: 1),
                        AnimationStep(blockType: .introduce, expressionText: "m = p/2", delay: 1.5),
                    ]
                ),
                title: "p Must Be Even",
                body: """
                As an even square implies that the number will be even: if p² is even, then p is even. 
                So p = 2m for some integer m.

                Try and substitute this into the equation ...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "√2 = p/q", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = p²", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "p² is even", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "even(p²) → even(p)", isStatic:true),
                        AnimationStep(blockType: .therefore, expressionText: "p is even", isStatic: true),
                        AnimationStep(blockType: .introduce, expressionText: "m = p/2", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = 4m²", delay: 0.5),
                        AnimationStep(blockType: .algebra, expressionText: "q² = 2m²", delay: 1),
                        AnimationStep(blockType: .therefore, expressionText: "q² is even", delay: 1.5),
                        AnimationStep(blockType: .use, expressionText: "even(q²) → even(q)", delay: 2),
                        AnimationStep(blockType: .therefore, expressionText: "q is even", delay: 2.5)
                    ]
                ),
                title: "Even Numbers",
                body: """
                When we substitute p = 2m into the equation, we get 2q² = 4m².

                Factoring out the factor of 2, that's q² = 2m².

                We apply the same argument of an even square implies that the number itself will be even.
                Hence, q too must be even.

                Somehow p and q are both even numbers...
                """
            ),
            TutorialPage(
                animation: TutorialAnimation(
                    steps: [
                        AnimationStep(blockType: .assume, expressionText: "√2 = p/q", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = p²", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "p² is even", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "even(p²) → even(p)", isStatic:true),
                        AnimationStep(blockType: .therefore, expressionText: "p is even", isStatic: true),
                        AnimationStep(blockType: .introduce, expressionText: "m = p/2", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "2q² = 4m²", isStatic: true),
                        AnimationStep(blockType: .algebra, expressionText: "q² = 2m²", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "q² is even", isStatic: true),
                        AnimationStep(blockType: .use, expressionText: "even(q²) → even(q)", isStatic: true),
                        AnimationStep(blockType: .therefore, expressionText: "q is even", isStatic: true),
                        AnimationStep(blockType: .contradiction, expressionText: "p and q share common factors", delay: 0.3)
                    ]
                ),
                title: "√2 Can't Be a Fraction!",
                body: """
                But wait, our initial assumption said that p and q must have no common factors!

                Our assumption led to something impossible, so it must be wrong.

                √2 cannot be written as a fraction - it is irrational. 
                
                Congratulations — you've just proved a 2000-year-old theorem! Rest assured, you won't be killed like the person who discovered this.
                """
            ),
        ]
    }
}
