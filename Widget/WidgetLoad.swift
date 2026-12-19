import Foundation
import NotebookCore

/// Reads the snapshot the app wrote into the shared app group. Never opens the notebook file.
enum WidgetLoad {
    static let suiteName = "group.com.grahamdeno.frommyfather"
    static let snapshotKey = "widgetSnapshot"

    static func snapshot() -> WidgetSnapshot {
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
