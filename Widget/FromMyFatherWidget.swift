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
        if family == .accessoryRectangular {
            // The Lock Screen can be read by anyone holding the phone: a heading only, never note text or a date.
            Text(entry.snapshot.lockScreenLine)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color("Ink"))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(entry.snapshot.heading)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(Color("Ink"))
                if !entry.snapshot.dateLine.isEmpty {
                    Text(entry.snapshot.dateLine)
                        .font(.caption)
                        .foregroundStyle(Color("Muted"))
                        .privacySensitive()
                }
                // Hidden by iOS while the phone is locked; shown after Face ID unlocks it.
                Text(entry.snapshot.body)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(Color("Ink"))
                    .lineLimit(family == .systemSmall ? 4 : 6)
                    .privacySensitive(entry.snapshot.kind == .note)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
