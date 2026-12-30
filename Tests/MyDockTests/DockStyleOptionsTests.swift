import CoreGraphics
import Foundation
import Testing
@testable import MyDock

struct DockStyleOptionsTests {
    @Test func olderSettingsAndSnapshotsUseTheStandardLook() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        #expect(settings.customDockStyle == DockStyleOptions())
        #expect(settings.dockAnimationSpeed == 1)
        #expect(DockSurfaceMetrics.padding(settings: settings, scale: 1) == 8)
        #expect(DockSurfaceMetrics.crossLength(settings: settings, scale: 1) == 70)

        var snapshot = ProfileAppearance(settings: settings)
        snapshot.style = nil
        var global = settings
        global.customDockStyle.shadow = false
        #expect(snapshot.applying(to: global).customDockStyle == DockStyleOptions())
    }

    @Test func magnificationDefaultsGrowTheSurface() {
        var settings = AppSettings()
        settings.magnificationEnabled = true
        #expect(DockSurfaceMetrics.padding(settings: settings, scale: 1) == 13)
        #expect(DockSurfaceMetrics.crossLength(settings: settings, scale: 1) == 92)
        settings.customDockStyle.magnificationAmount = 0.8
        #expect(DockSurfaceMetrics.magnificationHeadroom(settings: settings) == 44)
        // The gap beside a centered tile holds the growth, less the 2 pt an icon's own margin absorbs.
        #expect((DockSurfaceMetrics.crossLength(settings: settings, scale: 1) - 54) / 2 >= 54 * 0.8 - 2)
        let scale = DockContinuousMagnification.scale(center: 0, pointer: 0, radius: 100, isWidget: false,
                                                      enabled: true, reduceMotion: false, amount: 0.8)
        #expect(abs(scale - 1.8) < 0.001)
    }

    @Test func decodingClampsAndDropsUnreadableValues() throws {
        let json = #"{"tintHex":"blue","backgroundOpacity":0,"borderWidth":99,"padding":-1,"indicator":"rainbow"}"#
        let style = try JSONDecoder().decode(DockStyleOptions.self, from: Data(json.utf8))
        #expect(style.tintHex == nil)
        #expect(style.backgroundOpacity == 0.2)
        #expect(style.borderWidth == 4)
        #expect(style.padding == 6)
        #expect(style.indicator == .dot)
        #expect(style.isValid)
    }

    @Test func customStyleRoundTripsAndInvalidValuesAreRejected() throws {
        var settings = AppSettings()
        settings.customDockStyle.tintHex = "#FF8800"
        settings.customDockStyle.indicator = .bar
        settings.customDockStyle.showItemLabels = true
        let data = try JSONEncoder().encode(ProfileAppearance(settings: settings))
        let decoded = try JSONDecoder().decode(ProfileAppearance.self, from: data)
        #expect(decoded.style == settings.customDockStyle)
        try decoded.validate()
        var invalid = decoded
        invalid.style?.padding = .infinity
        #expect(throws: (any Error).self) { try invalid.validate() }
    }

    @Test func shapePresetsStayValidAndKeepItemOptions() throws {
        for preset in DockShapePreset.allCases {
            var settings = AppSettings()
            settings.customDockStyle.indicator = .dot
            preset.apply(to: &settings)
            #expect(preset.matches(settings))
            #expect(settings.customDockStyle.indicator == .dot)
            try ProfileAppearance(settings: settings).validate()
        }
        #expect(DockShapePreset.classic.matches(AppSettings()))
    }

    @Test func animationSpeedScalesDurations() {
        let base = DockPanelMotion.duration(visible: true, enabled: true, reduceMotion: false)
        #expect(DockPanelMotion.duration(visible: true, enabled: true, reduceMotion: false, speed: 2) == base / 2)
        #expect(DockPanelMotion.duration(visible: true, enabled: true, reduceMotion: true, speed: 2) == 0)
    }

    @Test func islandsSplitByKindAndKeepCentersInsideTheDock() {
        var settings = AppSettings()
        settings.showRunningApps = false; settings.showMinimizedWindows = false; settings.showTrash = false
        let app = DockItem.application(at: URL(fileURLWithPath: "/Applications/Test.app"))
        let profile = DockProfile(name: "Test", kind: .custom, items: [.widget("Clock"), app, .widget("Battery")])
        let model = DockRenderModel(profile: profile, settings: settings, runningApplications: [], windows: [], runningMediaSources: [])
        let segments = model.segments(settings: settings, scale: 1)
        // Clock, apps, then widgets with the resize grip closing the last island.
        #expect(segments.count == 3)
        #expect(segments.allSatisfy { $0.isSurfaced })
        let total = model.contentLength(settings: settings, scale: 1) + 2 * DockSurfaceMetrics.padding(settings: settings, scale: 1)
        let centers = model.positionedEntries(settings: settings, scale: 1).map(\.center)
        #expect(centers == centers.sorted())
        #expect(centers.allSatisfy { $0 > 0 && $0 < total })
        settings.customDockStyle.islands = false
        #expect(model.segments(settings: settings, scale: 1).count == 1)
    }

    @Test func newStyleFieldsDefaultToTheCurrentLookAndRoundTrip() throws {
        let old = try JSONDecoder().decode(DockStyleOptions.self, from: Data("{}".utf8))
        #expect(old.islandGap == 8)
        #expect(old.clockStyle == .standard)
        #expect(old.hoverEffect == .highlight)
        #expect(old.iconPlate == .plain)
        #expect(old.iconInset == 0)
        #expect(old.indicatorHex == nil)
        #expect(old.accentHex == nil)

        var settings = AppSettings()
        settings.customDockStyle.islandGap = 20
        settings.customDockStyle.clockStyle = .analog
        settings.customDockStyle.hoverEffect = .glow
        settings.customDockStyle.iconPlate = .circle
        settings.customDockStyle.iconInset = 3
        settings.customDockStyle.indicatorHex = "#FF0000"
        settings.customDockStyle.accentHex = "#00FF00"
        let data = try JSONEncoder().encode(ProfileAppearance(settings: settings))
        let decoded = try JSONDecoder().decode(ProfileAppearance.self, from: data)
        #expect(decoded.style == settings.customDockStyle)
        try decoded.validate()
    }

    @Test func newStyleFieldsAreBoundedAndValidated() throws {
        let json = #"{"islandGap":999,"iconInset":-4,"clockStyle":"sundial","hoverEffect":"spin","iconPlate":"star","accentHex":"red"}"#
        let style = try JSONDecoder().decode(DockStyleOptions.self, from: Data(json.utf8))
        #expect(style.islandGap == 32)
        #expect(style.iconInset == 0)
        #expect(style.clockStyle == .standard)
        #expect(style.hoverEffect == .highlight)
        #expect(style.iconPlate == .plain)
        #expect(style.accentHex == nil)
        #expect(style.isValid)
        var invalid = style
        invalid.islandGap = 0
        #expect(!invalid.isValid)
        invalid = style
        invalid.indicatorHex = "nope"
        #expect(!invalid.isValid)
    }

    @Test func completeLooksAreValidDistinctAndKeepSizeAndPosition() throws {
        var seen: [ProfileAppearance] = []
        for look in DockLook.allCases {
            var settings = AppSettings()
            settings.customDockSize = 1.2
            settings.customDockPosition = .left
            look.apply(to: &settings)
            #expect(look.matches(settings))
            #expect(settings.customDockSize == 1.2)
            #expect(settings.customDockPosition == .left)
            let appearance = ProfileAppearance(settings: settings)
            try appearance.validate()
            #expect(!seen.contains(appearance))
            seen.append(appearance)
        }
        #expect(DockLook.allCases.count >= 6)
        // The first look is the standard one.
        #expect(DockLook.islands.matches(AppSettings()))
    }

    @Test func islandGapWidensTheDock() {
        var settings = AppSettings()
        settings.showRunningApps = false; settings.showMinimizedWindows = false; settings.showTrash = false
        let app = DockItem.application(at: URL(fileURLWithPath: "/Applications/Test.app"))
        let profile = DockProfile(name: "Test", kind: .custom, items: [.widget("Clock"), app, .widget("Battery")])
        let model = DockRenderModel(profile: profile, settings: settings, runningApplications: [], windows: [], runningMediaSources: [])
        let narrow = model.contentLength(settings: settings, scale: 1)
        settings.customDockStyle.islandGap = 18
        // Three islands have two gaps.
        #expect(abs(model.contentLength(settings: settings, scale: 1) - narrow - 20) < 0.001)
    }
}
