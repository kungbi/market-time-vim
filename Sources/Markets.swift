import Foundation

enum Market: String, CaseIterable, Codable, Sendable {
    case us, korea

    var name: String { self == .us ? "US Market" : "Korea Market" }
    var zone: TimeZone { TimeZone(identifier: self == .us ? "America/New_York" : "Asia/Seoul")! }
}
