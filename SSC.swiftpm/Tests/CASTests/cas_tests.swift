//
//  cas_tests.swift
//  SSC
//
//  Test suite for the pure-Swift CAS implementation.
//

import Foundation
import CAS

// MARK: - Test Helpers

nonisolated(unsafe) private var testsPassed = 0
nonisolated(unsafe) private var testsFailed = 0

private func assertEqual<T: Equatable>(_ a: T, _ b: T, _ msg: String = "", file: String = #file, line: Int = #line) {
    if a == b {
        testsPassed += 1
    } else {
        testsFailed += 1
        print("  ❌ FAIL (\(file):\(line)): \(msg)")
        print("     Expected: \(b)")
        print("     Got:      \(a)")
    }
}

private func assertTrue(_ cond: Bool, _ msg: String = "", file: String = #file, line: Int = #line) {
    if cond {
        testsPassed += 1
    } else {
        testsFailed += 1
        print("  ❌ FAIL (\(file):\(line)): \(msg)")
    }
}

private func assertApproxEqual(_ a: Double?, _ b: Double, tolerance: Double = 1e-10, _ msg: String = "", file: String = #file, line: Int = #line) {
    guard let a = a else {
        testsFailed += 1
        print("  ❌ FAIL (\(file):\(line)): \(msg) — got nil")
        return
    }
    if Swift.abs(a - b) < tolerance {
        testsPassed += 1
    } else {
        testsFailed += 1
        print("  ❌ FAIL (\(file):\(line)): \(msg)")
        print("     Expected: \(b)")
        print("     Got:      \(a)")
    }
}

// MARK: - Rational Tests

func testRational() {
    print("── Rational Tests ──")

    // Reduction
    let r1 = Rational(6, 4)
    assertEqual(r1, Rational(3, 2), "6/4 should reduce to 3/2")

    // Negative denominator normalization
    let r2 = Rational(1, -3)
    assertEqual(r2, Rational(-1, 3), "1/(-3) should normalize to -1/3")
    assertTrue(r2.q > 0, "Denominator should always be positive")

    // Integer detection
    let r3 = Rational(4, 2)
    assertTrue(r3.isInteger, "4/2 should be an integer")
    assertEqual(r3.p, 2, "4/2 should reduce to 2")

    // Arithmetic
    let half = Rational(1, 2)
    let third = Rational(1, 3)
    let sixth = Rational(1, 6)

    assertEqual(third + sixth, half, "1/3 + 1/6 should equal 1/2")
    assertEqual(half - third, sixth, "1/2 - 1/3 should equal 1/6")
    assertEqual(Rational(2, 3) * Rational(3, 4), half, "2/3 * 3/4 should equal 1/2")
    assertEqual(half / Rational(2, 1), Rational(1, 4), "1/2 / 2 should equal 1/4")
    assertEqual(-half, Rational(-1, 2), "negation of 1/2")

    // GCD / LCM
    assertEqual(Rational.gcd(12, 8), 4, "gcd(12, 8) = 4")
    assertEqual(Rational.lcm(4, 6), 12, "lcm(4, 6) = 12")

    // Zero
    let zero = Rational(0, 5)
    assertTrue(zero.isZero, "0/5 should be zero")
    assertEqual(zero.p, 0, "zero numerator")

    print("  ✅ Rational tests complete")
}

// MARK: - Canonicalization Tests

