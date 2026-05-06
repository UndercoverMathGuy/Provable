import SwiftUI
import UIKit

struct BlockPaletteView: View {
    var coordinateSpaceName: String
    var onDragStarted: (WorkspaceBlockType, CGPoint) -> Void
    var onDragChanged: (CGSize) -> Void
    var onDragEnded: (CGSize) -> Void
    var onBlockTapped: (WorkspaceBlockType) -> Void
    var animatingBlockType: WorkspaceBlockType? = nil
    var highlightedBlockType: WorkspaceBlockType? = nil
    var onHelpTapped: ((WorkspaceBlockType, CGRect) -> Void)? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text("BLOCKS")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .padding(.top, 16)
                .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(WorkspaceBlockType.allCases) { blockType in
                        PaletteDraggableBlock(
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
                .padding(.horizontal, 12)
                .padding(.top, 8)
            }

            Spacer()
        }
        .frame(maxHeight: .infinity)
        .background(Color.appBackground)
    }
}

private struct PaletteDraggableBlock: View {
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
                .frame(width: 20)
            Text(blockType.displayName)
                .font(.callout.weight(.medium))
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: 8)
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
                RoundedRectangle(cornerRadius: 8)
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
        .gesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .named(coordinateSpaceName))
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        let blockCenter = CGPoint(x: blockFrame.midX, y: blockFrame.midY)
                        onDragStarted(blockType, blockCenter)
                    }
                    onDragChanged(value.translation)
                }
                .onEnded { value in
                    isDragging = false
                    onDragEnded(value.translation)
                }
        )
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onTapped()
        }
    }
}
