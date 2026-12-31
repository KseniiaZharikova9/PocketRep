import Foundation
import PersonalAbility

/// Connects the model of the package with the types of the app.
struct PersonalAbilityAdapter: StrengthPredicting {
    private let model: PersonalAbilityModel
    let comparedPredictionsBeforeUse: Int

    init(settings: PersonalAbilityModel.Settings = .init()) {
        model = PersonalAbilityModel(settings: settings)
        comparedPredictionsBeforeUse = settings.comparedPredictionsBeforeUse
    }

    func prediction(records: [StrengthRecord], series: String, loadKg: Double, on date: Date, isEasyWeek: Bool) -> StrengthPrediction? {
        model.prediction(history: records.map(AbilityRecord.init), series: series, load: loadKg, on: date, isEasyWeek: isEasyWeek)
            .map { StrengthPrediction(repsToLimit: $0.repsToLimit, mayBeUsed: $0.mayBeUsed, comparedPredictions: $0.comparedPredictions) }
    }
}

private extension AbilityRecord {
    init(_ record: StrengthRecord) {
        self.init(
            series: record.series, date: record.date, load: record.loadKg, reps: record.reps, plannedReps: record.plannedReps,
            repsInReserve: record.repsInReserve, isFailed: record.isFailed, isEasyWeek: record.isEasyWeek)
    }
}
