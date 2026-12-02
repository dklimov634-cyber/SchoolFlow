import ActivityKit
import SwiftUI
import WidgetKit

@main
struct SchoolWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SchoolActivity.self) { context in
            VStack(alignment: .leading, spacing: 6) {
                Text(context.isStale ? "Открой SchoolFlow для обновления" : context.state.phase)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    details(context.state)
                    Spacer(minLength: 16)
                    timer(context)
                        .font(.title2.bold())
                        .frame(maxWidth: 105, alignment: .trailing)
                }
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    details(context.state)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timer(context).frame(maxWidth: 72)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.isStale ? "Открой SchoolFlow для обновления" : context.state.phase)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "book.fill")
                    .accessibilityLabel("SchoolFlow")
            } compactTrailing: {
                timer(context).frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "book.fill")
                    .accessibilityLabel("SchoolFlow")
            }
        }
    }

    private func details(_ state: SchoolActivity.ContentState) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(state.title).font(.headline).lineLimit(1)
            if !state.room.isEmpty {
                Text("Каб. \(state.room)").font(.caption).lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func timer(_ context: ActivityViewContext<SchoolActivity>) -> some View {
        let now = Date()
        if !context.isStale && now < context.state.deadline {
            Text(timerInterval: now...context.state.deadline, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        } else {
            Image(systemName: "arrow.clockwise")
                .accessibilityLabel("Обновить расписание")
        }
    }
}
