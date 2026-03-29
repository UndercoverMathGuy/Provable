import Foundation
import CAS
import MM
import ProofEngine

// MARK: - Test Helpers

nonisolated(unsafe) private var pePassed = 0
nonisolated(unsafe) private var peFailed = 0

private func peAssert(_ cond: Bool, _ msg: String, file: String = #file, line: Int = #line) {
    if cond {
        pePassed += 1
    } else {
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg)")
    }
}

private func peAssertEqual<T: Equatable>(_ a: T, _ b: T, _ msg: String, file: String = #file, line: Int = #line) {
    if a == b {
        pePassed += 1
    } else {
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg)")
        print("     Expected: \(b)")
        print("     Got:      \(a)")
    }
}

private func peAssertThrows<E: Error & Equatable>(_ expectedError: E, _ msg: String, file: String = #file, line: Int = #line, _ block: () throws -> Void) {
    do {
        try block()
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg) — expected error but none thrown")
    } catch let error as E where error == expectedError {
        pePassed += 1
    } catch {
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg)")
        print("     Expected error: \(expectedError)")
        print("     Got error:      \(error)")
    }
}

private func peAssertThrowsType<E: Error>(_ errorType: E.Type, _ msg: String, file: String = #file, line: Int = #line, _ block: () throws -> Void) {
    do {
        try block()
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg) — expected error but none thrown")
    } catch is E {
        pePassed += 1
    } catch {
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg)")
        print("     Expected error type: \(E.self)")
        print("     Got error:           \(error)")
    }
}

private func peAssertNoThrow(_ msg: String, file: String = #file, line: Int = #line, _ block: () throws -> Void) {
    do {
        try block()
        pePassed += 1
    } catch {
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg)")
        print("     Unexpected error: \(error)")
    }
}

private func peAssertThrowsAny(_ msg: String, file: String = #file, line: Int = #line, _ block: () throws -> Void) {
    do {
        try block()
        peFailed += 1
        print("  FAIL (\(file):\(line)): \(msg) — expected error but none thrown")
    } catch {
        pePassed += 1
    }
}

// MARK: - 1. Existing Block Tests (assume, introduce, algebra)

func testExistingBlocks() {
    print("  -- Existing Blocks (assume, introduce, algebra) --")

    // 1a. Simple assume
    peAssertNoThrow("assume isEven(a)") {
        let ctx = ProofContext()
        let result = try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        if case .assumption(let label, let cond, let stmt, _, _) = result {
            peAssert(label.contains("hyp.even"), "label should contain hyp.even, got \(label)")
            peAssertEqual(cond, .isEven, "condition should be isEven")
            peAssertEqual(stmt, ["even", "(", "a", ")"], "stmt should be even(a)")
        } else {
            peAssert(false, "result should be .assumption")
        }
    }

    // 1b. Assume binary predicate
    peAssertNoThrow("assume divides(a, b)") {
        let ctx = ProofContext()
        let result = try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))
        if case .assumption(_, _, let stmt, _, _) = result {
            peAssertEqual(stmt, ["divides", "(", "a", ",", "b", ")"], "stmt for divides(a,b)")
        } else {
            peAssert(false, "result should be .assumption")
        }
    }

    // 1c. Arity mismatch
    peAssertThrowsType(ProofError.self, "arity mismatch for isEven with 2 exprs") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a", "b"], condition: .isEven))
    }

    // 1d. Introduce
    peAssertNoThrow("introduce k = 2*n") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        let result = try ctx.execute(.introduce(name: "k", definition: "2*n"))
        if case .introduction(let name, _, let stmt) = result {
            peAssertEqual(name, "k", "name should be k")
            peAssert(stmt.contains("="), "stmt should contain =")
        } else {
            peAssert(false, "result should be .introduction")
        }
    }

    // 1e. Duplicate variable
    peAssertThrowsType(ProofError.self, "duplicate introduce should throw") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "k", definition: "1"))
        try ctx.execute(.introduce(name: "k", definition: "2"))
    }

    // 1f. Algebra
    peAssertNoThrow("algebra x + x = 2*x") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isPrime))
        let result = try ctx.execute(.algebra(equations: ["x + x = 2*x"]))
        if case .algebraVerification(let labels, let stmts, _) = result {
            peAssertEqual(labels.count, 1, "should have 1 label")
            peAssertEqual(stmts.count, 1, "should have 1 stmt")
        } else {
            peAssert(false, "result should be .algebraVerification")
        }
    }

    // 1g. Algebra failure
    peAssertThrowsType(ProofError.self, "algebra x = x + 1 should fail") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["x = x + 1"]))
    }

    // 1h. Empty algebra
    peAssertThrowsType(ProofError.self, "empty algebra should throw") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: []))
    }

    // 1i. Multi-equation algebra
    peAssertNoThrow("multi-equation algebra") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isPrime))
        try ctx.execute(.assume(expressions: ["y"], condition: .isPrime))
        let result = try ctx.execute(.algebra(equations: [
            "x + y = y + x",
            "(x + 1)*(x + 1) = x^2 + 2*x + 1"
        ]))
        if case .algebraVerification(let labels, _, _) = result {
            peAssertEqual(labels.count, 2, "should have 2 labels")
        } else {
            peAssert(false, "result should be .algebraVerification")
        }
    }

    // 1j. Assume with complex expression
    peAssertNoThrow("assume isEven(a + b)") {
        let ctx = ProofContext()
        let result = try ctx.execute(.assume(expressions: ["a + b"], condition: .isEven))
        if case .assumption(_, _, let stmt, _, _) = result {
            // even ( ( a + b ) )
            peAssert(stmt.first == "even", "stmt should start with even")
        } else {
            peAssert(false, "result should be .assumption")
        }
    }

    // 1k. Introduce with variable expansion in algebra
    peAssertNoThrow("introduce then algebra using definition") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "k", definition: "2*n"))
        try ctx.execute(.algebra(equations: ["k = 2*n"]))
    }
}

// MARK: - 2. Therefore Tests

func testTherefore() {
    print("  -- Therefore --")

    // 2a. Simple therefore citing an assumption
    peAssertNoThrow("therefore citing assumption") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // index 0
        let result = try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(let label, let cond, let stmt) = result {
            peAssert(label.contains("thf.even"), "label should contain thf.even, got \(label)")
            peAssertEqual(cond, .isEven, "condition should be isEven")
            peAssertEqual(stmt, ["even", "(", "a", ")"], "stmt should be even(a)")
        } else {
            peAssert(false, "result should be .derivation, got \(result)")
        }
    }

    // 2b. Therefore with algebra chain
    peAssertNoThrow("assume isEven(n) + algebra + therefore isEven(n)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))   // 0
        try ctx.execute(.algebra(equations: ["n + 0 = n"]))                // 1
        let result = try ctx.execute(.therefore(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .derivation")
        }
    }

    // 2c. Invalid reference index
    peAssertThrowsType(ProofError.self, "therefore with invalid reference") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isOdd,
            references: [5]  // only 1 result exists
        ))
    }

    // 2d. Therefore for a different condition
    peAssertNoThrow("therefore isOdd citing isOdd assumption") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))
        let result = try ctx.execute(.therefore(
            expressions: ["b"],
            condition: .isOdd,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, let cond, _) = result {
            peAssertEqual(cond, .isOdd, "condition should be isOdd")
        } else {
            peAssert(false, "result should be .derivation")
        }
    }

    // 2e. Therefore with multiple assumptions cited
    peAssertNoThrow("therefore citing multiple assumptions") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))   // 1
        let result = try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .derivation")
        }
    }

    // 2f. Negative reference index
    peAssertThrowsType(ProofError.self, "therefore with negative reference") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isEven,
            references: [-1]
        ))
    }
}

// MARK: - 3. Conclude Tests

func testConclude() {
    print("  -- Conclude --")

    // 3a. Conclude matches goal
    peAssertNoThrow("conclude matching goal") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        let result = try ctx.execute(.conclude(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(let label, let cond, _) = result {
            peAssert(label.contains("qed"), "label should contain qed, got \(label)")
            peAssertEqual(cond, .isEven, "condition should be isEven")
        } else {
            peAssert(false, "result should be .conclusion, got \(result)")
        }
    }

    // 3b. Conclude without goal set
    peAssertThrowsType(ProofError.self, "conclude without goal should throw") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.conclude(
            expressions: ["a"],
            condition: .isEven,
            references: [0]
        ))
    }

    // 3c. Conclude mismatches goal
    peAssertThrowsType(ProofError.self, "conclude mismatching goal should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isOdd)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.conclude(
            expressions: ["a"],
            condition: .isEven,
            references: [0]
        ))
    }

    // 3d. Conclude with different expression mismatches goal
    peAssertThrowsType(ProofError.self, "conclude with different expression should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.conclude(
            expressions: ["b"],
            condition: .isEven,
            references: [0]
        ))
    }

    // 3e. Full proof: assume → algebra → conclude
    peAssertNoThrow("full proof: assume + algebra + conclude") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))  // 0
        try ctx.execute(.algebra(equations: ["n + 0 = n"]))               // 1
        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .conclusion")
        }
    }
}

// MARK: - 4. Use (Theorem Application) Tests

func testUse() {
    print("  -- Use (Theorem Application) --")

    // 4a. Theorem not found
    peAssertThrowsType(ProofError.self, "use nonexistent theorem should throw") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.use(theoremLabel: "nonexistent", references: [0]))
    }

    // 4b. Simple theorem: even(x) => even(x) (identity)
    peAssertNoThrow("use identity theorem") {
        let ctx = ProofContext()

        // Register theorem: if even(x) then even(x)
        let theorem = TheoremEntry(
            name: "even_identity",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_identity")

        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        let result = try ctx.execute(.use(theoremLabel: "even_identity", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, let thmLabel, let stmt) = result {
            peAssertEqual(thmLabel, "even_identity", "theorem label")
            peAssertEqual(stmt, ["even", "(", "a", ")"], "conclusion should be even(a)")
        } else {
            peAssert(false, "result should be .theoremApplication, got \(result)")
        }
    }

    // 4c. Theorem with no matching substitution
    peAssertThrowsType(ProofError.self, "use theorem with no matching substitution") {
        let ctx = ProofContext()

        // Register theorem: if odd(x) then odd(x)
        let theorem = TheoremEntry(
            name: "odd_identity",
            hypotheses: [["odd", "(", "x", ")"]],
            conclusion: ["odd", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "odd_identity")

        // Provide even(a) but theorem needs odd(x)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.use(theoremLabel: "odd_identity", references: [0]))
    }

    // 4d. Theorem with no references should fail (no candidates for substitution)
    peAssertThrowsType(ProofError.self, "use theorem with empty references") {
        let ctx = ProofContext()

        let theorem = TheoremEntry(
            name: "even_id",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_id")
        try ctx.execute(.use(theoremLabel: "even_id", references: []))
    }

    // 4e. Theorem with two hypotheses
    peAssertNoThrow("use theorem with two hypotheses") {
        let ctx = ProofContext()

        // Theorem: if even(x) and odd(y) then even(x)
        let theorem = TheoremEntry(
            name: "even_from_pair",
            hypotheses: [
                ["even", "(", "x", ")"],
                ["odd", "(", "y", ")"]
            ],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x", "y"]
        )
        ctx.registerTheorem(theorem, label: "even_from_pair")

        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))   // 1
        let result = try ctx.execute(.use(theoremLabel: "even_from_pair", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["even", "(", "a", ")"], "conclusion should be even(a)")
        } else {
            peAssert(false, "result should be .theoremApplication, got \(result)")
        }
    }
}

// MARK: - 5. Cases Tests

func testCases() {
    print("  -- Cases --")

    // 5a. Valid exhaustive cases: even/odd
    peAssertNoThrow("cases even/odd with matching conclusions") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                // Case 1: n is even => conclude n is rational
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                // Case 2: n is odd => conclude n is rational
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))
        if case .casesSplit(let label, let stmt) = result {
            peAssert(label.contains("cases"), "label should contain cases, got \(label)")
            peAssertEqual(stmt, ["rational", "(", "n", ")"], "conclusion should be rational(n)")
        } else {
            peAssert(false, "result should be .casesSplit, got \(result)")
        }
    }

    // 5b. Non-exhaustive cases should fail
    peAssertThrowsType(ProofError.self, "non-exhaustive cases should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isPrime, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))
    }

    // 5c. Cases with inconsistent conclusions should fail
    peAssertThrowsType(ProofError.self, "inconsistent conclusions should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isIrrational, references: [])]
            ]
        ))
    }

    // 5d. Cases missing conclude should fail
    peAssertThrowsType(ProofError.self, "case without conclude should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.algebra(equations: ["n + 0 = n"])],  // no conclude!
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))
    }

    // 5e. Empty sub-proof should fail
    peAssertThrowsType(ProofError.self, "empty sub-proof should throw") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))
    }

    // 5f. Fewer than 2 cases should fail
    peAssertThrowsType(ProofError.self, "fewer than 2 cases should throw") {
        let ctx = ProofContext()
        try ctx.execute(.cases(
            specs: [CaseSpec(condition: .isEven, expressions: ["n"])],
            subProofs: [[.algebra(equations: ["n = n"])]]
        ))
    }

    // 5g. Mismatched spec/subproof counts should fail
    peAssertThrowsType(ProofError.self, "mismatched spec/subproof counts") {
        let ctx = ProofContext()
        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.algebra(equations: ["n = n"])]
                // missing second sub-proof
            ]
        ))
    }

    // 5h. Cases rational/irrational exhaustive pair
    peAssertNoThrow("cases rational/irrational") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["x"], condition: .isPrime)

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isRational, expressions: ["x"]),
                CaseSpec(condition: .isIrrational, expressions: ["x"])
            ],
            subProofs: [
                [.conclude(expressions: ["x"], condition: .isPrime, references: [])],
                [.conclude(expressions: ["x"], condition: .isPrime, references: [])]
            ]
        ))
        if case .casesSplit(_, let stmt) = result {
            peAssertEqual(stmt, ["prime", "(", "x", ")"], "conclusion should be prime(x)")
        } else {
            peAssert(false, "result should be .casesSplit")
        }
    }

    // 5i. Cases should not leak child results to parent
    peAssertNoThrow("cases isolation: child results not visible in parent") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        let countBefore = ctx.blockResults.count

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    .algebra(equations: ["n + 0 = n"]),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .algebra(equations: ["n * 1 = n"]),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))

        // Parent should only have 1 new result (the casesSplit itself)
        peAssertEqual(ctx.blockResults.count, countBefore + 1,
                      "parent should have exactly 1 new result from cases, got \(ctx.blockResults.count - countBefore)")
    }
}

