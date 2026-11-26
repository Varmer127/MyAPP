import SwiftUI
import SwiftData

/// The last step of handing in the plan: an optional bet on yourself, asked on its own screen so it is a decision,
/// not one more field to scroll past.
struct SelfRewardStep: View {
    @Bindable var plan: WeeklyPlan
    @Query private var plans: [WeeklyPlan]
    let onBack: () -> Void
    let onSubmit: () -> Void
    @State private var appeared = false
    @FocusState private var isTyping: Bool

    private var hasReward: Bool { SelfReward.hasReward(plan) }
    private var reward: String { plan.rewardText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Rewards used before come first, then a few ideas, so a bet takes one tap.
    private var suggestions: [String] {
        let earlier = plans.filter { $0.weekStart < plan.weekStart && SelfReward.hasReward($0) }
            .sorted { $0.weekStart > $1.weekStart }
            .map { $0.rewardText.trimmingCharacters(in: .whitespacesAndNewlines) }
        let ideas = [String(localized: "Večer v kině", bundle: .kept, locale: .kept),
                     String(localized: "Oblíbené jídlo", bundle: .kept, locale: .kept),
                     String(localized: "Nová kniha", bundle: .kept, locale: .kept),
                     String(localized: "Ráno bez budíku", bundle: .kept, locale: .kept)]
        var seen = Set<String>()
        return (earlier + ideas).filter { seen.insert($0.lowercased()).inserted }.prefix(5).map { $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Button(action: onBack) {
                        Label("Zpět k plánu", systemImage: "chevron.left")
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .buttonStyle(RewardChipStyle())
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "gift.fill")
                            .scaledFont(56, weight: .bold)
                            .foregroundStyle(Theme.green)
                            .symbolEffect(.bounce, value: appeared)
                            .scaleEffect(appeared ? 1 : 0.5)
                            .opacity(appeared ? 1 : 0)
                        Text("VSADÍŠ SE NA SEBE?").labelStyle(Theme.green)
                        Text("Odměna, když dodržíš slovo.")
                            .scaledFont(.title, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Vyber si, čím se odměníš a kolik slibů musíš dodržet. Po konci týdne ti Kept řekne, jestli je tvoje. Nepovinné.")
                            .scaledFont(.body)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ODMĚNA").labelStyle()
                        TextField("Čím se odměníš? Třeba večer v kině", text: $plan.rewardText, axis: .vertical)
                            .lineLimit(1...2)
                            .focused($isTyping)
                            .scaledFont(.body)
                            .foregroundStyle(Theme.textPrimary)
                            .padding(12)
                            .background(Theme.card)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(hasReward ? Theme.green : Theme.border, lineWidth: 1))
                            .onChange(of: plan.rewardText) { _, text in
                                if text.count > SelfReward.maxLength { plan.rewardText = String(text.prefix(SelfReward.maxLength)) }
                            }
                        FlowChips(items: suggestions, selected: reward) { idea in
                            Haptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { plan.rewardText = idea }
                            isTyping = false
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("KOLIK SLIBŮ DODRŽET").labelStyle()
                        HStack(spacing: 8) {
                            ForEach(SelfReward.thresholds, id: \.self) { threshold in
                                thresholdChip(threshold)
                            }
                        }
                        if let average = SelfReward.recentAverage(plans: plans, before: plan.weekStart) {
                            Text("Poslední týdny držíš průměrně \(average) % slibů.")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    if hasReward {
                        Text("Při \(plan.rewardThreshold) % dodržených slibů a víc si dopřeješ: \(reward)")
                            .scaledFont(.heading, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                }
                .padding(Theme.screenPadding)
                .padding(.top, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                Button(hasReward ? "VSADIT SE A ODESLAT" : "ODESLAT BEZ SÁZKY") {
                    if hasReward { Haptics.success() }
                    plan.rewardText = reward
                    onSubmit()
                }
                .buttonStyle(PrimaryButtonStyle())
                if hasReward {
                    Button("RADŠI BEZ SÁZKY") {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { plan.rewardText = "" }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .transition(.opacity)
                }
            }
            .padding(Theme.screenPadding)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: hasReward)
        .screenBackground()
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) { appeared = true }
        }
    }

    private func thresholdChip(_ threshold: Int) -> some View {
        let isOn = plan.rewardThreshold == threshold
        return Button {
            Haptics.light()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { plan.rewardThreshold = threshold }
        } label: {
            Text("\(threshold) %")
                .scaledFont(.body, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isOn ? Theme.onPrimary : Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(isOn ? Theme.green : Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isOn ? Theme.green : Theme.border, lineWidth: 1))
        }
        .buttonStyle(RewardChipStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Reward ideas as capsules that wrap onto new lines.
private struct FlowChips: View {
    let items: [String]
    let selected: String
    let onPick: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isOn = item.caseInsensitiveCompare(selected) == .orderedSame
                Button { onPick(item) } label: {
                    Text(item)
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(isOn ? Theme.onPrimary : Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(isOn ? Theme.green : Theme.cardRaised)
                        .clipShape(Capsule())
                }
                .buttonStyle(RewardChipStyle())
            }
        }
    }
}

private struct RewardChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(PressBounce(isPressed: configuration.isPressed))
    }
}

/// The week: how close the bet is, with a mark where the reward starts.
struct SelfRewardProgress: View {
    let plan: WeeklyPlan
    /// For the developer preview: a state to show instead of the real one.
    var previewState: SelfReward.State? = nil

    var body: some View {
        if let state = previewState ?? SelfReward.state(plan) {
            VStack(alignment: .leading, spacing: 8) {
                Label("SÁZKA NA SEBE · \(plan.rewardThreshold) %", systemImage: isRunning(state) ? "gift" : "gift.fill")
                    .labelStyle(color(state))
                Text(plan.rewardText)
                    .scaledFont(.heading, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                RewardBar(kept: kept(state), threshold: plan.rewardThreshold, color: color(state))
                Text(caption(state))
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            .accessibilityElement(children: .combine)
        }
    }

    private func isRunning(_ state: SelfReward.State) -> Bool {
        if case .running = state { return true }
        return false
    }

    private func kept(_ state: SelfReward.State) -> Double? {
        switch state {
        case .running(let kept), .missed(let kept): kept
        case .earned(let kept): kept
        }
    }

    private func color(_ state: SelfReward.State) -> Color {
        switch state {
        case .running(let kept): kept.map { SelfReward.reaches($0, plan.rewardThreshold) } == true ? Theme.green : Theme.orange
        case .earned: Theme.green
        case .missed: Theme.red
        }
    }

    private func caption(_ state: SelfReward.State) -> String {
        let threshold = plan.rewardThreshold
        switch state {
        case .running(nil):
            return String(localized: "Až uzavřeš první slib, uvidíš, jak na tom jsi.", bundle: .kept, locale: .kept)
        case .running(let kept?):
            return SelfReward.reaches(kept, threshold)
                ? String(localized: "Teď \(SelfReward.percent(kept)) %. Drž to, odměna je na dosah.", bundle: .kept, locale: .kept)
                : String(localized: "Teď \(SelfReward.percent(kept)) %, na odměnu potřebuješ \(threshold) %.", bundle: .kept, locale: .kept)
        case .earned(let kept):
            return String(localized: "Dodrženo \(SelfReward.percent(kept)) %. Odměna je tvoje, dopřej si ji.", bundle: .kept, locale: .kept)
        case .missed(let kept):
            return String(localized: "Tentokrát ne: dodrženo \(SelfReward.percent(kept ?? 0)) % z potřebných \(threshold) %.", bundle: .kept, locale: .kept)
        }
    }
}

/// A bar of the share kept, with a thin mark at the share the reward needs.
private struct RewardBar: View {
    let kept: Double?
    let threshold: Int
    let color: Color
    @State private var shown = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.cardRaised).frame(height: 8)
                Capsule().fill(color)
                    .frame(width: shown ? width * min(max(kept ?? 0, 0), 1) : 0, height: 8)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Theme.textPrimary)
                    .frame(width: 2, height: 16)
                    .offset(x: min(width * Double(threshold) / 100, width - 2))
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 16)
        .onAppear { withAnimation(.easeOut(duration: 0.8).delay(0.15)) { shown = true } }
        .accessibilityHidden(true)
    }
}

