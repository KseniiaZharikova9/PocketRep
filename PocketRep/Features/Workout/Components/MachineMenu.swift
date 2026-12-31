import SwiftUI

/// The weight step of this machine, and a fresh start on another one.
struct MachineMenu: View {
    let model: WorkoutViewModel
    let machine: MachineSettings
    let exercise: Exercise
    @Environment(\.locale) private var locale

    var body: some View {
        let step = machine.stepKg ?? exercise.load.rules.stepKg
        Menu {
            Picker(
                selection: Binding {
                    step
                } set: { new in
                    Task { await model.setStep(new) }
                }
            ) {
                ForEach(exercise.load.rules.stepChoicesKg, id: \.self) { Text(verbatim: Units.kilograms($0, locale: locale)).tag($0) }
            } label: {
                Text(.machineStep)
            }
            .pickerStyle(.menu)
            if let heaviest = machine.heaviest(of: machine.current) {
                Toggle(isOn: isHeaviest(heaviest)) {
                    Text(.machineHeaviestIs(weight: Units.kilograms(heaviest, locale: locale)))
                }
            } else if let weight = model.weightOnTheMachine {
                Toggle(isOn: isHeaviest(weight)) { Text(.machineHeaviest(weight: Units.kilograms(weight, locale: locale))) }
            }
            if model.canChangeMachine {
                Picker(
                    selection: Binding {
                        machine.current
                    } set: { new in
                        Task { await model.selectMachine(new) }
                    }
                ) {
                    ForEach(machine.numbers, id: \.self) { Text(.machineNumber(number: $0)).tag($0) }
                } label: {
                    Text(.machineChoice)
                }
                .pickerStyle(.menu)
                Button(.machineOther, systemImage: Icon.more) { Task { await model.selectMachine(nil) } }
            }
        } label: {
            Text(.machineMenu(number: machine.current, step: Units.kilograms(step, locale: locale)))
        }
        .secondaryActionStyle()
    }

    private func isHeaviest(_ weight: Double) -> Binding<Bool> {
        Binding {
            machine.heaviest(of: machine.current) != nil
        } set: { isOn in
            Task { await model.setHeaviest(isOn ? weight : nil) }
        }
    }
}
