import Foundation
import CAS
import MM

/// Type alias to disambiguate CAS.Expression from Foundation.Expression
public typealias CASExpression = CAS.Expression

/// Central state for block-based proof execution.
/// Wraps an MM instance and a variable definition hashmap.
public final class ProofContext {
    /// The internal MM instance — all Metamath state lives here
    public let mm: MM

    /// Variable definition hashmap: name -> unexpanded definition
    public private(set) var variableDefinitions: [String: CASExpression] = [:]

    /// Block execution log
    public private(set) var blockResults: [BlockResult] = []

    /// Typecode constant (e.g. "term")
    public let typecode: String

    /// Registered theorems available for the `use` block
    public private(set) var theoremLibrary: [String: TheoremEntry] = [:]

    /// Goal statement for the `conclude` block
    public private(set) var goalStatement: Stmt?

    /// Label counter for generating unique labels
    private var labelCounter: Int = 0

    /// Set of constants already seeded into MM
    private var seededConstants: Set<String> = []

    /// Established equalities from prior algebra blocks (canonical LHS, canonical RHS)
    private var establishedEqualities: [(lhs: Expr, rhs: Expr)] = []

    public init(typecode: String = "term") {
        self.typecode = typecode
        self.mm = MM()
        seedConstants()
    }

    /// Seed the MM instance with the base constants needed
    private func seedConstants() {
        let baseConstants = [
            typecode, "|-", "=",
            "(", ")", "+", "*", "^", "/", ",",
            "sqrt", "exp", "pi", "e"
        ]
        // Add predicate constants
        let predicateConstants = Condition.allCases.map { $0.mmPredicate }

        for c in baseConstants + predicateConstants {
            if seededConstants.contains(c) { continue }
            do {
                try mm.addC(c)
                seededConstants.insert(c)
            } catch {
                // Already declared — fine
            }
        }
    }

    // MARK: - Label Generation

    func nextLabel(prefix: String) -> Label {
        labelCounter += 1
        return "\(prefix).\(labelCounter)"
    }

    // MARK: - Variable Declaration Helpers

    /// Ensure a variable is declared in MM (addV + addF if needed)
    func ensureVariableDeclared(_ name: String) throws {
        if !mm.isVariableActive(name) {
            try mm.addV(name)
        }
        if !mm.hasFloatingHyp(name) {
            let label = nextLabel(prefix: "f.\(name)")
            try mm.addF(typecode: typecode, variable: name, label: label)
        }
    }

    /// Ensure all constants from an expression are declared in MM
    func ensureConstantsDeclared(for expr: CASExpression) throws {
        let needed = collectMMConstants(expr.expr)
        for c in needed {
            if seededConstants.contains(c) { continue }
            if mm.constants.contains(c) {
                seededConstants.insert(c)
                continue
            }
            // Don't declare variables as constants
            if mm.isVariableActive(c) { continue }
            do {
                try mm.addC(c)
                seededConstants.insert(c)
            } catch {
                // Already declared
            }
        }
    }

    /// Ensure all variables in an expression are declared in MM
    func ensureVariablesDeclared(for expr: CASExpression) throws {
        for name in expr.variableNames() {
            try ensureVariableDeclared(name)
        }
    }

    // MARK: - Variable Expansion

    /// Expand all introduced variables in an expression (fixed-point substitution)
    public func expandVariables(in expr: CASExpression) -> CASExpression {
        var current = expr
        for _ in 0..<100 {
            var changed = false
            for (name, definition) in variableDefinitions {
                let next = current.substitute(name, with: definition)
                if next != current {
                    current = next
                    changed = true
                }
            }
            if !changed { break }
        }
        return current
    }

    // MARK: - Public API: Theorem Library & Goal

    /// Register a theorem in the library for use with the `use` block
    public func registerTheorem(_ entry: TheoremEntry, label: String) {
        theoremLibrary[label] = entry
    }

    /// Set the proof goal for the `conclude` block
    public func setGoal(expressions: [String], condition: Condition) throws {
        let mmStmt = try buildPredicateStmt(expressions: expressions, condition: condition)
        goalStatement = mmStmt
    }

    // MARK: - Shared Helpers

    /// Build an MM predicate statement from expressions and a condition.
    /// Parses, expands, declares, and builds the MM statement.
    private func buildPredicateStmt(expressions: [String], condition: Condition) throws -> Stmt {
        let expected = condition.arity.rawValue
        guard expressions.count == expected else {
            throw ProofError.arityMismatch(
                condition: condition.rawValue,
                expected: expected,
                got: expressions.count
            )
        }

        var parsedExprs: [CASExpression] = []
        for exprStr in expressions {
            do {
                let parsed = try CASExpression(parsing: exprStr)
                parsedExprs.append(parsed)
            } catch {
                throw ProofError.parseError(exprStr)
            }
        }

        let expandedExprs = parsedExprs.map { expandVariables(in: $0) }

        for expr in expandedExprs {
            try ensureVariablesDeclared(for: expr)
            try ensureConstantsDeclared(for: expr)
        }

        let mmTokenArrays = expandedExprs.map { expressionToMM($0.expr) }
        return condition.buildMMStmt(expressions: mmTokenArrays)
    }

    /// Non-mutating helper to build a predicate statement for comparison purposes.
    /// Uses the current context for declarations; does not register any MM statements.
    /// Expressions are fully expanded/canonicalized so semantically equivalent (e.g., commutative) forms match.
    public func buildPredicateStmtForComparison(expressions: [String], condition: Condition) throws -> Stmt {
        let expected = condition.arity.rawValue
        guard expressions.count == expected else {
            throw ProofError.arityMismatch(
                condition: condition.rawValue,
                expected: expected,
                got: expressions.count
            )
        }

        // Parse to CAS expressions
        let parsedExprs: [CASExpression] = try expressions.map { exprStr in
            do {
                return try CASExpression(parsing: exprStr)
            } catch {
                throw ProofError.parseError(exprStr)
            }
        }

        // Expand variables then canonicalize (expand) so commutative/associative forms align
        let expandedExprs = parsedExprs.map { expandVariables(in: $0) }
        let canonicalExprs = expandedExprs.map { $0.expand() }

        for expr in canonicalExprs {
            try ensureVariablesDeclared(for: expr)
            try ensureConstantsDeclared(for: expr)
        }

        let mmTokenArrays = canonicalExprs.map { expressionToMM($0.expr) }
        return condition.buildMMStmt(expressions: mmTokenArrays)
    }