func testCanonicalization() {
    print("── Canonicalization Tests ──")

    let x = Expr.symbol("x")
    let y = Expr.symbol("y")
    let a = Expr.symbol("a")
    let b = Expr.symbol("b")
    let c = Expr.symbol("c")
    let d = Expr.symbol("d")

    // x + x = 2*x
    let sum1 = x + x
    let expected1 = Expr.makeMul(.integer(2), x)
    assertEqual(sum1, expected1, "x + x should equal 2*x")

    // x * x = x^2
    let prod1 = x * x
    let expected2 = Expr.makePow(x, .integer(2))
    assertEqual(prod1, expected2, "x * x should equal x^2")

    // 0 + x = x
    let sum2 = Expr.integer(0) + x
    assertEqual(sum2, x, "0 + x should equal x")

    // 1 * x = x
    let prod2 = Expr.integer(1) * x
    assertEqual(prod2, x, "1 * x should equal x")

    // 0 * x = 0
    let prod3 = Expr.integer(0) * x
    assertEqual(prod3, .integer(0), "0 * x should equal 0")

    // x + y + x = 2*x + y
    let sum3 = (x + y) + x
    let expected3 = Expr.makeAdd(Expr.makeMul(.integer(2), x), y)
    assertEqual(sum3, expected3, "x + y + x should equal 2*x + y")

    // Nested flattening: (a + b) + (c + d) -> single add with 4 terms
    let sum4 = (a + b) + (c + d)
    if case .add(let terms) = sum4 {
        assertEqual(terms.count, 4, "(a+b)+(c+d) should have 4 terms")
    } else {
        assertTrue(false, "(a+b)+(c+d) should be an add node")
    }

    // Power rules
    let pow0 = Expr.makePow(x, .integer(0))
    assertEqual(pow0, .integer(1), "x^0 should equal 1")

    let pow1 = Expr.makePow(x, .integer(1))
    assertEqual(pow1, x, "x^1 should equal x")

    let pow_of_pow = Expr.makePow(Expr.makePow(x, .integer(2)), .integer(3))
    assertEqual(pow_of_pow, Expr.makePow(x, .integer(6)), "(x^2)^3 should equal x^6")

    // Integer power computation
    let pow_num = Expr.makePow(.integer(2), .integer(10))
    assertEqual(pow_num, .integer(1024), "2^10 should equal 1024")

    // Negation
    let neg = Expr.makeNeg(x)
    assertEqual(neg, Expr.makeMul(.integer(-1), x), "-x should equal -1*x")

    // Division to rational
    let div1 = Expr.makeDiv(.integer(1), .integer(3))
    assertEqual(div1, .rational(1, 3), "1/3 should produce rational(1,3)")

    print("  ✅ Canonicalization tests complete")
}

// MARK: - Expansion Tests

func testExpansion() {
    print("── Expansion Tests ──")

    let x = Expr.symbol("x")

    // (x + 1) * (x + 2) expanded = x^2 + 3*x + 2
    let prod = (x + Expr.integer(1)) * (x + Expr.integer(2))
    let expanded = prod.expand()
    let expected = Expr.makeAddMultiple([
        Expr.makePow(x, .integer(2)),
        Expr.makeMul(.integer(3), x),
        .integer(2)
    ])
    assertEqual(expanded, expected, "(x+1)*(x+2) expanded should equal x^2 + 3*x + 2")

    // (x + 1)^2 expanded = x^2 + 2*x + 1
    let sq = Expr.makePow(x + Expr.integer(1), .integer(2))
    let expandedSq = sq.expand()
    let expectedSq = Expr.makeAddMultiple([
        Expr.makePow(x, .integer(2)),
        Expr.makeMul(.integer(2), x),
        .integer(1)
    ])
    assertEqual(expandedSq, expectedSq, "(x+1)^2 expanded should equal x^2 + 2*x + 1")

    // (x + 1)^3 expanded = x^3 + 3*x^2 + 3*x + 1
    let cube = Expr.makePow(x + Expr.integer(1), .integer(3))
    let expandedCube = cube.expand()
    let expectedCube = Expr.makeAddMultiple([
        Expr.makePow(x, .integer(3)),
        Expr.makeMul(.integer(3), Expr.makePow(x, .integer(2))),
        Expr.makeMul(.integer(3), x),
        .integer(1)
    ])
    assertEqual(expandedCube, expectedCube, "(x+1)^3 expanded should equal x^3 + 3*x^2 + 3*x + 1")

    print("  ✅ Expansion tests complete")
}

