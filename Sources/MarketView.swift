import SwiftUI
import WidgetKit

extension Market {
    var accent: Color { self == .us ? Dracula.cyan : Dracula.pink }
}

struct MarketBackground: View {
    var body: some View { Dracula.background }
}

private struct Flag: View {
    let market: Market
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 30, y: size.height / 20)
            func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
                ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
            }
            let red = Color(red: 0.87, green: 0.16, blue: 0.25)
            let blue = Color(red: 0.06, green: 0.23, blue: 0.52)
            box(0, 0, 30, 20, .white)
            if market == .us {
                let stripe = 20.0 / 13
                for n in 0...6 { box(0, Double(n * 2) * stripe, 30, stripe, red) }
                box(0, 0, 13, stripe * 7, blue)
                for row in 0..<5 {
                    for col in 0..<(row % 2 == 0 ? 5 : 4) {
                        box(1.25 + Double(col) * 2.4 + Double(row % 2) * 1.2, 1 + Double(row) * 1.95, 1, 1, .white)
                    }
                }
            } else {
                ctx.translateBy(x: 15, y: 10)
                let angle = atan2(2.0, 3.0)
                ctx.rotate(by: .radians(angle))
                let disc = CGRect(x: -5, y: -5, width: 10, height: 10)
                ctx.fill(Path(ellipseIn: disc), with: .color(blue))
                var top = Path()
                top.addArc(center: .zero, radius: 5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                ctx.fill(top, with: .color(red))
                ctx.fill(Path(ellipseIn: CGRect(x: -5, y: -2.5, width: 5, height: 5)), with: .color(red))
                ctx.fill(Path(ellipseIn: CGRect(x: 0, y: -2.5, width: 5, height: 5)), with: .color(blue))
                for side in [-1.0, 1.0] {
                    for j in 0...2 {
                        let x = side * (8 + Double(j) * 1.45) - 0.48
                        box(x, -2.6, 0.96, 5.2, .black)
                        if side > 0 { box(x, -0.45, 0.96, 0.9, .white) }
                    }
                }
                ctx.rotate(by: .radians(-angle * 2))
                for side in [-1.0, 1.0] {
                    for j in 0...2 {
                        let x = side * (8 + Double(j) * 1.45) - 0.48
                        box(x, -2.6, 0.96, 5.2, .black)
                        if (side > 0) != (j == 1) { box(x, -0.45, 0.96, 0.9, .white) }
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        .frame(width: 22.5, height: 15)
        .accessibilityHidden(true)
    }
}

struct MarketView: View {
    let market: Market
    let layout: CardLayout
    let now: Date
    var language: DisplayLanguage = .english
    private var small: Bool { layout == .small }
    private var full: Bool { layout == .full }

    private func heading(_ day: TradingDay) -> some View {
        HStack(spacing: 8) {
            Flag(market: market)
            Text(verbatim: language.marketName(market))
                .font(Dracula.mono(full ? 16 : 14, .bold))
                .foregroundStyle(market.accent)
                .layoutPriority(1)
            Spacer(minLength: 0)
            if !small {
                Text(verbatim: "// " + day.dateLabel)
                    .font(Dracula.mono(full ? 11.5 : 10.5).italic())
                    .foregroundStyle(Dracula.muted)
            }
        }
    }

    private func clock(_ day: TradingDay) -> some View {
        let time = TradingDay.clock(day.minute)
        return HStack(alignment: .firstTextBaseline, spacing: small ? 4 : 7) {
            HStack(spacing: -1.5) {
                Text(verbatim: String(time.prefix(2)))
                Text(":").foregroundStyle(Dracula.lavender)
                Text(verbatim: String(time.suffix(2)))
            }
            .font(Dracula.mono(full ? 40 : (small ? 30 : 33), .bold))
            Text("KST")
                .font(Dracula.mono(full ? 13 : 11, .semibold))
                .foregroundStyle(Dracula.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: day.time))
    }

    private func phaseInfo(_ day: TradingDay) -> some View {
        let phase = day.current.phase
        return VStack(alignment: small ? .leading : .trailing, spacing: full ? 4 : 2) {
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 1).fill(phase.ink).frame(width: 6, height: 8)
                Text(verbatim: day.title(day.current))
                    .font(Dracula.mono(full ? 12.5 : 11.5, .semibold))
            }
            .foregroundStyle(phase.ink)
            .padding(.horizontal, small ? 0 : 9)
            .frame(height: small ? 16 : (full ? 22 : 19))
            .background(phase.ink.opacity(small ? 0 : 0.11), in: RoundedRectangle(cornerRadius: 6))
            Text(verbatim: phase == .closed ? closedDetail(day) : day.current.range)
                .font(Dracula.mono(full ? 12.5 : 11.5))
                .foregroundStyle(Dracula.foreground)
        }
        #if !WIDGET
        .contentShape(Rectangle())
        .help(day.help(day.current))
        #endif
    }

    private func closedDetail(_ day: TradingDay) -> String {
        if small, let next = day.nextSession { return language.text("Opens " + next.start, next.start + " 시작") }
        if day.slices.count == 1 { return language.text("No sessions today", "오늘은 휴장") }
        if day.current.start == 0 { return language.text("Before trading", "거래 시작 전") }
        return day.current.end == 1440 ? language.text("Done for today", "오늘 거래 종료") : language.text("Session break", "거래 휴식 시간")
    }

    private func upcoming(_ next: UpcomingSession) -> some View {
        HStack(spacing: 5) {
            Text(verbatim: language.text("Next", "다음")).foregroundStyle(Dracula.muted)
            Text(verbatim: language.phase(next.phase, for: market)).fontWeight(.bold).foregroundStyle(next.phase.ink)
            Spacer(minLength: 3)
            Text(verbatim: next.start).fontWeight(.bold)
            Text("·").foregroundStyle(Dracula.comment)
            Text(verbatim: next.countdown).foregroundStyle(Dracula.muted)
        }
        .font(Dracula.mono(full ? 12 : 11.5))
        .accessibilityElement(children: .combine)
        #if !WIDGET
        .contentShape(Rectangle())
        .help(language.fullName(next.phase, for: market) + " · " + next.start + " KST\n" + language.explanation(next.phase, for: market))
        #endif
    }

    var body: some View {
        let day = TradingDay(market, at: now, language: language)
        VStack(alignment: .leading, spacing: 0) {
            heading(day)
            Spacer(minLength: 2)
            if small {
                clock(day)
                Spacer(minLength: 1)
                phaseInfo(day)
            } else {
                HStack(alignment: .center, spacing: 8) {
                    clock(day)
                    Spacer(minLength: 2)
                    phaseInfo(day)
                }
            }
            Spacer(minLength: 3)
            DayBar(day: day, layout: layout)
            if !small, let next = day.nextSession {
                Spacer(minLength: 2)
                Rectangle().fill(Dracula.selection).frame(height: 0.7)
                Spacer(minLength: 2)
                upcoming(next)
            }
        }
        .padding(.horizontal, full ? 17 : (small ? 13 : 14))
        .padding(.vertical, full ? 14 : (small ? 13 : 10))
        .foregroundStyle(Dracula.foreground)
        .lineLimit(1)
        .minimumScaleFactor(0.78)
        .environment(\.locale, language.locale)
    }
}
