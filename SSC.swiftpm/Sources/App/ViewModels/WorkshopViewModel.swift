import SwiftUI
import ProofEngine
import CAS
import FoundationModels

@MainActor
@Observable
final class WorkshopViewModel {
    let plan: LessonPlan
    var proofContext: ProofContext
    var steps: [ProofStep] = []
    var isComplete: Bool = false
    var lastError: String? = nil
    var showingBlockPicker: Bool = false

    // Workspace items for block-based UI
    var workspaceItems: [WorkspaceItem] = []

    // Track which block is focused/selected
    var focusedBlockID: UUID? = nil

    // Track which case section is active for block insertion
    var activeCaseContext: (casesItemID: UUID, caseIndex: Int)? = nil
    
    // Track case drop zones for drag-to-drop into cases
    // Key: "casesItemID_caseIndex", Value: frame in workshop coordinate space
    var caseDropZones: [String: CGRect] = [:]
    
    // Available theorems for Use blocks (injected from outside)
    var availableTheorems: [(label: String, displayName: String)] = []
    
    // Undo support: last deleted block
    var lastDeletedItem: (item: WorkspaceItem, index: Int)? = nil
    
    // Registered theorem entries (for re-registration on replay)
    var registeredTheoremEntries: [(label: String, entry: TheoremEntry)] = []

    private var witnessNameCounter = 0
    private let witnessNames = ["j", "k", "m", "p", "q", "r", "s", "t", "u", "v", "w"]
    private var executedBlocks: [ProofBlock] = []

    init(plan: LessonPlan, completedLessonIDs: [Int] = []) {
        self.plan = plan
        self.proofContext = ProofContext()
        // Build the lesson-theorem catalog FIRST so setupContext + replay can
        // resolve any saved `lesson_X` Use blocks. Without this, re-entering a
        // lesson that uses an applied theorem would replay-fail with "theorem
        // not registered".
        Self.populateLessonTheoremCatalog(
            plan: plan,
            completedLessonIDs: completedLessonIDs,
            registeredTheoremEntries: &registeredTheoremEntries,
            availableTheorems: &availableTheorems
        )
        setupContext(proofContext)
        // Initialize workspace immediately to avoid re-render on onAppear
        initializeWorkspaceSync()
    }

    // MARK: - Lesson Theorem Catalog

    /// Build the catalog of theorems available via the Apply Theorem dropdown.
    /// Populates both `registeredTheoremEntries` (used by `setupContext` to register
    /// into any new ProofContext, including replays) and `availableTheorems` (the
    /// user-facing dropdown list).
    static func populateLessonTheoremCatalog(
        plan: LessonPlan,
        completedLessonIDs: [Int],
        registeredTheoremEntries: inout [(label: String, entry: TheoremEntry)],
        availableTheorems: inout [(label: String, displayName: String)]
    ) {
        var entries: [(label: String, entry: TheoremEntry)] = []
        var displayList: [(label: String, displayName: String)] = []
        var seenLabels: Set<String> = []

        // Pre-registered theorems shown first (registered into ctx by setupContext
        // separately via plan.preRegisteredTheorems)
        for (label, entry) in plan.preRegisteredTheorems {
            displayList.append((label, formatTheoremName(entry.name)))
            seenLabels.insert(label)
        }

        // Candidate completed lessons whose proven theorem becomes available.
        let candidates: [Int]
        if DEBUG_UNLOCK_ALL_LESSONS {
            candidates = (1...9).filter { $0 != plan.lessonId }
        } else {
            candidates = completedLessonIDs.filter { $0 != plan.lessonId }
        }

        for lessonId in candidates {
            let label = "lesson_\(lessonId)"
            guard !seenLabels.contains(label) else { continue }
            let lessonPlan = LessonPlan.plan(for: lessonId)

            // Prefer the lesson's explicit theorem statement (handles
            // contradiction-style proofs where prePopulatedAssumes contain
            // contradiction setup, not real hypotheses).
            let entry: TheoremEntry = lessonPlan.theoremStatement
                ?? buildTheoremFromPlan(lessonPlan)

            entries.append((label, entry))
            displayList.append((label, lessonPlan.title))
            seenLabels.insert(label)
        }

        registeredTheoremEntries = entries
        availableTheorems = displayList
    }

    /// Auto-generate a theorem from a lesson plan: hypotheses = pre-populated
    /// assumes, conclusion = goal. Used when no `theoremStatement` is provided.
    private static func buildTheoremFromPlan(_ plan: LessonPlan) -> TheoremEntry {
        let hypotheses = plan.prePopulatedAssumes.map { assume -> [String] in
            var tokens: [String] = [assume.condition.mmPredicate, "("]
            for (i, expr) in assume.expressions.enumerated() {
                if i > 0 { tokens.append(",") }
                tokens.append(contentsOf: tokenizeExpression(expr))
            }
            tokens.append(")")
            return tokens
        }

        var conclusionTokens: [String] = [plan.goalCondition.mmPredicate, "("]
        for (i, expr) in plan.goalExpressions.enumerated() {
            if i > 0 { conclusionTokens.append(",") }
            conclusionTokens.append(contentsOf: tokenizeExpression(expr))
        }
        conclusionTokens.append(")")

        let allExprs = plan.goalExpressions + plan.prePopulatedAssumes.flatMap { $0.expressions }
        let variables = extractVariables(from: allExprs)

        return TheoremEntry(
            name: plan.title,
            hypotheses: hypotheses,
            conclusion: conclusionTokens,
            variables: variables
        )
    }

    private static func formatTheoremName(_ name: String) -> String {
        name.replacingOccurrences(of: "_", with: " ")
    }

    private static func extractVariables(from expressions: [String]) -> [String] {
        var vars = Set<String>()
        for expr in expressions {
            for char in expr where char.isLetter && char.isLowercase {
                vars.insert(String(char))
            }
        }
        return vars.sorted()
    }

