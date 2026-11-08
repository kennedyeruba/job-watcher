import SwiftUI
import WatcherCore

/// Edits the Role Filter's include and exclude keywords.
struct RoleFilterSection: View {
    let model: AppModel

    @State private var include = ""
    @State private var exclude = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Role Filter").font(.subheadline.weight(.semibold))
            Text("A title matches when it has any include keyword and no exclude keyword, as whole words, ignoring case. Separate keywords with commas.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Include").font(.caption.weight(.medium))
            TextField("engineer, developer", text: $include, axis: .vertical)
                .lineLimit(2...6)
            Text("Exclude").font(.caption.weight(.medium))
            TextField("manager, recruiter", text: $exclude, axis: .vertical)
                .lineLimit(2...6)

            HStack {
                Button("Restore Defaults") {
                    show(.default)
                    model.changeRoleFilter(to: .default)
                }
                Spacer()
                Button("Save Keywords") {
                    model.changeRoleFilter(to: edited)
                }
                .disabled(edited == model.roleFilter)
            }
        }
        .onAppear { show(model.roleFilter) }
        .onChange(of: model.roleFilter) { _, saved in show(saved) }
    }

    private var edited: RoleFilter {
        RoleFilter(include: keywords(in: include), exclude: keywords(in: exclude))
    }

    private func keywords(in text: String) -> [String] {
        text.split { $0 == "," || $0.isNewline }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func show(_ filter: RoleFilter) {
        include = filter.include.joined(separator: ", ")
        exclude = filter.exclude.joined(separator: ", ")
    }
}