// MARK: - Parsing Tests

func testParsing() {
    print("── Parsing Tests ──")

    // Basic arithmetic
    let e1 = try! Expr.parse("x^2 + 2*x + 1")
    let x = Expr.symbol("x")
    let expected1 = Expr.makeAddMultiple([
        Expr.makePow(x, .integer(2)),
        Expr.makeMul(.integer(2), x),
        .integer(1)
    ])
    assertEqual(e1, expected1, "parse 'x^2 + 2*x + 1'")

    // sqrt function
    let e2 = try! Expr.parse("sqrt(x + 1)")
    let expected2 = Expr.makeFn(.sqrt, Expr.makeAdd(x, .integer(1)))
    assertEqual(e2, expected2, "parse 'sqrt(x + 1)'")

    // Constants
    let e3 = try! Expr.parse("2*pi")
    let expected3 = Expr.makeMul(.integer(2), .constant(.pi))
    assertEqual(e3, expected3, "parse '2*pi'")

    // Implicit multiplication
    let e4 = try! Expr.parse("2x")
    let expected4 = Expr.makeMul(.integer(2), x)
    assertEqual(e4, expected4, "parse '2x' (implicit mul)")

    // Unary minus
    let e5 = try! Expr.parse("-x")
    let expected5 = Expr.makeNeg(x)
    assertEqual(e5, expected5, "parse '-x'")

    // Unary minus in exponent
    let e6 = try! Expr.parse("x^-2")
    let expected6 = Expr.makePow(x, .integer(-2))
    assertEqual(e6, expected6, "parse 'x^-2'")

    // Parenthesized expression
    let e7 = try! Expr.parse("(x + 1) * (x + 2)")
    let expected7 = Expr.makeMul(
        Expr.makeAdd(x, .integer(1)),
        Expr.makeAdd(x, .integer(2))
    )
    assertEqual(e7, expected7, "parse '(x + 1) * (x + 2)'")

    // Parse error
    var parseErrorCaught = false
    do {
        _ = try Expr.parse("")
    } catch {
        parseErrorCaught = true
    }
    assertTrue(parseErrorCaught, "parsing empty string should throw")

    // Round-trip tests for various expressions
    let roundTripExprs: [Expr] = [
        x,
        x + Expr.integer(1),
        Expr.makeMul(.integer(2), x),
        Expr.makePow(x, .integer(2)),
        Expr.makeFn(.sqrt, x),
        .constant(.pi),
    ]
    for expr in roundTripExprs {
        let desc = expr.description
        if let parsed = try? Expr.parse(desc) {
            assertEqual(parsed, expr, "round-trip for '\(desc)'")
        } else {
            assertTrue(false, "Failed to parse round-trip: '\(desc)'")
        }
    }

    print("  ✅ Parsing tests complete")
}

// MARK: - Substitution Tests

func testSubstitution() {
    print("── Substitution Tests ──")

    let x = Expr.symbol("x")
    let y = Expr.symbol("y")

    // (x^2 + 1).substitute(x, 3) should evaluate to 10
    let e1 = Expr.makePow(x, .integer(2)) + Expr.integer(1)
    let sub1 = e1.substitute(x, with: .integer(3))
    assertEqual(sub1, .integer(10), "(x^2 + 1) with x=3 should equal 10")

    // (x + y).substitute(x, y) = 2*y
    let e2 = x + y
    let sub2 = e2.substitute(x, with: y)
    let expected2 = Expr.makeMul(.integer(2), y)
    assertEqual(sub2, expected2, "(x + y) with x=y should equal 2*y")

    // Variable collection
    let e3 = (x * y) + Expr.makePow(x, .integer(2))
    let vars = e3.variables()
    assertEqual(vars, Set(["x", "y"]), "variables of x*y + x^2")

    // Substitution by name
    let e4 = x + .integer(5)
    let sub4 = e4.substitute("x", with: .integer(3))
    assertEqual(sub4, .integer(8), "(x + 5) with x=3 should equal 8")

    print("  ✅ Substitution tests complete")
}

