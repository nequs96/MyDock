import SwiftUI

/// Drawn pictures for the visual pickers. They approximate materials with flat colors so
/// every card renders the same everywhere and never touches live data.
struct SettingsWallpaper: View {
    var scheme: CustomDockTheme = .system
    var body: some View {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    private var colors: [Color] {
        switch scheme {
        case .light: [Color(red: 0.74, green: 0.85, blue: 0.96), Color(red: 0.97, green: 0.86, blue: 0.78)]
        case .dark: [Color(red: 0.08, green: 0.09, blue: 0.19), Color(red: 0.24, green: 0.14, blue: 0.30)]
        case .system: [Color(red: 0.30, green: 0.45, blue: 0.68), Color(red: 0.70, green: 0.52, blue: 0.52)]
        }
    }
}

/// A miniature horizontal Dock drawn from a set of style settings.
struct MiniDockPicture: View {
    var settings: AppSettings
    var height: CGFloat = 62
    private var style: DockStyleOptions { settings.customDockStyle }
    private var darkSurface: Bool { settings.customDockMaterial == .dark || settings.customDockTheme == .dark }
    private var radius: CGFloat { min(CGFloat(settings.customDockCornerRadius) * 0.45, 13) }
    private var ink: Color { darkSurface ? .white : .black }
    private var accent: Color { Color(dockHex: style.accentHex) ?? Color(red: 0.95, green: 0.55, blue: 0.20) }
    private var mark: Color { Color(dockHex: style.indicatorHex) ?? ink.opacity(0.7) }

    private var surfaceFill: Color {
        let base: Color
        switch settings.customDockMaterial {
        case .solid: base = darkSurface ? Color(white: 0.17) : Color(white: 0.97)
        case .frosted: base = darkSurface ? Color(white: 0.2).opacity(0.85) : Color.white.opacity(0.68)
        case .dark: base = Color(red: 0.11, green: 0.11, blue: 0.13)
        case .liquidGlass: base = Color.white.opacity(darkSurface ? 0.2 : 0.45)
        case .liquidGlassClear: base = Color.white.opacity(0.2)
        }
        return base.opacity(style.backgroundOpacity)
    }

    var body: some View {
        ZStack {
            SettingsWallpaper(scheme: settings.customDockTheme)
            content.padding(.horizontal, 6)
                .environment(\.colorScheme, darkSurface ? .dark : .light)
        }.frame(height: height)
    }

    @ViewBuilder private var content: some View {
        if style.islands {
            HStack(spacing: max(2, CGFloat(style.islandGap) * 0.4)) {
                island { clockGlyph }
                island { HStack(spacing: 3) { icon(0); icon(1) } }
                island { gauge }
            }
        } else {
            island {
                HStack(spacing: max(2, CGFloat(settings.customDockItemSpacing) * 0.45)) {
                    clockGlyph
                    icon(0)
                    icon(1)
                    gauge
                }
            }
        }
    }

    private func island<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content()
            .padding(.horizontal, CGFloat(style.padding) * 0.45)
            .frame(height: 30)
            .background {
                ZStack {
                    shape.fill(surfaceFill)
                    shape.fill((Color(dockHex: style.tintHex) ?? Color.blue).opacity(settings.customDockTintStrength))
                }
            }
            .overlay(shape.strokeBorder(ink.opacity(style.borderOpacity), lineWidth: CGFloat(style.borderWidth)))
            .shadow(color: .black.opacity(style.shadow ? 0.28 : 0), radius: 3, y: 2)
    }

    private func icon(_ index: Int) -> some View {
        let color = index == 0 ? Color(red: 0.25, green: 0.56, blue: 0.95) : Color(red: 0.30, green: 0.74, blue: 0.50)
        return VStack(spacing: 1) {
            ZStack {
                if style.iconPlate == .circle {
                    Circle().fill(ink.opacity(0.14)).frame(width: 18, height: 18)
                } else if style.iconPlate == .tile {
                    RoundedRectangle(cornerRadius: 5).fill(ink.opacity(0.14)).frame(width: 18, height: 18)
                }
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color)
                    .frame(width: style.iconPlate == .plain ? 16 : 11, height: style.iconPlate == .plain ? 16 : 11)
            }.frame(width: 18, height: 18)
            indicator(visible: index == 0)
        }
    }

    @ViewBuilder private func indicator(visible: Bool) -> some View {
        if visible && style.indicator != .off {
            Capsule().fill(mark).frame(width: style.indicator == .bar ? 8 : 3, height: style.indicator == .bar ? 2 : 3)
        } else {
            Color.clear.frame(width: 3, height: 3)
        }
    }

    @ViewBuilder private var clockGlyph: some View {
        switch style.clockStyle {
        case .analog:
            DockClockDial(date: SettingsThumbnailDate.sample, accent: accent).frame(width: 19, height: 19)
                .foregroundStyle(ink)
        case .stacked:
            VStack(spacing: -3) {
                Text("10").foregroundStyle(ink)
                Text("09").foregroundStyle(accent)
            }.font(.system(size: 11, weight: .heavy, design: .rounded))
        case .mono:
            Text("10:09").font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(accent)
        case .standard:
            Text("10:09").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(ink)
        }
    }

    private var gauge: some View {
        ZStack {
            Circle().stroke(ink.opacity(0.15), lineWidth: 2.5)
            Circle().trim(from: 0, to: 0.68)
                .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }.frame(width: 16, height: 16)
    }
}

enum SettingsThumbnailDate {
    /// Ten past ten, the classic watch-face time.
    static let sample: Date = Calendar.current.date(bySettingHour: 10, minute: 9, second: 0, of: Date()) ?? Date()
}

