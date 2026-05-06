import SwiftUI
import UIKit
import ProofEngine
import CAS

struct WorkspaceBlockView: View {
    @Binding var item: WorkspaceItem
    let index: Int
    let totalCount: Int
    let isBeingDragged: Bool
    let isProofComplete: Bool
    let onCommit: () -> Void
    var availableTheorems: [(label: String, displayName: String)] = []
    var onMoveUp: (() -> Void)? = nil
    var onMoveDown: (() -> Void)? = nil
    var onDelete: (() -> Void)? = nil

    @FocusState private var fieldFocused: Bool
    @FocusState private var nameFocused: Bool  // Separate focus for introduce name field
    @FocusState private var definitionFocused: Bool  // Separate focus for introduce definition field
    @State private var shakeOffset: CGFloat = 0
    @State private var successPulse: CGFloat = 1.0
    @State private var editingFields = false
    @State private var hasAutoFocused = false  // Track if we've auto-focused for introduce blocks
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasTopNotch: Bool { index > 0 }
    private var hasBottomTab: Bool {
        if item.blockType == .cases { return false }
        if index == totalCount - 1 {
            return item.blockType != .contradiction
        }
        return true
    }

    private let notchDepth: CGFloat = 6

    private var shape: ScratchBlockShape {
        ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: notchDepth
        )
    }
    

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerRow
            inlineFields
            subtitleRow
            errorRow
        }
        .padding(.top, hasTopNotch ? notchDepth + 10 : 10)
        .padding(.bottom, 10)
        .padding(.horizontal, 12)
        .background(
            shape
                .fill(blockFillColor)
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        )
        // Glowing outline modifier (gold glow for success, red for failure)
        .glowingOutline(
            isExecuted: item.executionState == .success,
            isFailure: isFailure,
            isProofComplete: isProofComplete,
            blockShape: shape
        )
        .padding(.bottom, hasBottomTab ? notchDepth : 0)
        .padding(.top, hasTopNotch ? -notchDepth : 0) // Tessellate with block above
        .contentShape(Rectangle())
        .offset(x: shakeOffset)
        .scaleEffect(successPulse)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityBlockLabel)
        .accessibilityHint(item.isPrePlaced ? "This block is locked and cannot be moved" : "Use actions to move or delete")
        .accessibilityAction(named: "Move up") {
            onMoveUp?()
        }
        .accessibilityAction(named: "Move down") {
            onMoveDown?()
        }
        .accessibilityAction(named: "Delete") {
            onDelete?()
        }
        .onChange(of: isBeingDragged) { _, dragging in
            if dragging {
                editingFields = false
                fieldFocused = false
            }
        }
        .onChange(of: fieldFocused) { _, focused in
            if !focused {
                editingFields = false
                onCommit()
            }
        }
        .onChange(of: item.executionState) { old, new in
            animateStateChange(from: old, to: new)
        }
        .onAppear {
            // Auto-focus variable name field for new Introduce blocks
            if item.blockType == .introduce && item.variableName.isEmpty && !hasAutoFocused {
                hasAutoFocused = true
                editingFields = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    nameFocused = true
                }
            }
        }
    }

    private var isFailure: Bool {
        if case .failure = item.executionState { return true }
        return false
    }
    
    // MARK: - Accessibility
    
    private var accessibilityBlockLabel: String {
        var label = "\(item.blockType.displayName) block"
        
        switch item.blockType {
        case .assume:
            if !item.expressionText.isEmpty {
                label += ": \(item.expressionText) is \(item.condition.displayName)"
            }
        case .introduce:
            if !item.variableName.isEmpty {
                label += ": let \(item.variableName) equal \(item.definitionText)"
            }
        case .algebra:
            if !item.expressionText.isEmpty {
                label += ": \(item.expressionText)"
            }
        case .therefore:
            if !item.expressionText.isEmpty {
                label += ": \(item.expressionText) is \(item.condition.displayName)"
            }
        case .contradiction:
            label += ": contradiction found"
        case .use:
            if !item.theoremLabel.isEmpty {
                label += ": applying \(item.theoremLabel)"
            }
        case .cases:
            label += ": case split"
        }
        
        if let subtitle = item.subtitleText {
            label += ", witness: \(subtitle)"
        }
        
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

    private var headerRow: some View {
        HStack(spacing: 6) {
            Image(systemName: item.blockType.icon)
                .font(.system(size: 18, weight: .bold))
            Text(item.blockType.displayName.uppercased())
                .font(.subheadline.weight(.heavy))
            Spacer()
            if item.isPrePlaced {
                Image(systemName: "lock.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.bottom, 4)
    }

    // MARK: - Subtitle

    @ViewBuilder
    private var subtitleRow: some View {
        // For assume blocks, subtitle is shown inline with the condition
        if item.blockType == .assume {
            EmptyView()
        } else if let subtitle = item.subtitleText {
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.65))
                .padding(.top, 2)
        }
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
                .background(Color.red.opacity(0.3))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .padding(.top, 6)
        }
    }

    // MARK: - Inline Fields

    @ViewBuilder
    private var inlineFields: some View {
        switch item.blockType {
        case .assume:       assumeFields
        case .introduce:    introduceFields
        case .algebra:      algebraFields
        case .therefore:    thereforeFields
        case .contradiction: contradictionLabel
        case .cases:        EmptyView()
        case .use:          useFields
        }
    }
    
    private var useFields: some View {
        HStack(spacing: 6) {
            Text("Use").font(.body).foregroundStyle(.white.opacity(0.8))
            theoremPicker
        }
    }
    
    private var theoremPicker: some View {
        Menu {
            if availableTheorems.isEmpty {
                Text("No theorems available")
            } else {
                ForEach(availableTheorems, id: \.label) { theorem in
                    Button(theorem.displayName) {
                        item.theoremLabel = theorem.label
                        onCommit()
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(theoremDisplayName)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .animation(.none, value: item.theoremLabel)
        }
    }
    
    private var theoremDisplayName: String {
        if item.theoremLabel.isEmpty {
            return "select theorem"
        }
        return availableTheorems.first(where: { $0.label == item.theoremLabel })?.displayName ?? item.theoremLabel
    }

    @ViewBuilder
    private var assumeFields: some View {
        if item.isPrePlaced {
            HStack(spacing: 6) {
                Text(conditionDisplayText)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                if let subtitle = item.subtitleText {
                    Text("(\(subtitle))")
                        .font(.system(.body, design: .rounded).italic().weight(.bold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        } else {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    inlineField("expression", text: $item.expressionText)
                    if item.condition != .divides {
                        Text("is").font(.callout).foregroundStyle(.white.opacity(0.7))
                    }
                    conditionPicker
                    if item.condition == .divides {
                        inlineField("target", text: $item.divisorText)
                    }
                    if let subtitle = item.subtitleText {
                        Text("(\(subtitle))")
                            .font(.system(.subheadline, design: .rounded).italic().weight(.bold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer()
                }
            }
        }
    }

    private var introduceFields: some View {
        HStack(spacing: 4) {
            Text("Let").font(.body).foregroundStyle(.white.opacity(0.8))
            introduceNameField
            Text("=").font(.body).foregroundStyle(.white.opacity(0.8))
            introduceDefinitionField
            Spacer()
        }
    }
    
    @ViewBuilder
    private var introduceDefinitionField: some View {
        if editingFields {
            TextField("definition", text: $item.definitionText)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .focused($definitionFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: 120)
                .onChange(of: definitionFocused) { _, focused in
                    if !focused && !nameFocused {
                        editingFields = false
                        onCommit()
                    }
                }
        } else {
            Text(item.definitionText.isEmpty ? "definition" : item.definitionText)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(item.definitionText.isEmpty ? .white.opacity(0.4) : .white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .frame(maxWidth: 120)
                .onTapGesture {
                    editingFields = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { definitionFocused = true }
                }
        }
    }
    
    @ViewBuilder
    private var introduceNameField: some View {
        if editingFields {
            TextField("name", text: $item.variableName)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .focused($nameFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: 70)
                .onChange(of: item.variableName) { oldValue, newValue in
                    // Auto-jump to definition field after 1 character typed
                    if oldValue.isEmpty && newValue.count == 1 {
                        nameFocused = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            definitionFocused = true
                        }
                    }
                }
                .onChange(of: nameFocused) { _, focused in
                    if !focused && !definitionFocused {
                        editingFields = false
                        onCommit()
                    }
                }
        } else {
            Text(item.variableName.isEmpty ? "name" : item.variableName)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(item.variableName.isEmpty ? .white.opacity(0.4) : .white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .frame(maxWidth: 70)
                .onTapGesture {
                    editingFields = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { nameFocused = true }
                }
        }
    }

    private var algebraFields: some View {
        VStack(alignment: .leading, spacing: 2) {
            if editingFields {
                TextField("lhs = rhs", text: $item.equationText)
                    .font(.system(.body, design: .rounded).italic().weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .focused($fieldFocused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit {
                        editingFields = false
                        fieldFocused = false
                        onCommit()
                    }
            } else {
                Text(item.equationText.isEmpty ? "tap to enter equation" : prettyPrintEquations(item.equationText))
                    .font(.system(.body, design: .rounded).italic().weight(.bold))
                    .foregroundStyle(item.equationText.isEmpty ? .white.opacity(0.4) : .white)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .padding(4)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .onTapGesture {
                        editingFields = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { fieldFocused = true }
                    }
            }
        }
    }
    
    /// Pretty-print equations (each line is an equation like "a = b")
    private func prettyPrintEquations(_ text: String) -> String {
        text.split(separator: "\n").map { line in
            let parts = line.split(separator: "=", maxSplits: 1)
            if parts.count == 2 {
                let lhs = prettyPrint(String(parts[0]))
                let rhs = prettyPrint(String(parts[1]))
                return "\(lhs) = \(rhs)"
            }
            return prettyPrint(String(line))
        }.joined(separator: "\n")
    }

    @ViewBuilder
    private var thereforeFields: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                inlineField("expression", text: $item.expressionText)
                if item.condition != .divides {
                    Text("is").font(.callout).foregroundStyle(.white.opacity(0.7))
                }
                conditionPicker
                if item.condition == .divides {
                    inlineField("target", text: $item.divisorText)
                }
                Spacer()
            }
        }
    }

    private var contradictionLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: "bolt.fill").font(.body)
            Text("Contradiction!").font(.body.weight(.bold))
            Spacer()
        }
        .foregroundStyle(.white)
    }

    // MARK: - Inline Field

    @ViewBuilder
    private func inlineField(_ placeholder: String, text: Binding<String>, maxW: CGFloat = 130) -> some View {
        if editingFields {
            TextField(placeholder, text: text)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .focused($fieldFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: maxW)
        } else {
            Text(text.wrappedValue.isEmpty ? placeholder : text.wrappedValue)
                .font(.system(.body, design: .rounded).italic().weight(.bold))
                .foregroundStyle(text.wrappedValue.isEmpty ? .white.opacity(0.4) : .white)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .frame(maxWidth: maxW)
                .onTapGesture {
                    editingFields = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { fieldFocused = true }
                }
        }
    }

    private var conditionPicker: some View {
        Menu {
            ForEach(Condition.allCases, id: \.self) { c in
                Button(c.displayName) {
                    item.condition = c
                    onCommit()
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(item.condition.displayName).font(.callout.weight(.medium))
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    // MARK: - Computed

    private var conditionDisplayText: String {
        if item.condition == .divides {
            let a = prettyPrint(item.expressionText)
            let b = prettyPrint(item.divisorText)
            return item.condition.displayName(for: "\(a), \(b)")
        }
        return item.condition.displayName(for: prettyPrint(item.expressionText))
    }
    
    /// Prettify an expression string while preserving user's ordering and brackets
    /// Only does minimal symbol replacements (e.g., * -> ·, sqrt -> √, ^2 -> ²)
    private func prettyPrint(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return trimmed }
        // Preserve user's original text, only replace symbols for display
        return prettifyExpression(trimmed)
    }
    
    /// Shared prettification logic for expressions
    private func prettifyExpression(_ text: String) -> String {
        var result = text
            .replacingOccurrences(of: "*", with: "·")
            .replacingOccurrences(of: "sqrt(", with: "√(")
        
        // Handle ^(1/2) or ^1/2 -> √ prefix
        // Pattern: (base)^(1/2) or (base)^1/2 where base is identifier or parenthesized expr
        // Simple case: single identifier like n^1/2 -> √n
        if let regex = try? NSRegularExpression(pattern: #"(\w+)\^\(1/2\)"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√$1")
        }
        if let regex = try? NSRegularExpression(pattern: #"(\w+)\^1/2"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√$1")
        }
        // Parenthesized base: (expr)^(1/2) -> √(expr)
        if let regex = try? NSRegularExpression(pattern: #"\(([^)]+)\)\^\(1/2\)"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√($1)")
        }
        if let regex = try? NSRegularExpression(pattern: #"\(([^)]+)\)\^1/2"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "√($1)")
        }
        
        // Exponent prettification: ^2, ^3, etc -> superscripts
        let superscripts: [String: String] = [
            "^0": "⁰", "^1": "¹", "^2": "²", "^3": "³", "^4": "⁴",
            "^5": "⁵", "^6": "⁶", "^7": "⁷", "^8": "⁸", "^9": "⁹"
        ]
        for (pattern, replacement) in superscripts {
            result = result.replacingOccurrences(of: pattern, with: replacement)
        }
        
        return result
    }

    private var blockFillColor: Color {
        switch item.executionState {
        case .failure: return item.blockType.color.opacity(0.65)
        default:       return item.blockType.color
        }
    }

    // MARK: - Animations

    private func animateStateChange(from old: ExecutionState, to new: ExecutionState) {
        switch new {
        case .failure:
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            if !reduceMotion {
                withAnimation(.spring(response: 0.06, dampingFraction: 0.25)) { shakeOffset = 8 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    withAnimation(.spring(response: 0.06, dampingFraction: 0.25)) { shakeOffset = -6 }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    withAnimation(.spring(response: 0.1, dampingFraction: 0.5)) { shakeOffset = 0 }
                }
            }
        case .success where old != .success:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if !reduceMotion {
                withAnimation(.spring(response: 0.18, dampingFraction: 0.45)) {
                    successPulse = 1.02
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                        successPulse = 1.0
                    }
                }
            }
        default:
            break
        }
    }
}
