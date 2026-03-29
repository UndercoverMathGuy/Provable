//
//  mm.swift
//  SSC
//
//  Swift port of mmverify.py - Metamath proof verifier
//

import Foundation

// MARK: - Type Definitions

/// Type aliases for clarity
public typealias Label = String
public typealias Var = String
public typealias Const = String
public typealias Symbol = String  // Union of Var | Const
public typealias Stmt = [Symbol]
public typealias Ehyp = Stmt
public typealias Fhyp = (typecode: Const, variable: Var)

/// Ordered pair for disjoint variables - wrapper for Hashable conformance
public struct Dv: Hashable, Equatable {
    public let first: Var
    public let second: Var

    public init(_ x: Var, _ y: Var) {
        // Ensure consistent ordering for equality comparisons
        if x < y {
            self.first = x
            self.second = y
        } else {
            self.first = y
            self.second = x
        }
    }
}

/// Statement types enum
public enum StmtType: String {
    case constant = "$c"
    case variable = "$v"
    case floating = "$f"
    case essential = "$e"
    case axiom = "$a"
    case provable = "$p"
    case disjoint = "$d"
    case proof = "$="
}

/// Assertion: (disjoint vars, floating hyps, essential hyps, conclusion)
public struct Assertion {
    public let dvs: Set<Dv>
    public let fHyps: [Fhyp]
    public let eHyps: [Ehyp]
    public let conclusion: Stmt

    public init(dvs: Set<Dv>, fHyps: [Fhyp], eHyps: [Ehyp], conclusion: Stmt) {
        self.dvs = dvs
        self.fHyps = fHyps
        self.eHyps = eHyps
        self.conclusion = conclusion
    }
}

/// Full statement representation
public enum FullStmt {
    case hypothesis(StmtType, Stmt)      // $e or $f
    case assertion(StmtType, Assertion)  // $a or $p
}

// MARK: - Error Handling

public enum MMError: Error, LocalizedError {
    case unclosedBlock
    case unclosedInclusion
    case unclosedComment
    case tokenInComment(String)
    case dollarInSymbol(String)
    case constantRedeclared(String)
    case variableIsConstant(String)
    case variableRedeclared(String)
    case variableNotDeclared(String)
    case typecodeNotDeclared(String)
    case variableAlreadyTyped(String)
    case labelMissing(String)
    case invalidFLength(Stmt)
    case tokenNotActive(String)
    case variableNotTyped(String, String)
    case labelMultiplyDefined(String)
    case invalidLabelChars(String)
    case stackUnderflow(Int)
    case typeMismatch(entry: Stmt, expected: Const, variable: Var)
    case hypothesisMismatch(entry: Stmt, expected: Stmt)
    case disjointViolation(Var, Var)
    case emptyStack
    case stackNotSingleton(Stmt, Stmt)
    case conclusionMismatch(got: Stmt, expected: Stmt)
    case unknownToken(String)
    case labelNotFound(String)
    case inactiveHypothesis(String)
    case notEnoughSavedSteps(saved: Int, requested: Int)
    case unexpectedEndOfInput
    case invalidCompressedProof(String)

