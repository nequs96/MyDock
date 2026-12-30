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
}