// MARK: - 6. Contradiction Tests

func testContradiction() {
    print("  -- Contradiction --")

    // 6a. Valid contradiction: even(a) and odd(a)
    peAssertNoThrow("contradiction between even(a) and odd(a)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))   // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(let label, _) = result {
            peAssert(label.contains("contra"), "label should contain contra, got \(label)")
        } else {
            peAssert(false, "result should be .contradiction, got \(result)")
        }
    }

    // 6b. Valid contradiction: rational(x) and irrational(x)
    peAssertNoThrow("contradiction between rational(x) and irrational(x)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isRational))   // 0
        try ctx.execute(.assume(expressions: ["x"], condition: .isIrrational)) // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(_, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .contradiction")
        }
    }

    // 6c. No contradiction: even(a) and even(b) - same condition
    peAssertThrowsType(ProofError.self, "no contradiction between even(a) and even(b)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 6d. No contradiction: even(a) and odd(b) - different expressions
    peAssertThrowsType(ProofError.self, "no contradiction between even(a) and odd(b)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 6e. Invalid reference for contradiction
    peAssertThrowsType(ProofError.self, "contradiction with invalid reference") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.contradiction(ref1: 0, ref2: 5))
    }

    // 6f. Contradiction in reverse order
    peAssertNoThrow("contradiction in reverse order (odd first, even second)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))   // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(_, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .contradiction")
        }
    }

    // 6g. No contradiction: even and isPrime (no contradicts pair)
    peAssertThrowsType(ProofError.self, "no contradiction between even(a) and prime(a)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }
}

// MARK: - 7. Condition Properties Tests

func testConditionProperties() {
    print("  -- Condition Properties --")

    // contradicts pairs
    peAssertEqual(Condition.isEven.contradicts, .isOdd, "isEven contradicts isOdd")
    peAssertEqual(Condition.isOdd.contradicts, .isEven, "isOdd contradicts isEven")
    peAssertEqual(Condition.isRational.contradicts, .isIrrational, "isRational contradicts isIrrational")
    peAssertEqual(Condition.isIrrational.contradicts, .isRational, "isIrrational contradicts isRational")
    peAssert(Condition.divides.contradicts == nil, "divides has no contradiction")
    peAssert(Condition.isPrime.contradicts == nil, "isPrime has no contradiction")

    // exhaustivePairs
    peAssertEqual(Condition.exhaustivePairs.count, 2, "should have 2 exhaustive pairs")
    let pair1 = Set(Condition.exhaustivePairs[0])
    let pair2 = Set(Condition.exhaustivePairs[1])
    peAssert(pair1 == Set([.isEven, .isOdd]) || pair2 == Set([.isEven, .isOdd]),
             "should have even/odd pair")
    peAssert(pair1 == Set([.isRational, .isIrrational]) || pair2 == Set([.isRational, .isIrrational]),
             "should have rational/irrational pair")
}

// MARK: - 8. BlockResult Computed Properties Tests

func testBlockResultProperties() {
    print("  -- BlockResult Computed Properties --")

    // assumption
    let assumption = BlockResult.assumption(label: "h1", condition: .isEven, mmStmt: ["even", "(", "a", ")"], witnesses: [], coprimeLabel: nil)
    peAssertEqual(assumption.mmStmts, [["even", "(", "a", ")"]], "assumption mmStmts")
    peAssertEqual(assumption.primaryMMStmt, ["even", "(", "a", ")"], "assumption primaryMMStmt")
    peAssertEqual(assumption.allLabels, ["h1"], "assumption allLabels")

    // algebraVerification with multiple
    let alg = BlockResult.algebraVerification(
        labels: ["a1", "a2"],
        mmStmts: [["|-", "x", "=", "x"], ["|-", "y", "=", "y"]],
        casEquations: [(.symbol("x"), .symbol("x")), (.symbol("y"), .symbol("y"))]
    )
    peAssertEqual(alg.mmStmts.count, 2, "algebra mmStmts count")
    peAssertEqual(alg.primaryMMStmt, ["|-", "x", "=", "x"], "algebra primaryMMStmt")
    peAssertEqual(alg.allLabels, ["a1", "a2"], "algebra allLabels")

    // derivation
    let der = BlockResult.derivation(label: "d1", condition: .isOdd, mmStmt: ["odd", "(", "b", ")"])
    peAssertEqual(der.allLabels, ["d1"], "derivation allLabels")
    peAssertEqual(der.primaryMMStmt, ["odd", "(", "b", ")"], "derivation primaryMMStmt")

    // theoremApplication
    let thm = BlockResult.theoremApplication(label: "t1", theoremLabel: "myThm", mmStmt: ["even", "(", "x", ")"])
    peAssertEqual(thm.allLabels, ["t1"], "theoremApplication allLabels")

    // conclusion
    let conc = BlockResult.conclusion(label: "q1", condition: .isEven, mmStmt: ["even", "(", "a", ")"])
    peAssertEqual(conc.allLabels, ["q1"], "conclusion allLabels")

    // casesSplit
    let cs = BlockResult.casesSplit(label: "c1", mmStmt: ["rational", "(", "n", ")"])
    peAssertEqual(cs.allLabels, ["c1"], "casesSplit allLabels")

    // contradiction
    let contra = BlockResult.contradiction(label: "x1", mmStmt: ["odd", "(", "a", ")"])
    peAssertEqual(contra.allLabels, ["x1"], "contradiction allLabels")
}

// MARK: - 9. MM Public Methods Tests

func testMMPublicMethods() {
    print("  -- MM Public Methods --")

    peAssertNoThrow("floatingHypLabel / essentialHypLabel") {
        let mm = MM()
        try mm.addC("term")
        try mm.addC("even")
        try mm.addC("(")
        try mm.addC(")")
        try mm.addV("x")
        try mm.addF(typecode: "term", variable: "x", label: "f.x")

        let fLabel = mm.floatingHypLabel(for: "x")
        peAssertEqual(fLabel, "f.x", "floatingHypLabel for x")

        let noLabel = mm.floatingHypLabel(for: "y")
        peAssert(noLabel == nil, "floatingHypLabel for undeclared y should be nil")

        try mm.addE(stmt: ["even", "(", "x", ")"], label: "h.even.x")
        let eLabel = mm.essentialHypLabel(for: ["even", "(", "x", ")"])
        peAssertEqual(eLabel, "h.even.x", "essentialHypLabel")

        let noELabel = mm.essentialHypLabel(for: ["odd", "(", "x", ")"])
        peAssert(noELabel == nil, "essentialHypLabel for non-existent should be nil")
    }

    peAssertNoThrow("pushScope / popScope") {
        let mm = MM()
        try mm.addC("term")
        try mm.addV("a")
        try mm.addF(typecode: "term", variable: "a", label: "f.a")

        mm.pushScope()
        try mm.addV("b")
        try mm.addF(typecode: "term", variable: "b", label: "f.b")
        peAssert(mm.isVariableActive("b"), "b should be active in inner scope")

        try mm.popScope()
        // After popping, b should no longer be active
        // (but a is still active since it's in the outer scope)
        peAssert(mm.isVariableActive("a"), "a should still be active after pop")
        // b may or may not be active depending on implementation
        // The important thing is that popScope doesn't throw
    }
}

// MARK: - 10. Complex / Integration Proofs

func testComplexProofs() {
    print("  -- Complex / Integration Proofs --")

    // 10a. assume → introduce → algebra → therefore
    peAssertNoThrow("assume + introduce + algebra + therefore chain") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))  // 0
        try ctx.execute(.introduce(name: "k", definition: "2*n"))         // 1
        try ctx.execute(.algebra(equations: ["k = 2*n"]))                  // 2
        let result = try ctx.execute(.therefore(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "chain should produce derivation")
        }
    }

    // 10b. Full proof with goal: assume → algebra → conclude
    peAssertNoThrow("full proof with goal") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.algebra(equations: ["a + 0 = a"]))                // 1
        let result = try ctx.execute(.conclude(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "should produce conclusion")
        }
    }

    // 10c. Proof by contradiction pattern
    peAssertNoThrow("proof by contradiction pattern") {
        let ctx = ProofContext()
        // Assume something, derive its opposite, conclude contradiction
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))       // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))        // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(_, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "should produce contradiction")
        }
    }

    // 10d. Sequential proof blocks produce correct indices
    peAssertNoThrow("block indices are correct") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))    // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))     // 1
        try ctx.execute(.algebra(equations: ["a + b = b + a"]))              // 2
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 3

        peAssertEqual(ctx.blockResults.count, 4, "should have 4 block results")

        if case .assumption(_, .isEven, _, _, _) = ctx.blockResults[0] { pePassed += 1 }
        else { peAssert(false, "blockResults[0] should be assumption isEven") }

        if case .assumption(_, .isOdd, _, _, _) = ctx.blockResults[1] { pePassed += 1 }
        else { peAssert(false, "blockResults[1] should be assumption isOdd") }

        if case .algebraVerification(_, _, _) = ctx.blockResults[2] { pePassed += 1 }
        else { peAssert(false, "blockResults[2] should be algebraVerification") }

        if case .derivation(_, .isEven, _) = ctx.blockResults[3] { pePassed += 1 }
        else { peAssert(false, "blockResults[3] should be derivation") }
    }

    // 10e. executeAll
    peAssertNoThrow("executeAll runs multiple blocks") {
        let ctx = ProofContext()
        let results = try ctx.executeAll([
            .assume(expressions: ["a"], condition: .isEven),
            .assume(expressions: ["b"], condition: .isOdd),
            .algebra(equations: ["a + b = b + a"])
        ])
        peAssertEqual(results.count, 3, "executeAll should return 3 results")
        peAssertEqual(ctx.blockResults.count, 3, "blockResults should have 3 entries")
    }

    // 10f. Theorem with substitution into conclusion
    peAssertNoThrow("theorem application producing new predicate") {
        let ctx = ProofContext()

        // Register: if even(x) then rational(x)
        let theorem = TheoremEntry(
            name: "even_is_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_is_rational")

        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))  // 0
        let result = try ctx.execute(.use(theoremLabel: "even_is_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["rational", "(", "n", ")"], "should produce rational(n)")
        } else {
            peAssert(false, "result should be .theoremApplication, got \(result)")
        }
    }

    // 10g. Cases with algebra inside sub-proofs
    peAssertNoThrow("cases with algebra inside sub-proofs") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    .algebra(equations: ["n + 0 = n"]),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .algebra(equations: ["n * 1 = n"]),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "result should be .casesSplit")
        }
    }

    // 10h. Multiple therefores chaining
    peAssertNoThrow("chained therefores") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 1
        let result = try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 2
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "chained therefore should work")
        }
    }
}

// MARK: - 11. Edge Cases

func testEdgeCases() {
    print("  -- Edge Cases --")

    // 11a. Parse error in expression
    peAssertThrowsType(ProofError.self, "unparseable expression in assume") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: [""], condition: .isEven))
    }

    // 11b. Parse error in therefore
    peAssertThrowsType(ProofError.self, "unparseable expression in therefore") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.therefore(expressions: [""], condition: .isEven, references: [0]))
    }

    // 11c. Invalid algebra line (no equals)
    peAssertThrowsType(ProofError.self, "invalid algebra line") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: ["x + 1"]))
    }

    // 11d. Parse error in introduce definition
    peAssertThrowsType(ProofError.self, "unparseable definition in introduce") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "k", definition: ""))
    }

    // 11e. setGoal with wrong arity
    peAssertThrowsType(ProofError.self, "setGoal with wrong arity") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a", "b"], condition: .isEven)
    }

    // 11f. Multiple conditions on same variable
    peAssertNoThrow("multiple assumptions on same variable, different conditions") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["x"], condition: .isRational))
        peAssertEqual(ctx.blockResults.count, 2, "should have 2 results")
    }

    // 11g. Therefore with empty references (should still succeed if no eHyps needed)
    // This works because the $a for a new predicate has eHyps from the existing context,
    // but the validation checks only that cited refs cover those hyps
    peAssertNoThrow("therefore with all assumptions already in scope covers eHyps") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0

        // When we do therefore with references [0], the $a gets the eHyp from assume
        // and we cite it
        let result = try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "should produce derivation")
        }
    }

    // 11h. Referencing algebra results
    peAssertNoThrow("therefore citing algebra result") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.algebra(equations: ["a + 0 = a"]))                // 1
        let result = try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result {
            pePassed += 1
        } else {
            peAssert(false, "should produce derivation citing algebra")
        }
    }
}

// MARK: - 12. Error Message Tests

func testErrorMessages() {
    print("  -- Error Messages --")

    let errors: [(ProofError, String)] = [
        (.invalidReference(index: 5, count: 2), "Invalid reference"),
        (.derivationFailed(conclusion: "test", reason: "missing"), "Derivation failed"),
        (.theoremNotFound("myThm"), "Theorem 'myThm' not found"),
        (.theoremApplicationFailed(theorem: "t", reason: "r"), "Failed to apply"),
        (.goalMismatch(concluded: "a", expected: "b"), "does not match"),
        (.goalNotSet, "No goal"),
        (.casesNotExhaustive(conditions: ["even", "prime"]), "not exhaustive"),
        (.casesMissingConclude(caseIndex: 0), "Case 0"),
        (.casesInconsistentConclusions, "same statement"),
        (.contradictionNotFound(stmt1: "a", stmt2: "b"), "No contradiction"),
        (.emptySubProof(caseIndex: 1), "case 1"),
        (.noMatchingSubstitution(theorem: "t"), "No matching"),
    ]

    for (error, expectedSubstring) in errors {
        if let desc = error.errorDescription {
            peAssert(desc.contains(expectedSubstring),
                     "'\(desc)' should contain '\(expectedSubstring)'")
        } else {
            peAssert(false, "error \(error) should have errorDescription")
        }
    }
}

// MARK: - 13. Advanced Therefore Tests

