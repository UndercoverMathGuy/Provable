import SwiftUI

struct LessonRow: View {
    let lesson: ProofLesson

    var body: some View {
        Group {
            if lesson.status == .locked {
                rowContent
                    .opacity(0.5)
            } else {
                NavigationLink(value: lesson.id) {
                    rowContent
                }
            }
        }
    }

    private var rowContent: some View {
        HStack {
            Text("\(lesson.id)")
                .font(.caption)
                .fontWeight(.semibold)
                .frame(width: 28, height: 28)
                .glassEffect(in: .circle)

            Text(lesson.title)
                .font(.body.weight(.medium))

            Spacer()

            switch lesson.status {
            case .locked:
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
            case .available:
                EmptyView()
            case .completed:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLessonLabel)
        .accessibilityHint(lesson.status == .locked ? "This lesson is locked" : "Double tap to start this proof")
    }
    
    private var accessibilityLessonLabel: String {
        var label = "Lesson \(lesson.id): \(lesson.title)"
        switch lesson.status {
        case .locked:
            label += ", locked"
        case .completed:
            label += ", completed"
        case .available:
            label += ", available"
        }
        return label
    }
}
