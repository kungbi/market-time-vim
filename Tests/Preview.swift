import SwiftUI
import AppKit

@main struct Preview {
    // Exercise the actual tracking view with local AppKit events. The user's pointer
    // and the running Market Time Vim instance are never touched by the test.
    @MainActor static func checkHover(_ market: Market, date: Date, language: DisplayLanguage) throws {
        let card = ClockCard(market: market, date: date, language: language)
        let host = NSHostingView(rootView: card)
        host.frame = NSRect(origin: .zero, size: ClockCard.size)
        func snapshot(after delay: TimeInterval = 0.06) -> Data {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: delay))
            host.layoutSubtreeIfNeeded()
            let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return bitmap.representation(using: .png, properties: [:])!
        }
        func find(_ view: NSView) -> SessionPointer.Tracker? {
            if let tracker = view as? SessionPointer.Tracker { return tracker }
            return view.subviews.lazy.compactMap(find).first
        }
        let idle = snapshot()
        guard let tracker = find(host) else { preconditionFailure("Missing timeline tracker") }
        let track = tracker.convert(tracker.bounds, to: host)
        precondition(track.width > 0 && track.height > 0)
        precondition(tracker.hitTest(.zero) == nil, "Tracker must pass clicks to the desktop")
        func event(_ minute: CGFloat) -> NSEvent {
            let local = NSPoint(x: track.width * minute / 1440, y: track.height / 2)
            return NSEvent.mouseEvent(with: .mouseMoved, location: tracker.convert(local, to: nil),
                modifierFlags: [], timestamp: 1, windowNumber: 0, context: nil,
                eventNumber: 0, clickCount: 0, pressure: 0)!
        }
        let day = TradingDay(market, at: date, language: language)
        let first = day.slices.first!
        tracker.mouseEntered(with: event(CGFloat(first.upper) / 2))
        let hovered = snapshot(after: 0.35)
        precondition(hovered != idle)
        let slice = day.slices.first { $0.phase == .after } ?? day.slices.last!
        let move = event(CGFloat(slice.lower + slice.upper) / 2)
        tracker.mouseMoved(with: move)
        if slice.lower != first.lower { precondition(snapshot() != hovered) }
        tracker.mouseExited(with: move)
        precondition(snapshot() == idle, "Exiting the bar must restore the clock")
        try render(card.overlay(alignment: .topLeading) {
            SessionTooltip(day: day, slice: slice)
                .frame(width: track.width, height: track.height)
                .offset(x: track.minX, y: track.minY)
        }, to: "Hover-" + market.rawValue + language.text("", "-ko"))
    }

    @MainActor static func render(_ view: some View, to name: String) throws {
        // Static exports have no pointer. ImageRenderer cannot draw AppKit tracking views.
        let renderer = ImageRenderer(content: view.environment(\.sessionHoverEnabled, false))
        renderer.scale = 2
        guard let cg = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: URL(fileURLWithPath: ".build/" + name + ".png"))
    }

    @MainActor static func main() throws {
        let timestamp = CommandLine.arguments.dropFirst().first ?? "2026-12-17T02:11:00Z"
        guard let at = ISO8601DateFormatter().date(from: timestamp) else { throw CocoaError(.formatting) }
        for language in DisplayLanguage.allCases { try checkLayouts(at: at, language: language) }
        print("Passed English and Korean layouts, hover entry, changes between sessions, exit and click-through tests.")
    }

    @MainActor static func checkLayouts(at: Date, language: DisplayLanguage) throws {
        let suffix = language.text("", "-ko")
        func card(_ market: Market, _ layout: CardLayout) -> some View {
            MarketView(market: market, layout: layout, now: at, language: language)
                .frame(width: layout == .full ? 356 : (layout == .medium ? 338 : 158),
                       height: layout == .full ? 198 : 158)
                .background(MarketBackground())
                .clipShape(RoundedRectangle(cornerRadius: layout == .full ? 17 : 22, style: .continuous))
        }
        let cards = VStack(spacing: 14) {
            ForEach(Market.allCases, id: \.self) { market in
                HStack(spacing: 14) {
                    card(market, .full)
                    card(market, .medium)
                    card(market, .small)
                }
            }
        }.padding(22).background(Color(white: 0.88))
        let status = MarketMark.statusImage()
        precondition(status.representations.count == 2 && !status.isTemplate)
        precondition(Set(status.representations.map { $0.pixelsWide }) == [24, 48])
        try render(Image(nsImage: status).frame(width: 24, height: 18), to: "StatusIcon")
        try render(HStack(spacing: 0) {
            ForEach([Color.white, Dracula.black, Color.blue], id: \.self) { color in
                MarketMark().frame(width: 24, height: 18)
                    .frame(width: 48, height: 30).background(color)
            }
        }, to: "MenuBar")
        let noActions = PanelCommands(updates: Updates(), checkForUpdates: {}, updateDesktop: {}, resetPositions: {}, loginEnabled: { false },
                                       toggleLogin: {}, quit: {})
        for (page, name) in [(MenuPanel.Page.clocks, "Menu"), (.hours, "Today")] {
            let screen = PanelPage(date: at, page: .constant(page), commands: noActions, language: .constant(language))
                .background(Dracula.black)
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            try render(screen, to: name + suffix)
        }
        // Native macOS switch controls require an AppKit drawing surface.
        // Exercise them in an isolated preferences suite with no live app actions.
        let suite = "local.marketpair.preview." + UUID().uuidString
        let store = UserDefaults(suiteName: suite)!
        defer { store.removePersistentDomain(forName: suite) }
        store.set(true, forKey: "floating")
        let settings = PanelPage(date: at, page: .constant(.settings), commands: noActions, language: .constant(language))
            .defaultAppStorage(store)
            .environment(\.colorScheme, .dark)
            .background(Dracula.black)
        let host = NSHostingView(rootView: settings)
        host.frame = NSRect(origin: .zero, size: PanelPage.size)
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
            throw CocoaError(.fileWriteUnknown)
        }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let output = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try output.write(to: URL(fileURLWithPath: ".build/Settings" + suffix + ".png"))
        try render(cards, to: "Preview" + suffix)
        try render(card(.us, .full), to: "US-Market" + suffix)
        try render(card(.korea, .full), to: "Korea-Market" + suffix)
        for market in Market.allCases { try checkHover(market, date: at, language: language) }

    }
}
