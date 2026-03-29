import Foundation

public enum ProofError: Error, LocalizedError {
    case arityMismatch(condition: String, expected: Int, got: Int)
    case variableAlreadyDefined(String)
    case algebraEqualityFailed(line: Int, lhs: String, rhs: String)
    case parseError(String)
    case emptyAlgebraBlock
    case invalidAlgebraLine(String)
    case invalidReference(index: Int, count: Int)
    case derivationFailed(conclusion: String, reason: String)
    case theoremNotFound(String)
    case theoremApplicationFailed(theorem: String, reason: String)
    case goalMismatch(concluded: String, expected: String)
    case goalNotSet
    case casesNotExhaustive(conditions: [String])
    case casesMissingConclude(caseIndex: Int)
    case casesInconsistentConclusions
    case contradictionNotFound(stmt1: String, stmt2: String)
    case emptySubProof(caseIndex: Int)
    case noMatchingSubstitution(theorem: String)
    case variableNameConflict(name: String, reason: String)
    case unknownVariableInAlgebra(variable: String, equation: String)

    public var errorDescription: String? {
        switch self {
        case .arityMismatch(let condition, let expected, let got):
            let plural = expected == 1 ? "expression" : "expressions"
            return "The condition '\(condition)' needs exactly \(expected) \(plural), but you provided \(got). Check your input fields."
            
        case .variableAlreadyDefined(let name):
            return "The variable '\(name)' already exists. Choose a different name or use the correct one."
            
        case .algebraEqualityFailed(let line, let lhs, let rhs):
            return "Line \(line) doesn't check out: '\(lhs)' and '\(rhs)' aren't equal. Double-check your algebra steps."
            
        case .parseError(let expr):
            return "Can't understand '\(expr)'. Check for typos, missing operators, or unbalanced parentheses."
            
        case .emptyAlgebraBlock:
            return "This algebra block is empty. Add at least one equation (like 'a = b')."
            
        case .invalidAlgebraLine(let line):
            return "'\(line)' isn't a valid equation. Use the format 'left side = right side'."
            
        case .invalidReference(let index, let count):
            return "Trying to reference step \(index + 1), but there are only \(count) steps so far."
            
        case .derivationFailed(_, let reason):
            return reason
            
        case .theoremNotFound(let name):
            return "The theorem '\(name)' isn't available. Make sure you've unlocked it in earlier lessons."
            
        case .theoremApplicationFailed(_, let reason):
            return "Can't apply this theorem here: \(reason)"
            
        case .goalMismatch(let concluded, let expected):
            return "You're trying to conclude '\(concluded)', but the goal is '\(expected)'. Make sure your conclusion matches the goal exactly."
            
        case .goalNotSet:
            return "There's no goal set for this proof. Something went wrong with the lesson setup."
            
        case .casesNotExhaustive(let conditions):
            return "Your cases don't cover all possibilities. You have: \(conditions.joined(separator: ", ")). Make sure every case is handled."
            
        case .casesMissingConclude(let caseIndex):
            return "Case \(caseIndex + 1) needs a Conclude block at the end. Each case must reach the same conclusion."
            
        case .casesInconsistentConclusions:
            return "All cases must reach the same conclusion. Check that each case concludes the same statement."
            
        case .contradictionNotFound(_, _):
            return "No contradicting statements found. A contradiction needs opposite claims about the same thing (e.g., 'n is even' and 'n is odd')."
            
        case .emptySubProof(let caseIndex):
            return "Case \(caseIndex + 1) is empty. Add some proof steps before the conclusion."
            
        case .noMatchingSubstitution(let theorem):
            return "Can't match the theorem '\(theorem)' to your current proof steps. Make sure you have the right assumptions established."
            
        case .variableNameConflict(let name, let reason):
            return "Can't use '\(name)' as a variable name because \(reason). Pick a different name."
            
        case .unknownVariableInAlgebra(let variable, let equation):
            return "The variable '\(variable)' in '\(equation)' hasn't been defined yet. Use an Introduce block to define it first."
        }
    }
}
