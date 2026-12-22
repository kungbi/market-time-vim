import Foundation

enum Phase: String {
    case regular = "Regular"
    case after = "After Hours"
    case day = "Day Market"
    case pre = "Pre-Market"
    case closed = "Closed"

    var short: String {
        switch self {
        case .regular: return "Regular"
        case .after: return "After"
        case .day: return "Day"
        case .pre: return "Pre"
        case .closed: return "Closed"
        }
    }
}

struct SessionSlice {
    let phase: Phase
    // Relative to Seoul midnight. Endpoints outside the day preserve the
    // full session time in the header, e.g. 23:30–06:00 at either end.
    let start: Int
    let end: Int
    var lower: Int { max(0, start) }
    var upper: Int { min(1440, end) }

    var range: String {
        TradingDay.clock(start) + " – " + TradingDay.clock(end)
    }
}

struct TradingDay {
    let market: Market
    let language: DisplayLanguage
    let midnight: Date
    let minute: Int
    let slices: [SessionSlice]
    var current: SessionSlice { slices.first { minute >= $0.lower && minute < $0.upper }! }
    var time: String { Self.clock(minute) + " KST" }

    var detail: String {
        if current.phase != .closed { return current.range }
        if let next = slices.first(where: { $0.lower > minute && $0.phase != .closed }) {
            return language.text("\(next.phase.short) at \(Self.clock(next.start))", "\(Self.clock(next.start)) \(language.phase(next.phase, for: market))")
        }
        return slices.count == 1 ? language.text("No sessions today", "오늘은 휴장") : language.text("Done for today", "오늘 거래 종료")
    }

    static func clock(_ minutes: Int) -> String {
        let value = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", value / 60, value % 60)
    }

    // Market holidays refer to the exchange's trading date, not the KST
    // calendar date containing a particular portion of a US session.
    private static let usClosed: Set<Int> = [
        20260101, 20260119, 20260216, 20260403, 20260525, 20260619, 20260703, 20260907, 20261126, 20261225,
        20270101, 20270118, 20270215, 20270326, 20270531, 20270618, 20270705, 20270906, 20271125, 20271224,
        20280117, 20280221, 20280414, 20280529, 20280619, 20280704, 20280904, 20281123, 20281225
    ]
    private static let usEarly: Set<Int> = [20261127, 20261224, 20271126, 20280703, 20281124]
    private static let krClosed: Set<Int> = [
        20260101, 20260216, 20260217, 20260218, 20260302, 20260501, 20260505, 20260525, 20260603,
        20260717, 20260817, 20260924, 20260925, 20261005, 20261009, 20261225, 20261231,
        20270101, 20270208, 20270209, 20270301, 20270503, 20270505, 20270513, 20270719,
        20270816, 20270914, 20270915, 20270916, 20271004, 20271011, 20271227, 20271231
    ]

    init(_ market: Market, at now: Date, language: DisplayLanguage = .english) {
        var seoul = Calendar(identifier: .gregorian)
        seoul.timeZone = Market.korea.zone
        var exchange = Calendar(identifier: .gregorian)
        exchange.timeZone = market.zone
        self.market = market
        self.language = language
        midnight = seoul.startOfDay(for: now)
        minute = seoul.component(.hour, from: now) * 60 + seoul.component(.minute, from: now)
        var output: [SessionSlice] = []
        var cursor = 0
        func add(_ phase: Phase, _ start: Int, _ end: Int) {
            guard start < 1440 && end > 0 else { return }
            if start > cursor {
                output.append(SessionSlice(phase: .closed, start: cursor, end: start))
            }
            output.append(SessionSlice(phase: phase, start: start, end: end))
            cursor = min(1440, end)
        }

        // Build in exchange time first, so a weekend/DST boundary never
        // moves the previous evening's session into the wrong trading date.
        let firstDate = exchange.startOfDay(for: midnight)
        let lastDate = exchange.startOfDay(for: midnight.addingTimeInterval(86399))
        var date = firstDate
        while date <= lastDate {
            defer { date = exchange.date(byAdding: .day, value: 1, to: date)! }
            let parts = exchange.dateComponents([.weekday, .year, .month, .day], from: date)
            let key = parts.year! * 10000 + parts.month! * 100 + parts.day!
            guard (2...6).contains(parts.weekday!) else { continue }
            if market == .us {
                guard !Self.usClosed.contains(key) else { continue }
                let offset = Int(date.timeIntervalSince(midnight) / 60)
                let early = Self.usEarly.contains(key)
                // BOATS overnight session for this trade date starts at 20:00 ET the night before.
                add(.day, offset - 240, offset + 240)
                add(.pre, offset + 240, offset + 570)
                add(.regular, offset + 570, offset + (early ? 780 : 960))
                add(.after, offset + (early ? 780 : 960), offset + (early ? 1020 : 1200))
            } else {
                guard !Self.krClosed.contains(key) else { continue }
                let newYear = key == 20260102 || key == 20270104
                let examDay = key == 20261119
                // NXT extended hours around the KRX cash session. Order-only
                // periods are left as gaps rather than shown as execution time.
                if !newYear && !examDay { add(.pre, 480, 530) }
                add(.regular, (newYear || examDay) ? 600 : 540, examDay ? 990 : 930)
                add(.after, examDay ? 1000 : 940, 1200)
            }
        }
        if cursor < 1440 { output.append(SessionSlice(phase: .closed, start: cursor, end: 1440)) }
        slices = output
    }

