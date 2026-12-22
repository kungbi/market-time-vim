import SwiftUI
import AppKit

// A pair of session tracks intersected by the same white time marker.
// The status item and Finder icon both use this 24 × 18 point grid.
struct MarketMark: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 24, y: size.height / 18)
            func block(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
                       _ radius: CGFloat, _ color: Color) {
                let rect = CGRect(x: x, y: y, width: width, height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
            }
            block(0, 0, 24, 18, 4.5, Dracula.background)
            block(2, 5.5, 8, 3, 1.2, Dracula.cyan)
            block(14, 5.5, 6, 3, 1.2, Dracula.purple)
            block(4, 10.5, 6, 3, 1.2, Dracula.purple)
            block(14, 10.5, 8, 3, 1.2, Dracula.pink)
            block(11.25, 3.5, 1.5, 12.5, 0.75, Dracula.foreground)
            var arrow = Path()
            arrow.addLines([CGPoint(x: 9.5, y: 2), CGPoint(x: 14.5, y: 2), CGPoint(x: 12, y: 5.5)])
            arrow.closeSubpath()
            context.fill(arrow, with: .color(Dracula.foreground))
        }
    }

    @MainActor static func statusImage() -> NSImage {
        let size = NSSize(width: 24, height: 18)
        let image = NSImage(size: size)
        for scale: CGFloat in [1, 2] {
            let renderer = ImageRenderer(content: MarketMark().frame(width: size.width, height: size.height))
            renderer.scale = scale
            if let cg = renderer.cgImage {
                let bitmap = NSBitmapImageRep(cgImage: cg)
                bitmap.size = size
                image.addRepresentation(bitmap)
            }
        }
        image.isTemplate = false
        image.accessibilityDescription = "Market Time Vim trading hours"
        return image
    }
}
