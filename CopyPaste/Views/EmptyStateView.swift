import SwiftUI

// MARK: - EmptyStateView
/// Shown when no clipboard entries exist yet.
///
/// ## Apple-Native Pattern: ContentUnavailableView
/// Introduced in iOS 17, `ContentUnavailableView` is Apple's standard component
/// for empty states. It automatically handles:
/// - Dynamic Type scaling
/// - VoiceOver semantics
/// - Dark/light mode
/// - Consistent spacing with other system views
///
/// Using it instead of a custom VStack ensures the empty state feels
/// native and maintenance-free across iOS versions.

struct EmptyStateView: View {

    var body: some View {
        ContentUnavailableView {
            Label("No Clips Yet", systemImage: "doc.on.clipboard")
        } description: {
            Text("Copy something in any app, then come back here.")
        }
    }
}

#Preview {
    EmptyStateView()
}
