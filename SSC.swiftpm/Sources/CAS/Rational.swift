import Foundation

public struct Rational: Hashable, Sendable, Comparable {
    public let p: Int
    public let q: Int

    public init(_ p: Int, _ q: Int) {
        precondition(q != 0, "Rational denominator cannot be zero")
        let sign = q < 0 ? -1 : 1
        let g = Rational.gcd(Swift.abs(p), Swift.abs(q))
        self.p = sign * p / g
        self.q = sign * q / g
    }

    public init(_ n: Int) {
        self.p = n
        self.q = 1
    }

    public var isInteger: Bool { q == 1 }
    public var toDouble: Double { Double(p) / Double(q) }
    public var isZero: Bool { p == 0 }
    public var isOne: Bool { p == 1 && q == 1 }

    public static func gcd(_ a: Int, _ b: Int) -> Int {
        var a = a, b = b
        while b != 0 {
            let t = b
            b = a % b
            a = t
        }
        return a
    }

    public static func lcm(_ a: Int, _ b: Int) -> Int {
        if a == 0 || b == 0 { return 0 }
        return Swift.abs(a / gcd(a, b) * b)
    }

    // MARK: - Arithmetic

    public static func + (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.p * rhs.q + rhs.p * lhs.q, lhs.q * rhs.q)
    }

    public static func - (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.p * rhs.q - rhs.p * lhs.q, lhs.q * rhs.q)
    }

    public static func * (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.p * rhs.p, lhs.q * rhs.q)
    }

    public static func / (lhs: Rational, rhs: Rational) -> Rational {
        precondition(rhs.p != 0, "Division by zero")
        return Rational(lhs.p * rhs.q, lhs.q * rhs.p)
    }

    public static prefix func - (r: Rational) -> Rational {
        Rational(-r.p, r.q)
    }

    // MARK: - Comparable

    public static func < (lhs: Rational, rhs: Rational) -> Bool {
        lhs.p * rhs.q < rhs.p * lhs.q
    }
}

extension Rational: CustomStringConvertible {
    public var description: String {
        if q == 1 { return "\(p)" }
        return "\(p)/\(q)"
    }
}

extension Rational: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) {
        self.init(value)
    }
}