    private static func tokenizeExpression(_ expr: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        let operators = Set<Character>("+-*/^(),")

        for char in expr {
            if char.isWhitespace {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else if operators.contains(char) {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
                tokens.append(String(char))
            } else {
                current.append(char)
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        // Wrap in parentheses if multiple tokens (compound expression)
        if tokens.count > 1 {
            tokens.insert("(", at: 0)
            tokens.append(")")
        }
        return tokens
    }
    
    /// Synchronous workspace initialization for use in init
    private func initializeWorkspaceSync() {
        guard workspaceItems.isEmpty else { return }

        // Try loading saved progress first
        if loadAndReplayIntoWorkspace() {
            return
        }

        // Create pre-placed assume items from lesson plan
        for assume in plan.prePopulatedAssumes {
            var item = WorkspaceItem(
                blockType: .assume,
                isPrePlaced: true,
                expressionText: assume.expressions.joined(separator: ", "),
                condition: assume.condition
            )
            if assume.condition == .divides && assume.expressions.count >= 2 {
                item.expressionText = assume.expressions[0]
                item.divisorText = assume.expressions[1]
            }
            workspaceItems.append(item)
        }

        // Create pre-placed cases block if lesson has one
        if let preCases = plan.prePopulatedCases {
            let casesItem = WorkspaceItem(
                blockType: .cases,
                isPrePlaced: true,
                splitVariable: preCases.splitVariable,
                caseSpecs: preCases.specs,
                caseSubItems: preCases.specs.map { _ in [] }
            )
            workspaceItems.append(casesItem)
        }

        // Auto-execute the assumes
        replayAllBlocks()
    }

    private func setupContext(_ ctx: ProofContext) {
        if !plan.goalExpressions.isEmpty {
            try? ctx.setGoal(expressions: plan.goalExpressions, condition: plan.goalCondition)
        }
        for (label, entry) in plan.preRegisteredTheorems {
            ctx.registerTheorem(entry, label: label)
        }
        // Re-register lesson theorems that were added externally
        for (label, entry) in registeredTheoremEntries {
            ctx.registerTheorem(entry, label: label)
        }
    }

    // MARK: - Workspace Management

    func initializeWorkspace() {
        guard workspaceItems.isEmpty else { return }

        // Try loading saved progress first
        if loadAndReplayIntoWorkspace() {
            return
        }

        // Create pre-placed assume items from lesson plan
        for assume in plan.prePopulatedAssumes {
            var item = WorkspaceItem(
                blockType: .assume,
                isPrePlaced: true,
                expressionText: assume.expressions.joined(separator: ", "),
                condition: assume.condition
            )
            if assume.condition == .divides && assume.expressions.count >= 2 {
                item.expressionText = assume.expressions[0]
                item.divisorText = assume.expressions[1]
            }
            workspaceItems.append(item)
        }

        // Create pre-placed cases block if lesson has one
        if let preCases = plan.prePopulatedCases {
            let casesItem = WorkspaceItem(
                blockType: .cases,
                isPrePlaced: true,
                splitVariable: preCases.splitVariable,
                caseSpecs: preCases.specs,
                caseSubItems: preCases.specs.map { _ in [] }
            )
            workspaceItems.append(casesItem)
        }

        // Auto-execute the assumes
        replayAllBlocks()
    }

    func insertBlock(type: WorkspaceBlockType) {
        // Cases: delegate to insertCasesBlock with a default even/odd split
        if type == .cases {
            let v = plan.prePopulatedCases?.splitVariable ?? "n"
            let specs = plan.prePopulatedCases?.specs ?? [
                CaseSpec(condition: .isEven, expressions: [v]),
                CaseSpec(condition: .isOdd, expressions: [v]),
            ]
            insertCasesBlock(splitVariable: v, specs: specs)
            return
        }

        var item = WorkspaceItem(blockType: type)

        if type == .contradiction {
            item.expressionText = "Contradiction!"
        }

        // If inserting into a case context, append to sub-items
        if let ctx = activeCaseContext,
           let casesIdx = workspaceItems.firstIndex(where: { $0.id == ctx.casesItemID }),
           workspaceItems[casesIdx].caseSubItems != nil,
           ctx.caseIndex < workspaceItems[casesIdx].caseSubItems!.count {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                workspaceItems[casesIdx].caseSubItems![ctx.caseIndex].append(item)
            }
        } else {
            // Inserting at top level — clear case context
            activeCaseContext = nil
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                workspaceItems.append(item)
            }
        }

        // Auto-execute contradiction blocks immediately
        if type == .contradiction {
            replayAllBlocks()
        }
    }
    
    func insertUseBlock(theoremLabel: String) {
        let item = WorkspaceItem(blockType: .use, theoremLabel: theoremLabel)
        
        // If inserting into a case context, append to sub-items
        if let ctx = activeCaseContext,
           let casesIdx = workspaceItems.firstIndex(where: { $0.id == ctx.casesItemID }),
           workspaceItems[casesIdx].caseSubItems != nil,
           ctx.caseIndex < workspaceItems[casesIdx].caseSubItems!.count {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                workspaceItems[casesIdx].caseSubItems![ctx.caseIndex].append(item)
            }
        } else {
            activeCaseContext = nil
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                workspaceItems.append(item)
            }
        }
        
