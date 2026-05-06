import Foundation

// MARK: - Centralized Lesson Hints
// Edit all splash screen and inline hint text here!

enum LessonHints {
    
    // MARK: - Splash Screen Content
    
    struct SplashPage {
        let title: String
        let body: String
    }
    
    /// Splash screen pages for each lesson (shown before proof starts)
    static func splashPages(for lessonId: Int, lessonTitle: String, lessonHint: String) -> [SplashPage] {
        switch lessonId {
            
        // MARK: Lesson 1 - Sum of Evens (Splash)
        case 1: return [
            SplashPage(title: "Even Numbers", body: """
                A number is **even** when we can write it as 2 times some integer (positive or negative whole number).

                $n = 2k$

                Examples:
                $2 = 2 ⋅ 1$ (where $k = 1$)
                $4 = 2 ⋅ 2$ (where $k = 2$)
                $-2 = 2 ⋅ -1$ (where $k = -1$)

                Yes, even *0* works here ($0 = 2 ⋅ 0$).
            """),
            SplashPage(title: "Witnesses", body: """
                When we assume a number is even, there exists some integer that makes the $= 2k$ part work.

                We call this number a **witness** — it proves the number is even.

                So when we assume *a* is even, we get $a = 2j$. Here, *j* is our witness.
            """),
            SplashPage(title: "Sum of Evens", body: """
                Our goal: show that the **sum of any two even numbers is even**.

                For even *a* and *b*, we want to show $a + b = 2 ⋅ (something)$.

                Since *a* and *b* are both even, we can write them as $2j$ and $2k$:

                $2j + 2k = 2 ⋅ (something)$

                That's our target.
            """),
        ]

        // MARK: Lesson 2 - Product of Odd Numbers (Splash)
        case 2: return [
            SplashPage(title: "Odd Numbers", body: """
                **Odd** numbers are **1 more** than an even number.

                $n = 2k + 1$

                Examples:
                $3 = 2 ⋅ 1 + 1$ (where $k = 1$)
                $5 = 2 ⋅ 2 + 1$ (where $k = 2$)
                $-1 = 2 ⋅ -1 + 1$ (where $k = -1$)

                Keep track of the $+ 1$ throughout the proof.
            """),
            SplashPage(title: "Product of Odds", body: """
                We want to show the **product of any two odd numbers is odd**.

                For odd *a* and *b*:

                $(2j + 1) ⋅ (2k + 1) = 2 ⋅ (something) + 1$

                Let's expand and see what happens.
            """),
        ]

        // MARK: Lesson 3 - Product of Consecutive Integers (Splash)
        case 3: return [
            SplashPage(title: "Consecutive Numbers", body: """
                Our goal: prove that the **product of consecutive numbers** — *n* and $n + 1$ — is always even.

                Of any two consecutive numbers, **one is always even**.

                Examples:
                $3$ and $4$ — $4$ is even
                $16$ and $17$ — $16$ is even
                $-5$ and $-4$ — $-4$ is even
            """),
            SplashPage(title: "Splitting Cases", body: """
                Since one of *n* and $n + 1$ is even, we split into **cases**.

                **Case 1**: *n* is even
                **Case 2**: *n* is odd (so $n + 1$ is even)

                These cases are **exhaustive** — no other possibilities. If we prove both, we've proved it for all *n*.
            """),
            SplashPage(title: "Product of Consecutives", body: """
                We use **witnesses** for each case.

                **Case 1**: *n* is even, so $n = 2j$.
                Then $n ⋅ (n + 1) = 2j ⋅ (2j + 1)$.

                **Case 2**: *n* is odd, so $n + 1$ is even, meaning $n + 1 = 2k$.
                Then $n ⋅ (n + 1) = n ⋅ 2k$.

                For both, factor out the 2 to get $2 ⋅ (something)$.
            """),
        ]
            
        // MARK: Lesson 4 - Transitivity of Divisibility (Splash)
        case 4: return [
            SplashPage(title: "Divisibility", body: """
                We say *a* **divides** *b* (written $a | b$) when *b* is a whole-number multiple of *a*.

                $a | b$ means $b = a ⋅ k$ for some integer *k*.

                Examples:
                $3 | 12$ because $12 = 3 ⋅ 4$ (here *k* = 4)
                $5 | -15$ because $-15 = 5 ⋅ -3$ (here *k* = -3)
                $4 | 12$ because $12 = 4 ⋅ 3$ (here *k* = 3)

                Just like with even numbers, assuming $a | b$ gives us a **witness** *k* where $b = a ⋅ k$.
            """),
            SplashPage(title: "Transitivity of Divides", body: """
                Our goal: if $a | b$ and $b | c$, then $a | c$.

                In words: if *a* divides *b*, and *b* divides *c*, then *a* must also divide *c*.

                Each assumption gives us a witness:
                $a | b$ gives $b = a ⋅ j$
                $b | c$ gives $c = b ⋅ k$

                We need to chain these together to show $c = a ⋅ (something)$.
            """),
        ]
            
        // MARK: Lesson 5 - Even Squared is Even (Splash)
        case 5: return [
            SplashPage(title: "Even Squared is Even", body: """
                Our goal: show that if *n* is even, then $n^2$ is also even.

                Since *n* is even, we get $n = 2j$.

                Squaring both sides:

                $n^2 = (2j)^2 = 4j^2$

                We need to show this is $2 ⋅ (something)$ — go for it.
            """),
        ]
            
        // MARK: Lesson 6 - Odd Squared is Odd (Splash)
        case 6: return [
            SplashPage(title: "Odd Squared is Odd", body: """
                Our goal: show that if *n* is odd, then $n^2$ is also odd.

                Since *n* is odd, we have $n = 2j + 1$.

                Squaring:

                $n^2 = (2j + 1)^2$

                Expand and rearrange to fit the odd format $2 ⋅ (something) + 1$. Watch for the $+ 1$ that has to come out.
            """),
        ]
            
        // MARK: Lesson 7 - Even Square Means Even Number (Splash)
        case 7: return [
            SplashPage(title: "Going Backwards", body: """
                We just showed: if *n* is even, then $n^2$ is even.

                Now we want the **reverse**: if $n^2$ is even, then *n* is even.

                This is harder. We can't just assume *n* is even — that's what we're trying to prove. So we need a different approach.
            """),
            SplashPage(title: "Contrapositive", body: """
                Here's the trick: instead of proving "if $n^2$ is even, then *n* is even," we prove the **contrapositive**:

                "If *n* is **not** even (i.e. *n* is odd), then $n^2$ is **not** even (i.e. $n^2$ is odd)."

                These two statements are **logically equivalent** — proving one proves the other.

                And we just proved exactly this in the last lesson: odd squared is odd. So we can apply that result directly.
            """),
            SplashPage(title: "Even Square Implies Even", body: """
                To prove: if $n^2$ is even, then *n* is even.

                We prove the contrapositive: if *n* is odd, then $n^2$ is odd.

                Assume *n* is odd, then apply the **odd squared is odd** theorem we just proved.

                That gives us the contrapositive — which is logically the same as what we set out to prove.
            """),
        ]
            
        // MARK: Lesson 8 - Divisibility of Sum (Splash)
        case 8: return [
            SplashPage(title: "Divisibility of a Sum", body: """
                Our goal: if $a | b$ and $a | c$, then $a | (b + c)$.

                In words: if *a* divides both *b* and *c*, then *a* also divides their sum.

                Each assumption gives us a witness:
                $a | b$ gives $b = a ⋅ j$
                $a | c$ gives $c = a ⋅ k$

                We need to show $b + c = a ⋅ (something)$.
            """),
        ]
            
        // MARK: Lesson 9 - √2 is Irrational (Splash)
        case 9: return [
            SplashPage(title: "Rational Numbers", body: """
                A number is **rational** if it can be written as $p/q$ where *p* and *q* are integers and $q ≠ 0$.

                Examples:
                $1/2$
                $-3/4$
                $5 = 5/1$

                Every rational number can be written in **lowest terms** — where *p* and *q* share no common factors.

                For example, $6/8$ in lowest terms is $3/4$.
            """),
            SplashPage(title: "Proof by Contradiction", body: """
                We want to prove $√2$ is **irrational** — meaning it *cannot* be written as $p/q$.

                Proving something *can't* exist is hard. So we use **proof by contradiction**:

                1. Assume the opposite of what we want to prove
                2. Show that assumption leads to nonsense
                3. Conclude the original must be true

                Here, we'll assume $√2$ *is* rational, and show that breaks something.
            """),
            SplashPage(title: "The Strategy", body: """
                Assume $√2 = p/q$ in lowest terms — so *p* and *q* share no common factors.

                Squaring both sides: $2 = p^2 / q^2$, which gives us $p^2 = 2q^2$.

                From here, we'll show:
                — $p^2$ is even, so *p* is even (using lesson 6)
                — That forces $q^2$ to be even, so *q* is also even

                But if both *p* and *q* are even, they share a factor of 2 — contradicting "lowest terms."

                That contradiction proves $√2$ can't be rational.
            """),
        ]
        default: return [
            SplashPage(title: "", body: "")
        ]
        }
    }
    
