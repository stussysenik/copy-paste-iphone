import SwiftUI
import SwiftData
import BackgroundTasks

/// App entry point. Wires SwiftData, ClipboardMonitor, and background refresh.
@main
struct CopyPasteApp: App {

    /// Background task identifier — must match BGTaskSchedulerPermittedIdentifiers in Info.plist.
    static let bgTaskIdentifier = "com.stussysenik.copypaste.refresh"

    let modelContainer: ModelContainer
    @State private var monitor: ClipboardMonitor
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container: ModelContainer
        do {
            container = try SharedContainer.makeSharedContainer()
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        self.modelContainer = container

        let monitor = ClipboardMonitor(modelContext: container.mainContext)
        _monitor = State(initialValue: monitor)

        // Register background refresh task
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.bgTaskIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else { return }
            Task { @MainActor in
                monitor.backgroundCheck()
                refreshTask.setTaskCompleted(success: true)
            }
            // Schedule the next one
            Self.scheduleBackgroundRefresh()
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(monitor: monitor)
        }
        .modelContainer(modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                monitor.startPolling()
            case .background:
                monitor.stopPolling()
                Self.scheduleBackgroundRefresh()
            case .inactive:
                monitor.stopPolling()
            @unknown default:
                break
            }
        }
    }

    /// Requests a background app refresh (~15 min intervals, best-effort).
    static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: bgTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
