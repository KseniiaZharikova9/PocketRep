# PocketRepAI

Two small models for PocketRep. They run on the device, use no network and know nothing about the app.
One of them chooses the exercises of a new plan, inside the rules of the app. The days, the order, the starting weights, the sets and the walks are fixed rules in the app.

| Library | Does | Does not |
|---|---|---|
| `PersonalAbility` | Learns from one person's log how many repetitions a load allows. | Never changes a load: the app only keeps the prediction beside the result. `mayBeUsed` stays false until nine predictions were compared with a result, while it is no better than "the same as last time", after 14 days without training and in an easier week. |
| `MovementChoice` | Says how well every movement fits into a workout that still has free places: for a new plan, and for the choices of a swap. | Knows no rules. What is allowed, what a week needs and how often an exercise may come is decided and checked in the app. |

## Use

```swift
let prediction = PersonalAbilityModel().prediction(history: records, series: "leg-press#1", load: 60, on: .now, isEasyWeek: false)

let person = TrainedPerson(sex: .female, age: 34, isTrained: false)
let scores = try MovementModel().scores(for: WorkoutInput(person: person, movements: ["row"], placesLeft: ["quads": 1, "chest": 1]))
```

`MovementModel()` throws a `MovementModelError` when its file cannot be used. The app then goes on with its rules alone.

An earlier version could advise to keep a load. In simulations about half of those decisions were wrong, so that was taken out.

`PersonalAbility` stores nothing. It reads the log again for every prediction, so a corrected set always counts.

## Data and credits

- `PersonalAbility` has no trained file. Its settings were chosen on training logs of fit20 International BV, published by James Steele and co-authors ([OSF](https://osf.io/jn6ay/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). The logs are not in this repository.
- `PlanModel.json` was trained on 1,219 strength programmes, each from another article in PubMed Central with a [CC BY](https://creativecommons.org/licenses/by/4.0/) or [CC0](https://creativecommons.org/publicdomain/zero/1.0/) licence. All of them are credited in [ProgrammeSources.csv](ProgrammeSources.csv). A program read only facts from an article: the list of exercises, the sex, the age and the training level. The package contains no text from them. The authors have not reviewed or endorsed the model.

### How good is it

These numbers belong to a version trained on 909 of the programmes and tested once on the other 310. They say how much of a real programme was found again.

| | Fill a workout | Find an exercise that was taken out |
|---|---|---|
| The model | 76.9% | 77.6% |
| The most common movements in the articles | 73.8% | 67.2% |
| The fixed rotation of the app | 49.5% | 61.1% |

The file in this package was trained on all 1,219, so it has no test number of its own. The articles describe mostly untrained people and full-body workouts. Being close to them does not prove better results, and no coach has reviewed the plans.

## Tests

```bash
swift test
```

The expected numbers come from separate versions of both models written in Python.
