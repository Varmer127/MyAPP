import SwiftUI

/// A task from an earlier day that was never closed, as one quiet line with two round answers:
/// ✗ "didn't do it" and ✓ "did it, later". Swiping works too, right for done and left for not done.
/// A tap opens the task's detail.
struct UnresolvedRow: View {
    let task: TaskItem
    /// "3 of 5 missed" when the task keeps failing; nil otherwise.
    let pattern: String?
    /// Shown when rows of several days sit together.
    var showsDay = false
    let onOpen: () -> Void
    let onDone: () -> Void
    let onFail: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragStart: CGFloat?
    @State private var passedThreshold = false
    @State private var swiping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let threshold: CGFloat = 96

    private var detail: String {
        var parts: [String] = []
        if showsDay { parts.append(task.scheduledDate.weekdayShortText.capitalizedFirst) }
        parts.append("\(task.plannedMinutes) min")
        if let pattern { parts.append(pattern) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        row
            .offset(x: offset)
            .background(alignment: offset >= 0 ? .leading : .trailing) {
                if offset != 0 {
                    HStack(spacing: 6) {
                        if offset > 0 {
                            Image(systemName: "checkmark")
                            Text("Splnil jsem")
                        } else {
                            Text("Nesplnil jsem")
                            Image(systemName: "xmark")
                        }
                    }
                    .scaledFont(.caption, weight: .bold)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Theme.onPrimary)
                    .scaleEffect(passedThreshold ? 1.1 : 1)
                    .padding(.horizontal, 12)
                    .frame(width: max(0, abs(offset) + Theme.radius), alignment: offset > 0 ? .leading : .trailing)
                    .frame(maxHeight: .infinity)
                    .background(offset > 0 ? Theme.green : Theme.red)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                    .clipped()
                }
            }
            .simultaneousGesture(swipe)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Klepnutím otevřeš detail úkolu")
            .accessibilityAction(named: Text("Splnil jsem později")) { onDone() }
            .accessibilityAction(named: Text("Nesplnil jsem")) { onFail() }
    }

    private var row: some View {
        HStack(spacing: 10) {
            Button {
                guard !swiping else { return }
                Haptics.light()
                onOpen()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: task.icon)
                        .scaledFont(.heading)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(detail)
                            .scaledFont(.caption)
                            .foregroundStyle(pattern == nil ? Theme.textSecondary : Theme.orange)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            answer("xmark", color: Theme.red, label: "Nesplnil jsem", action: onFail)
            answer("checkmark", color: Theme.green, label: "Splnil jsem později", action: onDone)
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(minHeight: 60)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
    }

    private func answer(_ symbol: String, color: Color, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.medium()
            action()
        } label: {
            Image(systemName: symbol)
                .scaledFont(.body, weight: .bold)
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.16), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PillPressStyle())
        .accessibilityLabel(label)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                swiping = true
                let start = dragStart ?? offset
                dragStart = start
                let limit = Self.threshold * 1.4
                offset = max(-limit, min(limit, start + value.translation.width))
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

extension Date {
    /// "Jak dopadla středa?" with the right grammar for each weekday.
    var howDidItGoQuestion: String {
        switch Calendar.app.component(.weekday, from: self) {
        case 1: String(localized: "Jak dopadla neděle?", bundle: .kept, locale: .kept)
        case 2: String(localized: "Jak dopadlo pondělí?", bundle: .kept, locale: .kept)
        case 3: String(localized: "Jak dopadlo úterý?", bundle: .kept, locale: .kept)
        case 4: String(localized: "Jak dopadla středa?", bundle: .kept, locale: .kept)
        case 5: String(localized: "Jak dopadl čtvrtek?", bundle: .kept, locale: .kept)
        case 6: String(localized: "Jak dopadl pátek?", bundle: .kept, locale: .kept)
        default: String(localized: "Jak dopadla sobota?", bundle: .kept, locale: .kept)
        }
    }
}
