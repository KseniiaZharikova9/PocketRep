import SwiftUI

/// Days the user wants to train on, and one reminder for them. Both can be left out.
struct TrainingDaysCard: View {
    let reminders: ReminderService
    @Environment(\.locale) private var locale

    var body: some View {
        CardSection(title: .reminderDays) {
            ChipGroup(
                options: Weekday.inOrder(of: .current(in: locale)), title: \.title, isSelected: reminders.settings.days.contains,
                elementID: { .weekday($0.rawValue) }, onTap: reminders.toggle)
            Note(text: .reminderDaysHelp)
            if !reminders.settings.days.isEmpty {
                Toggle(isOn: isOn) { Text(.reminderSwitch).font(Typography.rowTitle) }.tint(Palette.switchOn).elementID(.reminderSwitch)
                if reminders.settings.isOn {
                    DatePicker(selection: time, displayedComponents: .hourAndMinute) { Text(.reminderTime).font(Typography.rowTitle) }
                }
                if reminders.isRefused { Note(text: .reminderRefused) }
            }
        }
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
