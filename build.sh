#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=".build/Market Time Vim.app"
ext="$app/Contents/PlugIns/MarketPairWidgets.appex"
flags=(-swift-version 5 -target "$(uname -m)-apple-macosx14.0" -module-cache-path .build/cache -parse-as-library -warnings-as-errors)
sources=(Sources/Language.swift Sources/Dracula.swift Sources/Markets.swift Sources/TradingDay.swift Sources/HoursView.swift Sources/MarketView.swift)
mkdir -p .build
./Scripts/sparkle.sh
if [[ "${1:-}" == "test" ]]; then
    swiftc "${flags[@]}" Sources/{Language,Markets,TradingDay}.swift Tests/HoursTests.swift -o .build/tests
    .build/tests
    swiftc "${flags[@]}" Sources/{Markets,CardPlacement}.swift Tests/PlacementTests.swift -o .build/placement-tests
    .build/placement-tests
    swiftc "${flags[@]}" -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/sparkle \
        "${sources[@]}" Sources/{MenuPanel,MarketMark,SessionHover,Updates}.swift Tests/Preview.swift -o .build/render
    .build/render
    exit 0
fi
plutil -lint Support/App.plist Support/Widgets.plist Support/App.entitlements Support/MarketPair.entitlements
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$ext/Contents/MacOS" "$app/Contents/Frameworks"
ditto .build/sparkle/Sparkle.framework "$app/Contents/Frameworks/Sparkle.framework"
cp .build/sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE.txt"
cp Support/App.plist "$app/Contents/Info.plist"
cp Support/Widgets.plist "$ext/Contents/Info.plist"
swiftc "${flags[@]}" Sources/{Dracula,MarketMark}.swift Support/Icon.swift -o .build/make-icon
.build/make-icon "$app/Contents/Resources/MarketPair.icns"
swiftc "${flags[@]}" -O -application-extension -D WIDGET "${sources[@]}" Sources/Widgets.swift -o "$ext/Contents/MacOS/MarketPairWidgets"
swiftc "${flags[@]}" -O -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
    "${sources[@]}" Sources/{MarketMark,MenuPanel,SessionHover,CardPlacement,Updates,App}.swift -o "$app/Contents/MacOS/MarketPair"
codesign --force --sign "${SIGN_IDENTITY:--}" --entitlements Support/MarketPair.entitlements --timestamp=none "$ext"
codesign --force --sign "${SIGN_IDENTITY:--}" --entitlements Support/App.entitlements --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
echo "Built $app"
