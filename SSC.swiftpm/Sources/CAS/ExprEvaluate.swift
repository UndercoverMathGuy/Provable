import Foundation

extension Expr {
    /// Evaluate the expression to a Double. Returns nil if free variables remain.
    public func evaluate() -> Double? {
        switch self {
        case .integer(let n):
            return Double(n)

        case .rational(let p, let q):
            return Double(p) / Double(q)

        case .double(let d):
            return d

        case .symbol:
            return nil

        case .constant(let c):
            switch c {
            case .pi: return Double.pi
            case .e: return M_E
            }

        case .add(let terms):
            var sum = 0.0
            for term in terms {
                guard let val = term.evaluate() else { return nil }
                sum += val
            }
            return sum

        case .mul(let factors):
            var product = 1.0
            for factor in factors {
                guard let val = factor.evaluate() else { return nil }
                product *= val
            }
            return product

        case .pow(let base, let exp):
            guard let baseVal = base.evaluate(),
                  let expVal = exp.evaluate() else { return nil }
            return Foundation.pow(baseVal, expVal)

        case .fn(let fn, let arg):
            guard let argVal = arg.evaluate() else { return nil }
            switch fn {
            case .sqrt: return Foundation.sqrt(argVal)
            case .exp: return Foundation.exp(argVal)
            }
        }
    }
}