/// The weekly overview once the week is over: the reward is earned or not, said plainly.
struct SelfRewardResult: View {
    @Bindable var plan: WeeklyPlan
    /// For the developer preview: a state to show instead of the real one.
    var previewState: SelfReward.State? = nil
    @State private var appeared = false
    @State private var sparks = 0

    var body: some View {
        switch previewState ?? SelfReward.state(plan) {
        case .earned(let kept):
            card(symbol: "gift.fill", color: Theme.green, label: String(localized: "ODMĚNA JE TVOJE", bundle: .kept, locale: .kept),
                 text: plan.rewardClaimedAt == nil
                    ? String(localized: "Dodrženo \(SelfReward.percent(kept)) % slibů, cíl byl \(plan.rewardThreshold) %. Dopřej si to bez výčitek, je to zasloužené.", bundle: .kept, locale: .kept)
                    : String(localized: "Dodrženo \(SelfReward.percent(kept)) % slibů a odměna je dopřaná. Přesně tak to má fungovat.", bundle: .kept, locale: .kept),
                 isEarned: true)
        case .missed(let kept):
            card(symbol: "gift", color: Theme.orange, label: String(localized: "ODMĚNA TENTOKRÁT NE", bundle: .kept, locale: .kept),
                 text: String(localized: "Dodrženo \(SelfReward.percent(kept ?? 0)) % slibů, cíl byl \(plan.rewardThreshold) %. Příští týden si ji můžeš vsadit znovu.", bundle: .kept, locale: .kept),
                 isEarned: false)
        case .running(let kept):
            SelfRewardProgress(plan: plan, previewState: previewState.map { _ in .running(kept: kept) }).card()
        case nil:
            EmptyView()
        }
    }