// MARK: - Evaluation Tests

func testEvaluation() {
    print("── Evaluation Tests ──")

    // Pi
    assertApproxEqual(Expr.constant(.pi).evaluate(), Double.pi, "pi should evaluate to Double.pi")

    // e
    assertApproxEqual(Expr.constant(.e).evaluate(), M_E, "e should evaluate to M_E")

    // sqrt(4) = 2
    let sq4 = Expr.makeFn(.sqrt, .integer(4))
    // Note: makeFn simplifies sqrt(4) to 2
    assertApproxEqual(sq4.evaluate(), 2.0, "sqrt(4) should evaluate to 2.0")

    // exp(0) = 1
    let exp0 = Expr.makeFn(.exp, .integer(0))
    assertApproxEqual(exp0.evaluate(), 1.0, "exp(0) should evaluate to 1.0")

    // exp(1) = e
    let exp1 = Expr.makeFn(.exp, .integer(1))
    assertApproxEqual(exp1.evaluate(), M_E, "exp(1) should evaluate to e")

    // Rational evaluation
    let r = Expr.rational(1, 3)
    assertApproxEqual(r.evaluate(), 1.0 / 3.0, "1/3 should evaluate to ~0.333")

    // Integer arithmetic
    let sum = Expr.integer(3) + Expr.integer(4)
    assertApproxEqual(sum.evaluate(), 7.0, "3 + 4 should evaluate to 7")

    // Expression with free variable returns nil
    let x = Expr.symbol("x")
    assertTrue(x.evaluate() == nil, "symbol should evaluate to nil")
    assertTrue((x + Expr.integer(1)).evaluate() == nil, "x + 1 should evaluate to nil")

    // Complex numeric expression
    let complex = Expr.makePow(.integer(2), .integer(3)) + Expr.integer(1)
    assertApproxEqual(complex.evaluate(), 9.0, "2^3 + 1 should evaluate to 9")

    print("  ✅ Evaluation tests complete")
}

// MARK: - Modular Arithmetic Tests

