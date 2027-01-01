import XCTest

/// The app with a made-up user in memory, and the few things every screen needs: find, tap, read and look.
@MainActor
final class SampleApp {
    /// In the order of the tab bar. The system does not pass identifiers on to its buttons.
    enum Tab: Int { case today, plan, history }

    static let patience: TimeInterval = 10
    private static let launchPatience: TimeInterval = 30
    private static let briefPatience: TimeInterval = 3
    private static let briefPause: TimeInterval = 0.5
    private static let mostSwipes = 12
    private static let mostPages = 30
    /// From above the fixed buttons to below the top bar. Shorter than what is in sight, so no card is passed unseen.
    private static let pageDragStart = CGVector(dx: 0.5, dy: 0.75)
    private static let pageDragEnd = CGVector(dx: 0.5, dy: 0.25)
    /// Buttons fixed to the bottom cover what is below this part of the screen.
    private static let clearShare = 0.85
    private static let backButton = "BackButton"
    private static let homeScreen = "com.apple.springboard"
    private static let textSizeKey = "-UIPreferredContentSizeCategoryName"
    /// The names of scroll bars, tool bars and symbols come from the system and follow the phone.
    private static let readableTypes: Set<XCUIElement.ElementType> = [
        .staticText, .button, .navigationBar, .textField, .searchField, .switch, .picker, .pickerWheel, .datePicker, .alert,
    ]

    private(set) var text: CatalogText
    private(set) var language: AppLanguage
    private let test: XCTestCase
    private let app = XCUIApplication()

    init(
        _ test: XCTestCase, language: AppLanguage, days: Int, finishedWorkouts: Int, daysSinceLastWorkout: Int? = nil,
        repsInReserve: Int? = nil, story: SampleStory = .asPlanned, restInSeconds: Int? = nil, textSize: UIContentSizeCategory? = nil,
        asksAboutDiagnostics: Bool = false
    ) {
        self.test = test
        self.language = language
        text = Self.text(language)
        test.continueAfterFailure = false
        app.launchEnvironment = [
            SampleKey.days.rawValue: "\(days)", SampleKey.finishedWorkouts.rawValue: "\(finishedWorkouts)",
            SampleKey.language.rawValue: language.rawValue, SampleKey.story.rawValue: story.rawValue,
        ]
        app.launchEnvironment[SampleKey.repsInReserve.rawValue] = repsInReserve.map(String.init)
        app.launchEnvironment[SampleKey.restInSeconds.rawValue] = restInSeconds.map(String.init)
        app.launchEnvironment[SampleKey.daysSinceLastWorkout.rawValue] = daysSinceLastWorkout.map(String.init)
        if let textSize { app.launchArguments = [Self.textSizeKey, textSize.rawValue] }
        if asksAboutDiagnostics { app.launchEnvironment[SampleKey.asksAboutDiagnostics.rawValue] = "1" }
        app.launch()
        XCTAssert(app.tabBars.firstMatch.waitForExistence(timeout: Self.launchPatience))
    }

    func quit() { app.terminate() }

    private static func text(_ language: AppLanguage) -> CatalogText {
        CatalogText(language: language.rawValue, locale: language.locale, bundle: Bundle(for: SampleApp.self))
    }

    /// In the settings on Today, or in the menu of the first screen. From here on, texts are expected in the new language.
    func change(to language: AppLanguage) throws {
        if exists(.languageMenu) {
            tapInFront(.languageMenu)
            try tapMenuRow(language == .english ? .languageEnglish : .languageRussian)
        } else {
            tapInFront(.settings)
            tap(.languageChoice(language.rawValue))
            tapInFront(.closeSettings)
            waitUntilGone(.closeSettings)
        }
        self.language = language
        text = Self.text(language)
    }

    /// The system does not pass identifiers on to the rows of a menu.
    func tapMenuRow(_ title: LocalizedStringResource) throws {
        let row = app.buttons[try text(title)].firstMatch
        wait(for: row)
        row.tap()
    }

    func openSettings() {
        open(.today)
        tapInFront(.settings)
        wait(for: .closeSettings)
    }

    func startOver() {
        openSettings()
        tap(.startOver)
        tapInFront(.confirmStartOver)
    }

    // MARK: Find

    func button(_ id: ElementID) -> XCUIElement { app.buttons[id.name].firstMatch }
    func element(_ id: ElementID) -> XCUIElement { app.descendants(matching: .any)[id.name].firstMatch }
    func exists(_ id: ElementID) -> Bool { button(id).exists }
    func appears(_ id: ElementID) -> Bool { button(id).waitForExistence(timeout: Self.briefPatience) }

