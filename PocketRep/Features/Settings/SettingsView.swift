import SwiftUI

/// Everything about the app and the user that is not a workout. The only place for it.
struct SettingsView: View {
    private enum Route: Hashable { case sources, privacy, licences }

    let store: TrainingStore
    let catalog: ExerciseCatalog
    let language: LanguageService
    let now: () -> Date
    let onStartOver: () async -> Void
    @State private var changesPlan = false
    @State private var confirmsReset = false
    @Environment(ReminderService.self) private var reminders: ReminderService?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CardScreen {
                CardSection(title: .languageTitle) {
                    ChipGroup(
                        options: AppLanguage.allCases, title: \.title, isSelected: { $0 == language.current },
                        elementID: { .languageChoice($0.rawValue) }, onTap: language.select)
                }
                CardSection(title: .settingsUnits) {
                    ChipGroup(
                        options: WeightUnit.allCases, title: \.title, isSelected: { $0 == language.weightUnit },
                        elementID: { .unitChoice($0.rawValue) }, onTap: language.select)
                    Note(text: .settingsUnitsHelp)
                }
                if let reminders { TrainingDaysCard(reminders: reminders) }
                VStack(spacing: 0) {
                    Button {
                        changesPlan = true
                    } label: {
                        SettingsRow(title: .settingsYourData)
                    }
                    .disabled(store.draft != nil)
                    .elementID(.yourData)
                    Divider()
                    NavigationLink(value: Route.privacy) { SettingsRow(title: .privacyTitle) }.elementID(.privacy)
                    Divider()
                    NavigationLink(value: Route.sources) { SettingsRow(title: .sourcesTitle) }.elementID(.sources)
                    Divider()
                    NavigationLink(value: Route.licences) { SettingsRow(title: .licencesTitle) }.elementID(.licences)
                }
                .buttonStyle(.plain)
                .padding(.vertical, -Spacing.small)
                .card()
                if store.draft != nil { Note(text: .planChangeBlocked) }
                Button(.programStartOver, systemImage: Icon.startOver) { confirmsReset = true }
                    .secondaryActionStyle()
                    .elementID(.startOver)
                    .confirmationDialog(Text(.programStartOverQuestion), isPresented: $confirmsReset, titleVisibility: .visible) {
                        Button(.programStartOverConfirm, role: .destructive, action: startOver).elementID(.confirmStartOver)
                    }
            }
            .screenTitle(.settingsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .sources: SourcesView().logsScreen(.sources)
                case .privacy: PrivacyView()
                case .licences: LicencesView().logsScreen(.licences)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.guideClose, systemImage: Icon.close) { dismiss() }.elementID(.closeSettings)
                }
            }
            .sheet(isPresented: $changesPlan) {
                PlanSettingsView(model: PlanSettingsViewModel(store: store, catalog: catalog, now: now)).logsScreen(.planSettings)
            }
        }
        .logsScreen(.settings)
    }

    private func startOver() {
        Task {
            dismiss()
            await onStartOver()
        }
    }
}

private struct SettingsRow: View {
    let title: LocalizedStringResource

    var body: some View {
        HStack {
            Text(title).font(Typography.rowTitle)
            Spacer()
            Image(systemName: Icon.opensDetail).font(Typography.caption).guideColor().accessibilityHidden(true)
        }
        .frame(minHeight: TouchTarget.comfortable)
        .contentShape(.rect)
    }
}
