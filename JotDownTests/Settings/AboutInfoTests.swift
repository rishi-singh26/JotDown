import XCTest
import SwiftUI
@testable import JotDown

@MainActor
final class AboutInfoTests: XCTestCase {
    // MARK: - The version line
    func testTheVersionShowsTheBuildInBrackets() {
        XCTAssertEqual(AboutInfo(version: "1.1.0", build: "42").versionText, "Version 1.1.0 (42)")
    }

    func testWithoutABuildOnlyTheVersionShows() {
        XCTAssertEqual(AboutInfo(version: "1.1.0", build: nil).versionText, "Version 1.1.0")
        XCTAssertEqual(AboutInfo(version: "1.1.0", build: "").versionText, "Version 1.1.0")
    }

    func testWithoutAVersionTheLineStillReadsWell() {
        XCTAssertEqual(AboutInfo(version: "", build: nil).versionText, "Version unknown")
        XCTAssertEqual(AboutInfo(version: "", build: "7").versionText, "Version unknown (7)")
    }

    // MARK: - Where it comes from
    func testItReadsTheKeysOfAnInfoPlist() {
        let info = AboutInfo(infoDictionary: ["CFBundleShortVersionString": "2.0", "CFBundleVersion": "9"])

        XCTAssertEqual(info.version, "2.0")
        XCTAssertEqual(info.build, "9")
    }

    func testAMissingInfoPlistGivesAnEmptyVersion() {
        let info = AboutInfo(infoDictionary: nil)

        XCTAssertEqual(info.version, "")
        XCTAssertNil(info.build)
    }

    func testTheCurrentInfoIsTheAppsOwn() {
        XCTAssertEqual(AboutInfo.current.version, Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
        XCTAssertEqual(AboutInfo.current.build, Bundle.main.infoDictionary?["CFBundleVersion"] as? String)
    }

    // MARK: - The copyright
    func testTheCopyrightComesFromTheInfoPlist() {
        let info = AboutInfo(infoDictionary: ["NSHumanReadableCopyright": "  © Someone  "])

        XCTAssertEqual(info.copyright, "© Someone", "Surrounding space is dropped")
    }

    func testWithoutACopyrightNoneIsShown() {
        XCTAssertNil(AboutInfo(infoDictionary: [:]).copyright)
        XCTAssertNil(AboutInfo(infoDictionary: ["NSHumanReadableCopyright": "   "]).copyright)
        XCTAssertNil(AboutInfo(version: "1", build: nil).copyright)
    }

    func testTheAppDeclaresACopyright() {
        XCTAssertNotNil(AboutInfo.current.copyright, "Set the copyright in the target's build settings")
    }

    // MARK: - The window
    func testTheWindowShowsTheAboutViewAndTellsWhenItCloses() throws {
        var closed = 0
        let controller = AboutWindowController(info: AboutInfo(version: "3.0", build: "5"), onClose: { closed += 1 })
        let window = try XCTUnwrap(controller.window)

        XCTAssertEqual(window.title, "About JotDown")
        XCTAssertNotNil(window.contentViewController?.view, "The window has content")
        XCTAssertGreaterThan(window.contentView?.fittingSize.height ?? 0, 0)
        XCTAssertFalse(window.styleMask.contains(.resizable))

        window.close()
        XCTAssertEqual(closed, 1)
    }
}
