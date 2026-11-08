import Foundation
import SwiftData
import WatcherCore

/// Keeps Watcher core's state in SwiftData at
/// `~/Library/Application Support/job-watcher/JobWatcher.store`. It only maps records to rows;
/// every decision about them is Watcher core's.
@ModelActor
actor SwiftDataStore: WatcherStore {
    static func inApplicationSupport() throws -> SwiftDataStore {
        let directory = URL.applicationSupportDirectory.appending(path: "job-watcher", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let configuration = ModelConfiguration(url: directory.appending(path: "JobWatcher.store"))
        let container = try ModelContainer(for: StoredPosting.self, StoredWatcherState.self, configurations: configuration)
        return SwiftDataStore(modelContainer: container)
    }

    func load() throws -> WatcherState {
        let postings = try modelContext.fetch(FetchDescriptor<StoredPosting>(sortBy: [SortDescriptor(\.order)]))
        let watcher = try modelContext.fetch(FetchDescriptor<StoredWatcherState>()).first
        return WatcherState(
            lastCheckFinished: watcher?.lastCheckFinished,
            baselinedSources: Set((watcher?.baselinedSourceIDs ?? []).map { SourceID(rawValue: $0) }),
            postings: postings.map(\.record),
            roleFilter: watcher?.roleFilterJSON
                .flatMap { try? JSONDecoder().decode(RoleFilter.self, from: $0) } ?? .default,
            locationFilter: watcher?.locationFilterJSON
                .flatMap { try? JSONDecoder().decode(LocationFilter.self, from: $0) } ?? .default
        )
    }

    func save(_ updated: WatcherState) throws {
        var existing: [String: StoredPosting] = [:]
        for stored in try modelContext.fetch(FetchDescriptor<StoredPosting>()) {
            existing[stored.key] = stored
        }
        for (order, record) in updated.postings.enumerated() {
            if let stored = existing.removeValue(forKey: StoredPosting.key(for: record.posting)) {
                stored.update(from: record, order: order)
            } else {
                modelContext.insert(StoredPosting(record: record, order: order))
            }
        }
        for purged in existing.values {
            modelContext.delete(purged)
        }

        let baselined = updated.baselinedSources.map(\.rawValue).sorted()
        let roleFilterJSON = try JSONEncoder().encode(updated.roleFilter)
        let locationFilterJSON = try JSONEncoder().encode(updated.locationFilter)
        if let watcher = try modelContext.fetch(FetchDescriptor<StoredWatcherState>()).first {
            watcher.lastCheckFinished = updated.lastCheckFinished
            watcher.baselinedSourceIDs = baselined
            watcher.roleFilterJSON = roleFilterJSON
            watcher.locationFilterJSON = locationFilterJSON
        } else {
            modelContext.insert(StoredWatcherState(
                lastCheckFinished: updated.lastCheckFinished,
                baselinedSourceIDs: baselined,
                roleFilterJSON: roleFilterJSON,
                locationFilterJSON: locationFilterJSON
            ))
        }
        try modelContext.save()
    }
}

@Model
final class StoredPosting {
    /// Source ID and Posting ID together.
    @Attribute(.unique) var key: String
    var sourceID: String
    var postingID: String
    var title: String
    var company: String
    var location: String
    /// Added in ticket 03, optional so older stores migrate; nil until the Posting is listed again.
    var locations: [String]? = nil
    var url: URL
    var firstSeen: Date
    var closedAt: Date?
    var isRead: Bool
    /// Position in Watcher core's list, which it relies on being kept.
    var order: Int

    init(record: PostingRecord, order: Int) {
        key = Self.key(for: record.posting)
        sourceID = record.posting.sourceID.rawValue
        postingID = record.posting.postingID
        title = record.posting.title
        company = record.posting.company
        location = record.posting.location
        locations = record.posting.locations
        url = record.posting.url
        firstSeen = record.firstSeen
        closedAt = record.closedAt
        isRead = record.isRead
        self.order = order
    }

    static func key(for posting: Posting) -> String {
        "\(posting.sourceID.rawValue)|\(posting.postingID)"
    }

    func update(from record: PostingRecord, order: Int) {
        title = record.posting.title
        company = record.posting.company
        location = record.posting.location
        locations = record.posting.locations
        url = record.posting.url
        firstSeen = record.firstSeen
        closedAt = record.closedAt
        isRead = record.isRead
        self.order = order
    }

    var record: PostingRecord {
        PostingRecord(
            posting: Posting(
                sourceID: SourceID(rawValue: sourceID),
                postingID: postingID,
                title: title,
                company: company,
                location: location,
                locations: locations ?? [],
                url: url
            ),
            firstSeen: firstSeen,
            closedAt: closedAt,
            isRead: isRead
        )
    }
}

@Model
final class StoredWatcherState {
    var lastCheckFinished: Date?
    var baselinedSourceIDs: [String]
    /// The Role Filter as JSON. Added in ticket 04; nil means the default.
    var roleFilterJSON: Data? = nil
    /// The Location Filter as JSON. Added in ticket 03; nil means the default.
    var locationFilterJSON: Data? = nil

    init(lastCheckFinished: Date?, baselinedSourceIDs: [String], roleFilterJSON: Data?, locationFilterJSON: Data?) {
        self.lastCheckFinished = lastCheckFinished
        self.baselinedSourceIDs = baselinedSourceIDs
        self.roleFilterJSON = roleFilterJSON
        self.locationFilterJSON = locationFilterJSON
    }
}
