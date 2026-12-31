extension Array where Element: Hashable {
    /// Puts a screen on top. A second quick tap on the same row opens nothing more.
    mutating func open(_ route: Element) {
        if last != route { append(route) }
    }
}