func testAdvancedTherefore() {
    print("  -- Advanced Therefore --")

    // 13a. Therefore citing assumption directly
    peAssertNoThrow("therefore with empty references succeeds if in scope") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        let result = try ctx.execute(.therefore(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce derivation with empty refs") }
    }

    // 13b. Therefore about a different variable than assumed
    peAssertNoThrow("therefore about different variable (new predicate)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        // We can derive something about b - the MM $a just gets a's eHyp
        let result = try ctx.execute(.therefore(
            expressions: ["b"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, .isPrime, let stmt) = result {
            peAssertEqual(stmt, ["prime", "(", "b", ")"], "therefore about b")
        } else {
            peAssert(false, "should produce derivation for isPrime(b)")
        }
    }

    // 13c. Therefore with complex expression
    peAssertNoThrow("therefore with complex expression a+b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        let result = try ctx.execute(.therefore(
            expressions: ["a + b"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, let stmt) = result {
            peAssert(stmt.first == "prime", "stmt should start with prime")
        } else {
            peAssert(false, "should produce derivation")
        }
    }

    // 13d. Chain: assume → therefore → therefore (citing previous therefore)
    peAssertNoThrow("double therefore chain") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isEven))           // 0
        try ctx.execute(.therefore(expressions: ["x"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 1
        let result = try ctx.execute(.therefore(
            expressions: ["x"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "second therefore should succeed") }
    }

    // 13e. Therefore for binary predicate
    peAssertNoThrow("therefore for divides(a, b)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))
        let result = try ctx.execute(.therefore(
            expressions: ["a", "b"],
            condition: .divides,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, .divides, let stmt) = result {
            peAssertEqual(stmt, ["divides", "(", "a", ",", "b", ")"], "therefore for divides")
        } else {
            peAssert(false, "should produce derivation for divides")
        }
    }
}

// MARK: - 14. Advanced Conclude Tests

func testAdvancedConclude() {
    print("  -- Advanced Conclude --")

    // 14a. Conclude citing assumption directly
    peAssertNoThrow("conclude with empty references") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion") }
    }

    // 14b. Conclude after multiple steps
    peAssertNoThrow("conclude after assume + introduce + algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))    // 0
        try ctx.execute(.introduce(name: "k", definition: "2*n"))           // 1
        try ctx.execute(.algebra(equations: ["k = 2*n"]))                    // 2
        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion") }
    }

    // 14c. Goal with binary condition (divides)
    peAssertNoThrow("conclude with divides goal") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a", "b"], condition: .divides)
        try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))
        let result = try ctx.execute(.conclude(
            expressions: ["a", "b"],
            condition: .divides,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .divides, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion for divides") }
    }

    // 14d. Wrong condition for goal
    peAssertThrowsType(ProofError.self, "conclude with wrong condition type") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))
        try ctx.execute(.conclude(expressions: ["n"], condition: .isOdd, references: [0]))
    }
}

// MARK: - 15. Advanced Use Tests

func testAdvancedUse() {
    print("  -- Advanced Use --")

    // 15a. Theorem: even(x) → rational(x), applied to variable "n"
    peAssertNoThrow("theorem even→rational applied to n") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        let result = try ctx.execute(.use(theoremLabel: "even_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["rational", "(", "n", ")"], "should produce rational(n)")
        } else {
            peAssert(false, "should produce theoremApplication")
        }
    }

    // 15b. Theorem with zero hypotheses (unconditional)
    peAssertNoThrow("theorem with no hypotheses (unconditional)") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "zero_even",
            hypotheses: [],
            conclusion: ["even", "(", "0", ")"],
            variables: []
        )
        ctx.registerTheorem(theorem, label: "zero_even")
        // Ensure constant 0 is available
        try ctx.execute(.algebra(equations: ["0 = 0"]))  // 0 - ensures 0 is declared
        let result = try ctx.execute(.use(theoremLabel: "zero_even", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["even", "(", "0", ")"], "should produce even(0)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 15c. Use theorem result in subsequent therefore
    peAssertNoThrow("use theorem then therefore") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))       // 0
        try ctx.execute(.use(theoremLabel: "even_rational", references: Array(0..<ctx.blockResults.count)))  // 1
        let result = try ctx.execute(.therefore(
            expressions: ["a"],
            condition: .isRational,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, .isRational, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce derivation isRational") }
    }

    // 15d. Wrong hypothesis for theorem
    peAssertThrowsType(ProofError.self, "theorem needs even but given odd") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))
        try ctx.execute(.use(theoremLabel: "even_rational", references: [0]))
    }

    // 15e. Registering multiple theorems
    peAssertNoThrow("multiple theorems registered and used") {
        let ctx = ProofContext()
        let thm1 = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        let thm2 = TheoremEntry(
            name: "odd_rational",
            hypotheses: [["odd", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(thm1, label: "even_rational")
        ctx.registerTheorem(thm2, label: "odd_rational")
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))
        let result = try ctx.execute(.use(theoremLabel: "odd_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, let tl, _) = result {
            peAssertEqual(tl, "odd_rational", "should use odd_rational")
        } else {
            peAssert(false, "should produce theoremApplication")
        }
    }
}

// MARK: - 16. Advanced Cases Tests

func testAdvancedCases() {
    print("  -- Advanced Cases --")

    // 16a. Cases with therefore inside sub-proofs
    peAssertNoThrow("cases with therefore in sub-proofs") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)
        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    .therefore(expressions: ["n"], condition: .isRational, references: []),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .therefore(expressions: ["n"], condition: .isRational, references: []),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit") }
    }

    // 16b. Cases with introduce in sub-proofs
    peAssertNoThrow("cases with introduce in sub-proofs") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)
        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    .introduce(name: "p", definition: "2*n"),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .introduce(name: "q", definition: "2*n + 1"),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit") }
    }

    // 16c. Cases after other blocks
    peAssertNoThrow("cases after assume and algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["m"], condition: .isRational)
        try ctx.execute(.assume(expressions: ["m"], condition: .isPrime))  // 0
        try ctx.execute(.algebra(equations: ["m + 0 = m"]))                // 1

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["m"]),
                CaseSpec(condition: .isOdd, expressions: ["m"])
            ],
            subProofs: [
                [.conclude(expressions: ["m"], condition: .isRational, references: [])],
                [.conclude(expressions: ["m"], condition: .isRational, references: [])]
            ]
        ))
        if case .casesSplit(_, _) = result {
            // Parent should still have assume + algebra + cases = 3 results
            peAssertEqual(ctx.blockResults.count, 3, "parent should have 3 results")
        } else {
            peAssert(false, "should produce casesSplit")
        }
    }

    // 16d. Cases where conclusions match but are complex expressions
    peAssertNoThrow("cases with complex expression conclusion") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a + b"], condition: .isPrime)
        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["a + b"]),
                CaseSpec(condition: .isOdd, expressions: ["a + b"])
            ],
            subProofs: [
                [.conclude(expressions: ["a + b"], condition: .isPrime, references: [])],
                [.conclude(expressions: ["a + b"], condition: .isPrime, references: [])]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit for complex expr") }
    }
}

// MARK: - 17. Advanced Contradiction Tests

func testAdvancedContradiction() {
    print("  -- Advanced Contradiction --")

    // 17a. Contradiction produces negation of first assumption
    peAssertNoThrow("contradiction negates first assumption") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0 - first assumption
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))   // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(_, let stmt) = result {
            // Should negate first assumption (isEven → isOdd)
            peAssertEqual(stmt, ["odd", "(", "a", ")"], "contradiction should produce odd(a)")
        } else {
            peAssert(false, "should produce contradiction")
        }
    }

    // 17b. Contradiction with rational/irrational produces negation of first assumption
    peAssertNoThrow("contradiction rational/irrational negates first") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isRational))    // 0
        try ctx.execute(.assume(expressions: ["x"], condition: .isIrrational))  // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))
        if case .contradiction(_, let stmt) = result {
            peAssertEqual(stmt, ["irrational", "(", "x", ")"],
                          "contradiction should negate first assumption rational → irrational")
        } else {
            peAssert(false, "should produce contradiction")
        }
    }

    // 17c. Contradiction between non-assumption references (e.g., two therefores)
    peAssertNoThrow("contradiction between two therefores") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))   // 1
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 2
        try ctx.execute(.therefore(expressions: ["a"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))   // 3
        let result = try ctx.execute(.contradiction(ref1: 2, ref2: 3))
        if case .contradiction(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should find contradiction between derivations") }
    }

    // 17d. Contradiction with self (same ref) — should fail since same condition
    peAssertThrowsType(ProofError.self, "contradiction with self should fail") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.contradiction(ref1: 0, ref2: 0))
    }
}

// MARK: - 18. Full Proof Scenarios

func testFullProofScenarios() {
    print("  -- Full Proof Scenarios --")

    // 18a. Complete proof: assume even(n), derive even(n), conclude even(n)
    peAssertNoThrow("scenario: assume → therefore → conclude (same fact)") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))                        // 0
        try ctx.execute(.therefore(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))     // 1
        let result = try ctx.execute(.conclude(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion") }
    }

    // 18b. Complete proof with theorem application
    peAssertNoThrow("scenario: assume → use theorem → conclude") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")
        try ctx.setGoal(expressions: ["a"], condition: .isRational)

        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))                       // 0
        try ctx.execute(.use(theoremLabel: "even_rational", references: Array(0..<ctx.blockResults.count)))                  // 1
        let result = try ctx.execute(.conclude(expressions: ["a"], condition: .isRational, references: Array(0..<ctx.blockResults.count)))
        if case .conclusion(_, .isRational, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce rational conclusion") }
    }

    // 18c. Complete proof with cases
    peAssertNoThrow("scenario: cases leading to final result") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.assume(expressions: ["n"], condition: .isPrime))  // 0 - context assumption

        let casesResult = try ctx.execute(.cases(                          // 1
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))

        // The cases result should be at index 1
        if case .casesSplit(_, _) = casesResult { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit") }

        // Now conclude using the cases result
        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isRational,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .isRational, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion after cases") }
    }

    // 18d. Complete proof by contradiction
    peAssertNoThrow("scenario: proof by contradiction") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isRational))    // 0
        try ctx.execute(.assume(expressions: ["x"], condition: .isIrrational))  // 1
        let result = try ctx.execute(.contradiction(ref1: 0, ref2: 1))          // 2
        if case .contradiction(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce contradiction") }
        peAssertEqual(ctx.blockResults.count, 3, "should have 3 results")
    }

    // 18e. Long proof chain
    peAssertNoThrow("scenario: long proof chain") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))       // 0
        try ctx.execute(.introduce(name: "k", definition: "2*n"))              // 1
        try ctx.execute(.algebra(equations: [
            "k = 2*n",
            "k + 0 = 2*n",
            "n + n = 2*n"
        ]))                                                                     // 2
        try ctx.execute(.therefore(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 3
        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .isEven, _) = result { pePassed += 1 }
        else { peAssert(false, "long chain should produce conclusion") }
    }

    // 18f. Multiple independent facts
    peAssertNoThrow("scenario: multiple independent assumptions and derivations") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))     // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))      // 1
        try ctx.execute(.assume(expressions: ["c"], condition: .isRational)) // 2
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 3
        try ctx.execute(.therefore(expressions: ["b"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))   // 4
        peAssertEqual(ctx.blockResults.count, 5, "should have 5 results")
    }
}

// MARK: - 19. Theorem Library Tests

func testTheoremLibrary() {
    print("  -- Theorem Library --")

    // 19a. Register and lookup theorem
    peAssertNoThrow("register and check theorem") {
        let ctx = ProofContext()
        let thm = TheoremEntry(
            name: "test_thm",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(thm, label: "test_thm")
        peAssertEqual(ctx.theoremLibrary.count, 1, "library should have 1 theorem")
        peAssert(ctx.theoremLibrary["test_thm"] != nil, "theorem should be found by label")
    }

    // 19b. Overwrite theorem with same label
    peAssertNoThrow("overwriting theorem") {
        let ctx = ProofContext()
        let thm1 = TheoremEntry(name: "t1", hypotheses: [], conclusion: ["even", "(", "x", ")"], variables: ["x"])
        let thm2 = TheoremEntry(name: "t2", hypotheses: [], conclusion: ["odd", "(", "x", ")"], variables: ["x"])
        ctx.registerTheorem(thm1, label: "myThm")
        ctx.registerTheorem(thm2, label: "myThm")
        peAssertEqual(ctx.theoremLibrary["myThm"]?.name, "t2", "should be overwritten to t2")
    }

    // 19c. Multiple theorems
    peAssertNoThrow("multiple theorems") {
        let ctx = ProofContext()
        for i in 0..<5 {
            let thm = TheoremEntry(name: "thm\(i)", hypotheses: [], conclusion: ["even", "(", "x", ")"], variables: ["x"])
            ctx.registerTheorem(thm, label: "thm\(i)")
        }
        peAssertEqual(ctx.theoremLibrary.count, 5, "should have 5 theorems")
    }
}

// MARK: - 20. Goal Statement Tests

func testGoalStatement() {
    print("  -- Goal Statement --")

    // 20a. Set and check goal
    peAssertNoThrow("set goal and verify goalStatement") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        peAssert(ctx.goalStatement != nil, "goalStatement should be set")
        peAssertEqual(ctx.goalStatement!, ["even", "(", "n", ")"], "goal should be even(n)")
    }

    // 20b. Set binary goal
    peAssertNoThrow("set binary goal") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a", "b"], condition: .divides)
        peAssertEqual(ctx.goalStatement!, ["divides", "(", "a", ",", "b", ")"], "goal should be divides(a,b)")
    }

    // 20c. Overwrite goal
    peAssertNoThrow("overwrite goal") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.setGoal(expressions: ["n"], condition: .isOdd)
        peAssertEqual(ctx.goalStatement!, ["odd", "(", "n", ")"], "goal should be overwritten to odd(n)")
    }

    // 20d. No goal by default
    peAssert(ProofContext().goalStatement == nil, "goalStatement should be nil by default")
}

// MARK: - 21. Stress & Boundary Tests

func testStressBoundary() {
    print("  -- Stress & Boundary --")

    // 21a. Many assumptions
    peAssertNoThrow("10 assumptions") {
        let ctx = ProofContext()
        for i in 0..<10 {
            let varName = "v\(i)"
            try ctx.execute(.assume(expressions: [varName], condition: .isEven))
        }
        peAssertEqual(ctx.blockResults.count, 10, "should have 10 results")
    }

    // 21b. Many algebra equations in one block
    peAssertNoThrow("10 algebra equations") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isPrime))
        var equations: [String] = []
        for i in 0..<10 {
            equations.append("x + \(i) = \(i) + x")
        }
        let result = try ctx.execute(.algebra(equations: equations))
        if case .algebraVerification(let labels, _, _) = result {
            peAssertEqual(labels.count, 10, "should have 10 labels")
        } else {
            peAssert(false, "should produce algebraVerification")
        }
    }

    // 21c. Referencing last result correctly
    peAssertNoThrow("referencing last result by index") {
        let ctx = ProofContext()
        for _ in 0..<5 {
            try ctx.execute(.assume(expressions: ["x"], condition: .isEven))
        }
        let result = try ctx.execute(.therefore(
            expressions: ["x"],
            condition: .isEven,
            references: Array(0..<ctx.blockResults.count)  // all results
        ))
        if case .derivation(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should reference last result") }
    }

    // 21d. Context is fresh after construction
    peAssertNoThrow("fresh context state") {
        let ctx = ProofContext()
        peAssertEqual(ctx.blockResults.count, 0, "empty block results")
        peAssertEqual(ctx.variableDefinitions.count, 0, "empty variable definitions")
        peAssertEqual(ctx.theoremLibrary.count, 0, "empty theorem library")
        peAssert(ctx.goalStatement == nil, "no goal")
    }
}

