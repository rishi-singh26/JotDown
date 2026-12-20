import XCTest
import SwiftUI
@testable import JotDown

@MainActor
final class PopupSizeTests: XCTestCase {
    private var store: TestStore!
    private var settings: SettingsStore!

    override func setUp() async throws {
        store = TestStore()
        settings = SettingsStore(defaults: store.defaults)
    }

    override func tearDown() async throws {
        store.remove()
    }

    // MARK: - The nine sizes
    func testTheSteps() {
        XCTAssertEqual(PopupWidth.allCases.map(\.points), [480, 600, 760])
        XCTAssertEqual(PopupHeight.allCases.map(\.points), [360, 450, 580])
    }

    func testTheMiddleSizeIsWhatThePopupAlwaysWas() {
        XCTAssertEqual(PopupSize.standard.size, CGSize(width: AppConstants.width, height: AppConstants.height))
        XCTAssertEqual(PopupSize.standard.size, CGSize(width: 600, height: 450))
        XCTAssertTrue(PopupSize.standard.isStandard)
    }

    func testEverySizeFitsWhatTheEditorLaysOut() {
        for width in PopupWidth.allCases {
            for height in PopupHeight.allCases {
                let size = PopupSize(width: width, height: height).size
                XCTAssertGreaterThanOrEqual(size.width, CGFloat(AppConstants.minWidth))
                XCTAssertGreaterThanOrEqual(size.height, CGFloat(AppConstants.minHeight))
            }
        }
    }

    func testTheStepsGrowAndAreAllDifferent() {
        XCTAssertEqual(PopupWidth.allCases.map(\.points), PopupWidth.allCases.map(\.points).sorted())
        XCTAssertEqual(Set(PopupWidth.allCases.map(\.points)).count, 3)
        XCTAssertEqual(PopupHeight.allCases.map(\.points), PopupHeight.allCases.map(\.points).sorted())
        XCTAssertEqual(Set(PopupHeight.allCases.map(\.points)).count, 3)
    }

    func testTheLabel() {
        XCTAssertEqual(PopupSize.standard.label, "600 × 450 pt")
        XCTAssertEqual(PopupSize(width: .compact, height: .tall).label, "480 × 580 pt")
    }

    func testOnlyTheMiddleSizeIsStandard() {
        let standard = PopupWidth.allCases.flatMap { width in
            PopupHeight.allCases.map { PopupSize(width: width, height: $0) }
        }.filter(\.isStandard)

        XCTAssertEqual(standard, [.standard])
    }

    // MARK: - Fitting a screen
    func testASizeWhichFitsIsKept() {
        let size = PopupSize.fitted(CGSize(width: 600, height: 450), in: CGRect(x: 0, y: 0, width: 1440, height: 800))

        XCTAssertEqual(size, CGSize(width: 600, height: 450))
    }

    func testATooWideSizeLeavesTheMarginsFree() {
        let size = PopupSize.fitted(CGSize(width: 760, height: 450), in: CGRect(x: 0, y: 0, width: 700, height: 900))

        XCTAssertEqual(size, CGSize(width: 700 - 48, height: 450))
    }

    func testATooTallSizeLeavesRoomForTheArrow() {
        let size = PopupSize.fitted(CGSize(width: 600, height: 580), in: CGRect(x: 0, y: 0, width: 1440, height: 500))

        XCTAssertEqual(size, CGSize(width: 600, height: 500 - 32))
    }

    func testTheEditorsMinimumWinsOnATinyScreen() {
        let size = PopupSize.fitted(CGSize(width: 480, height: 360), in: CGRect(x: 0, y: 0, width: 300, height: 200))

        XCTAssertEqual(size, CGSize(width: 400, height: 300))
    }

    func testFittingDependsOnTheSizeOfTheFrameNotItsPlace() {
        let here = PopupSize.fitted(CGSize(width: 760, height: 580), in: CGRect(x: 0, y: 0, width: 700, height: 500))
        let there = PopupSize.fitted(CGSize(width: 760, height: 580), in: CGRect(x: -1800, y: 25, width: 700, height: 500))

        XCTAssertEqual(here, there, "A second display left of the first")
    }

