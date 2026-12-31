# PocketRepAI

Two small models for PocketRep. They run on the device, use no network and know nothing about the app.
Neither of them builds a training plan. The plan, the starting weights, the sets and the walks are fixed rules in the app.

| Library | Does | Does not |
|---|---|---|
| `PersonalAbility` | Learns from one person's log how many repetitions a load allows. | Never changes a load: the app only keeps the prediction beside the result. `mayBeUsed` stays false until nine predictions were compared with a result, while it is no better than "the same as last time", after 14 days without training and in an easier week. |
| `MovementRanking` | Puts exercises that the rules already allow in an order, as a suggestion for a swap. | Never adds an exercise, and does not choose the exercises of a plan. |

## Use

```swift
let prediction = PersonalAbilityModel().prediction(history: records, series: "leg-press#1", load: 60, on: .now, isEasyWeek: false)

let order = try MovementRanker().replacements(for: "leg-press", in: workout, allowed: choices, person: person)
```

`MovementRanker()` throws a `MovementModelError` when its file cannot be used. The app then goes on with its rules alone.

An earlier version could advise to keep a load. In simulations about half of those decisions were wrong, so that was taken out.

`PersonalAbility` stores nothing. It reads the log again for every prediction, so a corrected set always counts.

## Data and credits

- `PersonalAbility` has no trained file. Its settings were chosen on training logs of fit20 International BV, published by James Steele and co-authors ([OSF](https://osf.io/jn6ay/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). The logs are not in this repository.
- `MovementModel.json` was trained on 562 strength programmes, each from an article with a [CC BY](https://creativecommons.org/licenses/by/4.0/) licence in PubMed Central. All of them are credited in [ModelArticles.csv](ModelArticles.csv). Only the list of exercises, the sex, the age and the training level were read from an article; the package contains no text from them. The authors have not reviewed or endorsed the model.
- Another 152 programmes from CC BY articles were kept apart for testing. There the network found the exercise that was taken out of a session in 82% of cases, the most common exercise in 75% and the rules of the app in 58%.

## Tests

```bash
swift test
```

The expected numbers come from separate versions of both models written with numpy.
