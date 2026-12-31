import Charts
import SwiftUI

struct MuscleVolume: Identifiable {
    let muscle: MuscleGroup
    let sets: Int
    var id: MuscleGroup { muscle }
}

struct WeeklySetsCard: View {
    let volumes: [MuscleVolume]
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = Artwork.chartRowHeight

    var body: some View {
        CardSection(title: .programWeeklySets) {
            // Long names do not fit beside bars at accessibility sizes, so the numbers stand alone there.
            if dynamicTypeSize.isAccessibilitySize { list } else { chart }
        }
    }

    private var list: some View {
        ForEach(volumes) { item in
            LabeledContent {
                Text(item.sets, format: .number).foregroundStyle(Color.accentColor)
            } label: {
                Text(item.muscle.title).foregroundStyle(Color.accentColor)
            }
        }
    }

    /// The names stand in their own column with the same row height, so each one lines up with its bar.
    private var chart: some View {
        HStack(alignment: .top, spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(volumes) { item in
                    Text(item.muscle.title)
                        .font(Typography.rowDetail)
                        .captionColor()
                        .fixedSize()
                        .frame(height: rowHeight)
                }
            }
            .accessibilityHidden(true)
            bars.frame(height: rowHeight * CGFloat(volumes.count))
        }
    }

    private var bars: some View {
        Chart(volumes) { item in
            BarMark(
                x: .value(Text(.programWeeklySets), item.sets),
                y: .value(Text(.programMuscle), item.muscle.title.string(in: locale)),
                height: .fixed(Artwork.barThickness)
            )
            .foregroundStyle(Color.accentColor)
            .clipShape(.capsule)
            .annotation(position: .trailing, spacing: Spacing.small) {
                Text(item.sets, format: .number).font(Typography.rowDetail.monospacedDigit())
            }
            .accessibilityLabel(Text(item.muscle.title))
            .accessibilityValue(Text(item.sets, format: .number))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
    }
}
