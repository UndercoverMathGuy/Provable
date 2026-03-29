//
//  mm_tests.swift
//  SSC
//
//  Test suite for Metamath verifier - verifies all theorems in set.mm
//

import Foundation
import MM

// MARK: - Configuration

/// Path to the set.mm database file (relative to executable or absolute)
let setMMPaths: [String] = [
    // Same directory as source (for Swift Playgrounds / development)
    "set.txt",
    "set.mm",
    // Relative to current working directory
    "./set.txt",
    "./set.mm",
    // Absolute path for this project
    "/Users/ruhaanrajadhyaksha/Desktop/SSC.swiftpm/set.txt",
]

// MARK: - Test Functions

func testBasicMM() {
    let content = """
    $c 0 + = ( ) -> |- term wff $.
    $v x y $.
    tt $f term x $.
    tr $f term y $.
    t0 $a term 0 $.
    tpl $a term ( x + y ) $.
    weq $a wff x = y $.
    a1 $a |- ( x = y -> ( x = y -> x = y ) ) $.
    """

    let verifier = MetamathVerifier()
    do {
        try verifier.verify(content: content)
        print("✅ Basic MM parsing works")
        print("   Constants: \(verifier.constants.count)")
        print("   Labels: \(verifier.labels.count)")
    } catch {
        print("❌ Failed: \(error)")
        exit(1)
    }
}

func testProofVerification() {
    let content = """
    $c |- ( ) -> wff $.
    $v P Q $.
    wp $f wff P $.
    wq $f wff Q $.
    wi $a wff ( P -> Q ) $.
    ax-1 $a |- ( P -> ( Q -> P ) ) $.
    ax-2 $a |- ( ( P -> ( Q -> P ) ) -> ( P -> ( Q -> P ) ) ) $.
    proof1 $p |- ( P -> ( Q -> P ) ) $= wp wq ax-1 $.
    """

    let verifier = MetamathVerifier()
    do {
        try verifier.verify(content: content)
        print("✅ Proof verification works")
    } catch {
        print("❌ Proof failed: \(error)")
        exit(1)
    }
}

/// Attempt to find and load set.mm from various locations
func loadSetMM() -> (content: String, path: String)? {
    // Try Bundle.main first (for iOS apps / Swift Playgrounds with bundle)
    if let bundlePath = Bundle.main.path(forResource: "set", ofType: "txt") {
        if let content = try? String(contentsOfFile: bundlePath, encoding: .utf8) {
            return (content, bundlePath)
        }
    }
    if let bundlePath = Bundle.main.path(forResource: "set.mm", ofType: "txt") {
        if let content = try? String(contentsOfFile: bundlePath, encoding: .utf8) {
            return (content, bundlePath)
        }
    }

    // Try filesystem paths
    let fileManager = FileManager.default
    for path in setMMPaths {
        let fullPath: String
        if path.hasPrefix("/") {
            fullPath = path
        } else {
            // Relative to current working directory
            fullPath = fileManager.currentDirectoryPath + "/" + path
        }

        if fileManager.fileExists(atPath: fullPath) {
            if let content = try? String(contentsOfFile: fullPath, encoding: .utf8) {
                return (content, fullPath)
            }
        }
    }

    // Try relative to the executable location
    let executablePath = CommandLine.arguments[0]
    let executableDir = (executablePath as NSString).deletingLastPathComponent
    for filename in ["set.txt", "set.mm"] {
        let path = executableDir + "/" + filename
        if fileManager.fileExists(atPath: path) {
            if let content = try? String(contentsOfFile: path, encoding: .utf8) {
                return (content, path)
            }
        }
    }

    return nil
}

