import SwiftUI
import ProofEngine

struct TutorialAnimationView: View {
    let animation: TutorialAnimation
    let animationId: UUID  // Used to detect page changes
    
    @StateObject private var orientationObserver = OrientationObserver()
    @State private var visibleBlocks: [AnimatedBlock] = []
    @State private var animationTask: Task<Void, Never>?
    @State private var scrollToBlockId: UUID?
    @State private var currentAnimationId: UUID?
    @State private var hasStartedAnimation: Bool = false
    
    private struct AnimatedBlock: Identifiable {
        let id = UUID()
        let step: AnimationStep
        var phase: AnimationPhase = .entering
        var xOffset: CGFloat = 0
        var yOffset: CGFloat = 0
        var isGlowing: Bool = false
    }
    
    private enum AnimationPhase {
        case entering
        case placed
    }
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                // Background
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGroupedBackground).opacity(0.5))
                
                if animation.steps.isEmpty {
                    // Placeholder when no animation defined
                    VStack {
                        Image(systemName: "play.rectangle")
                            .font(.system(size: 40))
                            .foregroundStyle(.secondary)
                        Text("Animation Preview")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // Animated blocks stack with auto-scroll
                    ScrollViewReader { scrollProxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 0) {
                                // Only render top-level blocks (not case sub-blocks)
                                ForEach(visibleBlocks.filter { $0.step.caseIndex == nil }) { block in
                                    animatedBlockView(for: block, width: geo.size.width * 0.8)
                                        .id(block.id)
                                }
                            }
                            .padding(.top, 20)
                            .padding(.bottom, 20)
                            .frame(maxWidth: .infinity, alignment: .center)
                        }
                        .onChange(of: scrollToBlockId) { _, newId in
                            if let id = newId {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    // Scroll so newest block is ~40% from top (anchor: .center puts it at 50%)
                                    scrollProxy.scrollTo(id, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .onAppear {
                if !hasStartedAnimation {
                    hasStartedAnimation = true
                    startAnimation()
                }
            }
            .onChange(of: animationId) { _, _ in
                hasStartedAnimation = true
                startAnimation()
            }
            .onDisappear {
                animationTask?.cancel()
                animationTask = nil
                currentAnimationId = nil
                hasStartedAnimation = false
            }
        }
    }
    
    private let notchDepth: CGFloat = 6
    
    @ViewBuilder
    private func animatedBlockView(for block: AnimatedBlock, width: CGFloat) -> some View {
        let isFirst = visibleBlocks.first?.id == block.id
        let hasTopNotch = !isFirst
        let hasBottomTab = true
        
        if block.step.blockType == .cases {
            // Special rendering for cases block
            casesBlockView(for: block, width: width, isFirst: isFirst, hasTopNotch: hasTopNotch, hasBottomTab: hasBottomTab)
        } else {
            // Standard block rendering
            standardBlockView(for: block, width: width, hasTopNotch: hasTopNotch, hasBottomTab: hasBottomTab)
        }
    }
    
    @ViewBuilder
    private func standardBlockView(for block: AnimatedBlock, width: CGFloat, hasTopNotch: Bool, hasBottomTab: Bool) -> some View {
        let shape = ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: notchDepth
        )
        
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: block.step.blockType.icon)
                    .font(.system(size: 12, weight: .bold))
                Text(block.step.blockType.displayName.uppercased())
                    .font(.caption2.weight(.heavy))
                Spacer()
            }
            .foregroundStyle(.white.opacity(0.85))
            
            if let expr = block.step.expressionText {
                Text(expr)
                    .font(.caption.monospaced())
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.top, 4)
            }
        }
        .padding(.top, hasTopNotch ? notchDepth + 10 : 10)
        .padding(.bottom, 10)
        .padding(.horizontal, 12)
        .frame(width: width, alignment: .leading)
        .background(
            shape
                .fill(block.step.blockType.color)
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        )
        .overlay(
            shape
                .stroke(Color.yellow, lineWidth: 3)
                .opacity(block.isGlowing ? 1.0 : 0)
                .blur(radius: 4)
        )
        .padding(.bottom, hasBottomTab ? notchDepth : 0)
        .padding(.top, hasTopNotch ? -notchDepth : 0)
        .offset(x: block.xOffset, y: block.yOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.xOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.yOffset)
        .animation(.easeInOut(duration: 0.3), value: block.isGlowing)
    }
    
    @ViewBuilder
    private func casesBlockView(for block: AnimatedBlock, width: CGFloat, isFirst: Bool, hasTopNotch: Bool, hasBottomTab: Bool) -> some View {
        let casesColor = Color.adaptive(light: "C07020", dark: "C07020")
        let shape = ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: notchDepth
        )
        
        // Parse expression like "n even | n odd" into cases
        let cases = (block.step.expressionText ?? "").split(separator: "|").map { String($0).trimmingCharacters(in: .whitespaces) }
        
        // Find sub-blocks for each case from visibleBlocks
        let subBlocksForCase: (Int) -> [AnimatedBlock] = { caseIdx in
            visibleBlocks.filter { $0.step.caseIndex == caseIdx }
        }
        
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 6) {
                Image(systemName: "arrow.branch")
                    .font(.system(size: 12, weight: .bold))
                Text("WHAT IF")
                    .font(.caption2.weight(.heavy))
                Spacer()
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding(.bottom, 6)
            
            // Case sections
            ForEach(Array(cases.enumerated()), id: \.offset) { idx, caseText in
                // Case header
                HStack(spacing: 4) {
                    Text("Case \(idx + 1):")
                        .font(.caption.weight(.bold))
                    Text(caseText)
                        .font(.caption)
                    Spacer()
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                
                // Case body with spine
                HStack(alignment: .top, spacing: 0) {
                    // Left spine
                    Rectangle()
                        .fill(Color.white.opacity(0.3))
                        .frame(width: 4)
                    
                    // Sub-blocks or placeholder
                    VStack(alignment: .leading, spacing: 0) {
                        let caseSubBlocks = subBlocksForCase(idx)
                        if caseSubBlocks.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "plus.circle")
                                    .font(.system(size: 10))
                                Text("...")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                        } else {
                            ForEach(Array(caseSubBlocks.enumerated()), id: \.element.id) { index, subBlock in
                                caseSubBlockView(
                                    for: subBlock,
                                    isFirst: index == 0,
                                    isLast: index == caseSubBlocks.count - 1
                                )
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.bottom, idx < cases.count - 1 ? 8 : 0)
            }
        }
        .padding(.top, hasTopNotch ? notchDepth + 10 : 10)
        .padding(.bottom, 10)
        .padding(.horizontal, 12)
        .frame(width: width, alignment: .leading)
        .background(
            shape
                .fill(casesColor)
                .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
        )
        .overlay(
            shape
                .stroke(Color.yellow, lineWidth: 3)
                .opacity(block.isGlowing ? 1.0 : 0)
                .blur(radius: 4)
        )
        .padding(.bottom, hasBottomTab ? notchDepth : 0)
        .padding(.top, hasTopNotch ? -notchDepth : 0)
        .offset(x: block.xOffset, y: block.yOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.xOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.yOffset)
        .animation(.easeInOut(duration: 0.3), value: block.isGlowing)
    }
    
    private let subNotchDepth: CGFloat = 4
    
    @ViewBuilder
    private func caseSubBlockView(for block: AnimatedBlock, isFirst: Bool = false, isLast: Bool = false) -> some View {
        let hasTopNotch = !isFirst
        let hasBottomTab = !isLast
        let subBlockShape = ScratchBlockShape(
            hasTopNotch: hasTopNotch,
            hasBottomTab: hasBottomTab,
            notchDepth: subNotchDepth
        )
        
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: block.step.blockType.icon)
                    .font(.system(size: 10, weight: .bold))
                Text(block.step.blockType.displayName.uppercased())
                    .font(.system(size: 8, weight: .heavy))
                Spacer()
            }
            .foregroundStyle(.white.opacity(0.85))
            
            if let expr = block.step.expressionText {
                Text(expr)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.top, 2)
            }
        }
        .padding(.top, hasTopNotch ? subNotchDepth + 8 : 8)
        .padding(.bottom, 8)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            subBlockShape
                .fill(block.step.blockType.color)
                .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
        )
        .overlay(
            subBlockShape
                .stroke(Color.yellow, lineWidth: 2)
                .opacity(block.isGlowing ? 1.0 : 0)
                .blur(radius: 2)
        )
        .padding(.bottom, hasBottomTab ? subNotchDepth : 0)
        .padding(.top, hasTopNotch ? -subNotchDepth : 0)  // Tessellate with block above
        .padding(.horizontal, 6)
        .offset(x: block.xOffset, y: block.yOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.xOffset)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: block.yOffset)
        .animation(.easeInOut(duration: 0.3), value: block.isGlowing)
    }
    
    private func startAnimation() {
        // Skip if already animating this exact animation
        guard currentAnimationId != animationId else { return }
        
        // Cancel any existing animation
        animationTask?.cancel()
        animationTask = nil
        
        // Track which animation we're running
        let thisAnimationId = animationId
        currentAnimationId = thisAnimationId
        
        // Clear blocks immediately
        visibleBlocks = []
        
        animationTask = Task { @MainActor in
            // Check orientation at the START of animation
            let isLandscape = orientationObserver.orientation == .landscape
            
            for step in animation.steps {
                // Check if this animation was cancelled or superseded
                guard !Task.isCancelled, currentAnimationId == thisAnimationId else { return }
                
                if step.isStatic {
                    // Static blocks appear instantly with glow, no animation
                    let block = AnimatedBlock(step: step, xOffset: 0, yOffset: 0, isGlowing: true)
                    visibleBlocks.append(block)
                    scrollToBlockId = block.id
                } else {
                    // Wait for delay
                    if step.delay > 0 {
                        do {
                            try await Task.sleep(for: .seconds(step.delay))
                        } catch {
                            return // Task was cancelled
                        }
                    }
                    
                    guard !Task.isCancelled, currentAnimationId == thisAnimationId else { return }
                    
                    // Add block with entering animation based on orientation
                    let block: AnimatedBlock
                    if isLandscape {
                        block = AnimatedBlock(step: step, xOffset: -100, yOffset: 0)
                    } else {
                        block = AnimatedBlock(step: step, xOffset: 0, yOffset: 50)
                    }
                    visibleBlocks.append(block)
                    scrollToBlockId = block.id
                    
                    // Animate to placed position
                    do {
                        try await Task.sleep(for: .seconds(0.05))
                    } catch {
                        return
                    }
                    
                    guard !Task.isCancelled, currentAnimationId == thisAnimationId else { return }
                    
                    if let idx = visibleBlocks.firstIndex(where: { $0.id == block.id }) {
                        visibleBlocks[idx].xOffset = 0
                        visibleBlocks[idx].yOffset = 0
                        visibleBlocks[idx].phase = .placed
                    }
                    
                    // Wait for placement duration
                    do {
                        try await Task.sleep(for: .seconds(step.duration))
                    } catch {
                        return
                    }
                    
                    guard !Task.isCancelled, currentAnimationId == thisAnimationId else { return }
                    
                    // Turn on glow
                    if let idx = visibleBlocks.firstIndex(where: { $0.id == block.id }) {
                        visibleBlocks[idx].isGlowing = true
                    }
                }
            }
        }
    }
}

#Preview {
    TutorialAnimationView(
        animation: TutorialAnimation(
            steps: [
                AnimationStep(blockType: .assume, expressionText: "a", condition: .isEven, delay: 0.2),
                AnimationStep(blockType: .assume, expressionText: "b", condition: .isEven, delay: 0.5),
                AnimationStep(blockType: .algebra, expressionText: "a + b = 2j + 2k", delay: 0.5),
                AnimationStep(blockType: .therefore, expressionText: "a + b", condition: .isEven, delay: 0.5),
            ]
        ),
        animationId: UUID()
    )
    .frame(height: 300)
    .padding()
}
