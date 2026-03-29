import SwiftUI

/// Small "?" circle placed exactly on the top-right corner of a palette block.
struct BlockHelpButton: View {
    let blockType: WorkspaceBlockType
    let onTap: (WorkspaceBlockType, CGRect) -> Void

    var body: some View {
        GeometryReader { geo in
            Button {
                let frame = geo.frame(in: .global)
                onTap(blockType, frame)
            } label: {
                Image(systemName: "questionmark")
                    .font(.system(size: 7, weight: .heavy))
                    .foregroundStyle(Color(.label))
                    .frame(width: 16, height: 16)
                    .background(Color(.systemBackground))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color(.label).opacity(0.4), lineWidth: 0.5))
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
        }
        .frame(width: 32, height: 32)
    }
}

/// Floating popup shown above all other content.
/// Bottom-left corner is pinned to bubble center.
struct BlockHelpPopup: View {
    let blockType: WorkspaceBlockType
    let anchorFrame: CGRect
    let onDismiss: () -> Void

    private let popupWidth: CGFloat = 200
    private let popupHeight: CGFloat = 80

    var body: some View {
        GeometryReader { geo in
            let globalOrigin = geo.frame(in: .global).origin
            let anchorX = anchorFrame.midX - globalOrigin.x
            let anchorY = anchorFrame.midY - globalOrigin.y

            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { onDismiss() }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(blockType.displayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Button { onDismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                Text(blockType.helpText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(width: popupWidth, alignment: .leading)
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(.label).opacity(0.3), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
            .position(
                x: anchorX + popupWidth / 2,
                y: anchorY - popupHeight / 2
            )
        }
    }
}

extension WorkspaceBlockType {
    var helpText: String {
        switch self {
        case .assume:
            return "State a hypothesis — the starting point of your proof."
        case .introduce:
            return "Name a new variable using a definition (e.g. let k = n/2)."
        case .algebra:
            return "Show that two expressions are equal through algebraic manipulation."
        case .therefore:
            return "Derive a new fact from your previous steps."
        case .use:
            return "Apply a previously proven theorem."
        case .cases:
            return "Considers two possibilities separately (e.g. even or odd) and proves each one."
        case .contradiction:
            return "Find two statements that contradict each other to close a proof by contradiction."
        }
    }
}
