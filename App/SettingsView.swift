import PaceCore
import SwiftUI
import WidgetKit

struct SettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var settings =
        PaceStore.load()
        ?? PaceSettings(
            plan: PacePlan(kickoff: Campus.today, pace: .months24), milestone: .m0, milestoneStartedOn: nil)
    @State private var today = Campus.today
    @State private var intraDeadline = Date.now
    @State private var addingDays = false
    @State private var saveError: String?

    /// While editing, the pace may be one whose deadline has passed: it is saved only on opening the app.
    private var current: PaceSettings { settings.updated(on: today) }
    private var status: MilestoneStatus { current.status(on: today) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    summaryCard
                    IntraSection()
                    planSection
                    calibrationSection
                    adjustmentsSection
                }
                .padding(16)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .background { Rectangle().fill(.paceBackground).ignoresSafeArea() }
            .navigationTitle("42 Widget")
            .sheet(isPresented: $addingDays) {
                AddDaysView { settings.plan.adjustments.append($0) }
            }
        }
        // The only color is the state of the deadline.
        .tint(.primary)
        .campusEnvironment()
        .onAppear {
            settings = current
            intraDeadline = status.deadline.campusDate
        }
        .onChange(of: settings) { _, new in
            do {
                try PaceStore.save(new)
                saveError = nil
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                saveError = error.localizedDescription
            }
            intraDeadline = new.updated(on: today).status(on: today).deadline.campusDate
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                today = Campus.today
                settings = settings.updated(on: today)
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 20) {
                DaysRing(status: status).frame(width: 116, height: 116)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Deadline").font(.callout).fontWeight(.medium).foregroundStyle(.secondary)
                    Text(status.deadline.fullText).font(.title).fontWeight(.semibold).monospacedDigit()
                    Text(verbatim: "Milestone \(status.milestone.rawValue) · Pace \(current.plan.pace.rawValue)")
                    Text("End of core: \(current.plan.deadline(for: .m6).fullText)").foregroundStyle(.secondary)
                }
                .font(.callout)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            if let missed = current.missedPace { missedPaceNotice(missed) }
            if let saveError {
                Label("Could not save: \(saveError)", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
        }
        .padding(.vertical, 8)
        .background { StateLight(tint: status.tint).padding(-20) }
        .settingsCard()
        .clipShape(.rect(cornerRadius: 14, style: .continuous))
    }

    private func missedPaceNotice(_ missed: Pace) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                "The deadline of pace \(missed.rawValue) passed, so this is now pace \(current.plan.pace.rawValue). Check it on the intra.",
                systemImage: "exclamationmark.triangle"
            )
            .font(.callout)
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("OK") {
                    var new = current
                    new.missedPace = nil
                    settings = new
                }
                if let next = Milestone(rawValue: settings.milestone.rawValue + 1) {
                    Button("I finished the milestone in time") {
                        var new = current
                        new.plan.pace = missed
                        new.milestone = next
                        new.milestoneStartedOn = nil
                        new.missedPace = nil
                        settings = new
                    }
                }
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    private var planSection: some View {
        CardSection("Plan") {
            VStack(spacing: 10) {
                SettingRow("Kickoff (KO)") {
                    DatePicker("Kickoff (KO)", selection: dayBinding($settings.plan.kickoff), displayedComponents: .date)
                }
                SettingRow("Pace") {
                    Picker(
                        "Pace",
                        selection: Binding(
                            get: { settings.plan.pace },
                            set: {
                                settings.plan.pace = $0
                                settings.missedPace = nil
                            }
                        )
                    ) {
                        ForEach(Pace.allCases, id: \.self) { Text("\($0.rawValue) months").tag($0) }
                    }
                    .fixedSize()
                }
                SettingRow("Current milestone") {
                    Picker("Current milestone", selection: $settings.milestone) {
                        ForEach(Milestone.allCases, id: \.self) { Text("Milestone \($0.rawValue)").tag($0) }
                    }
                    .fixedSize()
                    .onChange(of: settings.milestone) {
                        settings.milestoneStartedOn = nil
                        settings.missedPace = nil
                    }
                }
                SettingRow("I know when the milestone started") {
                    Toggle(
                        "I know when the milestone started",
                        isOn: Binding(
                            get: { settings.milestoneStartedOn != nil },
                            set: { settings.milestoneStartedOn = $0 ? today : nil }
                        )
                    )
                    .toggleStyle(.switch)
                    // White on white with the tint of the window.
                    .tint(.gray)
                }
                if let start = settings.milestoneStartedOn {
                    SettingRow("Milestone start") {
                        DatePicker(
                            "Milestone start",
                            selection: dayBinding(
                                Binding(
                                    get: { start }, set: { settings.milestoneStartedOn = $0 }
                                )), displayedComponents: .date)
                    }
                }
            }
            .settingsCard()
        }
    }

    private var calibrationSection: some View {
        CardSection("Calibration") {
            VStack(alignment: .leading, spacing: 10) {
                SettingRow("Deadline on the intra") {
                    DatePicker("Deadline on the intra", selection: $intraDeadline, displayedComponents: .date)
                }
                Button("Match the intra") {
                    settings.plan.calibrate(
                        milestone: settings.milestone, intraDeadline: Day(intraDeadline, in: Campus.timeZone))
                    settings.missedPace = nil
                }
                .buttonStyle(PillButtonStyle())
                let days = settings.plan.calibrationDays
                if abs(days) == 1 {
                    CardNote(
                        "Current calibration: \(Campus.format.signed(days)) day. Use the date the intra shows for the current milestone."
                    )
                } else {
                    CardNote(
                        "Current calibration: \(Campus.format.signed(days)) days. Use the date the intra shows for the current milestone."
                    )
                }
            }
            .settingsCard()
        }
    }

    private var adjustmentsSection: some View {
        CardSection("Extra days") {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(settings.plan.adjustments) { adjustment in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(adjustment.note.isEmpty ? adjustment.reason.label : adjustment.note)
                            Text(verbatim: "\(adjustment.reason.label) · \(adjustment.grantedOn.fullText)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Campus.format.signed(adjustment.days)).fontWeight(.semibold).monospacedDigit()
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            settings.plan.adjustments.removeAll { $0.id == adjustment.id }
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                    }
                }
                Button("Add days", systemImage: "plus") { addingDays = true }.buttonStyle(PillButtonStyle())
                CardNote("Add only the days that the intra deadline did not include yet when you calibrated.")
            }
            .settingsCard()
        }
    }

    private func dayBinding(_ day: Binding<Day>) -> Binding<Date> {
        Binding(get: { day.wrappedValue.campusDate }, set: { day.wrappedValue = Day($0, in: Campus.timeZone) })
    }
}

