import SwiftUI
import WatcherCore

/// Lists the Sources, adds one from a pasted link, and turns them on or off or removes them.
struct SourcesView: View {
    let model: AppModel
    let done: () -> Void

    @State private var link = ""
    @State private var confirmingRemoval: SourceID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Sources").font(.headline)
                Spacer()
                Button("Done", action: done)
            }

            HStack {
                TextField("Paste a Greenhouse, Lever or Ashby link", text: $link)
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(link.trimmingCharacters(in: .whitespaces).isEmpty || model.isAddingSource)
            }
            if model.isAddingSource {
                ProgressView().controlSize(.small)
            }
            if let message = model.addSourceMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(model.sources) { record in
                        if confirmingRemoval == record.id {
                            confirmRemoval(of: record)
                        } else {
                            SourceRow(record: record, count: model.sourceCounts[record.id]) {
                                model.setSource(record.id, isOn: !record.isOn)
                            } remove: {
                                confirmingRemoval = record.id
                            }
                        }
                    }
                }
                // Room for the overlay scroll bar, so it doesn't cover the bin icons.
                .padding(.trailing, 14)
            }
            .frame(height: min(CGFloat(max(model.sources.count, 1)) * 60, 420))
        }
        .padding(12)
        .frame(width: 380)
    }

    private func add() {
        let pasted = link
        Task {
            if await model.addSource(fromLink: pasted) {
                link = ""
            }
        }
    }

    private func confirmRemoval(of record: SourceRecord) -> some View {
        HStack {
            Text("Remove \(record.source.name) and its Matches?")
                .font(.callout)
            Spacer()
            Button("Cancel") { confirmingRemoval = nil }
            Button("Remove", role: .destructive) {
                confirmingRemoval = nil
                model.removeSource(record.id)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct SourceRow: View {
    let record: SourceRecord
    let count: SourceCount?
    let toggle: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: toggle) {
                Image(systemName: record.isOn ? "checkmark.square.fill" : "square")
                    .foregroundStyle(record.isOn ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .help(record.isOn ? "Turn off: stop reading it, keep its Matches" : "Turn on")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(record.source.name)
                        .foregroundStyle(record.isOn ? .primary : .secondary)
                    if record.isFailing {
                        Text("Failing")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.red, in: .capsule)
                            .help("Its last \(record.consecutiveFailures ?? 0) reads failed. It returns to normal when a Check reads it.")
                    }
                }
                Link(destination: record.source.kind.pageURL) {
                    Text(pageText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .font(.caption)
                .help("Open \(record.source.name)'s jobs page")
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let count {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(count.matches) Matches")
                        .font(.callout.monospacedDigit())
                    Text("of \(count.openPostings) Postings")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .help("\(count.matches) Matches in the list; \(count.openPostings) Postings listed when last read")
            }
            Button(action: remove) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Remove \(record.source.name)")
        }
        .padding(.vertical, 4)
    }

    /// The page's address without "https://".
    private var pageText: String {
        let url = record.source.kind.pageURL
        return (url.host() ?? "") + url.path()
    }

    private var detail: String {
        let read = record.lastSuccessfulRead.map { "last read \($0.formatted(.relative(presentation: .named)))" }
            ?? "not read yet"
        let allowance = record.source.kind.fetchAllowance.map { "read at most \($0.description)" }
        return ([record.source.kind.name] + (record.isOn ? [read] : ["off", read]) + [allowance].compactMap { $0 })
            .joined(separator: " · ")
    }
}
