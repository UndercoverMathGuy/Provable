import Foundation
import ProofEngine
import MM

struct PrePopulatedAssume: Sendable {
    let expressions: [String]
    let condition: Condition
}

struct PrePopulatedCases: Sendable {
    let splitVariable: String
    let specs: [CaseSpec]
}

struct LessonPlan {
    let lessonId: Int
    let title: String
    let goalExpressions: [String]
    let goalCondition: Condition
    let preRegisteredTheorems: [(label: String, entry: TheoremEntry)]
    let hintText: String
    let prePopulatedAssumes: [PrePopulatedAssume]
    let prePopulatedCases: PrePopulatedCases?

    init(
        lessonId: Int,
        title: String,
        goalExpressions: [String],
        goalCondition: Condition,
        preRegisteredTheorems: [(label: String, entry: TheoremEntry)],
        hintText: String,
        prePopulatedAssumes: [PrePopulatedAssume],
        prePopulatedCases: PrePopulatedCases? = nil
    ) {
        self.lessonId = lessonId
        self.title = title
        self.goalExpressions = goalExpressions
        self.goalCondition = goalCondition
        self.preRegisteredTheorems = preRegisteredTheorems
        self.hintText = hintText
        self.prePopulatedAssumes = prePopulatedAssumes
        self.prePopulatedCases = prePopulatedCases
    }

    static func plan(for lessonId: Int) -> LessonPlan {
        switch lessonId {
        // LESSON 1: Sum of Even Numbers is Even
        case 1:
            return LessonPlan(
                lessonId: 1,
                title: "Sum of Even Numbers is Even",
                goalExpressions: ["a + b"],
                goalCondition: .isEven,
                preRegisteredTheorems: [],
                hintText: "Start by assuming a and b are both even",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["a"], condition: .isEven),
                    PrePopulatedAssume(expressions: ["b"], condition: .isEven),
                ]
            )
        // LESSON 2: Product of Odd Numbers is Odd
        case 2:
            return LessonPlan(
                lessonId: 2,
                title: "Product of Odd Numbers is Odd",
                goalExpressions: ["a * b"],
                goalCondition: .isOdd,
                preRegisteredTheorems: [],
                hintText: "Start by assuming a and b are both odd",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["a"], condition: .isOdd),
                    PrePopulatedAssume(expressions: ["b"], condition: .isOdd),
                ]
            )
        // LESSON 3: Product of Consecutive Numbers is Even
        case 3:
            return LessonPlan(
                lessonId: 3,
                title: "Product of Consecutive Numbers is Even",
                goalExpressions: ["n * (n + 1)"],
                goalCondition: .isEven,
                preRegisteredTheorems: [],
                hintText: "Two approaches: expand n·(n+1) = n² + n, OR split into cases (n even/odd)",
                prePopulatedAssumes: [],
                prePopulatedCases: PrePopulatedCases(
                    splitVariable: "n",
                    specs: [
                        CaseSpec(condition: .isEven, expressions: ["n"]),
                        CaseSpec(condition: .isOdd, expressions: ["n"])
                    ]
                )
            )
        // LESSON 4: Chain of Division
        case 4:
            return LessonPlan(
                lessonId: 4,
                title: "Chain of Division",
                goalExpressions: ["a", "c"],
                goalCondition: .divides,
                preRegisteredTheorems: [],
                hintText: "Assume a divides b and b divides c",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["a", "b"], condition: .divides),
                    PrePopulatedAssume(expressions: ["b", "c"], condition: .divides),
                ]
            )
        // LESSON 5: Even Numbers Have Even Squares
        case 5:
            return LessonPlan(
                lessonId: 5,
                title: "Even Numbers Have Even Squares",
                goalExpressions: ["n^2"],
                goalCondition: .isEven,
                preRegisteredTheorems: [],
                hintText: "Assume n is even",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["n"], condition: .isEven),
                ]
            )
        // LESSON 6: Odd Numbers Have Odd Squares
        case 6:
            return LessonPlan(
                lessonId: 6,
                title: "Odd Numbers Have Odd Squares",
                goalExpressions: ["n^2"],
                goalCondition: .isOdd,
                preRegisteredTheorems: [],
                hintText: "Assume n is odd",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["n"], condition: .isOdd),
                ]
            )
        // LESSON 7: Even Square Implies Even Number
        case 7:
            return LessonPlan(
                lessonId: 7,
                title: "Even Square Implies Even Number",
                goalExpressions: ["n"],
                goalCondition: .isEven,
                preRegisteredTheorems: [],
                hintText: "Assume n is odd, use odd(n) → odd(n²) from lesson 6, then find the contradiction!",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["n^2"], condition: .isEven),
                    PrePopulatedAssume(expressions: ["n"], condition: .isOdd),
                ]
            )
        // LESSON 8: Dividing a Sum
        case 8:
            return LessonPlan(
                lessonId: 8,
                title: "Dividing a Sum",
                goalExpressions: ["a", "b + c"],
                goalCondition: .divides,
                preRegisteredTheorems: [],
                hintText: "Assume a divides b and a divides c",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["a", "b"], condition: .divides),
                    PrePopulatedAssume(expressions: ["a", "c"], condition: .divides),
                ]
            )
        // LESSON 9: Square Root of 2 is Irrational
        case 9:
            return LessonPlan(
                lessonId: 9,
                title: "Square Root of 2 is Irrational",
                goalExpressions: ["2^(1/2)"],
                goalCondition: .isIrrational,
                preRegisteredTheorems: [
                    ("square_even_implies_even", TheoremEntry(
                        name: "square_even_implies_even",
                        hypotheses: [["even", "(", "(", "x", "^", "2", ")", ")"]],
                        conclusion: ["even", "(", "x", ")"],
                        variables: ["x"]
                    ))
                ],
                hintText: "Assume √2 is rational with witnesses a, b",
                prePopulatedAssumes: [
                    PrePopulatedAssume(expressions: ["2^(1/2)"], condition: .isRational),
                ]
            )
        default:
            return LessonPlan(
                lessonId: lessonId,
                title: "Unknown",
                goalExpressions: [],
                goalCondition: .isEven,
                preRegisteredTheorems: [],
                hintText: "",
                prePopulatedAssumes: []
            )
        }
    }
}
