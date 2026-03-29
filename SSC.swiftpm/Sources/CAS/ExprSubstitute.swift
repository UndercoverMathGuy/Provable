import Foundation

extension Expr {
    /// Substitute all occurrences of `variable` with `replacement`.
    /// Rebuilds through smart constructors for re-canonicalization.
    public func substitute(_ variable: Expr, with replacement: Expr) -> Expr {
        if self == variable { return replacement }

        switch self {
        case .integer, .rational, .double, .constant:
            return self

        case .symbol:
            // Already checked equality above
            return self

        case .add(let terms):
            let newTerms = terms.map { $0.substitute(variable, with: replacement) }
            return Expr.makeAddMultiple(newTerms)

        case .mul(let factors):
            let newFactors = factors.map { $0.substitute(variable, with: replacement) }
            return Expr.makeMulMultiple(newFactors)

        case .pow(let base, let exp):
            return Expr.makePow(
                base.substitute(variable, with: replacement),
                exp.substitute(variable, with: replacement)
            )

        case .fn(let fn, let arg):
            return Expr.makeFn(fn, arg.substitute(variable, with: replacement))
        }
    }

    /// Substitute a named variable with a replacement expression.
    public func substitute(_ variableName: String, with replacement: Expr) -> Expr {
        substitute(.symbol(variableName), with: replacement)
    }

    /// Collect all free variable names in this expression.
    public func variables() -> Set<String> {
        var result = Set<String>()
        collectVariables(into: &result)
        return result
    }

    private func collectVariables(into result: inout Set<String>) {
        switch self {
        case .integer, .rational, .double, .constant:
            break
        case .symbol(let name):
            result.insert(name)
        case .add(let terms):
            for term in terms { term.collectVariables(into: &result) }
        case .mul(let factors):
            for factor in factors { factor.collectVariables(into: &result) }
        case .pow(let base, let exp):
            base.collectVariables(into: &result)
            exp.collectVariables(into: &result)
        case .fn(_, let arg):
            arg.collectVariables(into: &result)
        }
    }
}
