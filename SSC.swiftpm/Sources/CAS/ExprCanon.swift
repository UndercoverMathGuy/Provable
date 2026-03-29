import Foundation

// MARK: - Helpers

extension Expr {
    /// Decompose expr into (coefficient, rest).
    /// e.g. mul([3, x]) -> (3, x), mul([2, x, y]) -> (2, mul([x,y])), x -> (1, x), integer(5) -> (5, integer(1))
    func splitCoefficient() -> (Rational, Expr) {
        switch self {
        case .integer(let n):
            return (Rational(n), .integer(1))
        case .rational(let p, let q):
            return (Rational(p, q), .integer(1))
        case .mul(let factors):
            // Look for a numeric factor at the front (sorted, so numerics come first)
            if let first = factors.first {
                switch first {
                case .integer(let n):
                    let rest = Array(factors.dropFirst())
                    let restExpr = rest.count == 1 ? rest[0] : .mul(rest)
                    return (Rational(n), restExpr)
                case .rational(let p, let q):
                    let rest = Array(factors.dropFirst())
                    let restExpr = rest.count == 1 ? rest[0] : .mul(rest)
                    return (Rational(p, q), restExpr)
                default:
                    break
                }
            }
            return (Rational(1), self)
        default:
            return (Rational(1), self)
        }
    }

    /// Decompose expr into (base, exponent).
    /// e.g. pow(x, 3) -> (x, 3), x -> (x, 1), x^2 -> (x, 2)
    func splitBaseExponent() -> (Expr, Expr) {
        switch self {
        case .pow(let base, let exp):
            return (base, exp)
        default:
            return (self, .integer(1))
        }
    }

    /// Convert a Rational to the appropriate Expr
    static func fromRational(_ r: Rational) -> Expr {
        if r.isInteger {
            return .integer(r.p)
        }
        return .rational(r.p, r.q)
    }

    /// Try to extract a Rational from an Expr
    func toRational() -> Rational? {
        switch self {
        case .integer(let n): return Rational(n)
        case .rational(let p, let q): return Rational(p, q)
        default: return nil
        }
    }

    /// Check if this is a numeric value
    var isNumeric: Bool {
        switch self {
        case .integer, .rational, .double: return true
        default: return false
        }
    }
}

// MARK: - Smart Constructors

extension Expr {
    public static func makeRational(_ p: Int, _ q: Int) -> Expr {
        let r = Rational(p, q)
        return fromRational(r)
    }

    public static func makeAdd(_ a: Expr, _ b: Expr) -> Expr {
        // Collect all addends (flatten)
        var terms: [Expr] = []
        flattenAdd(a, into: &terms)
        flattenAdd(b, into: &terms)
        return buildAdd(terms)
    }

    public static func makeAddMultiple(_ exprs: [Expr]) -> Expr {
        var terms: [Expr] = []
        for e in exprs {
            flattenAdd(e, into: &terms)
        }
        return buildAdd(terms)
    }

    private static func flattenAdd(_ expr: Expr, into terms: inout [Expr]) {
        if case .add(let children) = expr {
            for child in children {
                flattenAdd(child, into: &terms)
            }
        } else {
            terms.append(expr)
        }
    }

    private static func buildAdd(_ terms: [Expr]) -> Expr {
        // Group by non-coefficient part and sum coefficients
        var coeffMap: [(key: Expr, coeff: Rational)] = []

        // Also accumulate a numeric sum
        var numericSum = Rational(0)
        var doubleSum: Double? = nil

        for term in terms {
            if case .double(let d) = term {
                doubleSum = (doubleSum ?? 0.0) + d
                continue
            }

            let (coeff, rest) = term.splitCoefficient()

            if rest == .integer(1) {
                // Pure numeric
                numericSum = numericSum + coeff
            } else {
                // Look for existing entry with same rest
                if let idx = coeffMap.firstIndex(where: { $0.key == rest }) {
                    coeffMap[idx].coeff = coeffMap[idx].coeff + coeff
                } else {
                    coeffMap.append((key: rest, coeff: coeff))
                }
            }
        }

        // Combine double and rational sums
        if let ds = doubleSum {
            numericSum = numericSum + Rational(0) // keep rational separate
            let totalDouble = ds + numericSum.toDouble
            // Build result terms
            var result: [Expr] = []
            if totalDouble != 0.0 {
                result.append(.double(totalDouble))
            }
            for (key, coeff) in coeffMap {
                if coeff.isZero { continue }
                if coeff.isOne {
                    result.append(key)
                } else {
                    result.append(makeMul(fromRational(coeff), key))
                }
            }
            if result.isEmpty { return .double(0.0) }
            if result.count == 1 { return result[0] }
            result.sort()
            return .add(result)
        }

        // Build result terms (rational only)
        var result: [Expr] = []

        if !numericSum.isZero {
            result.append(fromRational(numericSum))
        }

        for (key, coeff) in coeffMap {
            if coeff.isZero { continue }
            if coeff.isOne {
                result.append(key)
            } else {
                result.append(makeMul(fromRational(coeff), key))
            }
        }

        if result.isEmpty { return .integer(0) }
        if result.count == 1 { return result[0] }
        result.sort()
        return .add(result)
    }

    public static func makeMul(_ a: Expr, _ b: Expr) -> Expr {
        var factors: [Expr] = []
        flattenMul(a, into: &factors)
        flattenMul(b, into: &factors)
        return buildMul(factors)
    }

    public static func makeMulMultiple(_ exprs: [Expr]) -> Expr {
        var factors: [Expr] = []
        for e in exprs {
            flattenMul(e, into: &factors)
        }
        return buildMul(factors)
    }

