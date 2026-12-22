import AppKit

struct CardDisplay: Equatable {
    let id: String
    let frame: NSRect
    let visible: NSRect

    @MainActor static var current: [Self] {
        NSScreen.screens.map { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let uuid = number.flatMap { CGDisplayCreateUUIDFromDisplayID($0.uint32Value)?.takeRetainedValue() }
            let id = uuid.map { CFUUIDCreateString(nil, $0) as String }
                ?? number?.stringValue ?? screen.localizedName
            return Self(id: id, frame: screen.frame, visible: screen.visibleFrame)
        }
    }

    func fit(_ origin: NSPoint, size: NSSize) -> NSPoint {
        NSPoint(x: max(visible.minX, min(origin.x, visible.maxX - size.width)),
                y: max(visible.minY, min(origin.y, visible.maxY - size.height)))
    }
}

/// Each clock remembers intentional moves separately for each set of displays.
/// Coordinates are measured from the display's top left in AppKit points.
struct CardPlacement {
    private struct Location: Codable {
        let layout: [String]
        let display: String
        let left: CGFloat
        let top: CGFloat
    }

    let market: Market
    let size: NSSize
    let defaults: UserDefaults

    init(market: Market, size: NSSize, defaults: UserDefaults = .standard) {
        self.market = market
        self.size = size
        self.defaults = defaults
    }

    private var key: String { "placements.\(market.rawValue)" }
    private var legacyKey: String { "position.\(market.rawValue)" }
    private var locations: [Location] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([Location].self, from: data)) ?? []
    }

    @discardableResult
    func remember(_ origin: NSPoint, on displays: [CardDisplay]) -> Bool {
        let rect = NSRect(origin: origin, size: size)
        func area(_ display: CardDisplay) -> CGFloat {
            let part = display.frame.intersection(rect)
            return part.width * part.height
        }
        guard let screen = displays.max(by: { area($0) < area($1) }), area(screen) > 0 else { return false }
        let layout = displays.map(\.id).sorted()
        let location = Location(layout: layout, display: screen.id, left: rect.minX - screen.frame.minX,
                                top: screen.frame.maxY - rect.maxY)
        let updated = [location] + locations.filter { $0.layout != layout }
        guard let data = try? JSONEncoder().encode(updated) else { return false }
        defaults.set(data, forKey: key)
        return true
    }

    func origin(on displays: [CardDisplay], reset: Bool = false) -> NSPoint? {
        guard let main = displays.first else { return nil }
        let offset = market == .us ? 0 : size.height + 14
        let fallback = main.fit(NSPoint(x: main.visible.minX + 18,
                                        y: main.visible.maxY - 18 - offset - size.height), size: size)
        if reset {
            remember(fallback, on: displays)
            return fallback
        }

        // Leave an off-screen pre-1.5 position intact until its monitor reconnects.
        let layout = displays.map(\.id).sorted()
        if let legacy = defaults.string(forKey: legacyKey),
           !locations.contains(where: { $0.layout == layout }),
           remember(NSPointFromString(legacy), on: displays) {
            defaults.removeObject(forKey: legacyKey)
        }

        let saved = locations
        let match = saved.first { $0.layout == layout } ?? saved.first { layout.contains($0.display) }
        guard let match, let screen = displays.first(where: { $0.id == match.display }) else {
            return fallback
        }
        let point = NSPoint(x: screen.frame.minX + match.left, y: screen.frame.maxY - match.top - size.height)
        return screen.fit(point, size: size)
    }
}