/// Verify all theorems in set.mm - Full verification pass - ensure set.txt is present
func testSetMMVerification() {
    print("Loading set.mm database...")
    print()

    // Load from filesystem or bundle
    guard let (content, path) = loadSetMM() else {
        print("❌ set.mm database not found!")
        print()
        print("   Searched locations:")
        for p in setMMPaths {
            print("   - \(p)")
        }
        print("   - Bundle.main resources")
        print()
        print("   Please ensure set.txt or set.mm is in one of these locations.")
        exit(1)
    }

    let fileSizeMB = Double(content.utf8.count) / (1024 * 1024)
    let lineCount = content.components(separatedBy: "\n").count

    print("   Found: \(path)")
    print("   Size:  \(String(format: "%.2f", fileSizeMB)) MB")
    print("   Lines: \(lineCount.formatted())")
    print()

    print("Starting full verification pass...")
    print("   (This verifies every proof in the database)")
    print()

    let verifier = MetamathVerifier()
    let startTime = Date()

    do {
        // Run full verification - this validates ALL proofs
        try verifier.verify(content: content)

        let elapsed = Date().timeIntervalSince(startTime)

        // Collect detailed statistics
        var theoremCount = 0
        var axiomCount = 0
        var floatingHypCount = 0
        var essentialHypCount = 0
        var dvConstraints = 0

        for (_, stmt) in verifier.labels {
            switch stmt {
            case .assertion(.provable, let assertion):
                theoremCount += 1
                dvConstraints += assertion.dvs.count
            case .assertion(.axiom, let assertion):
                axiomCount += 1
                dvConstraints += assertion.dvs.count
            case .hypothesis(.floating, _):
                floatingHypCount += 1
            case .hypothesis(.essential, _):
                essentialHypCount += 1
            default:
                break
            }
        }

        let proofsPerSecond = elapsed > 0 ? Double(theoremCount) / elapsed : 0

        print("╔════════════════════════════════════════════════════════╗")
        print("║  ✅ FULL VERIFICATION PASSED                           ║")
        print("║     All \(theoremCount) theorems verified successfully!".padding(toLength: 57, withPad: " ", startingAt: 0) + "║")
        print("╚════════════════════════════════════════════════════════╝")
        print()
        print("   Database Statistics:")
        print("   ─────────────────────────────────────")
        print("   Constants:           \(verifier.constants.count.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   Axioms:              \(axiomCount.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   Theorems (proven):   \(theoremCount.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   Floating hypotheses: \(floatingHypCount.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   Essential hypotheses:\(essentialHypCount.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   Total labels:        \(verifier.labels.count.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   DV constraints:      \(dvConstraints.formatted().padding(toLength: 10, withPad: " ", startingAt: 0))")
        print("   ─────────────────────────────────────")
        print()
        print("   Performance:")
        print("   ─────────────────────────────────────")
        print("   Time elapsed:        \(String(format: "%.2f", elapsed)) seconds")
        print("   Proofs verified/sec: \(String(format: "%.0f", proofsPerSecond))")
        print("   ─────────────────────────────────────")

    } catch let error as MMError {
        let elapsed = Date().timeIntervalSince(startTime)
        print("╔════════════════════════════════════════════════════════╗")
        print("║  ❌ VERIFICATION FAILED                                 ║")
        print("╚════════════════════════════════════════════════════════╝")
        print()
        print("   Failed after: \(String(format: "%.2f", elapsed)) seconds")
        print("   Error: \(error.errorDescription ?? String(describing: error))")
        print()
        print("   This indicates a bug in the verifier or corrupted database.")
        exit(1)
    } catch {
        print("❌ Unexpected error: \(error)")
        exit(1)
    }
}

