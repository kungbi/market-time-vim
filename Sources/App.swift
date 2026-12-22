import AppKit
import SwiftUI
import WidgetKit
import ServiceManagement

@MainActor
private final class DesktopCard: NSPanel {
    let market: Market
    private let host: NSHostingView<DesktopFace>
    private let placement: CardPlacement
    private var drag: Task<Void, Never>?
    static let dimensions = ClockCard.size
    var controls: (() -> NSMenu)?

    init(market: Market) {
        self.market = market
        placement = CardPlacement(market: market, size: Self.dimensions)
        host = NSHostingView(rootView: DesktopFace(market: market))
        super.init(contentRect: NSRect(origin: .zero, size: Self.dimensions),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = DisplayLanguage.saved().marketName(market)
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isOpaque = false
        hasShadow = true
        backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isMovableByWindowBackground = true
        contentView = host
        acceptsMouseMovedEvents = true
        restoreLaunchPosition()
        position()
    }

    // An update can pass the old window's top-left point in screen coordinates
    // to preserve the user's placement even when the card height changes.
    private func restoreLaunchPosition() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let screen = NSScreen.screens.first,
              let flag = arguments.firstIndex(of: "--" + market.rawValue + "-top-left"),
              arguments.count > flag + 2,
              let x = Double(arguments[flag + 1]), let y = Double(arguments[flag + 2]),
              x.isFinite, y.isFinite else { return }
        let origin = NSPoint(x: x, y: screen.frame.maxY - y - Self.dimensions.height)
        placement.remember(origin, on: CardDisplay.current)
    }

    func position(reset: Bool = false) {
        if reset { cancelDrag() }
        guard drag == nil, let origin = placement.origin(on: CardDisplay.current, reset: reset) else { return }
        setFrameOrigin(origin)
    }

    func cancelDrag() {
        drag?.cancel()
        drag = nil
    }

    private func moveCard(with event: NSEvent) {
        cancelDrag()
        let start = frame.origin
        let displays = CardDisplay.current
        performDrag(with: event)
        // The window server can consume mouseUp. Only save after an explicit drag,
        // never in windowDidMove, which also fires when macOS relocates a panel.
        drag = Task { [weak self] in
            repeat {
                do { try await Task.sleep(for: .milliseconds(60)) } catch { return }
            } while NSEvent.pressedMouseButtons & 1 != 0
            guard let self, !Task.isCancelled else { return }
            self.drag = nil
            guard self.frame.origin != start, displays == CardDisplay.current else { return }
            self.placement.remember(self.frame.origin, on: displays)
        }
    }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .rightMouseDown,
             .leftMouseDown where event.modifierFlags.contains(.control):
            if let menu = controls?() { NSMenu.popUpContextMenu(menu, with: event, for: host) }
        case .leftMouseDown:
            moveCard(with: event)
        default: super.sendEvent(event)
        }
    }
}

private struct DesktopFace: View {
    let market: Market
    @AppStorage(DisplayLanguage.key) private var language: DisplayLanguage = .english
    var body: some View {
        TimelineView(.everyMinute) { context in
            ClockCard(market: market, date: context.date, language: language)
                .overlay(alignment: .top) {
                    Color.clear.frame(height: 36).contentShape(Rectangle())
                        .help(language.text("Drag to move · Right-click for today's hours", "드래그로 이동 · 우클릭으로 오늘의 거래 시간 보기"))
                }
        }
    }
}

@main
@MainActor
final class MarketPair: NSObject, NSApplicationDelegate, NSMenuDelegate, NSPopoverDelegate {
    private var status: NSStatusItem!
    private let popover = NSPopover()
    private var outsideClickMonitor: Any?
    private let updates = Updates()
    private var cards = [Market: DesktopCard]()
    private var pendingRestore: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    static func main() {
        let app = NSApplication.shared
        let delegate = MarketPair()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        status.button?.image = MarketMark.statusImage()
        status.button?.imageScaling = .scaleNone
        status.button?.toolTip = "Market Time Vim"
        status.button?.target = self
        status.button?.action = #selector(togglePanel(_:))
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = false
        for market in Market.allCases {
            let card = DesktopCard(market: market)
            card.controls = { [weak self] in self?.makeMenu() ?? NSMenu() }
            cards[market] = card
        }
        applyVisibility()
        updates.start()
        if defaults.integer(forKey: "lastWidgetBuild") < 8 {
            WidgetCenter.shared.reloadAllTimelines()
            defaults.set(8, forKey: "lastWidgetBuild")
        }
        if CommandLine.arguments.contains("--show-panel") {
            DispatchQueue.main.async { [weak self] in
                guard let self, let button = self.status.button else { return }
                self.togglePanel(button)
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(screensChanged),
                                                              name: name, object: nil)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !popover.isShown, let button = status.button { togglePanel(button) }
        return true
    }

    @objc private func togglePanel(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }

        // A fresh root starts on both clocks even if the previous panel
        // was dismissed while the user was looking at Settings.
        let commands = PanelCommands(
            updates: updates,
            checkForUpdates: { [weak self] in self?.checkForUpdates() },
            updateDesktop: { [weak self] in self?.applyVisibility() },
            resetPositions: { [weak self] in self?.resetPositions() },
            loginEnabled: { SMAppService.mainApp.status == .enabled },
            toggleLogin: { [weak self] in self?.toggleLogin() },
            quit: { [weak self] in self?.quit() }
        )
        let controller = NSHostingController(rootView: MenuPanel(commands: commands))
        controller.preferredContentSize = PanelPage.size
        popover.contentViewController = controller
        popover.contentSize = PanelPage.size
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        sender.highlight(popover.isShown)
    }