private struct AddDaysView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var days = 1
    @State private var reason = DayAdjustment.Reason.compensation
    @State private var date = Date.now
    @State private var note = ""
    let onAdd: (DayAdjustment) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Days: \(days)", value: $days, in: 1...180)
                Picker("Reason", selection: $reason) {
                    ForEach(DayAdjustment.Reason.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                DatePicker("Given on", selection: $date, displayedComponents: .date)
                TextField("Note (optional)", text: $note)
            }
            .formStyle(.grouped)
            .navigationTitle("Extra days")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(
                            DayAdjustment(
                                days: days, reason: reason, grantedOn: Day(date, in: Campus.timeZone), note: note))
                        dismiss()
                    }
                }
            }
        }
        // A sheet does not get these from the view that opens it.
        .campusEnvironment()
        #if os(macOS)
            .frame(width: 380, height: 300)
        #endif
    }
}

private extension View {
    /// Date pickers in campus time and in the format of the app's language.
    func campusEnvironment() -> some View {
        environment(\.timeZone, Campus.timeZone).environment(\.locale, Campus.format.locale)
    }
}

extension DayAdjustment.Reason {
    var label: String {
        switch self {
        case .compensation: String(localized: "Compensation")
        case .event: String(localized: "Event")
        case .bonus: String(localized: "Bonus")
        case .freeze: String(localized: "Freeze")
        case .other: String(localized: "Other")
        }
    }
}