/// A tiny screen with the Dock on one of its edges.
struct PositionPicture: View {
    var position: DockPosition
    var body: some View {
        ZStack(alignment: alignment) {
            SettingsWallpaper()
            Capsule().fill(Color.white.opacity(0.92))
                .frame(width: position == .bottom ? 44 : 8, height: position == .bottom ? 8 : 38)
                .padding(5)
        }.frame(height: 56)
    }
    private var alignment: Alignment {
        switch position {
        case .bottom: .bottom
        case .left: .leading
        case .right: .trailing
        }
    }
}

struct SetupModePicture: View {
    var mode: SetupMode
    var body: some View {
        ZStack {
            SettingsWallpaper()
            VStack(spacing: 5) {
                Spacer(minLength: 0)
                if mode != .nativeOnly {
                    HStack(spacing: 4) {
                        Capsule().frame(width: 14, height: 11)
                        Capsule().frame(width: 30, height: 11)
                        Capsule().frame(width: 14, height: 11)
                    }.foregroundStyle(Color.white.opacity(0.95))
                }
                if mode != .customMain {
                    RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.45)).frame(width: 68, height: 9)
                }
            }.padding(6)
        }.frame(height: 56)
    }
}

struct ThemePicture: View {
    var theme: CustomDockTheme
    var body: some View {
        ZStack {
            if theme == .system {
                HStack(spacing: 0) {
                    SettingsWallpaper(scheme: .light)
                    SettingsWallpaper(scheme: .dark)
                }
            } else {
                SettingsWallpaper(scheme: theme)
            }
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(theme == .dark ? Color(white: 0.16) : theme == .light ? Color(white: 0.98) : Color.gray.opacity(0.75))
                .frame(width: 62, height: 20)
        }.frame(height: 48)
    }
}

/// The interface appearance of MyDock's own windows.
struct InterfacePicture: View {
    var theme: CustomDockTheme
    var body: some View {
        HStack(spacing: 0) {
            if theme != .dark { window(dark: false) }
            if theme != .light { window(dark: true) }
        }.frame(height: 54)
    }
    private func window(dark: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            Color(white: dark ? 0.1 : 0.93)
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 4).fill(Color(white: dark ? 0.19 : 1)).frame(width: 16)
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(white: dark ? 0.19 : 1)).frame(height: 14)
                    RoundedRectangle(cornerRadius: 4).fill(Color(white: dark ? 0.19 : 1))
                }
            }.padding(6)
        }
    }
}

struct IndicatorPicture: View {
    var style: DockIndicatorStyle
    var color: Color?
    var body: some View {
        ZStack {
            SettingsWallpaper()
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.9)).frame(width: 24, height: 24)
                Capsule().fill(color ?? Color.white)
                    .frame(width: style == .bar ? 14 : 5, height: style == .bar ? 3 : 5)
                    .opacity(style == .off ? 0 : 1)
            }
        }.frame(height: 48)
    }
}

struct HoverPicture: View {
    var effect: DockHoverEffect
    var body: some View {
        ZStack {
            SettingsWallpaper()
            HStack(spacing: 7) {
                tile
                tile
                    .background(Color.white.opacity(effect == .highlight ? 0.35 : 0), in: RoundedRectangle(cornerRadius: 8))
                    .shadow(color: effect == .glow ? Color.white : .clear, radius: 6)
                    .offset(y: effect == .lift ? -7 : 0)
                tile
            }
        }.frame(height: 48)
    }
    private var tile: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.85))
            .frame(width: 18, height: 18).padding(3)
    }
}

struct IconPlatePicture: View {
    var plate: DockIconPlate
    var body: some View {
        ZStack {
            SettingsWallpaper()
            ZStack {
                if plate == .circle { Circle().fill(Color.white.opacity(0.55)) }
                if plate == .tile { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.55)) }
                Image(systemName: "safari.fill").font(.system(size: plate == .plain ? 30 : 20)).foregroundStyle(.white)
            }.frame(width: 34, height: 34)
        }.frame(height: 48)
    }
}

struct ClockPicture: View {
    var style: DockClockStyle
    var body: some View {
        ZStack {
            DockDesign.page
            if style == .standard {
                VStack(spacing: 1) {
                    Text("10:09").font(.system(size: 20, weight: .bold, design: .rounded))
                    Text("Mon 8").font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                }
            } else {
                DockClockFace(style: style, width: 54, date: SettingsThumbnailDate.sample)
            }
        }.frame(height: 54)
    }
}

struct MaterialPicture: View {
    var settings: AppSettings
    var color: Color
    var body: some View {
        ZStack {
            SettingsWallpaper()
            // The real surface, so clarity and tint are what the Dock will show.
            DockMaterialSurface(settings: settings, color: color)
                .frame(height: 24).padding(.horizontal, 10)
        }.frame(height: 48)
    }
}

struct RevealPicture: View {
    var style: DockAnimationStyle
    var body: some View {
        ZStack(alignment: .bottom) {
            SettingsWallpaper()
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                Capsule().fill(Color.white.opacity(style == .fade ? 0.55 : 0.92))
                    .frame(width: style == .grow ? 36 : 52, height: 10)
            }.padding(.bottom, 6)
        }.frame(height: 48)
    }
    private var symbol: String {
        switch style {
        case .fade: "circle.dotted"
        case .slide: "arrow.up"
        case .grow: "arrow.up.left.and.arrow.down.right"
        }
    }
}

/// Tiles of different size and spacing for the density choice.
struct DensityPicture: View {
    var size: CGFloat
    var spacing: CGFloat
    var body: some View {
        ZStack {
            DockDesign.page
            HStack(spacing: spacing) {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .fill(Color.primary.opacity(0.35)).frame(width: size, height: size)
                }
            }
        }.frame(height: 40)
    }
}
