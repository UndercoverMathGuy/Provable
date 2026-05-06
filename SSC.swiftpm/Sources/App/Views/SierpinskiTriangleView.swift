import SwiftUI
import UIKit

/// Renders a Sierpiński triangle that grows with proof completion.
/// - Tier 1: Each proof adds a k=0 triangle → 3 proofs = k=1
/// - Tier 2: Each proof adds a k=1 triangle → 3 proofs = k=2
/// - Tier 3: Each proof adds a k=2 triangle → 3 proofs = k=3
struct SierpinskiTriangleView: View {
    let completedTier1: Int  // 0-3 proofs completed in tier 1
    let completedTier2: Int  // 0-3 proofs completed in tier 2
    let completedTier3: Int  // 0-3 proofs completed in tier 3
    
    // Binding to pending animation from AppState (set when lesson completes, consumed on appear)
    @Binding var pendingAnimation: (tier: Int, index: Int)?
    
    // Callback when animation completes (used to trigger tier page scroll after animation)
    var onAnimationComplete: (() -> Void)? = nil
    
    // Animation state for tier transitions
    @State private var tierTransitionProgress: CGFloat = 1.0
    @State private var isTierTransitioning: Bool = false  // Hide tier 2 drawing until animation starts
    
    // Rotation animation for individual triangles being added
    @State private var triangleRotationProgress: CGFloat = 1.0
    @State private var animatingTriangleIndex: Int = -1  // Which triangle (0, 1, 2) is animating
    @State private var animatingTier: Int = -1  // Which tier is animating
    @State private var pendingRotationTriangle: (tier: Int, index: Int)? = nil  // Hide triangle until animation starts
    @State private var idleBreathing: Bool = false  // Subtle drift so the triangle feels alive at rest
    
    // Computed property to determine if any animation is running or pending
    private var isAnimating: Bool {
        tierTransitionProgress < 1.0 || triangleRotationProgress < 1.0 || isTierTransitioning || pendingRotationTriangle != nil
    }
    
    // Gradient colors for a slick look
    private let gradientColors: [Color] = [
        Color(red: 0.4, green: 0.6, blue: 1.0),  // Light blue
        Color(red: 0.2, green: 0.4, blue: 0.9),  // Medium blue
        Color(red: 0.1, green: 0.2, blue: 0.7)   // Deep blue
    ]
    
