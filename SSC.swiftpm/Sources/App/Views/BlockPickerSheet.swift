import SwiftUI
import ProofEngine
import CAS

struct BlockPickerSheet: View {
    var viewModel: WorkshopViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedBlockType: BlockType? = nil

    enum BlockType: String, CaseIterable, Identifiable {
        case assume = "Assume"
        case introduce = "Define Variable"
        case algebra = "Equations"
        case therefore = "Conclude"
        case useTheorem = "Apply Theorem"
        case contradiction = "Contradiction"
        case cases = "What If"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .assume: return "arrow.down.to.line"
            case .introduce: return "plus.forwardslash.minus"
            case .algebra: return "equal"
            case .therefore: return "arrow.right"
            case .useTheorem: return "book"
            case .contradiction: return "bolt.fill"
            case .cases: return "arrow.branch"
            }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let blockType = selectedBlockType {
                    blockForm(for: blockType)
                } else {
                    blockTypeList
                }
            }
            .navigationTitle(selectedBlockType?.rawValue ?? "Add Step")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var blockTypeList: some View {
        List {
            ForEach(BlockType.allCases) { blockType in
                if blockType == .useTheorem && viewModel.plan.preRegisteredTheorems.isEmpty {
                    Label {
                        VStack(alignment: .leading) {
                            Text(blockType.rawValue)
                            Text("No theorems available")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: blockType.icon)
                    }
                    .foregroundStyle(.secondary)
                } else {
                    Button {
                        selectedBlockType = blockType
                    } label: {
                        Label(blockType.rawValue, systemImage: blockType.icon)
                    }
                    .accessibilityLabel(blockType.rawValue)
                    .accessibilityHint("Add a \(blockType.rawValue) block to your proof")
                }
            }
        }
    }

    @ViewBuilder
    private func blockForm(for blockType: BlockType) -> some View {
        switch blockType {
        case .assume:
            AssumeForm(viewModel: viewModel, dismiss: dismiss)
        case .introduce:
            IntroduceForm(viewModel: viewModel, dismiss: dismiss)
        case .algebra:
            AlgebraForm(viewModel: viewModel, dismiss: dismiss)
        case .therefore:
            ThereforeForm(viewModel: viewModel, dismiss: dismiss)
        case .useTheorem:
            UseTheoremForm(viewModel: viewModel, dismiss: dismiss)
        case .contradiction:
            ContradictionForm(viewModel: viewModel, dismiss: dismiss)
        case .cases:
            CasesConfigForm(viewModel: viewModel, dismiss: dismiss)
        }
    }
}

// MARK: - Assume Form

