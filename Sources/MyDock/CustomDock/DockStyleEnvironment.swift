import SwiftUI

private struct DockWidgetAccentKey: EnvironmentKey { static let defaultValue: Color? = nil }
extension EnvironmentValues {
    /// The Dock style's widget accent. Nil keeps each widget's own color.
    var dockWidgetAccent: Color? {
        get { self[DockWidgetAccentKey.self] }
        set { self[DockWidgetAccentKey.self] = newValue }
    }
}

/// The hover response chosen in the Dock style. Highlight is the tile background and
/// is drawn by the Dock itself; this covers lift and glow.
struct DockHoverEffectModifier: ViewModifier {
    var effect: DockHoverEffect
    var hovered: Bool
    var position: DockPosition
    var scale: CGFloat
    var color: Color
    var animates: Bool
    var reduceMotion: Bool

    private var lifted: Bool { effect == .lift && hovered && !reduceMotion }
    private var glowing: Bool { effect == .glow && hovered }
    private var offset: CGSize {
        guard lifted else { return .zero }
        let distance = 4 * scale
        switch position {
        case .bottom: return CGSize(width: 0, height: -distance)
        case .left: return CGSize(width: distance, height: 0)
        case .right: return CGSize(width: -distance, height: 0)
        }
    }

    func body(content: Content) -> some View {
        content
            .shadow(color: glowing ? color.opacity(0.85) : .clear, radius: glowing ? 7 * scale : 0)
            .scaleEffect(lifted ? 1.05 : 1)
            .offset(offset)
            .animation(animates ? .easeOut(duration: 0.14) : nil, value: hovered)
    }
}