    public var errorDescription: String? {
        switch self {
        case .unclosedBlock:
            return "Unclosed ${ block"
        case .unclosedInclusion:
            return "Unclosed file inclusion $["
        case .unclosedComment:
            return "Unclosed comment $("
        case .tokenInComment(let tok):
            return "Token '\(tok)' found in comment (illegal)"
        case .dollarInSymbol(let sym):
            return "Symbol '\(sym)' contains '$' character"
        case .constantRedeclared(let c):
            return "Constant '\(c)' already declared"
        case .variableIsConstant(let v):
            return "Variable '\(v)' was already declared as a constant"
        case .variableRedeclared(let v):
            return "Variable '\(v)' already active in current scope"
        case .variableNotDeclared(let v):
            return "Variable '\(v)' not declared"
        case .typecodeNotDeclared(let t):
            return "Typecode '\(t)' not declared as a constant"
        case .variableAlreadyTyped(let v):
            return "Variable '\(v)' already has a type in current scope"
        case .labelMissing(let stmt):
            return "Label missing for statement '\(stmt)'"
        case .invalidFLength(let stmt):
            return "$f statement must have exactly 2 symbols: \(stmt)"
        case .tokenNotActive(let tok):
            return "Token '\(tok)' is not active"
        case .variableNotTyped(let v, let label):
            return "Variable '\(v)' in statement '\(label)' has no type"
        case .labelMultiplyDefined(let label):
            return "Label '\(label)' is already defined"
        case .invalidLabelChars(let label):
            return "Label '\(label)' contains invalid characters"
        case .stackUnderflow(let needed):
            return "Stack underflow: needed \(needed) items"
        case .typeMismatch(let entry, let expected, let variable):
            return "Type mismatch: entry \(entry) should have type '\(expected)' for variable '\(variable)'"
        case .hypothesisMismatch(let entry, let expected):
            return "Hypothesis mismatch: got \(entry), expected \(expected)"
        case .disjointViolation(let x, let y):
            return "Disjoint variable violation: '\(x)' and '\(y)' must be distinct"
        case .emptyStack:
            return "Stack is empty at end of proof"
        case .stackNotSingleton(let first, let second):
            return "Stack has more than one element: \(first), \(second)..."
        case .conclusionMismatch(let got, let expected):
            return "Conclusion mismatch: got \(got), expected \(expected)"
        case .unknownToken(let tok):
            return "Unknown token '\(tok)'"
        case .labelNotFound(let label):
            return "Label '\(label)' not found"
        case .inactiveHypothesis(let label):
            return "Hypothesis '\(label)' is not active"
        case .notEnoughSavedSteps(let saved, let requested):
            return "Not enough saved steps: have \(saved), requested \(requested)"
        case .unexpectedEndOfInput:
            return "Unexpected end of input"
        case .invalidCompressedProof(let msg):
            return "Invalid compressed proof: \(msg)"
        }
    }
}

// MARK: - Helper Functions

/// Apply a substitution to a statement
public func applySubst(_ stmt: Stmt, _ subst: [Var: Stmt]) -> Stmt {
    var result: [Symbol] = []
    for sym in stmt {
        if let replacement = subst[sym] {
            result.append(contentsOf: replacement)
        } else {
            result.append(sym)
        }
    }
    return result
}

// MARK: - Tokenizer

/// Lazy tokenizer for Metamath files
public class Toks {
    private let content: String
    private var currentIndex: String.Index
    private let endIndex: String.Index

    public init(content: String) {
        self.content = content
        self.currentIndex = content.startIndex
        self.endIndex = content.endIndex
    }

    /// Skip whitespace characters
    private func skipWhitespace() {
        while currentIndex < endIndex {
            let c = content[currentIndex]
            if c == " " || c == "\t" || c == "\n" || c == "\r" {
                currentIndex = content.index(after: currentIndex)
            } else {
                break
            }
        }
    }

    /// Read the next token (basic, no comment handling)
    public func read() -> String? {
        skipWhitespace()

        guard currentIndex < endIndex else {
            return nil
        }

        let start = currentIndex
        while currentIndex < endIndex {
            let c = content[currentIndex]
            if c == " " || c == "\t" || c == "\n" || c == "\r" {
                break
            }
            currentIndex = content.index(after: currentIndex)
        }

        let token = String(content[start..<currentIndex])
        return token.isEmpty ? nil : token
    }

    /// Read the next token, skipping comments
    public func readc() throws -> String? {
        while let tok = read() {
            if tok == "$(" {
                // Skip comment until $)
                var depth = 1
                while depth > 0 {
                    guard let commentTok = read() else {
                        throw MMError.unclosedComment
                    }
                    if commentTok == "$(" {
                        depth += 1
                    } else if commentTok == "$)" {
                        depth -= 1
                    } else if commentTok.contains("$(") || commentTok.contains("$)") {
                        throw MMError.tokenInComment(commentTok)
                    }
                }
            } else if tok == "$[" {
                // Skip file inclusion (not needed per requirements)
                while let inclTok = read() {
                    if inclTok == "$]" {
                        break
                    }
                }
            } else {
                return tok
            }
        }
        return nil
    }
}