    func popoverDidShow(_ notification: Notification) {
        // A desktop click may leave the active app unchanged. Supplement
        // .transient for clicks delivered to Finder or another process.
        guard outsideClickMonitor == nil else { return }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            self?.popover.performClose(nil)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        status.button?.highlight(false)
        popover.contentViewController = nil
    }

    private func applyVisibility() {
        for (market, card) in cards {
            card.title = DisplayLanguage.saved().marketName(market)
            card.level = defaults.bool(forKey: "floating") ? .floating : .init(rawValue: NSWindow.Level.normal.rawValue - 1)
            if defaults.bool(forKey: "hidden.\(market.rawValue)") { card.orderOut(nil) }
            else { card.orderFrontRegardless() }
        }
    }

    @objc private func screensChanged() {
        // Docks may reconnect displays in stages. Wait for AppKit's automatic moves.
        for card in cards.values { card.cancelDrag() }
        pendingRestore?.cancel()
        pendingRestore = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            guard let self, !Task.isCancelled else { return }
            for card in self.cards.values { card.position() }
        }
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu(title: "Market Time Vim")
        menu.delegate = self
        menuNeedsUpdate(menu)
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func item(_ title: String, _ action: Selector?, key: String = "", checked: Bool = false) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.target = self
            item.state = checked ? .on : .off
            return item
        }
        _ = item("Market Time Vim", nil)
        let language = DisplayLanguage.saved()
        let schedule = NSMenu(title: language.today)
        for market in Market.allCases {
            schedule.addItem(withTitle: language.marketName(market) + " · KST", action: nil, keyEquivalent: "")
            let day = TradingDay(market, at: Date(), language: language)
            for session in day.slices {
                let line = "  " + session.visibleRange + "   " + day.title(session)
                schedule.addItem(withTitle: line, action: nil, keyEquivalent: "")
            }
            if market == .us { schedule.addItem(.separator()) }
        }
        schedule.addItem(.separator())
        schedule.addItem(withTitle: language.extendedHours, action: nil, keyEquivalent: "")
        item(language.today, nil).submenu = schedule
        menu.addItem(.separator())
        for market in Market.allCases {
            item(language.show(market), #selector(toggleCard(_:)),
                 checked: !defaults.bool(forKey: "hidden.\(market.rawValue)")).representedObject = market.rawValue
        }
        _ = item(language.floating, #selector(toggleFloating), checked: defaults.bool(forKey: "floating"))
        _ = item(language.reset, #selector(resetPositions))
        let languages = NSMenu(title: language.text("Language", "언어"))
        for option in DisplayLanguage.allCases {
            let choice = languages.addItem(withTitle: option.name, action: #selector(changeLanguage(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = option.rawValue
            choice.state = option == language ? .on : .off
        }
        item(languages.title, nil).submenu = languages
        _ = item(language.login, #selector(toggleLogin), checked: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        _ = item(language.checkUpdates, #selector(checkForUpdates))
        _ = item(language.quit, #selector(quit), key: "q")
    }

    @objc private func checkForUpdates() {
        popover.performClose(nil)
        updates.check()
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action != #selector(checkForUpdates) || updates.canCheck
    }

    @objc private func changeLanguage(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let language = DisplayLanguage(rawValue: raw) else { return }
        defaults.set(language.rawValue, forKey: DisplayLanguage.key)
        applyVisibility()
    }

    @objc private func toggleCard(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, Market(rawValue: raw) != nil else { return }
        defaults.set(item.state == .on, forKey: "hidden.\(raw)")
        applyVisibility()
    }

    @objc private func resetPositions() {
        for card in cards.values { card.position(reset: true) }
    }

    @objc private func toggleFloating() {
        defaults.set(!defaults.bool(forKey: "floating"), forKey: "floating")
        applyVisibility()
    }

    @objc private func toggleLogin() {
        do {
            let app = SMAppService.mainApp
            if app.status == .enabled { try app.unregister() }
            else if app.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            else { try app.register() }
        } catch {
            let alert = NSAlert()
            alert.messageText = DisplayLanguage.saved().text("Couldn’t change Open at Login", "로그인 시 열기 설정을 변경할 수 없습니다.")
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