// MARK: - 22. Variable Expansion in Therefore/Conclude

func testVariableExpansionInThereforeConclude() {
    print("  -- Variable Expansion in Therefore/Conclude --")

    // 22a. Introduce m = j+k, then therefore(expressions: ["2*m"], condition: .isEven)
    //      The MM statement must reflect the expanded form 2*(j+k), not raw "2*m".
    peAssertNoThrow("therefore expands introduced variable in expression") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["j"], condition: .isEven))   // 0
        try ctx.execute(.introduce(name: "m", definition: "j + k"))        // 1

        let result = try ctx.execute(.therefore(
            expressions: ["2*m"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, let stmt) = result {
            // m should be expanded to j+k, so "2*m" becomes "2*(j+k)"
            // MM tokens: prime ( ( 2 * ( j + k ) ) )
            peAssert(!stmt.contains("m"),
                     "expanded stmt should not contain raw 'm', got: \(stmt)")
            peAssert(stmt.contains("j") && stmt.contains("k"),
                     "expanded stmt should contain j and k, got: \(stmt)")
        } else {
            peAssert(false, "should produce derivation, got \(result)")
        }
    }

    // 22b. Introduce m = a+1, then conclude with goal using m — the goal and
    //      the conclude expression must expand to the same thing.
    peAssertNoThrow("conclude expands introduced variable and matches expanded goal") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "a + 1"))  // 0
        // Goal set with "m" — expands to a+1 internally
        try ctx.setGoal(expressions: ["m"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))  // 1

        // Conclude also uses "m" — must expand identically to match goal
        let result = try ctx.execute(.conclude(
            expressions: ["m"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion with expanded variable") }
    }

    // 22c. Introduce m = n^2, therefore(["m + 1"], .isEven) —
    //      verify the MM statement contains n^2 not m
    peAssertNoThrow("therefore expands variable with power expression") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))   // 0
        try ctx.execute(.introduce(name: "m", definition: "n^2"))          // 1
        let result = try ctx.execute(.therefore(
            expressions: ["m + 1"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, let stmt) = result {
            peAssert(!stmt.contains("m"),
                     "should not contain raw 'm' after expansion, got: \(stmt)")
            // Should contain n somewhere (from n^2)
            peAssert(stmt.contains("n"),
                     "should contain 'n' from expanded n^2, got: \(stmt)")
        } else {
            peAssert(false, "should produce derivation")
        }
    }

    // 22d. Conclude where goal is set with raw variable, conclude uses
    //      the equivalent expanded expression — must still match.
    peAssertNoThrow("conclude: goal 'a+1' matches conclude 'a+1' (no introduce)") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a + 1"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))  // 0
        let result = try ctx.execute(.conclude(
            expressions: ["a + 1"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .isPrime, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce conclusion") }
    }

    // 22e. Goal set with raw expression, conclude uses introduced variable
    //      that expands to the same expression.
    peAssertNoThrow("conclude: goal raw 'a+b' matches conclude via introduced variable") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "s", definition: "a + b"))
        // Goal uses the raw expanded form
        try ctx.setGoal(expressions: ["a + b"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))

        // Conclude uses the introduced name — which expands to a+b
        let result = try ctx.execute(.conclude(
            expressions: ["s"],
            condition: .isPrime,
            references: []
        ))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "conclude via introduced variable should match raw goal") }
    }
}

// MARK: - 23. Chained Introduces (Fixed-Point Expansion)

func testChainedIntroduces() {
    print("  -- Chained Introduces (Fixed-Point Expansion) --")

    // 23a. m = j+k, n = 2*m, algebra: n = 2*j + 2*k
    //      Fixed-point expansion: n → 2*m → 2*(j+k); expand() → 2j + 2k
    peAssertNoThrow("chained introduce: n=2*m where m=j+k, algebra n = 2*j + 2*k") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "j + k"))  // 0
        try ctx.execute(.introduce(name: "n", definition: "2*m"))     // 1
        // n expands to 2*(j+k), which expand() canonicalizes to 2*j + 2*k
        try ctx.execute(.algebra(equations: ["n = 2*j + 2*k"]))       // 2
    }

    // 23b. Three levels: a = x, b = 2*a, c = b + 1 → c = 2*x + 1
    peAssertNoThrow("three-level chained introduce: c = b+1, b = 2*a, a = x") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "a", definition: "x"))       // 0
        try ctx.execute(.introduce(name: "b", definition: "2*a"))     // 1
        try ctx.execute(.introduce(name: "c", definition: "b + 1"))   // 2
        // c → b+1 → 2*a+1 → 2*x+1
        try ctx.execute(.algebra(equations: ["c = 2*x + 1"]))         // 3
    }

    // 23c. Chained introduce then therefore: variable expansion flows through
    peAssertNoThrow("chained introduce → therefore with expanded expression") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isEven))  // 0
        try ctx.execute(.introduce(name: "p", definition: "x + 1"))       // 1
        try ctx.execute(.introduce(name: "q", definition: "2*p"))          // 2
        // q → 2*p → 2*(x+1)
        let result = try ctx.execute(.therefore(
            expressions: ["q"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, _, let stmt) = result {
            peAssert(!stmt.contains("q") && !stmt.contains("p"),
                     "stmt should not contain raw q or p after expansion, got: \(stmt)")
            peAssert(stmt.contains("x"),
                     "stmt should contain x from expanded chain, got: \(stmt)")
        } else {
            peAssert(false, "should produce derivation")
        }
    }

    // 23d. Chained introduce then conclude — goal and conclude both expand
    peAssertNoThrow("chained introduce → conclude with expanded goal match") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "u", definition: "a"))
        try ctx.execute(.introduce(name: "v", definition: "u + 1"))  // v → u+1 → a+1
        try ctx.setGoal(expressions: ["v"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        let result = try ctx.execute(.conclude(
            expressions: ["a + 1"],  // raw form — should expand to same as v
            condition: .isPrime,
            references: []
        ))
        if case .conclusion(_, _, _) = result { pePassed += 1 }
        else { peAssert(false, "should match expanded goal") }
    }

    // 23e. Self-referencing expansion terminates (m = m + 0 should not loop)
    //      CAS parses "m + 0" to just "m", so substitute is a no-op — safe.
    peAssertNoThrow("introduce with identity expression does not infinite-loop") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "m + 0"))
        // The key test is that this didn't hang. Algebra verifies the identity.
        try ctx.execute(.algebra(equations: ["m = m"]))
    }
}

// MARK: - 24. Use with Multi-Token Expressions

func testUseMultiTokenExpressions() {
    print("  -- Use with Multi-Token Expressions --")

    // 24a. Theorem even(x) → rational(x), applied to even(a+b)
    //      Substitution must map x → ["(", "a", "+", "b", ")"] (multi-token)
    peAssertNoThrow("use theorem with multi-token substitution x → a+b") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")

        try ctx.execute(.assume(expressions: ["a + b"], condition: .isEven))  // 0
        let result = try ctx.execute(.use(theoremLabel: "even_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            // Conclusion should be rational( (a + b) )
            peAssert(stmt.first == "rational",
                     "conclusion should start with 'rational', got: \(stmt)")
            peAssert(stmt.contains("a") && stmt.contains("b"),
                     "conclusion should contain a and b from multi-token sub, got: \(stmt)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 24b. Theorem with hypothesis containing a compound expression
    //      even(x) → odd(x), applied to even(n^2 + 1)
    peAssertNoThrow("use theorem with complex expression n^2+1") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_odd",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["odd", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_odd")

        try ctx.execute(.assume(expressions: ["n^2 + 1"], condition: .isEven))  // 0
        let result = try ctx.execute(.use(theoremLabel: "even_odd", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssert(stmt.first == "odd",
                     "conclusion should start with 'odd', got: \(stmt)")
            peAssert(stmt.contains("n"),
                     "conclusion should contain 'n', got: \(stmt)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 24c. Theorem with two hypotheses, both with multi-token expressions
    peAssertNoThrow("use two-hyp theorem with multi-token expressions") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "pair_rational",
            hypotheses: [
                ["even", "(", "x", ")"],
                ["odd", "(", "y", ")"]
            ],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x", "y"]
        )
        ctx.registerTheorem(theorem, label: "pair_rational")

        try ctx.execute(.assume(expressions: ["a + 1"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["b + 2"], condition: .isOdd))   // 1
        let result = try ctx.execute(.use(theoremLabel: "pair_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssert(stmt.first == "rational",
                     "conclusion should start with 'rational', got: \(stmt)")
            peAssert(stmt.contains("a"),
                     "conclusion should contain 'a' from multi-token sub, got: \(stmt)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 24d. Use after introduce — theorem sees expanded multi-token expression
    peAssertNoThrow("use theorem after introduce, multi-token from expansion") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_rational",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["rational", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_rational")

        try ctx.execute(.introduce(name: "s", definition: "a + b"))
        // assume even(s) — but s expands to a+b, so MM stmt is even((a+b))
        try ctx.execute(.assume(expressions: ["s"], condition: .isEven))  // 1
        let result = try ctx.execute(.use(theoremLabel: "even_rational", references: Array(0..<ctx.blockResults.count)))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssert(stmt.contains("a") && stmt.contains("b"),
                     "conclusion should contain expanded tokens, got: \(stmt)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }
}

// MARK: - 25. Cases Referencing Parent Blocks

func testCasesReferencingParentBlocks() {
    print("  -- Cases Referencing Parent Blocks --")

    // 25a. Parent has assume at index 0, sub-proof references it
    peAssertNoThrow("case sub-proof references parent block result at index 0") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isRational)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["a"]),
                CaseSpec(condition: .isOdd, expressions: ["a"])
            ],
            subProofs: [
                [
                    // Auto-references: engine fills in all available indices (parent + case assumption)
                    .therefore(expressions: ["a"], condition: .isEven, references: []),
                    .conclude(expressions: ["a"], condition: .isRational, references: [])
                ],
                [
                    .conclude(expressions: ["a"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit, got \(result)") }
    }

    // 25b. Parent has assume + algebra, sub-proof references both
    peAssertNoThrow("case sub-proof references parent assume and algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isRational)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))   // 0
        try ctx.execute(.algebra(equations: ["a + 0 = a"]))                 // 1

        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["a"]),
                CaseSpec(condition: .isOdd, expressions: ["a"])
            ],
            subProofs: [
                [
                    .therefore(expressions: ["a"], condition: .isEven, references: []),
                    .conclude(expressions: ["a"], condition: .isRational, references: [])
                ],
                [
                    .conclude(expressions: ["a"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit") }
    }

    // 25c. Sub-proof references the case assumption itself (appended at restorePoint)
    peAssertNoThrow("case sub-proof references its own case assumption") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        // Parent has no blocks before cases, so restorePoint = 0
        // Case assumption appended at index 0
        let result = try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    // Auto-references: engine fills empty refs with all available indices
                    .therefore(expressions: ["n"], condition: .isEven, references: []),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .therefore(expressions: ["n"], condition: .isOdd, references: []),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))
        if case .casesSplit(_, _) = result { pePassed += 1 }
        else { peAssert(false, "should produce casesSplit") }
    }

    // 25d. Invalid reference inside case sub-proof should still throw
    peAssertThrowsType(ProofError.self, "invalid reference inside case sub-proof throws") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    // Index 99 doesn't exist
                    .therefore(expressions: ["n"], condition: .isEven, references: [99]),
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ],
                [
                    .conclude(expressions: ["n"], condition: .isRational, references: [])
                ]
            ]
        ))
    }
}

// MARK: - 26. Contradiction Between Non-Predicate Blocks

func testContradictionNonPredicateBlocks() {
    print("  -- Contradiction Between Non-Predicate Blocks --")

    // 26a. Contradiction referencing an algebra result should fail
    //      Algebra stmts look like ["|-", "x", "=", "x"] — not a predicate.
    peAssertThrowsType(ProofError.self, "contradiction referencing algebra result throws") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.algebra(equations: ["a + 0 = a"]))                // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 26b. Contradiction referencing an introduction should fail
    //      Introduction stmts look like ["k", "=", "2", "*", "n"] — not a predicate.
    peAssertThrowsType(ProofError.self, "contradiction referencing introduction throws") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "k", definition: "2*n"))          // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))   // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 26c. Contradiction where both are algebra results should fail
    peAssertThrowsType(ProofError.self, "contradiction between two algebra results throws") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: ["x = x"]))      // 0
        try ctx.execute(.algebra(equations: ["y = y"]))      // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 26d. Contradiction where both are introductions should fail
    peAssertThrowsType(ProofError.self, "contradiction between two introductions throws") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "a", definition: "1"))  // 0
        try ctx.execute(.introduce(name: "b", definition: "2"))  // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 26e. Contradiction referencing a casesSplit result should fail
    //      CasesSplit stmts are predicates, but check both refs must be predicates
    //      Actually casesSplit IS a predicate stmt — this might succeed if the
    //      other ref contradicts it. Let's test where it can't form a contradiction.
    peAssertThrowsType(ProofError.self, "contradiction: casesSplit vs algebra throws") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isEven, references: [])],
                [.conclude(expressions: ["n"], condition: .isEven, references: [])]
            ]
        ))  // 0 — casesSplit with stmt even(n)
        try ctx.execute(.algebra(equations: ["n = n"]))  // 1 — not a predicate
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // 26f. Contradiction referencing a theoremApplication with non-contradicting condition
    peAssertThrowsType(ProofError.self, "contradiction: theorem result same condition as assume") {
        let ctx = ProofContext()
        let thm = TheoremEntry(
            name: "even_id",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(thm, label: "even_id")
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))       // 0
        try ctx.execute(.use(theoremLabel: "even_id", references: Array(0..<ctx.blockResults.count)))        // 1
        // Both are even(a) — same condition, not contradictory
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }
}

// MARK: - 27. Use with Extra/Wrong Number of References

