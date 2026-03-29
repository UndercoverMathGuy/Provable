import SwiftUI
import UIKit
import ProofEngine

struct WorkshopView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @StateObject private var orientationObserver = OrientationObserver()
    let lessonId: Int
    @State private var viewModel: WorkshopViewModel
    @State private var paletteDrag: PaletteDragState? = nil

    // Tap-to-insert morph animation
    @State private var tapInsertType: WorkspaceBlockType? = nil
    @State private var tapInsertPhase: CGFloat = 0
    
    // Track if a block is being dragged down towards palette (for delete zone)
    @State private var isBlockDraggedDown: Bool = false

    // Help popup state (lifted here so it renders above everything)
    @State private var helpBlockType: WorkspaceBlockType? = nil
    @State private var helpAnchorFrame: CGRect = .zero

    // One-time drag tutorial
    @AppStorage("hasCompletedFirstDrag") private var hasCompletedFirstDrag: Bool = false
    
    // Count of user-placed (non-pre-placed) blocks in workspace
    private var userPlacedBlockCount: Int {
        viewModel.workspaceItems.filter { !$0.isPrePlaced }.count
    }

    // Orientation from observer (stable, ignores keyboard)
    private var isPortrait: Bool { orientationObserver.orientation == .portrait }
    private var isLandscape: Bool { orientationObserver.orientation == .landscape }

    // Sidebar widths: adjust for orientation
    private var paletteWidth: CGFloat { isLandscape ? 250 : 200 }
    // Sidebar width: wider in portrait to show lesson content
    private func sidebarWidth(for screenWidth: CGFloat) -> CGFloat {
        if isPortrait {
            // Half screen width minus 20pt padding from center
            return (screenWidth / 2) - 20
        }
        // Landscape: ~1.5x wider (was 330, now ~500)
        return isLandscape ? 500 : 400 
    }

    init(lessonId: Int) {
        self.lessonId = lessonId
        let plan = LessonPlan.plan(for: lessonId)
        self._viewModel = State(initialValue: WorkshopViewModel(plan: plan))
    }

    private let workshopCoordinateSpace = "workshopSpace"

    var body: some View {
        GeometryReader { geo in
        ZStack {
                if isPortrait {
                    // Portrait layout: workspace + sidebar on top, horizontal palette at bottom
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            ProofWorkspaceView(
                                viewModel: viewModel,
                                isPortraitMode: true,
                                onDragDownStateChanged: { isDraggingDown in
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        isBlockDraggedDown = isDraggingDown
                                    }
                                },
                                outerCoordinateSpaceName: workshopCoordinateSpace
                            )

                            Divider()

                            ProofSidebarView(
                                viewModel: viewModel,
                                isPortrait: true
                            )
                            .frame(width: sidebarWidth(for: geo.size.width))
                        }
                        
                        HorizontalPaletteView(
                            coordinateSpaceName: workshopCoordinateSpace,
                            onDragStarted: { type, globalPos in
                                guard !viewModel.isComplete else { return }
                                paletteDrag = PaletteDragState(
                                    blockType: type,
                                    startPosition: globalPos,
                                    offset: .zero
                                )
                            },
                            onDragChanged: { translation in
                                paletteDrag?.offset = translation
                            },
                            onDragEnded: { translation in
                                guard let drag = paletteDrag else { return }
                                // In portrait, drag up to insert (negative Y)
                                if translation.height < -50 {
                                    // Check if drop is over a case zone
                                    let dropPoint = CGPoint(
                                        x: drag.startPosition.x + translation.width,
                                        y: drag.startPosition.y + translation.height
                                    )
                                    setCaseContextIfOverDropZone(at: dropPoint)
                                    viewModel.insertBlock(type: drag.blockType)
                                    hasCompletedFirstDrag = true
                                }
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    paletteDrag = nil
                                }
                            },
                            onBlockTapped: { type in
                                guard !viewModel.isComplete else { return }
                                startTapInsertAnimation(type: type)
                            },
                            animatingBlockType: tapInsertType,
                            isBlockBeingDraggedDown: isBlockDraggedDown,
                            onHelpTapped: { type, frame in
                                helpAnchorFrame = frame
                                helpBlockType = helpBlockType == type ? nil : type
                            }
                        )
                                            }
                } else {
                    // Landscape layout: palette on left, workspace center, sidebar right
                    HStack(spacing: 0) {
                        BlockPaletteView(coordinateSpaceName: workshopCoordinateSpace, onDragStarted: { type, globalPos in
                            guard !viewModel.isComplete else { return }
                            paletteDrag = PaletteDragState(
                                blockType: type,
                                startPosition: globalPos,
                                offset: .zero
                            )
                        }, onDragChanged: { translation in
                            paletteDrag?.offset = translation
                        }, onDragEnded: { translation in
                            guard let drag = paletteDrag else { return }
                            if translation.width > paletteWidth * 0.5 {
                                // Check if drop is over a case zone
                                let dropPoint = CGPoint(
                                    x: drag.startPosition.x + translation.width,
                                    y: drag.startPosition.y + translation.height
                                )
                                setCaseContextIfOverDropZone(at: dropPoint)
                                viewModel.insertBlock(type: drag.blockType)
                                hasCompletedFirstDrag = true
                            }
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                paletteDrag = nil
                            }
                        }, onBlockTapped: { type in
                            guard !viewModel.isComplete else { return }
                            startTapInsertAnimation(type: type)
                        }, animatingBlockType: tapInsertType, onHelpTapped: { type, frame in
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                helpBlockType = helpBlockType == type ? nil : type
                                helpAnchorFrame = frame
                            }
                        })
                        .frame(width: paletteWidth)
                        
                        Divider()

                        ProofWorkspaceView(
                            viewModel: viewModel,
                            outerCoordinateSpaceName: workshopCoordinateSpace
                        )

                        Divider()

                        ProofSidebarView(
                            viewModel: viewModel,
                            isPortrait: false
                        )
                        .frame(width: sidebarWidth(for: geo.size.width))
                    }
                }

            // Floating palette drag block
            if let drag = paletteDrag {
                GeometryReader { geo in
                    floatingPaletteBlock(drag: drag)
                }
                .allowsHitTesting(false)
            }

            // Tap-insert morph overlay
            if let blockType = tapInsertType {
                tapInsertOverlay(blockType: blockType, phase: tapInsertPhase)
            }

            // Help popup (rendered above everything)
            if let type = helpBlockType {
                BlockHelpPopup(
                    blockType: type,
                    anchorFrame: helpAnchorFrame,
                    onDismiss: {
                        helpBlockType = nil
                    }
                )
                .zIndex(10002)
            }

            // One-time drag tutorial overlay
            if !hasCompletedFirstDrag && !viewModel.isComplete && userPlacedBlockCount == 0 {
                DragTutorialOverlay(
                    paletteWidth: paletteWidth,
                    sidebarWidth: sidebarWidth(for: geo.size.width),
                    isPortrait: isPortrait
                )
                .allowsHitTesting(false)
                .zIndex(9999)
                .transition(.opacity)
            }

        }
        }
        .coordinateSpace(name: workshopCoordinateSpace)
        .onTapGesture {
            // Dismiss keyboard when tapping outside text fields
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            // Dismiss help popup
            // Help popup handles its own dismissal via its tap-to-dismiss background
        }
        .navigationTitle(viewModel.plan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Restart", systemImage: "arrow.counterclockwise") {
                    viewModel.restart()
                }
            }
        }
        .onChange(of: viewModel.isComplete) { _, isComplete in
            if isComplete {
                appState.completeLesson(lessonId)
                viewModel.saveCompletedProof()
                
                // Auto-navigate back to LearnView after a short delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    appState.lessonNavigationPath.removeLast()
                }
            }
        }
        .onAppear {
            // Populate theorems without animation to avoid layout jump
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                if viewModel.availableTheorems.isEmpty {
                    populateAvailableTheorems()
                }
            }
            // Layout stability is now set in GeometryReader
        }
    }
    
    /// Check if drop point is over a case drop zone and set activeCaseContext if so
    /// Uses closest zone center to handle edge cases where point is near boundary
    private func setCaseContextIfOverDropZone(at point: CGPoint) {
        var bestMatch: (casesItemID: UUID, caseIndex: Int, distance: CGFloat)? = nil
        
        for (key, frame) in viewModel.caseDropZones {
            // Only consider zones that contain the point
            guard frame.contains(point) else { continue }
            
            // Parse key: "casesItemID_caseIndex"
            let parts = key.split(separator: "_")
            guard parts.count == 2,
                  let casesItemID = UUID(uuidString: String(parts[0])),
                  let caseIndex = Int(parts[1]) else { continue }
            
            // Calculate distance from point to zone center
            let centerY = frame.midY
            let distance = abs(point.y - centerY)
            
            // Keep the zone with smallest distance (point closest to center)
            if bestMatch == nil || distance < bestMatch!.distance {
                bestMatch = (casesItemID, caseIndex, distance)
            }
        }
        
        if let match = bestMatch {
            viewModel.activeCaseContext = (casesItemID: match.casesItemID, caseIndex: match.caseIndex)
        } else {
            viewModel.activeCaseContext = nil
        }
    }
    
    private func populateAvailableTheorems() {
        var theorems: [(label: String, displayName: String)] = []
        var seenLabels: Set<String> = []
        
        // Add pre-registered theorems for current lesson
        for theorem in viewModel.plan.preRegisteredTheorems {
            theorems.append((theorem.label, formatTheoremName(theorem.entry.name)))
            seenLabels.insert(theorem.label)
        }
        
        // Add theorems from completed lessons (or all lessons if DEBUG_UNLOCK_ALL_LESSONS)
        // Skip lessons that are already covered by pre-registered theorems
        let lessonsToInclude: [ProofLesson]
        if DEBUG_UNLOCK_ALL_LESSONS {
            lessonsToInclude = appState.lessons.filter { $0.id != lessonId }
        } else {
            lessonsToInclude = appState.lessons.filter { $0.status == .completed && $0.id != lessonId }
        }
        
        // Map pre-registered theorem names to lesson IDs they represent
        // Use exact matching on theorem conclusion to avoid false positives
        let preRegisteredLessonIds: Set<Int> = Set(viewModel.plan.preRegisteredTheorems.compactMap { theorem -> Int? in
            // Check if this pre-registered theorem's conclusion matches a lesson's goal
            for lesson in appState.lessons {
                let plan = LessonPlan.plan(for: lesson.id)
                // Match by comparing the theorem conclusion with the lesson's goal
                let theoremConclusion = theorem.entry.conclusion.joined()
                let lessonGoal = plan.goalCondition.mmPredicate + "(" + plan.goalExpressions.joined(separator: ",") + ")"
                // Normalize for comparison
                let normalizedTheorem = theoremConclusion.replacingOccurrences(of: " ", with: "")
                let normalizedGoal = lessonGoal.replacingOccurrences(of: " ", with: "")
                if normalizedTheorem == normalizedGoal {
                    return lesson.id
                }
            }
            return nil
        })
        
        for lesson in lessonsToInclude {
            // Skip if this lesson is already represented by a pre-registered theorem
            if preRegisteredLessonIds.contains(lesson.id) {
                continue
            }
            
            let plan = LessonPlan.plan(for: lesson.id)
            let label = "lesson_\(lesson.id)"
            
            // Skip if we've already seen this label
            if seenLabels.contains(label) {
                continue
            }
            seenLabels.insert(label)
            
            // Create theorem from the lesson's proven statement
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
            
            let entry = TheoremEntry(
                name: plan.title,
                hypotheses: hypotheses,
                conclusion: conclusionTokens,
                variables: variables
            )
            
            // Register theorem in proof context and store for re-registration
            viewModel.proofContext.registerTheorem(entry, label: label)
            viewModel.registeredTheoremEntries.append((label, entry))
            
            theorems.append((label, plan.title))
        }
        
        viewModel.availableTheorems = theorems
    }
    
    private func formatTheoremName(_ name: String) -> String {
        name.replacingOccurrences(of: "_", with: " ")
    }
    
    private func extractVariables(from expressions: [String]) -> [String] {
        var vars = Set<String>()
        for expr in expressions {
            for char in expr where char.isLetter && char.isLowercase {
                vars.insert(String(char))
            }
        }
        return vars.sorted()
    }
    
    private func tokenizeExpression(_ expr: String) -> [String] {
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

    // MARK: - Floating Palette Block

    private func morphProgress(for drag: PaletteDragState) -> CGFloat {
        let threshold = paletteWidth * 0.4
        let progress = max(0, drag.offset.width - threshold * 0.3) / threshold
        return min(1.0, progress)
    }

    @ViewBuilder
    private func floatingPaletteBlock(drag: PaletteDragState) -> some View {
        let morph = morphProgress(for: drag)

        Group {
            if morph < 0.5 {
                HStack(spacing: 8) {
                    Image(systemName: drag.blockType.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 20)
                    Text(drag.blockType.displayName)
                        .font(.callout.weight(.medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(drag.blockType.color)
                )
                .frame(width: paletteWidth - 24)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Image(systemName: drag.blockType.icon)
                            .font(.system(size: 12, weight: .bold))
                        Text(drag.blockType.displayName.uppercased())
                            .font(.caption2.weight(.heavy))
                        Spacer()
                    }
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.bottom, 4)

                    placeholderFields(for: drag.blockType)
                }
                .padding(.top, 10)
                .padding(.bottom, 10)
                .padding(.horizontal, 12)
                .background(
                    ScratchBlockShape(
                        hasTopNotch: false,
                        hasBottomTab: true,
                        notchDepth: 6
                    )
                    .fill(drag.blockType.color)
                )
                .frame(width: 280)
            }
        }
        .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
        .scaleEffect(1.0 + morph * 0.05)
        .position(
            x: drag.startPosition.x + drag.offset.width,
            y: drag.startPosition.y + drag.offset.height
        )
        .zIndex(10000)
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: morph >= 0.5)
    }

    @ViewBuilder
    private func placeholderFields(for type: WorkspaceBlockType) -> some View {
        switch type {
        case .assume:
            HStack(spacing: 4) {
                placeholderBox("expression")
                Text("is").font(.caption).foregroundStyle(.white.opacity(0.7))
                placeholderBox("even")
            }
        case .introduce:
            HStack(spacing: 4) {
                Text("Let").font(.callout).foregroundStyle(.white.opacity(0.8))
                placeholderBox("name")
                Text("=").font(.callout).foregroundStyle(.white.opacity(0.8))
                placeholderBox("definition")
            }
        case .algebra:
            placeholderBox("equations")
                .frame(maxWidth: .infinity)
        case .therefore:
            HStack(spacing: 4) {
                placeholderBox("expression")
                Text("is").font(.caption).foregroundStyle(.white.opacity(0.7))
                placeholderBox("condition")
            }
        case .contradiction:
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill").font(.callout)
                Text("Contradiction!").font(.callout.weight(.bold))
            }
            .foregroundStyle(.white)
        case .cases:
            HStack(spacing: 4) {
                Image(systemName: "arrow.branch").font(.caption)
                Text("even / odd split").font(.caption.weight(.medium))
            }
            .foregroundStyle(.white.opacity(0.8))
        case .use:
            HStack(spacing: 4) {
                Image(systemName: "book.closed").font(.caption)
                Text("select theorem").font(.caption.weight(.medium))
            }
            .foregroundStyle(.white.opacity(0.8))
        }
    }

    private func placeholderBox(_ text: String) -> some View {
        Text(text)
            .font(.callout.monospaced())
            .foregroundStyle(.white.opacity(0.4))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    // MARK: - Tap Insert Morph Animation

    private func startTapInsertAnimation(type: WorkspaceBlockType) {
        guard tapInsertType == nil else { return }

        hasCompletedFirstDrag = true

        // Cases blocks are too large for morph — insert directly
        if type == .cases || type == .use {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            viewModel.insertBlock(type: type)
            return
        }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        tapInsertType = type
        tapInsertPhase = 0

        withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
            tapInsertPhase = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            viewModel.insertBlock(type: type)
            tapInsertType = nil
            tapInsertPhase = 0
        }
    }

    @ViewBuilder
    private func tapInsertOverlay(blockType: WorkspaceBlockType, phase: CGFloat) -> some View {
        let startX: CGFloat = paletteWidth / 2
        let endX: CGFloat = paletteWidth + 160
        let x = startX + (endX - startX) * phase

        let baseY: CGFloat = 140
        let arcLift: CGFloat = -30 * sin(phase * .pi)
        let y = baseY + arcLift

        let startW: CGFloat = paletteWidth - 24
        let endW: CGFloat = 300
        let w = startW + (endW - startW) * phase

        // Both forms rendered simultaneously, crossfading
        ZStack {
            // Palette chip form — fades out
            HStack(spacing: 8) {
                Image(systemName: blockType.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 20)
                Text(blockType.displayName)
                    .font(.callout.weight(.medium))
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(blockType.color)
            )
            .opacity(1 - smoothstep(phase, edge0: 0.2, edge1: 0.6))

            // Scratch block form — fades in
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: blockType.icon)
                        .font(.system(size: 12, weight: .bold))
                    Text(blockType.displayName.uppercased())
                        .font(.caption2.weight(.heavy))
                    Spacer()
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.bottom, 4)

                placeholderFields(for: blockType)
            }
            .padding(.top, 10)
            .padding(.bottom, 10)
            .padding(.horizontal, 12)
            .background(
                ScratchBlockShape(
                    hasTopNotch: false,
                    hasBottomTab: true,
                    notchDepth: 6
                )
                .fill(blockType.color)
            )
            .opacity(smoothstep(phase, edge0: 0.2, edge1: 0.6))
        }
        .frame(width: w)
        .shadow(color: .black.opacity(0.2 + phase * 0.15), radius: 6 + phase * 8, y: 2 + phase * 4)
        .scaleEffect(0.95 + phase * 0.1)
        .opacity(phase > 0.85 ? max(0, 1 - (phase - 0.85) / 0.15) : 1.0)
        .position(x: x, y: y)
        .allowsHitTesting(false)
        .zIndex(10001)
    }

    /// Hermite smoothstep for a buttery crossfade
    private func smoothstep(_ x: CGFloat, edge0: CGFloat, edge1: CGFloat) -> CGFloat {
        let t = max(0, min(1, (x - edge0) / (edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }
}

struct PaletteDragState {
    let blockType: WorkspaceBlockType
    let startPosition: CGPoint
    var offset: CGSize
}
