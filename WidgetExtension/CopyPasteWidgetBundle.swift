import WidgetKit
import SwiftUI

/// Entry point for the CopyPaste Widget Extension.
///
/// ## Widget Bundles
/// A `WidgetBundle` groups one or more widgets that ship inside the same
/// extension target. iOS discovers this via the `@main` attribute.
@main
struct CopyPasteWidgetBundle: WidgetBundle {
    var body: some Widget {
        CopyPasteWidget()
    }
}