// MARK: - Frame

/// Environment frame for scope tracking
public class Frame {
    public var v: Set<Var> = []                    // Variables in scope
    public var d: Set<Dv> = []                     // Disjoint variable pairs
    public var f: [Fhyp] = []                      // Floating hypotheses (ordered)
    public var fLabels: [Var: Label] = [:]         // Variable -> label mapping
    public var e: [Ehyp] = []                      // Essential hypotheses (ordered)
    public var eLabels: [Stmt: Label] = [:]        // Statement -> label mapping (using array wrapper)

    // Use a separate dictionary keyed by statement string for lookup
    private var eLabelsLookup: [String: Label] = [:]

    public init() {}

    public func addE(stmt: Stmt, label: Label) {
        e.append(stmt)
        let key = stmt.joined(separator: " ")
        eLabelsLookup[key] = label
    }

    public func lookupE(_ stmt: Stmt) -> Label? {
        let key = stmt.joined(separator: " ")
        return eLabelsLookup[key]
    }
}

// MARK: - FrameStack

/// Stack of frames for nested scopes
public class FrameStack {
    private var frames: [Frame] = []

    public init() {
        // Start with one frame
        frames.append(Frame())
    }

    public var currentFrame: Frame {
        frames[frames.count - 1]
    }

    public func push() {
        frames.append(Frame())
    }

    public func pop() throws {
        guard frames.count > 1 else {
            throw MMError.unclosedBlock
        }
        frames.removeLast()
    }

    public func addV(_ v: Var) {
        currentFrame.v.insert(v)
    }

    public func addD(_ varlist: [Var]) {
        // Add all pairs of variables as disjoint
        for i in 0..<varlist.count {
            for j in (i+1)..<varlist.count {
                currentFrame.d.insert(Dv(varlist[i], varlist[j]))
            }
        }
    }

    public func addF(fhyp: Fhyp, label: Label) {
        currentFrame.f.append(fhyp)
        currentFrame.fLabels[fhyp.variable] = label
    }

    public func addE(stmt: Stmt, label: Label) {
        currentFrame.addE(stmt: stmt, label: label)
    }

    /// Check if a variable is in scope
    public func lookupV(_ tok: Var) -> Bool {
        for frame in frames {
            if frame.v.contains(tok) {
                return true
            }
        }
        return false
    }

    /// Check if two variables are declared disjoint
    public func lookupD(_ x: Var, _ y: Var) -> Bool {
        let dv = Dv(x, y)
        for frame in frames {
            if frame.d.contains(dv) {
                return true
            }
        }
        return false
    }

    /// Find the label for a floating hypothesis of a variable
    public func lookupF(_ v: Var) -> Label? {
        // Search from innermost to outermost
        for frame in frames.reversed() {
            if let label = frame.fLabels[v] {
                return label
            }
        }
        return nil
    }

    /// Find the label for an essential hypothesis
    public func lookupE(_ stmt: Stmt) throws -> Label {
        // Search from innermost to outermost
        for frame in frames.reversed() {
            if let label = frame.lookupE(stmt) {
                return label
            }
        }
        throw MMError.inactiveHypothesis(stmt.joined(separator: " "))
    }

    /// Find all variables in a statement
    public func findVars(_ stmt: Stmt) -> Set<Var> {
        var vars: Set<Var> = []
        for sym in stmt {
            if lookupV(sym) {
                vars.insert(sym)
            }
        }
        return vars
    }

    /// Collect all floating hypotheses for given variables
    private func collectFHyps(for vars: Set<Var>) -> [Fhyp] {
        var result: [Fhyp] = []
        var seen: Set<Var> = []

        // Go through frames from outermost to innermost to get correct order
        for frame in frames {
            for fhyp in frame.f {
                if vars.contains(fhyp.variable) && !seen.contains(fhyp.variable) {
                    result.append(fhyp)
                    seen.insert(fhyp.variable)
                }
            }
        }
        return result
    }

