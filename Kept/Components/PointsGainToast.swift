import SwiftUI

struct PointsGain: Identifiable, Equatable {
    let id = UUID()
    let amount: Int
    /// Shown instead of points when the task earned none (a week not sent yet).
    var text: String? = nil
    /// Points that did not fit under the cap and were lost. The toast then warns instead of celebrating.
    var lost: Int = 0
}

/// "+100 bodů" that pops up, drifts upwards and fades out on its own. Never needs to be dismissed.
/// With `onSpend` it stays a little longer and touching it opens the shop.
struct PointsGainToast: View {
    let amount: Int
    var text: String? = nil
    var lost: Int = 0
    var onSpend: (() -> Void)? = nil
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var leaving = false

    private static let visibleFor: Duration = .milliseconds(1100)
    /// Long enough to reach for the "Utratit" part.
    private static let visibleWithSpendFor: Duration = .milliseconds(2600)

    private var spends: Bool { onSpend != nil && text == nil }
    private var overCap: Bool { lost > 0 }
    /// Each warning shakes once, so points running into the cap never pass unnoticed.
    @State private var shake: CGFloat = 0

    private var label: String {
        if overCap {
            return String(localized: "STROP \(PointsService.cap.formatted(.number.locale(.app))) · \(lost.formatted(.number.locale(.app))) BODŮ PROPADLO", bundle: .kept, locale: .kept)
        }
        return text ?? String(localized: "+\(amount.formatted(.number.locale(.app))) BODŮ", bundle: .kept, locale: .kept)
    }

    var body: some View {
        Button {
            onSpend?()
            onFinish()
        } label: {
            HStack(spacing: 10) {
                Label(label, systemImage: overCap ? "exclamationmark.triangle.fill" : (text == nil ? "sparkles" : "checkmark"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if spends {
                    Rectangle().fill(Theme.onPrimary.opacity(0.3)).frame(width: 1, height: 18)
                    HStack(spacing: 3) {
                        Text("UTRATIT")
                        Image(systemName: "chevron.right")
                    }
                    .scaledFont(.caption, weight: .heavy)
                }
            }
            .scaledFont(.body, weight: .heavy)
            .tracking(0.8)
            .foregroundStyle(Theme.onPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(overCap ? Theme.orange : Theme.green)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!spends)
        .accessibilityHint(spends ? "Otevře obchod s odměnami" : "")
            .modifier(ShakeEffect(amount: 6, animatableData: shake))
            .shadow(color: (overCap ? Theme.orange : Theme.green).opacity(0.35), radius: 14, y: 4)
            .scaleEffect(reduceMotion ? 1 : (shown ? 1 : 0.6))
            .offset(y: reduceMotion ? 0 : (leaving ? -70 : (shown ? 0 : 24)))
            .opacity(leaving ? 0 : (shown ? 1 : 0))
            .task {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { shown = true }
                if overCap {
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                    try? await Task.sleep(for: .milliseconds(300))
                    withAnimation(.linear(duration: 0.5)) { shake += 1 }
                }
                try? await Task.sleep(for: spends || overCap ? Self.visibleWithSpendFor : Self.visibleFor)
                withAnimation(.easeIn(duration: 0.45)) { leaving = true }
                try? await Task.sleep(for: .milliseconds(450))
                onFinish()
            }
    }
}