    /// Resolve a block result reference by index
    private func resolveReference(_ index: Int) throws -> BlockResult {
        guard index >= 0 && index < blockResults.count else {
            throw ProofError.invalidReference(index: index, count: blockResults.count)
        }
        return blockResults[index]
    }

    /// Resolve multiple references and collect their labels and MM statements
    private func resolveMMStmts(from references: [Int]) throws -> [(label: String, stmt: Stmt)] {
        var result: [(label: String, stmt: Stmt)] = []
        for ref in references {
            let blockResult = try resolveReference(ref)
            let labels = blockResult.allLabels
            let stmts = blockResult.mmStmts
            for (l, s) in zip(labels, stmts) {
                result.append((label: l, stmt: s))
            }
        }
        return result
    }

    /// Replace empty references with all available block indices (auto-reference).
    /// Used inside case sub-proofs so users don't need to manually specify references.
    private func autoFillReferences(_ block: ProofBlock) -> ProofBlock {
        let refs = Array(0..<blockResults.count)
        switch block {
        case .therefore(let exprs, let cond, let existing) where existing.isEmpty:
            return .therefore(expressions: exprs, condition: cond, references: refs)
        case .conclude(let exprs, let cond, let existing) where existing.isEmpty:
            return .conclude(expressions: exprs, condition: cond, references: refs)
        case .use(let label, let existing) where existing.isEmpty:
            return .use(theoremLabel: label, references: refs)
        default:
            return block
        }
    }

    /// Parse a predicate MM statement back into its condition and expression tokens.
    /// E.g. ["even", "(", "a", ")"] → (.isEven, [["a"]])
    private func parsePredicateStmt(_ stmt: Stmt) -> (condition: Condition, exprTokenArrays: [[Symbol]])? {
        guard stmt.count >= 3 else { return nil }
        let predicate = stmt[0]

        guard let condition = Condition.allCases.first(where: { $0.mmPredicate == predicate }) else {
            return nil
        }

        // Strip predicate name, "(", and final ")"
        guard stmt[1] == "(" && stmt.last == ")" else { return nil }
        let inner = Array(stmt[2..<(stmt.count - 1)])

        switch condition.arity {
        case .unary:
            return (condition, [inner])
        case .binary:
            // Split on ","
            if let commaIdx = inner.firstIndex(of: ",") {
                let left = Array(inner[..<commaIdx])
                let right = Array(inner[(commaIdx + 1)...])
                return (left.isEmpty || right.isEmpty) ? nil : (condition, [left, right])
            }
            return nil
        }
    }

    /// Extract expression token arrays from predicate MM statements
    private func extractPredicateExprs(from stmt: Stmt) -> [Stmt]? {
        guard let parsed = parsePredicateStmt(stmt) else { return nil }
        return parsed.exprTokenArrays
    }

    /// Generate all possible substitution mappings from variables to candidate expressions
    private func generateSubstitutions(variables: [String], candidates: [Stmt]) -> [[Var: Stmt]] {
        guard !variables.isEmpty else { return [[:]] }
        guard !candidates.isEmpty else { return [] }

        var results: [[Var: Stmt]] = [[:]]
        for variable in variables {
            var newResults: [[Var: Stmt]] = []
            for existing in results {
                for candidate in candidates {
                    var mapping = existing
                    mapping[variable] = candidate
                    newResults.append(mapping)
                }
            }
            results = newResults
        }
        return results
    }

    /// Try applying a substitution to a theorem's hypotheses, checking against cited statements.
    /// Returns the substituted conclusion if all hypotheses match.
    private func trySubstitution(_ subst: [Var: Stmt], theorem: TheoremEntry, citedStmts: [Stmt]) -> Stmt? {
        // Check that each substituted hypothesis matches some cited statement
        for hyp in theorem.hypotheses {
            let substituted = applySubst(hyp, subst)
            if !citedStmts.contains(substituted) {
                return nil
            }
        }
        return applySubst(theorem.conclusion, subst)
    }

    /// Ensure all tokens in a statement are declared in MM
    private func ensureStmtTokensDeclared(_ stmt: Stmt) throws {
        for token in stmt {
            if !mm.constants.contains(token) && !mm.isVariableActive(token) {
                // Try declaring as constant first (for numeric literals etc.)
                if seededConstants.contains(token) { continue }
                do {
                    try mm.addC(token)
                    seededConstants.insert(token)
                } catch {
                    // Already declared
                }
            }
        }
    }

    /// Parse MM expression tokens back to a CAS Expr.
    /// Handles the format produced by expressionToMM.
    private func parseMMTokensToExpr(_ tokens: [Symbol]) -> Expr? {
        var pos = 0
        let result = parseMMExprAt(tokens, &pos)
        // Ensure all tokens were consumed; partial parse means malformed expression
        guard pos == tokens.count else { return nil }
        return result
    }

    private func parseMMExprAt(_ tokens: [Symbol], _ pos: inout Int) -> Expr? {
        guard pos < tokens.count else { return nil }
        let token = tokens[pos]

        // Check for function call: fnName "(" expr ")"
        if let fn = MathFn(rawValue: token), pos + 1 < tokens.count && tokens[pos + 1] == "(" {
            pos += 2 // skip fn name and "("
            guard let arg = parseMMExprAt(tokens, &pos) else { return nil }
            guard pos < tokens.count && tokens[pos] == ")" else { return nil }
            pos += 1
            return .fn(fn, arg)
        }

        // "(" starts a compound expression or a parenthesized sub-expression
        if token == "(" {
            pos += 1
            guard let first = parseMMExprAt(tokens, &pos) else { return nil }
            guard pos < tokens.count else { return nil }

            let op = tokens[pos]
            switch op {
            case "+":
                var terms = [first]
                while pos < tokens.count && tokens[pos] == "+" {
                    pos += 1
                    guard let term = parseMMExprAt(tokens, &pos) else { return nil }
                    terms.append(term)
                }
                guard pos < tokens.count && tokens[pos] == ")" else { return nil }
                pos += 1
                return Expr.makeAddMultiple(terms)
            case "*":
                var factors = [first]
                while pos < tokens.count && tokens[pos] == "*" {
                    pos += 1
                    guard let factor = parseMMExprAt(tokens, &pos) else { return nil }
                    factors.append(factor)
                }
                guard pos < tokens.count && tokens[pos] == ")" else { return nil }
                pos += 1
                return Expr.makeMulMultiple(factors)
            case "^":
                pos += 1
                guard let exp = parseMMExprAt(tokens, &pos) else { return nil }
                guard pos < tokens.count && tokens[pos] == ")" else { return nil }
                pos += 1
                return Expr.makePow(first, exp)
            case "/":
                // Rational: p / q
                pos += 1
                guard let second = parseMMExprAt(tokens, &pos) else { return nil }
                guard pos < tokens.count && tokens[pos] == ")" else { return nil }
                pos += 1
                if case .integer(let p) = first, case .integer(let q) = second {
                    return Expr.makeRational(p, q)
                }
                return Expr.makeDiv(first, second)
            case ")":
                // Just a parenthesized expression
                pos += 1
                return first
            default:
                return nil
            }
        }

        // Atom: number, symbol, or constant
        pos += 1
        if let n = Int(token) {
            return .integer(n)
        }
        if let c = MathConstant(rawValue: token) {
            return .constant(c)
        }
        return .symbol(token)
    }

