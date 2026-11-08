import AppKit
import SwiftUI
import WatcherCore

struct MenuContent: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("job-watcher").font(.headline)
                Spacer()
                if model.isChecking {
                    ProgressView().controlSize(.small)
                }
                Button("Check Now") {
                    Task { await model.checkNow() }
                }
                .disabled(model.isChecking)
            }

            if let finished = model.lastCheckFinished {
                Text("Last Check finished \(finished.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(model.sourcesNotRead, id: \.source.id) { failure in
                Text(failure.message).font(.caption).foregroundStyle(.red)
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
                            MatchRow(match: match) { model.open(match) }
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

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 2) {
                Text(match.posting.title).lineLimit(1)
                Text(match.posting.companyAndLocation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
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
