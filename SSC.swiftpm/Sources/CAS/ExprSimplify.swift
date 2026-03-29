import Foundation

extension Expr {
    /// Expand: distribute multiplication over addition and expand integer powers of sums.
    public func expand() -> Expr {
        switch self {
        case .integer, .rational, .double, .symbol, .constant:
            return self

        case .fn(let fn, let arg):
            return Expr.makeFn(fn, arg.expand())

        case .pow(let base, let exp):
            let expandedBase = base.expand()
            let expandedExp = exp.expand()

            // (a + b + ...)^n where n is a small positive integer
            if case .add(let terms) = expandedBase, case .integer(let n) = expandedExp, n >= 2, n <= 20 {
                return expandPowerOfSum(terms: terms, power: n)
            }

            // (a * b * ...)^n → a^n * b^n * ... (distribute exponent over product)
            if case .mul(let factors) = expandedBase, case .integer(let n) = expandedExp, n >= 2, n <= 20 {
                let poweredFactors = factors.map { Expr.makePow($0, .integer(n)) }
                return Expr.makeMulMultiple(poweredFactors)
            }

            return Expr.makePow(expandedBase, expandedExp)

        case .mul(let factors):
            // Expand each factor first
            let expandedFactors = factors.map { $0.expand() }
            // Distribute: if any factor is an add, distribute
            return distributeMultiplication(expandedFactors)

        case .add(let terms):
            let expandedTerms = terms.map { $0.expand() }
            return Expr.makeAddMultiple(expandedTerms)
        }
    }

    /// Simplify: currently calls expand() for basic simplification.
    public func simplify() -> Expr {
        expand()
    }
}

/// Expand (t1 + t2 + ...)^n by repeated multiplication.
private func expandPowerOfSum(terms: [Expr], power: Int) -> Expr {
    guard power >= 2 else {
        return Expr.makeAddMultiple(terms)
    }

    var result = Expr.makeAddMultiple(terms)
    let base = result
    for _ in 1..<power {
        result = distributeTwoFactors(result, base)
    }
    return result
}

/// Distribute multiplication across a list of factors, expanding sums.
private func distributeMultiplication(_ factors: [Expr]) -> Expr {
    guard !factors.isEmpty else { return .integer(1) }

    var result = factors[0]
    for i in 1..<factors.count {
        result = distributeTwoFactors(result, factors[i])
    }
    return result
}

/// Distribute (a1 + a2 + ...) * (b1 + b2 + ...) = sum of ai*bj.
/// If neither is a sum, just multiply.
private func distributeTwoFactors(_ a: Expr, _ b: Expr) -> Expr {
    let aTerms: [Expr]
    let bTerms: [Expr]

    if case .add(let t) = a { aTerms = t } else { aTerms = [a] }
    if case .add(let t) = b { bTerms = t } else { bTerms = [b] }

    if aTerms.count == 1 && bTerms.count == 1 {
        return Expr.makeMul(aTerms[0], bTerms[0])
    }

    var products: [Expr] = []
    for at in aTerms {
        for bt in bTerms {
            products.append(Expr.makeMul(at, bt))
        }
    }
    return Expr.makeAddMultiple(products)
}