/// Run verification on a specific range of theorems (useful for debugging)
func testPartialVerification(beginLabel: String? = nil, stopLabel: String? = nil) {
    print("Loading set.mm for partial verification...")

    guard let (content, path) = loadSetMM() else {
        print("❌ set.mm database not found!")
        exit(1)
    }

    print("   Found: \(path)")
    if let begin = beginLabel {
        print("   Starting from: \(begin)")
    }
    if let stop = stopLabel {
        print("   Stopping at: \(stop)")
    }
    print()

    let verifier = MetamathVerifier()
    let startTime = Date()

    do {
        try verifier.verify(content: content, beginLabel: beginLabel, stopLabel: stopLabel)
        let elapsed = Date().timeIntervalSince(startTime)

        var theoremCount = 0
        for (_, stmt) in verifier.labels {
            if case .assertion(.provable, _) = stmt {
                theoremCount += 1
            }
        }

        print("✅ Partial verification passed!")
        print("   Theorems processed: \(theoremCount)")
        print("   Time: \(String(format: "%.2f", elapsed))s")
    } catch let error as MMError {
        print("❌ Verification failed: \(error.errorDescription ?? String(describing: error))")
        exit(1)
    } catch {
        print("❌ Unexpected error: \(error)")
        exit(1)
    }
}

// MARK: - Run Tests

struct TestRunner {
    static func main() {
        let args = CommandLine.arguments

        // Parse command line arguments
        var runFullVerification = true
        var beginLabel: String? = nil
        var stopLabel: String? = nil
        var skipBasicTests = false

        var i = 1
        while i < args.count {
            switch args[i] {
            case "--help", "-h":
                printUsage()
                return
            case "--quick":
                // Quick mode: only run basic tests, skip full verification
                runFullVerification = false
            case "--full":
                // Full mode: run complete set.mm verification (default)
                runFullVerification = true
            case "--begin":
                if i + 1 < args.count {
                    i += 1
                    beginLabel = args[i]
                }
            case "--stop":
                if i + 1 < args.count {
                    i += 1
                    stopLabel = args[i]
                }
            case "--skip-basic":
                skipBasicTests = true
            default:
                print("Unknown argument: \(args[i])")
                printUsage()
                exit(1)
            }
            i += 1
        }

        print("╔════════════════════════════════════════════════════════╗")
        print("║    Metamath Verifier Test Suite                        ║")
        print("║    Full Verification of set.mm Database                ║")
        print("╚════════════════════════════════════════════════════════╝")
        print()

        if !skipBasicTests {
            print("── Stage 1: Basic Sanity Tests ──")
            print()
            testBasicMM()
            print()
            testProofVerification()
            print()
        }

        // Always run ProofEngine tests
        print("── Stage 1.5: ProofEngine Tests ──")
        print()
        runAllProofEngineTests()
        print()

        if runFullVerification {
            print("── Stage 2: Full set.mm Verification ──")
            print()

            if beginLabel != nil || stopLabel != nil {
                testPartialVerification(beginLabel: beginLabel, stopLabel: stopLabel)
            } else {
                testSetMMVerification()
            }
            print()
        } else {
            print("── Skipping full verification (--quick mode) ──")
            print()
        }

        print("╔════════════════════════════════════════════════════════╗")
        print("║    All tests completed successfully!                   ║")
        print("╚════════════════════════════════════════════════════════╝")
    }

    static func printUsage() {
        print("""
        Metamath Verifier Test Suite

        USAGE:
            TestRunner [OPTIONS]

        OPTIONS:
            --help, -h      Show this help message
            --quick         Run only basic sanity tests, skip full verification
            --full          Run full set.mm verification (default)
            --begin LABEL   Start verification at the specified label
            --stop LABEL    Stop verification at the specified label
            --skip-basic    Skip basic sanity tests, only run set.mm verification

        EXAMPLES:
            TestRunner                      # Run all tests including full verification
            TestRunner --quick              # Run only basic tests
            TestRunner --begin ax-mp        # Start verification from ax-mp
            TestRunner --stop mathbox       # Stop before mathbox theorems
            TestRunner --skip-basic --full  # Only run set.mm verification

        The verifier checks every proof in the set.mm database (~40,000 theorems)
        to ensure the Metamath framework is correctly implemented.
        """)
    }
}
