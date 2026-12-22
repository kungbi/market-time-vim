import Foundation
import CryptoKit

// Verify the signed package against the public key shipped in the app.
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let feed = try XMLDocument(contentsOf: dir.appendingPathComponent("appcast.xml"))
let info = try PropertyListSerialization.propertyList(
    from: Data(contentsOf: URL(fileURLWithPath: "Support/App.plist")), format: nil) as! [String: Any]
func value(_ path: String) throws -> String {
    let nodes = try feed.nodes(forXPath: path)
    guard nodes.count == 1, let text = nodes.first?.stringValue else { throw CocoaError(.fileReadCorruptFile) }
    return text
}
func verify() throws {
    let channel = "/rss/channel"
    let item = channel + "/item"
    let enclosure = item + "/enclosure"
    let version = info["CFBundleShortVersionString"] as! String
    let build = info["CFBundleVersion"] as! String
    let data = try Data(contentsOf: dir.appendingPathComponent("Market-Pair.zip"))
    let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation:
        Data(base64Encoded: info["SUPublicEDKey"] as! String)!)
    guard try value(channel + "/sparkle:bundleIdentifier") == info["CFBundleIdentifier"] as? String,
          try value(item + "/sparkle:version") == build,
          try value(item + "/sparkle:shortVersionString") == version,
          try value(enclosure + "/@url") == "https://github.com/kungbi/market-time-vim/releases/download/v\(version)/Market-Pair.zip",
          try value(enclosure + "/@length") == String(data.count),
          let signature = Data(base64Encoded: try value(enclosure + "/@sparkle:edSignature")),
          publicKey.isValidSignature(signature, for: data) else { throw CocoaError(.fileReadCorruptFile) }
}
do {
    try verify()
    print("Release metadata, archive size and embedded Ed25519 public key match.")
} catch {
    FileHandle.standardError.write(Data("Release validation failed.\n".utf8))
    exit(1)
}