    private static func flattenMul(_ expr: Expr, into factors: inout [Expr]) {
        if case .mul(let children) = expr {
            for child in children {
                flattenMul(child, into: &factors)
            }
        } else {
            factors.append(expr)
        }
    }

    private static func buildMul(_ factors: [Expr]) -> Expr {
        // Separate numeric coefficient from symbolic factors
        var numericCoeff = Rational(1)
        var doubleCoeff: Double? = nil
        var basePowers: [(base: Expr, exp: Expr)] = []

        for factor in factors {
            switch factor {
            case .integer(let n):
                if n == 0 { return .integer(0) }
                numericCoeff = numericCoeff * Rational(n)
            case .rational(let p, let q):
                numericCoeff = numericCoeff * Rational(p, q)
            case .double(let d):
                if d == 0.0 { return .double(0.0) }
                doubleCoeff = (doubleCoeff ?? 1.0) * d
            default:
                let (base, exp) = factor.splitBaseExponent()
                if let idx = basePowers.firstIndex(where: { $0.base == base }) {
                    basePowers[idx].exp = makeAdd(basePowers[idx].exp, exp)
                } else {
                    basePowers.append((base: base, exp: exp))
                }
            }
        }

        // Handle double coefficient
        if let dc = doubleCoeff {
            let totalDouble = dc * numericCoeff.toDouble
            var result: [Expr] = []
            if totalDouble != 1.0 || basePowers.isEmpty {
                if basePowers.isEmpty { return .double(totalDouble) }
                result.append(.double(totalDouble))
            }
            for (base, exp) in basePowers {
                result.append(makePow(base, exp))
            }
            if result.count == 1 { return result[0] }
            result.sort()
            return .mul(result)
        }

        // Build result
        var result: [Expr] = []

        if numericCoeff.isZero { return .integer(0) }
        if !numericCoeff.isOne || basePowers.isEmpty {
            if basePowers.isEmpty { return fromRational(numericCoeff) }
            result.append(fromRational(numericCoeff))
        }

        for (base, exp) in basePowers {
            let powered = makePow(base, exp)
            if powered == .integer(0) { return .integer(0) }
            result.append(powered)
        }

        if result.count == 1 { return result[0] }
        result.sort()
        return .mul(result)
    }

    public static func makePow(_ base: Expr, _ exp: Expr) -> Expr {
        // x^0 = 1
        if exp == .integer(0) { return .integer(1) }
        // x^1 = x
        if exp == .integer(1) { return base }
        // 0^n = 0 (for positive n)
        if base == .integer(0) {
            if case .integer(let n) = exp, n > 0 { return .integer(0) }
        }
        // 1^n = 1
        if base == .integer(1) { return .integer(1) }

        // Numeric evaluation for integer base and exponent
        if case .integer(let b) = base, case .integer(let e) = exp {
            if e > 0 && e <= 10 {
                // Compute small integer powers
                var result = 1
                var overflow = false
                for _ in 0..<e {
                    let (newResult, didOverflow) = result.multipliedReportingOverflow(by: b)
                    if didOverflow { overflow = true; break }
                    result = newResult
                }
                if !overflow {
                    return .integer(result)
                }
            }
            if e < 0 {
                // b^(-e) = 1/b^e -> rational or pow
                if e == -1 {
                    return .rational(1, b)
                }
            }
        }

        // Rational base with integer exponent
        if case .rational(let p, let q) = base, case .integer(let e) = exp {
            if e > 0 && e <= 10 {
                var rp = 1, rq = 1
                var overflow = false
                for _ in 0..<e {
                    let (np, o1) = rp.multipliedReportingOverflow(by: p)
                    let (nq, o2) = rq.multipliedReportingOverflow(by: q)
                    if o1 || o2 { overflow = true; break }
                    rp = np; rq = nq
                }
                if !overflow {
                    return makeRational(rp, rq)
                }
            }
            if e == -1 {
                return makeRational(q, p)
            }
        }

        // Power of power: (x^a)^b = x^(a*b)
        if case .pow(let innerBase, let innerExp) = base {
            return makePow(innerBase, makeMul(innerExp, exp))
        }

        return .pow(base, exp)
    }

    public static func makeNeg(_ a: Expr) -> Expr {
        // -integer(n) -> integer(-n)
        if case .integer(let n) = a {
            return .integer(-n)
        }
        if case .rational(let p, let q) = a {
            return .rational(-p, q)
        }
        if case .double(let d) = a {
            return .double(-d)
        }
        return makeMul(.integer(-1), a)
    }

    public static func makeSub(_ a: Expr, _ b: Expr) -> Expr {
        makeAdd(a, makeNeg(b))
    }

    public static func makeDiv(_ a: Expr, _ b: Expr) -> Expr {
        // Rational division
        if let ra = a.toRational(), let rb = b.toRational() {
            if rb.isZero { fatalError("Division by zero") }
            return fromRational(ra / rb)
        }
        return makeMul(a, makePow(b, .integer(-1)))
    }

    public static func makeFn(_ fn: MathFn, _ arg: Expr) -> Expr {
        // sqrt of perfect squares
        if fn == .sqrt, case .integer(let n) = arg, n >= 0 {
            let s = Int(Foundation.sqrt(Double(n)))
            if s * s == n {
                return .integer(s)
            }
        }
        // exp(0) = 1
        if fn == .exp, arg == .integer(0) {
            return .integer(1)
        }
        // sqrt(0) = 0
        if fn == .sqrt, arg == .integer(0) {
            return .integer(0)
        }
        return .fn(fn, arg)
    }
}