    func isSelected(_ id: ElementID) -> Bool { button(id).isSelected }

    func isOn(_ id: ElementID) -> Bool { app.switches[id.name].firstMatch.value as? String == "1" }

    /// The switch itself is at the end of its row.
    func flip(_ id: ElementID) {
        app.switches[id.name].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    /// The answers to all offers of a new block, from top to bottom.
    func offers(accepts: Bool) -> [ElementID] {
        let pattern = NSPredicate(format: "identifier LIKE %@", ElementID.offerAnswer("*", accepts: accepts).name)
        wait(for: app.buttons.matching(pattern).firstMatch)
        return app.buttons.matching(pattern).allElementsBoundByIndex.compactMap { button in
            button.identifier.split(separator: ".").dropLast().last.map { .offerAnswer(String($0), accepts: accepts) }
        }
    }

    /// All texts between the bars, read at once.
    var readableTexts: [String] { (try? app.scrollViews.firstMatch.snapshot()).map(Self.labels) ?? [] }

    /// All texts from here to the end of the page, also of cards that are made only when they come on screen.
    func textsToTheEnd() throws -> Set<String> {
        var texts: Set<String> = []
        try scrollToTheEnd { page in
            texts.formUnion(Self.labels(page))
            return true
        }
        return texts
    }

    /// Scrolls until the text is there. False when the page ends without it.
    func finds(_ resource: LocalizedStringResource) throws -> Bool {
        let label = try label(resource)
        var isFound = false
        try scrollToTheEnd { _ in
            isFound = label.exists
            return !isFound
        }
        return isFound
    }

    /// Looks at the page and scrolls on, until it does not move any more or `goesOn` is false.
    private func scrollToTheEnd(_ goesOn: (any XCUIElementSnapshot) throws -> Bool) throws {
        var before: [CGRect]?
        for _ in 0..<Self.mostPages {
            let page = try app.scrollViews.firstMatch.snapshot(), places = Self.frames(page)
            guard try goesOn(page), places != before else { return }
            before = places
            app.coordinate(withNormalizedOffset: Self.pageDragStart).press(
                forDuration: 0, thenDragTo: app.coordinate(withNormalizedOffset: Self.pageDragEnd), withVelocity: .default,
                thenHoldForDuration: Self.briefPause)
        }
        XCTFail("The page has no end")
    }

    private static func frames(_ element: any XCUIElementSnapshot) -> [CGRect] {
        (readableTypes.contains(element.elementType) ? [element.frame] : []) + element.children.flatMap(frames)
    }

    /// The weight and the repetitions of a set, as VoiceOver reads them.
    func numbers(in id: ElementID) -> [Double] {
        let value = button(id).value as? String ?? ""
        return value.matches(of: /\d+(\.\d+)?/).compactMap { Double($0.0) }
    }

    // MARK: Tap

    func tap(_ id: ElementID) {
        let element = button(id)
        wait(for: element)
        scroll(to: element)
        element.tap()
    }

    /// Until the page does not move any more. The button is a part of it.
    func scrollToTheEnd(_ id: ElementID) {
        var before = CGRect.null
        for _ in 0..<Self.mostSwipes where before != button(id).frame {
            before = button(id).frame
            app.swipeUp(velocity: .fast)
        }
        waitUntilStill(id)
    }

    /// For alerts, dialogs and bars, which do not scroll.
    func tapInFront(_ id: ElementID) {
        wait(for: button(id))
        button(id).tap()
    }

    /// The workout goes on later. Waits until its screen is gone, because a tap below it would be lost.
    func leaveWorkoutOpen() {
        tapInFront(.closeWorkout)
        tapInFront(.keepWorkout)
        XCTAssertTrue(button(.closeWorkout).waitForNonExistence(timeout: Self.patience))
    }

    func back() { app.navigationBars.buttons[Self.backButton].firstMatch.tap() }

    /// Pulls a sheet down without answering it. The button is in its top bar.
    func closeSheet(with topButton: ElementID) {
        let middle = CGVector(dx: 0.5, dy: 0.5)
        let bar = app.navigationBars.containing(.button, identifier: topButton.name).firstMatch.coordinate(withNormalizedOffset: middle)
        bar.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)))
    }

    func open(_ tab: Tab) { app.tabBars.buttons.element(boundBy: tab.rawValue).tap() }

    // MARK: Read

    func shows(_ resource: LocalizedStringResource) throws -> Bool { try label(resource).exists }

    @discardableResult func expect(_ resource: LocalizedStringResource) throws -> XCUIElement {
        let label = try label(resource)
        wait(for: label)
        return label
    }

    /// Also scrolls to it.
    func reveal(_ resource: LocalizedStringResource) throws { scroll(to: try expect(resource)) }

    func expectTitle(_ resource: LocalizedStringResource) throws { wait(for: app.navigationBars[try text(resource)]) }

    func expectNoTitle(_ resource: LocalizedStringResource) throws {
        XCTAssert(app.navigationBars[try text(resource)].waitForNonExistence(timeout: Self.patience))
    }

    /// Everything on the screen and in its bars, also what VoiceOver reads.
    func expectNoForeignText(_ place: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let labels = Self.labels(try app.snapshot())
        XCTAssertGreaterThan(labels.count, 0, file: file, line: line)
        for label in labels {
            let words = try text.foreignWords(in: [label])
            if !words.isEmpty { XCTFail("\(place) in \(language): \(label)", file: file, line: line) }
        }
    }

    /// The same for a long page, from here to its end.
    func expectNoForeignTextToTheEnd(_ place: String, file: StaticString = #filePath, line: UInt = #line) throws {
        try scrollToTheEnd { _ in
            try expectNoForeignText(place, file: file, line: line)
            return true
        }
    }

    private static func labels(_ element: any XCUIElementSnapshot) -> [String] {
        let isOfTheApp = readableTypes.contains(element.elementType)
        let own = isOfTheApp ? [element.label, element.placeholderValue ?? "", element.value as? String ?? ""] : []
        return own.filter { !$0.isEmpty } + element.children.flatMap(labels)
    }

    // MARK: Wait and look

    func wait(for id: ElementID) { wait(for: element(id)) }

    func waitUntilGone(_ id: ElementID, timeout: TimeInterval = SampleApp.patience) {
        XCTAssert(button(id).waitForNonExistence(timeout: timeout), id.name)
    }

    /// Until nothing moves it any more.
    func waitUntilStill(_ id: ElementID) {
        wait(for: id)
        var before = CGRect.null
        while before != button(id).frame {
            before = button(id).frame
            Thread.sleep(forTimeInterval: Self.briefPause)
        }
    }

    func photo(_ name: String) { add(app.screenshot(), name) }

    private func add(_ screenshot: XCUIScreenshot, _ name: String) {
        let photo = XCTAttachment(screenshot: screenshot)
        photo.name = "\(language.rawValue)-\(name)"
        photo.lifetime = .keepAlways
        test.add(photo)
    }

    /// Leaves the app, pulls down the cards of the Lock Screen and comes back.
    /// - Returns: whether the text is on them.
    @discardableResult func lookAtTheLockScreen(_ name: String, for resource: LocalizedStringResource) throws -> Bool {
        let system = XCUIApplication(bundleIdentifier: Self.homeScreen)
        XCUIDevice.shared.press(.home)
        XCTAssert(app.wait(for: .runningBackground, timeout: Self.patience) || app.state == .runningBackgroundSuspended)
        let top = system.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0))
        top.press(forDuration: 0.1, thenDragTo: system.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.9)))
        Thread.sleep(forTimeInterval: Self.briefPatience)
        add(XCUIScreen.main.screenshot(), name)
        let words = NSPredicate(format: "label CONTAINS %@", try text(resource))
        let isShown = system.descendants(matching: .any).matching(words).firstMatch.exists
        XCTContext.runActivity(named: "\(name): \(isShown)") { _ in }
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssert(app.wait(for: .runningForeground, timeout: Self.patience))
        return isShown
    }

    private func wait(for element: XCUIElement) { XCTAssert(element.waitForExistence(timeout: Self.patience), "\(element)") }

    private func label(_ resource: LocalizedStringResource) throws -> XCUIElement {
        let parts = try text.parts(of: resource).map { NSPredicate(format: "label CONTAINS %@", $0) }
        return app.staticTexts.matching(NSCompoundPredicate(andPredicateWithSubpredicates: parts)).firstMatch
    }

    private func scroll(to element: XCUIElement) {
        for _ in 0..<Self.mostSwipes where !isClear(element) {
            let before = element.frame
            app.swipeUp(velocity: .slow)
            // It is at the end of the page or fixed in its place.
            if element.isHittable, element.frame == before { return }
        }
        // A sheet can start below its first card.
        for _ in 0..<Self.mostSwipes where !element.isHittable { app.swipeDown(velocity: .slow) }
    }

    private func isClear(_ element: XCUIElement) -> Bool { element.isHittable && element.frame.maxY < app.frame.maxY * Self.clearShare }
}
