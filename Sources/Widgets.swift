import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let market: Market
}

struct MarketProvider: TimelineProvider {
    let market: Market

    func placeholder(in context: Context) -> Entry { Entry(date: .now, market: market) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        let entries = TradingDay.entryDates(from: now).map { Entry(date: $0, market: market) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }
}

struct WidgetFace: View {
    let entry: Entry
    let language: DisplayLanguage
    @Environment(\.widgetFamily) private var size
    var body: some View {
        MarketView(market: entry.market, layout: size == .systemSmall ? .small : .medium,
                   now: entry.date, language: language)
            .containerBackground(for: .widget) { MarketBackground() }
    }
}

struct HoursWidget: Widget {
    let market: Market
    let language: DisplayLanguage
    init(_ market: Market, language: DisplayLanguage = .english) {
        self.market = market
        self.language = language
    }
    init() { self.init(.us) }
    var body: some WidgetConfiguration {
        // Preserve existing widget identifiers. The sandboxed extension has its own preferences.
        let kind = "MarketPair.\(market.rawValue)" + language.text("", ".ko")
        return StaticConfiguration(kind: kind, provider: MarketProvider(market: market)) {
            WidgetFace(entry: $0, language: language)
        }
        .configurationDisplayName(Text(verbatim: language.marketName(market)))
        .description(Text(verbatim: language.text("See the current session and trading hours in Korea Standard Time.",
                                                  "현재 거래 상태와 오늘의 거래 시간을 한국 시간으로 확인합니다.")))
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct MarketWidgets: WidgetBundle {
    var body: some Widget {
        HoursWidget(.us)
        HoursWidget(.korea)
        HoursWidget(.us, language: .korean)
        HoursWidget(.korea, language: .korean)
    }
}
