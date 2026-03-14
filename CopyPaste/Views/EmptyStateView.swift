import SwiftUI

/// Shown when no clipboard entries exist yet. Uses Apple's ContentUnavailableView.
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
