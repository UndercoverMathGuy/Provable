import Foundation
import CAS
import MM

/// Specification for a single case in a `cases` block
public struct CaseSpec: Sendable, Codable {
    public let condition: Condition
    public let expressions: [String]

    public init(condition: Condition, expressions: [String]) {
        self.condition = condition
        self.expressions = expressions
    }
}

/// A registered theorem available for use in proofs
public struct TheoremEntry: Sendable {
    public let name: String
    public let hypotheses: [Stmt]
    public let conclusion: Stmt
    public let variables: [String]

    public init(name: String, hypotheses: [Stmt], conclusion: Stmt, variables: [String]) {
        self.name = name
        self.hypotheses = hypotheses
        self.conclusion = conclusion
        self.variables = variables
    }
}

/// A block-based proof step
public enum ProofBlock: Sendable {
    /// Assume a condition holds for the given expressions.
    /// Optional witnesses: variable names that exist as a consequence of the assumption
    /// (e.g., assuming rational(√2) implies ∃ integers a,b with √2 = a/b).
    case assume(expressions: [String], condition: Condition, witnesses: [String] = [])

    /// Introduce a named variable with a definition
    case introduce(name: String, definition: String)

    /// Verify algebraic equalities (each string is "LHS = RHS")
    case algebra(equations: [String])

    /// Derive a new statement from cited references
    case therefore(expressions: [String], condition: Condition, references: [Int])

    /// Apply a registered theorem using cited references
    case use(theoremLabel: String, references: [Int])

    /// Conclude the proof goal from cited references
    case conclude(expressions: [String], condition: Condition, references: [Int])

    /// Case split: each case has a condition assumption and a sub-proof
    case cases(specs: [CaseSpec], subProofs: [[ProofBlock]])

    /// Derive a contradiction from two contradictory references
    case contradiction(ref1: Int, ref2: Int)
}

/// Result of executing a proof block
public enum BlockResult: Sendable {
    case assumption(label: String, condition: Condition, mmStmt: Stmt, witnesses: [String] = [], coprimeLabel: String? = nil)
    case introduction(name: String, label: String, mmStmt: Stmt)
    case algebraVerification(labels: [String], mmStmts: [Stmt], casEquations: [(lhs: Expr, rhs: Expr)])
    case derivation(label: String, condition: Condition, mmStmt: Stmt)
    case theoremApplication(label: String, theoremLabel: String, mmStmt: Stmt)
    case conclusion(label: String, condition: Condition, mmStmt: Stmt)
    case casesSplit(label: String, mmStmt: Stmt)
    case contradiction(label: String, mmStmt: Stmt)

    /// All MM statements produced by this result
    public var mmStmts: [Stmt] {
        switch self {
        case .assumption(_, _, let s, _, _): return [s]
        case .introduction(_, _, let s): return [s]
        case .algebraVerification(_, let stmts, _): return stmts
        case .derivation(_, _, let s): return [s]
        case .theoremApplication(_, _, let s): return [s]
        case .conclusion(_, _, let s): return [s]
        case .casesSplit(_, let s): return [s]
        case .contradiction(_, let s): return [s]
        }
    }

    /// The primary (first) MM statement
    public var primaryMMStmt: Stmt {
        return mmStmts[0]
    }

    /// The condition asserted by this result, if any
    public var condition: Condition? {
        switch self {
        case .assumption(_, let c, _, _, _): return c
        case .derivation(_, let c, _): return c
        case .conclusion(_, let c, _): return c
        case .theoremApplication(_, _, let stmt):
            return Condition.from(mmKeyword: stmt.first ?? "")
        default: return nil
        }
    }

    /// All labels from this result
    public var allLabels: [String] {
        switch self {
        case .assumption(let l, _, _, _, _): return [l]
        case .introduction(_, let l, _): return [l]
        case .algebraVerification(let ls, _, _): return ls
        case .derivation(let l, _, _): return [l]
        case .theoremApplication(let l, _, _): return [l]
        case .conclusion(let l, _, _): return [l]
        case .casesSplit(let l, _): return [l]
        case .contradiction(let l, _): return [l]
        }
    }
}

