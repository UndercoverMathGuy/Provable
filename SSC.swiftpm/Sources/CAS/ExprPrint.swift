import Foundation

extension Expr: CustomStringConvertible {
    public var description: String {
        formatExpr(self, context: .top)
    }
}

private enum PrintContext {
    case top
    case addChild
    case mulChild
    case powBase
    case powExponent
    case fnArg
}

private func formatExpr(_ expr: Expr, context: PrintContext) -> String {
    switch expr {
    case .integer(let n):
        if n < 0 && context != .top && context != .addChild {
            return "(\(n))"
        }
        return "\(n)"

    case .rational(let p, let q):
        let s = "\(p)/\(q)"
        switch context {
        case .top, .addChild:
            return s
        default:
            return "(\(s))"
        }

    case .double(let d):
        if d < 0 && context != .top && context != .addChild {
            return "(\(formatDouble(d)))"
        }
        return formatDouble(d)

    case .symbol(let s):
        return s

    case .constant(let c):
        return c.rawValue

    case .add(let terms):
        let s = formatAdd(terms)
        switch context {
        case .top, .addChild:
            return s
        default:
            return "(\(s))"
        }

    case .mul(let factors):
        let s = formatMul(factors)
        switch context {
        case .top, .addChild, .mulChild:
            return s
        default:
            return "(\(s))"
        }

    case .pow(let base, let exponent):
        // Special case: x^(1/2) -> √x
        if isHalf(exponent) {
            let baseStr = formatExpr(base, context: .fnArg)
            return "√\(baseStr)"
        }
        // Special case: x^(-1) -> 1/x
        if exponent == .integer(-1) {
            let baseStr = formatExpr(base, context: .mulChild)
            return "1/\(baseStr)"
        }
        // Special case: x^2, x^3, x^4 -> x², x³, x⁴ (superscripts)
        if case .integer(let n) = exponent, n >= 0 && n <= 9 {
            let baseStr = formatExpr(base, context: .powBase)
            return "\(baseStr)\(superscript(for: Int(n)))"
        }
        // Special case: x^(-2), x^(-3) etc -> x⁻² 
        if case .integer(let n) = exponent, n < 0 && n >= -9 {
            let baseStr = formatExpr(base, context: .powBase)
            return "\(baseStr)⁻\(superscript(for: Int(-n)))"
        }
        let baseStr = formatExpr(base, context: .powBase)
        let expStr = formatExpr(exponent, context: .powExponent)
        return "\(baseStr)^\(expStr)"

    case .fn(let fn, let arg):
        let argStr = formatExpr(arg, context: .fnArg)
        // Render sqrt as √ symbol
        if fn == .sqrt {
            return "√\(argStr)"
        }
        return "\(fn.rawValue)(\(argStr))"
    }
}

/// Check if an expression represents 1/2
private func isHalf(_ expr: Expr) -> Bool {
    switch expr {
    case .rational(1, 2):
        return true
    case .mul(let factors):
        // Check for 1 * 2^(-1) or similar
        if factors.count == 2 {
            let hasOne = factors.contains(.integer(1))
            let hasInvTwo = factors.contains(.pow(.integer(2), .integer(-1)))
            if hasOne && hasInvTwo { return true }
        }
        return false
    default:
        return false
    }
}

private func formatAdd(_ terms: [Expr]) -> String {
    guard !terms.isEmpty else { return "0" }

    // Reorder terms: put variable terms before constants (standard math convention)
    // e.g. 1 + 2j becomes 2j + 1
    let reordered = terms.sorted { lhs, rhs in
        let lhsIsConstant = isNumericConstant(lhs)
        let rhsIsConstant = isNumericConstant(rhs)
        if lhsIsConstant != rhsIsConstant {
            return !lhsIsConstant // non-constants come first
        }
        return false // preserve relative order otherwise
    }

    var result = ""
    for (i, term) in reordered.enumerated() {
        if i == 0 {
            result += formatExpr(term, context: .addChild)
        } else {
            // Check if the term is negative
            if let negTerm = extractNegation(term) {
                result += " - " + formatExpr(negTerm, context: .mulChild)
            } else {
                result += " + " + formatExpr(term, context: .addChild)
            }
        }
    }
    return result
}

