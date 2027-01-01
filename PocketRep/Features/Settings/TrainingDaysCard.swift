import SwiftUI

/// The days the user trains on, and one reminder for them. The days belong to the plan, so they are changed there.
struct TrainingDaysCard: View {
    let reminders: ReminderService
    let isBlocked: Bool
    let onChange: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        CardSection(title: .reminderDays) {
            Button(action: onChange) { SettingsRow(title: days) }.buttonStyle(.plain).disabled(isBlocked).elementID(.trainingDays)
            if !reminders.settings.days.isEmpty {
                Toggle(isOn: isOn) { Text(.reminderSwitch).font(Typography.rowTitle) }.tint(Palette.switchOn).elementID(.reminderSwitch)
                if reminders.settings.isOn {
                    DatePicker(selection: time, displayedComponents: .hourAndMinute) { Text(.reminderTime).font(Typography.rowTitle) }
                }
                if reminders.isRefused { Note(text: .reminderRefused) }
            }
        }
    }

    private var days: LocalizedStringResource {
        let chosen = Weekday.inOrder(of: .current(in: locale)).filter(reminders.settings.days.contains)
        guard !chosen.isEmpty else { return .onboardingChoose }
        return .trainingDaysList(
            days: chosen.map { $0.title.string(in: locale) }.formatted(.list(type: .and, width: .narrow).locale(locale)))
    }

    private var isOn: Binding<Bool> {
        Binding {
            reminders.settings.isOn
        } set: { isOn in
            Task { await reminders.setOn(isOn) }
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminders.settings.hour, minute: reminders.settings.minute, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            reminders.setTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
        }
    }
}
