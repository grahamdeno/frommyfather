import SwiftUI

@main
struct FromMyFatherApp: App {
    @State private var store = NotebookStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(Theme.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                store.becameActive()
            case .background:
                store.didEnterBackground()
                // Ask iOS for time to finish the family copy before the app is suspended.
                let time = BackgroundTime(name: "FamilyCopy")
                Task {
                    await store.exportNow()
                    time.end()
                }
            default:
                break
            }
        }
    }
}

struct RootView: View {
    @Environment(NotebookStore.self) private var store

    var body: some View {
        Group {
            if let message = store.loadError {
                ErrorScreen(message: message)
            } else if store.hasStarted {
                HomeView()
            } else {
                WelcomeView()
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .task { store.becameActive() }
    }
}

struct ErrorScreen: View {
    let message: String

    var body: some View {
        Text(message)
            .font(Theme.reading)
            .foregroundStyle(Theme.ink)
            .padding(Theme.pad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Asks iOS for time to finish the family copy after the app leaves the screen, and ends it exactly once: when the
/// copy finishes, or when iOS says time is up (the next save or visit copies again).
@MainActor
final class BackgroundTime {
    private var id: UIBackgroundTaskIdentifier = .invalid

    init(name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