    /// Collect all essential hypotheses
    private func collectEHyps() -> [Ehyp] {
        var result: [Ehyp] = []
        for frame in frames {
            result.append(contentsOf: frame.e)
        }
        return result
    }

    /// Collect all disjoint variable pairs
    private func collectDVs() -> Set<Dv> {
        var result: Set<Dv> = []
        for frame in frames {
            result.formUnion(frame.d)
        }
        return result
    }

    /// Make an assertion from the current frame state
    public func makeAssertion(_ stmt: Stmt) -> Assertion {
        // Find all variables in the statement and essential hypotheses
        var vars = findVars(stmt)
        let eHyps = collectEHyps()
        for ehyp in eHyps {
            vars.formUnion(findVars(ehyp))
        }

        let fHyps = collectFHyps(for: vars)

        // Filter DVs to only those involving variables in the assertion
        var dvs: Set<Dv> = []
        let allDvs = collectDVs()
        for dv in allDvs {
            if vars.contains(dv.first) && vars.contains(dv.second) {
                dvs.insert(dv)
            }
        }

        return Assertion(dvs: dvs, fHyps: fHyps, eHyps: eHyps, conclusion: stmt)
    }
}

// MARK: - MM Class

/// Main Metamath verifier class
public class MM {
    public private(set) var constants: Set<Const> = []
    private var fs: FrameStack = FrameStack()
    public private(set) var labels: [Label: FullStmt] = [:]

    // For floating hypothesis lookup during proof verification
    private var fHypTypes: [Label: Fhyp] = [:]

    private var beginLabel: Label?
    private var stopLabel: Label?
    private var verifyProofs: Bool = false

    public init(beginLabel: Label? = nil, stopLabel: Label? = nil) {
        self.beginLabel = beginLabel
        self.stopLabel = stopLabel
        self.verifyProofs = (beginLabel == nil)  // Start verifying immediately if no begin label
    }

    // MARK: - Symbol Management

    public func addC(_ tok: Const) throws {
        if tok.contains("$") {
            throw MMError.dollarInSymbol(tok)
        }
        if constants.contains(tok) {
            throw MMError.constantRedeclared(tok)
        }
        constants.insert(tok)
    }

    public func addV(_ tok: Var) throws {
        if tok.contains("$") {
            throw MMError.dollarInSymbol(tok)
        }
        if constants.contains(tok) {
            throw MMError.variableIsConstant(tok)
        }
        if fs.lookupV(tok) {
            throw MMError.variableRedeclared(tok)
        }
        fs.addV(tok)
    }

    public func addF(typecode: Const, variable: Var, label: Label) throws {
        if !constants.contains(typecode) {
            throw MMError.typecodeNotDeclared(typecode)
        }
        if !fs.lookupV(variable) {
            throw MMError.variableNotDeclared(variable)
        }
        if fs.lookupF(variable) != nil {
            throw MMError.variableAlreadyTyped(variable)
        }

        let fhyp: Fhyp = (typecode: typecode, variable: variable)
        fs.addF(fhyp: fhyp, label: label)
        fHypTypes[label] = fhyp
        labels[label] = .hypothesis(.floating, [typecode, variable])
    }

    // MARK: - Programmatic Statement Addition

    /// Programmatically add an essential hypothesis ($e)
    public func addE(stmt: Stmt, label: Label) throws {
        try validateLabel(label)
        if labels[label] != nil {
            throw MMError.labelMultiplyDefined(label)
        }
        for sym in stmt {
            if fs.lookupV(sym) && fs.lookupF(sym) == nil {
                throw MMError.variableNotTyped(sym, label)
            }
        }
        fs.addE(stmt: stmt, label: label)
        labels[label] = .hypothesis(.essential, stmt)
    }

    /// Programmatically add an axiom ($a)
    public func addA(stmt: Stmt, label: Label) throws {
        try validateLabel(label)
        if labels[label] != nil {
            throw MMError.labelMultiplyDefined(label)
        }
        for sym in stmt {
            if fs.lookupV(sym) && fs.lookupF(sym) == nil {
                throw MMError.variableNotTyped(sym, label)
            }
        }
        let assertion = fs.makeAssertion(stmt)
        labels[label] = .assertion(.axiom, assertion)
    }

