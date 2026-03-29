import Foundation

public enum MathConstant: String, Hashable, Sendable, Comparable {
    case pi
    case e

    public static func < (lhs: MathConstant, rhs: MathConstant) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public enum MathFn: String, Hashable, Sendable, Comparable {
    case sqrt
    case exp

    public static func < (lhs: MathFn, rhs: MathFn) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public indirect enum Expr: Hashable, Sendable {
    case integer(Int)
    case rational(Int, Int)
    case double(Double)
    case symbol(String)
    case constant(MathConstant)
    case add([Expr])
    case mul([Expr])
    case pow(Expr, Expr)
    case fn(MathFn, Expr)
}

// MARK: - Comparable

extension Expr: Comparable {
    private var sortOrder: Int {
        switch self {
        case .integer: return 0
        case .rational: return 1
        case .double: return 2
        case .constant: return 3
        case .symbol: return 4
        case .fn: return 5
        case .pow: return 6
        case .mul: return 7
        case .add: return 8
        }
    }

    public static func < (lhs: Expr, rhs: Expr) -> Bool {
        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }
        switch (lhs, rhs) {
        case (.integer(let a), .integer(let b)):
            return a < b
        case (.rational(let p1, let q1), .rational(let p2, let q2)):
            return p1 * q2 < p2 * q1
        case (.double(let a), .double(let b)):
            return a < b
        case (.symbol(let a), .symbol(let b)):
            return a < b
        case (.constant(let a), .constant(let b)):
            return a < b
        case (.fn(let f1, let a1), .fn(let f2, let a2)):
            if f1 != f2 { return f1 < f2 }
            return a1 < a2
        case (.pow(let b1, let e1), .pow(let b2, let e2)):
            if b1 != b2 { return b1 < b2 }
            return e1 < e2
        case (.mul(let a), .mul(let b)):
            return lexicographicCompare(a, b)
        case (.add(let a), .add(let b)):
            return lexicographicCompare(a, b)
        default:
            return false
        }
    }

    private static func lexicographicCompare(_ a: [Expr], _ b: [Expr]) -> Bool {
        for (x, y) in zip(a, b) {
            if x != y { return x < y }
        }
        return a.count < b.count
    }
}

// MARK: - Fraction Detection

extension Expr {
    /// Returns true if the expression contains any rational number with denominator != 1,
    /// or any negative exponent (which represents division).
    public func containsFraction() -> Bool {
        switch self {
        case .integer, .double, .symbol, .constant:
            return false
        case .rational(_, let q):
            return q != 1
        case .add(let terms):
            return terms.contains { $0.containsFraction() }
        case .mul(let factors):
            return factors.contains { $0.containsFraction() }
        case .pow(let base, let exp):
            // Negative exponent means division (e.g. x^(-1))
            if case .integer(let n) = exp, n < 0 { return true }
            if case .rational(let p, _) = exp, p < 0 { return true }
            return base.containsFraction() || exp.containsFraction()
        case .fn(_, let arg):
            return arg.containsFraction()
        }
    }
}