    // MARK: - Inline Tutorial Steps
    
    struct InlineHint {
        let text: String
        let stepIndex: Int
        let caseIndex: Int?  // nil = main proof, 0 = Case 1, 1 = Case 2, etc.
        let introducesBlock: String?  // Block type name, e.g. "algebra", "therefore"
        
        /// Regular step hint (main proof)
        init(_ text: String, step: Int, introduces: String? = nil) {
            self.text = text
            self.stepIndex = step
            self.caseIndex = nil
            self.introducesBlock = introduces
        }
        
        /// Case-specific hint (inside a case)
        init(_ text: String, case caseIndex: Int, introduces: String? = nil) {
            self.text = text
            self.stepIndex = -1  // Not step-based
            self.caseIndex = caseIndex
            self.introducesBlock = introduces
        }
    }
    
    /// Inline hints shown during proof (below workspace)
    static func inlineHints(for lessonId: Int) -> [InlineHint] {
        switch lessonId {
            
        // MARK: Lesson 1 - Sum of Even Numbers
        case 1: return [
            InlineHint("Peek at the witnesses *j* and *k* in the **ASSUME** blocks — they get created automatically. Use an **EQUATIONS** block to substitute them into $a + b$.", step: 0, introduces: "algebra"),
            InlineHint("To prove $a + b$ is even, we need to show it's **2 times something** (multiply with `*`) — take a shot.", step: 1),
            InlineHint("Now we've shown $a + b = 2 ⋅ (j + k)$ — that's the even formula. Use **CONCLUDE** to seal the deal.", step: 2, introduces: "therefore"),
        ]

        // MARK: Lesson 2 - Product of Odd Numbers
        case 2: return [
            InlineHint("Just like before, **ASSUME** gives us witnesses *j* and *k*. Expand $a ⋅ b$ with $a = 2j + 1$ and $b = 2k + 1$.", step: 0),
            InlineHint("Now **factor** $4jk + 2j + 2k + 1$ into something like $2 ⋅ (something) + 1$.", step: 1),
            InlineHint("$2 ⋅ (2jk + j + k) + 1$ fits the odd format perfectly — **CONCLUDE** the proof.", step: 2),
        ]

        // MARK: Lesson 3 - Product of Consecutive Integers
        case 3: return [
            InlineHint("*n* is even, so $n = 2j$. Multiply out $n ⋅ (n + 1) = 2j ⋅ (2j + 1)$ — that's **2 times something**, so it's even.", case: 0),
            InlineHint("*n* is odd, so $n + 1$ is even. Write $n + 1 = 2k$. Then $n ⋅ (n + 1) = n ⋅ 2k = 2 ⋅ (nk)$ — also even.", case: 1),
        ]
            
        // MARK: Lesson 4 - Transitivity of Divisibility
        case 4: return [
            InlineHint("Substitute $b = a ⋅ j$ into $c = b ⋅ k$. What does *c* become?", step: 1),
            InlineHint("You now have $c = a ⋅ (jk)$ — that's *a* times an integer, so $a | c$. That's our proof!", step: 2),
        ]
            
        // MARK: Lesson 5 - Even Squared is Even
        case 5: return [
            InlineHint("We have $n = 2j$. Compute $n^2 = (2j)^2 = 4j^2$.", step: 0),
            InlineHint("Factor out the 2: $4j^2 = 2 ⋅ (2j^2)$. That's even.", step: 1),
        ]
            
        // MARK: Lesson 6 - Odd Squared is Odd
        case 6: return [
            InlineHint("We have $n = 2j + 1$. Expand $(2j + 1)^2 = 4j^2 + 4j + 1$.", step: 0),
            InlineHint("Factor: $4j^2 + 4j + 1 = 2 ⋅ (2j^2 + 2j) + 1$. That fits the odd format.", step: 1),
        ]
            
        // MARK: Lesson 7 - Even Square Means Even Number
        case 7: return [
            InlineHint("Apply the **odd squared is odd** theorem to get $n^2$ is odd.", step: 0, introduces: "applyTheorem"),
            InlineHint("We've shown: *n* odd implies $n^2$ odd. That's the contrapositive — finish the proof with the contradiction.", step: 1, introduces: "contradiction"),
        ]
            
        // MARK: Lesson 8 - Divisibility of Sum
        case 8: return [
            InlineHint("From $a | b$, we have $b = a ⋅ j$. From $a | c$, we have $c = a ⋅ k$. Add them: $b + c = a ⋅ j + a ⋅ k$.", step: 0),
            InlineHint("Factor out *a*.", step: 1),
            InlineHint("$b + c = a ⋅ (j + k)$ — that's *a* times an integer, so $a | (b + c)$. Finish the proof.", step: 2),
        ]

        // MARK: Lesson 8 - √2 is Irrational
        case 9: return [
            InlineHint("Assume $√2 = j/k$ in lowest terms. Square both sides to get $j^2 = 2k^2$.", step: 0),
            InlineHint("$j^2 = 2k^2$ means $j^2$ is even - CONCLUDE this. ", step: 1),
            InlineHint("Apply the **even square implies even** theorem from lesson 6 — *j* is even.", step: 2, introduces:"applyTheorem"),
            InlineHint("Use the Define Variable to define a new variable such that $j = 2m$ - the even representation of $j$. Therefore, $m = j / 2$", step: 3),
            InlineHint("Substitute this into $j^2 = 2k^2$ to get $4m^2 = 2k^2$", step: 4),
            InlineHint("So, $k^2 = 2m^2$", step: 5),
            InlineHint("$k^2 = 2m^2$ means $k^2$ is even - CONCLUDE this", step: 6),
            InlineHint("We use the same theorem as before to show that *k* is even too", step: 7, introduces:"applyTheorem"),
            InlineHint("Both *j* and *k* are even, so they share a factor of 2. But we assumed lowest terms — contradiction. Finish it.", step: 8, introduces:"contradiction"),
        ]
            
        default: return []
        }
    }
}