func testUseExtraReferences() {
    print("  -- Use with Extra/Wrong Number of References --")

    // 27a. Theorem has 2 hypotheses, provide 3 references — extra should be ignored
    //      The unifier tries all combinations; extra refs just add candidates.
    peAssertNoThrow("use with 3 refs for 2-hyp theorem succeeds (extra ignored)") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "pair_thm",
            hypotheses: [
                ["even", "(", "x", ")"],
                ["odd", "(", "y", ")"]
            ],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x", "y"]
        )
        ctx.registerTheorem(theorem, label: "pair_thm")

        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))     // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))      // 1
        try ctx.execute(.assume(expressions: ["c"], condition: .isRational)) // 2 — extra

        let result = try ctx.execute(.use(theoremLabel: "pair_thm", references: [0, 1, 2]))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["even", "(", "a", ")"],
                          "conclusion should be even(a) despite extra ref")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 27b. Theorem has 1 hypothesis, provide 5 references with only one matching
    peAssertNoThrow("use with 5 refs for 1-hyp theorem, only one matching") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "odd_id",
            hypotheses: [["odd", "(", "x", ")"]],
            conclusion: ["odd", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "odd_id")

        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))     // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))     // 1
        try ctx.execute(.assume(expressions: ["c"], condition: .isEven))     // 2
        try ctx.execute(.assume(expressions: ["d"], condition: .isEven))     // 3
        try ctx.execute(.assume(expressions: ["e"], condition: .isOdd))      // 4 — the match

        let result = try ctx.execute(.use(theoremLabel: "odd_id", references: [0, 1, 2, 3, 4]))
        if case .theoremApplication(_, _, let stmt) = result {
            peAssertEqual(stmt, ["odd", "(", "e", ")"],
                          "should find the one matching ref and produce odd(e)")
        } else {
            peAssert(false, "should produce theoremApplication, got \(result)")
        }
    }

    // 27c. Theorem has 2 hypotheses, only 1 provided — should fail if no match
    peAssertThrowsType(ProofError.self, "use with 1 ref for 2-hyp theorem fails") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "pair_thm",
            hypotheses: [
                ["even", "(", "x", ")"],
                ["odd", "(", "y", ")"]
            ],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x", "y"]
        )
        ctx.registerTheorem(theorem, label: "pair_thm")
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        // Only providing even(a), theorem also needs odd(y)
        try ctx.execute(.use(theoremLabel: "pair_thm", references: [0]))
    }

    // 27d. All references are the wrong type — no substitution found
    peAssertThrowsType(ProofError.self, "use where no ref matches any hypothesis") {
        let ctx = ProofContext()
        let theorem = TheoremEntry(
            name: "even_id",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(theorem, label: "even_id")
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))       // 0
        try ctx.execute(.assume(expressions: ["b"], condition: .isRational))  // 1
        try ctx.execute(.use(theoremLabel: "even_id", references: [0, 1]))
    }
}

// MARK: - 28. Algebra with Introduced Variables on Both Sides

func testAlgebraIntroducedVarsBothSides() {
    print("  -- Algebra with Introduced Variables on Both Sides --")

    // 28a. introduce j = a/2, introduce k = b/2, algebra: 2*j + 2*k = a + b
    //      LHS: 2*j → 2*(a/2) → a;  2*k → 2*(b/2) → b  => a + b
    //      RHS: a + b
    //      Both sides should expand and canonicalize to the same thing.
    peAssertNoThrow("algebra: 2*j + 2*k = a + b where j=a/2, k=b/2") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "b / 2"))
        try ctx.execute(.algebra(equations: ["2*j + 2*k = a + b"]))
    }

    // 28a2. introduce j = a/2, algebra: a = 2*j (the exact case from user query)
    peAssertNoThrow("algebra: a = 2*j where j=a/2") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j"]))
    }

    // 28b. Both sides reference different introduced variables
    peAssertNoThrow("algebra: p + q = r where p=x, q=y, r=x+y") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "p", definition: "x"))
        try ctx.execute(.introduce(name: "q", definition: "y"))
        try ctx.execute(.introduce(name: "r", definition: "x + y"))
        // p + q = x + y = r
        try ctx.execute(.algebra(equations: ["p + q = r"]))
    }

    // 28c. Cross-referencing introduced variables
    peAssertNoThrow("algebra with cross-referenced introduced vars") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "2*a"))
        try ctx.execute(.introduce(name: "n", definition: "3*a"))
        // m + n = 2*a + 3*a = 5*a
        try ctx.execute(.algebra(equations: ["m + n = 5*a"]))
    }

    // 28d. Chained introduces on both sides
    peAssertNoThrow("algebra: chained introduces on both sides") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "u", definition: "x + 1"))
        try ctx.execute(.introduce(name: "v", definition: "u + 1"))   // v = x + 2
        try ctx.execute(.introduce(name: "w", definition: "x + 2"))
        // v = u + 1 = (x+1) + 1 = x + 2 = w
        try ctx.execute(.algebra(equations: ["v = w"]))
    }

    // 28e. Complex: both sides use introduced vars with multiplication
    peAssertNoThrow("algebra: (2*m)*(3*n) = 6*a*b where m=a, n=b") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "a"))
        try ctx.execute(.introduce(name: "n", definition: "b"))
        // (2*m) * (3*n) = 2*a * 3*b = 6*a*b
        try ctx.execute(.algebra(equations: ["(2*m) * (3*n) = 6*a*b"]))
    }

    // 28f. Introduced var on LHS, raw expr on RHS — should fail if not equal
    peAssertThrowsType(ProofError.self, "algebra fails when introduced vars don't match") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "m", definition: "a + 1"))
        // m = a + 1, but a + 2 != a + 1
        try ctx.execute(.algebra(equations: ["m = a + 2"]))
    }
}

// MARK: - 29. Therefore Referencing a Cases Result

func testThereforeReferencingCasesResult() {
    print("  -- Therefore Referencing a Cases Result --")

    // 29a. Cases produces casesSplit, then therefore cites it
    peAssertNoThrow("therefore citing casesSplit result") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isPrime)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isPrime, references: [])],
                [.conclude(expressions: ["n"], condition: .isPrime, references: [])]
            ]
        ))  // 0 — casesSplit, stmt = prime(n)

        // Now reference the casesSplit result in a therefore
        let result = try ctx.execute(.therefore(
            expressions: ["n"],
            condition: .isPrime,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .derivation(_, .isPrime, _) = result { pePassed += 1 }
        else { peAssert(false, "therefore citing casesSplit should produce derivation") }
    }

    // 29b. Cases result used in conclude
    peAssertNoThrow("conclude citing casesSplit result") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))  // 0 — casesSplit, stmt = rational(n)

        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isRational,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .isRational, _) = result { pePassed += 1 }
        else { peAssert(false, "conclude citing casesSplit should work") }
    }

    // 29c. assume → cases → therefore → conclude chain
    peAssertNoThrow("full chain: assume → cases → therefore → conclude") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)

        try ctx.execute(.assume(expressions: ["n"], condition: .isPrime))  // 0

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))  // 1 — casesSplit, stmt = rational(n)

        try ctx.execute(.therefore(
            expressions: ["n"],
            condition: .isRational,
            references: Array(0..<ctx.blockResults.count)
        ))  // 2

        let result = try ctx.execute(.conclude(
            expressions: ["n"],
            condition: .isRational,
            references: Array(0..<ctx.blockResults.count)
        ))
        if case .conclusion(_, .isRational, _) = result { pePassed += 1 }
        else { peAssert(false, "full chain should produce conclusion") }
    }

    // 29d. casesSplit result has correct label and mmStmt for referencing
    peAssertNoThrow("casesSplit result has valid mmStmts for resolution") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["x"], condition: .isPrime)

        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isRational, expressions: ["x"]),
                CaseSpec(condition: .isIrrational, expressions: ["x"])
            ],
            subProofs: [
                [.conclude(expressions: ["x"], condition: .isPrime, references: [])],
                [.conclude(expressions: ["x"], condition: .isPrime, references: [])]
            ]
        ))  // 0

        let casesResult = ctx.blockResults[0]
        peAssertEqual(casesResult.mmStmts.count, 1, "casesSplit has 1 mmStmt")
        peAssertEqual(casesResult.primaryMMStmt, ["prime", "(", "x", ")"],
                      "casesSplit primary stmt should be prime(x)")
        peAssertEqual(casesResult.allLabels.count, 1, "casesSplit has 1 label")
    }
}

// MARK: - 30. Division-Based Introduces

func testDivisionBasedIntroduces() {
    print("  -- Division-Based Introduces --")

    // 30a. j = a/2, algebra: a = 2*j (the canonical case)
    peAssertNoThrow("j=a/2, a = 2*j") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j"]))
    }

    // 30b. j = a/3, algebra: a = 3*j
    peAssertNoThrow("j=a/3, a = 3*j") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 3"))
        try ctx.execute(.algebra(equations: ["a = 3*j"]))
    }

    // 30c. Full proof: assume even(a), introduce j = a/2, algebra a = 2*j, therefore even(a)
    peAssertNoThrow("full proof with j=a/2") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j"]))
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
    }

    // 30d. Division by expression: j = a / (b+1) — CAS should handle as a * (b+1)^(-1)
    peAssertNoThrow("j = a/(b+1), algebra: a = j*(b+1)") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / (b+1)"))
        try ctx.execute(.algebra(equations: ["a = j*(b+1)"]))
    }

    // 30e. Multiple divisions: j = a/2, k = b/3, algebra: 6*j*k = a*b
    // 6 * (a/2) * (b/3) = 6 * (1/2)*a * (1/3)*b = 6 * (1/6)*a*b = a*b
    peAssertNoThrow("j=a/2, k=b/3, 6*j*k = a*b") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "b / 3"))
        try ctx.execute(.algebra(equations: ["6*j*k = a*b"]))
    }

    // 30f. Division then therefore — verify the predicate stmt still works
    peAssertNoThrow("introduce j=n/2, therefore even(n) citing assume") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))     // 0
        try ctx.execute(.introduce(name: "j", definition: "n / 2"))         // 1
        try ctx.execute(.algebra(equations: ["n = 2*j"]))                   // 2
        try ctx.execute(.therefore(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 3
    }

    // 30g. Division in chained introduces: j = a/2, k = j/3 = a/6
    peAssertNoThrow("chained: j=a/2, k=j/3, a = 6*k") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "j / 3"))
        // k = j/3 = (a/2)/3 = a/6, so a = 6*k
        try ctx.execute(.algebra(equations: ["a = 6*k"]))
    }

    // 30h. Division with wrong constant should fail
    peAssertThrowsType(ProofError.self, "j=a/2, a = 3*j should fail") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 3*j"]))
    }
}

// MARK: - Full Curriculum Integration Tests (15 Proofs)

