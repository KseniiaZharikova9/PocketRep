import Foundation
import PersonalAbility
import Testing

/// Made-up training logs, dated by days from a fixed start.
private enum SampleLog {
    static let series = "a"
    static let load = 60.0
    static let startLoad = 50.0
    static let weeklyGrowth = 1.02
    static let daysPerWeek = 7
    private static let start = Date(timeIntervalSince1970: 1_700_000_000)
    private static let secondsPerDay = 86_400.0

    static func date(ofDay day: Int) -> Date { start.addingTimeInterval(Double(day) * secondsPerDay) }

    static func record(
        _ series: String = series, day: Int, load: Double, reps: Int = 8, plannedReps: Int = 8, repsInReserve: Int? = 2,
        isFailed: Bool = false, isEasyWeek: Bool = false
    ) -> AbilityRecord {
        AbilityRecord(
            series: series, date: date(ofDay: day), load: load, reps: reps, plannedReps: plannedReps, repsInReserve: repsInReserve,
            isFailed: isFailed, isEasyWeek: isEasyWeek)
    }

    /// One set a week, with a steady growth of the load.
    static func growing(weeks: Int) -> [AbilityRecord] {
        (0..<weeks).map { week in record(day: week * daysPerWeek, load: startLoad * pow(weeklyGrowth, Double(week))) }
    }

    static func constant(weeks: Int, repsInReserve: Int? = 2) -> [AbilityRecord] {
        (0..<weeks).map { week in record(day: week * daysPerWeek, load: startLoad, repsInReserve: repsInReserve) }
    }
}

struct PersonalAbilityModelTests {
    private static let tolerance = 1e-9
    private let model = PersonalAbilityModel()

    private func predict(
        _ history: [AbilityRecord], series: String = SampleLog.series, load: Double = SampleLog.load, onDay day: Int,
        isEasyWeek: Bool = false
    ) -> AbilityPrediction? {
        model.prediction(history: history, series: series, load: load, on: SampleLog.date(ofDay: day), isEasyWeek: isEasyWeek)
    }

    /// The expected numbers come from a separate version written with numpy.
    @Test func theNumbersMatchTheReference() throws {
        let history = (0..<30).map { index in
            let isPress = index % 2 == 1
            return SampleLog.record(
                isPress ? "press" : "row", day: index * 3 + index % 3, load: 40 + 2.5 * Double(index / 4) + (isPress ? 10 : 0),
                reps: 8 + (index * 7) % 4, plannedReps: 10, repsInReserve: (index * 5) % 4)
        }
        let press = try #require(predict(history, series: "press", load: 60, onDay: 95))
        let row = try #require(predict(history, series: "row", load: 55, onDay: 95))
        #expect(abs(press.repsToLimit - 17.429630202697492) < Self.tolerance)
        #expect(abs(row.repsToLimit - 10.759948093762972) < Self.tolerance)
        #expect(press.mayBeUsed && row.mayBeUsed)
    }

    @Test func itStaysSilentUntilNinePredictionsWereCompared() throws {
        let early = try #require(predict(SampleLog.growing(weeks: 9), onDay: 63))
        #expect(!early.mayBeUsed && early.comparedPredictions == 8)
        let ready = try #require(predict(SampleLog.growing(weeks: 10), onDay: 70))
        #expect(ready.mayBeUsed && ready.comparedPredictions == PersonalAbilityModel.Settings().comparedPredictionsBeforeUse)
        #expect(abs(ready.repsToLimit - 10.13460925538312) < Self.tolerance)
    }

    @Test func withoutHistoryOrLoadThereIsNoPrediction() {
        let history = SampleLog.growing(weeks: 12)
        #expect(predict([], onDay: 1) == nil)
        #expect(predict(history, series: "another machine", onDay: 90) == nil)
        #expect(predict(history, load: 0, onDay: 90) == nil)
    }

    @Test(arguments: [nil, 4])
    func anUnknownReserveProvesNothing(repsInReserve: Int?) {
        #expect(predict(SampleLog.constant(weeks: 40, repsInReserve: repsInReserve), onDay: 280) == nil)
    }

    /// Then the simple guess "the same as last time" is just as good.
    @Test func constantStrengthKeepsItSilent() throws {
        #expect(try #require(predict(SampleLog.constant(weeks: 40), onDay: 280)).mayBeUsed == false)
    }

    @Test func aFailedSetIsAKnownLimit() throws {
        let failed = SampleLog.record(day: 0, load: SampleLog.load, reps: 5, repsInReserve: nil, isFailed: true)
        let prediction = try #require(predict([failed], onDay: 7))
        #expect(abs(prediction.repsToLimit - 5) < Self.tolerance)
    }

    @Test func itStaysSilentAfterABreakAndInAnEasyWeek() throws {
        let history = SampleLog.growing(weeks: 20), lastDay = 19 * SampleLog.daysPerWeek
        #expect(try #require(predict(history, onDay: lastDay + 13)).mayBeUsed)
        #expect(try #require(predict(history, onDay: lastDay + 14)).mayBeUsed == false)
        #expect(try #require(predict(history, onDay: lastDay + 7, isEasyWeek: true)).mayBeUsed == false)
    }

    @Test func itFallsSilentAgainWhenTheGrowthStops() throws {
        let growing = SampleLog.growing(weeks: 20)
        #expect(try #require(predict(growing, onDay: 140)).mayBeUsed)
        let lastLoad = SampleLog.startLoad * pow(SampleLog.weeklyGrowth, 19)
        let wavering = (20..<60).map { week in
            SampleLog.record(day: week * SampleLog.daysPerWeek, load: lastLoad * (week.isMultiple(of: 2) ? 1.03 : 0.97))
        }
        let history = growing + wavering
        let states = (21...60).compactMap { weeks in predict(Array(history.prefix(weeks)), onDay: weeks * SampleLog.daysPerWeek)?.mayBeUsed
        }
        #expect(states.contains(false))
    }

    @Test func aCorrectedSetCountsAndTheOrderOfTheLogDoesNot() {
        let history = SampleLog.growing(weeks: 12)
        var corrected = history
        corrected[11] = SampleLog.record(day: 77, load: 40)
        #expect(predict(history, onDay: 84) != predict(corrected, onDay: 84))
        #expect(predict(history, onDay: 84) == predict(history.reversed(), onDay: 84))
    }

    @Test func setsFromTheAskedDateOnAreIgnored() {
        #expect(predict(SampleLog.growing(weeks: 12), onDay: 77) == predict(SampleLog.growing(weeks: 11), onDay: 77))
    }

    @Test func lessHelpIsAHarderLoad() throws {
        let bodyWeight = 70.0
        let history = (0..<5).map { week in SampleLog.record("dip", day: week * SampleLog.daysPerWeek, load: bodyWeight - 30) }
        let sameHelp = try #require(predict(history, series: "dip", load: bodyWeight - 30, onDay: 35))
        let lessHelp = try #require(predict(history, series: "dip", load: bodyWeight - 20, onDay: 35))
        #expect(lessHelp.repsToLimit < sameHelp.repsToLimit)
    }
}