func testModularArithmetic() {
    print("── Modular Arithmetic Tests ──")

    // modPow
    assertEqual(ModularArithmetic.modPow(2, 10, 1000), 24, "2^10 mod 1000 = 24")
    assertEqual(ModularArithmetic.modPow(3, 0, 7), 1, "3^0 mod 7 = 1")
    assertEqual(ModularArithmetic.modPow(2, 1, 1000), 2, "2^1 mod 1000 = 2")
    assertEqual(ModularArithmetic.modPow(5, 3, 13), 8, "5^3 mod 13 = 8")

    // modInverse
    assertEqual(ModularArithmetic.modInverse(3, 7), 5, "3^(-1) mod 7 = 5")
    assertTrue(ModularArithmetic.modInverse(2, 4) == nil, "2 has no inverse mod 4")
    assertEqual(ModularArithmetic.modInverse(7, 11), 8, "7^(-1) mod 11 = 8")

    // Verify inverse: (a * inverse) mod m == 1
    if let inv = ModularArithmetic.modInverse(3, 7) {
        assertEqual(ModularArithmetic.modMul(3, inv, 7), 1, "3 * 5 mod 7 = 1")
    }

    // gcd
    assertEqual(ModularArithmetic.gcd(12, 8), 4, "gcd(12, 8) = 4")
    assertEqual(ModularArithmetic.gcd(17, 13), 1, "gcd(17, 13) = 1")
    assertEqual(ModularArithmetic.gcd(0, 5), 5, "gcd(0, 5) = 5")

    // lcm
    assertEqual(ModularArithmetic.lcm(4, 6), 12, "lcm(4, 6) = 12")
    assertEqual(ModularArithmetic.lcm(3, 7), 21, "lcm(3, 7) = 21")
    assertEqual(ModularArithmetic.lcm(0, 5), 0, "lcm(0, 5) = 0")

    // extendedGCD
    let (g, ex, ey) = ModularArithmetic.extendedGCD(12, 8)
    assertEqual(g, 4, "extendedGCD(12, 8).gcd = 4")
    assertEqual(12 * ex + 8 * ey, 4, "12*x + 8*y should equal gcd")

    // isPrime
    assertTrue(ModularArithmetic.isPrime(2), "2 is prime")
    assertTrue(ModularArithmetic.isPrime(3), "3 is prime")
    assertTrue(ModularArithmetic.isPrime(17), "17 is prime")
    assertTrue(ModularArithmetic.isPrime(97), "97 is prime")
    assertTrue(!ModularArithmetic.isPrime(1), "1 is not prime")
    assertTrue(!ModularArithmetic.isPrime(4), "4 is not prime")
    assertTrue(!ModularArithmetic.isPrime(15), "15 is not prime")
    assertTrue(!ModularArithmetic.isPrime(100), "100 is not prime")

    // eulerTotient
    assertEqual(ModularArithmetic.eulerTotient(1), 1, "phi(1) = 1")
    assertEqual(ModularArithmetic.eulerTotient(12), 4, "phi(12) = 4")
    assertEqual(ModularArithmetic.eulerTotient(7), 6, "phi(7) = 6 (prime)")
    assertEqual(ModularArithmetic.eulerTotient(10), 4, "phi(10) = 4")

    // modAdd, modSub, modMul
    assertEqual(ModularArithmetic.modAdd(7, 5, 10), 2, "7 + 5 mod 10 = 2")
    assertEqual(ModularArithmetic.modSub(3, 7, 10), 6, "3 - 7 mod 10 = 6")
    assertEqual(ModularArithmetic.modMul(7, 8, 10), 6, "7 * 8 mod 10 = 6")

    print("  ✅ Modular arithmetic tests complete")
}

// MARK: - Expression API Tests