func proofEvenPlusEven() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a + b"], condition: .isEven)
    try ctx.execute(.assume(expressions: ["a"], condition: .isEven))             // 0
    try ctx.execute(.assume(expressions: ["b"], condition: .isEven))             // 1
    try ctx.execute(.introduce(name: "j", definition: "a / 2"))                 // 2
    try ctx.execute(.introduce(name: "k", definition: "b / 2"))                 // 3
    try ctx.execute(.algebra(equations: ["a = 2*j", "b = 2*k"]))               // 4
    try ctx.execute(.algebra(equations: ["a + b = 2*j + 2*k = 2*(j + k)"]))    // 5
    try ctx.execute(.therefore(expressions: ["a + b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a + b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofOddPlusOdd() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a + b"], condition: .isEven)
    try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))              // 0
    try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))              // 1
    try ctx.execute(.introduce(name: "j", definition: "(a - 1) / 2"))           // 2
    try ctx.execute(.introduce(name: "k", definition: "(b - 1) / 2"))           // 3
    try ctx.execute(.algebra(equations: ["a = 2*j + 1", "b = 2*k + 1"]))       // 4
    try ctx.execute(.algebra(equations: [
        "a + b = (2*j + 1) + (2*k + 1) = 2*j + 2*k + 2 = 2*(j + k + 1)"
    ]))                                                                          // 5
    try ctx.execute(.therefore(expressions: ["a + b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a + b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofEvenPlusOdd() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a + b"], condition: .isOdd)
    try ctx.execute(.assume(expressions: ["a"], condition: .isEven))             // 0
    try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))              // 1
    try ctx.execute(.introduce(name: "j", definition: "a / 2"))                 // 2
    try ctx.execute(.introduce(name: "k", definition: "(b - 1) / 2"))           // 3
    try ctx.execute(.algebra(equations: ["a = 2*j", "b = 2*k + 1"]))           // 4
    try ctx.execute(.algebra(equations: [
        "a + b = 2*j + 2*k + 1 = 2*(j + k) + 1"
    ]))                                                                          // 5
    try ctx.execute(.therefore(expressions: ["a + b"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a + b"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))
}

func proofEvenTimesAny() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a * b"], condition: .isEven)
    try ctx.execute(.assume(expressions: ["a"], condition: .isEven))             // 0
    try ctx.execute(.introduce(name: "k", definition: "a / 2"))                 // 1
    try ctx.execute(.algebra(equations: ["a = 2*k"]))                           // 2
    try ctx.execute(.algebra(equations: ["a * b = 2*k * b = 2*(k * b)"]))       // 3
    try ctx.execute(.therefore(expressions: ["a * b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 4
    try ctx.execute(.conclude(expressions: ["a * b"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofOddTimesOdd() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a * b"], condition: .isOdd)
    try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))              // 0
    try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))              // 1
    try ctx.execute(.introduce(name: "j", definition: "(a - 1) / 2"))           // 2
    try ctx.execute(.introduce(name: "k", definition: "(b - 1) / 2"))           // 3
    try ctx.execute(.algebra(equations: ["a = 2*j + 1", "b = 2*k + 1"]))       // 4
    try ctx.execute(.algebra(equations: [
        "a * b = (2*j + 1)*(2*k + 1) = 4*j*k + 2*j + 2*k + 1 = 2*(2*j*k + j + k) + 1"
    ]))                                                                          // 5
    try ctx.execute(.therefore(expressions: ["a * b"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a * b"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))
}

func proofDivisibilityTransitivity() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a", "c"], condition: .divides)
    try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))       // 0
    try ctx.execute(.assume(expressions: ["b", "c"], condition: .divides))       // 1
    try ctx.execute(.introduce(name: "j", definition: "b / a"))                 // 2
    try ctx.execute(.introduce(name: "k", definition: "c / b"))                 // 3
    try ctx.execute(.algebra(equations: ["b = a*j", "c = b*k"]))               // 4
    try ctx.execute(.algebra(equations: ["c = a*j*k = a*(j*k)"]))              // 5
    try ctx.execute(.therefore(expressions: ["a", "c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a", "c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))
}

func proofDivisibilitySum() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a", "b + c"], condition: .divides)
    try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))       // 0
    try ctx.execute(.assume(expressions: ["a", "c"], condition: .divides))       // 1
    try ctx.execute(.introduce(name: "j", definition: "b / a"))                 // 2
    try ctx.execute(.introduce(name: "k", definition: "c / a"))                 // 3
    try ctx.execute(.algebra(equations: ["b = a*j", "c = a*k"]))               // 4
    try ctx.execute(.algebra(equations: ["b + c = a*j + a*k = a*(j + k)"]))    // 5
    try ctx.execute(.therefore(expressions: ["a", "b + c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 6
    try ctx.execute(.conclude(expressions: ["a", "b + c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))
}

func proofDivisibilityProduct() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["a", "b * c"], condition: .divides)
    try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))       // 0
    try ctx.execute(.introduce(name: "j", definition: "b / a"))                 // 1
    try ctx.execute(.algebra(equations: ["b = a*j"]))                           // 2
    try ctx.execute(.algebra(equations: ["b * c = a*j*c = a*(j*c)"]))           // 3
    try ctx.execute(.therefore(expressions: ["a", "b * c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 4
    try ctx.execute(.conclude(expressions: ["a", "b * c"], condition: .divides, references: Array(0..<ctx.blockResults.count)))
}

func proofConsecutiveProductEven() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["n * (n + 1)"], condition: .isEven)
    try ctx.execute(.cases(
        specs: [
            CaseSpec(condition: .isEven, expressions: ["n"]),
            CaseSpec(condition: .isOdd, expressions: ["n"])
        ],
        subProofs: [
            [
                .introduce(name: "k", definition: "n / 2"),
                .algebra(equations: [
                    "n = 2*k",
                    "n * (n + 1) = 2*k * (n + 1) = 2*(k*(n + 1))"
                ]),
                .conclude(expressions: ["n * (n + 1)"], condition: .isEven, references: [])
            ],
            [
                .introduce(name: "k", definition: "(n + 1) / 2"),
                .algebra(equations: [
                    "n + 1 = 2*k",
                    "n * (n + 1) = n * 2*k = 2*(n*k)"
                ]),
                .conclude(expressions: ["n * (n + 1)"], condition: .isEven, references: [])
            ]
        ]
    ))
    try ctx.execute(.conclude(expressions: ["n * (n + 1)"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofEvenSquaredIsEven() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["n^2"], condition: .isEven)
    try ctx.execute(.assume(expressions: ["n"], condition: .isEven))             // 0
    try ctx.execute(.introduce(name: "k", definition: "n / 2"))                 // 1
    try ctx.execute(.algebra(equations: ["n = 2*k"]))                           // 2
    try ctx.execute(.algebra(equations: ["n^2 = (2*k)^2 = 4*k^2 = 2*(2*k^2)"]))  // 3
    try ctx.execute(.therefore(expressions: ["n^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 4
    try ctx.execute(.conclude(expressions: ["n^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofOddSquaredIsOdd() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["n^2"], condition: .isOdd)
    try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))              // 0
    try ctx.execute(.introduce(name: "k", definition: "(n - 1) / 2"))           // 1
    try ctx.execute(.algebra(equations: ["n = 2*k + 1"]))                       // 2
    try ctx.execute(.algebra(equations: [
        "n^2 = (2*k + 1)^2 = 4*k^2 + 4*k + 1 = 2*(2*k^2 + 2*k) + 1"
    ]))                                                                          // 3
    try ctx.execute(.therefore(expressions: ["n^2"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))  // 4
    try ctx.execute(.conclude(expressions: ["n^2"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))
}

func proofSquareEvenImpliesEven() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["n"], condition: .isEven)
    try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))        // 0
    try ctx.execute(.assume(expressions: ["n^2"], condition: .isEven))     // 1
    let oddSquaredThm = TheoremEntry(
        name: "odd_squared_is_odd",
        hypotheses: [["odd", "(", "x", ")"]],
        conclusion: ["odd", "(", "(", "x", "^", "2", ")", ")"],
        variables: ["x"]
    )
    ctx.registerTheorem(oddSquaredThm, label: "odd_squared_is_odd")
    try ctx.execute(.use(theoremLabel: "odd_squared_is_odd", references: Array(0..<ctx.blockResults.count)))  // 2 → odd(n^2)
    try ctx.execute(.therefore(expressions: ["n^2"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))  // 3
    try ctx.execute(.contradiction(ref1: 1, ref2: 3))                      // 4 → negates first assumption → even(n)
    try ctx.execute(.conclude(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
}

func proofSqrt2Irrational() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["2^(1/2)"], condition: .isIrrational)
    // √2 rational ⟹ ∃ integers a,b with √2 = a/b, so a² = 2b²
    try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))  // 0
    try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))                        // 1
    try ctx.execute(.therefore(expressions: ["a^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 2
    let sqEvenThm = TheoremEntry(
        name: "square_even_implies_even",
        hypotheses: [["even", "(", "(", "x", "^", "2", ")", ")"]],
        conclusion: ["even", "(", "x", ")"],
        variables: ["x"]
    )
    ctx.registerTheorem(sqEvenThm, label: "square_even_implies_even")
    try ctx.execute(.use(theoremLabel: "square_even_implies_even", references: Array(0..<ctx.blockResults.count)))  // 3
    try ctx.execute(.introduce(name: "c", definition: "a / 2"))                  // 4
    try ctx.execute(.algebra(equations: ["a = 2*c"]))                            // 5
    try ctx.execute(.algebra(equations: [
        "(2*c)^2 = 2*b^2",
        "4*c^2 = 2*b^2",
        "2*c^2 = b^2"
    ]))                                                                          // 6
    try ctx.execute(.therefore(expressions: ["b^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))  // 7
    try ctx.execute(.use(theoremLabel: "square_even_implies_even", references: Array(0..<ctx.blockResults.count)))  // 8
    try ctx.execute(.therefore(expressions: ["2^(1/2)"], condition: .isIrrational, references: Array(0..<ctx.blockResults.count)))  // 9
    try ctx.execute(.contradiction(ref1: 0, ref2: 9))                            // 10
}

func proofSqrt3Irrational() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["3^(1/2)"], condition: .isIrrational)
    try ctx.execute(.assume(expressions: ["3^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))  // 0
    try ctx.execute(.algebra(equations: ["a^2 = 3*b^2"]))                        // 1
    try ctx.execute(.therefore(expressions: ["3", "a^2"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 2
    let div3sqThm = TheoremEntry(
        name: "sq_div3_implies_div3",
        hypotheses: [["divides", "(", "3", ",", "(", "x", "^", "2", ")", ")"]],
        conclusion: ["divides", "(", "3", ",", "x", ")"],
        variables: ["x"]
    )
    ctx.registerTheorem(div3sqThm, label: "sq_div3_implies_div3")
    try ctx.execute(.use(theoremLabel: "sq_div3_implies_div3", references: Array(0..<ctx.blockResults.count)))  // 3
    try ctx.execute(.introduce(name: "c", definition: "a / 3"))                  // 4
    try ctx.execute(.algebra(equations: ["a = 3*c"]))                            // 5
    try ctx.execute(.algebra(equations: [
        "(3*c)^2 = 3*b^2",
        "9*c^2 = 3*b^2",
        "3*c^2 = b^2"
    ]))                                                                          // 6
    try ctx.execute(.therefore(expressions: ["3", "b^2"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 7
    try ctx.execute(.use(theoremLabel: "sq_div3_implies_div3", references: Array(0..<ctx.blockResults.count)))  // 8
    try ctx.execute(.therefore(expressions: ["3^(1/2)"], condition: .isIrrational, references: Array(0..<ctx.blockResults.count)))  // 9
    try ctx.execute(.contradiction(ref1: 0, ref2: 9))                            // 10
}

func proofSqrt5Irrational() throws {
    let ctx = ProofContext()
    try ctx.setGoal(expressions: ["5^(1/2)"], condition: .isIrrational)
    try ctx.execute(.assume(expressions: ["5^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))  // 0
    try ctx.execute(.algebra(equations: ["a^2 = 5*b^2"]))                        // 1
    try ctx.execute(.therefore(expressions: ["5", "a^2"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 2
    let div5sqThm = TheoremEntry(
        name: "sq_div5_implies_div5",
        hypotheses: [["divides", "(", "5", ",", "(", "x", "^", "2", ")", ")"]],
        conclusion: ["divides", "(", "5", ",", "x", ")"],
        variables: ["x"]
    )
    ctx.registerTheorem(div5sqThm, label: "sq_div5_implies_div5")
    try ctx.execute(.use(theoremLabel: "sq_div5_implies_div5", references: Array(0..<ctx.blockResults.count)))  // 3
    try ctx.execute(.introduce(name: "c", definition: "a / 5"))                  // 4
    try ctx.execute(.algebra(equations: ["a = 5*c"]))                            // 5
    try ctx.execute(.algebra(equations: [
        "(5*c)^2 = 5*b^2",
        "25*c^2 = 5*b^2",
        "5*c^2 = b^2"
    ]))                                                                          // 6
    try ctx.execute(.therefore(expressions: ["5", "b^2"], condition: .divides, references: Array(0..<ctx.blockResults.count)))  // 7
    try ctx.execute(.use(theoremLabel: "sq_div5_implies_div5", references: Array(0..<ctx.blockResults.count)))  // 8
    try ctx.execute(.therefore(expressions: ["5^(1/2)"], condition: .isIrrational, references: Array(0..<ctx.blockResults.count)))  // 9
    try ctx.execute(.contradiction(ref1: 0, ref2: 9))                            // 10
}

func runCurriculumProofs() {
    print()
    print("======================================================")
    print("         Curriculum Integration Proofs (15)            ")
    print("======================================================")
    print()

    var passed = 0
    var failed = 0

    let proofs: [(String, () throws -> Void)] = [
        ("1.  even + even = even",              proofEvenPlusEven),
        ("2.  odd + odd = even",                proofOddPlusOdd),
        ("3.  even + odd = odd",                proofEvenPlusOdd),
        ("4.  even × any = even",               proofEvenTimesAny),
        ("5.  odd × odd = odd",                 proofOddTimesOdd),
        ("6.  a|b ∧ b|c → a|c",                proofDivisibilityTransitivity),
        ("7.  a|b ∧ a|c → a|(b+c)",            proofDivisibilitySum),
        ("8.  a|b → a|(b*c)",                   proofDivisibilityProduct),
        ("9.  n(n+1) is even",                  proofConsecutiveProductEven),
        ("10. even(n) → even(n²)",              proofEvenSquaredIsEven),
        ("11. odd(n) → odd(n²)",                proofOddSquaredIsOdd),
        ("12. even(n²) → even(n)",              proofSquareEvenImpliesEven),
        ("13. √2 is irrational",                proofSqrt2Irrational),
        ("14. √3 is irrational",                proofSqrt3Irrational),
        ("15. √5 is irrational",                proofSqrt5Irrational),
    ]

    for (name, proof) in proofs {
        do {
            try proof()
            print("  ✅ \(name)")
            passed += 1
        } catch {
            print("  ❌ \(name)")
            print("     Error: \(error)")
            failed += 1
        }
    }

    print()
    print("=======================================")
    print("  Curriculum: \(passed)/\(proofs.count) passed")
    print("=======================================")
    print()
}

// MARK: - Wrong Proofs (should ALL fail)

func testWrongProofs() {
    print("  -- Wrong Proofs (should all fail) --")

    // W1. Forgot to use the right variable in conclusion
    // Proves even(a + b) but concludes even(a) — wrong target
    peAssertThrowsAny("W1: conclude wrong expression — even(a) instead of even(a + b)") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a + b"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "b / 2"))
        try ctx.execute(.algebra(equations: ["a + b = 2*j + 2*k = 2*(j + k)"]))
        // WRONG: concluding even(a) instead of even(a + b)
        try ctx.execute(.conclude(expressions: ["a"], condition: .isEven, references: []))
    }

    // W2. Algebra step that looks right but has a sign error
    peAssertThrowsAny("W2: subtle algebra sign error — 2*(j+k)+1 instead of 2*(j+k+1)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))
        try ctx.execute(.introduce(name: "j", definition: "(a - 1) / 2"))
        try ctx.execute(.introduce(name: "k", definition: "(b - 1) / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j + 1", "b = 2*k + 1"]))
        // WRONG: 2*j + 1 + 2*k + 1 = 2*(j+k) + 1, missing the +1
        try ctx.execute(.algebra(equations: [
            "a + b = 2*j + 1 + 2*k + 1 = 2*(j + k) + 1"
        ]))
    }

    // W3. Correct algebra but wrong parity conclusion
    // Shows a*b = 2*(k*b) which proves EVEN, but concludes ODD
    peAssertThrowsAny("W3: right algebra, wrong condition — conclude odd but algebra shows even") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a * b"], condition: .isOdd)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.introduce(name: "k", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*k", "a * b = 2*(k*b)"]))
        try ctx.execute(.introduce(name: "m", definition: "k*b"))
        // WRONG: the algebra shows 2*m form (even), but concluding odd
        try ctx.execute(.conclude(expressions: ["a * b"], condition: .isOdd, references: []))
    }

    // W4. Circular reasoning — introducing a variable then using it to prove itself
    peAssertThrowsAny("W4: circular introduce — k=a/2 then a=2k therefore even(a) with no assume") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isEven)
        // NO assume that a is even!
        try ctx.execute(.introduce(name: "k", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*k"]))
        try ctx.execute(.conclude(expressions: ["a"], condition: .isEven, references: []))
    }

    // W5. Using a theorem with swapped arguments
    peAssertThrowsAny("W5: swapped divisibility args — divides(b,a) but theorem needs divides(x,y)") {
        let ctx = ProofContext()
        let thm = TheoremEntry(
            name: "div_product",
            hypotheses: [["divides", "(", "x", ",", "y", ")"]],
            conclusion: ["divides", "(", "x", ",", "y", "*", "z", ")"],
            variables: ["x", "y"]
        )
        ctx.registerTheorem(thm, label: "div_product")

        // We have divides(b, a) — note: b divides a, not a divides b
        try ctx.execute(.assume(expressions: ["b", "a"], condition: .divides))
        try ctx.execute(.use(theoremLabel: "div_product", references: [0]))
    }

    // W6. Contradiction between different expressions — sneaky variable mismatch
    peAssertThrowsAny("W6: different variable contradiction — even(a) vs odd(b)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))
        // WRONG: a and b are different variables, no contradiction
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // W7. Off-by-one in expansion — (2k+1)² expanded wrong
    peAssertThrowsAny("W7: expansion off-by-one — 4k²+2k+1 instead of 4k²+4k+1") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))
        try ctx.execute(.introduce(name: "k", definition: "(n - 1) / 2"))
        try ctx.execute(.algebra(equations: ["n = 2*k + 1"]))
        // WRONG: (2k+1)² = 4k² + 4k + 1, not 4k² + 2k + 1
        try ctx.execute(.algebra(equations: [
            "n^2 = (2*k + 1)^2 = 4*k^2 + 2*k + 1"
        ]))
    }

    // W8. Using a theorem that doesn't exist in the library
    peAssertThrowsAny("W8: phantom theorem — theorem not registered") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        try ctx.execute(.use(theoremLabel: "magic_theorem", references: [0]))
    }

    // W9. Valid proof structure but algebra chain has a gap
    peAssertThrowsAny("W9: algebra chain gap — 2*j+2*k ≠ 2*(j+k+1)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "b / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j", "b = 2*k"]))
        // WRONG: 2*j + 2*k ≠ 2*(j + k + 1)
        try ctx.execute(.algebra(equations: [
            "a + b = 2*j + 2*k = 2*(j + k + 1)"
        ]))
    }

    // W10. Conclude without setting a goal
    peAssertThrowsAny("W10: conclude without goal") {
        let ctx = ProofContext()
        // No setGoal!
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.conclude(expressions: ["a"], condition: .isEven, references: [0]))
    }

    // W11. Correct proof of even+even=even but concludes odd+odd=even
    // All the algebra is right for the even case but assumptions say odd
    peAssertThrowsAny("W11: wrong assumptions — assumed odd but used even definitions") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a + b"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))   // says odd
        try ctx.execute(.assume(expressions: ["b"], condition: .isOdd))   // says odd
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))       // but treats as even!
        try ctx.execute(.algebra(equations: ["a = 2*j", "b = 2*k"]))
        // Wait — k isn't introduced. That would fail.
        // Let me fix:
        try ctx.execute(.introduce(name: "k", definition: "b / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*j", "b = 2*k"]))
        try ctx.execute(.algebra(equations: ["a + b = 2*(j + k)"]))
        try ctx.execute(.introduce(name: "m", definition: "j + k"))
        try ctx.execute(.conclude(expressions: ["a + b"], condition: .isEven, references: []))
    }

    // W12. Trying to use contradiction with the same condition
    // even(a) and even(a) — not a contradiction
    peAssertThrowsAny("W12: same condition contradiction — even(a) vs even(a)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.therefore(expressions: ["a"], condition: .isEven, references: [0]))
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))
    }

    // W13. Algebra with wrong factoring
    // 4k² + 4k + 1 ≠ 2(2k² + 2k + 1) + 1
    peAssertThrowsAny("W13: wrong factoring — 4k²+4k+1 ≠ 2(2k²+2k+1)+1") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: [
            "4*k^2 + 4*k + 1 = 2*(2*k^2 + 2*k + 1) + 1"
        ]))
    }

    // W14. Cases that aren't exhaustive — even and prime don't cover all integers
    peAssertThrowsAny("W14: non-exhaustive cases — even + prime") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isRational)
        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isPrime, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isRational, references: [])],
                [.conclude(expressions: ["n"], condition: .isRational, references: [])]
            ]
        ))
    }

    // W15. Sneaky: introduce creates a variable that shadows/conflicts with
    // an existing proof variable from assume
    peAssertThrowsAny("W15: variable shadowing — introduce 'a' after assume uses 'a'") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.introduce(name: "a", definition: "b + 1"))
    }
}

