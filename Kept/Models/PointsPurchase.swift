import Foundation
import SwiftData

/// Something bought with points in the shop. Kept as history, so the balance can always be replayed from it.
@Model
final class PointsPurchase {
    var kindRaw: String = ShopItem.streakInsurance.rawValue
    var date: Date = Date()
    var cost: Int = 0
    /// The day a streak insurance was spent on. Nil while it is still waiting.
    var usedOn: Date?
    /// The name of an own reward the user typed in the shop. Empty for everything else.
    var customTitle: String = ""

    init(_ item: ShopItem, now: Date = .now) {
        self.kindRaw = item.rawValue
        self.date = now
        self.cost = item.cost
    }

    /// An own reward with the name and price the user chose.
    init(customTitle: String, cost: Int, now: Date = .now) {
        self.kindRaw = ShopItem.custom.rawValue
        self.date = now
        self.cost = cost
        self.customTitle = customTitle
    }

    var kind: ShopItem { ShopItem(rawValue: kindRaw) ?? .streakInsurance }
    /// What the purchase is called in the history.
    var title: String { kind == .custom && !customTitle.isEmpty ? customTitle : kind.title }
}

enum ShopItem: String, CaseIterable, Identifiable {
    /// Bought ahead; the first day that would break the streak spends it instead.
    case streakInsurance
    /// One more penalty-free postponement this month.
    case extraPostpone
    /// Treats: points turned into something real the user allows themselves. Nothing changes in the app.
    case cheatMeal, cinema, book, clothes, game
    /// A treat the user names and prices themselves.
    case custom

    /// What keeps the plan going.
    static let tools: [ShopItem] = [.streakInsurance, .extraPostpone]
    /// What the points are for in real life.
    static let treats: [ShopItem] = [.cheatMeal, .cinema, .book, .clothes, .game]
    static let customCostRange = 100...5000

    var id: String { rawValue }

    var cost: Int {
        switch self {
        case .streakInsurance: 300
        case .extraPostpone: 400
        case .cheatMeal: 800
        case .cinema: 1200
        case .book: 1500
        case .clothes: 2500
        case .game: 3000
        case .custom: 0
        }
    }

    var title: String {
        switch self {
        case .streakInsurance: String(localized: "Pojistka série", bundle: .kept, locale: .kept)
        case .extraPostpone: String(localized: "Odklad navíc", bundle: .kept, locale: .kept)
        case .cheatMeal: String(localized: "Cheat meal", bundle: .kept, locale: .kept)
        case .cinema: String(localized: "Večer v kině", bundle: .kept, locale: .kept)
        case .book: String(localized: "Nová kniha", bundle: .kept, locale: .kept)
        case .clothes: String(localized: "Nový kousek oblečení", bundle: .kept, locale: .kept)
        case .game: String(localized: "Nová hra", bundle: .kept, locale: .kept)
        case .custom: String(localized: "Vlastní odměna", bundle: .kept, locale: .kept)
        }
    }

    var symbol: String {
        switch self {
        case .streakInsurance: "shield.lefthalf.filled"
        case .extraPostpone: "arrow.uturn.right"
        case .cheatMeal: "fork.knife"
        case .cinema: "film"
        case .book: "book.closed"
        case .clothes: "tshirt"
        case .game: "gamecontroller"
        case .custom: "gift"
        }
    }

    var summary: String {
        switch self {
        case .streakInsurance: String(localized: "Koupíš ji dopředu. Až jeden den nevyjde, spotřebuje se sama a plamínek nezhasne. Den se dál počítá do spolehlivosti.", bundle: .kept, locale: .kept)
        case .extraPostpone: String(localized: "Jeden odklad bez postihu navíc pro tento měsíc, nad tvůj měsíční limit.", bundle: .kept, locale: .kept)
        case .cheatMeal: String(localized: "Jídlo, na které máš chuť, bez výčitek. Zasloužené.", bundle: .kept, locale: .kept)
        case .cinema: String(localized: "Film na velkém plátně, klidně i s popcornem.", bundle: .kept, locale: .kept)
        case .book: String(localized: "Ta, kterou máš dlouho v košíku.", bundle: .kept, locale: .kept)
        case .clothes: String(localized: "Něco nového na sebe, za dodržené slovo.", bundle: .kept, locale: .kept)
        case .game: String(localized: "Hra, na kterou se těšíš. Hraj s čistým svědomím.", bundle: .kept, locale: .kept)
        case .custom: String(localized: "Pojmenuj si vlastní odměnu a urči její cenu.", bundle: .kept, locale: .kept)
        }
    }

    /// Most unused pieces that can be held at once. Nil = no limit.
    var maxStored: Int? {
        switch self {
        case .streakInsurance: 2
        default: nil
        }
    }
}
