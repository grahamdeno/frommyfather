import SwiftUI

@main
struct KeptApp: App {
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
                let task = UIApplication.shared.beginBackgroundTask(withName: "FamilyCopy")
                Task {
                    await store.exportNow()
                    UIApplication.shared.endBackgroundTask(task)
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
