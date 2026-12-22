import Foundation
import CryptoKit

// Sparkle 2.11 appends this comment after the signed bytes. Authenticate those
// exact bytes before parsing XML. Publishing never needs the signing seed.
func signedFeed(_ bytes: Data, key: Curve25519.Signing.PublicKey) throws -> XMLDocument {
    let marker = Data("<!-- sparkle-signatures:\nedSignature: ".utf8)
    guard let boundary = bytes.range(of: marker, options: .backwards) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    let payload = bytes.prefix(upTo: boundary.lowerBound)
    let trailer = String(decoding: bytes.suffix(from: boundary.upperBound), as: UTF8.self)
    guard let line = trailer.firstIndex(of: "\n"),
          trailer[line...] == "\nlength: \(payload.count)\n-->\n",
          let signature = Data(base64Encoded: String(trailer[..<line])),
          key.isValidSignature(signature, for: payload) else {
        throw CocoaError(.fileReadCorruptFile)
    }
    return try XMLDocument(data: payload, options: .nodeLoadExternalEntitiesNever)
}

func verify() throws {
    guard CommandLine.arguments.count == 2 else { throw CocoaError(.fileNoSuchFile) }
    let dir = URL(fileURLWithPath: CommandLine.arguments[1])
    let plist = try Data(contentsOf: URL(fileURLWithPath: "Support/App.plist"))
    guard let info = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any],
          let version = info["CFBundleShortVersionString"] as? String,
          let build = info["CFBundleVersion"] as? String,
          let encoded = info["SUPublicEDKey"] as? String,
          let rawKey = Data(base64Encoded: encoded),
          info["SUFeedURL"] as? String == "https://github.com/kungbi/market-time-vim/releases/latest/download/appcast.xml"
    else { throw CocoaError(.fileReadCorruptFile) }
    let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: rawKey)
    let feed = try signedFeed(Data(contentsOf: dir.appendingPathComponent("appcast.xml")), key: publicKey)
    func value(_ path: String) throws -> String {
        let nodes = try feed.nodes(forXPath: path)
        guard nodes.count == 1, let text = nodes.first?.stringValue else { throw CocoaError(.fileReadCorruptFile) }
        return text
    }
    let channel = "/rss/channel"
    let item = channel + "/item"
    let enclosure = item + "/enclosure"
    let data = try Data(contentsOf: dir.appendingPathComponent("Market-Pair.zip"))
    guard try value(channel + "/sparkle:bundleIdentifier") == info["CFBundleIdentifier"] as? String,
          try value(item + "/sparkle:version") == build,
          try value(item + "/sparkle:shortVersionString") == version,
          try value(item + "/sparkle:minimumSystemVersion") == info["LSMinimumSystemVersion"] as? String,
          try value(item + "/sparkle:hardwareRequirements") == "arm64",
          try value(enclosure + "/@url") == "https://github.com/kungbi/market-time-vim/releases/download/v\(version)/Market-Pair.zip",
          try value(enclosure + "/@length") == String(data.count),
          let signature = Data(base64Encoded: try value(enclosure + "/@sparkle:edSignature")),
          publicKey.isValidSignature(signature, for: data) else { throw CocoaError(.fileReadCorruptFile) }
}
do {
    try verify()
    print("Verified feed and ZIP signatures, version, architecture and download URL.")
} catch {
    FileHandle.standardError.write(Data("Release validation failed.\n".utf8))
    exit(1)
}