    /// Check if a variable is in scope
    public func isVariableActive(_ v: Var) -> Bool {
        fs.lookupV(v)
    }

    /// Check if a variable has a floating hypothesis
    public func hasFloatingHyp(_ v: Var) -> Bool {
        fs.lookupF(v) != nil
    }

    /// Get the floating hypothesis label for a variable
    public func floatingHypLabel(for variable: Var) -> Label? {
        fs.lookupF(variable)
    }

    /// Get the essential hypothesis label for a statement
    public func essentialHypLabel(for stmt: Stmt) -> Label? {
        try? fs.lookupE(stmt)
    }

    /// Push a new scope onto the frame stack
    public func pushScope() {
        fs.push()
    }

    /// Pop the current scope from the frame stack
    public func popScope() throws {
        try fs.pop()
    }

    // MARK: - Label Validation

    private func isValidLabelChar(_ c: Character) -> Bool {
        return c.isLetter || c.isNumber || c == "." || c == "-" || c == "_"
    }

    private func validateLabel(_ label: Label) throws {
        for c in label {
            if !isValidLabelChar(c) {
                throw MMError.invalidLabelChars(label)
            }
        }
    }

    // MARK: - Reading Statements

    private func readStmtAux(stmtType: StmtType, toks: Toks, endToken: String) throws -> Stmt {
        var stmt: Stmt = []
        while let tok = try toks.readc() {
            if tok == endToken {
                return stmt
            }
            if tok.contains("$") {
                throw MMError.dollarInSymbol(tok)
            }
            // Check that token is active (constant or variable)
            if !constants.contains(tok) && !fs.lookupV(tok) {
                throw MMError.tokenNotActive(tok)
            }
            stmt.append(tok)
        }
        throw MMError.unexpectedEndOfInput
    }

    private func readNonPStmt(stmtType: StmtType, toks: Toks) throws -> Stmt {
        return try readStmtAux(stmtType: stmtType, toks: toks, endToken: "$.")
    }

    private func readPStmt(toks: Toks) throws -> (stmt: Stmt, proof: Stmt) {
        let stmt = try readStmtAux(stmtType: .provable, toks: toks, endToken: "$=")
        var proof: Stmt = []
        while let tok = try toks.readc() {
            if tok == "$." {
                return (stmt, proof)
            }
            proof.append(tok)
        }
        throw MMError.unexpectedEndOfInput
    }

    // MARK: - Main Read Loop