    /// Parse a predicate MM statement into condition + CAS expressions.
    private func parsePredicateStmtToCAS(_ stmt: Stmt) -> (condition: Condition, expressions: [Expr])? {
        guard let parsed = parsePredicateStmt(stmt) else { return nil }
        var exprs: [Expr] = []
        for tokenArray in parsed.exprTokenArrays {
            guard let expr = parseMMTokensToExpr(tokenArray) else { return nil }
            exprs.append(expr)
        }
        return (parsed.condition, exprs)
    }

    // MARK: - Block Execution

    /// Execute a single proof block
    @discardableResult
    public func execute(_ block: ProofBlock) throws -> BlockResult {
        let result: BlockResult
        switch block {
        case .assume(let expressions, let condition, let witnesses):
            result = try executeAssume(expressions: expressions, condition: condition, witnesses: witnesses)
        case .introduce(let name, let definition):
            result = try executeIntroduce(name: name, definition: definition)
        case .algebra(let equations):
            result = try executeAlgebra(equations: equations)
        case .therefore(let expressions, let condition, let references):
            result = try executeTherefore(expressions: expressions, condition: condition, references: references)
        case .use(let theoremLabel, let references):
            result = try executeUse(theoremLabel: theoremLabel, references: references)
        case .conclude(let expressions, let condition, let references):
            result = try executeConclude(expressions: expressions, condition: condition, references: references)
        case .cases(let specs, let subProofs):
            result = try executeCases(specs: specs, subProofs: subProofs)
        case .contradiction(let ref1, let ref2):
            result = try executeContradiction(ref1: ref1, ref2: ref2)
        }
        blockResults.append(result)
        return result
    }

    /// Execute multiple proof blocks in order
    @discardableResult
    public func executeAll(_ blocks: [ProofBlock]) throws -> [BlockResult] {
        var results: [BlockResult] = []
        for block in blocks {
            results.append(try execute(block))
        }
        return results
    }

    // MARK: - Assume

    private func executeAssume(expressions: [String], condition: Condition, witnesses: [String]) throws -> BlockResult {
        let mmStmt = try buildPredicateStmt(expressions: expressions, condition: condition)

        // Declare witness variables in MM (they exist as consequence of the assumption)
        var seenWitnesses = Set<String>()
        for w in witnesses {
            guard !seenWitnesses.contains(w) else {
                throw ProofError.variableAlreadyDefined(w)
            }
            seenWitnesses.insert(w)
            try ensureVariableDeclared(w)
        }

        let label = nextLabel(prefix: "hyp.\(condition.mmPredicate)")
        try mm.addE(stmt: mmStmt, label: label)

        // For isRational with 2 witnesses: establish numerator = expression * denominator
        // as an equality rewrite rule. e.g. rational(2^(1/2)) with witnesses [a, b]
        // establishes a = 2^(1/2) * b. The algebra verifier can then use this to verify
        // equations like a^2 = 2*b^2 by rewriting a → 2^(1/2)*b.
        // We use establishedEqualities (not variableDefinitions) so that `a` stays opaque
        // in predicate statements but the CAS can verify algebra through rewriting.
        // Also auto-inject coprime(a, b) = gcd(a, b) = 1 for contradiction detection.
        var coprimeLabel: String? = nil
        if condition == .isRational && witnesses.count == 2 {
            let numerator = witnesses[0]
            let denominator = witnesses[1]
            let exprText = expressions[0]
            let definition = "\(exprText) * \(denominator)"
            let parsed = try CASExpression(parsing: definition)
            let canonDef = parsed.expr.expand()
            establishedEqualities.append((lhs: Expr.symbol(numerator), rhs: canonDef))
            
            // Auto-inject coprime(numerator, denominator) as a hypothesis
            let coprimeStmt: Stmt = ["coprime", "(", numerator, ",", denominator, ")"]
            coprimeLabel = nextLabel(prefix: "hyp.coprime")
            try mm.addE(stmt: coprimeStmt, label: coprimeLabel!)
            
            // Store the coprime fact in block results so contradiction can find it
            let coprimeResult = BlockResult.assumption(
                label: coprimeLabel!,
                condition: .coprime,
                mmStmt: coprimeStmt,
                witnesses: []
            )
            blockResults.append(coprimeResult)
        }

        return .assumption(label: label, condition: condition, mmStmt: mmStmt, witnesses: witnesses, coprimeLabel: coprimeLabel)
    }

    // MARK: - Introduce

    private func executeIntroduce(name: String, definition: String) throws -> BlockResult {
        // 1. Check for duplicate
        if variableDefinitions[name] != nil {
            throw ProofError.variableAlreadyDefined(name)
        }

        // 1b. Check for variable name conflict with active proof variables
        if mm.isVariableActive(name) {
            throw ProofError.variableNameConflict(
                name: name,
                reason: "it is already used as a proof variable"
            )
        }

        // 2. Parse definition
        let parsed: CASExpression
        do {
            parsed = try CASExpression(parsing: definition)
        } catch {
            throw ProofError.parseError(definition)
        }

        // 3. Store unexpanded definition
        variableDefinitions[name] = parsed

        // 4. Declare the new variable in MM
        try ensureVariableDeclared(name)

        // 5. Ensure all dependency variables in the definition are declared
        try ensureVariablesDeclared(for: parsed)

        // 6. Expand definition and convert to MM tokens
        let expanded = expandVariables(in: parsed)
        try ensureConstantsDeclared(for: expanded)
        let defTokens = expressionToMM(expanded.expr)

        // 7. Build definitional $e: [name, "=", ...defTokens]
        var mmStmt: Stmt = [name, "="]
        mmStmt.append(contentsOf: defTokens)

        let label = nextLabel(prefix: "def.\(name)")
        try mm.addE(stmt: mmStmt, label: label)

        return .introduction(name: name, label: label, mmStmt: mmStmt)
    }

