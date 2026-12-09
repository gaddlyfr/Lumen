import XCTest
@testable import MacGlow

final class SmokeTests: XCTestCase {
    func testPalettesHaveDistinctColors() {
        for palette in GlowPalette.allCases {
            XCTAssertNotEqual(palette.hexColors.primary, palette.hexColors.secondary)
        }
    }
}
