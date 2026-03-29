import Foundation

// MARK: - Error Types

public enum CASError: Error, LocalizedError {
    case parseError(String)
    case runtimeError(String)
    case divisionByZero
    case notImplemented
    case domainError

    public var errorDescription: String? {
        switch self {
        case .parseError(let expr):
            return "Failed to parse expression: \(expr)"
        case .runtimeError(let msg):
            return "Runtime error: \(msg)"
        case .divisionByZero:
            return "Division by zero"
        case .notImplemented:
            return "Operation not implemented"
        case .domainError:
            return "Domain error"
        }
    }
}

// MARK: - Expression Class

public final class Expression: CustomStringConvertible, Equatable, Hashable, @unchecked Sendable {
    public let expr: Expr

    public init(expr: Expr) {
        self.expr = expr
    }

    /// Initialize an empty expression (zero)
    public init() {
        self.expr = .integer(0)
    }

    /// Initialize by parsing a string expression
    public init(parsing string: String) throws {
        do {
            self.expr = try Expr.parse(string)
        } catch {
            throw CASError.parseError(string)
        }
    }

    /// Initialize as a symbol (variable)
    public init(symbol name: String) {
        self.expr = .symbol(name)
    }

    /// Initialize from an integer value
    public init(integer value: Int) {
        self.expr = .integer(value)
    }

    /// Initialize from a double value
    public init(double value: Double) {
        self.expr = .double(value)
    }

    // MARK: - CustomStringConvertible

    public var description: String {
        expr.description
    }

    // MARK: - Equatable

    public static func == (lhs: Expression, rhs: Expression) -> Bool {
        lhs.expr == rhs.expr
    }

    // MARK: - Hashable

    public func hash(into hasher: inout Hasher) {
        hasher.combine(expr)
    }

    // MARK: - Equivalence

    public static func equivalent(_ lhs: Expression, _ rhs: Expression) -> Bool {
        lhs.expr == rhs.expr
    }

    // MARK: - Core Methods

    /// Simplify the expression
    public func simplify() -> Expression {
        Expression(expr: expr.simplify())
    }

    /// Expand the expression (distribute products, expand powers)
    public func expand() -> Expression {
        Expression(expr: expr.expand())
    }

    /// Substitute a variable with another expression
    public func substitute(_ variable: Expression, with value: Expression) -> Expression {
        Expression(expr: expr.substitute(variable.expr, with: value.expr))
    }

    /// Substitute a variable (by name) with another expression
    public func substitute(_ variableName: String, with value: Expression) -> Expression {
        Expression(expr: expr.substitute(variableName, with: value.expr))
    }

    /// Substitute a variable with a numeric value
    public func substitute(_ variableName: String, with value: Double) -> Expression {
        Expression(expr: expr.substitute(variableName, with: .double(value)))
    }

    /// Get all free variables (symbols) in the expression
    public func variables() -> [Expression] {
        expr.variables().sorted().map { Expression(symbol: $0) }
    }

    /// Get variable names as strings
    public func variableNames() -> [String] {
        expr.variables().sorted()
    }

    /// Evaluate the expression numerically
    public func evaluate(precision: UInt = 53) -> Double? {
        expr.evaluate()
    }

    /// Negate the expression
    public func negated() -> Expression {
        Expression(expr: Expr.makeNeg(expr))
    }

    // MARK: - Type Checking

    /// Check if expression is a number
    public var isNumber: Bool {
        switch expr {
        case .integer, .rational, .double: return true
        default: return false
        }
    }

    /// Check if expression is an integer
    public var isInteger: Bool {
        if case .integer = expr { return true }
        return false
    }

    /// Check if expression is a symbol/variable
    public var isSymbol: Bool {
        if case .symbol = expr { return true }
        return false
    }

    // MARK: - Constants

    public static var zero: Expression {
        Expression(integer: 0)
    }

    public static var one: Expression {
        Expression(integer: 1)
    }

    public static var pi: Expression {
        Expression(expr: .constant(.pi))
    }

    public static var e: Expression {
        Expression(expr: .constant(.e))
    }

    public static var i: Expression {
        Expression(symbol: "i")
    }
}

// MARK: - Arithmetic Operators

extension Expression {
    public static func + (lhs: Expression, rhs: Expression) -> Expression {
        Expression(expr: lhs.expr + rhs.expr)
    }

    public static func - (lhs: Expression, rhs: Expression) -> Expression {
        Expression(expr: lhs.expr - rhs.expr)
    }

    public static func * (lhs: Expression, rhs: Expression) -> Expression {
        Expression(expr: lhs.expr * rhs.expr)
    }

    public static func / (lhs: Expression, rhs: Expression) -> Expression {
        Expression(expr: lhs.expr / rhs.expr)
    }

    public static func pow(_ base: Expression, _ exponent: Expression) -> Expression {
        Expression(expr: Expr.makePow(base.expr, exponent.expr))
    }

    public static prefix func - (expr: Expression) -> Expression {
        expr.negated()
    }
}

// MARK: - Mathematical Functions

extension Expression {
    public static func sqrt(_ expr: Expression) -> Expression {
        Expression(expr: Expr.makeFn(.sqrt, expr.expr))
    }

    public static func exp(_ expr: Expression) -> Expression {
        Expression(expr: Expr.makeFn(.exp, expr.expr))
    }
}

// MARK: - Literal Conformances

extension Expression: ExpressibleByIntegerLiteral {
    public convenience init(integerLiteral value: Int) {
        self.init(integer: value)
    }
}

extension Expression: ExpressibleByFloatLiteral {
    public convenience init(floatLiteral value: Double) {
        self.init(double: value)
    }
}
