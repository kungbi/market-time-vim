import Foundation

enum DisplayLanguage: String, CaseIterable {
    case english = "en", korean = "ko"

    static let key = "displayLanguage"
    static func saved(in defaults: UserDefaults = .standard) -> Self {
        Self(rawValue: defaults.string(forKey: key) ?? "") ?? .english
    }

    func text(_ english: String, _ korean: String) -> String {
        self == .korean ? korean : english
    }

    var name: String { text("English", "한국어") }
    var locale: Locale { Locale(identifier: text("en_US_POSIX", "ko_KR")) }
    var settings: String { text("Settings", "설정") }
    var today: String { text("Trading Hours Today", "오늘의 거래 시간") }
    var extendedHours: String { text("Extended hours vary by broker.", "시간외 거래 시간은 증권사마다 다를 수 있습니다.") }
    var floating: String { text("Keep Above Windows", "항상 위에 표시") }
    var reset: String { text("Reset Positions", "위치 초기화") }
    var login: String { text("Open at Login", "로그인 시 열기") }
    var checkUpdates: String { text("Check for Updates…", "업데이트 확인…") }
    var automaticUpdates: String { text("Automatic Updates", "자동 업데이트") }
    var quit: String { text("Quit Market Time Vim", "Market Time Vim 종료") }

    func marketName(_ market: Market) -> String {
        text(market.name, market == .us ? "미국장" : "한국장")
    }

    func show(_ market: Market) -> String {
        text("Show " + market.name, marketName(market) + " 표시")
    }

    func phase(_ phase: Phase, for market: Market) -> String {
        guard self == .korean else { return phase.rawValue }
        switch phase {
        case .regular: return "정규장"
        case .after: return market == .us ? "애프터마켓" : "장후 거래"
        case .day: return "데이마켓"
        case .pre: return market == .us ? "프리마켓" : "장전 거래"
        case .closed: return "휴장"
        }
    }

    func shortName(_ phase: Phase, for market: Market) -> String {
        guard self == .korean else { return phase.short }
        switch phase {
        case .regular: return "정규장"
        case .after: return market == .us ? "애프터" : "장후"
        case .day: return "데이"
        case .pre: return market == .us ? "프리" : "장전"
        case .closed: return "휴장"
        }
    }

    func fullName(_ phase: Phase, for market: Market) -> String {
        if self == .english && phase == .regular { return "Regular Hours" }
        return self.phase(phase, for: market)
    }

    func explanation(_ phase: Phase, for market: Market) -> String {
        switch phase {
        case .regular:
            return market == .us
                ? text("The main U.S. stock trading session.", "미국 주식시장의 정규 거래 시간입니다.")
                : text("The main trading session on KRX.", "한국거래소(KRX)의 정규 거래 시간입니다.")
        case .after:
            return market == .us
                ? text("Extended trading after the U.S. close.", "미국 정규장이 끝난 뒤의 시간외 거래입니다.")
                : text("Trading on NXT after KRX closes.", "정규장 마감 후 넥스트레이드(NXT)에서 거래합니다.")
        case .pre:
            return market == .us
                ? text("Early trading before the U.S. open.", "미국 정규장이 열리기 전의 시간외 거래입니다.")
                : text("Trading on NXT before KRX opens.", "정규장 개장 전 넥스트레이드(NXT)에서 거래합니다.")
        case .day:
            return text("Overnight U.S. trading during the day in Korea.", "한국의 낮 시간에 미국 주식을 거래하는 시간입니다.")
        case .closed:
            return text("No trading is scheduled during this period.", "거래가 없는 시간입니다.")
        }
    }
}