private struct AssumeForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var expressionText = ""
    @State private var divisorText = ""
    @State private var condition: Condition = .isEven
    @State private var error: String?

    var body: some View {
        Form {
            Section("Variable Name") {
                TextField("e.g. a", text: $expressionText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if let preview = previewSubtitle {
                    Text(preview)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if condition == .divides {
                Section("Divisor") {
                    TextField("e.g. b", text: $divisorText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }
            Section("Condition") {
                ConditionPicker(condition: $condition, expressionText: combinedExpressionText)
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    /// Combined expression text for display (handles divides binary input)
    private var combinedExpressionText: String {
        if condition == .divides {
            let a = expressionText.trimmingCharacters(in: .whitespaces)
            let b = divisorText.trimmingCharacters(in: .whitespaces)
            if !a.isEmpty || !b.isEmpty {
                return "\(a), \(b)"
            }
        }
        return expressionText
    }

    private var previewSubtitle: String? {
        let exprRaw = expressionText.trimmingCharacters(in: .whitespaces)
        guard !exprRaw.isEmpty else { return nil }
        let expr = prettyPrint(exprRaw)

        switch condition {
        case .isEven:
            let w = viewModel.peekWitnessName()
            return "so \(expr) = 2\u{00B7}\(w) for some integer \(w)"
        case .isOdd:
            let w = viewModel.peekWitnessName()
            return "so \(expr) = 2\u{00B7}\(w) + 1 for some integer \(w)"
        case .divides:
            let bRaw = divisorText.trimmingCharacters(in: .whitespaces)
            guard !bRaw.isEmpty else { return nil }
            let b = prettyPrint(bRaw)
            let w = viewModel.peekWitnessName()
            return "so \(b) = \(expr)\u{00B7}\(w) for some integer \(w)"
        case .isRational:
            let w1 = viewModel.peekWitnessName(offset: 0)
            let w2 = viewModel.peekWitnessName(offset: 1)
            return "so \(expr) = \(w1)/\(w2) for integers \(w1), \(w2)"
        case .isIrrational, .isPrime, .coprime:
            return nil
        }
    }
    
    /// Prettify an expression string while preserving user's ordering and brackets
    private func prettyPrint(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return trimmed }
        
        var result = trimmed
            .replacingOccurrences(of: "*", with: "·")
            .replacingOccurrences(of: "sqrt(", with: "√(")
        
        // Handle ^(1/2) or ^1/2 -> √ prefix
        if let regex = try? NSRegularExpression(pattern: #"(\w+)\^\(1/2\)"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√$1")
        }
        if let regex = try? NSRegularExpression(pattern: #"(\w+)\^1/2"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√$1")
        }
        if let regex = try? NSRegularExpression(pattern: #"\(([^)]+)\)\^\(1/2\)"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√($1)")
        }
        if let regex = try? NSRegularExpression(pattern: #"\(([^)]+)\)\^1/2"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√($1)")
        }
        
        let superscripts: [String: String] = [
            "^0": "⁰", "^1": "¹", "^2": "²", "^3": "³", "^4": "⁴",
            "^5": "⁵", "^6": "⁶", "^7": "⁷", "^8": "⁸", "^9": "⁹"
        ]
        for (pattern, replacement) in superscripts {
            result = result.replacingOccurrences(of: pattern, with: replacement)
        }
        return result
    }

    private func execute() {
        var expressions: [String]
        if condition == .divides {
            let a = expressionText.trimmingCharacters(in: .whitespaces)
            let b = divisorText.trimmingCharacters(in: .whitespaces)
            expressions = [a, b].filter { !$0.isEmpty }
        } else {
            expressions = expressionText
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }

        let block = ProofBlock.assume(expressions: expressions, condition: condition)
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Introduce Form

private struct IntroduceForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var variableName = ""
    @State private var definition = ""
    @State private var error: String?

    var body: some View {
        Form {
            Section("Variable Name") {
                TextField("e.g. k", text: $variableName)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Section("Definition") {
                TextField("e.g. a / 2", text: $definition)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    private func execute() {
        let block = ProofBlock.introduce(
            name: variableName.trimmingCharacters(in: .whitespaces),
            definition: definition.trimmingCharacters(in: .whitespaces)
        )
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Algebra Form

private struct AlgebraForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var equationsText = ""
    @State private var error: String?
    @State private var validationMessage: String?
    @State private var validationTask: Task<Void, Never>?
    @FocusState private var isEditorFocused: Bool

    var body: some View {
        Form {
            Section("Equations (one per line)") {
                TextEditor(text: $equationsText)
                    .font(.body.monospaced())
                    .frame(minHeight: 120)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($isEditorFocused)
                    .onChange(of: equationsText) { _, _ in
                        scheduleValidation()
                    }
                    .onChange(of: isEditorFocused) { _, focused in
                        if !focused { runValidation() }
                    }
            }
            if let validationMessage {
                Section("Check") {
                    Text(validationMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            ProofContextSummary(viewModel: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    private func scheduleValidation() {
        validationTask?.cancel()
        validationTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            runValidation()
        }
    }

    private func runValidation() {
        let equations = parseEquations()
        guard !equations.isEmpty else {
            validationMessage = nil
            return
        }
        validationMessage = viewModel.validateAlgebra(equations: equations)
    }

    private func parseEquations() -> [String] {
        equationsText
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private func execute() {
        let equations = parseEquations()

        let block = ProofBlock.algebra(equations: equations)
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Therefore Form

private struct ThereforeForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var expressionText = ""
    @State private var divisorText = ""
    @State private var condition: Condition = .isEven
    @State private var error: String?

    var body: some View {
        Form {
            Section("Expression") {
                TextField("e.g. a + b", text: $expressionText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            if condition == .divides {
                Section("Divisor") {
                    TextField("e.g. b", text: $divisorText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            }
            Section("Condition") {
                ConditionPicker(condition: $condition, expressionText: combinedExpressionText)
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            ProofContextSummary(viewModel: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    private var combinedExpressionText: String {
        if condition == .divides {
            let a = expressionText.trimmingCharacters(in: .whitespaces)
            let b = divisorText.trimmingCharacters(in: .whitespaces)
            if !a.isEmpty || !b.isEmpty {
                return "\(a), \(b)"
            }
        }
        return expressionText
    }

    private func execute() {
        var expressions: [String]
        if condition == .divides {
            let a = expressionText.trimmingCharacters(in: .whitespaces)
            let b = divisorText.trimmingCharacters(in: .whitespaces)
            expressions = [a, b].filter { !$0.isEmpty }
        } else {
            expressions = expressionText
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }

        // Prefer a semantic match against the goal's MM statement when possible
        let block: ProofBlock
        if let goal = viewModel.proofContext.goalStatement {
            do {
                let mmStmt = try viewModel.proofContext.buildPredicateStmtForComparison(
                    expressions: expressions,
                    condition: condition
                )
                let goalMatch = mmStmt == goal
                if goalMatch {
                    block = ProofBlock.conclude(
                        expressions: expressions,
                        condition: condition,
                        references: []
                    )
                } else {
                    block = ProofBlock.therefore(
                        expressions: expressions,
                        condition: condition,
                        references: []
                    )
                }
            } catch {
                let message = (error as NSError).localizedDescription
                self.error = message
                return
            }
        } else {
            block = ProofBlock.therefore(
                expressions: expressions,
                condition: condition,
                references: []
            )
        }
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Conclude Form

private struct ConcludeForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var expressionText = ""
    @State private var condition: Condition = .isEven
    @State private var error: String?

    init(viewModel: WorkshopViewModel, dismiss: DismissAction) {
        self.viewModel = viewModel
        self.dismiss = dismiss
        _expressionText = State(initialValue: viewModel.plan.goalExpressions.joined(separator: ", "))
        _condition = State(initialValue: viewModel.plan.goalCondition)
    }

    var body: some View {
        Form {
            Section("Expression") {
                TextField("e.g. a + b", text: $expressionText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Section("Condition") {
                ConditionPicker(condition: $condition, expressionText: expressionText)
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            ProofContextSummary(viewModel: viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    private func execute() {
        let expressions = expressionText
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let block = ProofBlock.conclude(
            expressions: expressions,
            condition: condition,
            references: []
        )
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Use Theorem Form

private struct UseTheoremForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var selectedLabel: String = ""
    @State private var error: String?

    init(viewModel: WorkshopViewModel, dismiss: DismissAction) {
        self.viewModel = viewModel
        self.dismiss = dismiss
        _selectedLabel = State(initialValue: viewModel.plan.preRegisteredTheorems.first?.label ?? "")
    }

    var body: some View {
        Form {
            Section("Theorem") {
                Picker("Theorem", selection: $selectedLabel) {
                    ForEach(viewModel.plan.preRegisteredTheorems, id: \.label) { theorem in
                        Text(theorem.label).tag(theorem.label)
                    }
                }
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Execute", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
            }
        }
    }

    private func execute() {
        let block = ProofBlock.use(
            theoremLabel: selectedLabel,
            references: []
        )
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }
}

// MARK: - Contradiction Form

private struct ContradictionForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var selectedIndex: Int? = nil
    @State private var error: String?

    /// All visible steps that have a condition with a contradictory pair
    private var contradictableSteps: [(visibleIndex: Int, step: ProofStep)] {
        viewModel.steps
            .filter { !$0.isHidden }
            .compactMap { step in
                guard let condition = step.result.condition,
                      condition.contradicts != nil else { return nil }
                return (visibleIndex: step.index, step: step)
            }
    }

    var body: some View {
        Form {
            Section("Select the statement to contradict") {
                if contradictableSteps.isEmpty {
                    Text("No statements with known contradictions yet.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(contradictableSteps, id: \.step.id) { item in
                        Button {
                            selectedIndex = item.visibleIndex
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: selectedIndex == item.visibleIndex ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedIndex == item.visibleIndex ? .blue : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(stepLabel(item.step))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(stepColor(item.step))
                                    Text(item.step.displayText)
                                        .font(.callout)
                                        .foregroundStyle(.primary)
                                }
                            }
                        }
                    }
                }
            }
            if let error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Contradict", action: execute)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
                    .disabled(selectedIndex == nil)
            }
        }
    }

    private func execute() {
        guard let selected = selectedIndex else { return }
        // The ViewModel's executeBlock for .contradiction does auto-find,
        // but we want to give it a hint. We pass the selected ref as ref1
        // and let the engine find its contradictory partner.
        // Actually, we search for the pair ourselves here since we have the steps.
        let results = viewModel.proofContext.blockResults
        guard selected < results.count,
              let condition = results[selected].condition,
              let opposite = condition.contradicts else {
            error = "Selected statement has no known contradiction"
            return
        }

        // Find the contradictory partner
        var partnerIndex: Int? = nil
        let selectedTokens = extractExprTokens(from: results[selected].primaryMMStmt)
        for i in 0..<results.count where i != selected {
            guard results[i].condition == opposite else { continue }
            let tokens = extractExprTokens(from: results[i].primaryMMStmt)
            if tokens == selectedTokens {
                partnerIndex = i
                break
            }
        }

        guard let partner = partnerIndex else {
            error = "No contradictory statement found for the selected step"
            return
        }

        let block = ProofBlock.contradiction(ref1: selected, ref2: partner)
        viewModel.executeBlock(block)

        if viewModel.lastError == nil {
            dismiss()
        } else {
            error = viewModel.lastError
        }
    }

    private func extractExprTokens(from stmt: [String]) -> [String] {
        guard stmt.count >= 3, stmt[1] == "(", stmt.last == ")" else { return stmt }
        return Array(stmt[2..<(stmt.count - 1)])
    }

    private func stepLabel(_ step: ProofStep) -> String {
        switch step.result {
        case .assumption: return "Assume"
        case .derivation: return "Therefore"
        case .theoremApplication: return "Theorem"
        case .conclusion: return "Conclude"
        default: return "Step"
        }
    }

    private func stepColor(_ step: ProofStep) -> Color {
        switch step.result {
        case .assumption: return .blue
        case .derivation: return .green
        case .theoremApplication: return .purple
        case .conclusion: return .green
        default: return .gray
        }
    }
}

// MARK: - Cases Config Form

private struct CasesConfigForm: View {
    var viewModel: WorkshopViewModel
    var dismiss: DismissAction

    @State private var splitVariable = ""

    var body: some View {
        Form {
            Section("Split Variable") {
                TextField("e.g. n", text: $splitVariable)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            Section("Cases") {
                if !splitVariable.trimmingCharacters(in: .whitespaces).isEmpty {
                    let v = splitVariable.trimmingCharacters(in: .whitespaces)
                    let w0 = viewModel.peekWitnessName(offset: 0)
                    let w1 = viewModel.peekWitnessName(offset: 1)
                    HStack(spacing: 4) {
                        Text("Case 1:")
                            .font(.caption.weight(.semibold))
                        Text("\(v) is even")
                            .font(.caption)
                        Spacer()
                        Text("\(v) = 2·\(w0)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 4) {
                        Text("Case 2:")
                            .font(.caption.weight(.semibold))
                        Text("\(v) is odd")
                            .font(.caption)
                        Spacer()
                        Text("\(v) = 2·\(w1) + 1")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Enter a variable to see case preview")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: addCases)
                    .fontWeight(.semibold)
                    .tint(.accentColor)
                    .disabled(splitVariable.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func addCases() {
        let v = splitVariable.trimmingCharacters(in: .whitespaces)
        guard !v.isEmpty else { return }
        let specs = [
            CaseSpec(condition: .isEven, expressions: [v]),
            CaseSpec(condition: .isOdd, expressions: [v])
        ]
        viewModel.insertCasesBlock(splitVariable: v, specs: specs)
        dismiss()
    }
}

// MARK: - Proof Context Summary

private struct ProofContextSummary: View {
    var viewModel: WorkshopViewModel

    private var visibleSteps: [ProofStep] {
        viewModel.steps.filter { !$0.isHidden }
    }

    var body: some View {
        if !visibleSteps.isEmpty {
            Section("Established So Far") {
                ForEach(visibleSteps) { step in
                    HStack(spacing: 8) {
                        Text("\(step.index)")
                            .font(.caption2.weight(.bold))
                            .frame(width: 20, height: 20)
                            .background(color(for: step).opacity(0.15))
                            .foregroundStyle(color(for: step))
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(label(for: step))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(color(for: step))
                            Text(step.displayText)
                                .font(.caption)
                                .foregroundStyle(.primary)
                            if let subtitle = step.subtitleText {
                                Text(subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func label(for step: ProofStep) -> String {
        switch step.result {
        case .assumption: return "Assume"
        case .introduction: return "Introduce"
        case .algebraVerification: return "Algebra"
        case .derivation: return "Therefore"
        case .theoremApplication: return "Theorem"
        case .conclusion: return "Conclude"
        case .casesSplit: return "Cases"
        case .contradiction: return "Contradiction"
        }
    }

    private func color(for step: ProofStep) -> Color {
        switch step.result {
        case .assumption: return .blue
        case .introduction: return .gray
        case .algebraVerification: return .gray
        case .derivation: return .green
        case .theoremApplication: return .purple
        case .conclusion: return .green
        case .casesSplit: return .orange
        case .contradiction: return .red
        }
    }
}

// MARK: - Shared Components

private struct ConditionPicker: View {
    @Binding var condition: Condition
    var expressionText: String = ""

    var body: some View {
        Picker("Condition", selection: $condition) {
            ForEach(Condition.allCases, id: \.self) { cond in
                Text(cond.displayName(for: expressionText)).tag(cond)
            }
        }
    }
}

// MARK: - Condition Display Name

extension Condition {
    var displayName: String {
        switch self {
        case .isEven: return "even"
        case .isOdd: return "odd"
        case .divides: return "divides"
        case .isRational: return "rational"
        case .isIrrational: return "irrational"
        case .isPrime: return "prime"
        case .coprime: return "coprime"
        }
    }

    func displayName(for expressionText: String) -> String {
        let trimmed = expressionText.trimmingCharacters(in: .whitespaces)
        let placeholder = trimmed.isEmpty ? "_" : trimmed
        let parts = trimmed.split(separator: ",").map {
            String($0).trimmingCharacters(in: .whitespaces)
        }
        switch self {
        case .isEven: return "\(placeholder) is even"
        case .isOdd: return "\(placeholder) is odd"
        case .divides:
            let a = (parts.count >= 1 && !parts[0].isEmpty) ? parts[0] : "_"
            let b = (parts.count >= 2 && !parts[1].isEmpty) ? parts[1] : "_"
            return "\(a) divides \(b)"
        case .isRational: return "\(placeholder) is rational"
        case .isIrrational: return "\(placeholder) is irrational"
        case .isPrime: return "\(placeholder) is prime"
        case .coprime:
            let a = (parts.count >= 1 && !parts[0].isEmpty) ? parts[0] : "_"
            let b = (parts.count >= 2 && !parts[1].isEmpty) ? parts[1] : "_"
            return "gcd(\(a), \(b)) = 1"
        }
    }
}
