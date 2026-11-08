import Foundation

/// Adding, removing and turning Sources on and off (spec stories 2–7).
extension WatcherState {
    /// Adds the recommended Sources the first time job-watcher runs, keeping any Source
    /// already present (a store from before Sources were stored has Canonical's Postings).
    mutating func seedRecommendedSourcesIfNeeded() -> Bool {
        guard !hasSeededSources else { return false }
        for source in Source.recommended where !sources.contains(where: { $0.id == source.id }) {
            sources.append(SourceRecord(source: source, isOn: true, lastSuccessfulRead: nil))
        }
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
}