    func testEveryChoiceFitsTheSmallestComputerScreenAfterFitting() {
        let screen = CGRect(x: 0, y: 0, width: 1280, height: 700)
        for width in PopupWidth.allCases {
            for height in PopupHeight.allCases {
                let size = PopupSize.fitted(PopupSize(width: width, height: height).size, in: screen)
                XCTAssertLessThanOrEqual(size.width, screen.width)
                XCTAssertLessThanOrEqual(size.height, screen.height)
            }
        }
    }

    // MARK: - Storing it
    func testNothingChosenGivesTheStandardSize() {
        XCTAssertEqual(settings.popupSize, .standard)
    }

    func testTheChoiceIsKept() {
        settings.popupSize = PopupSize(width: .wide, height: .short)

        XCTAssertEqual(SettingsStore(defaults: store.defaults).popupSize, PopupSize(width: .wide, height: .short))
        XCTAssertEqual(store.defaults.string(forKey: AppConstants.Keys.popupWidth), "wide")
        XCTAssertEqual(store.defaults.string(forKey: AppConstants.Keys.popupHeight), "short")
    }

    func testAnUnknownStoredValueFallsBackToTheStandardStep() {
        store.defaults.set("gigantic", forKey: AppConstants.Keys.popupWidth)
        store.defaults.set(12, forKey: AppConstants.Keys.popupHeight)

        XCTAssertEqual(SettingsStore(defaults: store.defaults).popupSize, .standard)
    }

    func testOneBadValueLeavesTheOtherAlone() {
        store.defaults.set("gigantic", forKey: AppConstants.Keys.popupWidth)
        store.defaults.set("tall", forKey: AppConstants.Keys.popupHeight)

        XCTAssertEqual(SettingsStore(defaults: store.defaults).popupSize, PopupSize(width: .regular, height: .tall))
    }

    func testResetGoesBackToTheStandardSize() {
        settings.popupSize = PopupSize(width: .compact, height: .tall)

        settings.resetPopupSize()

        XCTAssertEqual(settings.popupSize, .standard)
    }

    func testChoosingPublishesAChange() {
        var changes = 0
        let subscription = settings.objectWillChange.sink { changes += 1 }

        settings.popupSize = PopupSize(width: .wide, height: .tall)

        withExtendedLifetime(subscription) { XCTAssertGreaterThan(changes, 0) }
    }

    func testTheDeveloperResetForgetsTheChoice() {
        settings.popupSize = PopupSize(width: .wide, height: .tall)

        #if DEBUG
        DeveloperReset(defaults: store.defaults).resetEverything()
        #endif

        XCTAssertEqual(SettingsStore(defaults: store.defaults).popupSize, .standard)
    }

    // MARK: - The picker
    func testTheDrawnPopupGrowsWithTheSizeAndStaysInsideItsScreen() {
        var previous: CGSize?
        for height in PopupHeight.allCases {
            for width in PopupWidth.allCases {
                let drawn = PopupSizePicker.popupFrame(for: PopupSize(width: width, height: height))
                XCTAssertLessThan(drawn.width, 52)
                XCTAssertLessThan(drawn.height, 32)
                if let previous, width != .compact { XCTAssertGreaterThan(drawn.width, previous.width) }
                previous = drawn
            }
        }
        XCTAssertLessThan(
            PopupSizePicker.popupFrame(for: PopupSize(width: .regular, height: .short)).height,
            PopupSizePicker.popupFrame(for: PopupSize(width: .regular, height: .tall)).height
        )
    }

    func testTheDrawnPopupIsTheShareOfTheScreenTheRealOneIs() {
        let drawn = PopupSizePicker.popupFrame(for: .standard)

        XCTAssertEqual(drawn.width, 52 * 600 / 1440, accuracy: 0.001)
        XCTAssertEqual(drawn.height, 32 * 450 / 900, accuracy: 0.001)
    }

    func testThePickerRendersForEveryChoice() {
        for width in PopupWidth.allCases {
            for height in PopupHeight.allCases {
                settings.popupSize = PopupSize(width: width, height: height)
                let window = NSWindow(contentViewController: NSHostingController(rootView: PopupSizePicker(settings: settings).frame(width: 600, height: 400)))
                window.isReleasedWhenClosed = false
                window.orderFront(nil)
                window.layoutIfNeeded()
                XCTAssertGreaterThan(window.contentView?.fittingSize.height ?? 0, 0)
                window.close()
            }
        }
    }
}
