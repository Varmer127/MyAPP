import SwiftUI
import SwiftData

/// Turning on a holiday or illness break: why, until when, and plainly what it does.
struct BreakSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var tasks: [TaskItem]
    @State private var reason: BreakMode.Reason = .holiday
    @State private var start = Date.now.startOfDay
    @State private var end = Date.now.startOfDay.addingDays(6)

    private var lastAllowed: Date { start.addingDays(BreakMode.maxDays - 1) }
    private var affected: Int { BreakMode.affected(tasks, from: start, to: end).count }
    private var length: Int { (Calendar.app.dateComponents([.day], from: start, to: end).day ?? 0) + 1 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: reason.symbol)
                            .contentTransition(.symbolEffect(.replace))
                            .scaledFont(48, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Dej si pauzu.")
                            .scaledFont(.title, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Na dovolenou nebo když jsi nemocný. O sérii ani spolehlivost nepřijdeš.")
                            .scaledFont(.body)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("DŮVOD").labelStyle()
                        HStack(spacing: 8) {
                            ForEach(BreakMode.Reason.allCases) { option in
                                let isOn = reason == option
                                Button {
                                    Haptics.light()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { reason = option }
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: option.symbol).scaledFont(.heading)
                                        Text(option.title).scaledFont(.caption, weight: .semibold).lineLimit(1).minimumScaleFactor(0.8)
                                    }
                                    .foregroundStyle(isOn ? Theme.onPrimary : Theme.textPrimary)
                                    .frame(maxWidth: .infinity, minHeight: 68)
                                    .background(isOn ? Theme.textPrimary : Theme.card)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
                                }
                                .buttonStyle(PillPressStyle())
                                .accessibilityAddTraits(isOn ? .isSelected : [])
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("KDY").labelStyle()
                        DatePicker("Od", selection: $start, in: Date.now.startOfDay..., displayedComponents: .date)
                        DatePicker("Do", selection: $end, in: start...lastAllowed, displayedComponents: .date)
                    }
                    .onChange(of: start) { _, new in
                        end = min(max(end, new), new.addingDays(BreakMode.maxDays - 1))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Label(String(localized: "Série se zastaví a nezhasne.", bundle: .kept, locale: .kept), systemImage: "flame")
                        Label(affected == 0
                              ? String(localized: "V těch dnech nemáš žádné úkoly.", bundle: .kept, locale: .kept)
                              : String(localized: "Úkoly v těch dnech se nebudou počítat: \(affected).", bundle: .kept, locale: .kept),
                              systemImage: "checklist")
                        Label(String(localized: "Upozornění během pauzy nepřijdou.", bundle: .kept, locale: .kept), systemImage: "bell.slash")
                        Label(String(localized: "Pauzu můžeš kdykoli ukončit dřív.", bundle: .kept, locale: .kept), systemImage: "arrow.uturn.backward")
                    }
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textSecondary)
                    .card()
                }
                .padding(Theme.screenPadding)
            }
            .safeAreaInset(edge: .bottom) {
                Button(String(localized: "ZAPNOUT PAUZU · \(String.days(length))", bundle: .kept, locale: .kept)) {
                    Haptics.success()
                    withAnimation { BreakMode.begin(from: start, to: end, reason: reason, tasks: tasks) }
                    Task { await NotificationManager.reschedule(context: AppStore.container.mainContext) }
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(Theme.screenPadding)
                .background(Theme.background)
            }
            .screenBackground()
            .navigationTitle("Pauza")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dismiss() }.foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .appAppearance()
    }
}

/// The break that runs or is set: on Today and in Settings, with a way to end it early.
struct BreakCard: View {
    let period: BreakMode.Period
    @Query private var tasks: [TaskItem]
    @State private var confirmsEnd = false

    var body: some View {
        let running = period.contains(.now)
        HStack(spacing: 14) {
            Image(systemName: period.reason.symbol)
                .scaledFont(.title, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(running ? String(localized: "PAUZA · \(period.reason.title.uppercased())", bundle: .kept, locale: .kept)
                             : String(localized: "PAUZA OD \(period.start.dayMonthText)", bundle: .kept, locale: .kept))
                    .labelStyle()
                Text(String(localized: "Do \(period.end.dayMonthText). Série čeká.", bundle: .kept, locale: .kept))
                    .scaledFont(.heading, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button(running ? String(localized: "Ukončit", bundle: .kept, locale: .kept) : String(localized: "Zrušit", bundle: .kept, locale: .kept)) {
                confirmsEnd = true
            }
            .buttonStyle(PillButtonStyle(kind: .secondary))
        }
        .card()
        .alert(running ? "Ukončit pauzu dnes?" : "Zrušit naplánovanou pauzu?", isPresented: $confirmsEnd) {
            Button(running ? "Ukončit pauzu" : "Zrušit pauzu", role: .destructive) {
                withAnimation { BreakMode.endNow(tasks: tasks) }
                Task { await NotificationManager.reschedule(context: AppStore.container.mainContext) }
            }
            Button("Ještě ne", role: .cancel) {}
        } message: {
            Text("Od dneška se úkoly zase počítají a Kept ti zase bude připomínat.")
        }
    }
}
