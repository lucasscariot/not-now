import UIKit
import XCTest
@testable import NotYet

final class AppIconOptionTests: XCTestCase {
    func testOriginalIsThePrimaryIcon() {
        XCTAssertNil(AppIconOption.original.alternateIconName)
        XCTAssertEqual(AppIconOption(alternateIconName: nil), .original)
    }

    func testResolvesFromTheCurrentIconName() {
        XCTAssertEqual(AppIconOption(alternateIconName: "AppIcon-NewYear"), .newYear)
        XCTAssertEqual(AppIconOption(alternateIconName: "AppIcon-Removed"), .original)
    }

    func testEveryOptionShipsInTheApp() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let alternates = try XCTUnwrap(icons["CFBundleAlternateIcons"] as? [String: Any])

        for option in AppIconOption.allCases {
            XCTAssertNotNil(UIImage(named: option.previewImageName), option.title)
            if let name = option.alternateIconName {
                XCTAssertNotNil(alternates[name], option.title)
            }
        }
    }
}