func testExpressionAPI() {
    print("── Expression API Tests ──")

    // Constructor equivalence
    let x = CAS.Expression(symbol: "x")
    assertTrue(x.isSymbol, "symbol should be isSymbol")
    assertTrue(!x.isNumber, "symbol should not be isNumber")
    assertTrue(!x.isInteger, "symbol should not be isInteger")

    let five = CAS.Expression(integer: 5)
    assertTrue(five.isInteger, "5 should be isInteger")
    assertTrue(five.isNumber, "5 should be isNumber")

    let pi = CAS.Expression.pi
    assertTrue(!pi.isNumber, "pi constant should not be isNumber")

    // Constants
    assertApproxEqual(CAS.Expression.pi.evaluate(), Double.pi, "CAS.Expression.pi evaluates correctly")
    assertApproxEqual(CAS.Expression.e.evaluate(), M_E, "CAS.Expression.e evaluates correctly")
    assertEqual(CAS.Expression.zero, CAS.Expression(integer: 0), "zero constant")
    assertEqual(CAS.Expression.one, CAS.Expression(integer: 1), "one constant")

    // Operator chaining
    let y = CAS.Expression(symbol: "y")
    let expr1 = x + y * CAS.Expression(integer: 2)
    assertTrue(expr1.description.count > 0, "operator chaining produces output")

    // String description
    let expr2 = CAS.Expression(integer: 3) * x
    assertTrue(expr2.description.contains("3"), "description should contain 3")
    assertTrue(expr2.description.contains("x"), "description should contain x")

    // Simplify / expand
    let expr3 = (x + CAS.Expression.one) * (x + CAS.Expression(integer: 2))
    let expanded = expr3.expand()
    assertTrue(expanded.description.count > 0, "expanded expression has description")

    // Substitution via Expression API
    let expr4 = CAS.Expression.pow(x, CAS.Expression(integer: 2)) + CAS.Expression.one
    let subbed = expr4.substitute("x", with: CAS.Expression(integer: 3))
    assertEqual(subbed, CAS.Expression(integer: 10), "x^2+1 with x=3 via Expression API")

    // Variables
    let expr5 = x + y
    let vars = expr5.variableNames()
    assertTrue(vars.contains("x"), "variableNames should contain x")
    assertTrue(vars.contains("y"), "variableNames should contain y")

    // Parsing via Expression
    let parsed = try! CAS.Expression(parsing: "x + 1")
    assertEqual(parsed, x + CAS.Expression.one, "CAS.Expression(parsing:) works")

    // Negation
    let neg = x.negated()
    let negExpected = CAS.Expression(expr: Expr.makeNeg(.symbol("x")))
    assertEqual(neg, negExpected, "negated() works")

    // Prefix minus
    let prefixNeg = -x
    assertEqual(prefixNeg, neg, "prefix - works on Expression")

    // pow static method
    let powered = CAS.Expression.pow(x, CAS.Expression(integer: 3))
    assertTrue(powered.description.contains("x"), "pow works on Expression")
    assertTrue(powered.description.contains("3"), "pow works on Expression")

    // sqrt / exp
    let sqrtExpr = CAS.Expression.sqrt(CAS.Expression(integer: 9))
    assertEqual(sqrtExpr, CAS.Expression(integer: 3), "sqrt(9) = 3 via Expression API")

    let expExpr = CAS.Expression.exp(CAS.Expression.zero)
    assertEqual(expExpr, CAS.Expression.one, "exp(0) = 1 via Expression API")

    // Literal conformances
    let litInt: CAS.Expression = 42
    assertEqual(litInt, CAS.Expression(integer: 42), "integer literal")
    let litDouble: CAS.Expression = 3.14
    assertEqual(litDouble, CAS.Expression(double: 3.14), "float literal")

    // Division
    let div = x / CAS.Expression(integer: 2)
    assertTrue(div.description.count > 0, "division produces output")

    print("  ✅ Expression API tests complete")
}

// MARK: - Print / Round-trip Tests

func testPrintRoundTrip() {
    print("── Print / Round-trip Tests ──")

    let x = Expr.symbol("x")
    let y = Expr.symbol("y")

    let testCases: [(Expr, String)] = [
        (.integer(42), "42"),
        (.symbol("x"), "x"),
        (.constant(.pi), "pi"),
        (.constant(.e), "e"),
        (x + y, "x + y"),
        (Expr.makeMul(.integer(3), x), "3*x"),
        (Expr.makePow(x, .integer(2)), "x^2"),
        (Expr.makeFn(.sqrt, x), "sqrt(x)"),
        (Expr.makeFn(.exp, x), "exp(x)"),
    ]

    for (expr, expected) in testCases {
        assertEqual(expr.description, expected, "print '\(expected)'")
    }

    // Negation display
    let neg = Expr.makeNeg(x)
    let negDesc = neg.description
    assertTrue(negDesc == "-1*x" || negDesc == "-x", "negation should display as -1*x or -x, got: \(negDesc)")

    print("  ✅ Print / round-trip tests complete")
}

// MARK: - Runner

func runAllCASTests() {
    print()
    print("╔════════════════════════════════════════════════════════╗")
    print("║            CAS Test Suite                              ║")
    print("╚════════════════════════════════════════════════════════╝")
    print()

    testsPassed = 0
    testsFailed = 0

    testRational()
    testCanonicalization()
    testExpansion()
    testParsing()
    testSubstitution()
    testEvaluation()
    testModularArithmetic()
    testExpressionAPI()
    testPrintRoundTrip()

    print()
    print("═══════════════════════════════════════")
    print("  Results: \(testsPassed) passed, \(testsFailed) failed")
    print("═══════════════════════════════════════")

    if testsFailed > 0 {
        print("❌ Some tests failed!")
        exit(1)
    } else {
        print("✅ All CAS tests passed!")
    }
    print()
}
