import SwiftUI

/// A soft band behind the status bar on screens without a navigation bar, so content never scrolls visibly
/// under the clock. The same band as behind the floating progress bar on Today.
struct StatusBarBlur: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            Rectangle()
                .fill(.regularMaterial)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                // Zero height in the layout: ignoring the top safe area stretches it over exactly the status bar.
                .frame(height: 10)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

extension View {
    func statusBarBlur() -> some View { modifier(StatusBarBlur()) }
}
