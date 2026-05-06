import SwiftUI
import ProofEngine

// MARK: - Legacy Types (for TutorialSplashView compatibility)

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
    let caseIndex: Int?
    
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

// MARK: - Step-Based Tutorial API

/// Tutorial guidance tied to user's current step in the proof
struct TutorialStep {
    let text: String
    let stepIndex: Int
    let introducesBlockType: WorkspaceBlockType?
    
    init(_ text: String, step: Int, introduces: WorkspaceBlockType? = nil) {
        self.text = text
        self.stepIndex = step
        self.introducesBlockType = introduces
    }
}

// MARK: - LessonPlan Tutorial Extensions

extension LessonPlan {
    
    /// Splash screen pages shown before proof starts
    /// (Content defined in LessonHints.swift)
    var tutorialPages: [TutorialPage] {
        LessonHints.splashPages(for: lessonId, lessonTitle: title, lessonHint: hintText)
            .map { TutorialPage(animation: nil, title: $0.title, body: $0.body) }
    }
    
    /// Number of preplaced blocks for this lesson
    var preplacedBlockCount: Int {
        switch lessonId {
        case 1: return 2
        case 2: return 2
        case 3: return 0
        case 4: return 2
        case 5: return 1
        case 6: return 1
        case 7: return 2
        case 8: return 2
        case 9: return 1
        default: return 0
        }
    }
    
    /// Step-based tutorial content (excludes case hints)
    /// (Content defined in LessonHints.swift)
    var tutorialSteps: [TutorialStep] {
        LessonHints.inlineHints(for: lessonId)
            .filter { $0.caseIndex == nil }  // Exclude case-specific hints
            .map { hint in
                TutorialStep(
                    hint.text,
                    step: hint.stepIndex,
                    introduces: hint.introducesBlock.flatMap { WorkspaceBlockType(rawValue: $0) }
                )
            }
    }
    
    /// Case-specific hint (shown when inside a case)
    /// (Content defined in LessonHints.swift)
    func caseHint(for caseIndex: Int) -> String? {
        LessonHints.inlineHints(for: lessonId).first { $0.caseIndex == caseIndex }?.text
    }
}
