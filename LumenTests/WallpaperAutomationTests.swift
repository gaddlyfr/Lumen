import ImageIO
import SwiftUI
import XCTest
@testable import Lumen

final class WallpaperAutomationTests: XCTestCase {
    private func profile(_ name: String, style: WallpaperStyle) -> WallpaperProfile {
        var settings = GlowSettings()
        settings.wallpaperStyle = style
        settings.wallpaperPalette = .custom
        settings.customPrimary = 0x112233
        return WallpaperProfile(name: name, settings: settings)
    }

    func testScheduleWrapsAtMidnightAndAllowsScreenOverride() throws {
        let day = profile("Day", style: .waves)
        let night = profile("Night", style: .aurora)
        var automation = WallpaperAutomation()
        automation.profiles = [day, night]
        automation.mode = .schedule
        automation.schedule = [.init(minuteOfDay: 8 * 60, profileID: day.id),
                               .init(minuteOfDay: 19 * 60, profileID: night.id)]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let beforeDawn = Date(timeIntervalSince1970: 3600)
        let noon = Date(timeIntervalSince1970: 12 * 3600)
        XCTAssertEqual(automation.profile(for: nil, at: beforeDawn, calendar: calendar), night)
        XCTAssertEqual(automation.profile(for: nil, at: noon, calendar: calendar), day)
        automation.displays["external"] = night.id
        XCTAssertEqual(automation.profile(for: "external", at: noon, calendar: calendar), night)
        automation.remove(night.id)
        XCTAssertNil(automation.displays["external"])
        XCTAssertEqual(automation.profile(for: "external", at: noon, calendar: calendar), day)
    }

    func testRotationAndSavedSettingsRoundTrip() throws {
        let first = profile("First", style: .nebula)
        let second = profile("Second", style: .galaxy)
        var settings = GlowSettings()
        settings.automation.mode = .rotation
        settings.automation.profiles = [first, second]
        settings.automation.favorites = [first.id, second.id, UUID()]
        settings.automation.rotationMinutes = 5
        settings.automation.rotationStart = Date(timeIntervalSince1970: 100)
        settings.desktop.staticOnBattery = true
        settings.desktop.pauseUntil = settings.automation.rotationStart
        let restored = try JSONDecoder().decode(GlowSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(restored, settings)
        XCTAssertEqual(restored.automation.profile(for: nil, at: Date(timeIntervalSince1970: 100)), first)
        XCTAssertEqual(restored.automation.profile(for: nil, at: Date(timeIntervalSince1970: 400)), second)
        XCTAssertEqual(restored.automation.profile(for: nil, at: Date(timeIntervalSince1970: 700)), first)
    }

    func testWidgetLocationsStartCenteredAndSaveIndependentDestinations() throws {
        let oldSettings = #"{"desktop":{"pointerEffect":false,"clickEffect":false,"audioSource":"off","showClock":true,"showDate":true,"showBattery":true,"staticOnBattery":false,"clockPosition":"topLeading"}}"#
        var settings = try JSONDecoder().decode(GlowSettings.self, from: Data(oldSettings.utf8))
        for kind in DesktopWidgetKind.allCases {
            XCTAssertTrue(settings.desktop.isEnabled(kind))
            XCTAssertEqual(settings.desktop.location(for: kind), .center)
        }
        settings.desktop.move(.clock, to: WidgetLocation(x: 0.15, y: 0.25))
        settings.desktop.move(.battery, to: WidgetLocation(x: 1.1, y: -0.5))
        let restored = try JSONDecoder().decode(GlowSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(restored, settings)
        XCTAssertEqual(restored.desktop.location(for: .clock), WidgetLocation(x: 0.15, y: 0.25))
        XCTAssertEqual(restored.desktop.location(for: .battery), WidgetLocation(x: 1, y: 0))
        XCTAssertEqual(restored.desktop.location(for: .date), .center)
    }

    func testWidgetSnapAlignsNearbyWidgetCentersAndEdges() {
        let neighbor = CGRect(x: 100, y: 100, width: 100, height: 40)
        let beside = CGRect(x: 220, y: 108, width: 80, height: 40)
        let horizontal = WidgetSnap.resolve(beside, near: [neighbor])
        XCTAssertEqual(horizontal.center, CGPoint(x: 260, y: 120))
        XCTAssertEqual(horizontal.horizontalGuide, 120)
        XCTAssertNil(horizontal.verticalGuide)

        let below = CGRect(x: 105, y: 170, width: 60, height: 40)
        let vertical = WidgetSnap.resolve(below, near: [neighbor])
        XCTAssertEqual(vertical.center, CGPoint(x: 130, y: 190))
        XCTAssertEqual(vertical.verticalGuide, 100)
    }

    func testWidgetSnapLeavesDistantOrOverlappingWidgetsAlone() {
        let neighbor = CGRect(x: 100, y: 100, width: 100, height: 40)
        let distant = CGRect(x: 220, y: 140, width: 80, height: 40)
        let overlap = CGRect(x: 120, y: 105, width: 80, height: 40)
        for frame in [distant, overlap] {
            let result = WidgetSnap.resolve(frame, near: [neighbor])
            XCTAssertEqual(result.center, CGPoint(x: frame.midX, y: frame.midY))
            XCTAssertNil(result.horizontalGuide)
            XCTAssertNil(result.verticalGuide)
        }
    }

    func testURLCommandsAndInvalidArguments() {
        let cases: [(String, WallpaperCommand?)] = [
            ("lumen://pause?minutes=15", .pause(15)),
            ("lumen://pause", .pause(30)),
            ("lumen://pause?minutes=-1", nil),
            ("lumen://pause?minutes=15&minutes=16", nil),
            ("lumen://profile?name=Nocna%20zorza", .profile("Nocna zorza")),
            ("lumen://style?name=aurora", .style(.aurora)),
            ("lumen://style?name=video", nil),
            ("lumen://pause/path", nil),
            ("lumen://resume", .resume),
            ("lumen://enable", .enabled(true))
        ]
        for (address, expected) in cases {
            XCTAssertEqual(URL(string: address).flatMap(WallpaperCommand.init(url:)), expected, address)
        }
    }

    func testImportProfileValidatesContentAndAssignsIndependentID() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        var original = profile("Twilight", style: .aurora)
        try JSONEncoder().encode(original).write(to: url)
        let imported = try WallpaperLibrary.readProfile(url)
        XCTAssertNotEqual(imported.id, original.id)
        XCTAssertEqual(imported.primary, original.primary)
        XCTAssertEqual(imported.style, original.style)
        original.style = .video
        try JSONEncoder().encode(original).write(to: url)
        XCTAssertThrowsError(try WallpaperLibrary.readProfile(url))
    }

    @MainActor
    func testPNGExportsRequestedDimensions() async throws {
        var settings = GlowSettings()
        settings.wallpaperStyle = .constellation
        settings.desktop.showClock = true
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        try await WallpaperFrameExporter.export(settings: settings, shader: nil, date: Date(),
                                                size: CGSize(width: 640, height: 360), to: url)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 640)
        XCTAssertEqual(image.height, 360)
    }
}
