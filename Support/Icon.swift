import SwiftUI
import AppKit

struct Mark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 190, style: .continuous)
                .fill(Dracula.background)
                .overlay(RoundedRectangle(cornerRadius: 190, style: .continuous)
                    .strokeBorder(Dracula.selection, lineWidth: 12))
            MarketMark().frame(width: 784, height: 588)
        }.frame(width: 824, height: 824).frame(width: 1024, height: 1024)
    }
}

@main struct MakeIcon {
    static func chunk(_ name: String, _ payload: Data) -> Data {
        let size = UInt32(payload.count + 8).bigEndian
        return Data(name.utf8) + withUnsafeBytes(of: size) { Data($0) } + payload
    }

    @MainActor static func main() throws {
        let sizes = [("icp4", 16), ("icp5", 32), ("icp6", 64), ("ic07", 128),
                     ("ic08", 256), ("ic09", 512), ("ic10", 1024), ("ic11", 32),
                     ("ic12", 64), ("ic13", 256), ("ic14", 512)]
        var payload = Data()
        for (type, pixels) in sizes {
            let renderer = ImageRenderer(content: Mark())
            renderer.scale = CGFloat(pixels) / 1024
            let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
            let png = bitmap.representation(using: .png, properties: [:])!
            payload += chunk(type, png)
        }
        try chunk("icns", payload).write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
