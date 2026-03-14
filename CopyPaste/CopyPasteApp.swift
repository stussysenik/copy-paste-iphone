import SwiftUI
import SwiftData

// MARK: - CopyPasteApp
/// The app entry point. Wires SwiftData, ClipboardMonitor, and scene lifecycle.
///
/// ## Architecture: Single-Screen App
/// CopyPaste follows System Directive #1 (Single Responsibility): one screen,
/// one purpose — clipboard history. No tabs, no navigation stack, no settings.
///
/// ## Lifecycle → Polling Bridge
/// `scenePhase` is the SwiftUI-native way to observe app lifecycle:
/// - `.active` → start polling (app is visible and interactive)
/// - `.inactive` / `.background` → stop polling (conserve battery)
///
/// This replaces the UIKit pattern of observing UIApplication notifications
/// (willEnterForeground, didEnterBackground) with a declarative property.
///
/// ## SwiftData Container
/// `.modelContainer(for:)` creates the SQLite-backed store automatically.
/// The container is shared via the environment, so @Query and modelContext
/// are available throughout the view hierarchy.

@main
struct CopyPasteApp: App {

    /// SwiftData model container — the persistence engine.
    /// Created once at launch; the underlying SQLite database lives in the app's
    /// default Application Support directory.
    let modelContainer: ModelContainer

    /// The clipboard polling engine. Initialized with the container's main context.
    @State private var monitor: ClipboardMonitor

    /// Tracks app foreground/background state for polling control.
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Initialize SwiftData container
        let container: ModelContainer
        do {
            container = try ModelContainer(for: ClipboardEntry.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        self.modelContainer = container

        // Initialize the clipboard monitor with the main context
        let monitor = ClipboardMonitor(modelContext: container.mainContext)
        _monitor = State(initialValue: monitor)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: monitor)
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                // App foregrounded — start watching clipboard
                monitor.startPolling()
            case .inactive, .background:
                // App backgrounded — stop polling to conserve battery
                monitor.stopPolling()
            @unknown default:
                break
            }
        }
    }
}
