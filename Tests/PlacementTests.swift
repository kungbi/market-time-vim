import AppKit

@main struct PlacementTests {
    static func main() {
        let suite = "MarketPair.Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let size = NSSize(width: 356, height: 198)
        func placement(_ market: Market = .us) -> CardPlacement {
            CardPlacement(market: market, size: size, defaults: defaults)
        }
        func display(_ id: String, x: CGFloat = 0, y: CGFloat = 0, width: CGFloat = 2560,
                     height: CGFloat = 1440, menu: CGFloat = 24) -> CardDisplay {
            CardDisplay(id: id, frame: NSRect(x: x, y: y, width: width, height: height),
                        visible: NSRect(x: x, y: y, width: width, height: height - menu))
        }
        let main = display("main")
        let top = display("top", y: 1440)
        let left = display("left", x: -2560)
        let three = [main, top, left]
        let us = placement()
        let korea = placement(.korea)
        let usOrigin = NSPoint(x: 1740, y: 2652)
        let krOrigin = NSPoint(x: 2133, y: 2649)
        defaults.set(NSStringFromPoint(usOrigin), forKey: "position.us")
        defaults.set(NSStringFromPoint(krOrigin), forKey: "position.korea")

        // Upgrading with displays offline must not discard the legacy coordinates.
        precondition(us.origin(on: []) == nil)
        precondition(us.origin(on: [main]) == NSPoint(x: 18, y: 1200))
        precondition(defaults.string(forKey: "position.us") != nil)
        precondition(us.origin(on: three) == usOrigin && korea.origin(on: three) == krOrigin)
        precondition(defaults.string(forKey: "position.us") == nil)

        // Automatic fallback through multiple display events must never change storage.
        let before = defaults.data(forKey: "placements.us")!
        for setup in [[main, left], [main], [main, left]] {
            let fallback = us.origin(on: setup)!
            let other = korea.origin(on: setup)!
            precondition(main.visible.contains(NSRect(origin: fallback, size: size)))
            precondition(other.y == fallback.y - size.height - 14)
            precondition(defaults.data(forKey: "placements.us") == before)
        }
        precondition(placement().origin(on: [main, left, top]) == usOrigin)
        precondition(korea.origin(on: three) == krOrigin)

        // A manual move on one display stays local to that setup, even after a relaunch.
        let solo = NSPoint(x: 125, y: 435)
        precondition(us.remember(solo, on: [main]))
        precondition(placement().origin(on: [main]) == solo)
        precondition(placement().origin(on: three) == usOrigin)
        precondition(korea.origin(on: three) == krOrigin)

        // Changing the main display and rearranging screens keeps the same physical target.
        let rearranged = [display("left"), display("main", x: 2560), display("top", x: -2560)]
        precondition(us.origin(on: rearranged) == NSPoint(x: -820, y: 1212))
        precondition(korea.origin(on: rearranged) == NSPoint(x: -427, y: 1209))
        let smaller = display("top", y: 1440, width: 1440, height: 900, menu: 36)
        precondition(us.origin(on: [main, smaller, left]) == NSPoint(x: 1084, y: 2106))
        precondition(us.origin(on: three) == usOrigin)

        // Two cards may live on different screens. Reset touches only the active layout.
        let newKR = NSPoint(x: -2460, y: 700)
        precondition(korea.remember(newKR, on: three))
        precondition(korea.origin(on: [main, left]) == newKR)
        precondition(us.origin(on: [main], reset: true) == NSPoint(x: 18, y: 1200))
        precondition(us.origin(on: three) == usOrigin && korea.origin(on: three) == newKR)
        precondition(!us.remember(NSPoint(x: 5000, y: 5000), on: three))
        precondition(us.origin(on: three) == usOrigin)
        print("Passed display migration, 3 → 1 → 3, staged reconnect, per-layout drag, rearrangement, scaling and reset.")
    }
}