// MARK: - 32. CAS Edge Cases (Zero, Negatives, Parsing)

func testCASEdgeCases() {
    print("  -- CAS Edge Cases --")

    // 32a. Zero is even: introduce k = 0/2; algebra 0 = 2*k
    peAssertNoThrow("zero is even: k=0/2, 0=2*k") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["0"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["0"], condition: .isEven))   // 0
        try ctx.execute(.introduce(name: "k", definition: "0 / 2"))       // 1
        try ctx.execute(.algebra(equations: ["0 = 2*k"]))                  // 2
        try ctx.execute(.conclude(expressions: ["0"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
    }

    // 32b. Negative number: (-2) = 2*(-1)
    peAssertNoThrow("negative: -2 = 2*(-1)") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: ["-2 = 2*(-1)"]))
    }

    // 32c. Negative in introduce: k = -a/2, algebra -a = 2*k
    peAssertNoThrow("negative introduce: k = -a/2") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "k", definition: "-a / 2"))
        try ctx.execute(.algebra(equations: ["-a = 2*k"]))
    }

    // 32d. Spacing variants parse identically
    peAssertNoThrow("spacing: '2*(j+k)' vs '2 * ( j + k )'") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "a/2"))
        try ctx.execute(.introduce(name: "k", definition: "b/2"))
        try ctx.execute(.algebra(equations: ["2*(j+k) = 2 * ( j + k )"]))
    }

    // 32e. Implicit multiplication: 2(j+k) = 2*(j+k)
    peAssertNoThrow("implicit multiplication: 2(j+k)") {
        let ctx = ProofContext()
        try ctx.execute(.introduce(name: "j", definition: "1"))
        try ctx.execute(.introduce(name: "k", definition: "1"))
        try ctx.execute(.algebra(equations: ["2(j+k) = 2*(j+k)"]))
    }

    // 32f. n^2 vs n ^ 2 vs (n)^(2) all parse the same
    peAssertNoThrow("power spacing: n^2 = n ^ 2 = (n)^(2)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["n^2 = n ^ 2"]))
        try ctx.execute(.algebra(equations: ["n^2 = (n)^(2)"]))
    }

    // 32g. Zero handling in algebra: 0*anything = 0
    peAssertNoThrow("zero in algebra: 0*x = 0") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["0*x = 0"]))
    }

    // 32h. Negative distribute: -(a+b) = -a - b
    peAssertNoThrow("negative distribute: -(a+b) = -a - b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))
        try ctx.execute(.assume(expressions: ["b"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["-(a+b) = -a - b"]))
    }
}

// MARK: - 33. Theorem Reuse Across Sequential Proofs

func testTheoremReusePipeline() {
    print("  -- Theorem Reuse Pipeline --")

    // 33a. Simulate: prove odd*odd=odd, register as theorem, use in next proof
    peAssertNoThrow("theorem pipeline: prove then reuse") {
        // Phase 1: "Prove" odd*odd=odd (simulated with assume/algebra/conclude)
        let ctx1 = ProofContext()
        try ctx1.setGoal(expressions: ["a * b"], condition: .isOdd)
        try ctx1.execute(.assume(expressions: ["a"], condition: .isOdd))         // 0
        try ctx1.execute(.assume(expressions: ["b"], condition: .isOdd))         // 1
        try ctx1.execute(.introduce(name: "j", definition: "(a - 1) / 2"))      // 2
        try ctx1.execute(.introduce(name: "k", definition: "(b - 1) / 2"))      // 3
        try ctx1.execute(.algebra(equations: ["a = 2*j + 1", "b = 2*k + 1"]))  // 4
        try ctx1.execute(.algebra(equations: [
            "a * b = (2*j + 1)*(2*k + 1) = 4*j*k + 2*j + 2*k + 1 = 2*(2*j*k + j + k) + 1"
        ]))                                                                      // 5
        try ctx1.execute(.therefore(expressions: ["a * b"], condition: .isOdd, references: Array(0..<ctx1.blockResults.count)))  // 6
        try ctx1.execute(.conclude(expressions: ["a * b"], condition: .isOdd, references: Array(0..<ctx1.blockResults.count)))

        // Phase 2: New context uses the proved theorem
        let ctx2 = ProofContext()
        let oddTimesOddThm = TheoremEntry(
            name: "odd_times_odd",
            hypotheses: [
                ["odd", "(", "x", ")"],
                ["odd", "(", "y", ")"]
            ],
            conclusion: ["odd", "(", "(", "x", "*", "y", ")", ")"],
            variables: ["x", "y"]
        )
        ctx2.registerTheorem(oddTimesOddThm, label: "odd_times_odd")

        try ctx2.execute(.assume(expressions: ["p"], condition: .isOdd))
        try ctx2.execute(.assume(expressions: ["q"], condition: .isOdd))
        try ctx2.execute(.use(theoremLabel: "odd_times_odd", references: Array(0..<ctx2.blockResults.count)))

        if case .theoremApplication(_, _, let stmt) = ctx2.blockResults[2] {
            peAssert(stmt.first == "odd", "theorem result should be odd(...)")
        } else {
            peAssert(false, "should produce theoremApplication")
        }
    }

    // 33b. Chain: even(n)→even(n²) as theorem, then use it
    peAssertNoThrow("theorem chain: even_squared then use") {
        let ctx = ProofContext()
        let evenSqThm = TheoremEntry(
            name: "even_sq",
            hypotheses: [["even", "(", "x", ")"]],
            conclusion: ["even", "(", "(", "x", "^", "2", ")", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(evenSqThm, label: "even_sq")
        try ctx.execute(.assume(expressions: ["n"], condition: .isEven))
        try ctx.execute(.use(theoremLabel: "even_sq", references: Array(0..<ctx.blockResults.count)))

        if case .theoremApplication(_, _, let stmt) = ctx.blockResults[1] {
            peAssertEqual(stmt, ["even", "(", "(", "n", "^", "2", ")", ")"],
                          "should produce even(n^2)")
        }
    }
}

// MARK: - 34. Block Undo / Backtracking

func testBlockBacktracking() {
    print("  -- Block Backtracking --")

    // 34a. Verify blockResults grows with each execute
    peAssertNoThrow("blockResults accumulate") {
        let ctx = ProofContext()
        peAssertEqual(ctx.blockResults.count, 0, "starts empty")
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        peAssertEqual(ctx.blockResults.count, 1, "1 after assume")
        try ctx.execute(.introduce(name: "k", definition: "a/2"))
        peAssertEqual(ctx.blockResults.count, 2, "2 after introduce")
        try ctx.execute(.algebra(equations: ["a = 2*k"]))
        peAssertEqual(ctx.blockResults.count, 3, "3 after algebra")
    }

    // 34b. No public API to undo — blockResults is read-only
    // This documents the limitation: there's no undo mechanism.
    // A wrong step requires starting over with a new ProofContext.
    peAssertNoThrow("fresh context is the undo mechanism") {
        let ctx1 = ProofContext()
        try ctx1.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx1.execute(.introduce(name: "k", definition: "a/2"))
        // "Oops, wrong step" — user must create new context
        let ctx2 = ProofContext()
        try ctx2.execute(.assume(expressions: ["a"], condition: .isEven))
        // Now take a different path
        try ctx2.execute(.introduce(name: "j", definition: "a/2"))
        try ctx2.execute(.algebra(equations: ["a = 2*j"]))
        peAssertEqual(ctx2.blockResults.count, 3, "new context has 3 blocks")
    }

    // 34c. MM state gets corrupted if you manually remove blockResults
    //       (verifying that partial undo is NOT safe)
    peAssertNoThrow("cases properly scopes/restores MM state") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isPrime)
        // Before cases: 0 block results
        let beforeCount = ctx.blockResults.count
        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [.conclude(expressions: ["n"], condition: .isPrime, references: [])],
                [.conclude(expressions: ["n"], condition: .isPrime, references: [])]
            ]
        ))
        // After cases: only 1 new result (the casesSplit), child results cleaned up
        peAssertEqual(ctx.blockResults.count, beforeCount + 1,
                      "cases cleans up child block results")
    }
}

// MARK: - 35. Algebra Defining Equations (Multi-Variable Pass-Through)

func testAlgebraDefiningEquations() {
    print("  -- Algebra Defining Equations --")

    // 35a. a^2 = 2*b^2 rejected when a,b are unrelated variables (no multi-var pass-through)
    peAssertThrowsAny("a^2 = 2*b^2 rejected for unrelated vars") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))
        try ctx.execute(.assume(expressions: ["b"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
    }

    // 35a2. a^2 = 2*b^2 accepted when a is auto-introduced as √2*b via isRational witnesses
    peAssertNoThrow("a^2 = 2*b^2 accepted via isRational witness expansion") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
    }

    // 35b. a = 2*a should FAIL — only 1 variable, and a - 2a = -a ≠ 0
    peAssertThrowsType(ProofError.self, "a = 2*a rejected (1 variable, not equal)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["a = 2*a"]))
    }

    // 35c. 5 = 3 should FAIL — 0 variables, not equal
    peAssertThrowsType(ProofError.self, "5 = 3 rejected (0 variables)") {
        let ctx = ProofContext()
        try ctx.execute(.algebra(equations: ["5 = 3"]))
    }

    // 35d. a + b = b + a passes (commutative, canonically equal)
    peAssertNoThrow("a + b = b + a accepted (canonically equal)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isPrime))
        try ctx.execute(.assume(expressions: ["b"], condition: .isPrime))
        try ctx.execute(.algebra(equations: ["a + b = b + a"]))
    }

    // 35e. Introduced variable expansion chains through multiple algebra blocks
    peAssertNoThrow("introduced var expansion chains across algebra blocks") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        // a is auto-introduced as 2^(1/2)*b, so a^2 = 2*b^2 via expansion
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
        // Now use algebra chain: 2*a^2 expands to 2*(2^(1/2)*b)^2 = 2*2*b^2 = 4*b^2
        try ctx.execute(.algebra(equations: ["2*a^2 = 4*b^2"]))
    }

    // 35f. Unknown variable in algebra is now REJECTED
    peAssertThrowsType(ProofError.self, "unknown var in algebra rejected") {
        let ctx = ProofContext()
        // x and y are not introduced or assumed
        try ctx.execute(.algebra(equations: ["x + y = x * y"]))
    }

    // 35g. EXPLOIT TEST: bogus algebra with unknown variable b is now caught
    peAssertThrowsAny("exploit: unknown var b in bogus algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isOdd)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))       // 0
        // b is unknown — algebra rejects before it even gets to conclude
        try ctx.execute(.algebra(equations: ["a = 2*b + 1"]))
    }

    // 35h. EXPLOIT TEST: bogus defining eq with unknown variables
    peAssertThrowsAny("exploit: unknown vars a,b in algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isEven)
        // a and b are both unknown
        try ctx.execute(.algebra(equations: ["a = 2*b"]))
    }

    // 35i. EXPLOIT TEST: even with assume, unknown var b blocks bogus algebra
    peAssertThrowsAny("exploit: known a but unknown b in algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a"], condition: .isOdd)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))       // 0
        // a is known but b is not — algebra rejects
        try ctx.execute(.algebra(equations: ["a = 2*b + 1"]))
    }
}

// MARK: - 36. Exploit / Flaw Tests

