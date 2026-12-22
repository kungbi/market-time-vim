import AppKit
import SwiftUI

// Desktop panels never become key. Keep tracking when a different app is active,
// without taking mouse clicks away from window dragging or the context menu.
struct SessionPointer: NSViewRepresentable {
    let changed: (Int?) -> Void

    final class Tracker: NSView {
        var changed: ((Int?) -> Void)?

        override init(frame: NSRect) {
            super.init(frame: frame)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [
                .activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved
            ], owner: self, userInfo: nil))
        }

        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
        override func mouseExited(with event: NSEvent) { changed?(nil) }
        override func mouseMoved(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard bounds.contains(point), bounds.width > 0 else { changed?(nil); return }
            changed?(min(1439, Int((point.x - bounds.minX) * 1440 / bounds.width)))
        }
    }

    func makeNSView(context: Context) -> Tracker { Tracker(frame: .zero) }
    func updateNSView(_ view: Tracker, context: Context) { view.changed = changed }
}

private enum SessionHoverKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var sessionHoverEnabled: Bool {
        get { self[SessionHoverKey.self] }
        set { self[SessionHoverKey.self] = newValue }
    }
}

struct SessionHover: View {
    let day: TradingDay
    @Environment(\.sessionHoverEnabled) private var enabled
    @State private var minute: Int?
    @State private var visible = false

    var body: some View {
        if enabled {
            SessionPointer { minute = $0 }
                .task(id: minute != nil) {
                    guard minute != nil else { visible = false; return }
                    // Delay entry, then update immediately as the pointer crosses sessions.
                    do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
                    if !Task.isCancelled { visible = true }
                }
                .overlay {
                    if visible, let minute,
                       let slice = day.slices.first(where: { $0.lower <= minute && minute < $0.upper }) {
                        SessionTooltip(day: day, slice: slice).allowsHitTesting(false)
                    }
                }
        }
    }
}

struct SessionTooltip: View {
    let day: TradingDay
    let slice: SessionSlice

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 1440
            // Use the clock's space above the track. Keep the time pointer unobstructed.
            bubble.offset(y: -66)
            Capsule().fill(slice.phase.ink)
                .frame(width: unit * CGFloat(slice.upper - slice.lower), height: 2)
                .offset(x: unit * CGFloat(slice.lower), y: proxy.size.height + 2)
        }
    }

    private var bubble: some View {
        let color = slice.phase.ink
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: 6, height: 9)
                Text(verbatim: day.title(slice, style: .full))
                    .font(Dracula.mono(12.5, .bold))
                    .foregroundStyle(color)
                Spacer(minLength: 3)
                Text(verbatim: day.sessionHours(slice))
                    .font(Dracula.mono(11.5, .semibold))
            }
            Text(verbatim: day.explanation(slice))
                .font(.system(size: 12.5, weight: .medium))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .foregroundStyle(Dracula.foreground)
        .padding(.horizontal, 11)
        .frame(maxWidth: .infinity)
        .frame(height: 53)
        .background(Dracula.surface, in: RoundedRectangle(cornerRadius: 9))
        .background(Dracula.background)
        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(color.opacity(0.55), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: day.help(slice)))
    }
}
