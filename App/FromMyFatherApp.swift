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
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if let message = store.loadError {
                ErrorScreen(message: message)
            } else if store.hasStarted {
                MainView()
            } else {
                WelcomeView()
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        // Private notes lock as the app goes to the background; the cover stays up through that change so the app
        // switcher's picture never holds private text.
        .privacyCover(showsPrivate: store.privateUnlocked || phase == .background)
        // Face ID is asked for only once the scene is active, so iOS doesn't refuse the first prompt at launch.
        .onChange(of: phase, initial: true) { _, now in
            if now == .active { Task { await store.promptForAppLockIfNeeded() } }
        }
    }
}

/// Covers private text when the app is not active, so it never shows in the app switcher. In a sheet holding private
/// writing, it also covers the text after private notes lock, until they are unlocked again; the text is kept. While
/// covered, the text underneath is hidden from VoiceOver and can't be typed into. `close`, when given, offers a plain
/// word to leave the sheet from the cover.
struct PrivacyCover: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @Environment(NotebookStore.self) private var store
    let showsPrivate: Bool
    /// The store's lock count when the sheet opened or was last unlocked; nil for screens that don't lock.
    let openedAtEpoch: Int?
    var close: (() -> Void)?

    private var lockedSinceOpen: Bool {
        guard let openedAtEpoch else { return false }
        return store.lockEpoch > openedAtEpoch && !store.privateUnlocked
    }

    /// The app lock covers every screen, sheets included, whatever they show.
    private var covered: Bool { store.appLocked || (showsPrivate && (phase != .active || lockedSinceOpen)) }

    func body(content: Content) -> some View {
        content
            .disabled(covered)
            .accessibilityHidden(covered)
            .overlay {
                if covered {
                    ZStack(alignment: .topLeading) {
                        Theme.ground.ignoresSafeArea()
                        if phase == .active {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(store.appLocked ? Copy.AppLock.locked : Copy.Write.lockedCover)
                                    .font(Theme.reading)
                                    .foregroundStyle(Theme.ink)
                                    .accessibilityAddTraits(.isHeader)
                                UnlockButton()
                                if let close, !store.appLocked {
                                    WordButton(title: Copy.Write.closeLocked, action: close)
                                }
                            }
                            .padding(Theme.pad)
                            .padding(.top, 40)
                        }
                    }
                }
            }
    }
}

extension View {
    func privacyCover(showsPrivate: Bool, openedAtEpoch: Int? = nil, close: (() -> Void)? = nil) -> some View {
        modifier(PrivacyCover(showsPrivate: showsPrivate, openedAtEpoch: openedAtEpoch, close: close))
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
