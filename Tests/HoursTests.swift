import Foundation

@main struct HoursTests {
    static func main() {
        let parser = ISO8601DateFormatter()
        func day(_ market: Market, _ date: String, _ time: String) -> TradingDay {
            TradingDay(market, at: parser.date(from: date + "T" + time + ":00+09:00")!)
        }
        func check(_ market: Market, _ date: String, _ time: String, _ phase: Phase) {
            let schedule = day(market, date, time)
            precondition(schedule.current.phase == phase, "Unexpected phase on \(market) \(date) \(time)")
            precondition(schedule.time == time + " KST")
            precondition(schedule.slices.first!.lower == 0 && schedule.slices.last!.upper == 1440)
            for (one, two) in zip(schedule.slices, schedule.slices.dropFirst()) {
                precondition(one.upper == two.lower && one.upper > one.lower)
            }
        }
        let winter = "2026-12-17"
        let summer = "2026-07-08"
        for (time, phase) in [("00:00", Phase.regular), ("05:59", .regular), ("06:00", .after),
                              ("09:59", .after), ("10:00", .day), ("11:11", .day), ("17:59", .day),
                              ("18:00", .pre), ("23:29", .pre), ("23:30", .regular)] {
            check(.us, winter, time, phase)
        }
        precondition(day(.us, winter, "00:00").detail == "23:30 – 06:00")
        precondition(day(.us, winter, "23:59").detail == "23:30 – 06:00")
        check(.us, summer, "05:00", .after)
        check(.us, summer, "09:00", .day)
        check(.us, summer, "17:00", .pre)
        check(.us, summer, "22:30", .regular)
        check(.us, "2026-03-09", "08:59", .closed)
        check(.us, "2026-03-09", "09:00", .day)
        check(.us, "2026-11-02", "09:59", .closed)
        check(.us, "2026-11-02", "10:00", .day)
        check(.us, "2026-12-19", "00:14", .regular)
        check(.us, "2026-12-19", "10:00", .closed)
        check(.us, "2026-12-20", "22:00", .closed)
        check(.us, "2026-12-25", "02:59", .regular)
        check(.us, "2026-12-25", "03:00", .after)
        check(.us, "2026-12-25", "07:00", .closed)
        check(.us, "2026-12-25", "11:11", .closed)
        check(.us, "2026-12-31", "11:11", .day)
        for (time, phase) in [("07:59", Phase.closed), ("08:00", .pre), ("08:50", .closed),
                              ("09:00", .regular), ("11:11", .regular), ("15:29", .regular),
                              ("15:30", .closed), ("15:40", .after), ("20:00", .closed)] {
            check(.korea, winter, time, phase)
        }
        check(.korea, "2026-11-19", "09:30", .closed)
        check(.korea, "2026-12-19", "11:11", .closed)
        check(.korea, "2026-12-25", "11:11", .closed)
        check(.korea, "2026-12-31", "11:11", .closed)
        check(.korea, "2027-01-04", "09:59", .closed)
        check(.korea, "2027-01-04", "10:00", .regular)
        let today = day(.us, winter, "11:11")
        let korean = TradingDay(.us, at: parser.date(from: "2026-12-17T11:11:00+09:00")!, language: .korean)
        precondition(korean.dateLabel == "12월 17일 (목)")
        precondition(korean.time == today.time && korean.slices.map(\.range) == today.slices.map(\.range))
        precondition(korean.sessionHours(korean.slices.last!) == "목 23:30 – 금 06:00 KST")
        precondition(korean.help(korean.current).hasPrefix("데이마켓 · 10:00 – 18:00 KST"))
        precondition(korean.nextSession?.countdown == "6시간 49분 후")
        let weekend = TradingDay(.korea, at: parser.date(from: "2026-12-31T18:00:00+09:00")!, language: .korean)
        precondition(weekend.nextSession?.start == "월 10:00")
        precondition(weekend.nextSession?.countdown == "3일 16시간 후")
        precondition(weekend.explanation(weekend.current).contains("휴장일"))
        precondition(weekend.title(weekend.current) == "휴장")
        let local = TradingDay(.korea, at: korean.midnight, language: .korean)
        precondition(local.slices.map { local.title($0) } ==
                     ["개장 전", "장전 거래", "거래 대기", "정규장", "거래 대기", "장후 거래", "장 마감"])
        precondition(local.help(local.slices[5]).contains("넥스트레이드"))
        let suite = "MarketPair.Language.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(DisplayLanguage.saved(in: defaults) == .english)
        defaults.set("ko", forKey: DisplayLanguage.key)
        precondition(DisplayLanguage.saved(in: UserDefaults(suiteName: suite)!) == .korean)
        defaults.set("unknown", forKey: DisplayLanguage.key)
        precondition(DisplayLanguage.saved(in: defaults) == .english)
        precondition(today.slices.first?.visibleRange == "00:00 – 06:00")
        precondition(today.slices.last?.visibleRange == "23:30 – 24:00")
        precondition(today.sessionHours(today.slices.first!) == "Wed 23:30 – Thu 06:00 KST")
        precondition(today.sessionHours(today.slices.last!) == "Thu 23:30 – Fri 06:00 KST")
        precondition(today.help(today.current).contains("Day Market · 10:00 – 18:00 KST"))
        let dst = day(.us, summer, "05:30")
        precondition(dst.help(dst.current).contains("After Hours · 05:00 – 09:00 KST"))
        let early = day(.us, "2026-12-25", "02:00")
        precondition(early.sessionHours(early.current) == "Thu 23:30 – Fri 03:00 KST")
        let seoul = day(.korea, winter, "08:55")
        precondition(seoul.help(seoul.current).contains("08:50 – 09:00 KST"))
        precondition(seoul.explanation(seoul.current).contains("break"))
        precondition(seoul.help(seoul.slices.first { $0.phase == .after }!).contains("NXT"))
        let closedDay = day(.korea, "2026-12-25", "11:11")
        precondition(closedDay.sessionHours(closedDay.current) == "00:00 – 24:00 KST")
        precondition(closedDay.explanation(closedDay.current).contains("today"))
        precondition(day(.korea, "2026-12-25", "11:11").current.visibleRange == "00:00 – 24:00")
        let noon = day(.us, winter, "11:11").nextSession!
        precondition(noon.phase == .pre && noon.start == "18:00" && noon.countdown == "in 6h 49m")
        let late = day(.us, winter, "23:48").nextSession!
        precondition(late.phase == .after && late.start == "Fri 06:00" && late.countdown == "in 6h 12m")
        let gap = day(.korea, winter, "15:29").nextSession!
        precondition(gap.phase == .after && gap.start == "15:40" && gap.countdown == "in 11m")
        let holiday = day(.korea, "2026-12-31", "18:00").nextSession!
        precondition(holiday.phase == .regular && holiday.start == "Mon 10:00" && holiday.countdown == "in 3d 16h")
        let beforeDST = day(.us, "2026-03-08", "21:00").nextSession!
        precondition(beforeDST.start == "Mon 09:00" && beforeDST.countdown == "in 12h")
        let instant = parser.date(from: "2026-12-17T15:29:39+09:00")!
        let entries = TradingDay.entryDates(from: instant)
        precondition(entries.first == instant && entries.count == 121)
        precondition(TradingDay(.korea, at: entries[1]).time == "15:30 KST")
        precondition(TradingDay(.korea, at: entries[11]).current.phase == .after)
        print("Passed KST, midnight, weekend, DST, holiday, early close and timeline tests.")
    }
}
