# PocketRep

**A personal strength coach for iPhone.** Tell it about yourself, and it builds your gym program, leads you through every set and works out what to lift next time. Everything is calculated on the phone: no account and no cloud AI.

![Three screens of the app: Today with the next session, a workout with its sets, and the progress of one exercise](Docs/Screenshots/screens.png)

[What it does](#what-it-does) · [How it decides](#how-it-decides) · [Your data](#your-data) · [For developers](#for-developers) · [Health notice](#health-notice) · [Credits](#credits)

## The idea

Anyone who starts at the gym has the same three questions: what should I do, how heavy should it be, and when do I add weight? PocketRep answers all three, so you only have to train.

## What it does

- **Builds your program.** Two short screens ask for your age, weight, height, sex, goal and experience. You pick the weekdays, two to five of them, and full body or a split where both fit. From this the app makes a plan for an ordinary gym.
- **Gives you a weight from day one.** Every exercise with weights starts with a careful estimate, in kilograms or pounds. One question after the first working set corrects it.
- **Leads the workout.** You see each set with its weight, a moving picture of the exercise, a short technique tip and a rest timer. An easy treadmill walk opens and closes every session.
- **Works from the Lock Screen.** Finish a set, pause or add rest without opening the app.
- **Moves you forward.** The next weights come from what you really lifted. Every sixth week is lighter.
- **Adapts to your life.** Say "short on time" or "something hurts", or come back after a break, and it offers a change. You see every change first and can undo it.
- **Shows your progress.** There is a chart for every exercise and a summary of every block of training.

The app speaks English and Russian. It opens in Russian on a Russian iPhone and in English on every other one.

## How it decides

**A small AI model chooses the exercises** of a new plan. It learned from 1,219 strength programs in open research articles, and it runs on the phone.

**Fixed rules do the rest.** They decide what the model may choose from, check its plan, and set the days, sets, weights and walks. If the plan of the model does not pass the check, the rules make the plan alone.

**What this does not prove.** No coach has reviewed the model or the app, and being close to the programs of studies does not prove better results. The exact numbers of sets and repetitions are the judgement of this project, based on the sources listed in the app. Starting weights are estimates, not medical or professional advice.

## Your data

Your profile, plan and workouts are saved on your iPhone, and the app never sends them. Reports about crashes and about how the app is used can be sent only after you say yes, and they never contain your body data or your results. If the app is ever to send more than you agreed to, it asks you again first. The [privacy policy](PRIVACY.md) lists everything, also [in Russian](PRIVACY.ru.md).

## Status

PocketRep is a personal portfolio project. It is not in the App Store, so to try it you build it with Xcode, as described below.

# For developers

**Stack:** Swift 6 language mode, SwiftUI, Observation, SwiftData in a `@ModelActor` with versioned migrations, Swift Charts, Live Activities, Swift Testing. The only dependencies are [PocketRepAI](https://github.com/KseniiaZharikova9/PocketRepAI) and the [Sentry SDK](https://github.com/getsentry/sentry-cocoa) (MIT).

**Start:** open `PocketRep.xcodeproj` in Xcode 27 or later, choose the scheme `PocketRep` and an iPhone simulator with iOS 26 or later, and press **⌘R**. The details are under [Run and test](#run-and-test).

**The two models** are in a package of their own, [PocketRepAI](https://github.com/KseniiaZharikova9/PocketRepAI). One chooses the exercises of a new plan and puts the choices for a swap in order, after the same movement. The other only records its forecast beside every result and changes nothing: all weights come from the rules. The README there says what they do and do not do, and the [list of versions](https://github.com/KseniiaZharikova9/PocketRepAI/blob/main/CHANGELOG.md) what each model learned from.

## Architecture

MVVM with coordinators. Dependencies go one way:

```
Features (View → ViewModel, Coordinator)
   ├─→ Domain    plain values and rules
   └─→ Data      TrainingStore → protocol TrainingRepository ← SwiftDataTrainingRepository
Services  adapters ─→ PocketRepAI (knows nothing about the app)
App       AppDependencies connects all of them
```

## Where is what

<details>
<summary>Every folder, and what the endings of names mean</summary>

| Folder | What is inside |
|---|---|
| `PocketRep/App` | The start: `PocketRepApp`, `RootView`, `AppCoordinator` (which screen the app opens with) and `AppDependencies`, the only place that creates concrete services. `UITestSupport` has the made-up user for UI tests; it is in Debug builds only, apart from the names of buttons. |
| `PocketRep/Features` | One folder for each part of the app: `Onboarding`, `Today`, `Plan`, `Workout`, `Adjust`, `History`, `ExerciseDemo`, `Settings`, `Privacy`, `Licences`. Inside: `…View`, `…ViewModel`, `…Coordinator` where screens lead to other screens, and `Components` with the small views of that part. |
| `PocketRep/Domain/Models` | Plain values: `TrainingPlan`, `TrainingDay`, `WorkoutDraft`, `WorkoutLog`, `Exercise`, `UserProfile`. |
| `PocketRep/Domain/Diagnostics` | What the app may log: closed lists of events, problems and timed work. |
| `PocketRep/Domain/Training` | The rules: `PlanBuilding`, `StartingWeights`, `Progression`, `NewBlock`, `Breaks`, `Adjustments`, `Validation`. No SwiftUI and no SwiftData. |
| `PocketRep/Data` | `TrainingStore` with its helpers `DraftSaver`, `PersonalPredictor` and `TrainingEventRecorder`, saving with SwiftData in `Persistence`, reading the JSON files in `Catalog`. |
| `PocketRep/Services` | Notifications, reminders, language and units, video, diagnostics, and the adapters between the app and the models of the package. |
| `PocketRep/DesignSystem` | Tokens (spacing, colours, type, icons), shared components and styles. |
| `PocketRep/Constants` | Named values by topic. |
| `PocketRep/Resources` | `Localization` (all texts), `TrainingData` (numbers of the rules with their sources), `ExerciseDemos`, `Assets`. |
| `PocketRepWidgets` | The Live Activity: `Workout` draws the state it gets from the app, `Motion` moves the exercise. |
| `PocketRepActivity` | What the app and the widget share: the state, the commands and the intent behind the buttons. |
| `Tools` | Scripts that make the pictures and the font for `Motion`. |
| `Docs` | Pictures for this page. |
| `PocketRepTests`, `PocketRepUITests` | The same folders as the app, plus `Support`, `CodeChecks`, `CaseReports` and `LongTerm`. UI tests: `Flows`, `Screens`, `Support`. |

### What the endings of names mean

- **View** shows, **ViewModel** decides what one screen shows, **Coordinator** owns the path and the sheets of one tab. Views ask the coordinator and never create the next screen themselves.
- **Store** is the state all screens share, **Repository** saves and loads. There is one of each: `TrainingStore` and `SwiftDataTrainingRepository`, behind the protocol `TrainingRepository`.
- **Builder** makes a value, **Rules** decide without a state of their own, **Validator** checks, **Adapter** connects the app to a package, **Service** talks to the system.

</details>

## One tap, from the view to the storage

<details>
<summary>What happens after "Done" under a set</summary>

"Done" under a set:

1. `WorkoutControls` calls `WorkoutViewModel.completeSet()`.
2. The view model marks the set in its `WorkoutDraft`, starts the rest and hands the draft to `TrainingStore.record(_:)`.
3. The store keeps the draft, so every screen shows it, and its `DraftSaver` saves it in the background with `TrainingRepository.save(_:)`.
4. `SwiftDataTrainingRepository`, an actor away from the main thread, writes it to `StoredDraft`.
5. If the app is closed now, the workout goes on from this set. "Finish" turns the draft into a `WorkoutLog` in `StoredWorkout`.

</details>

## One tap on the Lock Screen

<details>
<summary>What happens after a button on the Lock Screen</summary>

1. A button runs `WorkoutCommandIntent` in the process of the app. The system starts the app in the background if it was closed.
2. `WorkoutRemote` opens the plan if needed and hands the command to the same `WorkoutViewModel` the screen uses. A second tap for the same set is ignored.
3. `WorkoutActivityContent` turns the view model into texts and buttons, and `WorkoutActivityService` sends them to the Lock Screen.
4. While the app is asleep, the system itself shows the next set when the rest is over: it is already in the state as `stepAfterTimer`.

Live Activities play no video. `ExerciseMotionView` explains how timer texts move 50 small frames of a clip instead. After a new clip, run `Tools/make-exercise-motion.sh`.

</details>

## Saved data keeps its old names

<details>
<summary>Why some saved names differ from the code</summary>

Some saved names are older than the names in the code: the class `StoredProgram`, and fields such as `slot`, `ease`, `sessions` or `barAnswers`. They stay as they are because plans and workouts on phones already use them. `CodingKeys` connect them with the present names. A renamed class or field needs a migration and a test with an old database.

</details>

## Run and test

Open `PocketRep.xcodeproj` in Xcode 27 or later, choose the scheme `PocketRep` and an iPhone simulator with iOS 26 or later.

- **⌘R** runs the app. For a real iPhone, create `Signing.local.xcconfig` beside the project with `DEVELOPMENT_TEAM = <your team ID>`, and use a bundle identifier of your own.
- **⌘U** runs the unit tests and the tap tests. The tap tests are slow: they go through whole workouts in both languages.
- **On GitHub** every push to any branch runs all tests on iOS 27, and the unit tests and half of the tap tests on iOS 26 too (`.github/workflows/tests.yml`). `gh run download <run> -p 'screens-*'` gets pictures of the screens, and `results-*` has the result bundles for Xcode.

<details>
<summary>Slow tests, five years of training, and a new version of the models</summary>

- The video tests and the two big case reports are in the suite `OneAtATime`, so they run one after the other. The reports keep the main thread of the test process busy for minutes, and a video cannot start on a busy main thread.
- **Years of training.** `LongTermTests` lets invented people from `Fixtures/long-term-people.json` train with the real rules. The normal run has five months of each. Run the full five years after every change of the rules, and compare the reports before and after:

  ```bash
  TEST_RUNNER_LONG_TERM_DIR=/tmp/years xcodebuild test -scheme PocketRep -destination 'platform=iOS Simulator,name=<iPhone>' -only-testing:PocketRepTests/LongTermTests SWIFT_OPTIMIZATION_LEVEL=-O
  ```

  The folder has to exist. Everybody trains three times: without any question, with a yes to every offer, and with a no. The report has numbers for each exercise: the weights, how long there was no new best, missed repetitions, and assisted exercises that need no help any more. The people and their strength are a simple model, so compare versions of the rules with it, not real people. Strength in it does not depend on the rules, so it cannot show that an offer makes anybody stronger.
- The two models have their own tests in [PocketRepAI](https://github.com/KseniiaZharikova9/PocketRepAI). The app uses one exact version of it. To take a new model, change the version under Package Dependencies in Xcode, run the tests, and commit the project together with `Package.resolved`. To try a change before it has a version, drag a local copy of the package into the project in Xcode; it replaces the published one until you remove it.

</details>

## Training log

<details>
<summary>What a workout keeps</summary>

Every workout keeps what was planned and what was done: each set with its weight, repetitions, time and whether it was done or skipped, warm-up sets, the reason for an easier workout, and corrections. Swaps, plan changes and answers in Adjust are dated events. The log holds IDs and numbers only and never leaves the device.

</details>

## Diagnostics

<details>
<summary>Sentry: code, consent, address and settings</summary>

Crashes, errors, log lines and metrics go to [Sentry](https://sentry.io), if the user agrees and the build has an address.

- **Code.** Everything logs through the protocol `AppLogger`. It takes only `AppEvent`, `AppProblem` and `AppWork`, never free text, so body data and results cannot get in by accident. `ConsoleLogger` writes to the log of the phone, `SentryReporter` sends. Only `SentryReporter` and `SentryConnection` know Sentry.
- **Consent.** `DiagnosticsService` starts Sentry only after a yes. The app asks after the first workout. The switch is in Settings > Privacy. [PRIVACY.md](PRIVACY.md) and [PRIVACY.ru.md](PRIVACY.ru.md) say what is sent. Change them together with the lists. When more is sent than before, raise `PrivacyConstants.diagnosticsVersion`, and everyone who agreed is asked again.
- **Countries.** In the App Stores of `PrivacyConstants.countriesWithoutDiagnostics` the app neither asks nor sends. Until the App Store has told the country, Sentry does not start.
- **Address.** Create `Sentry.local.xcconfig` beside the project with `SENTRY_DSN = <key>@<host>/<project>`, without `https://`. Git ignores the file. Without it the app sends nothing and does not ask.
- **Settings of the Sentry project.** Security & Privacy: prevent storing of IP addresses, data scrubber on, and an advanced rule that removes anything from `$user.geo.**`. Without the rule Sentry adds the city and the country it works out from the connection.
- **Readable crashes.** Sentry needs the debug symbols of every released build. After archiving, with the [Sentry CLI](https://cli.sentry.dev/getting-started/) and its token in `SENTRY_AUTH_TOKEN`:

  ```bash
  sentry debug-files upload --org <organization> --project <project> <archive>.xcarchive/dSYMs
  ```
- **A new event** is a case in `AppEvent`. Never give it body data, protected areas, answers about pain, exercises, weights or repetitions.

</details>

## Rules for this project

<details>
<summary>Texts, numbers, design, formatting and errors</summary>

- **Texts** live in `Resources/Localization/*.xcstrings` under stable keys, never in Swift. Tests use the keys too.
- **No bare numbers.** Values with sources are in `Resources/TrainingData/*.json`. Choices of the app are in `Constants`, visual values are tokens, and a value used by one type is a named constant at its top. `BareNumberTests` reports a new number without a name. Expected values in tests may be plain numbers.
- **Dark, monochrome, one focus per screen.** Navigation, tabs, sheets and wheels are native, and colour is used only for errors, switches and one muted guide colour. The guide marks small texts, counts and small arrows, never whole buttons or large numbers, and never says anything alone. Every screen must work at the largest text size.
- **Look at the result.** `ScreenPhotoTests` saves a picture of every screen, also at the largest text size.
- **One format.** `xcrun swift-format format -i -r PocketRep PocketRepTests PocketRepUITests PocketRepTestSupport` uses `.swift-format`: 140 characters a line.
- **SOLID within MVVM.** One job per type, dependencies passed in, and a protocol only where a second implementation or a test needs it.
- **No crashes by design.** Errors are typed cases without sentences, shown through the catalog and logged privately. Saved data is never deleted to recover from an error.

</details>

## Health notice

PocketRep is a personal portfolio project, not a medical device and not medical advice. No doctor or qualified coach has reviewed it, and its safety checks can miss things. Ask a doctor before you start if you have a health condition, are pregnant or have not trained for a long time, and stop when something hurts. You use it at your own risk.

## Credits

- **Exercise animations:** made for this app. The body, its rig and skin weights come from the assets of [MakeHuman](https://static.makehumancommunity.org) and [MPFB](https://static.makehumancommunity.org/mpfb.html), which are CC0; part of them was taken from the copy inside [Anny](https://github.com/naver/anny) by NAVER. The gym machines are generic models without brands. The technique was compared with published guides, but no human trainer has reviewed it.
- **Starting weights:** one source is the data of "Long-term time-course of strength adaptation to minimal dose resistance training" by James Steele, James Fisher, Jürgen Giessing, Patroklos Androulakis-Korakakis, Milo Wolf, Bram Kroeske and Rob Reuters, with training logs of fit20 International BV ([OSF](https://osf.io/jn6ay/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). Changes: only percentiles of first sessions were calculated for this app, and the data itself is not here. The authors have not reviewed or endorsed the app. All sources are in `StartingWeights.json`.
- **Rules:** the sources are listed in the app under "Sources", and in the JSON files of `Resources/TrainingData`.
- **The two models:** data and licences are in the [README of PocketRepAI](https://github.com/KseniiaZharikova9/PocketRepAI#data-and-credits). The 1,219 articles behind the choice of exercises are credited in its [ProgrammeSources.csv](https://github.com/KseniiaZharikova9/PocketRepAI/blob/2.0.0/ProgrammeSources.csv).

The same credits are in the app under Settings > Licences. `SentryLicence.txt` holds the licence texts of Sentry 9.38.0: replace it when the package is updated.

The raw research data and the training scripts are not in this repository.

## Licence

The code is under the [MIT License](LICENSE). The research data behind the starting weights and the models stays under the licences of its authors, named in the credits above.
