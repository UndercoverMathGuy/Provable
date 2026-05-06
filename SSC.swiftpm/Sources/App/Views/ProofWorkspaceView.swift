import SwiftUI
import UIKit

struct ProofWorkspaceView: View {
    @Bindable var viewModel: WorkshopViewModel
    var isPortraitMode: Bool = false
    var onDragDownStateChanged: ((Bool) -> Void)? = nil
    var outerCoordinateSpaceName: String? = nil
    var isDragTutorialActive: Bool = false

    private let notchDepth: CGFloat = 6
    private let workspaceCoordinateSpace = "proofWorkspaceSpace"

    @State private var draggingIndex: Int? = nil
    @State private var dragTranslation: CGSize = .zero
    @State private var dragStartPosition: CGPoint = .zero
    @State private var dragWillDelete: Bool = false
    @State private var dragWillDeleteDown: Bool = false
    @State private var longPressActivated: Bool = false
    @State private var dropTargetIndex: Int? = nil  // Where the block will be inserted
    @State private var blockFrames: [UUID: CGRect] = [:]  // Track block positions
    @State private var hasAppeared: Bool = false  // Prevent animation on initial load
    @State private var displayedHintStep: Int = 0  // Delayed hint step
    @State private var isHintVisible: Bool = true  // For fade transition
    @State private var keyboardHeight: CGFloat = 0
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    /// Current user step = count of VERIFIED user-placed blocks
    /// Only advances when block is successfully verified, not just placed
    private var verifiedStepCount: Int {
        let userPlacedItems = viewModel.workspaceItems.filter { !$0.isPrePlaced }
        let verifiedCount = userPlacedItems.filter { $0.executionState == .success }.count
        return verifiedCount
    }
    
    /// Current tutorial step for the user's progress (uses delayed display step)
    private var currentTutorialStep: TutorialStep? {
        viewModel.plan.tutorialSteps.first { $0.stepIndex == displayedHintStep }
    }
    
    /// Current case hint (defaults to case 0 if no case active)
    private var currentCaseHint: String? {
        let caseIndex = viewModel.activeCaseContext?.caseIndex ?? 0
        return viewModel.plan.caseHint(for: caseIndex)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(viewModel.workspaceItems.enumerated()), id: \.element.id) { index, _ in
                                let isDragged = draggingIndex == index
                                let blockType = viewModel.workspaceItems[index].blockType
                                
                                // Drop indicator before this block
                                if let target = dropTargetIndex, target == index, draggingIndex != index {
                                    dropIndicatorView()
                                }

                                if blockType == .cases {
                                    CasesBlockView(
                                        item: $viewModel.workspaceItems[index],
                                        index: index,
                                        totalCount: viewModel.workspaceItems.count,
                                        isProofComplete: viewModel.isComplete,
                                        onCommit: { viewModel.commitCaseSubItemEdits() },
                                        onCaseTapped: { caseIdx in
                                            guard index < viewModel.workspaceItems.count else { return }
                                            viewModel.activeCaseContext = (
                                                casesItemID: viewModel.workspaceItems[index].id,
                                                caseIndex: caseIdx
                                            )
                                        },
                                        activeCaseIndex: activeCaseIndex(for: index),
                                        onDeleteSubItem: { caseIdx, subIdx in
                                            guard index < viewModel.workspaceItems.count else { return }
                                            viewModel.deleteCaseSubItem(
                                                casesItemID: viewModel.workspaceItems[index].id,
                                                caseIndex: caseIdx,
                                                subItemIndex: subIdx
                                            )
                                        },
                                        onCaseDropZoneChanged: { caseIdx, frame in
                                            guard index < viewModel.workspaceItems.count else { return }
                                            let key = "\(viewModel.workspaceItems[index].id)_\(caseIdx)"
                                            viewModel.caseDropZones[key] = frame
                                        },
                                        coordinateSpaceName: outerCoordinateSpaceName ?? workspaceCoordinateSpace,
                                        onMoveUp: index > 0 ? {
                                            viewModel.moveWorkspaceItem(from: index, to: index - 1)
                                        } : nil,
                                        onMoveDown: index < viewModel.workspaceItems.count - 1 ? {
                                            viewModel.moveWorkspaceItem(from: index, to: index + 2)
                                        } : nil,
                                        onDelete: !viewModel.workspaceItems[index].isPrePlaced ? {
                                            viewModel.deleteWorkspaceItem(at: index)
                                        } : nil
                                    )
                                    .id(viewModel.workspaceItems[index].id)
                                    .zIndex(zIndex(for: index))
                                    .opacity(isDragged ? 0.25 : 1.0)
                                    .gesture(dragGesture(for: index, geo: geo))
                                } else {
                                    WorkspaceBlockView(
                                        item: $viewModel.workspaceItems[index],
                                        index: index,
                                        totalCount: viewModel.workspaceItems.count,
                                        isBeingDragged: isDragged,
                                        isProofComplete: viewModel.isComplete,
                                        onCommit: { viewModel.commitItemEdits(at: index) },
                                        availableTheorems: viewModel.availableTheorems,
                                        onMoveUp: index > 0 ? {
                                            viewModel.moveWorkspaceItem(from: index, to: index - 1)
                                        } : nil,
                                        onMoveDown: index < viewModel.workspaceItems.count - 1 ? {
                                            viewModel.moveWorkspaceItem(from: index, to: index + 2)
                                        } : nil,
                                        onDelete: !viewModel.workspaceItems[index].isPrePlaced ? {
                                            viewModel.deleteWorkspaceItem(at: index)
                                        } : nil
                                    )
                                    .id(viewModel.workspaceItems[index].id)
                                    .zIndex(zIndex(for: index))
                                    .opacity(isDragged ? 0.25 : 1.0)
                                    .gesture(dragGesture(for: index, geo: geo))
                                }
                            }

