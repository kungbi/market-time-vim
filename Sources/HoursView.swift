import SwiftUI

enum CardLayout {
    case small, medium, full
}

extension Phase {
    var ink: Color {
        switch self {
        case .regular: return Dracula.green
        case .after: return Dracula.lavender
        case .day: return Dracula.cyan
        case .pre: return Dracula.orange
        case .closed: return Dracula.muted
        }
    }

    var fill: Color { self == .closed ? Dracula.selection : ink }
    var label: Color { self == .closed ? Dracula.foreground : Dracula.black }
}

struct DayBar: View {
    let day: TradingDay
    let layout: CardLayout
    private var small: Bool { layout == .small }
    private var full: Bool { layout == .full }
    private var trackTop: CGFloat { small ? 6 : (full ? 10 : 8) }
    private var trackHeight: CGFloat { small ? 11 : (full ? 30 : 24) }

    var body: some View {
        Canvas { ctx, size in
            let top = trackTop
            let height = trackHeight
            let bottom = top + height
            let width = size.width
            func x(_ minutes: Int) -> CGFloat { width * CGFloat(minutes) / 1440 }
            let marker = min(width - 0.7, max(0.7, x(day.minute)))
            let bar = CGRect(x: 0, y: top, width: width, height: height)
            var track = ctx
            track.clip(to: Path(roundedRect: bar, cornerRadius: full ? 6 : 3))
            var throughText = false
            for slice in day.slices {
                let left = x(slice.lower)
                let right = x(slice.upper)
                let mid = (left + right) / 2
                let rect = CGRect(x: left, y: top, width: right - left, height: height)
                track.fill(Path(rect), with: .color(slice.phase.fill))
                if small { continue }
                let color = slice.phase.label
                let label = Text(verbatim: day.title(slice, style: .short))
                    .font(Dracula.mono(full ? 12 : 11, .bold))
                    .foregroundStyle(color)
                let text = ctx.resolve(label)
                let labelWidth = text.measure(in: size).width
                if labelWidth + 5 <= right - left {
                    // Keep the marker's two tips visible when it crosses a label.
                    if abs(marker - mid) < labelWidth / 2 + 2 { throughText = true }
                    track.draw(text, at: CGPoint(x: mid, y: rect.midY))
                }
            }

            let extent: CGFloat = small ? 3.5 : (full ? 5 : 4)
            let arrowX = min(width - extent, max(extent, marker))
            var pointer = Path()
            pointer.move(to: CGPoint(x: arrowX - extent, y: 0))
            pointer.addLine(to: CGPoint(x: arrowX + extent, y: 0))
            pointer.addLine(to: CGPoint(x: marker, y: top + 1))
            pointer.closeSubpath()
            ctx.fill(pointer, with: .color(Dracula.foreground))

            var guide = Path()
            guide.move(to: CGPoint(x: marker, y: top))
            if throughText {
                guide.addLine(to: CGPoint(x: marker, y: top + (full ? 6 : 4)))
                guide.move(to: CGPoint(x: marker, y: bottom - (full ? 6 : 4)))
            }
            guide.addLine(to: CGPoint(x: marker, y: bottom + (small ? 1 : 2)))
            // Switch to dark ink over light session stripes.
            let cursor = day.current.phase == .closed ? Dracula.foreground : Dracula.background
            ctx.stroke(guide, with: .color(cursor), style: StrokeStyle(
                lineWidth: full ? 1.8 : 1.5, dash: throughText || small ? [] : [3, 2]))

            guard !small else { return }
            // Reserve space for 00 and 24. Suppress colliding labels on narrow
            // sessions without widening those sessions or changing their times.
            func tick(_ title: String) -> GraphicsContext.ResolvedText {
                ctx.resolve(Text(verbatim: title)
                    .font(Dracula.mono(full ? 11 : 10, .semibold))
                    .foregroundStyle(Dracula.muted))
            }
            let axis = size.height - (full ? 6 : 5)
            ctx.draw(tick("00"), at: CGPoint(x: 0, y: axis), anchor: .leading)
            ctx.draw(tick("24"), at: CGPoint(x: width, y: axis), anchor: .trailing)
            var end: CGFloat = 14
            let boundaries = day.slices.count == 1 ? [360, 720, 1080] : day.slices.dropFirst().map(\.lower)
            for minute in boundaries {
                let time = TradingDay.clock(minute)
                let text = tick(minute % 60 == 0 ? String(time.prefix(2)) : time)
                let half = text.measure(in: size).width / 2
                let center = x(minute)
                if center - half >= end + 3 && center + half <= width - 17 {
                    ctx.draw(text, at: CGPoint(x: center, y: axis))
                    end = center + half
                }
            }
        }
        .frame(height: small ? 19 : (full ? 58 : 48))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: day.language.text("Trading hours in KST", "한국 시간 기준 거래 시간")))
        .accessibilityValue(Text(verbatim: day.slices.map { day.title($0) + " " + $0.visibleRange }
            .joined(separator: ", ")))
        #if !WIDGET
        .overlay(alignment: .top) {
            if full {
                SessionHover(day: day)
                    .frame(height: trackHeight)
                    .padding(.top, trackTop)
            }
        }
        #endif
    }
}
