import AppKit
import SwiftUI
import WatcherCore

struct MenuContent: View {
    let model: AppModel
    @State private var screen = Screen.list

    private enum Screen {
        case list, sources, settings
        /// A Match whose full text is shown in the app (a Hacker News comment).
        case posting(Match)
    }

    var body: some View {
        switch screen {
        case .list: list
        case .sources: SourcesView(model: model) { screen = .list }
        case .settings: SettingsView(model: model) { screen = .list }
        case .posting(let match): PostingTextView(model: model, match: match) { screen = .list }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Job Watcher").font(.headline)
                Spacer()
                if model.isChecking {
                    ProgressView().controlSize(.small)
                }
                Button("Check Now") {
                    Task { await model.checkNow() }
                }
                .disabled(model.isChecking || model.fetchAllowanceWarning != nil)
                Button {
                    screen = .sources
                } label: {
                    Image(systemName: "building.2")
                }
                .buttonStyle(.borderless)
                .help("Sources")
                Button {
                    screen = .settings
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Settings")
            }

            Text("\(model.matches.count) Matches · \(model.totalOpenPostings) open Postings from \(model.sources.count) Sources")
                .font(.caption)
                .foregroundStyle(.secondary)
            if model.isChecking {
                Text("Checking…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let finished = model.lastCheckFinished {
                Text("Last Check finished \(finished.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let next = model.nextDailyCheck {
                Text("Next Daily Check \(next.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let tooSoon = model.fetchAllowanceWarning {
                FetchAllowanceWarning(sources: tooSoon) { choice in
                    Task { await model.resolveFetchAllowanceWarning(choice) }
                }
            }
            if !model.sourcesSkipped.isEmpty {
                Text("Skipped \(model.sourcesSkipped.map(\.source.name).joined(separator: ", ")): read too recently")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(model.sourcesNotRead, id: \.source.id) { failure in
                Text(failure.message).font(.caption).foregroundStyle(.red)
            }
            if let problem = model.storeProblem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }
            if let errorMessage = model.errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(.red)
            }

            Divider()

            if model.matches.isEmpty {
                Text(model.lastCheckFinished == nil ? "Press Check Now to look for Matches." : "No Matches.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(model.matches) { match in
                            MatchRow(match: match) {
                                if match.posting.fullText != nil {
                                    screen = .posting(match)
                                } else {
                                    model.open(match)
                                }
                            }
                        }
                    }
                }
                .frame(height: min(CGFloat(model.matches.count) * 46, 420))
            }

            Divider()

            Button("Quit job-watcher") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .padding(12)
        .frame(width: 380)
    }
}

private struct MatchRow: View {
    let match: Match
    let open: () -> Void
    @State private var isHovered = false

    /// "Company · Location", with "Closed" first for a Closed Posting; empty when there's
    /// nothing to say, so the row has no blank line.
    private var subtitle: String {
        ([match.isClosed ? "Closed" : ""] + [match.posting.companyAndLocation])
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Circle()
                    .fill(match.isRead ? Color.clear : Color.accentColor)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 2) {
                    Text(match.posting.title)
                        .fontWeight(match.isRead ? .regular : .semibold)
                        .strikethrough(match.isClosed)
                        .foregroundStyle(match.isClosed ? .secondary : .primary)
                        .lineLimit(1)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isHovered ? Color.primary.opacity(0.08) : .clear, in: .rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(match.posting.url.absoluteString)
    }
}

/// A Posting's full text, for Sources whose Postings are free text, with a link to its Source.
private struct PostingTextView: View {
    let model: AppModel
    let match: Match
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("Back", action: done)
                Spacer()
                Button("Open on Hacker News") { model.open(match) }
            }
            Text(match.posting.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            if !match.posting.companyAndLocation.isEmpty {
                Text(match.posting.companyAndLocation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
            ScrollView {
                Text(match.posting.fullText ?? "")
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 380)
        }
        .padding(12)
        .frame(width: 380)
        .onAppear { model.showedText(of: match) }
    }
}

/// Check Now's warning about Sources read sooner than their Fetch Allowance permits (spec
/// stories 18–19). "Skip them" is the default button.
private struct FetchAllowanceWarning: View {
    let sources: [SourceWithinFetchAllowance]
    let choose: (FetchAllowanceChoice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Some Sources were read recently")
                .font(.callout.weight(.semibold))
            ForEach(sources, id: \.source.id) { tooSoon in
                Text("\(tooSoon.source.name) allows a read \(tooSoon.source.kind.fetchAllowance?.description ?? "less often"); next at \(tooSoon.readableAt.formatted(date: .omitted, time: .shortened)).")
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Check anyway") { choose(.checkAnyway) }
                Button("Skip them") { choose(.skipThem) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(8)
        .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 6))
    }
}