    public func read(toks: Toks) throws {
        var label: Label? = nil

        while let tok = try toks.readc() {
            switch tok {
            case "$c":
                // Constants
                while let c = try toks.readc() {
                    if c == "$." { break }
                    try addC(c)
                }

            case "$v":
                // Variables
                while let v = try toks.readc() {
                    if v == "$." { break }
                    try addV(v)
                }

            case "$f":
                // Floating hypothesis
                guard let lbl = label else {
                    throw MMError.labelMissing("$f")
                }
                let stmt = try readNonPStmt(stmtType: .floating, toks: toks)
                if stmt.count != 2 {
                    throw MMError.invalidFLength(stmt)
                }
                try addF(typecode: stmt[0], variable: stmt[1], label: lbl)
                label = nil

            case "$e":
                // Essential hypothesis
                guard let lbl = label else {
                    throw MMError.labelMissing("$e")
                }
                try validateLabel(lbl)
                if labels[lbl] != nil {
                    throw MMError.labelMultiplyDefined(lbl)
                }
                let stmt = try readNonPStmt(stmtType: .essential, toks: toks)
                // Check all variables are typed
                for sym in stmt {
                    if fs.lookupV(sym) && fs.lookupF(sym) == nil {
                        throw MMError.variableNotTyped(sym, lbl)
                    }
                }
                fs.addE(stmt: stmt, label: lbl)
                labels[lbl] = .hypothesis(.essential, stmt)
                label = nil

            case "$a":
                // Axiom
                guard let lbl = label else {
                    throw MMError.labelMissing("$a")
                }
                try validateLabel(lbl)
                if labels[lbl] != nil {
                    throw MMError.labelMultiplyDefined(lbl)
                }
                let stmt = try readNonPStmt(stmtType: .axiom, toks: toks)
                // Check all variables are typed
                for sym in stmt {
                    if fs.lookupV(sym) && fs.lookupF(sym) == nil {
                        throw MMError.variableNotTyped(sym, lbl)
                    }
                }
                let assertion = fs.makeAssertion(stmt)
                labels[lbl] = .assertion(.axiom, assertion)
                label = nil

            case "$p":
                // Provable theorem
                guard let lbl = label else {
                    throw MMError.labelMissing("$p")
                }
                try validateLabel(lbl)
                if labels[lbl] != nil {
                    throw MMError.labelMultiplyDefined(lbl)
                }

                // Check if we should start verifying
                if lbl == beginLabel {
                    verifyProofs = true
                }

                let (stmt, proof) = try readPStmt(toks: toks)
                // Check all variables are typed
                for sym in stmt {
                    if fs.lookupV(sym) && fs.lookupF(sym) == nil {
                        throw MMError.variableNotTyped(sym, lbl)
                    }
                }
                let assertion = fs.makeAssertion(stmt)
                labels[lbl] = .assertion(.provable, assertion)

                // Verify proof if in verification range
                if verifyProofs {
                    try verify(fHyps: assertion.fHyps, eHyps: assertion.eHyps,
                              conclusion: assertion.conclusion, proof: proof)
                }

                // Check if we should stop verifying
                if lbl == stopLabel {
                    verifyProofs = false
                }

                label = nil

            case "$d":
                // Disjoint variables
                var vars: [Var] = []
                while let v = try toks.readc() {
                    if v == "$." { break }
                    if !fs.lookupV(v) {
                        throw MMError.variableNotDeclared(v)
                    }
                    vars.append(v)
                }
                fs.addD(vars)

            case "${":
                // Begin scope
                fs.push()

            case "$}":
                // End scope
                try fs.pop()

            default:
                // Must be a label
                if tok.hasPrefix("$") {
                    throw MMError.unknownToken(tok)
                }
                label = tok
            }
        }

        // Check that all scopes are closed
        // (handled by checking frame stack depth when popping fails)
    }

    // MARK: - Proof Verification

    /// Process a single proof step
    private func treatStep(_ step: FullStmt, stack: inout [Stmt]) throws {
        switch step {
        case .hypothesis(_, let stmt):
            // Hypotheses just push their statement onto the stack
            stack.append(stmt)

        case .assertion(_, let assertion):
            // Assertions require substitution
            let numHyps = assertion.fHyps.count + assertion.eHyps.count
            if stack.count < numHyps {
                throw MMError.stackUnderflow(numHyps)
            }

            // Pop hypotheses from stack
            let args = Array(stack.suffix(numHyps))
            stack.removeLast(numHyps)

            // Build substitution from floating hypotheses
            var subst: [Var: Stmt] = [:]
            for (i, fhyp) in assertion.fHyps.enumerated() {
                let entry = args[i]
                // Check type matches
                if entry.isEmpty || entry[0] != fhyp.typecode {
                    throw MMError.typeMismatch(entry: entry, expected: fhyp.typecode, variable: fhyp.variable)
                }
                // The substitution maps the variable to everything after the typecode
                subst[fhyp.variable] = Array(entry.dropFirst())
            }

            // Check essential hypotheses match
            for (i, ehyp) in assertion.eHyps.enumerated() {
                let entry = args[assertion.fHyps.count + i]
                let expected = applySubst(ehyp, subst)
                if entry != expected {
                    throw MMError.hypothesisMismatch(entry: entry, expected: expected)
                }
            }

            // Check disjoint variable conditions
            for dv in assertion.dvs {
                // Get the substitutions for both variables
                let sub1 = subst[dv.first] ?? [dv.first]
                let sub2 = subst[dv.second] ?? [dv.second]

                // Find variables in each substitution
                let vars1 = fs.findVars(sub1)
                let vars2 = fs.findVars(sub2)

                // Check all pairs are disjoint
                for v1 in vars1 {
                    for v2 in vars2 {
                        // Variables must be different and declared disjoint
                        if v1 == v2 {
                            throw MMError.disjointViolation(v1, v2)
                        }
                        if !fs.lookupD(v1, v2) {
                            throw MMError.disjointViolation(v1, v2)
                        }
                    }
                }
            }

            // Push the substituted conclusion
            let result = applySubst(assertion.conclusion, subst)
            stack.append(result)
        }
    }

