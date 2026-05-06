import SwiftUI

struct ReferenceView: View {
    var body: some View {
        List {
            Section("Definitions") {
                DisclosureGroup("Even") {
                    Text("An integer n is even if n = 2k for some integer k")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Odd") {
                    Text("An integer n is odd if n = 2k + 1 for some integer k")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Divides") {
                    Text("a divides b (written a | b) if b = ak for some integer k")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Rational") {
                    Text("A number is rational if it can be expressed as a/b where a, b are integers and b ≠ 0")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Irrational") {
                    Text("A number is irrational if it cannot be expressed as a ratio of integers")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Proof Techniques") {
                DisclosureGroup("Direct Proof") {
                    Text("Assume the hypothesis, use definitions and algebra to derive the conclusion")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Proof by Contradiction") {
                    Text("Assume the opposite of what you want to prove, derive a logical contradiction")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Proof by Cases") {
                    Text("Split into exhaustive cases, prove the result holds in each case")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Block Types") {
                DisclosureGroup("Assume") {
                    Text("State a hypothesis — the starting point of your proof")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Introduce") {
                    Text("Name a new variable using a definition (e.g. let k = n/2)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Algebra") {
                    Text("Show that two expressions are equal through algebraic manipulation")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Therefore") {
                    Text("Derive a new fact from your previous steps")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Use") {
                    Text("Apply a previously proven theorem")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Cases") {
                    Text("Split into exhaustive cases (e.g. even or odd)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                DisclosureGroup("Contradiction") {
                    Text("Identify two contradicting facts to close a proof by contradiction")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.appBackground)
        .navigationTitle("Reference Guide")
    }
}