/// Check if expression is a pure numeric constant (no variables)
private func isNumericConstant(_ expr: Expr) -> Bool {
    switch expr {
    case .integer, .rational, .double:
        return true
    case .constant:
        return true
    default:
        return false
    }
}

/// Try to extract negation: if term is mul([-1, ...]) or integer(negative), return the positive part
private func extractNegation(_ expr: Expr) -> Expr? {
    switch expr {
    case .integer(let n) where n < 0:
        return .integer(-n)
    case .rational(let p, let q) where p < 0:
        return .rational(-p, q)
    case .double(let d) where d < 0:
        return .double(-d)
    case .mul(let factors):
        if let first = factors.first, first == .integer(-1) {
            let rest = Array(factors.dropFirst())
            if rest.count == 1 { return rest[0] }
            return .mul(rest)
        }
        // Check for negative numeric coefficient
        if let first = factors.first, case .integer(let n) = first, n < 0 {
            var newFactors = factors
            newFactors[0] = .integer(-n)
            if newFactors[0] == .integer(1) {
                let rest = Array(newFactors.dropFirst())
                if rest.count == 1 { return rest[0] }
                return .mul(rest)
            }
            return .mul(newFactors)
        }
        return nil
    default:
        return nil
    }
}

private func formatMul(_ factors: [Expr]) -> String {
    guard !factors.isEmpty else { return "1" }

    // Special case: -1 * rest -> -rest
    if factors.count >= 2 && factors[0] == .integer(-1) {
        let rest = Array(factors.dropFirst())
        let restStr: String
        if rest.count == 1 {
            restStr = formatExpr(rest[0], context: .mulChild)
        } else {
            restStr = formatMul(rest)
        }
        return "-\(restStr)"
    }

    // Special case: rational(p,q) * rest -> (p * rest) / q  (pretty fraction)
    // e.g. (1/2)*a -> a/2,  (3/4)*x -> 3x/4
    if factors.count >= 2, case .rational(let p, let q) = factors[0], q != 0 {
        let rest = Array(factors.dropFirst())
        let restStr: String
        if rest.count == 1 {
            restStr = formatExpr(rest[0], context: .mulChild)
        } else {
            restStr = formatMul(rest)
        }
        if p == 1 {
            return "\(restStr)/\(q)"
        } else if p == -1 {
            return "-\(restStr)/\(q)"
        } else {
            return "\(p)\(restStr)/\(q)"
        }
    }

    var result = ""
    for (i, factor) in factors.enumerated() {
        let s = formatExpr(factor, context: .mulChild)
        if i > 0 {
            let prev = factors[i - 1]
            // Use implicit multiplication (no *) when a numeric is followed by
            // a symbol, constant, function, or parenthesized expression
            let prevIsNumeric: Bool = {
                switch prev {
                case .integer, .rational, .double: return true
                default: return false
                }
            }()
            let currImplicit: Bool = {
                switch factor {
                case .symbol, .constant, .fn: return true
                case .add, .pow: return true  // these get parenthesized
                default: return false
                }
            }()
            if prevIsNumeric && currImplicit {
                // no separator — implicit multiplication
            } else {
                result += "*"
            }
        }
        result += s
    }
    return result
}

private func formatDouble(_ d: Double) -> String {
    if d == d.rounded() && !d.isInfinite && !d.isNaN {
        return String(format: "%.1f", d)
    }
    return "\(d)"
}

/// Convert a single digit (0-9) to its Unicode superscript character
private func superscript(for digit: Int) -> String {
    let superscripts = ["⁰", "¹", "²", "³", "⁴", "⁵", "⁶", "⁷", "⁸", "⁹"]
    guard digit >= 0 && digit <= 9 else { return "^\(digit)" }
    return superscripts[digit]
}
