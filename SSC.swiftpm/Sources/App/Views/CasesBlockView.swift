import SwiftUI
import UIKit
import ProofEngine
import CAS

struct CasesBlockView: View {
    @Binding var item: WorkspaceItem
    let index: Int
    let totalCount: Int
    let isProofComplete: Bool
    let onCommit: () -> Void
    let onCaseTapped: (Int) -> Void
    let activeCaseIndex: Int?
    let onDeleteSubItem: (Int, Int) -> Void
    var onCaseDropZoneChanged: ((Int, CGRect) -> Void)? = nil  // Report case body frames for drag-to-drop
    var coordinateSpaceName: String = "workshopSpace"
    var onMoveUp: (() -> Void)? = nil
    var onMoveDown: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    private let casesColor: Color = WorkspaceBlockType.cases.color
    private let spineWidth: CGFloat = 4
    private let notchDepth: CGFloat = 6

    @State private var shakeOffset: CGFloat = 0
    @FocusState private var splitFieldFocused: Bool

    private var hasTopNotch: Bool { index > 0 }
    private var hasBottomTab: Bool {
        if index == totalCount - 1 { return false }
        return true
    }

    private var shape: ScratchBlockShape {
        ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: notchDepth
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            ForEach(Array((item.caseSpecs ?? []).enumerated()), id: \.offset) { caseIdx, spec in
                caseSection(caseIndex: caseIdx, spec: spec)
            }
            footerBar
            errorRow
        }
        .padding(.top, hasTopNotch ? notchDepth + 10 : 10)
        .padding(.bottom, 10)
        .padding(.horizontal, 12)
        .background(
            shape
                .fill(casesColor)
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        )
        .glowingOutline(
            isExecuted: item.executionState == .success,
            isFailure: isFailure,
            isProofComplete: isProofComplete,
            blockShape: shape
        )
        .padding(.bottom, hasBottomTab ? notchDepth : 0)
        .padding(.top, hasTopNotch ? -notchDepth : 0)
        .contentShape(Rectangle())
        .offset(x: shakeOffset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityCasesLabel)
        .accessibilityHint(item.isPrePlaced ? "This cases block is locked" : "Use actions to move or delete")
        .accessibilityAction(named: "Move up") {
            onMoveUp?()
        }
        .accessibilityAction(named: "Move down") {
            onMoveDown?()
        }
        .accessibilityAction(named: "Delete") {
            onDelete?()
        }
        .onChange(of: item.executionState) { old, new in
            animateStateChange(from: old, to: new)
        }
    }

    private var isFailure: Bool {
        if case .failure = item.executionState { return true }
        return false
    }
    
    // MARK: - Accessibility
    
    private var accessibilityCasesLabel: String {
        let specs = item.caseSpecs ?? []
        let subItems = item.caseSubItems ?? []
        var label = "Cases block with \(specs.count) cases"
        
        if !specs.isEmpty {
            let caseNames = specs.map { "\($0.expressions.joined(separator: ", ")) is \($0.condition.displayName)" }
            label += ": \(caseNames.joined(separator: ", "))"
        }
        
        let totalBlocks = subItems.reduce(0) { $0 + $1.count }
        label += ". Contains \(totalBlocks) sub-blocks total"
        
        switch item.executionState {
        case .success:
            label += ", verified"
        case .failure(let msg):
            label += ", error: \(msg)"
        case .pending, .executing:
            break
        }
        
        return label
    }

    // MARK: - Header

    private var headerBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.branch")
                    .font(.system(size: 18, weight: .bold))
                Text("WHAT IF")
                    .font(.subheadline.weight(.heavy))
                Spacer()
                executionBadge
                if item.isPrePlaced {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            if !item.isPrePlaced {
                HStack(spacing: 4) {
                    splitVariableField
                    Text("is even or odd").font(.subheadline).foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.bottom, 4)
        .contentShape(Rectangle())  // Header is the drag handle for parent gesture
    }

    private var splitVariableField: some View {
        TextField("var", text: $item.splitVariable)
            .font(.callout.monospaced())
            .foregroundStyle(.white)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .focused($splitFieldFocused)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color.white.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .frame(maxWidth: 50)
            .onChange(of: splitFieldFocused) { _, focused in
                if !focused { updateSpecsFromSplitVariable() }
            }
    }

    private var splitConditionPicker: some View {
        Menu {
            ForEach(Array(Condition.exhaustivePairs.enumerated()), id: \.offset) { idx, pair in
                Button(pair.map { $0.displayName }.joined(separator: " / ")) {
                    selectPair(pair)
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(currentPairLabel)
                    .font(.caption.weight(.medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    private var currentPairLabel: String {
        guard let specs = item.caseSpecs, specs.count >= 2 else { return "even / odd" }
        return specs.map { $0.condition.displayName }.joined(separator: " / ")
    }

    private func selectPair(_ pair: [Condition]) {
        let v = item.splitVariable.isEmpty ? "n" : item.splitVariable
        item.caseSpecs = pair.map { CaseSpec(condition: $0, expressions: [v]) }
        // Preserve existing sub-items count, pad or trim
        if item.caseSubItems == nil {
            item.caseSubItems = pair.map { _ in [] }
        } else {
            while item.caseSubItems!.count < pair.count {
                item.caseSubItems!.append([])
            }
            if item.caseSubItems!.count > pair.count {
                item.caseSubItems! = Array(item.caseSubItems!.prefix(pair.count))
            }
        }
        onCommit()
    }

    private func updateSpecsFromSplitVariable() {
        let v = item.splitVariable.isEmpty ? "n" : item.splitVariable
        if let specs = item.caseSpecs {
            item.caseSpecs = specs.map { CaseSpec(condition: $0.condition, expressions: [v]) }
        }
        onCommit()
    }

    // MARK: - Case Section (Separator + Body with drop zone)
    
    private let dropZoneDeadZone: CGFloat = 12  // Buffer between case hitboxes
    
    private func caseSection(caseIndex: Int, spec: CaseSpec) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            caseSeparator(index: caseIndex, spec: spec)
            caseBody(caseIndex: caseIndex)
        }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear {
                        // The geo frame is already in workshop space (which includes
                        // the .padding(.top, 44) on ProofWorkspaceView), so don't
                        // offset again. Shrink hitbox by deadzone for a small buffer
                        // between adjacent cases.
                        var frame = geo.frame(in: .named(coordinateSpaceName))
                        frame.origin.y += dropZoneDeadZone
                        frame.size.height -= dropZoneDeadZone * 2
                        onCaseDropZoneChanged?(caseIndex, frame)
                    }
                    .onChange(of: geo.frame(in: .named(coordinateSpaceName))) { _, newFrame in
                        var frame = newFrame
                        frame.origin.y += dropZoneDeadZone
                        frame.size.height -= dropZoneDeadZone * 2
                        onCaseDropZoneChanged?(caseIndex, frame)
                    }
            }
        )
    }

    // MARK: - Case Separator

    private func caseSeparator(index: Int, spec: CaseSpec) -> some View {
        let allNames = item.caseWitnessNames ?? []
        let caseNames = index < allNames.count ? allNames[index] : []
        let witnessSubtitle = witnessSubtitleText(for: spec, witnessNames: caseNames)

        return HStack(spacing: 6) {
            Text("Case \(index + 1):")
                .font(.body.weight(.heavy))
            Text(spec.condition.displayName(for: spec.expressions.joined(separator: ", ")))
                .font(.title3.weight(.medium))
            if let subtitle = witnessSubtitle {
                Text("(\(subtitle))")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    /// Prettify an expression string while preserving user's ordering and brackets
    private func prettyPrintExpr(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return trimmed }
        return prettifyExpression(trimmed)
    }
    
    private func prettifyExpression(_ text: String) -> String {
        var result = text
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
    
    private func witnessSubtitleText(for spec: CaseSpec, witnessNames: [String]) -> String? {
        guard !witnessNames.isEmpty, !spec.expressions.isEmpty else { return nil }
        let x = prettyPrintExpr(spec.expressions[0])
        switch spec.condition {
        case .isEven:
            return "so \(x) = 2\u{00B7}\(witnessNames[0])"
        case .isOdd:
            return "so \(x) = 2\u{00B7}\(witnessNames[0]) + 1"
        case .divides:
            guard spec.expressions.count >= 2 else { return nil }
            let a = prettyPrintExpr(spec.expressions[0])
            let b = prettyPrintExpr(spec.expressions[1])
            return "so \(b) = \(a)\u{00B7}\(witnessNames[0])"
        case .isRational:
            guard witnessNames.count >= 2 else { return nil }
            return "so \(x) = \(witnessNames[0])/\(witnessNames[1]) for integers \(witnessNames[0]), \(witnessNames[1])"
        default:
            return nil
        }
    }

    // MARK: - Case Body

    private func caseBody(caseIndex: Int) -> some View {
        let isActive = activeCaseIndex == caseIndex
        let subItems: [WorkspaceItem] = {
            guard let allSubItems = item.caseSubItems,
                  caseIndex < allSubItems.count else { return [] }
            return allSubItems[caseIndex]
        }()

        return HStack(spacing: 0) {
            // Left spine
            Rectangle()
                .fill(Color.white.opacity(0.3))
                .frame(width: spineWidth)

            VStack(alignment: .leading, spacing: 4) {
                if subItems.isEmpty {
                    Button {
                        onCaseTapped(caseIndex)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 18))
                            Text("drag blocks here")
                                .font(.callout)
                        }
                        .foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Select to add blocks here")
                    .accessibilityHint("Activates this case for adding new blocks")
                } else {
                    ForEach(Array(subItems.enumerated()), id: \.element.id) { subIdx, _ in
                        CaseSubItemRow(
                            item: caseSubItemBinding(caseIndex: caseIndex, subIndex: subIdx),
                            index: subIdx,
                            totalCount: subItems.count,
                            isProofComplete: isProofComplete,
                            onCommit: onCommit,
                            onDelete: { onDeleteSubItem(caseIndex, subIdx) }
                        )
                    }

                    Button {
                        onCaseTapped(caseIndex)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 16))
                            Text("add block")
                                .font(.subheadline)
                        }
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isActive ? Color.white.opacity(0.08) : Color.white.opacity(0.03))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isActive ? Color.white.opacity(0.3) : .clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                onCaseTapped(caseIndex)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Footer

    private var footerBar: some View {
        Color.clear.frame(height: 2)
    }

    // MARK: - Error Row

    @ViewBuilder
    private var errorRow: some View {
        if case .failure(let msg) = item.executionState {
            Text(msg)
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .padding(.top, 4)
        }
    }

    // MARK: - Helpers

    private var splitDescription: String {
        guard let specs = item.caseSpecs, !item.splitVariable.isEmpty else { return "..." }
        let conditions = specs.map { $0.condition.displayName }
        return "\(item.splitVariable) is \(conditions.joined(separator: " or "))"
    }

    @ViewBuilder
    private var executionBadge: some View {
        switch item.executionState {
        case .success:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(.green)
        case .failure:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(.red)
        default:
            EmptyView()
        }
    }

    private func caseSubItemBinding(caseIndex: Int, subIndex: Int) -> Binding<WorkspaceItem> {
        Binding(
            get: {
                guard let subItems = item.caseSubItems,
                      caseIndex < subItems.count,
                      subIndex < subItems[caseIndex].count else {
                    return WorkspaceItem(blockType: .algebra)
                }
                return item.caseSubItems![caseIndex][subIndex]
            },
            set: { newValue in
                if item.caseSubItems != nil,
                   caseIndex < item.caseSubItems!.count,
                   subIndex < item.caseSubItems![caseIndex].count {
                    item.caseSubItems![caseIndex][subIndex] = newValue
                }
            }
        )
    }

    private func animateStateChange(from old: ExecutionState, to new: ExecutionState) {
        switch new {
        case .failure:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation(.spring(response: 0.06, dampingFraction: 0.25)) { shakeOffset = 8 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                withAnimation(.spring(response: 0.06, dampingFraction: 0.25)) { shakeOffset = -6 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.1, dampingFraction: 0.5)) { shakeOffset = 0 }
            }
        case .success where old != .success:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        default:
            break
        }
    }
}

// MARK: - Case Sub-Item Row

private struct CaseSubItemRow: View {
    @Binding var item: WorkspaceItem
    let index: Int
    let totalCount: Int
    let isProofComplete: Bool
    let onCommit: () -> Void
    let onDelete: () -> Void

    @FocusState private var fieldFocused: Bool
    @State private var editingFields = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: item.blockType.icon)
                    .font(.system(size: 18, weight: .bold))
                Text(item.blockType.displayName.uppercased())
                    .font(.subheadline.weight(.heavy))
                Spacer()
                stateIndicator
                // Delete button
                if !isProofComplete {
                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 21))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding(.bottom, 3)

            subItemFields
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(item.blockType.color)
        )
        .onChange(of: fieldFocused) { _, focused in
            if !focused {
                editingFields = false
                onCommit()
            }
        }
    }

    @ViewBuilder
    private var stateIndicator: some View {
        switch item.executionState {
        case .success:
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.green)
        case .failure:
            Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.red)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var subItemFields: some View {
        switch item.blockType {
        case .algebra:      algebraFields
        case .therefore:    thereforeFields
        case .introduce:    introduceFields
        case .assume:       assumeFields
        case .use:          useFields
        default:
            Text(item.expressionText).font(.caption).foregroundStyle(.white)
        }
    }
    
    private var useFields: some View {
        HStack(spacing: 6) {
            Image(systemName: "book.closed").font(.system(size: 21))
            Text(item.theoremLabel.isEmpty ? "theorem" : item.theoremLabel)
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(.white)
        }
    }

    private var algebraFields: some View {
        VStack(alignment: .leading, spacing: 2) {
            if editingFields {
                TextEditor(text: $item.equationText)
                    .font(.system(size: 21, design: .monospaced))
                    .foregroundStyle(.white)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 32, maxHeight: 70)
                    .padding(4)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .focused($fieldFocused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            } else {
                Text(item.equationText.isEmpty ? "tap to enter equations" : item.equationText)
                    .font(.system(size: 21, design: .monospaced))
                    .foregroundStyle(item.equationText.isEmpty ? .white.opacity(0.4) : .white)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
                    .padding(4)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .onTapGesture {
                        editingFields = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { fieldFocused = true }
                    }
            }
        }
    }

    private var thereforeFields: some View {
        HStack(spacing: 6) {
            miniField("expression", text: $item.expressionText)
            Text("is").font(.system(size: 21)).foregroundStyle(.white.opacity(0.7))
            Text(item.condition.displayName).font(.system(size: 21, weight: .medium)).foregroundStyle(.white)
            Spacer()
        }
    }

    private var introduceFields: some View {
        HStack(spacing: 6) {
            Text("Let").font(.system(size: 21)).foregroundStyle(.white.opacity(0.8))
            miniField("name", text: $item.variableName, maxW: 50)
            Text("=").font(.system(size: 21)).foregroundStyle(.white.opacity(0.8))
            miniField("def", text: $item.definitionText, maxW: 100)
            Spacer()
        }
    }

    private var assumeFields: some View {
        HStack(spacing: 6) {
            Text(conditionDisplayText).font(.system(size: 21, weight: .medium)).foregroundStyle(.white)
            Spacer()
        }
    }

    @ViewBuilder
    private func miniField(_ placeholder: String, text: Binding<String>, maxW: CGFloat = 120) -> some View {
        if editingFields {
            TextField(placeholder, text: text)
                .font(.system(size: 21, design: .monospaced)).foregroundStyle(.white)
                .padding(.horizontal, 6).padding(.vertical, 4)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .focused($fieldFocused)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .frame(maxWidth: maxW)
        } else {
            Text(text.wrappedValue.isEmpty ? placeholder : text.wrappedValue)
                .font(.system(size: 21, design: .monospaced))
                .foregroundStyle(text.wrappedValue.isEmpty ? .white.opacity(0.4) : .white)
                .lineLimit(1)
                .padding(.horizontal, 6).padding(.vertical, 4)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .frame(maxWidth: maxW)
                .onTapGesture {
                    editingFields = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { fieldFocused = true }
                }
        }
    }

    private var conditionDisplayText: String {
        if item.condition == .divides {
            let a = prettyPrint(item.expressionText)
            let b = prettyPrint(item.divisorText)
            return item.condition.displayName(for: "\(a), \(b)")
        }
        return item.condition.displayName(for: prettyPrint(item.expressionText))
    }
    
    private func prettifyExpression(_ text: String) -> String {
        var result = text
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

    /// Prettify an expression string while preserving user's ordering and brackets
    private func prettyPrint(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return trimmed }
        return prettifyExpression(trimmed)
    }
}