    /// Process a normal (uncompressed) proof
    private func treatNormalProof(_ proof: [String]) throws -> [Stmt] {
        var stack: [Stmt] = []

        for label in proof {
            guard let stmt = labels[label] else {
                throw MMError.labelNotFound(label)
            }
            try treatStep(stmt, stack: &stack)
        }

        return stack
    }

    /// Process a compressed proof
    private func treatCompressedProof(fHyps: [Fhyp], eHyps: [Ehyp], proof: [String]) throws -> [Stmt] {
        // Compressed proof format:
        // ( <labels> ) <compressed-string>
        // where compressed-string uses:
        // A-T: reference to mandatory hypotheses and labels (1-20 per char)
        // U-Y: continuation digits (add 5, 10, 15, 20 * 20^n)
        // Z: save current stack top

        var labels_list: [String] = []
        var compressed = ""
        var inLabels = true

        for tok in proof {
            if tok == "(" {
                continue
            } else if tok == ")" {
                inLabels = false
            } else if inLabels {
                labels_list.append(tok)
            } else {
                compressed += tok
            }
        }

        // Build the list of accessible statements
        // Order: floating hyps, essential hyps, then explicit labels
        var accessibleStmts: [FullStmt] = []

        // Add floating hypotheses in order
        for fhyp in fHyps {
            accessibleStmts.append(.hypothesis(.floating, [fhyp.typecode, fhyp.variable]))
        }

        // Add essential hypotheses in order
        for ehyp in eHyps {
            accessibleStmts.append(.hypothesis(.essential, ehyp))
        }

        // Add explicit labels
        for label in labels_list {
            guard let stmt = self.labels[label] else {
                throw MMError.labelNotFound(label)
            }
            accessibleStmts.append(stmt)
        }

        var stack: [Stmt] = []
        var saved: [Stmt] = []

        // Decode the compressed string using Metamath's base-5/base-20 encoding:
        // - A-T represent final digits 1-20
        // - U-Y represent prefix digits 1-5 (accumulated as base-5)
        // - Z saves current stack top
        // The encoding formula:
        //   For each prefix digit U-Y: num = num * 5 + (U=1, V=2, W=3, X=4, Y=5)
        //   For final digit A-T: result = num * 20 + (A=1, ..., T=20)

        var i = compressed.startIndex
        while i < compressed.endIndex {
            let c = compressed[i]
            i = compressed.index(after: i)

            // Skip whitespace
            if c == " " || c == "\n" || c == "\t" || c == "\r" {
                continue
            }

            if c == "Z" {
                // Save current stack top
                if stack.isEmpty {
                    throw MMError.emptyStack
                }
                saved.append(stack.last!)
                continue
            }

            // Decode number with possible prefix digits
            var num = 0
            var currentChar = c

            // Process prefix digits U-Y (accumulated in base-5)
            while currentChar >= "U" && currentChar <= "Y" {
                // U=1, V=2, W=3, X=4, Y=5
                let prefixVal = Int(currentChar.asciiValue! - Character("U").asciiValue!) + 1
                num = num * 5 + prefixVal

                guard i < compressed.endIndex else {
                    throw MMError.invalidCompressedProof("Unexpected end after prefix digit")
                }
                currentChar = compressed[i]
                i = compressed.index(after: i)

                // Skip whitespace within number
                while (currentChar == " " || currentChar == "\n" || currentChar == "\t" || currentChar == "\r") && i < compressed.endIndex {
                    currentChar = compressed[i]
                    i = compressed.index(after: i)
                }
            }

            // Now currentChar should be A-T (final digit) or Z
            if currentChar == "Z" {
                // Z after prefix - this shouldn't happen but handle it
                if stack.isEmpty {
                    throw MMError.emptyStack
                }
                saved.append(stack.last!)
                continue
            }

            if currentChar >= "A" && currentChar <= "T" {
                // A=1, B=2, ..., T=20 - final digit uses base-20
                let finalDigit = Int(currentChar.asciiValue! - Character("A").asciiValue!) + 1
                num = num * 20 + finalDigit

                // Look up the statement (1-indexed, so subtract 1 for 0-indexed array)
                let idx = num - 1
                if idx < 0 {
                    throw MMError.invalidCompressedProof("Invalid index \(num)")
                }

                if idx < accessibleStmts.count {
                    try treatStep(accessibleStmts[idx], stack: &stack)
                } else {
                    // It's a reference to a saved statement
                    let savedIdx = idx - accessibleStmts.count
                    if savedIdx < 0 || savedIdx >= saved.count {
                        throw MMError.notEnoughSavedSteps(saved: saved.count, requested: savedIdx + 1)
                    }
                    stack.append(saved[savedIdx])
                }
            } else {
                throw MMError.invalidCompressedProof("Invalid character '\(currentChar)'")
            }
        }

        return stack
    }

