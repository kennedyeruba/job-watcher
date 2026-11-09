import SwiftUI
import WatcherCore

/// The filter settings, shown in the popover in place of the list.
struct SettingsView: View {
    let model: AppModel
    let done: () -> Void

    @State private var country = ""
    @State private var city = ""
    @State private var regions = ""
    @State private var countsNoStatedLocation = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Settings").font(.headline)
                Spacer()
                Button("Done", action: done)
            }
            ScrollView {
                settings
                    .padding(.trailing, 8)
            }
            .frame(height: 520)
        }
        .padding(12)
        .frame(width: 380)
        .onAppear {
            showSavedSettings()
            Task { await model.refreshSystemSettings() }
        }
        .onChange(of: countsNoStatedLocation) { _, counts in
            model.changeLocationFilter { $0.countsNoStatedLocation = counts }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Launch at Login").font(.subheadline.weight(.semibold))
            Toggle(isOn: Binding(get: { model.launchAtLogin != .off }, set: { model.setLaunchAtLogin($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Job Watcher when you log in")
                    Text(model.launchAtLogin == .awaitingApproval
                         ? "Waiting for your approval in System Settings › Login Items."
                         : "So Daily Checks keep running after a restart.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if model.launchAtLogin == .awaitingApproval {
                Button("Open Login Items") { LaunchAtLogin.openLoginItemsSettings() }
                    .controlSize(.small)
            }

            Divider()

            Text("Daily Check").font(.subheadline.weight(.semibold))
            Text("Checks every Source once a day. If your Mac is asleep or off then, it checks as soon as it wakes.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, verticalSpacing: 6) {
                GridRow {
                    Text("Time")
                    DatePicker("Time", selection: dailyCheckTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.stepperField)
                        .labelsHidden()
                        .fixedSize()
                }
                if let next = model.nextDailyCheck {
                    GridRow {
                        Text("Next")
                        Text(next.formatted(.relative(presentation: .named)).capitalizedFirst
                             + ", " + next.formatted(date: .omitted, time: .shortened))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Divider()

            RoleFilterSection(model: model)

            Divider()

            Text("Location Filter").font(.subheadline.weight(.semibold))
            VStack(alignment: .leading, spacing: 8) {
                ForEach(LocationFilter.Option.allCases, id: \.self) { option in
                    OptionRow(
                        title: option.title,
                        explanation: option.explanation,
                        isSelected: model.locationFilter.option == option
                    ) {
                        model.changeLocationFilter { $0.option = option }
                    }
                }
            }

            Toggle(isOn: $countsNoStatedLocation) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Count roles with no stated location")
                    Text("Roles listed only as “Remote”, or with no location at all.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            Text("Home Region").font(.subheadline.weight(.semibold))
            Text("Where you are. Open to my region accepts roles naming your country or city, or one of these regions.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, verticalSpacing: 6) {
                GridRow {
                    Text("Country")
                    TextField("Ghana", text: $country)
                }
                GridRow {
                    Text("City")
                    TextField("Accra", text: $city)
                }
                GridRow {
                    Text("Regions")
                    TextField("Africa, EMEA", text: $regions)
                }
            }
            HStack {
                Spacer()
                Button("Save Home Region") {
                    let home = editedHomeRegion
                    model.changeLocationFilter { $0.homeRegion = home }
                }
                .disabled(editedHomeRegion == model.locationFilter.homeRegion)
            }
        }
    }

    /// The Daily Check time as a date today, for the picker.
    private var dailyCheckTime: Binding<Date> {
        Binding {
            Calendar.current.date(
                bySettingHour: model.dailyCheckTime.hour, minute: model.dailyCheckTime.minute, second: 0, of: Date()
            ) ?? Date()
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            model.setDailyCheckTime(DailyCheckTime(hour: parts.hour ?? 8, minute: parts.minute ?? 0))
        }
    }

    private var editedHomeRegion: HomeRegion {
        HomeRegion(
            country: country.trimmingCharacters(in: .whitespaces),
            city: city.trimmingCharacters(in: .whitespaces),
            regions: regions.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        )
    }

    private func showSavedSettings() {
        countsNoStatedLocation = model.locationFilter.countsNoStatedLocation
        let home = model.locationFilter.homeRegion
        country = home.country
        city = home.city
        regions = home.regions.joined(separator: ", ")
    }
}

private struct OptionRow: View {
    let title: String
    let explanation: String
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

private extension LocationFilter.Option {
    var title: String {
        switch self {
        case .openToMyRegion: "Open to my region"
        case .anyRemote: "Any remote"
        case .anywhere: "Anywhere"
        }
    }

    /// Spec story 34.
    var explanation: String {
        switch self {
        case .openToMyRegion: "Worldwide roles, roles open to a region that contains your Home Region, or roles in your country or city."
        case .anyRemote: "Any role marked remote, wherever it is restricted to."
        case .anywhere: "No location filtering."
        }
    }
}

private extension String {
    /// "in 16 hours" → "In 16 hours".
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
