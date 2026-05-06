import SwiftUI

struct TutorialSplashView: View {
    let pages: [TutorialPage]
    let lessonTitle: String
    let onDismiss: () -> Void
    
    @State private var currentPage: Int = 0
    @State private var dragOffset: CGFloat = 0
    @State private var navigatingForward: Bool = true
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var isTutorialFocused: Bool

    private var splashBackground: Color {
        colorScheme == .dark
            ? Color(red: 0.13, green: 0.11, blue: 0.09)
            : Color(red: 247/255, green: 240/255, blue: 228/255)
    }

    private var equationColor: Color {
        colorScheme == .dark
            ? Color(red: 0.92, green: 0.93, blue: 0.95)
            : MarkdownText.inkBlue
    }

    private var splashAccent: Color {
        WorkspaceBlockType.introduce.color
    }
    
    private var isLastPage: Bool { currentPage == pages.count - 1 }
    
    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: navigatingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: navigatingForward ? .leading : .trailing).combined(with: .opacity)
        )
    }
    
    var body: some View {
        ZStack {
            // Dimmed background (lighter in dark mode)
            Color.black.opacity(0.25)
                .ignoresSafeArea()
            
            GeometryReader { geo in
                let splashWidth = geo.size.width * 0.6
                let splashHeight = geo.size.height * 0.7
                
                // Splash card
                ZStack(alignment: .topTrailing) {
                VStack(spacing: 0) {
                    // Lesson title header (above animation)
                    VStack(spacing: 6) {
                        Text("LESSON")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .tracking(2)
                    }
                    .padding(.top, 24)
                    .padding(.bottom, 12)
                    
                    // Text content
                    VStack(spacing: 12) {
                        
                        Text(pages[safe: currentPage]?.title ?? "")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .multilineTextAlignment(.center)
                        
                        MarkdownText(
                            pages[safe: currentPage]?.body ?? "",
                            equationColor: equationColor,
                            equationFont: .system(.body, design: .rounded).italic().weight(.bold)
                        )
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(Color.primary.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .id("text-\(currentPage)")
                    .transition(pageTransition)
                    
                    Spacer()
                    
                    // Page indicators
                    HStack(spacing: 8) {
                        ForEach(0..<pages.count, id: \.self) { index in
                            Circle()
                                .fill(index == currentPage ? splashAccent : Color.secondary.opacity(0.3))
                                .frame(width: 8, height: 8)
                        }
                    }
                    .padding(.bottom, 16)
                    
                    // Navigation buttons (Back + Continue/Go)
                    HStack(spacing: 16) {
                        // Back button (hidden on page 1)
                        if currentPage > 0 {
                            Button {
                                navigatingForward = false
                                if reduceMotion {
                                    currentPage -= 1
                                } else {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        currentPage -= 1
                                    }
                                }
                            } label: {
                                Image(systemName: "arrow.left")
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(12)
                                    .background(
                                        Circle()
                                            .fill(Color.secondary.opacity(0.5))
                                    )
                            }
                            .accessibilityLabel("Go back")
                            .accessibilityHint("Page \(currentPage) of \(pages.count)")
                        }
                        
                        // Continue / Go button
                        Button {
                            if isLastPage {
                                onDismiss()
                            } else {
                                navigatingForward = true
                                if reduceMotion {
                                    currentPage += 1
                                } else {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        currentPage += 1
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(isLastPage ? "Go" : "Continue")
                                    .font(.callout.weight(.semibold))
                                if !isLastPage {
                                    Image(systemName: "arrow.right")
                                        .font(.callout.weight(.semibold))
                                }
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 32)
                            .padding(.vertical, 12)
                            .background(
                                Capsule()
                                    .fill(splashAccent)
                            )
                        }
                        .accessibilityLabel(isLastPage ? "Start proof" : "Continue to next page")
                        .accessibilityHint(isLastPage ? "Closes the tutorial and starts the proof" : "Page \(currentPage + 1) of \(pages.count)")
                    }
                    .padding(.bottom, 24)
                    
                }
                .frame(width: splashWidth, height: splashHeight)
                
                // X button in top right corner
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .background(Circle().fill(Color(.systemGray5)))
                }
                .accessibilityLabel("Close tutorial")
                .accessibilityHint("Skips the tutorial and starts the proof")
                .padding(12)
                }
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(splashBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .shadow(color: .black.opacity(0.2), radius: 30, y: 10)
                .offset(x: dragOffset)
                .gesture(swipeGesture(screenWidth: geo.size.width))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityAddTraits(.isModal)
            }
        }
        .transition(.identity)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityFocused($isTutorialFocused)
        .onAppear {
            // Focus VoiceOver on tutorial when it appears
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                isTutorialFocused = true
            }
        }
    }
    
    private func swipeGesture(screenWidth: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                // Allow swiping both directions
                if value.translation.width > 0 && currentPage > 0 {
                    // Swiping right (go back)
                    dragOffset = value.translation.width * 0.3
                } else if value.translation.width < 0 && !isLastPage {
                    // Swiping left (go forward)
                    dragOffset = value.translation.width * 0.3
                }
            }
            .onEnded { value in
                if value.translation.width > 80 && currentPage > 0 {
                    // Swipe back to previous page
                    navigatingForward = false
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        currentPage -= 1
                        dragOffset = 0
                    }
                } else if value.translation.width < -80 && !isLastPage {
                    // Swipe forward to next page
                    navigatingForward = true
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        currentPage += 1
                        dragOffset = 0
                    }
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        dragOffset = 0
                    }
                }
            }
    }
}

// Safe array subscript
private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#Preview {
    TutorialSplashView(
        pages: [
            TutorialPage(
                animation: nil,
                title: "Welcome!",
                body: "In this proof, you'll show that adding two even numbers always gives an even result."
            ),
        ],
        lessonTitle: "Sum of Even Numbers is Even",
        onDismiss: {}
    )
}

#Preview("Multi-page") {
    TutorialSplashView(
        pages: [
            TutorialPage(
                animation: nil,
                title: "Welcome!",
                body: "In this proof, you'll show that adding two even numbers always gives an even result."
            ),
            TutorialPage(
                animation: nil,
                title: "Building Your Proof",
                body: "Drag blocks from the palette to construct your proof step by step."
            ),
            TutorialPage(
                animation: nil,
                title: "Let's Begin!",
                body: "You're ready to start proving. Good luck!"
            )
        ],
        lessonTitle: "Sum of Even Numbers is Even",
        onDismiss: {}
    )
}
