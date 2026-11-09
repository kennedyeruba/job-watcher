import Foundation

/// Adding, removing and turning Sources on and off (spec stories 2–7).
extension WatcherState {
    /// Adds each recommended Source the first time job-watcher runs with it, keeping any Source
    /// already present (a store from before Sources were stored has Canonical's Postings). A
    /// recommended Source the owner has removed isn't added again.
    mutating func seedRecommendedSourcesIfNeeded() -> Bool {
        // Stores from ticket 05 record only that the company boards were seeded.
        if hasSeededSources, seededSources.isEmpty {
            seededSources = Set(Source.companyBoards.map(\.id))
        }
        let unseeded = Source.recommended.filter { !seededSources.contains($0.id) }
        guard !unseeded.isEmpty else { return false }
        for source in unseeded where !sources.contains(where: { $0.id == source.id }) {
            sources.append(SourceRecord(source: source, isOn: true, lastSuccessfulRead: nil))
        }
        seededSources.formUnion(unseeded.map(\.id))
        hasSeededSources = true
        return true
    }

    mutating func addSource(fromLink link: String) throws(AddSourceError) -> Source {
        if SourceLink.isEUHosted(link) { throw .euHosted }
        guard let kind = SourceLink.sourceKind(from: link) else { throw .unsupportedLink }
        let source = Source(name: SourceLink.name(for: kind), kind: kind)
        if let existing = sources.first(where: { $0.id == source.id }) {
            throw .alreadyAdded(existing.source)
        }
        sources.append(SourceRecord(source: source, isOn: true, lastSuccessfulRead: nil))
        return source
    }

    /// Removes a Source with its Postings, so its Matches leave the list. Adding it again
    /// later records a fresh Baseline.
    mutating func removeSource(_ id: SourceID) {
        sources.removeAll { $0.id == id }
        postings.removeAll { $0.posting.sourceID == id }
        baselinedSources.remove(id)
    }

    mutating func setSource(_ id: SourceID, isOn: Bool) {
        guard let index = sources.firstIndex(where: { $0.id == id }) else { return }
        sources[index].isOn = isOn
    }

    mutating func noteSuccessfulRead(of id: SourceID, at now: Date) {
        guard let index = sources.firstIndex(where: { $0.id == id }) else { return }
        sources[index].lastSuccessfulRead = now
    }

    mutating func noteRead(of id: SourceID, at now: Date) {
        guard let index = sources.firstIndex(where: { $0.id == id }) else { return }
        sources[index].lastRead = now
    }

    /// Counts a read's outcome toward the Source becoming a Failing Source (spec stories 9–11)
    /// and returns whether this read made it one, so it is notified once.
    mutating func noteReadOutcome(of id: SourceID, failed: Bool) -> Bool {
        guard let index = sources.firstIndex(where: { $0.id == id }) else { return false }
        guard failed else {
            sources[index].consecutiveFailures = 0
            return false
        }
        let failures = (sources[index].consecutiveFailures ?? 0) + 1
        sources[index].consecutiveFailures = failures
        return failures == SourceRecord.failuresToFail
    }
}
