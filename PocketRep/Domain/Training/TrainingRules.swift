/// The rules the builder of the plan and the validator share, so neither depends on the other.
struct TrainingRules: Sendable {
    let catalog: ExerciseCatalog
    let effort: EffortRules
    let starting: any StartingWeightAdvising
    let selector: ExerciseSelector
    let order: ExerciseOrderRules
    let numbers: TrainingRuleValues
    let scheme: SetScheme
    /// Nil when the file cannot be read.
    let walks: WalkRules?
    /// Nil when the file cannot be read. Then nothing is offered at a new block.
    let progress: ProgressRules?

    init(
        catalog: ExerciseCatalog, starting: any StartingWeightAdvising, numbers: TrainingRuleValues, scheme: SetScheme, walks: WalkRules?,
        progress: ProgressRules?, ordering: any ExerciseOrdering = CatalogExerciseOrdering()
    ) {
        self.catalog = catalog
        self.starting = starting
        effort = EffortRules()
        selector = ExerciseSelector(catalog: catalog, starting: starting, ordering: ordering)
        order = ExerciseOrderRules(catalog: catalog, numbers: numbers)
        self.numbers = numbers
        self.scheme = scheme
        self.walks = walks
        self.progress = progress
    }
}
