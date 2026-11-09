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
        // Unreadable Sources must fail the load: treating them as none would save an empty list
        // over them.
        let sources = try watcher?.sourcesJSON.map { try JSONDecoder().decode([SourceRecord].self, from: $0) } ?? []
        return WatcherState(
            lastCheckFinished: watcher?.lastCheckFinished,
            sources: sources,
            hasSeededSources: watcher?.hasSeededSources ?? false,
            seededSources: Set((watcher?.seededSourceIDs ?? []).map { SourceID(rawValue: $0) }),
            baselinedSources: Set((watcher?.baselinedSourceIDs ?? []).map { SourceID(rawValue: $0) }),
            postings: postings.map(\.record),
            roleFilter: watcher?.roleFilterJSON
                .flatMap { try? JSONDecoder().decode(RoleFilter.self, from: $0) } ?? .default,
            locationFilter: watcher?.locationFilterJSON
                .flatMap { try? JSONDecoder().decode(LocationFilter.self, from: $0) } ?? .default,
            dailyCheckTime: watcher.flatMap { stored in
                stored.dailyCheckHour.map { DailyCheckTime(hour: $0, minute: stored.dailyCheckMinute ?? 0) }
            } ?? .default,
            lastDailyCheck: watcher?.lastDailyCheck,
            hasSetUpLaunchAtLogin: watcher?.hasSetUpLaunchAtLogin ?? false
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
        let seeded = updated.seededSources.map(\.rawValue).sorted()
        let sourcesJSON = try JSONEncoder().encode(updated.sources)
        let roleFilterJSON = try JSONEncoder().encode(updated.roleFilter)
        let locationFilterJSON = try JSONEncoder().encode(updated.locationFilter)
        if let watcher = try modelContext.fetch(FetchDescriptor<StoredWatcherState>()).first {
            watcher.lastCheckFinished = updated.lastCheckFinished
            watcher.baselinedSourceIDs = baselined
            watcher.sourcesJSON = sourcesJSON
            watcher.hasSeededSources = updated.hasSeededSources
            watcher.seededSourceIDs = seeded
            watcher.roleFilterJSON = roleFilterJSON
            watcher.locationFilterJSON = locationFilterJSON
            watcher.dailyCheckHour = updated.dailyCheckTime.hour
            watcher.dailyCheckMinute = updated.dailyCheckTime.minute
            watcher.lastDailyCheck = updated.lastDailyCheck
            watcher.hasSetUpLaunchAtLogin = updated.hasSetUpLaunchAtLogin
        } else {
            modelContext.insert(StoredWatcherState(
                lastCheckFinished: updated.lastCheckFinished,
                baselinedSourceIDs: baselined,
                sourcesJSON: sourcesJSON,
                hasSeededSources: updated.hasSeededSources,
                seededSourceIDs: seeded,
                roleFilterJSON: roleFilterJSON,
                locationFilterJSON: locationFilterJSON,
                dailyCheckHour: updated.dailyCheckTime.hour,
                dailyCheckMinute: updated.dailyCheckTime.minute,
                lastDailyCheck: updated.lastDailyCheck,
                hasSetUpLaunchAtLogin: updated.hasSetUpLaunchAtLogin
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
    /// Added in ticket 05; the Source's remote flag, nil when it has none.
    var isRemote: Bool? = nil
    /// Added in ticket 07; a Hacker News comment's whole text, nil for other Sources.
    var fullText: String? = nil
    /// Added in ticket 10; nil means not hidden.
    var isHidden: Bool? = nil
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
        isRemote = record.posting.isRemote
        url = record.posting.url
        fullText = record.posting.fullText
        firstSeen = record.firstSeen
        closedAt = record.closedAt
        isRead = record.isRead
        isHidden = record.isHidden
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
        isRemote = record.posting.isRemote
        url = record.posting.url
        fullText = record.posting.fullText
        firstSeen = record.firstSeen
        closedAt = record.closedAt
        isRead = record.isRead
        isHidden = record.isHidden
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
                isRemote: isRemote,
                url: url,
                fullText: fullText
            ),
            firstSeen: firstSeen,
            closedAt: closedAt,
            isRead: isRead,
            isHidden: isHidden ?? false
        )
    }
}

@Model
final class StoredWatcherState {
    var lastCheckFinished: Date?
    var baselinedSourceIDs: [String]
    /// The Sources as JSON. Added in ticket 05; nil means none yet.
    var sourcesJSON: Data? = nil
    /// Added in ticket 05; nil means the recommended Sources haven't been seeded.
    var hasSeededSources: Bool? = nil
    /// The recommended Sources added so far. Added in ticket 06; nil in older stores.
    var seededSourceIDs: [String]? = nil
    /// The Role Filter as JSON. Added in ticket 04; nil means the default.
    var roleFilterJSON: Data? = nil
    /// The Location Filter as JSON. Added in ticket 03; nil means the default.
    var locationFilterJSON: Data? = nil
    /// The Daily Check's time of day. Added in ticket 08; nil means 8:00.
    var dailyCheckHour: Int? = nil
    var dailyCheckMinute: Int? = nil
    /// When the most recent Daily Check ran. Added in ticket 08.
    var lastDailyCheck: Date? = nil
    /// Whether launch at login was set up on first run. Added in ticket 11; nil means not yet.
    var hasSetUpLaunchAtLogin: Bool? = nil

    init(
        lastCheckFinished: Date?, baselinedSourceIDs: [String], sourcesJSON: Data?, hasSeededSources: Bool?,
        seededSourceIDs: [String]?, roleFilterJSON: Data?, locationFilterJSON: Data?,
        dailyCheckHour: Int?, dailyCheckMinute: Int?, lastDailyCheck: Date?, hasSetUpLaunchAtLogin: Bool?
    ) {
        self.lastCheckFinished = lastCheckFinished
        self.baselinedSourceIDs = baselinedSourceIDs
        self.sourcesJSON = sourcesJSON
        self.hasSeededSources = hasSeededSources
        self.seededSourceIDs = seededSourceIDs
        self.roleFilterJSON = roleFilterJSON
        self.locationFilterJSON = locationFilterJSON
        self.dailyCheckHour = dailyCheckHour
        self.dailyCheckMinute = dailyCheckMinute
        self.lastDailyCheck = lastDailyCheck
        self.hasSetUpLaunchAtLogin = hasSetUpLaunchAtLogin
    }
}
