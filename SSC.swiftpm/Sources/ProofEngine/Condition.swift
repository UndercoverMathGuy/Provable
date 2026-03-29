import Foundation
import MM

public enum Arity: Int, Sendable {
    case unary = 1
    case binary = 2
}

public enum Condition: String, CaseIterable, Sendable, Codable {
    case isEven
    case isOdd
    case divides
    case isRational
    case isIrrational
    case isPrime
    case coprime  // gcd(a, b) = 1

    public var arity: Arity {
        switch self {
        case .divides, .coprime:
            return .binary
        case .isEven, .isOdd, .isRational, .isIrrational, .isPrime:
            return .unary
        }
    }

    /// The MM predicate name
    public var mmPredicate: String {
        switch self {
        case .isEven: return "even"
        case .isOdd: return "odd"
        case .divides: return "divides"
        case .isRational: return "rational"
        case .isIrrational: return "irrational"
        case .isPrime: return "prime"
        case .coprime: return "coprime"
        }
    }

    /// Returns the contradictory condition, if one exists
    public var contradicts: Condition? {
        switch self {
        case .isEven: return .isOdd
        case .isOdd: return .isEven
        case .isRational: return .isIrrational
        case .isIrrational: return .isRational
        case .divides, .isPrime, .coprime: return nil
        }
    }

    /// Known exhaustive pairs for case analysis
    public static let exhaustivePairs: [[Condition]] = [
        [.isEven, .isOdd],
        [.isRational, .isIrrational]
    ]

    /// Reverse-lookup: MM predicate keyword → Condition
    public static func from(mmKeyword: String) -> Condition? {
        switch mmKeyword {
        case "even": return .isEven
        case "odd": return .isOdd
        case "divides": return .divides
        case "rational": return .isRational
        case "irrational": return .isIrrational
        case "prime": return .isPrime
        case "coprime": return .coprime
        default: return nil
        }
    }

    /// Build a complete MM statement by plugging expression token arrays into the template.
    public func buildMMStmt(expressions: [[Symbol]]) -> Stmt {
        switch arity {
        case .unary:
            // ["even", "(", ...exprTokens[0], ")"]
            var stmt: Stmt = [mmPredicate, "("]
            stmt.append(contentsOf: expressions[0])
            stmt.append(")")
            return stmt
        case .binary:
            // ["divides", "(", ...exprTokens[0], ",", ...exprTokens[1], ")"]
            var stmt: Stmt = [mmPredicate, "("]
            stmt.append(contentsOf: expressions[0])
            stmt.append(",")
            stmt.append(contentsOf: expressions[1])
            stmt.append(")")
            return stmt
        }
    }
}