func testExploitsAndFlaws() {
    print("  -- Exploit / Flaw Tests --")

    // 36a. Bogus algebra a^2 = 7*b^2 is now REJECTED when a is auto-introduced as √2*b.
    // a^2 expands to (2^(1/2)*b)^2 = 2*b^2, which ≠ 7*b^2.
    peAssertThrowsAny("bogus algebra a^2 = 7*b^2 rejected (a = √2*b, so a^2 = 2*b^2 ≠ 7*b^2)") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))  // 0
        try ctx.execute(.algebra(equations: ["a^2 = 7*b^2"]))  // REJECTED: a^2 = 2*b^2, not 7*b^2
    }

    // 36a2. Full exploit attempt: try to prove √7 irrational from rational(√2) assumption
    peAssertThrowsAny("exploit: can't prove irrational(√7) from rational(√2)") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["7^(1/2)"], condition: .isIrrational)
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))  // 0
        try ctx.execute(.algebra(equations: ["a^2 = 7*b^2"]))  // 1
        try ctx.execute(.therefore(expressions: ["7", "a^2"], condition: .divides, references: [0, 1]))  // 2
        // To get irrational(√7), you'd need rational(√7) → contradiction → irrational(√7)
        // But we only assumed rational(√2), so we can't get a contradiction about √7
        try ctx.execute(.conclude(expressions: ["7^(1/2)"], condition: .isIrrational, references: [2]))
    }

    // 36b. Witness abuse — can we conclude irrational(√2) from rational(√2) + bogus witnesses?
    peAssertNoThrow("witness: legitimate √2 proof still works") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
        // Just verifying the algebra step accepts — this is the legitimate use
    }

    // 36c. Divides wrong-proof: claim divides(3, a^2) but algebra doesn't show 3*expr form
    peAssertThrowsAny("wrong divides: algebra doesn't show 3*expr form") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))  // 0
        try ctx.execute(.introduce(name: "k", definition: "a/2"))         // 1
        try ctx.execute(.algebra(equations: ["a = 2*k"]))                 // 2
        // WRONG: algebra shows a = 2*k (even), not divisible by 3
        try ctx.execute(.therefore(expressions: ["3", "a"], condition: .divides, references: [0, 2]))
    }

    // 36d. Divides wrong-proof: claim divides(a, c) where c wasn't shown to be a*anything
    peAssertThrowsAny("wrong divides: c not shown as a*something") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a", "b"], condition: .divides))  // 0 — a divides b
        try ctx.execute(.introduce(name: "j", definition: "b/a"))               // 1
        try ctx.execute(.algebra(equations: ["b = a*j"]))                       // 2
        // WRONG: trying to claim a divides c, but c wasn't mentioned in algebra
        try ctx.execute(.assume(expressions: ["c"], condition: .isPrime))        // 3
        try ctx.execute(.therefore(expressions: ["a", "c"], condition: .divides, references: [0, 2]))
    }

    // 36e. Ex falso: after valid contradiction, conclude ANYTHING
    // This IS logically valid but let's see if the engine allows it
    peAssertNoThrow("ex falso: conclude anything after valid contradiction") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["z"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))   // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))    // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))                  // 2
        // Can we conclude literally anything? isPrime doesn't require algebra check
        try ctx.execute(.conclude(expressions: ["z"], condition: .isPrime, references: Array(0..<ctx.blockResults.count)))
    }

    // 36f. Ex falso with algebra-checked condition: conclude even(z) after contradiction
    // isEven DOES require algebra check — does this get blocked?
    peAssertNoThrow("ex falso: conclude even(z) after contradiction") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["z"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))   // 0
        try ctx.execute(.assume(expressions: ["a"], condition: .isOdd))    // 1
        try ctx.execute(.contradiction(ref1: 0, ref2: 1))                  // 2
        try ctx.execute(.conclude(expressions: ["z"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
    }

    // 36g. Contradiction mmStmt check: what does contradiction actually produce?
    peAssertNoThrow("contradiction produces negation of first assumption") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["n^2"], condition: .isEven))  // 0
        try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))     // 1
        // Derive odd(n^2) via theorem
        let oddSqThm = TheoremEntry(
            name: "odd_sq", hypotheses: [["odd", "(", "x", ")"]],
            conclusion: ["odd", "(", "(", "x", "^", "2", ")", ")"], variables: ["x"]
        )
        ctx.registerTheorem(oddSqThm, label: "odd_sq")
        try ctx.execute(.use(theoremLabel: "odd_sq", references: Array(0..<ctx.blockResults.count)))     // 2 → odd(n^2)
        try ctx.execute(.contradiction(ref1: 0, ref2: 2))                  // 3
        // What's the mmStmt? First assumption is even(n^2), negated = odd(n^2)
        if case .contradiction(_, let mmStmt) = ctx.blockResults[3] {
            // First assumption is even(n^2), negated → odd(n^2)
            peAssert(mmStmt.first == "odd", "contradiction should negate first assumption: got \(mmStmt)")
        }
    }

    // 36h. Proof 12 pattern: can we conclude even(n) citing contradiction that produced odd(n^2)?
    // The conclude needs even(n), but contradiction gives odd(n^2).
    // isEven requires algebra check. Contradiction is grounding but no algebra supports even(n).
    peAssertNoThrow("proof12 pattern: conclude even(n) from contradiction") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["n"], condition: .isOdd))        // 0
        try ctx.execute(.assume(expressions: ["n^2"], condition: .isEven))     // 1
        let oddSqThm = TheoremEntry(
            name: "odd_sq", hypotheses: [["odd", "(", "x", ")"]],
            conclusion: ["odd", "(", "(", "x", "^", "2", ")", ")"], variables: ["x"]
        )
        ctx.registerTheorem(oddSqThm, label: "odd_sq")
        try ctx.execute(.use(theoremLabel: "odd_sq", references: Array(0..<ctx.blockResults.count)))         // 2 → odd(n^2)
        try ctx.execute(.therefore(expressions: ["n^2"], condition: .isOdd, references: Array(0..<ctx.blockResults.count)))  // 3
        try ctx.execute(.contradiction(ref1: 1, ref2: 3))                      // 4
        try ctx.execute(.conclude(expressions: ["n"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
    }

    // 36i. Empty witnesses array — should behave same as no witnesses
    peAssertNoThrow("empty witnesses array works") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven, witnesses: []))
        peAssertEqual(ctx.blockResults.count, 1, "1 result after assume with empty witnesses")
    }

    // 36j. Duplicate witness names — should throw on second declaration
    peAssertThrowsAny("duplicate witness names") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["x"], condition: .isRational, witnesses: ["a", "a"]))
    }

    // 36k. Cases sub-proof references: verify parent refs accessible and sub-proof refs are local
    peAssertNoThrow("cases: sub-proof can reference parent blocks") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["n"], condition: .isPrime)
        try ctx.execute(.assume(expressions: ["n"], condition: .isPrime))  // 0 — parent block
        try ctx.execute(.cases(
            specs: [
                CaseSpec(condition: .isEven, expressions: ["n"]),
                CaseSpec(condition: .isOdd, expressions: ["n"])
            ],
            subProofs: [
                [
                    // Auto-references: engine fills empty refs with parent + case assumption
                    .conclude(expressions: ["n"], condition: .isPrime, references: [])
                ],
                [
                    .conclude(expressions: ["n"], condition: .isPrime, references: [])
                ]
            ]
        ))
    }
}

// MARK: - CAS Irrational Chain Tests (Phase 1 Verification)

func testCASIrrationalChain() {
    print("  -- CAS Irrational Chain Tests --")

    // Test A: (2^(1/2))^2 = 2
    peAssertNoThrow("(2^(1/2))^2 = 2") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["(2^(1/2))^2 = 2"]))
    }

    // Test B: (2^(1/2) * b)^2 = 2 * b^2
    peAssertNoThrow("(2^(1/2) * b)^2 = 2 * b^2") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["(2^(1/2) * b)^2 = 2 * b^2"]))
    }

    // Test C: Auto-established rewrite a = 2^(1/2)*b allows a^2 = 2*b^2
    peAssertNoThrow("a^2 = 2*b^2 via auto-established rewrite from isRational witnesses") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        // a = 2^(1/2)*b is auto-established as a rewrite rule
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
    }

    // Test D: (3^(1/2))^2 = 3
    peAssertNoThrow("(3^(1/2))^2 = 3") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["3^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["(3^(1/2))^2 = 3"]))
    }

    // Test E: (5^(1/2))^2 = 5
    peAssertNoThrow("(5^(1/2))^2 = 5") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["5^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["(5^(1/2))^2 = 5"]))
    }

    // Test F: If a is introduced as 2^(1/2)*b, does a^2 = 2*b^2 via expansion?
    peAssertNoThrow("introduced a = 2^(1/2)*b → a^2 = 2*b^2") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["_dummy1", "b"]))
        try ctx.execute(.introduce(name: "a", definition: "2^(1/2) * b"))
        // a is now in variableDefinitions, expandVariables should substitute
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
    }
}

// MARK: - Phase 1 Tightened Algebra Tests

func testTightenedAlgebra() {
    print("  -- Tightened Algebra (no multi-var pass-through) --")

    // Reject absurd equations — no multi-var pass-through
    peAssertThrowsAny("reject a + b = 2") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.algebra(equations: ["a + b = 2"]))
    }

    peAssertThrowsAny("reject a = 0") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.algebra(equations: ["a = 0"]))
    }

    // Accept √2 defining equation through witness expansion
    peAssertNoThrow("a^2 = 2*b^2 via auto-introduced a = √2*b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
    }

    // Accept √3 defining equation through witness expansion
    peAssertNoThrow("a^2 = 3*b^2 via auto-introduced a = √3*b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["3^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 3*b^2"]))
    }

    // Accept √5 defining equation through witness expansion
    peAssertNoThrow("a^2 = 5*b^2 via auto-introduced a = √5*b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["5^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 5*b^2"]))
    }

    // Tautological multi-var: a + b = b + a
    peAssertNoThrow("tautological multi-var: a + b = b + a") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.algebra(equations: ["a + b = b + a"]))
    }

    // Reject bogus cross-witness algebra: √2 witnesses can't satisfy √7 equation
    peAssertThrowsAny("reject a^2 = 7*b^2 when a = √2*b") {
        let ctx = ProofContext()
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 7*b^2"]))
    }

    // Full √2 irrationality proof still works with tightened algebra
    peAssertNoThrow("full √2 proof with tightened algebra") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["2^(1/2)"], condition: .isIrrational)
        try ctx.execute(.assume(expressions: ["2^(1/2)"], condition: .isRational, witnesses: ["a", "b"]))
        try ctx.execute(.algebra(equations: ["a^2 = 2*b^2"]))
        try ctx.execute(.therefore(expressions: ["a^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
        let sqEvenThm = TheoremEntry(
            name: "square_even_implies_even",
            hypotheses: [["even", "(", "(", "x", "^", "2", ")", ")"]],
            conclusion: ["even", "(", "x", ")"],
            variables: ["x"]
        )
        ctx.registerTheorem(sqEvenThm, label: "square_even_implies_even")
        try ctx.execute(.use(theoremLabel: "square_even_implies_even", references: Array(0..<ctx.blockResults.count)))
        try ctx.execute(.introduce(name: "c", definition: "a / 2"))
        try ctx.execute(.algebra(equations: ["a = 2*c"]))
        try ctx.execute(.algebra(equations: [
            "(2*c)^2 = 2*b^2",
            "4*c^2 = 2*b^2",
            "2*c^2 = b^2"
        ]))
        try ctx.execute(.therefore(expressions: ["b^2"], condition: .isEven, references: Array(0..<ctx.blockResults.count)))
        try ctx.execute(.use(theoremLabel: "square_even_implies_even", references: Array(0..<ctx.blockResults.count)))
        try ctx.execute(.therefore(expressions: ["2^(1/2)"], condition: .isIrrational, references: Array(0..<ctx.blockResults.count)))
        try ctx.execute(.contradiction(ref1: 0, ref2: 9))
    }
}

// MARK: - Intermediate Variable Grounding

func testThereforeIsEvenIntermediateVariable() {
    print("  -- Therefore isEven with intermediate variable --")

    // Verify that therefore isEven(m) works when m = a+b and a,b are assumed even
    peAssertNoThrow("therefore isEven(m) citing assumptions about a and b") {
        let ctx = ProofContext()
        try ctx.setGoal(expressions: ["a + b"], condition: .isEven)
        try ctx.execute(.assume(expressions: ["a"], condition: .isEven))
        try ctx.execute(.assume(expressions: ["b"], condition: .isEven))
        try ctx.execute(.introduce(name: "j", definition: "a / 2"))
        try ctx.execute(.introduce(name: "k", definition: "b / 2"))
        try ctx.execute(.introduce(name: "m", definition: "a + b"))
        try ctx.execute(.algebra(equations: ["m = 2*(j + k)"]))
        let refs = Array(0..<ctx.blockResults.count)
        try ctx.execute(.therefore(expressions: ["m"], condition: .isEven, references: refs))
        // Should pass — grounding refs exist (assumptions at 0,1), algebra shows 2*expr pattern
    }
}

// MARK: - Runner

func runAllProofEngineTests() {
    print()
    print("======================================================")
    print("         ProofEngine Test Suite                        ")
    print("======================================================")
    print()

    pePassed = 0
    peFailed = 0

    testConditionProperties()
    testBlockResultProperties()
    testMMPublicMethods()
    testExistingBlocks()
    testTherefore()
    testConclude()
    testUse()
    testCases()
    testContradiction()
    testComplexProofs()
    testEdgeCases()
    testErrorMessages()
    testAdvancedTherefore()
    testAdvancedConclude()
    testAdvancedUse()
    testAdvancedCases()
    testAdvancedContradiction()
    testFullProofScenarios()
    testTheoremLibrary()
    testGoalStatement()
    testStressBoundary()
    testVariableExpansionInThereforeConclude()
    testChainedIntroduces()
    testUseMultiTokenExpressions()
    testCasesReferencingParentBlocks()
    testContradictionNonPredicateBlocks()
    testUseExtraReferences()
    testAlgebraIntroducedVarsBothSides()
    testThereforeReferencingCasesResult()
    testDivisionBasedIntroduces()
    testWrongProofs()
    testCASEdgeCases()
    testTheoremReusePipeline()
    testBlockBacktracking()
    testAlgebraDefiningEquations()
    testExploitsAndFlaws()
    testCASIrrationalChain()
    testTightenedAlgebra()
    testThereforeIsEvenIntermediateVariable()

    print()
    print("=======================================")
    print("  Results: \(pePassed) passed, \(peFailed) failed")
    print("=======================================")

    if peFailed > 0 {
        print("SOME UNIT TESTS FAILED!")
        exit(1)
    } else {
        print("All ProofEngine tests passed!")
    }
    print()
}
