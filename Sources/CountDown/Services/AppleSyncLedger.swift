import Foundation

// MARK: - 苹果日历 / 提醒事项同步账本记录

struct CountdownSyncRecord: Codable, Equatable {
    var eventId: UUID
    var ekEventIdentifiers: [String]
    var contentHash: String
    var lastSyncedAt: Date
}

struct TodoSyncRecord: Codable, Equatable {
    var todoId: UUID
    var ekReminderIdentifier: String
    var ekExternalIdentifier: String?
    var lastSyncedHash: String
    var lastSyncedAt: Date
}

struct AppleSyncLedgerData: Codable, Equatable {
    var countdownLinks: [UUID: CountdownSyncRecord] = [:]
    var todoLinks: [UUID: TodoSyncRecord] = [:]
    var deletedTodoTombstones: [String: Date] = [:]

    mutating func pruneExpiredTombstones(olderThanDays days: Int = 7, referenceDate: Date = Date()) {
        let cutoff = referenceDate.addingTimeInterval(TimeInterval(-days * 86_400))
        deletedTodoTombstones = deletedTodoTombstones.filter { $0.value >= cutoff }
    }
}

final class AppleSyncLedgerStore {
    private let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser
            let dir = base.appendingPathComponent("CountDown", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.fileURL = dir.appendingPathComponent("apple_sync_ledger.json")
        }
    }

    func load() -> AppleSyncLedgerData {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(AppleSyncLedgerData.self, from: data) else {
            return AppleSyncLedgerData()
        }
        return decoded
    }

    func save(_ ledger: AppleSyncLedgerData) {
        var sanitized = ledger
        sanitized.pruneExpiredTombstones()
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(sanitized) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