    private func card(symbol: String, color: Color, label: String, text: String, isEarned: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: isEarned && plan.rewardClaimedAt != nil ? "checkmark.seal.fill" : symbol)
                    .contentTransition(.symbolEffect(.replace))
                    .scaledFont(.title, weight: .bold)
                    .foregroundStyle(color)
                    .symbolEffect(.bounce, value: appeared)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .overlay { SparkBurst(trigger: sparks) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(label).labelStyle(color)
                    Text(plan.rewardText)
                        .scaledFont(.heading, weight: .bold)
                        .foregroundStyle(isEarned ? Theme.textPrimary : Theme.textSecondary)
                        .strikethrough(!isEarned, color: Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .scaledFont(.body)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                    if isEarned {
                        Text("+\(PointsService.rewardBonus) bodů za splněnou sázku")
                            .scaledFont(.caption, weight: .semibold)
                            .foregroundStyle(Theme.green)
                    }
                }
                Spacer(minLength: 0)
            }
            if isEarned {
                if let claimed = plan.rewardClaimedAt {
                    Label(String(localized: "Dopřáno \(claimed.dayMonthText)", bundle: .kept, locale: .kept), systemImage: "checkmark.circle.fill")
                        .scaledFont(.body, weight: .semibold)
                        .foregroundStyle(Theme.green)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    Button("DOPŘÁL JSEM SI") {
                        Haptics.success()
                        sparks += 1
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { plan.rewardClaimedAt = .now }
                    }
                    .buttonStyle(PrimaryButtonStyle(color: Theme.green, textColor: Theme.onPrimary))
                    .transition(.opacity)
                }
            }
        }
        .card()
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(color.opacity(0.6), lineWidth: 1))
        .onAppear {
            guard !appeared else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { appeared = true }
            if isEarned, plan.rewardClaimedAt == nil { Haptics.success() }
        }
    }
}

/// Today: the running bet of this week, or last week's earned reward until it is ticked off.
struct SelfRewardToday: View {
    let plans: [WeeklyPlan]

    var body: some View {
        let now = Date.now
        if let lastWeek = plans.first(where: { $0.weekStart == now.weekStart.addingDays(-7) }),
           lastWeek.rewardClaimedAt == nil, case .earned? = SelfReward.state(lastWeek, now: now) {
            SelfRewardResult(plan: lastWeek)
        } else if let thisWeek = plans.first(where: { $0.weekStart == now.weekStart }), SelfReward.state(thisWeek, now: now) != nil {
            SelfRewardProgress(plan: thisWeek).card()
        }
    }
}
