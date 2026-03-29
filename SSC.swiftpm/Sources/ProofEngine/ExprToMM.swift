import Foundation
import CAS
import MM

/// Convert a CAS Expr to MM token array [Symbol]
public func expressionToMM(_ expr: Expr) -> [Symbol] {
    switch expr {
    case .integer(let n):
        return ["\(n)"]

    case .rational(let p, let q):
        return ["(", "\(p)", "/", "\(q)", ")"]

    case .double(let d):
        return ["\(d)"]

    case .symbol(let name):
        return [name]

    case .constant(let c):
        return [c.rawValue]

    case .add(let terms):
        guard !terms.isEmpty else { return ["0"] }
        var tokens: [Symbol] = ["("]
        for (i, term) in terms.enumerated() {
            if i > 0 {
                tokens.append("+")
            }
            tokens.append(contentsOf: expressionToMM(term))
        }
        tokens.append(")")
        return tokens

    case .mul(let factors):
        guard !factors.isEmpty else { return ["1"] }
        var tokens: [Symbol] = ["("]
        for (i, factor) in factors.enumerated() {
            if i > 0 {
                tokens.append("*")
            }
            tokens.append(contentsOf: expressionToMM(factor))
        }
        tokens.append(")")
        return tokens

    case .pow(let base, let exp):
        var tokens: [Symbol] = ["("]
        tokens.append(contentsOf: expressionToMM(base))
        tokens.append("^")
        tokens.append(contentsOf: expressionToMM(exp))
        tokens.append(")")
        return tokens

    case .fn(let fn, let arg):
        var tokens: [Symbol] = [fn.rawValue, "("]
        tokens.append(contentsOf: expressionToMM(arg))
        tokens.append(")")
        return tokens
    }
}

/// Collect all MM constants needed for an expression (numeric literals, operators, etc.)
/// Does not include variable names — those are handled separately.
public func collectMMConstants(_ expr: Expr) -> Set<String> {
    var constants = Set<String>()
    collectMMConstantsHelper(expr, into: &constants)
    return constants
}

private func collectMMConstantsHelper(_ expr: Expr, into constants: inout Set<String>) {
    switch expr {
    case .integer(let n):
        constants.insert("\(n)")

    case .rational(let p, let q):
        constants.insert("\(p)")
        constants.insert("\(q)")
        constants.insert("/")
        constants.insert("(")
        constants.insert(")")

    case .double(let d):
        constants.insert("\(d)")

    case .symbol:
        // Variables, not constants
        break

    case .constant(let c):
        constants.insert(c.rawValue)

    case .add(let terms):
        constants.insert("(")
        constants.insert(")")
        constants.insert("+")
        for term in terms {
            collectMMConstantsHelper(term, into: &constants)
        }

    case .mul(let factors):
        constants.insert("(")
        constants.insert(")")
        constants.insert("*")
        for factor in factors {
            collectMMConstantsHelper(factor, into: &constants)
        }

    case .pow(let base, let exp):
        constants.insert("(")
        constants.insert(")")
        constants.insert("^")
        collectMMConstantsHelper(base, into: &constants)
        collectMMConstantsHelper(exp, into: &constants)

    case .fn(let fn, let arg):
        constants.insert(fn.rawValue)
        constants.insert("(")
        constants.insert(")")
        collectMMConstantsHelper(arg, into: &constants)
    }
}
