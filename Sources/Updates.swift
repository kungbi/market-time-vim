import AppKit
import Combine
import Sparkle

/// Sparkle owns both preferences and their persistence. A manual check is
/// independent of scheduled checks, including when automation is disabled.
@MainActor
final class Updates: ObservableObject {
    @Published private(set) var automatic = true
    @Published private(set) var canCheck = false
    private var controller: SPUStandardUpdaterController?

    var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.8"
    }

    func start() {
        guard controller == nil else { return }
        let driver = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        controller = driver
        let updater = driver.updater
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$canCheck)
        updater.publisher(for: \.automaticallyChecksForUpdates)
            .combineLatest(updater.publisher(for: \.automaticallyDownloadsUpdates))
            .map { $0 && $1 }
            .receive(on: DispatchQueue.main)
            .assign(to: &$automatic)
    }

    func setAutomatic(_ enabled: Bool) {
        guard let updater = controller?.updater else { return }
        if enabled {
            updater.automaticallyChecksForUpdates = true
            updater.automaticallyDownloadsUpdates = true
        } else {
            updater.automaticallyDownloadsUpdates = false
            updater.automaticallyChecksForUpdates = false
        }
    }

    func check() {
        guard let controller, controller.updater.canCheckForUpdates else { return }
        controller.checkForUpdates(nil)
    }
}