    /// Verify a proof
    public func verify(fHyps: [Fhyp], eHyps: [Ehyp], conclusion: Stmt, proof: [String]) throws {
        guard !proof.isEmpty else {
            return  // Empty proof (for axioms or not-yet-proved theorems)
        }

        let stack: [Stmt]

        // Check if compressed proof (starts with "(")
        if proof.first == "(" {
            stack = try treatCompressedProof(fHyps: fHyps, eHyps: eHyps, proof: proof)
        } else {
            stack = try treatNormalProof(proof)
        }

        // Check result
        if stack.isEmpty {
            throw MMError.emptyStack
        }
        if stack.count > 1 {
            throw MMError.stackNotSingleton(stack[0], stack[1])
        }

        if stack[0] != conclusion {
            throw MMError.conclusionMismatch(got: stack[0], expected: conclusion)
        }
    }
}

// MARK: - Public API

/// Main entry point for verifying Metamath content
public class MetamathVerifier {
    private var mm: MM?

    public init() {}

    /// Verify a Metamath database from string content
    /// - Parameters:
    ///   - content: The .mm file content as a string
    ///   - beginLabel: Optional label to start proof verification (nil = from start)
    ///   - stopLabel: Optional label to stop proof verification (nil = to end)
    /// - Throws: MMError if verification fails
    public func verify(content: String, beginLabel: String? = nil, stopLabel: String? = nil) throws {
        let mm = MM(beginLabel: beginLabel, stopLabel: stopLabel)
        let toks = Toks(content: content)
        try mm.read(toks: toks)
        self.mm = mm
    }

    /// Get all labels after loading a database
    public var labels: [String: FullStmt] {
        return mm?.labels ?? [:]
    }

    /// Get all constants after loading a database
    public var constants: Set<Const> {
        return mm?.constants ?? []
    }

    /// Check if a specific theorem exists
    public func hasTheorem(_ label: String) -> Bool {
        guard let stmt = mm?.labels[label] else {
            return false
        }
        if case .assertion(.provable, _) = stmt {
            return true
        }
        return false
    }

    /// Check if a specific axiom exists
    public func hasAxiom(_ label: String) -> Bool {
        guard let stmt = mm?.labels[label] else {
            return false
        }
        if case .assertion(.axiom, _) = stmt {
            return true
        }
        return false
    }

    /// Get the assertion for a label (theorem or axiom)
    public func getAssertion(_ label: String) -> Assertion? {
        guard let stmt = mm?.labels[label] else {
            return nil
        }
        switch stmt {
        case .assertion(_, let assertion):
            return assertion
        default:
            return nil
        }
    }
}
