import Foundation
import Observation
import SwiftData

enum PersistenceInitError: Error, Equatable, LocalizedError, Sendable {
    case storeOpenFailed(message: String)
    case storeResetFailed(message: String)

    var errorDescription: String? {
        switch self {
        case .storeOpenFailed(let message):
            return "Local save data could not be opened (\(message))."
        case .storeResetFailed(let message):
            return "Local save data could not be reset (\(message))."
        }
    }
}

@MainActor
@Observable
final class PersistenceController {
    private(set) var container: ModelContainer?
    private(set) var persistenceError: PersistenceInitError?
    private(set) var isUsingTemporaryFallback: Bool = false

    let isInMemoryOnly: Bool
    let storeURL: URL?

    var mainContext: ModelContext? {
        container?.mainContext
    }

    var needsRecoveryAction: Bool {
        persistenceError != nil && container == nil
    }

    init(inMemory: Bool = false, storeURL: URL? = nil) {
        self.isInMemoryOnly = inMemory
        if inMemory {
            self.storeURL = nil
            loadInMemoryContainer(isTemporaryFallback: false)
        } else {
            self.storeURL = storeURL ?? Self.defaultStoreURL()
            loadDiskContainer()
        }
    }

    static func makeInMemory() -> PersistenceController {
        PersistenceController(inMemory: true)
    }

    static func defaultStoreURL() -> URL {
        let baseDirectory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseDirectory
            .appendingPathComponent("Circuit99", isDirectory: true)
            .appendingPathComponent("circuit99.store", isDirectory: false)
    }

    func retryLoad() {
        if isInMemoryOnly {
            loadInMemoryContainer(isTemporaryFallback: false)
        } else {
            loadDiskContainer()
        }
    }

    func useTemporaryInMemoryFallback() {
        loadInMemoryContainer(isTemporaryFallback: true)
    }

    func userConfirmedResetStore() {
        guard !isInMemoryOnly, let url = storeURL else {
            loadInMemoryContainer(isTemporaryFallback: false)
            return
        }

        // Release any open container references before removing store files.
        container = nil
        isUsingTemporaryFallback = false

        do {
            try removeSQLiteStoreFiles(at: url)
            loadDiskContainer()
        } catch {
            persistenceError = .storeResetFailed(message: error.localizedDescription)
        }
    }

    private func loadDiskContainer() {
        guard let url = storeURL else {
            persistenceError = .storeOpenFailed(message: "Missing store URL.")
            return
        }

        do {
            let directory = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

            let schema = Schema(versionedSchema: SchemaV1.self)
            let configuration = ModelConfiguration(
                schema: schema,
                url: url,
                cloudKitDatabase: .none
            )
            let loadedContainer = try ModelContainer(for: schema, configurations: [configuration])
            self.container = loadedContainer
            self.persistenceError = nil
            self.isUsingTemporaryFallback = false
        } catch {
            // Preserve existing disk files intact; never auto-delete user data on open errors.
            self.container = nil
            self.persistenceError = .storeOpenFailed(message: error.localizedDescription)
            self.isUsingTemporaryFallback = false
        }
    }

    private func loadInMemoryContainer(isTemporaryFallback: Bool) {
        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: .none
            )
            let loadedContainer = try ModelContainer(for: schema, configurations: [configuration])
            self.container = loadedContainer
            self.persistenceError = nil
            self.isUsingTemporaryFallback = isTemporaryFallback
        } catch {
            self.container = nil
            self.persistenceError = .storeOpenFailed(message: error.localizedDescription)
            self.isUsingTemporaryFallback = false
        }
    }

    private func removeSQLiteStoreFiles(at url: URL) throws {
        let fileManager = FileManager.default
        let candidateURLs = [
            url,
            URL(fileURLWithPath: url.path + "-wal"),
            URL(fileURLWithPath: url.path + "-shm")
        ]

        for candidate in candidateURLs where fileManager.fileExists(atPath: candidate.path) {
            try fileManager.removeItem(at: candidate)
        }
    }
}