                            // Drop indicator at end
                            if let target = dropTargetIndex, target == viewModel.workspaceItems.count {
                                dropIndicatorView()
                            }
                            
                            // Tutorial text below blocks (case hint takes priority)
                            Group {
                                if let caseHint = currentCaseHint {
                                    caseHintTextView(text: caseHint)
                                } else if let step = currentTutorialStep {
                                    tutorialTextView(step: step)
                                }
                            }
                            .padding(.top, isDragTutorialActive ? 100 : 0)
                            .opacity(isHintVisible ? 1 : 0)
                            .offset(y: isHintVisible ? 0 : 8)
                            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: isHintVisible)
                            .animation(.easeInOut(duration: 0.25), value: isDragTutorialActive)
                            
                            // Tap on empty space clears case context
                            Color.clear
                                .frame(height: 120)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    viewModel.activeCaseContext = nil
                                }

                            // Trailing spacer that grows with the keyboard so scrollTo(.center) has room
                            Color.clear
                                .frame(height: keyboardHeight > 0 ? geo.size.height * 0.5 : 0)
                        }
                        .padding(.top, 20)
                        .padding(.leading, 16)
                        .padding(.trailing, 42)
                        .animation(hasAppeared && !reduceMotion ? .spring(response: 0.4, dampingFraction: 0.85) : nil, value: viewModel.workspaceItems.map(\.id))
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Color.clear.frame(height: keyboardHeight)
                    }
                    .onAppear {
                        // Sync displayed hint with actual proof state
                        displayedHintStep = verifiedStepCount
                        // Delay enabling animations to prevent initial load jump
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            hasAppeared = true
                        }
                    }
                    .onChange(of: verifiedStepCount) { oldStep, newStep in
                        guard newStep != oldStep else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            isHintVisible = false
                        }
                        // Advancing keeps the celebration delay; regressing (reset) snaps back fast
                        let delay = newStep > oldStep ? 1.0 : 0.2
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            displayedHintStep = newStep
                            withAnimation(.easeIn(duration: 0.3)) {
                                isHintVisible = true
                            }
                        }
                    }
                    .onChange(of: viewModel.workspaceItems.map(\.id)) { _, _ in
                        // Re-sync if blocks added/removed/reordered without changing verified count
                        guard displayedHintStep != verifiedStepCount else { return }
                        displayedHintStep = verifiedStepCount
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                        updateKeyboard(from: note, proxy: proxy)
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { note in
                        updateKeyboard(from: note, proxy: proxy, forceHidden: true)
                    }
                    .onChange(of: viewModel.workspaceItems.count) { oldCount, newCount in
                        // Only scroll when adding new items, not on initial load
                        guard hasAppeared, newCount > oldCount, let last = viewModel.workspaceItems.last else { return }
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }

                // Floating dragged block
                if let idx = draggingIndex, idx < viewModel.workspaceItems.count {
                    draggedBlockOverlay(index: idx, geo: geo)
                }

                // Note: Badge is now rendered in WorkshopView to be above the dismiss overlay
            }
            .coordinateSpace(name: workspaceCoordinateSpace)
        }
        .background(Color.appGroupedBackground)
    }

    // MARK: - Keyboard Tracking

    /// Single source of truth for keyboard-driven layout: matches the system
    /// keyboard's animation curve + duration so the inset, the trailing spacer,
    /// and the scrollTo all move on the same timeline (no jumpy double-animation).
    private func updateKeyboard(from note: Notification, proxy: ScrollViewProxy, forceHidden: Bool = false) {
        let info = note.userInfo
        let endFrame = (info?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect) ?? .zero
        let duration = (info?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double) ?? 0.25
        let curveRaw = (info?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int) ?? 0

        // Convert keyboard frame into this view's coordinate space to get the
        // portion that actually overlaps (handles split / floating keyboards).
        let screenHeight = UIScreen.main.bounds.height
        let overlap = forceHidden ? 0 : max(0, screenHeight - endFrame.minY)

        let animation: Animation = {
            switch UIView.AnimationCurve(rawValue: curveRaw) ?? .easeInOut {
            case .easeIn:    return .easeIn(duration: duration)
            case .easeOut:   return .easeOut(duration: duration)
            case .linear:    return .linear(duration: duration)
            default:         return .easeInOut(duration: duration)
            }
        }()

        withAnimation(animation) {
            keyboardHeight = overlap
            if let last = viewModel.workspaceItems.last {
                proxy.scrollTo(last.id, anchor: overlap > 0 ? .center : .bottom)
            }
        }
    }

    // MARK: - Dragged Block Overlay

    @ViewBuilder
    private func draggedBlockOverlay(index: Int, geo: GeometryProxy) -> some View {
        let deleteProgress = min(1.0, max(0, -dragTranslation.width / (geo.size.width * 0.4)))
        let item = viewModel.workspaceItems[index]

        Group {
            if item.blockType == .cases {
                draggedCasesOverlay(item: item)
            } else {
                WorkspaceBlockView(
                    item: $viewModel.workspaceItems[index],
                    index: index,
                    totalCount: viewModel.workspaceItems.count,
                    isBeingDragged: true,
                    isProofComplete: false,
                    onCommit: { },
                    availableTheorems: viewModel.availableTheorems
                )
            }
        }
        .padding(.horizontal, 16)
        .scaleEffect(1.05)
        .opacity(1.0 - deleteProgress * 0.6)
        .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
        .position(
            x: dragStartPosition.x + dragTranslation.width,
            y: dragStartPosition.y + dragTranslation.height
        )
        .allowsHitTesting(false)
        .zIndex(9999)
    }

    /// Compact summary shown when dragging a cases block (full block is too large)
    private func draggedCasesOverlay(item: WorkspaceItem) -> some View {
        let casesColor: Color = .adaptive(light: "C07020", dark: "C07020")
        let specs = item.caseSpecs ?? []
        let subItems = item.caseSubItems ?? []
        let totalSub = subItems.reduce(0) { $0 + $1.count }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.branch")
                    .font(.system(size: 12, weight: .bold))
                Text("CASES")
                    .font(.caption2.weight(.heavy))
                Spacer()
                if item.isPrePlaced {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding(.bottom, 4)

            // Compact case summary
            ForEach(Array(specs.enumerated()), id: \.offset) { idx, spec in
                HStack(spacing: 4) {
                    Text("Case \(idx + 1):")
                        .font(.caption2.weight(.semibold))
                    Text(spec.condition.displayName(for: spec.expressions.joined(separator: ", ")))
                        .font(.caption2)
                    if idx < subItems.count {
                        Text("(\(subItems[idx].count) blocks)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    Spacer()
                }
                .foregroundStyle(.white.opacity(0.8))
                .padding(.vertical, 1)
            }

            if totalSub > 0 {
                Text("\(totalSub) block\(totalSub == 1 ? "" : "s") inside")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(casesColor)
        )
    }

    // MARK: - Case Hint Text View
    
    private func caseHintTextView(text: String) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.branch")
                    .font(.system(size: 14, weight: .semibold))
                Text("Case \((viewModel.activeCaseContext?.caseIndex ?? 0) + 1)")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(WorkspaceBlockType.cases.color.opacity(0.8))
            
            MarkdownText(
                text,
                equationColor: WorkspaceBlockType.cases.color.opacity(0.7),
                equationFont: .system(.body, design: .rounded).italic().weight(.bold)
            )
                .font(.system(.body, design: .rounded))
                .foregroundStyle(Color.primary.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    // MARK: - Tutorial Text View
    
    private func tutorialTextView(step: TutorialStep) -> some View {
        VStack(spacing: 8) {
            if let blockType = step.introducesBlockType {
                HStack(spacing: 6) {
                    Image(systemName: blockType.icon)
                        .font(.system(size: 14, weight: .semibold))
                    Text("New: \(blockType.displayName)")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(blockType.color)
            }

            MarkdownText(
                step.text,
                equationColor: step.introducesBlockType?.color ?? .accentColor,
                equationFont: .system(.body, design: .rounded).italic().weight(.bold),
                textColor: Color(UIColor { traits in
                    traits.userInterfaceStyle == .dark
                        ? UIColor(white: 1.0, alpha: 0.6)
                        : UIColor(white: 0.0, alpha: 0.6)
                })
            )
                .font(.system(.body, design: .rounded).weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    // MARK: - Drop Indicator View
    
    @ViewBuilder
    private func dropIndicatorView() -> some View {
        // Account for block tessellation: blocks have bottom padding (notchDepth) 
        // and negative top padding (-notchDepth) to overlap. The indicator needs
        // asymmetric padding to appear centered between blocks.
        HStack(spacing: 8) {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 8, height: 8)
            Rectangle()
                .fill(Color.accentColor)
                .frame(height: 3)
            Circle()
                .fill(Color.accentColor)
                .frame(width: 8, height: 8)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .transition(.opacity.combined(with: .scale(scale: 0.8)))
    }

    // MARK: - Drag Gesture (Long Press + Drag)

    private func dragGesture(for index: Int, geo: GeometryProxy) -> some Gesture {
        let item = viewModel.workspaceItems[index]
        
        // Long press to activate drag mode (0.08s to distinguish from scroll)
        let longPress = LongPressGesture(minimumDuration: 0.08)
            .onEnded { _ in
                guard !item.isPrePlaced else { return }
                longPressActivated = true
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        
        // Drag gesture - requires 10pt movement to distinguish from scroll
        let drag = DragGesture(minimumDistance: 10, coordinateSpace: .named(workspaceCoordinateSpace))
            .onChanged { value in
                guard !item.isPrePlaced else { return }
                guard longPressActivated else { return }

                if draggingIndex == nil {
                    viewModel.activeCaseContext = nil
                    dragStartPosition = value.startLocation
                }

                draggingIndex = index
                dragTranslation = value.translation

                // Left swipe delete (landscape)
                let newWillDelete = value.translation.width < -(geo.size.width * 0.35)
                if newWillDelete != dragWillDelete {
                    if newWillDelete {
                        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                    }
                    dragWillDelete = newWillDelete
                }
                
                // Down swipe delete (portrait mode)
                if isPortraitMode {
                    let newWillDeleteDown = value.translation.height > (geo.size.height * 0.25)
                    if newWillDeleteDown != dragWillDeleteDown {
                        if newWillDeleteDown {
                            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                        }
                        dragWillDeleteDown = newWillDeleteDown
                        onDragDownStateChanged?(newWillDeleteDown)
                    }
                }

                // Calculate drop target based on current drag position (only if not in delete zone)
                if !dragWillDelete && !dragWillDeleteDown {
                    let currentY = dragStartPosition.y + dragTranslation.height
                    let newTarget = calculateDropTarget(currentY: currentY, fromIndex: index)
                    if newTarget != dropTargetIndex {
                        dropTargetIndex = newTarget
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                } else {
                    dropTargetIndex = nil
                }
            }
            .onEnded { value in
                guard !item.isPrePlaced else { return }
                
                let currentDraggingIndex = draggingIndex
                let currentDropTarget = dropTargetIndex
                
                // Reset long press state and notify parent
                defer { 
                    longPressActivated = false
                    onDragDownStateChanged?(false)
                    dragWillDeleteDown = false
                    dropTargetIndex = nil
                }
                
                guard currentDraggingIndex != nil else {
                    resetDrag()
                    return
                }

                // Check velocity: if flicking left fast enough AND already moved significantly left, delete
                let velocityX = value.predictedEndTranslation.width - value.translation.width
                let flungLeft = velocityX < -200 && value.translation.width < -(geo.size.width * 0.15)
                
                // Check velocity for downward fling in portrait mode - must have moved significantly down
                let velocityY = value.predictedEndTranslation.height - value.translation.height
                let flungDown = isPortraitMode && velocityY > 200 && value.translation.height > (geo.size.height * 0.1)
                
                if dragWillDelete || flungLeft {
                    withAnimation(.easeIn(duration: 0.15)) {
                        dragTranslation = CGSize(width: -geo.size.width, height: dragTranslation.height)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        viewModel.deleteWorkspaceItem(at: index)
                        resetDrag()
                    }
                } else if dragWillDeleteDown || flungDown {
                    withAnimation(.easeIn(duration: 0.15)) {
                        dragTranslation = CGSize(width: dragTranslation.width, height: geo.size.height)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        viewModel.deleteWorkspaceItem(at: index)
                        resetDrag()
                    }
                } else if let target = currentDropTarget, target != index && target != index + 1 {
                    // Move to drop target position
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        viewModel.moveWorkspaceItem(from: index, to: target)
                        resetDrag()
                    }
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        resetDrag()
                    }
                }
            }
        
        return longPress.sequenced(before: drag)
    }
    
    /// Calculate which position the block should be dropped at based on Y coordinate
    private func calculateDropTarget(currentY: CGFloat, fromIndex: Int) -> Int? {
        // Find the first non-preplaced index (can't drop before preplaced blocks)
        let firstMovableIndex = viewModel.workspaceItems.firstIndex { !$0.isPrePlaced } ?? 0
        
        // Estimate block heights (approximate - each block is roughly 60-80pt)
        let estimatedBlockHeight: CGFloat = 105
        let topPadding: CGFloat = 20
        
        // Calculate cumulative heights to find drop position
        var cumulativeY: CGFloat = topPadding
        
        for i in 0..<viewModel.workspaceItems.count {
            // Skip the block being dragged in height calculation
            let blockHeight: CGFloat = (i == fromIndex) ? 0 : estimatedBlockHeight
            let blockMidY = cumulativeY + blockHeight / 2
            
            // If current drag Y is above this block's midpoint, drop before it
            if currentY < blockMidY && i >= firstMovableIndex {
                return i
            }
            
            cumulativeY += blockHeight
        }
        
        // If we're past all blocks, drop at end
        return viewModel.workspaceItems.count
    }

    private func resetDrag() {
        draggingIndex = nil
        dragTranslation = .zero
        dragWillDelete = false
        dropTargetIndex = nil
    }
    
    // MARK: - UIKit Gesture Handlers
    
    private func handleDragChanged(index: Int, translation: CGSize, geo: GeometryProxy) {
        guard longPressActivated else { return }
        
        if draggingIndex == nil {
            viewModel.activeCaseContext = nil
            // Use current block position as start
            dragStartPosition = .zero
        }
        
        draggingIndex = index
        dragTranslation = translation
        
        // Left swipe delete (landscape)
        let newWillDelete = translation.width < -(geo.size.width * 0.35)
        if newWillDelete != dragWillDelete {
            if newWillDelete {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }
            dragWillDelete = newWillDelete
        }
        
        // Down swipe delete (portrait mode)
        if isPortraitMode {
            let newWillDeleteDown = translation.height > (geo.size.height * 0.25)
            if newWillDeleteDown != dragWillDeleteDown {
                if newWillDeleteDown {
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                }
                dragWillDeleteDown = newWillDeleteDown
                onDragDownStateChanged?(newWillDeleteDown)
            }
        }
        
        // Calculate drop target based on current drag position (only if not in delete zone)
        if !dragWillDelete && !dragWillDeleteDown {
            let currentY = translation.height
            let newTarget = calculateDropTargetFromTranslation(translationY: currentY, fromIndex: index)
            if newTarget != dropTargetIndex {
                dropTargetIndex = newTarget
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        } else {
            dropTargetIndex = nil
        }
    }
    
    private func handleDragEnded(index: Int, translation: CGSize, geo: GeometryProxy) {
        let currentDraggingIndex = draggingIndex
        let currentDropTarget = dropTargetIndex
        
        // Reset long press state and notify parent
        defer {
            longPressActivated = false
            onDragDownStateChanged?(false)
            dragWillDeleteDown = false
            dropTargetIndex = nil
        }
        
        guard currentDraggingIndex != nil else {
            resetDrag()
            return
        }
        
        // Check for delete gestures
        let flungLeft = translation.width < -100
        let flungDown = isPortraitMode && translation.height > 100
        
        if dragWillDelete || flungLeft {
            withAnimation(.easeIn(duration: 0.15)) {
                dragTranslation = CGSize(width: -geo.size.width, height: dragTranslation.height)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                viewModel.deleteWorkspaceItem(at: index)
                resetDrag()
            }
        } else if dragWillDeleteDown || flungDown {
            withAnimation(.easeIn(duration: 0.15)) {
                dragTranslation = CGSize(width: dragTranslation.width, height: geo.size.height)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                viewModel.deleteWorkspaceItem(at: index)
                resetDrag()
            }
        } else if let target = currentDropTarget, target != index && target != index + 1 {
            // Move to drop target position
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                viewModel.moveWorkspaceItem(from: index, to: target)
                resetDrag()
            }
        } else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                resetDrag()
            }
        }
    }
    
    private func resetDragState() {
        longPressActivated = false
        onDragDownStateChanged?(false)
        dragWillDeleteDown = false
        dropTargetIndex = nil
        resetDrag()
    }
    
    /// Calculate drop target based on translation Y (relative movement)
    private func calculateDropTargetFromTranslation(translationY: CGFloat, fromIndex: Int) -> Int? {
        let firstMovableIndex = viewModel.workspaceItems.firstIndex { !$0.isPrePlaced } ?? 0
        let estimatedBlockHeight: CGFloat = 105
        
        // Calculate how many blocks we've moved past
        let blocksMoved = Int(translationY / estimatedBlockHeight)
        var targetIndex = fromIndex + blocksMoved
        
        // Clamp to valid range
        targetIndex = max(firstMovableIndex, min(targetIndex, viewModel.workspaceItems.count))
        
        // Don't return same position or adjacent (no-op)
        if targetIndex == fromIndex || targetIndex == fromIndex + 1 {
            return nil
        }
        
        return targetIndex
    }

    private func zIndex(for index: Int) -> Double {
        if draggingIndex == index { return 1000 }
        return Double(viewModel.workspaceItems.count - index)
    }

    private func activeCaseIndex(for itemIndex: Int) -> Int? {
        guard let ctx = viewModel.activeCaseContext,
              itemIndex < viewModel.workspaceItems.count,
              viewModel.workspaceItems[itemIndex].id == ctx.casesItemID else { return nil }
        return ctx.caseIndex
    }
}