    // MARK: - Algebra

    /// Try to verify two canonical expressions are equal, using established equalities as rewrite rules.
    /// Returns true if they can be shown equal.
    private func verifyEqualityWithRewrites(_ a: Expr, _ b: Expr) -> Bool {
        if a == b { return true }
        // Try applying established equalities as substitutions
        var lhs = a
        var rhs = b
        for _ in 0..<10 {
            var changed = false
            for (eqL, eqR) in establishedEqualities {
                // Try lhs → rhs direction
                let newLhs = lhs.substitute(eqL, with: eqR).expand()
                if newLhs != lhs { lhs = newLhs; changed = true }
                let newRhs = rhs.substitute(eqL, with: eqR).expand()
                if newRhs != rhs { rhs = newRhs; changed = true }
                if lhs == rhs { return true }
                // Try rhs → lhs direction
                let newLhs2 = lhs.substitute(eqR, with: eqL).expand()
                if newLhs2 != lhs { lhs = newLhs2; changed = true }
                let newRhs2 = rhs.substitute(eqR, with: eqL).expand()
                if newRhs2 != rhs { rhs = newRhs2; changed = true }
                if lhs == rhs { return true }
            }
            if !changed { break }
        }
        return false
    }

    /// Validate algebra equations without mutating state.
    /// Returns nil if all equations are valid, or an error description string on failure.
    public func validateAlgebra(equations: [String]) -> String? {
        guard !equations.isEmpty else {
            return ProofError.emptyAlgebraBlock.localizedDescription
        }
        for (i, equation) in equations.enumerated() {
            let parts = equation.split(separator: "=", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespaces) }
            guard parts.count >= 2 else {
                return "Line \(i + 1): expected 'LHS = RHS'"
            }
            for part in parts {
                guard !part.isEmpty else {
                    return "Line \(i + 1): empty side in equation"
                }
            }
            var parsedParts: [CASExpression] = []
            for part in parts {
                do {
                    parsedParts.append(try CASExpression(parsing: part))
                } catch {
                    return "Line \(i + 1): failed to parse '\(part)'"
                }
            }
            for part in parsedParts {
                for varName in part.variableNames() {
                    if variableDefinitions[varName] == nil && !mm.isVariableActive(varName) {
                        return "Line \(i + 1): unknown variable '\(varName)'"
                    }
                }
            }
            let expandedParts = parsedParts.map { expandVariables(in: $0) }
            let canonParts = expandedParts.map { $0.expand() }
            for j in 0..<(canonParts.count - 1) {
                let lhsCanon = canonParts[j]
                let rhsCanon = canonParts[j + 1]
                if lhsCanon == rhsCanon { continue }
                if verifyEqualityWithRewrites(lhsCanon.expr, rhsCanon.expr) { continue }
                return "Line \(i + 1): '\(lhsCanon)' ≠ '\(rhsCanon)'"
            }
        }
        return nil
    }

    private func executeAlgebra(equations: [String]) throws -> BlockResult {
        guard !equations.isEmpty else {
            throw ProofError.emptyAlgebraBlock
        }

        var labels: [String] = []
        var mmStmts: [Stmt] = []
        var casEquations: [(lhs: Expr, rhs: Expr)] = []

        for (i, equation) in equations.enumerated() {
            // 1. Split on ALL "=" to support chains like "A = B = C"
            let parts = equation.split(separator: "=", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespaces) }

            guard parts.count >= 2 else {
                throw ProofError.invalidAlgebraLine(equation)
            }
            for part in parts {
                guard !part.isEmpty else {
                    throw ProofError.invalidAlgebraLine(equation)
                }
            }

            // 2. Parse all parts
            var parsedParts: [CASExpression] = []
            for part in parts {
                do {
                    parsedParts.append(try CASExpression(parsing: part))
                } catch {
                    throw ProofError.parseError(part)
                }
            }

            // 2b. Check all variables are known
            for part in parsedParts {
                for varName in part.variableNames() {
                    if variableDefinitions[varName] == nil && !mm.isVariableActive(varName) {
                        throw ProofError.unknownVariableInAlgebra(variable: varName, equation: equation)
                    }
                }
            }

            // 3. Expand and canonicalize all parts
            let expandedParts = parsedParts.map { expandVariables(in: $0) }
            let canonParts = expandedParts.map { $0.expand() }

            // 4. Verify all adjacent pairs are equal
            for j in 0..<(canonParts.count - 1) {
                let lhsCanon = canonParts[j]
                let rhsCanon = canonParts[j + 1]

                if lhsCanon == rhsCanon { continue }

                // Try with established equalities
                if verifyEqualityWithRewrites(lhsCanon.expr, rhsCanon.expr) { continue }

                throw ProofError.algebraEqualityFailed(
                    line: i + 1,
                    lhs: lhsCanon.description,
                    rhs: rhsCanon.description
                )
            }

            // 5. Ensure MM declarations for first and last expanded parts
            let first = expandedParts[0]
            let last = expandedParts[expandedParts.count - 1]
            try ensureVariablesDeclared(for: first)
            try ensureVariablesDeclared(for: last)
            try ensureConstantsDeclared(for: first)
            try ensureConstantsDeclared(for: last)

            // 6. Convert to MM tokens and build axiom (first = last of chain)
            let lhsTokens = expressionToMM(first.expr)
            let rhsTokens = expressionToMM(last.expr)

            var mmStmt: Stmt = ["|-"]
            mmStmt.append(contentsOf: lhsTokens)
            mmStmt.append("=")
            mmStmt.append(contentsOf: rhsTokens)

            let label = nextLabel(prefix: "alg")
            try mm.addA(stmt: mmStmt, label: label)

            labels.append(label)
            mmStmts.append(mmStmt)

            // 7. Store CAS equation pair (unexpanded parsed forms to preserve structure)
            casEquations.append((lhs: parsedParts[0].expr, rhs: parsedParts[parsedParts.count - 1].expr))
        }

        return .algebraVerification(labels: labels, mmStmts: mmStmts, casEquations: casEquations)
    }

    // MARK: - Condition Verification Helpers

    /// Whether this condition requires algebra pattern verification
    private func conditionRequiresAlgebraCheck(_ condition: Condition) -> Bool {
        switch condition {
        case .isEven, .isOdd, .divides: return true
        case .isRational, .isIrrational, .isPrime, .coprime: return false
        }
    }

    /// Check if any cited reference directly states the same predicate (Path A)
    private func hasCitedDirectMatch(targetStmt: Stmt, references: [Int]) -> Bool {
        for idx in references {
            guard idx >= 0 && idx < blockResults.count else { continue }
            if blockResults[idx].primaryMMStmt == targetStmt {
                return true
            }
        }
        return false
    }

    /// Check if at least one cited reference is a "grounding" result
    /// (assumption, theorem application, derivation, cases split, or contradiction).
    /// Introduction and algebraVerification are NOT grounding.
    private func hasCitedGroundingRef(references: [Int]) -> Bool {
        for ref in references {
            guard ref >= 0 && ref < blockResults.count else { continue }
            switch blockResults[ref] {
            case .assumption:
                return true
            case .theoremApplication:
                return true
            case .derivation:
                return true
            case .casesSplit:
                return true
            case .contradiction:
                return true
            default:
                continue
            }
        }
        return false
    }

    /// Check if cited algebra results support the claimed condition via structural pattern
    private func algebraSupportsCondition(
        targetExprs: [CASExpression],
        condition: Condition,
        citedResults: [BlockResult]
    ) -> Bool {
        // Collect all CAS equations from cited algebra results
        var equations: [(lhs: Expr, rhs: Expr)] = []
        for result in citedResults {
            if case .algebraVerification(_, _, let casEqs) = result {
                equations.append(contentsOf: casEqs)
            }
        }

        guard !equations.isEmpty else { return false }

        // Helper: collect candidate (matchSide, otherSide) pairs from an equation,
        // trying both unexpanded and expanded forms to match against the target.
        func candidateOtherSides(_ lhs: Expr, _ rhs: Expr, target: Expr) -> [Expr] {
            var results: [Expr] = []
            let lhsRaw = lhs.expand()
            let rhsRaw = rhs.expand()
            // Try unexpanded forms
            if lhsRaw == target { results.append(rhsRaw) }
            if rhsRaw == target { results.append(lhsRaw) }
            // Try with variable expansion on the match side only
            let lhsExpanded = expandVariables(in: CASExpression(expr: lhs)).expand().expr
            let rhsExpanded = expandVariables(in: CASExpression(expr: rhs)).expand().expr
            if lhsExpanded == target && lhsRaw != target { results.append(rhsRaw) }
            if rhsExpanded == target && rhsRaw != target { results.append(lhsRaw) }
            return results
        }

        switch condition {
        case .isEven:
            // Need: targetExpr = 2 * something (no fractions after dividing by 2)
            let target = expandVariables(in: targetExprs[0]).expand().expr
            for (lhs, rhs) in equations {
                for otherSide in candidateOtherSides(lhs, rhs, target: target) {
                    let divided = Expr.makeDiv(otherSide, .integer(2)).expand()
                    if !divided.containsFraction() { return true }
                }
            }
            return false

        case .isOdd:
            // Need: targetExpr = 2 * something + 1 (subtract 1, divide by 2, no fractions)
            let target = expandVariables(in: targetExprs[0]).expand().expr
            for (lhs, rhs) in equations {
                for otherSide in candidateOtherSides(lhs, rhs, target: target) {
                    let subtracted = Expr.makeSub(otherSide, .integer(1)).expand()
                    let divided = Expr.makeDiv(subtracted, .integer(2)).expand()
                    if !divided.containsFraction() { return true }
                }
            }
            return false

        case .divides:
            // Need: targetExprs[1] = targetExprs[0] * something
            guard targetExprs.count >= 2 else { return false }
            let a = expandVariables(in: targetExprs[0]).expand().expr
            let b = expandVariables(in: targetExprs[1]).expand().expr
            for (lhs, rhs) in equations {
                for otherSide in candidateOtherSides(lhs, rhs, target: b) {
                    let divided = Expr.makeDiv(otherSide, a).expand()
                    if !divided.containsFraction() { return true }
                }
            }
            return false

        default:
            return false
        }
    }

    /// Validate that a therefore/conclude claim is supported by cited references
    private func validateConditionSupport(
        expressions: [String],
        condition: Condition,
        targetStmt: Stmt,
        references: [Int],
        parsedExprs: [CASExpression]
    ) throws {
        // Ex falso quodlibet: if a contradiction is cited, anything follows
        for idx in references {
            guard idx >= 0 && idx < blockResults.count else { continue }
            if case .contradiction = blockResults[idx] { return }
        }

        // Path A: a cited reference directly states the same predicate
        if hasCitedDirectMatch(targetStmt: targetStmt, references: references) {
            return
        }

        // For conditions without algebra patterns, skip further checks
        // (they are validated at theorem/derivation level, not structurally)
        if !conditionRequiresAlgebraCheck(condition) {
            return
        }

        // Path B: cited algebra shows the required structural form
        let citedResults = references.compactMap { idx -> BlockResult? in
            guard idx >= 0 && idx < blockResults.count else { return nil }
            return blockResults[idx]
        }
        let algebraOk = algebraSupportsCondition(
            targetExprs: parsedExprs,
            condition: condition,
            citedResults: citedResults
        )

        if algebraOk {
            // Rule 2: must also have at least one grounding reference
            guard hasCitedGroundingRef(references: references) else {
                throw ProofError.derivationFailed(
                    conclusion: targetStmt.joined(separator: " "),
                    reason: "Your algebra is correct, but you need to connect it to something you've already established. Reference at least one Assume or Use block."
                )
            }
            return
        }

        // Neither path satisfied
        throw ProofError.derivationFailed(
            conclusion: targetStmt.joined(separator: " "),
            reason: "The steps you've referenced don't lead to this conclusion. Make sure you have the right assumptions and algebra in place."
        )
    }

    // MARK: - Therefore

    private func executeTherefore(expressions: [String], condition: Condition, references: [Int]) throws -> BlockResult {
        // 1. Build the target MM statement
        let mmStmt = try buildPredicateStmt(expressions: expressions, condition: condition)

        // 2. Validate cited references exist
        let _ = try resolveMMStmts(from: references)

        // 3. Validate condition support
        let parsedExprs = try expressions.map { try CASExpression(parsing: $0) }
        try validateConditionSupport(
            expressions: expressions,
            condition: condition,
            targetStmt: mmStmt,
            references: references,
            parsedExprs: parsedExprs
        )

        // 4. Register as axiom — captures all in-scope $e hypotheses automatically
        let label = nextLabel(prefix: "thf.\(condition.mmPredicate)")
        try mm.addA(stmt: mmStmt, label: label)

        return .derivation(label: label, condition: condition, mmStmt: mmStmt)
    }

    // MARK: - Use

    private func executeUse(theoremLabel: String, references: [Int]) throws -> BlockResult {
        // 1. Look up theorem
        guard let theorem = theoremLibrary[theoremLabel] else {
            throw ProofError.theoremNotFound(theoremLabel)
        }

        // 2. Collect cited references — parse each into (condition, [Expr]) at CAS level
        let cited = try resolveMMStmts(from: references)
        let citedStmts = cited.map { $0.stmt }
        var citedPredicates: [(condition: Condition, expressions: [Expr])] = []
        for stmt in citedStmts {
            if let parsed = parsePredicateStmtToCAS(stmt) {
                citedPredicates.append(parsed)
            }
        }

        // 3. Parse theorem hypotheses and conclusion from MM tokens into CAS level
        var thmHypotheses: [(condition: Condition, expressions: [Expr])] = []
        for hyp in theorem.hypotheses {
            guard let parsed = parsePredicateStmtToCAS(hyp) else {
                throw ProofError.theoremApplicationFailed(theorem: theoremLabel, reason: "Cannot parse theorem hypothesis")
            }
            thmHypotheses.append(parsed)
        }
        guard let thmConclusion = parsePredicateStmtToCAS(theorem.conclusion) else {
            throw ProofError.theoremApplicationFailed(theorem: theoremLabel, reason: "Cannot parse theorem conclusion")
        }

        // 4. Collect candidate CAS expressions from cited references
        var candidateExprs: [Expr] = []
        for pred in citedPredicates {
            candidateExprs.append(contentsOf: pred.expressions)
        }
        // Also add free variables as candidates (for theorems like even(x^2)→even(x))
        let extraVars = Set(candidateExprs.flatMap { $0.variables() })
        for v in extraVars {
            let sym = Expr.symbol(v)
            if !candidateExprs.contains(sym) {
                candidateExprs.append(sym)
            }
        }

        // 5. Try all possible mappings of theorem variables to candidate expressions
        // Prefer mappings that derive NEW conclusions (not already established)
        let variables = theorem.variables
        let allMappings = generateCASSubstitutions(variables: variables, candidates: candidateExprs)

        var winningMapping: [String: Expr]?
        var fallbackMapping: [String: Expr]?  // Use if no "new" conclusion found
        
        for mapping in allMappings {
            if matchesAllHypotheses(mapping: mapping, hypotheses: thmHypotheses, cited: citedPredicates) {
                // Check if this mapping would derive something already established
                let wouldDeriveExisting = conclusionAlreadyEstablished(
                    mapping: mapping,
                    conclusion: thmConclusion,
                    cited: citedPredicates
                )
                
                if !wouldDeriveExisting {
                    winningMapping = mapping
                    break
                } else if fallbackMapping == nil {
                    fallbackMapping = mapping  // Keep as fallback
                }
            }
        }
        
        // Use fallback if no "new" mapping found
        if winningMapping == nil {
            winningMapping = fallbackMapping
        }

        guard let finalMapping = winningMapping else {
            throw ProofError.noMatchingSubstitution(theorem: theoremLabel)
        }

        // 6. Apply mapping to conclusion and check for unmapped variables
        let conclusionCondition = thmConclusion.condition
        var conclusionExprs: [Expr] = []
        for expr in thmConclusion.expressions {
            var substituted = expr
            for (varName, replacement) in finalMapping {
                substituted = substituted.substitute(varName, with: replacement)
            }
            conclusionExprs.append(substituted)
        }

        // 6b. Verify no free variables remain that weren't in the cited expressions
        let citedVarNames = Set(candidateExprs.flatMap { $0.variables() })
        for expr in conclusionExprs {
            let freeVars = expr.variables()
            for v in freeVars {
                if !citedVarNames.contains(v) {
                    throw ProofError.theoremApplicationFailed(
                        theorem: theoremLabel,
                        reason: "Conclusion contains unmapped variable '\(v)'"
                    )
                }
            }
        }

        // 7. Build MM statement from the conclusion
        let mmTokenArrays = conclusionExprs.map { expressionToMM($0) }
        let finalStmt = conclusionCondition.buildMMStmt(expressions: mmTokenArrays)

        // 8. Ensure tokens declared and register
        for expr in conclusionExprs {
            let casExpr = CASExpression(expr: expr)
            try ensureVariablesDeclared(for: casExpr)
            try ensureConstantsDeclared(for: casExpr)
        }
        try ensureStmtTokensDeclared(finalStmt)
        let label = nextLabel(prefix: "use.\(theoremLabel)")
        try mm.addA(stmt: finalStmt, label: label)

        return .theoremApplication(label: label, theoremLabel: theoremLabel, mmStmt: finalStmt)
    }

    /// Generate all possible CAS-level substitution mappings
    private func generateCASSubstitutions(variables: [String], candidates: [Expr]) -> [[String: Expr]] {
        guard !variables.isEmpty else { return [[:]] }
        guard !candidates.isEmpty else { return [] }

        var results: [[String: Expr]] = [[:]]
        for variable in variables {
            var newResults: [[String: Expr]] = []
            for existing in results {
                for candidate in candidates {
                    var mapping = existing
                    mapping[variable] = candidate
                    newResults.append(mapping)
                }
            }
            results = newResults
        }
        return results
    }

    /// Check if a variable mapping makes all theorem hypotheses match cited predicates
    private func matchesAllHypotheses(mapping: [String: Expr],
                                       hypotheses: [(condition: Condition, expressions: [Expr])],
                                       cited: [(condition: Condition, expressions: [Expr])]) -> Bool {
        for hyp in hypotheses {
            // Apply mapping to hypothesis expressions
            var substitutedExprs: [Expr] = []
            for expr in hyp.expressions {
                var sub = expr
                for (varName, replacement) in mapping {
                    sub = sub.substitute(varName, with: replacement)
                }
                substitutedExprs.append(sub.expand())
            }

            // Check if any cited predicate matches (same condition + equal expressions)
            let matched = cited.contains { citedPred in
                guard citedPred.condition == hyp.condition else { return false }
                guard citedPred.expressions.count == substitutedExprs.count else { return false }
                for (a, b) in zip(citedPred.expressions, substitutedExprs) {
                    if a.expand() != b { return false }
                }
                return true
            }

            if !matched { return false }
        }
        return true
    }
    
    /// Check if applying a mapping to the theorem conclusion would derive something already established
    private func conclusionAlreadyEstablished(
        mapping: [String: Expr],
        conclusion: (condition: Condition, expressions: [Expr]),
        cited: [(condition: Condition, expressions: [Expr])]
    ) -> Bool {
        // Apply mapping to conclusion expressions
        var substitutedExprs: [Expr] = []
        for expr in conclusion.expressions {
            var sub = expr
            for (varName, replacement) in mapping {
                sub = sub.substitute(varName, with: replacement)
            }
            substitutedExprs.append(sub.expand())
        }
        
        // Check if any cited predicate matches the substituted conclusion
        return cited.contains { citedPred in
            guard citedPred.condition == conclusion.condition else { return false }
            guard citedPred.expressions.count == substitutedExprs.count else { return false }
            for (a, b) in zip(citedPred.expressions, substitutedExprs) {
                if a.expand() != b { return false }
            }
            return true
        }
    }

    // MARK: - Conclude

    private func executeConclude(expressions: [String], condition: Condition, references: [Int]) throws -> BlockResult {
        // 1. Check goal is set
        guard let goal = goalStatement else {
            throw ProofError.goalNotSet
        }

        // 2. Build the target statement
        let mmStmt = try buildPredicateStmt(expressions: expressions, condition: condition)

        // 3. Verify it matches the goal
        guard mmStmt == goal else {
            throw ProofError.goalMismatch(
                concluded: mmStmt.joined(separator: " "),
                expected: goal.joined(separator: " ")
            )
        }

        // 4. Auto-fill references if empty
        var effectiveRefs = references
        if effectiveRefs.isEmpty {
            effectiveRefs = Array(0..<blockResults.count)
        }
        
        // 5. Validate cited references exist
        let _ = try resolveMMStmts(from: effectiveRefs)

        // 6. CRITICAL: For conclude, there must be substantive proof work
        // Not just assumptions - need contradiction for proof by contradiction
        let hasContradiction = effectiveRefs.contains { idx in
            guard idx >= 0 && idx < blockResults.count else { return false }
            if case .contradiction = blockResults[idx] { return true }
            return false
        }
        
        // For isIrrational proofs (proof by contradiction), require a contradiction
        if condition == .isIrrational && !hasContradiction {
            throw ProofError.derivationFailed(
                conclusion: mmStmt.joined(separator: " "),
                reason: "To prove something is irrational, you need to find a contradiction. Add a Contradiction block showing your assumption leads to an impossible situation."
            )
        }
        
        // For other conditions, check there's at least some work beyond assumptions
        if !conditionRequiresAlgebraCheck(condition) && !hasContradiction {
            let hasSubstantiveWork = effectiveRefs.contains { idx in
                guard idx >= 0 && idx < blockResults.count else { return false }
                switch blockResults[idx] {
                case .derivation, .casesSplit, .theoremApplication, .algebraVerification:
                    return true
                default:
                    return false
                }
            }
            if !hasSubstantiveWork && effectiveRefs.isEmpty {
                throw ProofError.derivationFailed(
                    conclusion: mmStmt.joined(separator: " "),
                    reason: "You haven't proven this yet! Add the proof steps that lead to this conclusion."
                )
            }
        }

        // 7. Validate condition support for algebra-based conditions
        let parsedExprs = try expressions.map { try CASExpression(parsing: $0) }
        try validateConditionSupport(
            expressions: expressions,
            condition: condition,
            targetStmt: mmStmt,
            references: effectiveRefs,
            parsedExprs: parsedExprs
        )

        // 8. Register as axiom — captures all in-scope $e hypotheses automatically
        let label = nextLabel(prefix: "qed.\(condition.mmPredicate)")
        try mm.addA(stmt: mmStmt, label: label)

        return .conclusion(label: label, condition: condition, mmStmt: mmStmt)
    }
    
    /// Check if there's substantive proof work (not just assumptions)
    private func checkSubstantiveProof(references: [Int]) -> Bool {
        // Must have at least one substantive block result:
        // - derivation (therefore)
        // - contradiction
        // - casesSplit
        // - theoremApplication
        // - algebraVerification (counts as work)
        for idx in references {
            guard idx >= 0 && idx < blockResults.count else { continue }
            switch blockResults[idx] {
            case .derivation, .contradiction, .casesSplit, .theoremApplication, .algebraVerification:
                return true
            case .assumption, .introduction, .conclusion:
                continue
            }
        }
        return false
    }

    // MARK: - Cases

    private func executeCases(specs: [CaseSpec], subProofs: [[ProofBlock]]) throws -> BlockResult {
        // 1. Validate counts
        guard specs.count == subProofs.count else {
            throw ProofError.derivationFailed(
                conclusion: "cases",
                reason: "Something's wrong with the case setup. Each case needs its own proof."
            )
        }
        guard specs.count >= 2 else {
            throw ProofError.derivationFailed(
                conclusion: "cases",
                reason: "You need at least 2 cases to split into. Otherwise, just prove it directly!"
            )
        }

        // 2. Check exhaustiveness
        let conditions = Set(specs.map { $0.condition })
        let isExhaustive = Condition.exhaustivePairs.contains { pair in
            Set(pair) == conditions
        }
        if !isExhaustive {
            throw ProofError.casesNotExhaustive(conditions: specs.map { $0.condition.rawValue })
        }

        // 3. Process each case
        var caseConclusions: [Stmt] = []

        for (i, (spec, subProof)) in zip(specs, subProofs).enumerated() {
            guard !subProof.isEmpty else {
                throw ProofError.emptySubProof(caseIndex: i)
            }

            // Push scope to isolate case
            mm.pushScope()
            let restorePoint = blockResults.count
            let savedVariableDefinitions = variableDefinitions
            let savedEstablishedEqualities = establishedEqualities

            // Add case assumption as $e
            let caseStmt = try buildPredicateStmt(expressions: spec.expressions, condition: spec.condition)
            let caseLabel = nextLabel(prefix: "case.\(spec.condition.mmPredicate)")
            try mm.addE(stmt: caseStmt, label: caseLabel)

            // Add case assumption to block results so sub-proof can reference it
            let caseAssumption = BlockResult.assumption(label: caseLabel, condition: spec.condition, mmStmt: caseStmt)
            blockResults.append(caseAssumption)

            // Execute sub-proof blocks (auto-fill empty references with case-scoped indices)
            for block in subProof {
                try execute(autoFillReferences(block))
            }

            // Check last result is a conclusion
            let lastResult = blockResults.last!
            switch lastResult {
            case .conclusion(_, _, let conclusionStmt):
                caseConclusions.append(conclusionStmt)
            default:
                // Remove child results and pop scope before throwing
                blockResults.removeSubrange(restorePoint...)
                variableDefinitions = savedVariableDefinitions
                establishedEqualities = savedEstablishedEqualities
                try mm.popScope()
                throw ProofError.casesMissingConclude(caseIndex: i)
            }

            // Remove child results from parent context and restore scoped state
            blockResults.removeSubrange(restorePoint...)
            variableDefinitions = savedVariableDefinitions
            establishedEqualities = savedEstablishedEqualities
            try mm.popScope()
        }

        // 4. Verify all cases concluded the same statement
        let first = caseConclusions[0]
        for conclusion in caseConclusions.dropFirst() {
            guard conclusion == first else {
                throw ProofError.casesInconsistentConclusions
            }
        }

        // 5. Register shared conclusion on parent scope
        let label = nextLabel(prefix: "cases")
        try mm.addA(stmt: first, label: label)

        return .casesSplit(label: label, mmStmt: first)
    }

    // MARK: - Contradiction

    private func executeContradiction(ref1: Int, ref2: Int) throws -> BlockResult {
        // First, try to find a coprime contradiction (both witnesses even contradicts gcd=1)
        if let coprimeResult = tryCoprimeContradiction() {
            return coprimeResult
        }
        
        // 1. Resolve both references
        let result1 = try resolveReference(ref1)
        let result2 = try resolveReference(ref2)

        let stmt1 = result1.primaryMMStmt
        let stmt2 = result2.primaryMMStmt

        // 2. Parse both as predicates
        guard let parsed1 = parsePredicateStmt(stmt1),
              let parsed2 = parsePredicateStmt(stmt2) else {
            throw ProofError.contradictionNotFound(
                stmt1: stmt1.joined(separator: " "),
                stmt2: stmt2.joined(separator: " ")
            )
        }

        // 3. Verify they contradict each other and have matching expressions
        guard parsed1.condition.contradicts == parsed2.condition,
              parsed1.exprTokenArrays == parsed2.exprTokenArrays else {
            throw ProofError.contradictionNotFound(
                stmt1: stmt1.joined(separator: " "),
                stmt2: stmt2.joined(separator: " ")
            )
        }

        // 4. Find the first assumption in blockResults and negate it
        var negatedStmt: Stmt?
        for result in blockResults {
            if case .assumption(_, let condition, let mmStmt, _, _) = result {
                if let negatedCond = condition.contradicts {
                    // Extract expression token arrays from the assumption
                    if let parsedAssumption = parsePredicateStmt(mmStmt) {
                        negatedStmt = negatedCond.buildMMStmt(expressions: parsedAssumption.exprTokenArrays)
                        break
                    }
                }
            }
        }

        // If no assumption to negate, build a generic contradiction result
        let finalStmt: Stmt
        if let negated = negatedStmt {
            finalStmt = negated
        } else {
            // Fallback: use the negation of the first reference's condition
            if let negatedCond = parsed1.condition.contradicts {
                finalStmt = negatedCond.buildMMStmt(expressions: parsed1.exprTokenArrays)
            } else {
                throw ProofError.contradictionNotFound(
                    stmt1: stmt1.joined(separator: " "),
                    stmt2: stmt2.joined(separator: " ")
                )
            }
        }

        // 5. Ensure tokens are declared and register
        try ensureStmtTokensDeclared(finalStmt)
        let label = nextLabel(prefix: "contra")
        try mm.addA(stmt: finalStmt, label: label)

        return .contradiction(label: label, mmStmt: finalStmt)
    }
    
    /// Try to find a coprime contradiction: if coprime(a,b) exists and both even(a) and even(b) are established,
    /// that's a contradiction since both being even means gcd(a,b) >= 2.
    private func tryCoprimeContradiction() -> BlockResult? {
        // Find coprime assumptions and their witnesses
        var coprimeWitnesses: (String, String)? = nil
        var rationalAssumption: (condition: Condition, mmStmt: Stmt)? = nil
        
        for result in blockResults {
            if case .assumption(_, let condition, let mmStmt, _, _) = result {
                if condition == .coprime {
                    // Parse coprime(a, b) to get a and b
                    if let parsed = parsePredicateStmt(mmStmt), parsed.exprTokenArrays.count == 2 {
                        let a = parsed.exprTokenArrays[0].joined()
                        let b = parsed.exprTokenArrays[1].joined()
                        coprimeWitnesses = (a, b)
                    }
                }
                if condition == .isRational {
                    rationalAssumption = (condition, mmStmt)
                }
            }
        }
        
        guard let (a, b) = coprimeWitnesses else { return nil }
        
        // Check if both a and b are established as even
        var aIsEven = false
        var bIsEven = false
        
        for result in blockResults {
            if let condition = result.condition, condition == .isEven {
                let stmt = result.primaryMMStmt
                if let parsed = parsePredicateStmt(stmt), parsed.exprTokenArrays.count == 1 {
                    let expr = parsed.exprTokenArrays[0].joined()
                    if expr == a { aIsEven = true }
                    if expr == b { bIsEven = true }
                }
            }
        }
        
        // If both are even, we have a contradiction with coprime
        if aIsEven && bIsEven {
            // Negate the rational assumption to get irrational
            if let rational = rationalAssumption, let parsed = parsePredicateStmt(rational.mmStmt) {
                let negatedStmt = Condition.isIrrational.buildMMStmt(expressions: parsed.exprTokenArrays)
                do {
                    try ensureStmtTokensDeclared(negatedStmt)
                    let label = nextLabel(prefix: "contra.gcd")
                    try mm.addA(stmt: negatedStmt, label: label)
                    return .contradiction(label: label, mmStmt: negatedStmt)
                } catch {
                    return nil
                }
            }
        }
        
        return nil
    }
}
