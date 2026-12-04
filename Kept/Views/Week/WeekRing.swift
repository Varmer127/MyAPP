import SwiftUI

/// How one day of the week stands, for the ring and the day strip.
enum WeekDayState: Equatable {
    /// A rest day, or a day the sealed plan left free.
    case off
    /// Nothing planned.
    case empty
    /// Planned, still to come.
    case pending
    /// Today, with something still open.
    case today
    /// Everything done.
    case kept
    /// Over, with something not done.
    case missed

    var color: Color {
        switch self {
        case .kept: Theme.green
        case .missed: Theme.red
        case .today: Theme.orange
        case .pending: Theme.textTertiary.opacity(0.45)
        case .empty, .off: Theme.cardRaised
        }
    }

    var symbol: String? {
        switch self {
        case .kept: "checkmark"
        case .missed: "xmark"
        case .off: "moon.zzz.fill"
        default: nil
        }
    }

    var spoken: String {
        switch self {
        case .off: String(localized: "volno", bundle: .kept, locale: .kept)
        case .empty: String(localized: "bez úkolů", bundle: .kept, locale: .kept)
        case .pending: String(localized: "naplánováno", bundle: .kept, locale: .kept)
        case .today: String(localized: "dnes, ještě otevřené", bundle: .kept, locale: .kept)
        case .kept: String(localized: "splněno", bundle: .kept, locale: .kept)
        case .missed: String(localized: "nesplněno", bundle: .kept, locale: .kept)
        }
    }
}

/// The week as a ring of seven pieces, Monday at the top, with the score in the middle.
/// The pieces draw themselves in one after another when the ring appears.
struct WeekRing: View {
    let states: [WeekDayState]
    let selected: Int?
    let value: String
    let caption: String
    var onSelect: (Int) -> Void = { _ in }

    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Room between the pieces, wide enough for the rounded ends.
    private static let gap = 0.05
    private static let lineWidth: CGFloat = 16

    /// The open day stands out even when it is still empty.
    private func color(_ state: WeekDayState, isSelected: Bool) -> Color {
        guard isSelected else { return state.color }
        switch state {
        case .empty, .off, .pending: return Theme.textSecondary
        default: return state.color
        }
    }

    var body: some View {
        ZStack {
            ForEach(Array(states.enumerated()), id: \.offset) { index, state in
                let start = Double(index) / 7 + Self.gap / 2
                let end = Double(index + 1) / 7 - Self.gap / 2
                Circle()
                    .trim(from: start, to: drawn ? end : start)
                    .stroke(color(state, isSelected: index == selected),
                            style: StrokeStyle(lineWidth: index == selected ? Self.lineWidth + 6 : Self.lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.8).delay(Double(index) * 0.05), value: drawn)
                    .animation(.spring(response: 0.35, dampingFraction: 0.7), value: selected)
                    .animation(.easeInOut(duration: 0.3), value: state)
            }
            VStack(spacing: 2) {
                Text(value)
                    .scaledFont(40, weight: .heavy)
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                Text(caption)
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 120)
            }
        }
        .padding(Self.lineWidth / 2 + 3)
        .frame(width: 200, height: 200)
        .contentShape(Circle())
        .gesture(SpatialTapGesture().onEnded { tap in
            // A tap on the ring opens the day under the finger.
            let center = CGPoint(x: 100, y: 100)
            let angle = atan2(tap.location.x - center.x, center.y - tap.location.y)
            let turn = (angle < 0 ? angle + 2 * .pi : angle) / (2 * .pi)
            Haptics.light()
            onSelect(min(6, Int(turn * 7)))
        })
        .onAppear { drawn = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value), \(caption)")
    }
}

/// Seven days in a row under the ring. The open day is filled, today's name is orange.
struct WeekDayStrip: View {
    let days: [Date]
    let states: [WeekDayState]
    let selected: Date
    let onSelect: (Date) -> Void

    static func flightKey(_ index: Int) -> String { "weekGridDay\(index)" }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element) { index, day in
                cell(day, state: states[index])
                    .flightFrame(Self.flightKey(index))
                    .frame(maxWidth: .infinity)
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func cell(_ day: Date, state: WeekDayState) -> some View {
        let isSelected = day.isSameDay(as: selected)
        let isToday = day.isSameDay(as: .now)
        return Button {
            guard !isSelected else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { onSelect(day) }
        } label: {
            VStack(spacing: 6) {
                Text(day.weekdayShortText.capitalizedFirst)
                    .scaledFont(.caption, weight: isToday ? .bold : .regular)
                    .foregroundStyle(isToday ? Theme.orange : Theme.textSecondary)
                ZStack {
                    Circle()
                        .fill(isSelected ? Theme.textPrimary : state == .empty || state == .off ? Color.clear : state.color.opacity(0.18))
                    Circle()
                        .strokeBorder(isSelected ? Color.clear : state == .empty || state == .off ? Theme.border : state.color,
                                      lineWidth: state == .today ? 2 : 1)
                    if let symbol = state.symbol, !isSelected {
                        Image(systemName: symbol)
                            .scaledFont(.caption, weight: .heavy)
                            .foregroundStyle(state == .off ? Theme.textSecondary : state.color)
                    } else {
                        Text("\(Calendar.app.component(.day, from: day))")
                            .scaledFont(.body, weight: .bold)
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? Theme.onPrimary : Theme.textPrimary)
                    }
                }
                .frame(width: 38, height: 38)
                .scaleEffect(isSelected ? 1.08 : 1)
            }
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(PillPressStyle())
        .accessibilityLabel("\(day.longDayText), \(state.spoken)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The week's goals as small tiles with a ring each, two in a row.
struct WeekGoalTiles: View {
    let goals: [WeeklyGoal]
    var total: (planned: Int, done: Int, minimum: Int)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CÍLE TÝDNE").labelStyle()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                if let total {
                    tile(symbol: "target", title: String(localized: "Celkem", bundle: .kept, locale: .kept), done: total.done, target: total.minimum,
                         note: total.planned < total.minimum ? String(localized: "v plánu jen \(total.planned)", bundle: .kept, locale: .kept) : nil,
                         noteIsWarning: true)
                }
                ForEach(goals) { goal in
                    tile(symbol: goal.category.icon, title: goal.category.title, done: goal.done, target: goal.target,
                         note: goal.planned > 0 && !goal.isMet ? String(localized: "+\(goal.planned) v plánu", bundle: .kept, locale: .kept) : nil,
                         noteIsWarning: false)
                }
            }
        }
    }

    private func tile(symbol: String, title: String, done: Int, target: Int, note: String?, noteIsWarning: Bool) -> some View {
        let value = target > 0 ? min(1, Double(done) / Double(target)) : 0
        let isMet = done >= target
        return HStack(spacing: 10) {
            ZStack {
                Circle().stroke(Theme.cardRaised, lineWidth: 5)
                MiniRing(value: value, color: isMet ? Theme.green : Theme.textPrimary)
                Image(systemName: isMet ? "checkmark" : symbol)
                    .scaledFont(.caption, weight: .bold)
                    .foregroundStyle(isMet ? Theme.green : Theme.textSecondary)
            }
            .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("\(done) z \(target)")
                    .scaledFont(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
                if let note {
                    Text(note)
                        .scaledFont(.caption)
                        .foregroundStyle(noteIsWarning ? Theme.orange : Theme.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// A progress ring that fills itself when it appears.
private struct MiniRing: View {
    let value: Double
    let color: Color
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .trim(from: 0, to: shown ? value : 0)
            .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.85), value: shown)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
            .onAppear { shown = true }
    }
}