    var body: some View {
        // Use TimelineView to drive Canvas animations (Canvas doesn't respond to @State changes)
        TimelineView(.animation(minimumInterval: 1/60, paused: !isAnimating)) { timeline in
            GeometryReader { geo in
                // In portrait (height > width), use larger size and shift inward
                let isPortrait = geo.size.height > geo.size.width
                let sizeMultiplier: CGFloat = isPortrait ? 0.75 : 0.55
                let size = min(geo.size.width, geo.size.height) * sizeMultiplier
                
                // Calculate dynamic right padding based on rotation collision detection
                // During rotation, a triangle pivots around a corner and sweeps an arc
                // The side length of the triangle determines the max sweep radius
                
                // For the bottom-right triangle rotation (index 1):
                // - Pivot is at bottomRight of top triangle (which is at center.x + size/4)
                // - The rotating triangle's vertices sweep arcs of radius = sideLength
                // - Max rightward extent is pivot.x + sideLength (when vertex is directly right of pivot)
                // 
                // Base center position (before padding adjustment)
                let baseCenterX = geo.size.width / 2 + (isPortrait ? geo.size.width * 0.05 : 0)
                
                // Pivot point for bottom-right rotation is at: center.x + size/4 (midpoint of right half)
                // Actually for sub-triangles, pivot is at positions[0].bottomRight = center.x + size/4
                // The rotating vertex sweeps radius = sideLength/2 (half the main triangle's side)
                // For tier 1: sub-triangle side = size/2, so sweep radius = size/2
                // Max right extent = pivotX + sweepRadius = (baseCenterX + size/4) + size/2 = baseCenterX + 3*size/4
                let maxRightExtent = baseCenterX + size * 0.75
                let screenRight = geo.size.width
                let minPadding: CGFloat = 15  // Minimum padding from edge
                
                // Calculate required padding to keep rotation within bounds
                let requiredPadding = max(0, maxRightExtent - screenRight + minPadding)
                let rightPadding = requiredPadding
                
                let xOffset: CGFloat = (isPortrait ? geo.size.width * 0.05 : 0) - rightPadding
                // In portrait, shift up to visually center on full screen (not just safe area)
                // The safe area excludes tab bar (~49pt) and nav bar (~44pt), so shift up to compensate
                let yOffset: CGFloat = isPortrait ? -geo.size.height * 0.12 : 0
                let center = CGPoint(x: geo.size.width / 2 + xOffset, y: geo.size.height / 2 + yOffset)
                
                Canvas { context, _ in
                    let height = size * sqrt(3) / 2
                    let yOffset = (geo.size.height - height) / 2
                    
                    let top = CGPoint(x: center.x, y: yOffset)
                    let bottomLeft = CGPoint(x: center.x - size / 2, y: yOffset + height)
                    let bottomRight = CGPoint(x: center.x + size / 2, y: yOffset + height)
                    
                    // Always draw outer triangle outline (shows the target shape)
                    var outlinePath = Path()
                    outlinePath.move(to: top)
                    outlinePath.addLine(to: bottomRight)
                    outlinePath.addLine(to: bottomLeft)
                    outlinePath.closeSubpath()
                    
                    // Draw outline - thicker and more prominent
                    let totalComplete = completedTier1 + completedTier2 + completedTier3
                    let outlineOpacity = totalComplete == 9 ? 0.5 : 0.3
                    context.stroke(outlinePath, with: .color(Color.accentColor.opacity(outlineOpacity)), lineWidth: 3)
                    
                    // Draw middle triangle outline (the inverted center triangle)
                    let midLeft = self.midpoint(top, bottomLeft)
                    let midRight = self.midpoint(top, bottomRight)
                    let midBottom = self.midpoint(bottomLeft, bottomRight)
                    
                    var middlePath = Path()
                    middlePath.move(to: midLeft)
                    middlePath.addLine(to: midRight)
                    middlePath.addLine(to: midBottom)
                    middlePath.closeSubpath()
                    context.stroke(middlePath, with: .color(Color.accentColor.opacity(outlineOpacity * 0.7)), lineWidth: 2)
                    
                    // Draw the filled triangles with transition animation
                    drawSierpinskiProgress(
                        context: context,
                        top: top,
                        bottomLeft: bottomLeft,
                        bottomRight: bottomRight,
                        tier1Count: completedTier1,
                        tier2Count: completedTier2,
                        tier3Count: completedTier3,
                        transitionProgress: tierTransitionProgress,
                        rotationProgress: triangleRotationProgress,
                        rotatingIndex: animatingTriangleIndex
                    )
                }
                .shadow(color: Color.accentColor.opacity(0.3), radius: 20, x: 0, y: 5)
            }
        }
        .scaleEffect(idleBreathing ? 1.012 : 0.992)
        .offset(y: idleBreathing ? -3 : 3)
        .onAppear {
            checkPendingAnimation()
            withAnimation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true)) {
                idleBreathing = true
            }
        }
        .task(id: pendingAnimation?.index) {
            checkPendingAnimation()
        }
    }
    
    private func checkPendingAnimation() {
        guard let pending = pendingAnimation else {
            return
        }
        // Clear immediately to prevent double-triggering
        let tier = pending.tier
        let index = pending.index
        pendingAnimation = nil
        
        // IMMEDIATELY set pending state to hide the new triangle until animation starts
        if tier == 2 && index == 0 && completedTier1 >= 3 {
            // Tier transition - hide tier 2 drawing
            isTierTransitioning = true
        } else if tier == 3 && index == 0 && completedTier2 >= 3 {
            // Tier transition - hide tier 3 drawing  
            isTierTransitioning = true
        } else if index > 0 {
            // Rotation - hide the specific triangle
            pendingRotationTriangle = (tier: tier, index: index)
        }
        
        // Delay before starting animation (user sees previous state)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            processPendingAnimationOnAppear(tier: tier, index: index)
        }
    }
    
    private func processPendingAnimationOnAppear(tier: Int, index: Int) {
        // Check for tier transition FIRST (when completing first proof of new tier after previous tier complete)
        // Tier 2 starts: tier 1 is complete (3) and this is the first tier 2 proof (index 0)
        if tier == 2 && index == 0 && completedTier1 >= 3 {
            isTierTransitioning = false
            triggerTierTransition()
            return  // Don't also do rotation for first triangle
        }
        
        // Tier 3 starts: tier 2 is complete (3) and this is the first tier 3 proof (index 0)
        if tier == 3 && index == 0 && completedTier2 >= 3 {
            isTierTransitioning = false
            triggerTierTransition()
            return
        }
        
        // index is 0-based (0 = first triangle, 1 = second, 2 = third)
        // Only animate triangles 1 and 2 (second and third) with rotation
        if index > 0 {
            pendingRotationTriangle = nil
            triggerTriangleRotation(tier: tier, index: index)
        }
    }
    
    private func triggerTierTransition() {
        tierTransitionProgress = 0
        
        // Use Timer for smoother animation (runs on main run loop)
        let duration: Double = 1.2
        let startTime = Date()
        
        Timer.scheduledTimer(withTimeInterval: 1.0/60.0, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(startTime)
            let t = min(elapsed / duration, 1.0)
            
            // Ease in-out curve
            let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
            
            DispatchQueue.main.async {
                self.tierTransitionProgress = CGFloat(eased)
                if t >= 1.0 {
                    self.tierTransitionProgress = 1.0
                    // Haptic feedback for tier transition completion
                    let generator = UIImpactFeedbackGenerator(style: .heavy)
                    generator.impactOccurred()
                    self.onAnimationComplete?()
                }
            }
            
            if t >= 1.0 {
                timer.invalidate()
            }
        }
    }
    
    private func triggerTriangleRotation(tier: Int, index: Int) {
        animatingTier = tier
        animatingTriangleIndex = index
        triangleRotationProgress = 0
        
        // Use Timer for smoother animation (runs on main run loop)
        let duration: Double = 0.8
        let startTime = Date()
        
        Timer.scheduledTimer(withTimeInterval: 1.0/60.0, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(startTime)
            let t = min(elapsed / duration, 1.0)
            
            // Ease in-out curve
            let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
            
            DispatchQueue.main.async {
                self.triangleRotationProgress = CGFloat(eased)
                if t >= 1.0 {
                    self.triangleRotationProgress = 1.0
                    self.animatingTriangleIndex = -1
                    self.animatingTier = -1
                    // Haptic feedback for rotation completion
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    self.onAnimationComplete?()
                }
            }
            
            if t >= 1.0 {
                timer.invalidate()
            }
        }
    }
    
    /// Draw the Sierpiński triangle based on progress
    /// The fractal grows progressively:
    /// - Tier 1 complete (3 proofs) = k=1 Sierpiński (3 solid triangles)
    /// - Tier 2 complete (3 proofs) = k=2 Sierpiński (9 solid triangles)  
    /// - Tier 3 complete (3 proofs) = k=3 Sierpiński (27 solid triangles)
    private func drawSierpinskiProgress(
        context: GraphicsContext,
        top: CGPoint,
        bottomLeft: CGPoint,
        bottomRight: CGPoint,
        tier1Count: Int,
        tier2Count: Int,
        tier3Count: Int,
        transitionProgress: CGFloat,
        rotationProgress: CGFloat,
        rotatingIndex: Int
    ) {
        // Create vertical gradient for continuous color across all triangles
        let gradient = Gradient(colors: [
            Color.accentColor.opacity(0.85),  // Slightly lighter at top
            Color.accentColor,                 // Full color in middle
            Color(red: 0.1, green: 0.3, blue: 0.8)  // Deeper blue at bottom
        ])
        let gradientBounds = CGRect(
            x: bottomLeft.x,
            y: top.y,
            width: bottomRight.x - bottomLeft.x,
            height: bottomLeft.y - top.y
        )
        
        // Calculate the effective depth based on tier completion
        // Each tier adds one level of recursion when complete
        let tier1Complete = tier1Count >= 3
        let tier2Complete = tier2Count >= 3
        
        // Check if we're animating a specific tier - force that tier's drawing path
        let animatingTier2 = animatingTier == 2 && triangleRotationProgress < 1.0
        let animatingTier1 = animatingTier == 1 && triangleRotationProgress < 1.0
        
        if tier3Count > 0 && tier2Complete && tier1Complete && !isTierTransitioning && !animatingTier2 {
            // Tier 3: Draw k=3 progressively (each proof adds a k=2 sub-triangle)
            let positions = getSubTrianglePositions(top: top, bottomLeft: bottomLeft, bottomRight: bottomRight)
            
            // Check for pending rotation in tier 3
            let pendingIndex = (pendingRotationTriangle?.tier == 3) ? pendingRotationTriangle?.index : nil
            let animatingTier3 = animatingTier == 3 && triangleRotationProgress < 1.0
            
            for i in 0..<min(tier3Count, 3) {
                // Skip if pending rotation
                if let pending = pendingIndex, i == pending {
                    continue
                }
                
                let pos = positions[i]
                
                if animatingTier3 && i == rotatingIndex && rotationProgress < 1.0 {
                    // Rotation animation for tier 3 triangles
                    let rotatedPos = rotateTriangleIntoPlace(
                        targetPos: pos,
                        positions: positions,
                        index: i,
                        progress: rotationProgress
                    )
                    drawK2Triangle(context: context, top: rotatedPos.top, bottomLeft: rotatedPos.bottomLeft, bottomRight: rotatedPos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                } else if i == 0 && transitionProgress < 1.0 {
                    // Shrink animation for first tier 3 triangle
                    let animatedTop = interpolatePoint(from: top, to: pos.top, progress: transitionProgress)
                    let animatedBL = interpolatePoint(from: bottomLeft, to: pos.bottomLeft, progress: transitionProgress)
                    let animatedBR = interpolatePoint(from: bottomRight, to: pos.bottomRight, progress: transitionProgress)
                    drawK2Triangle(context: context, top: animatedTop, bottomLeft: animatedBL, bottomRight: animatedBR, gradient: gradient, gradientBounds: gradientBounds)
                } else {
                    drawK2Triangle(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                }
            }
        } else if isTierTransitioning && tier2Complete && tier1Complete {
            // Tier 3 transition pending - draw tier 2 at full size (waiting for shrink animation)
            drawK2Triangle(context: context, top: top, bottomLeft: bottomLeft, bottomRight: bottomRight, gradient: gradient, gradientBounds: gradientBounds)
        } else if (tier2Count > 0 && tier1Complete && !isTierTransitioning) || animatingTier2 {
            // Tier 2: Draw k=2 progressively (each proof adds a k=1 sub-triangle)
            let positions = getSubTrianglePositions(top: top, bottomLeft: bottomLeft, bottomRight: bottomRight)
            
            // Check for pending rotation in tier 2
            let pendingIndex = (pendingRotationTriangle?.tier == 2) ? pendingRotationTriangle?.index : nil
            
            for i in 0..<min(tier2Count, 3) {
                // Skip this triangle if it's pending rotation (waiting for animation to start)
                if let pending = pendingIndex, i == pending {
                    continue
                }
                
                let targetPos = positions[i]
                
                if i == 0 && transitionProgress < 1.0 {
                    // Animate first triangle from full size (center) to top-left position
                    let animatedTop = interpolatePoint(from: top, to: targetPos.top, progress: transitionProgress)
                    let animatedBL = interpolatePoint(from: bottomLeft, to: targetPos.bottomLeft, progress: transitionProgress)
                    let animatedBR = interpolatePoint(from: bottomRight, to: targetPos.bottomRight, progress: transitionProgress)
                    drawK1Triangle(context: context, top: animatedTop, bottomLeft: animatedBL, bottomRight: animatedBR, gradient: gradient, gradientBounds: gradientBounds)
                } else if animatingTier == 2 && i == rotatingIndex && rotationProgress < 1.0 {
                    // Rotation animation for tier 2 triangles
                    let rotatedPos = rotateTriangleIntoPlace(
                        targetPos: targetPos,
                        positions: positions,
                        index: i,
                        progress: rotationProgress
                    )
                    drawK1Triangle(context: context, top: rotatedPos.top, bottomLeft: rotatedPos.bottomLeft, bottomRight: rotatedPos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                } else {
                    drawK1Triangle(context: context, top: targetPos.top, bottomLeft: targetPos.bottomLeft, bottomRight: targetPos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                }
            }
        } else if isTierTransitioning && tier1Complete && !tier2Complete {
            // Tier 2 transition pending - draw tier 1 at full size (waiting for shrink animation)
            drawK1Triangle(context: context, top: top, bottomLeft: bottomLeft, bottomRight: bottomRight, gradient: gradient, gradientBounds: gradientBounds)
        } else if tier1Count > 0 || animatingTier1 {
            // Tier 1: Draw k=1 progressively (each proof adds a solid triangle)
            let positions = getSubTrianglePositions(top: top, bottomLeft: bottomLeft, bottomRight: bottomRight)
            
            // Determine how many triangles to draw (exclude pending rotation triangle)
            let pendingIndex = (pendingRotationTriangle?.tier == 1) ? pendingRotationTriangle?.index : nil
            
            for i in 0..<min(tier1Count, 3) {
                // Skip this triangle if it's pending rotation (waiting for animation to start)
                if let pending = pendingIndex, i == pending {
                    continue
                }
                
                let pos = positions[i]
                
                // Apply rotation animation for triangles 1 (bottom-right) and 2 (bottom-left)
                // rotatingIndex is 1 or 2 (the triangle being added), rotationProgress goes 0->1
                let shouldAnimate = i == rotatingIndex && rotationProgress < 1.0
                if shouldAnimate {
                    let rotatedPos = rotateTriangleIntoPlace(
                        targetPos: pos,
                        positions: positions,
                        index: i,
                        progress: rotationProgress
                    )
                    drawSolidTriangle(context: context, top: rotatedPos.top, bottomLeft: rotatedPos.bottomLeft, bottomRight: rotatedPos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                } else {
                    drawSolidTriangle(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
                }
            }
        }
    }
    
    /// Rotate a triangle into its final position
    /// - index 1 (bottom-right): rotates clockwise around the bottom-right corner of the top triangle
    /// - index 2 (bottom-left): rotates clockwise around the bottom-left corner of the bottom-right triangle
    private func rotateTriangleIntoPlace(
        targetPos: (top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint),
        positions: [(top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint)],
        index: Int,
        progress: CGFloat
    ) -> (top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint) {
        // Rotation angle: starts at -120° (overlapping with previous triangle) and rotates to 0°
        let startAngle: CGFloat = -.pi * 2 / 3  // -120 degrees (clockwise from final position)
        let currentAngle = startAngle * (1 - progress)  // Interpolate to 0
        
        let pivot: CGPoint
        if index == 1 {
            // Bottom-right triangle: pivot around bottom-right corner of top triangle (which is midRight)
            pivot = positions[0].bottomRight
        } else {
            // Bottom-left triangle: pivot around bottom-left corner of bottom-right triangle (which is midBottom)
            pivot = positions[1].bottomLeft
        }
        
        // Rotate all three vertices around the pivot
        let rotatedTop = rotatePoint(targetPos.top, around: pivot, by: currentAngle)
        let rotatedBL = rotatePoint(targetPos.bottomLeft, around: pivot, by: currentAngle)
        let rotatedBR = rotatePoint(targetPos.bottomRight, around: pivot, by: currentAngle)
        
        return (top: rotatedTop, bottomLeft: rotatedBL, bottomRight: rotatedBR)
    }
    
    /// Rotate a point around a pivot by an angle (in radians)
    private func rotatePoint(_ point: CGPoint, around pivot: CGPoint, by angle: CGFloat) -> CGPoint {
        let dx = point.x - pivot.x
        let dy = point.y - pivot.y
        let cosA = cos(angle)
        let sinA = sin(angle)
        return CGPoint(
            x: pivot.x + dx * cosA - dy * sinA,
            y: pivot.y + dx * sinA + dy * cosA
        )
    }
    
    /// Interpolate between two points based on progress (0 = from, 1 = to)
    private func interpolatePoint(from: CGPoint, to: CGPoint, progress: CGFloat) -> CGPoint {
        CGPoint(
            x: from.x + (to.x - from.x) * progress,
            y: from.y + (to.y - from.y) * progress
        )
    }
    
    /// Get the 3 sub-triangle positions within a triangle (clockwise: top, bottom-right, bottom-left)
    private func getSubTrianglePositions(top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint) -> [(top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint)] {
        let midLeft = midpoint(top, bottomLeft)
        let midRight = midpoint(top, bottomRight)
        let midBottom = midpoint(bottomLeft, bottomRight)
        
        return [
            // Top sub-triangle
            (top: top, bottomLeft: midLeft, bottomRight: midRight),
            // Bottom-right sub-triangle (clockwise)
            (top: midRight, bottomLeft: midBottom, bottomRight: bottomRight),
            // Bottom-left sub-triangle
            (top: midLeft, bottomLeft: bottomLeft, bottomRight: midBottom)
        ]
    }
    
    /// Draw a solid k=0 triangle with layered glowing outline and gradient fill
    private func drawSolidTriangle(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        var path = Path()
        path.move(to: top)
        path.addLine(to: bottomRight)
        path.addLine(to: bottomLeft)
        path.closeSubpath()
        
        // Layer 3: Outer glow (widest, most blurred) - more prominent
        var outerGlowContext = context
        outerGlowContext.addFilter(.blur(radius: 8))
        outerGlowContext.stroke(path, with: .color(Color.accentColor.opacity(0.25)), lineWidth: 12)
        
        // Layer 2: Middle glow - more prominent
        var middleGlowContext = context
        middleGlowContext.addFilter(.blur(radius: 4))
        middleGlowContext.stroke(path, with: .color(Color.accentColor.opacity(0.4)), lineWidth: 6)
        
        // Fill the triangle with vertical gradient
        context.fill(path, with: .linearGradient(
            gradient,
            startPoint: CGPoint(x: gradientBounds.midX, y: gradientBounds.minY),
            endPoint: CGPoint(x: gradientBounds.midX, y: gradientBounds.maxY)
        ))
        
        // Layer 1: Sharp outline (brightest, no blur)
        context.stroke(path, with: .color(Color.white.opacity(0.5)), lineWidth: 1.5)
    }
    
    /// Draw a k=1 Sierpiński (3 solid triangles)
    private func drawK1Triangle(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        let positions = getSubTrianglePositions(top: top, bottomLeft: bottomLeft, bottomRight: bottomRight)
        for pos in positions {
            drawSolidTriangle(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
        }
    }
    
    /// Draw a k=2 Sierpiński (3 k=1 triangles = 9 solid triangles)
    private func drawK2Triangle(context: GraphicsContext, top: CGPoint, bottomLeft: CGPoint, bottomRight: CGPoint, gradient: Gradient, gradientBounds: CGRect) {
        let positions = getSubTrianglePositions(top: top, bottomLeft: bottomLeft, bottomRight: bottomRight)
        for pos in positions {
            drawK1Triangle(context: context, top: pos.top, bottomLeft: pos.bottomLeft, bottomRight: pos.bottomRight, gradient: gradient, gradientBounds: gradientBounds)
        }
    }
    
    /// Calculate midpoint between two points
    private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }
}

#Preview {
    @Previewable @State var pendingAnimation: (tier: Int, index: Int)? = nil
    VStack(spacing: 20) {
        Text("Tier 1: 2/3")
        SierpinskiTriangleView(completedTier1: 2, completedTier2: 0, completedTier3: 0, pendingAnimation: $pendingAnimation)
            .frame(width: 200, height: 200)
        
        Text("Tier 2: 3/3 (k=2)")
        SierpinskiTriangleView(completedTier1: 3, completedTier2: 3, completedTier3: 0, pendingAnimation: $pendingAnimation)
            .frame(width: 200, height: 200)
        
        Text("All Complete (k=3)")
        SierpinskiTriangleView(completedTier1: 3, completedTier2: 3, completedTier3: 3, pendingAnimation: $pendingAnimation)
            .frame(width: 200, height: 200)
    }
    .padding()
}
