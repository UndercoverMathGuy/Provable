import SwiftUI
import ProofEngine

enum WorkspaceBlockType: String, CaseIterable, Identifiable, Sendable {
    case assume
    case introduce
    case algebra
    case therefore
    case contradiction
    case cases
    case use

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .assume: return "Assume"
        case .introduce: return "Define Variable"
        case .algebra: return "Equations"
        case .therefore: return "Conclude"
        case .contradiction: return "Contradiction"
        case .cases: return "What If"
        case .use: return "Apply Theorem"
        }
    }

    var color: Color {
        switch self {
        case .assume:        return .adaptive(light: "4A90B8", dark: "4A90B8")
        case .introduce:     return .adaptive(light: "7560B0", dark: "7560B0")
        case .algebra:       return .adaptive(light: "808088", dark: "808088")
        case .therefore:     return .adaptive(light: "4A9050", dark: "4A9050")
        case .contradiction: return .adaptive(light: "B85050", dark: "B85050")
        case .cases:         return .adaptive(light: "C07020", dark: "C07020")
        case .use:           return .adaptive(light: "6080C0", dark: "6080C0")
        }
    }

    var icon: String {
        switch self {
        case .assume: return "arrow.down.to.line"
        case .introduce: return "plus.forwardslash.minus"
        case .algebra: return "equal"
        case .therefore: return "arrow.right"
        case .contradiction: return "bolt.fill"
        case .cases: return "arrow.branch"
        case .use: return "book.closed"
        }
    }
}

enum ExecutionState: Sendable, Equatable {
    case pending
    case executing
    case success
    case failure(String)
}

struct WorkspaceItem: Identifiable, Sendable {
    let id: UUID
    let blockType: WorkspaceBlockType
    let isPrePlaced: Bool
    var executionState: ExecutionState

    // Editable fields
    var expressionText: String
    var variableName: String
    var definitionText: String
    var condition: Condition
    var equationText: String
    var divisorText: String

    // Cases-specific fields
    var splitVariable: String
    var caseSpecs: [CaseSpec]?
    var caseSubItems: [[WorkspaceItem]]?
    var caseWitnessNames: [[String]]?
    
    // Use-specific fields
    var theoremLabel: String

    // Read-only result fields
    var subtitleText: String?
    var displayText: String?

    init(
        blockType: WorkspaceBlockType,
        isPrePlaced: Bool = false,
        expressionText: String = "",
        variableName: String = "",
        definitionText: String = "",
        condition: Condition = .isEven,
        equationText: String = "",
        divisorText: String = "",
        splitVariable: String = "",
        caseSpecs: [CaseSpec]? = nil,
        caseSubItems: [[WorkspaceItem]]? = nil,
        theoremLabel: String = ""
    ) {
        self.id = UUID()
        self.blockType = blockType
        self.isPrePlaced = isPrePlaced
        self.executionState = .pending
        self.expressionText = expressionText
        self.variableName = variableName
        self.definitionText = definitionText
        self.condition = condition
        self.equationText = equationText
        self.divisorText = divisorText
        self.splitVariable = splitVariable
        self.caseSpecs = caseSpecs
        self.caseSubItems = caseSubItems
        self.theoremLabel = theoremLabel
    }
}

// MARK: - Color Extensions

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: Double
        switch hex.count {
        case 6:
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        default:
            r = 1; g = 1; b = 1
        }
        self.init(red: r, green: g, blue: b)
    }

    static func adaptive(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            let h = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            var int: UInt64 = 0
            Scanner(string: h).scanHexInt64(&int)
            return UIColor(
                red: CGFloat((int >> 16) & 0xFF) / 255.0,
                green: CGFloat((int >> 8) & 0xFF) / 255.0,
                blue: CGFloat(int & 0xFF) / 255.0,
                alpha: 1
            )
        })
    }
}
