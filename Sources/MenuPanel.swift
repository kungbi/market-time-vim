import SwiftUI
import AppKit

// The menu and desktop share the same geometry and time-only view.
struct ClockCard: View {
    static let size = NSSize(width: 356, height: 198)
    let market: Market
    let date: Date
    var language: DisplayLanguage = .english

    var body: some View {
        MarketView(market: market, layout: .full, now: date, language: language)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(MarketBackground())
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(Dracula.selection, lineWidth: 1))
    }
}

struct PanelCommands {
    let updates: Updates
    let checkForUpdates: () -> Void
    var updateDesktop: () -> Void
    var resetPositions: () -> Void
    var loginEnabled: () -> Bool
    var toggleLogin: () -> Void
    var quit: () -> Void
}

struct MenuPanel: View {
    enum Page { case clocks, hours, settings }

    let commands: PanelCommands
    @State private var page = Page.clocks
    @AppStorage(DisplayLanguage.key) private var language: DisplayLanguage = .english

    var body: some View {
        TimelineView(.everyMinute) { context in
            PanelPage(date: context.date, page: $page, commands: commands, language: $language)
        }
        .onChange(of: language) { commands.updateDesktop() }
    }
}

struct PanelPage: View {
    static let size = NSSize(width: ClockCard.size.width + 24, height: 472)
    let date: Date
    @Binding var page: MenuPanel.Page
    let commands: PanelCommands
    @Binding var language: DisplayLanguage

    var body: some View {
        VStack(spacing: 10) {
            switch page {
            case .clocks:
                ForEach(Market.allCases, id: \.self) { market in
                    ClockCard(market: market, date: date, language: language)
                }
                HStack {
                    Button { page = .hours } label: {
                        Label(language.today, systemImage: "calendar")
                            .font(Dracula.mono(12.5, .medium))
                            .padding(.horizontal, 8)
                            .frame(height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Dracula.muted)
                    Spacer()
                    Button { page = .settings } label: {
                        Label(language.settings, systemImage: "gearshape")
                            .font(Dracula.mono(12.5, .bold))
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .foregroundStyle(Dracula.black)
                            .background(Dracula.lavender, in: RoundedRectangle(cornerRadius: 9))
                            .contentShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(",", modifiers: .command)
                }
            case .hours:
                navigation(language.today)
                hours
            case .settings:
                navigation(language.settings)
                PanelSettings(commands: commands, language: $language)
            }
        }
        .padding(12)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Dracula.black.ignoresSafeArea())
        .font(Dracula.mono(12.5))
        .foregroundStyle(Dracula.foreground)
        .tint(Dracula.purple)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, language.locale)
    }

    private func navigation(_ title: String) -> some View {
        ZStack {
            Text(verbatim: title).font(Dracula.mono(14, .bold))
            HStack {
                Button { page = .clocks } label: {
                    Label(language.text("Back", "뒤로"), systemImage: "chevron.left")
                        .foregroundStyle(Dracula.lavender)
                        .padding(.horizontal, 6)
                        .frame(height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }.frame(height: 34)
    }

    private var hours: some View {
        VStack(spacing: 10) {
            ForEach(Market.allCases, id: \.self) { market in
                let day = TradingDay(market, at: date, language: language)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(verbatim: language.marketName(market)).font(Dracula.mono(14, .bold)).foregroundStyle(market.accent)
                        Spacer()
                        Text(verbatim: day.time).font(Dracula.mono(12)).foregroundStyle(Dracula.muted)
                    }
                    Rectangle().fill(Dracula.selection).frame(height: 1)
                    ForEach(day.slices, id: \.lower) { session in
                        let active = session.lower == day.current.lower
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 2).fill(session.phase == .closed ? Dracula.comment : session.phase.fill)
                                .frame(width: 8, height: 8)
                            Text(verbatim: day.title(session))
                            if active {
                                Text(verbatim: language.text("Now", "현재"))
                                    .font(Dracula.mono(10, .bold))
                                    .padding(.horizontal, 5)
                                    .foregroundStyle(Dracula.black)
                                    .background(session.phase.ink, in: RoundedRectangle(cornerRadius: 3))
                            }
                            Spacer()
                            Text(verbatim: session.visibleRange).monospacedDigit()
                        }
                        .font(Dracula.mono(12, active ? .bold : .medium))
                        .foregroundStyle(active ? session.phase.ink : Dracula.foreground)
                        .contentShape(Rectangle())
                        .help(day.help(session))
                    }
                }
                .padding(13)
                .background(Dracula.background, in: RoundedRectangle(cornerRadius: 13))
            }
            Spacer(minLength: 0)
            Text(verbatim: language.extendedHours)
                .font(Dracula.mono(11).italic())
                .foregroundStyle(Dracula.muted)
        }
    }
}

