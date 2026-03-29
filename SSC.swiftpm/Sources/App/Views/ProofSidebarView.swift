import SwiftUI
import CAS

struct ProofSidebarView: View {
    var viewModel: WorkshopViewModel
    var isPortrait: Bool = true
    
    @State private var currentPage: Int = 0
    @State private var navigatingForward: Bool = true
    @State private var hasSettled: Bool = false  // Delay animation render to avoid rerender bug
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    // Animation height: 1.5x in portrait (300pt), 1.25x in landscape (250pt)
    private var animationHeight: CGFloat { isPortrait ? 300 : 250 }
    
    private var pages: [TutorialPage] { viewModel.plan.tutorialPages }
    private var isLastPage: Bool { currentPage == pages.count - 1 }
    private var isFirstPage: Bool { currentPage == 0 }
    
    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: navigatingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: navigatingForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Undo button at top left
            if viewModel.lastDeletedItem != nil {
                HStack {
                    Button {
                        viewModel.undoLastDeletion()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.black.opacity(0.8))
                            .padding(10)
                            .background(Circle().fill(Color.white.opacity(0.85)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Undo")
                    .accessibilityHint("Restores the last deleted block")
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
            }
            
            // Goal section at top - left aligned
            goalSection
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            
            Divider()
                .background(.white.opacity(0.2))
            
            // Lesson content (replaces witnesses, established, view tutorial)
            if !pages.isEmpty {
                lessonContent
            }
            
            Spacer(minLength: 0)
        }
        .background(.ultraThinMaterial)
        .onAppear {
            // Delay animation render to let page settle (avoids rerender bug)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                hasSettled = true
            }
        }
    }
    
    // MARK: - Lesson Content
    
    private var lessonContent: some View {
        VStack(spacing: 0) {
            // Animation area - delay render to let page settle
            if hasSettled, let page = pages[safe: currentPage], let animation = page.animation {
                TutorialAnimationView(animation: animation, animationId: page.id)
                    .frame(height: animationHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .id(currentPage)
                    .transition(.opacity)
            } else if !hasSettled {
                // Placeholder while settling
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.1))
                    .frame(height: animationHeight)
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
            }
            
            // Text content
            VStack(spacing: 8) {
                Text(pages[safe: currentPage]?.title ?? "")
                    .font(.callout.weight(.bold))
                    .multilineTextAlignment(.center)
                
                Text(pages[safe: currentPage]?.body ?? "")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .id("text-\(currentPage)")
            .transition(.opacity)
            
            // Page indicators - moved up, grouped with content
            HStack(spacing: 6) {
                ForEach(0..<pages.count, id: \.self) { index in
                    Circle()
                        .fill(index == currentPage ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 25)
            
            // Navigation buttons - grouped with content
            HStack(spacing: 12) {
                // Back button (hidden on page 1)
                if currentPage > 0 {
                    Button {
                        navigatingForward = false
                        if reduceMotion {
                            currentPage -= 1
                        } else {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                currentPage -= 1
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.left")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(
                                Circle()
                                    .fill(Color.secondary.opacity(0.5))
                            )
                    }
                    .accessibilityLabel("Go back")
                    .accessibilityHint("Page \(currentPage) of \(pages.count)")
                }
                
                // Continue / Done button
                if !isLastPage {
                    Button {
                        navigatingForward = true
                        if reduceMotion {
                            currentPage += 1
                        } else {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                currentPage += 1
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("Continue")
                                .font(.callout.weight(.semibold))
                            Image(systemName: "arrow.right")
                                .font(.callout.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(
                            Capsule()
                                .fill(Color.accentColor)
                        )
                    }
                    .accessibilityLabel("Continue to next page")
                    .accessibilityHint("Page \(currentPage + 1) of \(pages.count)")
                }
            }
            .padding(.bottom, 16)
        }
        .clipped()  // Clip animations to bounds
        .contentShape(Rectangle())
        .gesture(swipeGesture)
    }
    
    private var swipeGesture: some Gesture {
        DragGesture()
            .onEnded { value in
                if value.translation.width > 60 && currentPage > 0 {
                    navigatingForward = false
                    withAnimation(.easeInOut(duration: 0.25)) {
                        currentPage -= 1
                    }
                } else if value.translation.width < -60 && !isLastPage {
                    navigatingForward = true
                    withAnimation(.easeInOut(duration: 0.25)) {
                        currentPage += 1
                    }
                }
            }
    }

    // MARK: - Goal

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("GOAL", systemImage: "target")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            Text("Prove:")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(goalText)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Goal: Prove \(goalText)")
    }

    private var goalText: String {
        let exprs = viewModel.plan.goalExpressions.map { formatExprString($0) }.joined(separator: ", ")
        return viewModel.plan.goalCondition.displayName(for: exprs)
    }
    
    private func formatExprString(_ s: String) -> String {
        guard let expr = try? Expr.parse(s) else { return s }
        return expr.description
    }
}

// Safe array subscript
private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