// MARK: - ProofBlock Codable

extension ProofBlock: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, expressions, condition, witnesses, name, definition
        case equations, references, theoremLabel, ref1, ref2
        case specs, subProofs
    }

    private enum BlockType: String, Codable {
        case assume, introduce, algebra, therefore, use, conclude, cases, contradiction
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .assume(let expressions, let condition, let witnesses):
            try container.encode(BlockType.assume, forKey: .type)
            try container.encode(expressions, forKey: .expressions)
            try container.encode(condition, forKey: .condition)
            try container.encode(witnesses, forKey: .witnesses)
        case .introduce(let name, let definition):
            try container.encode(BlockType.introduce, forKey: .type)
            try container.encode(name, forKey: .name)
            try container.encode(definition, forKey: .definition)
        case .algebra(let equations):
            try container.encode(BlockType.algebra, forKey: .type)
            try container.encode(equations, forKey: .equations)
        case .therefore(let expressions, let condition, let references):
            try container.encode(BlockType.therefore, forKey: .type)
            try container.encode(expressions, forKey: .expressions)
            try container.encode(condition, forKey: .condition)
            try container.encode(references, forKey: .references)
        case .use(let theoremLabel, let references):
            try container.encode(BlockType.use, forKey: .type)
            try container.encode(theoremLabel, forKey: .theoremLabel)
            try container.encode(references, forKey: .references)
        case .conclude(let expressions, let condition, let references):
            try container.encode(BlockType.conclude, forKey: .type)
            try container.encode(expressions, forKey: .expressions)
            try container.encode(condition, forKey: .condition)
            try container.encode(references, forKey: .references)
        case .cases(let specs, let subProofs):
            try container.encode(BlockType.cases, forKey: .type)
            try container.encode(specs, forKey: .specs)
            try container.encode(subProofs, forKey: .subProofs)
        case .contradiction(let ref1, let ref2):
            try container.encode(BlockType.contradiction, forKey: .type)
            try container.encode(ref1, forKey: .ref1)
            try container.encode(ref2, forKey: .ref2)
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(BlockType.self, forKey: .type)
        switch type {
        case .assume:
            self = .assume(
                expressions: try container.decode([String].self, forKey: .expressions),
                condition: try container.decode(Condition.self, forKey: .condition),
                witnesses: try container.decodeIfPresent([String].self, forKey: .witnesses) ?? []
            )
        case .introduce:
            self = .introduce(
                name: try container.decode(String.self, forKey: .name),
                definition: try container.decode(String.self, forKey: .definition)
            )
        case .algebra:
            self = .algebra(equations: try container.decode([String].self, forKey: .equations))
        case .therefore:
            self = .therefore(
                expressions: try container.decode([String].self, forKey: .expressions),
                condition: try container.decode(Condition.self, forKey: .condition),
                references: try container.decode([Int].self, forKey: .references)
            )
        case .use:
            self = .use(
                theoremLabel: try container.decode(String.self, forKey: .theoremLabel),
                references: try container.decode([Int].self, forKey: .references)
            )
        case .conclude:
            self = .conclude(
                expressions: try container.decode([String].self, forKey: .expressions),
                condition: try container.decode(Condition.self, forKey: .condition),
                references: try container.decode([Int].self, forKey: .references)
            )
        case .cases:
            self = .cases(
                specs: try container.decode([CaseSpec].self, forKey: .specs),
                subProofs: try container.decode([[ProofBlock]].self, forKey: .subProofs)
            )
        case .contradiction:
            self = .contradiction(
                ref1: try container.decode(Int.self, forKey: .ref1),
                ref2: try container.decode(Int.self, forKey: .ref2)
            )
        }
    }
}