private struct PanelSettings: View {
    let commands: PanelCommands
    @Binding var language: DisplayLanguage
    @AppStorage("hidden.us") private var hideUS = false
    @AppStorage("hidden.korea") private var hideKorea = false
    @AppStorage("floating") private var floating = false
    @State private var login = false

    private func desktopBinding(_ stored: Binding<Bool>, inverted: Bool = false) -> Binding<Bool> {
        Binding(get: { stored.wrappedValue != inverted }, set: { enabled in
            stored.wrappedValue = enabled != inverted
            commands.updateDesktop()
        })
    }

    private func setting(_ title: String, isOn value: Binding<Bool>) -> some View {
        HStack {
            Text(verbatim: title)
            Spacer()
            Toggle(title, isOn: value).labelsHidden().accessibilityLabel(Text(verbatim: title))
        }
    }

    private var languagePicker: some View {
        HStack {
            Label(language.text("Language", "언어"), systemImage: "globe")
            Spacer()
            HStack(spacing: 2) {
                ForEach(DisplayLanguage.allCases, id: \.self) { option in
                    let selected = language == option
                    Button { language = option } label: {
                        Text(verbatim: option.name)
                            .font(Dracula.mono(12, .semibold))
                            .foregroundStyle(selected ? Dracula.black : Dracula.muted)
                            .frame(width: 78, height: 26)
                            .background(selected ? Dracula.lavender : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3)
            .background(Dracula.black, in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Dracula.background, in: RoundedRectangle(cornerRadius: 13))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            languagePicker
            Text(verbatim: language.text("Desktop & Startup", "바탕화면 및 시작 설정")).font(Dracula.mono(13, .bold)).foregroundStyle(Dracula.cyan)
            VStack(spacing: 5) {
                setting(language.show(.us), isOn: desktopBinding($hideUS, inverted: true))
                Rectangle().fill(Dracula.selection).frame(height: 1)
                setting(language.show(.korea), isOn: desktopBinding($hideKorea, inverted: true))
                Rectangle().fill(Dracula.selection).frame(height: 1)
                setting(language.floating, isOn: desktopBinding($floating))
                Rectangle().fill(Dracula.selection).frame(height: 1)
                setting(language.login, isOn: Binding(get: { login }, set: { _ in
                    commands.toggleLogin()
                    login = commands.loginEnabled()
                }))
                Rectangle().fill(Dracula.selection).frame(height: 1)
                HStack {
                    Text(verbatim: language.text("Clock Positions", "시계 위치"))
                    Spacer()
                    Button(language.reset, action: commands.resetPositions)
                        .buttonStyle(PanelButton(ink: Dracula.lavender))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Dracula.background, in: RoundedRectangle(cornerRadius: 13))
            UpdateSettings(updates: commands.updates, language: language, check: commands.checkForUpdates)
            Spacer(minLength: 0)
            HStack {
                Text(verbatim: "Market Time Vim " + commands.updates.version)
                    .font(Dracula.mono(11.5)).foregroundStyle(Dracula.muted)
                Spacer()
                Button(language.quit, action: commands.quit)
                    .buttonStyle(PanelButton(ink: Dracula.red))
                    .keyboardShortcut("q")
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
        .toggleStyle(.switch)
        .onAppear { login = commands.loginEnabled() }
    }
}

private struct UpdateSettings: View {
    @ObservedObject var updates: Updates
    let language: DisplayLanguage
    let check: () -> Void

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Text(verbatim: language.automaticUpdates)
                Spacer()
                Toggle(language.automaticUpdates, isOn: Binding(get: { updates.automatic }, set: updates.setAutomatic))
                    .labelsHidden()
                    .accessibilityLabel(Text(verbatim: language.automaticUpdates))
            }
            Rectangle().fill(Dracula.selection).frame(height: 1)
            HStack {
                Text(verbatim: updates.automatic ? language.text("Daily", "매일 확인") : language.text("Manual only", "수동 확인"))
                    .font(Dracula.mono(11.5)).foregroundStyle(Dracula.muted)
                Spacer()
                Button(language.checkUpdates, action: check)
                    .buttonStyle(PanelButton(ink: Dracula.cyan))
                    .disabled(!updates.canCheck)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Dracula.background, in: RoundedRectangle(cornerRadius: 13))
    }
}

private struct PanelButton: ButtonStyle {
    let ink: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Dracula.mono(11.5, .semibold))
            .padding(.vertical, 6)
            .padding(.horizontal, 9)
            .foregroundStyle(ink)
            .background(ink.opacity(configuration.isPressed ? 0.23 : 0.11),
                        in: RoundedRectangle(cornerRadius: 7))
    }
}