    // Include session boundaries even when WidgetKit requests a timeline mid-minute.
    static func entryDates(from now: Date) -> [Date] {
        let step: TimeInterval = 60
        let start = floor(now.timeIntervalSince1970 / step) * step
        return [now] + (1...120).map { Date(timeIntervalSince1970: start + Double($0) * step) }
    }
}

struct UpcomingSession {
    let phase: Phase
    let minute: Int
    let daysAhead: Int
    let minutesUntil: Int
    let start: String
    let language: DisplayLanguage

    var countdown: String {
        let days = minutesUntil / 1440
        let hours = minutesUntil % 1440 / 60
        let minutes = minutesUntil % 60
        var parts = [String]()
        if days > 0 { parts.append("\(days)" + language.text("d", "일")) }
        if hours > 0 { parts.append("\(hours)" + language.text("h", "시간")) }
        if minutes > 0 || parts.isEmpty { parts.append("\(minutes)" + language.text("m", "분")) }
        let duration = parts.joined(separator: " ")
        return language.text("in " + duration, duration + " 후")
    }
}

extension TradingDay {
    private func label(_ pattern: String, dayOffset: Int = 0) -> String {
        let formatter = DateFormatter()
        formatter.locale = language.locale
        formatter.timeZone = Market.korea.zone
        formatter.dateFormat = pattern
        return formatter.string(from: midnight.addingTimeInterval(Double(dayOffset) * 86400))
    }

    var dateLabel: String { label(language.text("EEE, MMM d", "M월 d일 (EEE)")) }

    enum TitleStyle { case short, standard, full }

    func title(_ slice: SessionSlice, style: TitleStyle = .standard) -> String {
        if language == .korean, slice.phase == .closed {
            if slices.count == 1 { return "휴장" }
            if slice.start == 0 { return "개장 전" }
            if slice.end == 1440 { return "장 마감" }
            return "거래 대기"
        }
        switch style {
        case .short: return language.shortName(slice.phase, for: market)
        case .standard: return language.phase(slice.phase, for: market)
        case .full: return language.fullName(slice.phase, for: market)
        }
    }

    func sessionHours(_ slice: SessionSlice) -> String {
        // The two ends of the US timeline can represent two different trading dates.
        if slice.start < 0 || slice.end > 1440 {
            let from = label("EEE", dayOffset: slice.start < 0 ? -1 : 0) + " " + Self.clock(slice.start)
            let to = label("EEE", dayOffset: slice.end > 1440 ? 1 : 0) + " " + Self.clock(slice.end)
            return from + " – " + to + " KST"
        }
        return slice.visibleRange + " KST"
    }

    func explanation(_ slice: SessionSlice) -> String {
        if slice.phase == .closed {
            if slices.count == 1 { return language.text("No trading sessions are scheduled today.", "오늘은 거래가 없는 휴장일입니다.") }
            if slice.start == 0 { return language.text("Trading has not started for the day.", "오늘 첫 거래가 시작되기 전입니다.") }
            if slice.end == 1440 { return language.text("Trading has ended for the day.", "오늘 예정된 거래가 모두 끝났습니다.") }
            return language.text("A short break between trading sessions.", "다음 거래가 시작되기 전 잠시 쉬는 시간입니다.")
        }
        return language.explanation(slice.phase, for: market)
    }

    func help(_ slice: SessionSlice) -> String {
        title(slice, style: .full) + " · " + sessionHours(slice) + "\n" + explanation(slice)
    }

    var nextSession: UpcomingSession? {
        for delta in 0...14 {
            // Seoul does not change offset. A negative start on tomorrow's
            // schedule means that session already began before midnight.
            let day = delta == 0 ? self : TradingDay(market, at: midnight.addingTimeInterval(Double(delta) * 86400), language: language)
            guard let next = day.slices.first(where: {
                $0.phase != .closed && $0.start >= 0 && $0.start + delta * 1440 > minute
            }) else { continue }
            let date = delta == 0 ? "" : day.label(delta < 7 ? "EEE" : language.text("MMM d", "M/d")) + " "
            return UpcomingSession(phase: next.phase, minute: next.start, daysAhead: delta,
                                   minutesUntil: delta * 1440 + next.start - minute,
                                   start: date + Self.clock(next.start), language: language)
        }
        return nil
    }
}

extension SessionSlice {
    var visibleRange: String {
        let endLabel = upper == 1440 ? "24:00" : TradingDay.clock(upper)
        return TradingDay.clock(lower) + " – " + endLabel
    }
}
