import SwiftUI
import WidgetKit
import NotebookCore

@main
struct FromMyFatherWidgetBundle: WidgetBundle {
    var body: some Widget {
        ReturnedNoteWidget()
    }
}

struct ReturnedNoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ReturnedNoteWidget", provider: SnapshotProvider()) { entry in
            ReturnedNoteWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color("Ground")
                }
        }
        .configurationDisplayName(Copy.Widget.displayName)
        .description(Copy.Widget.description)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(
            date: Date(),
            snapshot: WidgetContent.snapshot(
                returned: nil,
                parts: nil,
                title: nil,
                appLockEnabled: false,
                dateLine: ""
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: Date(), snapshot: WidgetLoad.snapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: WidgetLoad.snapshot())
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct ReturnedNoteWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: family == .accessoryRectangular ? 2 : 8) {
            Text(entry.snapshot.heading)
                .font(family == .accessoryRectangular ? .caption.weight(.semibold) : .system(.subheadline, design: .serif))
                .foregroundStyle(Color("Ink"))
            if !entry.snapshot.dateLine.isEmpty, family != .accessoryRectangular {
                Text(entry.snapshot.dateLine)
                    .font(.caption)
                    .foregroundStyle(Color("Muted"))
            }
            Text(entry.snapshot.body)
                .font(family == .accessoryRectangular ? .caption : .system(.body, design: .serif))
                .foregroundStyle(Color("Ink"))
                .lineLimit(family == .systemSmall ? 4 : 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
