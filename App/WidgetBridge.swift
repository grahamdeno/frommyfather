import Foundation
import NotebookCore
import WidgetKit

/// Writes a small snapshot the widget can read. Only For them text is included, and only while the app lock is off.
/// The snapshot lives in the app group on this device; it is not part of the family copy.
enum WidgetBridge {
    static let suiteName = "group.com.grahamdeno.frommyfather"
    static let snapshotKey = "widgetSnapshot"

    @MainActor
    static func publish(from store: NotebookStore) {
        // Demo notes for screenshots never reach the widget.
        guard !store.screenshotDemo else { return }
        let returned = store.returned
        let snapshot = WidgetContent.snapshot(
            returned: returned,
            parts: returned.flatMap { store.parts(of: $0) },
            title: returned.flatMap { store.title(of: $0) },
            appLockEnabled: store.appLockEnabled,
            dateLine: returned.map { Dates.long($0.createdAt) } ?? ""
        )
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.set(data, forKey: snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func load() -> WidgetSnapshot {
        guard let data = UserDefaults(suiteName: suiteName)?.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return WidgetContent.snapshot(
                returned: nil,
                parts: nil,
                title: nil,
                appLockEnabled: false,
                dateLine: ""
            )
        }
        return snapshot
    }
}
