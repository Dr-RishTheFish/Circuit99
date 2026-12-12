import Foundation
import SwiftUI
import Circuit99Engine

struct AppLaunchConfiguration: Sendable {
    let storeURL: URL?
    let forceReduceMotion: Bool

    static func current(arguments: [String] = CommandLine.arguments) -> AppLaunchConfiguration {
        let forceReduceMotion = arguments.contains("-UITestReduceMotion")
        let shouldResetNamedStore = arguments.contains("-UITestFreshStore")

        var storeURL: URL?
        if let flagIndex = arguments.firstIndex(of: "-UITestStoreName"),
           flagIndex + 1 < arguments.count {
            let rawName = arguments[flagIndex + 1]
            let sanitized = sanitizeStoreName(rawName)
            let resolvedURL = uiTestStoreURL(named: sanitized)
            if shouldResetNamedStore {
                removeStoreFiles(at: resolvedURL)
            }
            storeURL = resolvedURL
        }

        return AppLaunchConfiguration(
            storeURL: storeURL,
            forceReduceMotion: forceReduceMotion
        )
    }

    private static func sanitizeStoreName(_ rawName: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = String(rawName.unicodeScalars.filter { allowed.contains($0) })
        return cleaned.isEmpty ? "uitest" : cleaned
    }

    private static func uiTestStoreURL(named name: String) -> URL {
        let baseDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseDirectory
            .appendingPathComponent("Circuit99UITests", isDirectory: true)
            .appendingPathComponent("\(name).store", isDirectory: false)
    }

    private static func removeStoreFiles(at url: URL) {
        let fileManager = FileManager.default
        let candidateURLs = [
            url,
            URL(fileURLWithPath: url.path + "-wal"),
            URL(fileURLWithPath: url.path + "-shm")
        ]
        for candidate in candidateURLs where fileManager.fileExists(atPath: candidate.path) {
            try? fileManager.removeItem(at: candidate)
        }
    }
}

@main
struct Circuit99App: App {
    @State private var persistenceController: PersistenceController
    @State private var progressionStore: ProgressionStore
    @State private var coordinator: NavigationCoordinator
    @State private var feedbackService: FeedbackService
    private let forceReduceMotion: Bool

    init() {
        let launchConfig = AppLaunchConfiguration.current()
        let controller = PersistenceController(inMemory: false, storeURL: launchConfig.storeURL)
        let store = ProgressionStore(modelContext: controller.mainContext)
        let feedback = FeedbackService(settings: store.settings)

        _persistenceController = State(initialValue: controller)
        _progressionStore = State(initialValue: store)
        _coordinator = State(initialValue: NavigationCoordinator())
        _feedbackService = State(initialValue: feedback)
        self.forceReduceMotion = launchConfig.forceReduceMotion
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                persistenceController: persistenceController,
                progressionStore: progressionStore,
                coordinator: coordinator,
                feedbackService: feedbackService,
                forceReduceMotion: forceReduceMotion
            )
            .preferredColorScheme(.dark)
        }
    }
}
