import SwiftUI

/// A today task folded to one line: icon, name, length. A tap unfolds it into the full card with every action.
/// Swiping right says "done" (with the usual honest check), swiping left opens what to do when it will not happen.
struct CompactTaskRow: View {
    let task: TaskItem
    let now: Date
    /// The failure memory exists; the row shows it as a small triangle, the unfolded card says it in full.
    let hasWarning: Bool
    let onExpand: () -> Void
    let onDone: () -> Void
    let onFail: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragStart: CGFloat?
    @State private var passedThreshold = false
    /// Set while a swipe runs and shortly after, so lifting the finger never counts as a tap too.
    @State private var swiping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let threshold: CGFloat = 96

    private var detail: String {
        let length = "\(task.plannedMinutes) min"
        if let deadline = task.deadline {
            return String(localized: "do \(deadline.timeText) · \(length)", bundle: .kept, locale: .kept)
        }
        return "\(task.category.title) · \(length)"
    }

    var body: some View {
        // What a swipe uncovers sits only in the gap the row leaves behind, on that side, never above or below it.
        row
            .offset(x: offset)
            .background(alignment: offset >= 0 ? .leading : .trailing) {
                if offset != 0 {
                    HStack(spacing: 6) {
                        if offset > 0 {
                            Image(systemName: "checkmark")
                            Text("Splnil jsem")
                        } else {
                            Text("Nezvládnu")
                            Image(systemName: "xmark")
                        }
                    }
                    .scaledFont(.caption, weight: .bold)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Theme.onPrimary)
                    .scaleEffect(passedThreshold ? 1.1 : 1)
                    .padding(.horizontal, 12)
                    // As wide as the gap plus the row's rounded corner it slides under, as tall as the row.
                    .frame(width: max(0, abs(offset) + Theme.radius), alignment: offset > 0 ? .leading : .trailing)
                    .frame(maxHeight: .infinity)
                    .background(offset > 0 ? Theme.green : Theme.red)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                    .clipped()
                }
            }
        .simultaneousGesture(swipe)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Klepnutím se úkol rozbalí")
        .accessibilityAction(named: Text("Splnil jsem")) { onDone() }
        .accessibilityAction(named: Text("Nezvládnu")) { onFail() }
    }

    private var row: some View {
        Button {
            guard !swiping else { return }
            Haptics.light()
            onExpand()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: task.icon)
                    .scaledFont(.heading)
                    .foregroundStyle(task.priority == .critical ? Theme.orange : Theme.textSecondary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(task.title)
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        if task.isCommitted {
                            Image(systemName: "checkmark.seal.fill")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        if hasWarning {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.red)
                        }
                    }
                    HStack(spacing: 6) {
                        if task.activeFocusSession != nil {
                            Circle().fill(Theme.green).frame(width: 7, height: 7)
                        }
                        Text(detail)
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .scaledFont(.caption, weight: .bold)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 60)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: Theme.radius))
        }
        .buttonStyle(PillPressStyle())
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                swiping = true
                let start = dragStart ?? offset
                dragStart = start
                // A little resistance past the threshold, so it feels like pulling something over an edge.
                let raw = start + value.translation.width
                let limit = Self.threshold * 1.4
                offset = max(-limit, min(limit, raw))
                let passed = abs(offset) >= Self.threshold
                if passed != passedThreshold {
                    passedThreshold = passed
                    if passed { Haptics.medium() }
                }
            }
            .onEnded { _ in
                dragStart = nil
                let action: (() -> Void)? = offset >= Self.threshold ? onDone : (offset <= -Self.threshold ? onFail : nil)
                withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.75)) {
                    offset = 0
                    passedThreshold = false
                }
                action?()
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    swiping = false
                }
            }
    }
}
