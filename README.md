# Market Time Vim

English and Korean trading clocks for the US and Korean markets on macOS 14 or later. All dates, hours and countdowns use Korea Standard Time. The clocks work offline using the Mac clock and a built-in calendar.

[Download for Apple silicon](https://github.com/kungbi/market-time-vim/releases/latest/download/Market-Pair.zip) · [Releases](https://github.com/kungbi/market-time-vim/releases)

<img src="Docs/Menu.png" alt="US and Korea session timelines" width="380"> <img src="Docs/Menu-ko.png" alt="한국어 거래 시간표" width="380">

## Install and update

Extract the ZIP and move **Market Time Vim.app** into Applications. The published v1.8 ZIP contains **Market Pair.app**, the previous name. Launch the app from Applications. The local build is ad-hoc signed and has no Apple notarization. Gatekeeper may block a downloaded copy. The source build instructions below work independently of the release ZIP.

**Settings → Automatic Updates** checks daily while the app is running. With this on, Sparkle can download a newer version in the background and install it when you quit. If the app stays open, Sparkle may prompt for a restart. Switch it off to use **Check for Updates…** only. That button is also in the clock’s right-click menu.

**설정 → 자동 업데이트**를 켜면 앱 실행 중 하루에 한 번 새 버전을 확인합니다. 자동 업데이트를 끈 상태에서도 **업데이트 확인…**을 눌러 직접 설치할 수 있습니다. 1.7 이하 버전은 처음 한 번 수동 설치가 필요합니다.

Update checks contact GitHub Releases. The app requires an Ed25519 signature on the feed and verifies the archive before extraction. The [Sparkle framework](https://sparkle-project.org/) handles downloads and installation through its sandbox helper services. Clock positions, language and market hours stay local.

<img src="Docs/Settings.png" alt="Update and language settings" width="380"> <img src="Docs/Hover-us-ko.png" alt="거래 구간 설명" width="356">

## Menu bar

Click the paired mint and pink tracks in the menu bar to see both live trading clocks. **Trading Hours Today** at the bottom left opens the full timetable in KST. **Settings** at the bottom right controls desktop visibility, placement above windows, reset and optional launch at login. Choose **Back** to return to the clocks. Click outside the panel to close it.

In **Settings → Language** (설정 → 언어), choose **English** or **한국어**. You can also right-click a desktop clock and open **Language**. The choice is saved locally and applies immediately to both clocks, tooltips, dates, countdowns, menus and the timetable. The app starts in English on first use.

## Appearance

The interface uses the custom Neovim Dracula palette stored in `Sources/Dracula.swift` and the macOS monospaced system font. The theme is bundled and works offline without reading the Neovim configuration. Mint and pink identify the two clocks. The timeline uses green for regular trading, lavender for after hours, mint for the day market and orange for pre-market. The dark card surface keeps the time readable on different wallpapers.

`Sources/MarketMark.swift` draws the menu bar and application icons. The status item ships 1× and 2× color representations, with a dark backing for light and dark menu bars.

## Desktop

Drag either clock to position it. Right-click to open the desktop controls and timetable. Hiding a desktop clock keeps it available in the menu bar.

Market Time Vim remembers each clock's monitor and distance from its top-left corner for each set of connected displays. Disconnecting a monitor temporarily moves its clocks to an available screen. Reconnect the same displays to restore their layout, even if the primary display changed. You can drag the clocks while undocked without changing your docked layout. **Reset Positions** applies to the current set of displays. macOS manages placement of native WidgetKit widgets separately.

The white pointer marks the current minute on a 24-hour bar. The badge shows the active session and its full time range, including US sessions crossing midnight. **Next** shows the following trading session, its start and the time remaining. It skips breaks, weekends and scheduled closures.

Hover over a colored segment in a desktop clock or the menu bar panel to see its full name, KST hours and a short explanation. A matching underline follows the segment. For overnight sessions the tooltip includes both weekdays. Moving off the bar restores the clock. The current session badge, **Next** and rows in **Trading Hours Today** also have help text.

## Native widgets

Control-click the desktop, choose **Edit Widgets** and search for **Market Time Vim**. Native widgets have their own language selection in the gallery. Choose **US Market** or **Korea Market** for English, or **미국장** or **한국장** for Korean. Changing the app language leaves existing native widgets in their original language. Medium includes the next session. Small focuses on the current time and session. Hide the corresponding app cards in the menu bar to avoid duplicates.

The desktop clocks update every minute. The extension prepares two hours of minute-by-minute entries and requests a new timeline after one hour. macOS controls the actual display cadence.

## Market calendars

- US Market combines the [regular and extended sessions](https://www.nasdaq.com/docs/nasdaq-global-trading-hours-faqs) with the [Blue Ocean overnight session](https://my.blueocean-tech.io/faq/how-does-blue-oceanats-operate), labeled **Day Market** in Seoul. New York daylight saving time is applied automatically. The schedule includes [NYSE holidays and early closes](https://www.nyse.com/trade/hours-calendars) for 2026–2028.
- Korea Market combines the [KRX regular session](https://regulation.krx.co.kr/contents/RGL/03/03010100/RGL03010100T1.jsp) with [NXT pre-market and after-hours execution times](https://www.nextrade.co.kr/transactionSys/content.do). Local calendar exceptions include [2026](https://kwatch.kr/blog/korea-stock-market-holidays-2026) and [2027](https://www.ant.wiki/schedule/market) holidays, the first trading days of both years and the [2026 exam day](https://nextrade.co.kr/menu/notice/view.do?scBbsKndCode=notice&scNttCl=general&scNttNo=46).
- The schedule is a local reference. Extended-hours availability depends on the broker, instrument and venue. Special changes and trading halts may be missing. Beyond the included calendars the app uses normal weekday hours.

## Build and verify

Use macOS with Swift and the macOS SDK installed via Apple's Command Line Tools. The script downloads [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) on first use, checks its pinned SHA-256 digest, builds for the current CPU and signs locally. The framework license is bundled inside the app.

```sh
./build.sh test
./build.sh
```

The tests cover time zones, countdowns, overnight sessions, weekends, holiday schedules, early closes and timeline entries. Display tests simulate unplugging and reconnecting monitors, changing their arrangement, reducing resolution and resetting one layout. The tests also render the desktop and widget layouts to `.build/Preview.png` and the menu bar panel to `.build/Menu.png`. The app accepts `--show-panel` to open the clocks at launch. The build produces `.build/Market Time Vim.app` and verifies the signatures of the app and its sandboxed WidgetKit extension.

## Publishing a release

Maintainers should increment both version fields in both plists, update `RELEASE.md`, and commit everything to local `main`. Run on Apple silicon with the matching private Sparkle key saved outside the checkout. Set `MARKET_PAIR_SIGNING_KEY` to its file path if using a different location. Keep a secure backup of the key. A fork needs its own signing key, public key, repository and feed URL.

```sh
./build.sh test
./build.sh
./Scripts/package.sh
./Scripts/verify.sh
./Scripts/release-kit.sh
```

The package script signs the archive and feed under `.build/release`. The offline verifier uses the public key in the committed app plist and checks both signatures, the download URL, checksums, app and widget. The release kit in `.build/dist` contains those assets, the source ZIP, a Git bundle for recovery and two Finder commands. Keep the signing key separate. Run **Verify.command** to check the extracted kit offline. Use **Publish.command** to publish from the kit with GitHub CLI, or run the following from the prepared checkout.

```sh
./Scripts/publish.sh
```

The publish script uses the active GitHub CLI account, pushes without force and publishes a versioned release. Only the app ZIP, appcast and checksums are release assets. It compares the uploaded assets and both public download URLs with the local files before recording `verified-commit`. Running it again for a published version only verifies the release. Inspect any interrupted draft or existing tag on GitHub before retrying.
