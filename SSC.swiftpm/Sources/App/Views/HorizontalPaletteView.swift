import SwiftUI
import UIKit

struct HorizontalPaletteView: View {
    var coordinateSpaceName: String
    var onDragStarted: (WorkspaceBlockType, CGPoint) -> Void
    var onDragChanged: (CGSize) -> Void
    var onDragEnded: (CGSize) -> Void
    var onBlockTapped: (WorkspaceBlockType) -> Void
    var animatingBlockType: WorkspaceBlockType? = nil
    var highlightedBlockType: WorkspaceBlockType? = nil
    var onDeleteBlock: (() -> Void)? = nil
    var isBlockBeingDraggedDown: Bool = false
    var onHelpTapped: ((WorkspaceBlockType, CGRect) -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            Divider()

            ZStack {
                // Delete zone indicator when dragging down
                if isBlockBeingDraggedDown {
                    HStack {
                        Spacer()
                        VStack(spacing: 6) {
                            Image(systemName: "trash.fill")
                                .font(.title)
                            Text("Drop to Delete")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(.red)
                        Spacer()
                    }
                    .transition(.opacity)
                }

                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 14) {
                        ForEach(WorkspaceBlockType.allCases) { blockType in
                            HorizontalPaletteDraggableBlock(
                                blockType: blockType,
                                coordinateSpaceName: coordinateSpaceName,
                                isHighlighted: highlightedBlockType == blockType,
                                onDragStarted: onDragStarted,
                                onDragChanged: onDragChanged,
                                onDragEnded: onDragEnded,
                                onTapped: { onBlockTapped(blockType) },
                                onHelpTapped: { type, frame in
                                    onHelpTapped?(type, frame)
                                }
                            )
                            .opacity(animatingBlockType == blockType ? 0.3 : 1.0)
                            .scaleEffect(animatingBlockType == blockType ? 0.92 : 1.0)
                            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: animatingBlockType == blockType)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
                .opacity(isBlockBeingDraggedDown ? 0.3 : 1.0)
            }
        }
        .frame(height: 120)
        .background(Color.appBackground)
    }
}

private struct HorizontalPaletteDraggableBlock: View {
    let blockType: WorkspaceBlockType
    let coordinateSpaceName: String
    let isHighlighted: Bool
    let onDragStarted: (WorkspaceBlockType, CGPoint) -> Void
    let onDragChanged: (CGSize) -> Void
    let onDragEnded: (CGSize) -> Void
    let onTapped: () -> Void
    let onHelpTapped: (WorkspaceBlockType, CGRect) -> Void

    @State private var isDragging = false
    @State private var blockFrame: CGRect = .zero
    @State private var pulseGlow = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: blockType.icon)
                .font(.system(size: 14, weight: .semibold))
            Text(blockType.displayName)
                .font(.callout.weight(.medium))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: 10)
                    .fill(blockType.color)
                    .onAppear {
                        blockFrame = geo.frame(in: .named(coordinateSpaceName))
                    }
                    .onChange(of: geo.frame(in: .named(coordinateSpaceName))) { _, newFrame in
                        blockFrame = newFrame
                    }
            }
        )
        .overlay {
            if isHighlighted {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.yellow.opacity(pulseGlow ? 0.8 : 0.3), lineWidth: 2)
                    .shadow(color: .yellow.opacity(pulseGlow ? 0.7 : 0.2), radius: pulseGlow ? 14 : 5)
                    .shadow(color: .yellow.opacity(pulseGlow ? 0.4 : 0.1), radius: pulseGlow ? 22 : 9)
            }
        }
        .overlay(alignment: .topTrailing) {
            BlockHelpButton(blockType: blockType, onTap: onHelpTapped)
                .offset(x: 8, y: -8)
        }
        .onAppear {
            if isHighlighted {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    pulseGlow = true
                }
            }
        }
        .onChange(of: isHighlighted) { _, highlighted in
            if highlighted {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    pulseGlow = true
                }
            } else {
                pulseGlow = false
            }
        }
        .opacity(isDragging ? 0.4 : 1.0)
        .scaleEffect(isDragging ? 0.95 : 1.0)
        .animation(.spring(response: 0.2), value: isDragging)
        .contentShape(Rectangle())
        .overlay(
            VerticalPanGestureView(
                onBegan: { location in
                    isDragging = true
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    let blockCenter = CGPoint(x: blockFrame.midX, y: blockFrame.midY)
                    onDragStarted(blockType, blockCenter)
                },
                onChanged: { translation in
                    onDragChanged(translation)
                },
                onEnded: { translation in
                    onDragEnded(translation)
                    isDragging = false
                },
                onTapped: {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onTapped()
                }
            )
        )
    }
}

// MARK: - UIKit Vertical Pan Gesture (allows horizontal ScrollView)
private struct VerticalPanGestureView: UIViewRepresentable {
    let onBegan: (CGPoint) -> Void
    let onChanged: (CGSize) -> Void
    let onEnded: (CGSize) -> Void
    let onTapped: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = true

        let panGesture = VerticalPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        panGesture.delegate = context.coordinator
        view.addGestureRecognizer(panGesture)

        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        view.addGestureRecognizer(tapGesture)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onBegan: onBegan, onChanged: onChanged, onEnded: onEnded, onTapped: onTapped)
    }

    class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let onBegan: (CGPoint) -> Void
        let onChanged: (CGSize) -> Void
        let onEnded: (CGSize) -> Void
        let onTapped: () -> Void

        init(onBegan: @escaping (CGPoint) -> Void,
             onChanged: @escaping (CGSize) -> Void,
             onEnded: @escaping (CGSize) -> Void,
             onTapped: @escaping () -> Void) {
            self.onBegan = onBegan
            self.onChanged = onChanged
            self.onEnded = onEnded
            self.onTapped = onTapped
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)

            switch gesture.state {
            case .began:
                onBegan(gesture.location(in: gesture.view))
            case .changed:
                onChanged(CGSize(width: translation.x, height: translation.y))
            case .ended, .cancelled:
                onEnded(CGSize(width: translation.x, height: translation.y))
            default:
                break
            }
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            if gesture.state == .ended {
                onTapped()
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.y) > abs(velocity.x)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return false
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return false
        }
    }
}

private class VerticalPanGestureRecognizer: UIPanGestureRecognizer {
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)

        if state == .began || state == .possible {
            let velocity = self.velocity(in: view)
            if abs(velocity.x) > abs(velocity.y) {
                state = .failed
            }
        }
    }
}
