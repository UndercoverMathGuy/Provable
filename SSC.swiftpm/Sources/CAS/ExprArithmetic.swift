import Foundation

// MARK: - Operator Overloads

extension Expr {
    public static func + (lhs: Expr, rhs: Expr) -> Expr {
        makeAdd(lhs, rhs)
    }

    public static func - (lhs: Expr, rhs: Expr) -> Expr {
        makeSub(lhs, rhs)
    }

    public static func * (lhs: Expr, rhs: Expr) -> Expr {
        makeMul(lhs, rhs)
    }

    public static func / (lhs: Expr, rhs: Expr) -> Expr {
        makeDiv(lhs, rhs)
    }

    public static prefix func - (expr: Expr) -> Expr {
        makeNeg(expr)
    }
}

// MARK: - Literal Conformances

extension Expr: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self = .integer(value)
    }
}

extension Expr: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) {
        self = .double(value)
    }
}

// MARK: - Free Functions

public func pow(_ base: Expr, _ exp: Expr) -> Expr {
    Expr.makePow(base, exp)
}

public func sqrt(_ arg: Expr) -> Expr {
    Expr.makeFn(.sqrt, arg)
}

public func exp(_ arg: Expr) -> Expr {
    Expr.makeFn(.exp, arg)
}
