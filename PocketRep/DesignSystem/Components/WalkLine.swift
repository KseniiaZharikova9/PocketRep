import SwiftUI

/// The walks of a workout in one line each, for the screens before a workout.
struct WalkLine: View {
    let place: Walks.Place
    let walk: Walk
    @Environment(\.locale) private var locale

    var body: some View {
        Label {
            Text(place.line(minutes: Units.minutes(walk.minutes, locale: locale), speed: Units.speed(walk.speedKmh, locale: locale)))
        } icon: {
            Image(systemName: Icon.walk)
        }
        .font(Typography.rowTitle)
        .elementID(.walkLine(place.rawValue))
    }
}