        // Auto-execute use blocks immediately
        replayAllBlocks()
    }

    func insertCasesBlock(splitVariable: String, specs: [CaseSpec]) {
        var item = WorkspaceItem(
            blockType: .cases,
            splitVariable: splitVariable,
            caseSpecs: specs,
            caseSubItems: specs.map { _ in [] }
        )
        // Pre-assign witness names so they show immediately.
        // Cases share witness names across cases (each case has its own scope),
        // so the user sees `n = 2j` in case 1 and `n = 2j+1` in case 2.
        var names: [[String]] = []
        let firstName = peekWitnessName(offset: 0)
        let secondName = peekWitnessName(offset: 1)
        for spec in specs {
            switch spec.condition {
            case .isEven, .isOdd, .divides:
                names.append([firstName])
            case .isRational:
                names.append([firstName, secondName])
            default:
                names.append([])
            }
        }
        item.caseWitnessNames = names
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            workspaceItems.append(item)
        }
    }

    func deleteCaseSubItem(casesItemID: UUID, caseIndex: Int, subItemIndex: Int) {
        guard let casesIdx = workspaceItems.firstIndex(where: { $0.id == casesItemID }),
              workspaceItems[casesIdx].caseSubItems != nil,
              caseIndex < workspaceItems[casesIdx].caseSubItems!.count,
              subItemIndex < workspaceItems[casesIdx].caseSubItems![caseIndex].count else { return }

        _ = withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            workspaceItems[casesIdx].caseSubItems![caseIndex].remove(at: subItemIndex)
        }
        replayAllBlocks()
    }
    
    func moveCaseSubItem(casesItemID: UUID, caseIndex: Int, fromIndex: Int, toIndex: Int) {
        guard let casesIdx = workspaceItems.firstIndex(where: { $0.id == casesItemID }),
              workspaceItems[casesIdx].caseSubItems != nil,
              caseIndex < workspaceItems[casesIdx].caseSubItems!.count else { return }
        
        let subItems = workspaceItems[casesIdx].caseSubItems![caseIndex]
        guard fromIndex >= 0 && fromIndex < subItems.count,
              toIndex >= 0 && toIndex <= subItems.count,
              fromIndex != toIndex else { return }
        
        var items = subItems
        let item = items.remove(at: fromIndex)
        let adjustedTo = toIndex > fromIndex ? toIndex - 1 : toIndex
        items.insert(item, at: min(adjustedTo, items.count))
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            workspaceItems[casesIdx].caseSubItems![caseIndex] = items
        }
        replayAllBlocks()
    }

    func deleteWorkspaceItem(at index: Int) {
        guard index >= 0 && index < workspaceItems.count else { return }
        guard !workspaceItems[index].isPrePlaced else { return }

        // Save for undo
        lastDeletedItem = (item: workspaceItems[index], index: index)
        
        _ = withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            workspaceItems.remove(at: index)
        }
        replayAllBlocks()
    }
    
    func undoLastDeletion() {
        guard let deleted = lastDeletedItem else { return }
        let insertIndex = min(deleted.index, workspaceItems.count)
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            workspaceItems.insert(deleted.item, at: insertIndex)
        }
        lastDeletedItem = nil
        replayAllBlocks()
    }

    func moveWorkspaceItem(from source: Int, to destination: Int) {
        guard source >= 0 && source < workspaceItems.count else { return }
        guard destination >= 0 && destination <= workspaceItems.count else { return }
        guard !workspaceItems[source].isPrePlaced else { return }

        var items = workspaceItems
        let item = items.remove(at: source)
        let adjustedDest = destination > source ? destination - 1 : destination
        items.insert(item, at: min(adjustedDest, items.count))
        workspaceItems = items
        replayAllBlocks()
    }

    // MARK: - Build ProofBlock from WorkspaceItem

    func buildProofBlock(from item: WorkspaceItem) -> ProofBlock? {
        switch item.blockType {
        case .assume:
            var expressions: [String]
            if item.condition == .divides {
                let a = item.expressionText.trimmingCharacters(in: .whitespaces)
                let b = item.divisorText.trimmingCharacters(in: .whitespaces)
                expressions = [a, b].filter { !$0.isEmpty }
            } else {
                expressions = item.expressionText
                    .split(separator: ",")
                    .map { String($0).trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
            guard !expressions.isEmpty else { return nil }
            return .assume(expressions: expressions, condition: item.condition)

        case .introduce:
            let name = item.variableName.trimmingCharacters(in: .whitespaces)
            let def = item.definitionText.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty && !def.isEmpty else { return nil }
            return .introduce(name: name, definition: def)

        case .algebra:
            let equations = item.equationText
                .split(separator: "\n", omittingEmptySubsequences: true)
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard !equations.isEmpty else { return nil }
            return .algebra(equations: equations)

        case .therefore:
            var expressions: [String]
            if item.condition == .divides {
                let a = item.expressionText.trimmingCharacters(in: .whitespaces)
                let b = item.divisorText.trimmingCharacters(in: .whitespaces)
                expressions = [a, b].filter { !$0.isEmpty }
            } else {
                expressions = item.expressionText
                    .split(separator: ",")
                    .map { String($0).trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
            }
            guard !expressions.isEmpty else { return nil }
            
            // Check if this matches the goal - if so, use conclude to trigger proof completion
            // Use CAS expand() to normalize expressions for commutativity (a+b == b+a)
            if item.condition == plan.goalCondition && expressionsMatchGoal(expressions) {
                return .conclude(expressions: expressions, condition: item.condition, references: [])
            }
            return .therefore(expressions: expressions, condition: item.condition, references: [])

        case .contradiction:
            return .contradiction(ref1: 0, ref2: 0)

        case .cases:
            guard let specs = item.caseSpecs,
                  let subItems = item.caseSubItems,
                  specs.count == subItems.count else { return nil }

            var subProofs: [[ProofBlock]] = []
            for (caseIdx, spec) in specs.enumerated() {
                var blocks: [ProofBlock] = []
                // Auto-inject witness introduce blocks for this case
                blocks.append(contentsOf: witnessIntroduceBlocks(for: spec, caseIndex: caseIdx, witnessNames: item.caseWitnessNames))
                for subItem in subItems[caseIdx] {
                    if let block = buildProofBlock(from: subItem) {
                        blocks.append(block)
                    }
                }
                subProofs.append(blocks)
            }
            return .cases(specs: specs, subProofs: subProofs)
            
        case .use:
            let label = item.theoremLabel.trimmingCharacters(in: .whitespaces)
            guard !label.isEmpty else { return nil }
            return .use(theoremLabel: label, references: [])
        }
    }

    // MARK: - Replay All Blocks

    func replayAllBlocks() {
        let ctx = ProofContext()
        setupContext(ctx)
        proofContext = ctx
        steps = []
        executedBlocks = []
        isComplete = false
        lastError = nil
        witnessNameCounter = 0

        var hitFailure = false

        for i in 0..<workspaceItems.count {
            if hitFailure {
                workspaceItems[i].executionState = .pending
                workspaceItems[i].subtitleText = nil
                workspaceItems[i].displayText = nil
                resetCaseSubItemStates(at: i)
                continue
            }

            // Cases blocks: assign witness names and check if sub-items are non-empty
            if workspaceItems[i].blockType == .cases {
                // Assign witness names for each case that needs one
                if let specs = workspaceItems[i].caseSpecs {
                    // Share witness names across cases — each case is its own scope,
                    // so users see `n = 2j` in case 1 and `n = 2j+1` in case 2 instead
                    // of `j`/`k`. Counter advances once per unique witness used.
                    var names: [[String]] = []
                    var firstName: String? = nil
                    var secondName: String? = nil
                    for spec in specs {
                        switch spec.condition {
                        case .isEven, .isOdd, .divides:
                            if firstName == nil { firstName = nextWitnessName() }
                            names.append([firstName!])
                        case .isRational:
                            if firstName == nil { firstName = nextWitnessName() }
                            if secondName == nil { secondName = nextWitnessName() }
                            names.append([firstName!, secondName!])
                        default:
                            names.append([])
                        }
                    }
                    workspaceItems[i].caseWitnessNames = names
                }

                guard let subItems = workspaceItems[i].caseSubItems,
                      subItems.contains(where: { !$0.isEmpty }) else {
                    // Empty cases block — mark pending, skip
                    workspaceItems[i].executionState = .pending
                    workspaceItems[i].subtitleText = nil
                    workspaceItems[i].displayText = nil
                    continue
                }
            }

            guard let block = buildProofBlock(from: workspaceItems[i]) else {
                workspaceItems[i].executionState = .pending
                workspaceItems[i].subtitleText = nil
                workspaceItems[i].displayText = nil
                continue
            }

            workspaceItems[i].executionState = .executing

            executeBlock(block)

            if let error = lastError {
                // Suppress conclude-related errors on cases blocks if it's the last block
                // (user is still working on it)
                let isLastBlock = (i == workspaceItems.count - 1)
                let isCasesBlock = workspaceItems[i].blockType == .cases
                let isSuppressibleError: Bool = {
                    // Check for conclude-related error messages
                    if error.contains("needs a Conclude block") { return true }
                    if error.contains("must reach the same conclusion") { return true }
                    return false
                }()
                
                if isCasesBlock && isLastBlock && isSuppressibleError {
                    // Suppress error - show as pending instead
                    workspaceItems[i].executionState = .pending
                    workspaceItems[i].displayText = nil
                    lastError = nil
                    // Reset sub-item states too so they don't show red crosses
                    resetCaseSubItemStates(at: i)
                    // Don't set hitFailure - allow subsequent blocks to execute if added
                } else {
                    workspaceItems[i].executionState = .failure(error)
                    workspaceItems[i].displayText = nil
                    hitFailure = true
                    lastError = nil
                    // Mark all case sub-items as failure too
                    if isCasesBlock {
                        markCaseSubItems(at: i, state: .failure(error))
                    }
                }
            } else {
                workspaceItems[i].executionState = .success
                if let lastStep = steps.last(where: { !$0.isHidden }) {
                    workspaceItems[i].displayText = lastStep.displayText
                    workspaceItems[i].subtitleText = lastStep.subtitleText
                }
                // Mark all case sub-items as success
                if workspaceItems[i].blockType == .cases {
                    markCaseSubItems(at: i, state: .success)

                    // Auto-conclude after successful cases if it matches the goal
                    autoPostCasesConclude()
                }
            }
        }

        checkCompletion()
        saveProgress()
    }

    private func resetCaseSubItemStates(at index: Int) {
        guard workspaceItems[index].caseSubItems != nil else { return }
        for c in 0..<workspaceItems[index].caseSubItems!.count {
            for s in 0..<workspaceItems[index].caseSubItems![c].count {
                workspaceItems[index].caseSubItems![c][s].executionState = .pending
                workspaceItems[index].caseSubItems![c][s].displayText = nil
                workspaceItems[index].caseSubItems![c][s].subtitleText = nil
            }
        }
    }

    private func markCaseSubItems(at index: Int, state: ExecutionState) {
        guard workspaceItems[index].caseSubItems != nil else { return }
        for c in 0..<workspaceItems[index].caseSubItems!.count {
            for s in 0..<workspaceItems[index].caseSubItems![c].count {
                workspaceItems[index].caseSubItems![c][s].executionState = state
            }
        }
    }

    /// After a successful cases execution, auto-conclude if the result matches the goal
    private func autoPostCasesConclude() {
        guard !plan.goalExpressions.isEmpty else { return }
        // Try to conclude with the goal (must use .conclude to get .conclusion result)
        let refs = Array(0..<proofContext.blockResults.count)
        let concludeBlock = ProofBlock.conclude(
            expressions: plan.goalExpressions,
            condition: plan.goalCondition,
            references: refs
        )
        do {
            let result = try proofContext.execute(concludeBlock)
            appendVisibleStep(block: concludeBlock, result: result)
            executedBlocks.append(concludeBlock)
        } catch {
            // Not conclusive yet — that's fine, user may add more blocks
        }
    }

    func commitItemEdits(at index: Int) {
        replayAllBlocks()
    }

    func commitCaseSubItemEdits() {
        replayAllBlocks()
    }

    // MARK: - Computed Properties for Sidebar
    
    /// Returns coprime witness pair if a rational assumption with 2 witnesses exists
    var coprimeWitnesses: (a: String, b: String)? {
        for step in steps {
            if case .assumption(_, let condition, _, let witnesses, let coprimeLabel) = step.result {
                if condition == .isRational && witnesses.count == 2 && coprimeLabel != nil {
                    return (witnesses[0], witnesses[1])
                }
            }
        }
        return nil
    }

    var witnesses: [(originalVar: String, definition: String)] {
        var result: [(String, String)] = []
        for step in steps {
            switch step.result {
            case .introduction(let name, _, _):
                // Get the unexpanded CAS definition: name = defExpr
                guard let casExpr = proofContext.variableDefinitions[name] else {
                    result.append((name, "..."))
                    break
                }
                let defExpr = casExpr.expr

                // Find original variables in the definition (exclude the witness itself)
                let freeVars = defExpr.variables().subtracting([name]).sorted()

                if freeVars.count == 1, let origVar = freeVars.first {
                    // Single free variable — try to invert.
                    // e.g. name = (1/2)*a  =>  a = 2*name
                    let inverted = solveLinear(defExpr, for: origVar, equals: .symbol(name))
                    if let inv = inverted {
                        result.append((origVar, inv.description))
                    } else {
                        result.append((name, defExpr.description))
                    }
                } else if freeVars.count > 1 {
                    // Multiple free variables (e.g. divisibility: j = b/a)
                    // Try to invert for each and pick the cleanest result
                    var bestDisplay: (String, String)? = nil
                    for candidate in freeVars {
                        if let inv = solveLinear(defExpr, for: candidate, equals: .symbol(name)) {
                            let display = inv.description
                            // Prefer results that are simple multiplications (contain witness name directly)
                            // and don't have negative exponents or divisions
                            let isClean = display.contains(name) && !display.contains("/") && !display.contains("⁻")
                            if bestDisplay == nil || isClean {
                                bestDisplay = (candidate, display)
                                if isClean { break }
                            }
                        }
                    }
                    if let best = bestDisplay {
                        result.append(best)
                    } else {
                        result.append((name, defExpr.description))
                    }
                } else {
                    // No free variables — show directly: name = prettyDef
                    result.append((name, defExpr.description))
                }
            default:
                break
            }
        }
        return result
    }

    /// Solve `expr = rhs` for `varName`, assuming `expr` is linear in `varName`.
    /// Returns the expression for `varName`, or nil if not solvable.
    private func solveLinear(_ expr: Expr, for varName: String, equals rhs: Expr) -> Expr? {
        // expr = coeff * varName + rest  =>  varName = (rhs - rest) / coeff
        let (coeff, rest) = extractLinearCoefficient(expr, variable: varName)
        guard coeff != .integer(0) else { return nil }
        let numerator = Expr.makeSub(rhs, rest)
        let solved = Expr.makeDiv(numerator, coeff)
        return solved.simplify()
    }

    /// Extract coefficient and constant from an expression linear in `variable`.
    /// Returns (coefficient, constant) such that expr = coefficient * variable + constant.
    private func extractLinearCoefficient(_ expr: Expr, variable: String) -> (Expr, Expr) {
        switch expr {
        case .symbol(let s) where s == variable:
            return (.integer(1), .integer(0))

        case .mul(let factors):
            // Look for the variable directly among factors
            if let idx = factors.firstIndex(of: .symbol(variable)) {
                var coeff = Array(factors)
                coeff.remove(at: idx)
                let coeffExpr = coeff.count == 1 ? coeff[0] : Expr.makeMulMultiple(coeff)
                return (coeffExpr, .integer(0))
            }
            
            // Check if exactly one factor contains the variable (for distribution)
            // e.g. (1/2) * (a - 1) => distribute to get (1/2)*a - (1/2)
            let varFactorIndices = factors.indices.filter { factors[$0].variables().contains(variable) }
            if varFactorIndices.count == 1 {
                let varIdx = varFactorIndices[0]
                let varFactor = factors[varIdx]
                var otherFactors = Array(factors)
                otherFactors.remove(at: varIdx)
                let multiplier = otherFactors.count == 1 ? otherFactors[0] : Expr.makeMulMultiple(otherFactors)
                
                // Recursively extract from the factor containing the variable
                let (innerCoeff, innerRest) = extractLinearCoefficient(varFactor, variable: variable)
                
                // Multiply both coefficient and rest by the multiplier
                let finalCoeff = Expr.makeMul(multiplier, innerCoeff)
                let finalRest = innerRest == .integer(0) ? .integer(0) : Expr.makeMul(multiplier, innerRest)
                return (finalCoeff, finalRest)
            }
            
            // Multiple factors contain variable or none — treat as opaque
            return (.integer(0), expr)

        case .add(let terms):
            var totalCoeff: Expr = .integer(0)
            var totalRest: [Expr] = []
            for term in terms {
                let (c, r) = extractLinearCoefficient(term, variable: variable)
                totalCoeff = Expr.makeAdd(totalCoeff, c)
                if r != .integer(0) {
                    totalRest.append(r)
                }
            }
            let restExpr = totalRest.isEmpty ? Expr.integer(0) : Expr.makeAddMultiple(totalRest)
            return (totalCoeff, restExpr)

        default:
            if expr.variables().contains(variable) {
                return (.integer(0), expr) // can't extract, treat as constant
            }
            return (.integer(0), expr)
        }
    }

    var establishedFacts: [(text: String, isSuccess: Bool)] {
        var result: [(String, Bool)] = []
        for item in workspaceItems where item.executionState == .success {
            if let display = item.displayText {
                result.append((display, true))
            }
        }
        return result
    }

    // MARK: - Case Witness Injection

    /// Returns introduce blocks to auto-inject at the start of a case sub-proof,
    /// mirroring the witness logic from executeAssume.
    private func witnessIntroduceBlocks(for spec: CaseSpec, caseIndex: Int, witnessNames: [[String]]?) -> [ProofBlock] {
        guard let allNames = witnessNames, caseIndex < allNames.count else { return [] }
        let names = allNames[caseIndex]
        guard !names.isEmpty, !spec.expressions.isEmpty else { return [] }
        let x = spec.expressions[0]

        switch spec.condition {
        case .isEven:
            return [.introduce(name: names[0], definition: "\(x) / 2")]
        case .isOdd:
            return [.introduce(name: names[0], definition: "(\(x) - 1) / 2")]
        case .divides:
            guard spec.expressions.count >= 2 else { return [] }
            let a = spec.expressions[0]
            let b = spec.expressions[1]
            return [.introduce(name: names[0], definition: "\(b) / \(a)")]
        case .isRational:
            guard names.count >= 2 else { return [] }
            // Rational: x = w1/w2 — inject introduce blocks for both witnesses.
            // The engine's executeCases detects these leading introduces and
            // establishes the equality w1 = x * w2 for algebra verification.
            return [
                .introduce(name: names[0], definition: "\(x)"),
                .introduce(name: names[1], definition: "1"),
            ]
        default:
            return []
        }
    }

    // MARK: - Witness Name Generator

    private func nextWitnessName() -> String {
        let name = witnessNameCounter < witnessNames.count
            ? witnessNames[witnessNameCounter]
            : "_w\(witnessNameCounter)"
        witnessNameCounter += 1
        return name
    }

    func peekWitnessName(offset: Int = 0) -> String {
        let index = witnessNameCounter + offset
        return index < witnessNames.count ? witnessNames[index] : "_w\(index)"
    }

    // MARK: - Execute Block (with auto-references and auto-witnesses)

    func executeBlock(_ block: ProofBlock) {
        do {
            switch block {
            case .assume(let expressions, let condition, _):
                try executeAssume(expressions: expressions, condition: condition)

            case .therefore(let expressions, let condition, _):
                let refs = Array(0..<proofContext.blockResults.count)
                let autoBlock = ProofBlock.therefore(expressions: expressions, condition: condition, references: refs)
                let result = try proofContext.execute(autoBlock)
                appendVisibleStep(block: autoBlock, result: result)

            case .conclude(let expressions, let condition, _):
                let refs = Array(0..<proofContext.blockResults.count)
                let autoBlock = ProofBlock.conclude(expressions: expressions, condition: condition, references: refs)
                let result = try proofContext.execute(autoBlock)
                appendVisibleStep(block: autoBlock, result: result)

            case .use(let theoremLabel, _):
                let refs = Array(0..<proofContext.blockResults.count)
                let autoBlock = ProofBlock.use(theoremLabel: theoremLabel, references: refs)
                let result = try proofContext.execute(autoBlock)
                appendVisibleStep(block: autoBlock, result: result)

            case .contradiction:
                let (ref1, ref2) = try autoFindContradiction()
                let autoBlock = ProofBlock.contradiction(ref1: ref1, ref2: ref2)
                let result = try proofContext.execute(autoBlock)
                appendVisibleStep(block: autoBlock, result: result)

            default:
                let result = try proofContext.execute(block)
                appendVisibleStep(block: block, result: result)
            }

            executedBlocks.append(block)
            lastError = nil
            checkCompletion()
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Auto-Witness Assume

    private func executeAssume(expressions: [String], condition: Condition) throws {
        guard !expressions.isEmpty else {
            throw ProofError.derivationFailed(conclusion: "assume", reason: "No expressions provided")
        }
        if condition.arity == .binary {
            guard expressions.count >= 2 else {
                throw ProofError.derivationFailed(conclusion: "assume", reason: "Binary condition requires two expressions")
            }
        }
        var subtitle: String? = nil

        switch condition {
        case .isEven:
            let x = expressions[0]
            let xPretty = prettyPrint(x)
            let result = try proofContext.execute(.assume(expressions: expressions, condition: condition))
            let witness = nextWitnessName()
            let introResult = try proofContext.execute(.introduce(name: witness, definition: "\(x) / 2"))
            subtitle = "so \(xPretty) = 2\u{00B7}\(witness) for some integer \(witness)"
            appendAssumeWithHiddenIntro(
                assumeBlock: .assume(expressions: expressions, condition: condition),
                assumeResult: result,
                introBlock: .introduce(name: witness, definition: "\(x) / 2"),
                introResult: introResult,
                subtitle: subtitle
            )

        case .isOdd:
            let x = expressions[0]
            let xPretty = prettyPrint(x)
            let result = try proofContext.execute(.assume(expressions: expressions, condition: condition))
            let witness = nextWitnessName()
            let introResult = try proofContext.execute(.introduce(name: witness, definition: "(\(x) - 1) / 2"))
            subtitle = "so \(xPretty) = 2\u{00B7}\(witness) + 1 for some integer \(witness)"
            appendAssumeWithHiddenIntro(
                assumeBlock: .assume(expressions: expressions, condition: condition),
                assumeResult: result,
                introBlock: .introduce(name: witness, definition: "(\(x) - 1) / 2"),
                introResult: introResult,
                subtitle: subtitle
            )

        case .divides:
            let a = expressions[0]
            let b = expressions[1]
            let aPretty = prettyPrint(a)
            let bPretty = prettyPrint(b)
            let result = try proofContext.execute(.assume(expressions: expressions, condition: condition))
            let witness = nextWitnessName()
            let introResult = try proofContext.execute(.introduce(name: witness, definition: "\(b) / \(a)"))
            subtitle = "so \(bPretty) = \(aPretty)\u{00B7}\(witness) for some integer \(witness)"
            appendAssumeWithHiddenIntro(
                assumeBlock: .assume(expressions: expressions, condition: condition),
                assumeResult: result,
                introBlock: .introduce(name: witness, definition: "\(b) / \(a)"),
                introResult: introResult,
                subtitle: subtitle
            )

        case .isRational:
            let x = expressions[0]
            let xPretty = prettyPrint(x)
            let w1 = nextWitnessName()
            let w2 = nextWitnessName()
            let block = ProofBlock.assume(expressions: expressions, condition: condition, witnesses: [w1, w2])
            let result = try proofContext.execute(block)
            subtitle = "so \(xPretty) = \(w1)/\(w2) for integers \(w1), \(w2)"
            var step = ProofStep(
                index: nextVisibleIndex,
                block: block,
                result: result,
                displayText: describeResult(result)
            )
            step.subtitleText = subtitle
            steps.append(step)

        case .isIrrational, .isPrime, .coprime:
            let block = ProofBlock.assume(expressions: expressions, condition: condition)
            let result = try proofContext.execute(block)
            appendVisibleStep(block: block, result: result)
        }
    }

    private func appendAssumeWithHiddenIntro(
        assumeBlock: ProofBlock,
        assumeResult: BlockResult,
        introBlock: ProofBlock,
        introResult: BlockResult,
        subtitle: String?
    ) {
        var assumeStep = ProofStep(
            index: nextVisibleIndex,
            block: assumeBlock,
            result: assumeResult,
            displayText: describeResult(assumeResult)
        )
        assumeStep.subtitleText = subtitle
        steps.append(assumeStep)

        let introStep = ProofStep(
            index: 0,
            block: introBlock,
            result: introResult,
            displayText: describeResult(introResult),
            isHidden: true
        )
        steps.append(introStep)
    }

    // MARK: - Auto-Contradiction Detection

    private func autoFindContradiction() throws -> (Int, Int) {
        let results = proofContext.blockResults
        
        // First, check for coprime contradiction (both witnesses even contradicts gcd=1)
        if let coprimeResult = findCoprimeContradiction(in: results) {
            return coprimeResult
        }
        
        // Then check for direct contradicting pairs
        for i in 0..<results.count {
            for j in (i+1)..<results.count {
                guard let c1 = results[i].condition,
                      let c2 = results[j].condition,
                      c1.contradicts == c2 else { continue }

                let expr1 = extractExpressionTokens(from: results[i].primaryMMStmt)
                let expr2 = extractExpressionTokens(from: results[j].primaryMMStmt)
                if expr1 == expr2 {
                    return (i, j)
                }
            }
        }
        throw ProofError.contradictionNotFound(
            stmt1: "established facts",
            stmt2: "no contradicting statements found"
        )
    }
    
    /// Check if both coprime witnesses are even (contradicts gcd=1)
    private func findCoprimeContradiction(in results: [BlockResult]) -> (Int, Int)? {
        // Find coprime assumption and its witnesses
        var coprimeIdx: Int? = nil
        var witnesses: (String, String)? = nil
        
        for (idx, result) in results.enumerated() {
            if case .assumption(_, let condition, let mmStmt, _, _) = result {
                if condition == .coprime {
                    let tokens = extractExpressionTokens(from: mmStmt)
                    // coprime tokens: ["a", ",", "b"] -> find comma and split
                    if let commaIdx = tokens.firstIndex(of: ","), commaIdx > 0, commaIdx < tokens.count - 1 {
                        let a = tokens[0..<commaIdx].joined()
                        let b = tokens[(commaIdx + 1)...].joined()
                        witnesses = (a, b)
                        coprimeIdx = idx
                    }
                }
            }
        }
        
        guard let (a, b) = witnesses, let copIdx = coprimeIdx else { return nil }
        
        // Find even(a) and even(b)
        var evenAIdx: Int? = nil
        var evenBIdx: Int? = nil
        
        for (idx, result) in results.enumerated() {
            if let condition = result.condition, condition == .isEven {
                let tokens = extractExpressionTokens(from: result.primaryMMStmt)
                let expr = tokens.joined()
                if expr == a { evenAIdx = idx }
                if expr == b { evenBIdx = idx }
            }
        }
        
        // If both witnesses are even, return the coprime idx and either even idx
        if let eaIdx = evenAIdx, let _ = evenBIdx {
            return (copIdx, eaIdx)
        }
        
        return nil
    }

    private func extractExpressionTokens(from stmt: [String]) -> [String] {
        guard stmt.count >= 3,
              stmt[1] == "(" ,
              stmt.last == ")" else {
            return stmt
        }
        return Array(stmt[2..<(stmt.count - 1)])
    }

    // MARK: - Helpers

    private var nextVisibleIndex: Int {
        steps.filter { !$0.isHidden }.count + 1
    }

    private func appendVisibleStep(block: ProofBlock, result: BlockResult) {
        let step = ProofStep(
            index: nextVisibleIndex,
            block: block,
            result: result,
            displayText: describeResult(result)
        )
        steps.append(step)
    }

    private func checkCompletion() {
        // Check if ANY step has a conclusion or contradiction result
        for step in steps where !step.isHidden {
            switch step.result {
            case .conclusion:
                isComplete = true
                return
            case .contradiction:
                isComplete = true
                return
            default:
                break
            }
        }
    }

    func restart() {
        let ctx = ProofContext()
        setupContext(ctx)
        proofContext = ctx
        steps = []
        executedBlocks = []
        workspaceItems = []
        isComplete = false
        lastError = nil
        witnessNameCounter = 0
        focusedBlockID = nil
        activeCaseContext = nil
        clearSavedProgress()
        UserDefaults.standard.removeObject(forKey: completedKey)
        initializeWorkspace()
    }

    func undoLastBlock() {
        guard !executedBlocks.isEmpty else { return }
        let blocksToReplay = Array(executedBlocks.dropLast())
        let ctx = ProofContext()
        setupContext(ctx)
        proofContext = ctx
        steps = []
        executedBlocks = []
        isComplete = false
        lastError = nil
        witnessNameCounter = 0
        for block in blocksToReplay {
            executeBlock(block)
            if lastError != nil {
                restart()
                return
            }
        }
        saveProgress()
    }

    // MARK: - Algebra Validation

    func validateAlgebra(equations: [String]) -> String? {
        proofContext.validateAlgebra(equations: equations)
    }

    // MARK: - Proof Progress Persistence

    private var storageKey: String { "proof_progress_\(plan.lessonId)" }
    private var completedKey: String { "completed_proof_\(plan.lessonId)" }

    private func saveProgress() {
        guard let data = try? JSONEncoder().encode(executedBlocks) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    func saveCompletedProof() {
        guard let data = try? JSONEncoder().encode(executedBlocks) else { return }
        UserDefaults.standard.set(data, forKey: completedKey)
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    @discardableResult
    private func loadAndReplayIntoWorkspace() -> Bool {
        let data: Data?
        if let completed = UserDefaults.standard.data(forKey: completedKey) {
            data = completed
        } else if let inProgress = UserDefaults.standard.data(forKey: storageKey) {
            data = inProgress
        } else {
            return false
        }
        guard let data, let blocks = try? JSONDecoder().decode([ProofBlock].self, from: data) else { return false }
        
        // Check if saved progress is stale (lesson plan expects prepopulated items not in saved data)
        if plan.prePopulatedCases != nil {
            let hasCasesBlock = blocks.contains { 
                if case .cases = $0 { return true }
                return false
            }
            if !hasCasesBlock {
                // Saved progress is stale - clear it and return false to trigger fresh prepopulation
                UserDefaults.standard.removeObject(forKey: storageKey)
                UserDefaults.standard.removeObject(forKey: completedKey)
                return false
            }
        }

        for block in blocks {
            let item = workspaceItemFromProofBlock(block)
            workspaceItems.append(item)
        }

        replayAllBlocks()
        return true
    }

    func loadAndReplayProgress() {
        let data: Data?
        if let completed = UserDefaults.standard.data(forKey: completedKey) {
            data = completed
        } else if let inProgress = UserDefaults.standard.data(forKey: storageKey) {
            data = inProgress
        } else {
            return
        }
        guard let data, let blocks = try? JSONDecoder().decode([ProofBlock].self, from: data) else { return }
        for block in blocks {
            executeBlock(block)
            if lastError != nil {
                restart()
                return
            }
        }
    }

    private func workspaceItemFromProofBlock(_ block: ProofBlock) -> WorkspaceItem {
        switch block {
        case .assume(let expressions, let condition, _):
            if condition == .divides && expressions.count >= 2 {
                return WorkspaceItem(
                    blockType: .assume,
                    isPrePlaced: true,
                    expressionText: expressions[0],
                    condition: condition,
                    divisorText: expressions[1]
                )
            }
            return WorkspaceItem(
                blockType: .assume,
                isPrePlaced: true,
                expressionText: expressions.joined(separator: ", "),
                condition: condition
            )
        case .introduce(let name, let definition):
            return WorkspaceItem(
                blockType: .introduce,
                expressionText: "",
                variableName: name,
                definitionText: definition
            )
        case .algebra(let equations):
            return WorkspaceItem(
                blockType: .algebra,
                equationText: equations.joined(separator: "\n")
            )
        case .therefore(let expressions, let condition, _):
            if condition == .divides && expressions.count >= 2 {
                return WorkspaceItem(
                    blockType: .therefore,
                    expressionText: expressions[0],
                    condition: condition,
                    divisorText: expressions[1]
                )
            }
            return WorkspaceItem(
                blockType: .therefore,
                expressionText: expressions.joined(separator: ", "),
                condition: condition
            )
        case .conclude(let expressions, let condition, _):
            if condition == .divides && expressions.count >= 2 {
                return WorkspaceItem(
                    blockType: .therefore,
                    expressionText: expressions[0],
                    condition: condition,
                    divisorText: expressions[1]
                )
            }
            return WorkspaceItem(
                blockType: .therefore,
                expressionText: expressions.joined(separator: ", "),
                condition: condition
            )
        case .contradiction:
            return WorkspaceItem(
                blockType: .contradiction,
                expressionText: "Contradiction!"
            )
        case .use(let label, _):
            return WorkspaceItem(
                blockType: .use,
                theoremLabel: label
            )
        case .cases(let specs, let subProofs):
            // Reconstruct caseSubItems from sub-proofs, stripping leading auto-injected introduce blocks
            var caseSubItems: [[WorkspaceItem]] = []
            for (caseIdx, caseBlocks) in subProofs.enumerated() {
                let condition = caseIdx < specs.count ? specs[caseIdx].condition : nil
                // How many leading introduces were auto-injected for this condition
                let autoIntroCount: Int = {
                    switch condition {
                    case .isEven, .isOdd, .divides: return 1
                    case .isRational: return 2
                    default: return 0
                    }
                }()
                var items: [WorkspaceItem] = []
                for (blockIdx, block) in caseBlocks.enumerated() {
                    if blockIdx < autoIntroCount, case .introduce = block {
                        continue
                    }
                    items.append(workspaceItemFromProofBlock(block))
                }
                caseSubItems.append(items)
            }
            let splitVar = specs.first?.expressions.first ?? ""
            return WorkspaceItem(
                blockType: .cases,
                isPrePlaced: true,
                splitVariable: splitVar,
                caseSpecs: specs,
                caseSubItems: caseSubItems
            )
        }
    }

    func clearSavedProgress() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    func describeResult(_ result: BlockResult) -> String {
        switch result {
        case .assumption(_, let condition, let mmStmt, let witnesses, let coprimeLabel):
            let exprText = formatMmPredicate(mmStmt)
            var witnessText = witnesses.isEmpty ? "" : " (witnesses: \(witnesses.joined(separator: ", ")))"
            if coprimeLabel != nil && witnesses.count == 2 {
                witnessText += ", gcd(\(witnesses[0]), \(witnesses[1])) = 1"
            }
            return "Assume: \(condition.displayName(for: exprText))\(witnessText)"

        case .introduction(let name, _, _):
            if let casExpr = proofContext.variableDefinitions[name] {
                return "Let \(name) = \(casExpr.expr.description)"
            }
            return "Let \(name)"

        case .algebraVerification(_, _, let casEquations):
            let eqTexts = casEquations.map { "\($0.lhs.description) = \($0.rhs.description)" }
            return "Algebra: \(eqTexts.joined(separator: ", "))"

        case .derivation(_, let condition, let mmStmt):
            let exprText = formatMmPredicate(mmStmt)
            return "Conclude: \(condition.displayName(for: exprText))"

        case .theoremApplication(_, let theoremLabel, let mmStmt):
            let exprText = formatMmPredicate(mmStmt)
            return "By \(theoremLabel): \(exprText)"

        case .conclusion(_, let condition, let mmStmt):
            let exprText = formatMmPredicate(mmStmt)
            return "Conclude: \(condition.displayName(for: exprText))"

        case .casesSplit(_, _):
            return "By cases"

        case .contradiction(_, _):
            return "Contradiction!"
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
    
    private func formatMmPredicate(_ stmt: [String]) -> String {
        guard stmt.count >= 3,
              stmt[1] == "(",
              stmt.last == ")" else {
            return stmt.joined(separator: " ")
        }
        let inner = Array(stmt[2..<(stmt.count - 1)])
        
        // Handle binary predicates like divides(a, b) - split on comma
        if let commaIdx = inner.firstIndex(of: ",") {
            let leftTokens = Array(inner[0..<commaIdx])
            let rightTokens = Array(inner[(commaIdx + 1)...])
            let leftJoined = leftTokens.joined(separator: " ")
            let rightJoined = rightTokens.joined(separator: " ")
            let left = (try? Expr.parse(leftJoined))?.description ?? leftJoined
            let right = (try? Expr.parse(rightJoined))?.description ?? rightJoined
            return "\(left), \(right)"
        }
        
        // Try to parse and pretty-print the expression
        let joined = inner.joined(separator: " ")
        if let expr = try? Expr.parse(joined) {
            return expr.description
        }
        return joined
    }

    /// Check if expressions match the goal using CAS normalization (handles commutativity)
    private func expressionsMatchGoal(_ expressions: [String]) -> Bool {
        guard expressions.count == plan.goalExpressions.count else { return false }
        
        for (expr, goalExpr) in zip(expressions, plan.goalExpressions) {
            // Normalize whitespace for string comparison
            let normalizedExpr = expr.replacingOccurrences(of: " ", with: "")
            let normalizedGoal = goalExpr.replacingOccurrences(of: " ", with: "")
            
            // Quick string match (handles most cases)
            if normalizedExpr == normalizedGoal {
                continue
            }
            
            // Try CAS parsing for commutativity (a+b == b+a)
            guard let parsed = try? Expr.parse(expr),
                  let goalParsed = try? Expr.parse(goalExpr) else {
                // Parsing failed and strings don't match
                return false
            }
            
            // Compare expanded (canonical) forms
            if parsed.expand() != goalParsed.expand() {
                return false
            }
        }
        return true
    }
}
