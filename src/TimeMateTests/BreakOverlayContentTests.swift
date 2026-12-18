//  Created by homielab.com

import XCTest

@testable import TimeMate

final class BreakOverlayContentTests: XCTestCase {
  private let suiteName = "TimeMateBreakOverlayContentTests"
  private var defaults: UserDefaults!

  override func setUp() {
    super.setUp()
    UserDefaults().removePersistentDomain(forName: suiteName)
    defaults = UserDefaults(suiteName: suiteName)
  }

  override func tearDown() {
    defaults = nil
    UserDefaults().removePersistentDomain(forName: suiteName)
    super.tearDown()
  }

  func testCatAndTipShowUntilTurnedOff() {
    for key in [SettingsKey.overlayShowCat, SettingsKey.overlayShowTip] {
      XCTAssertTrue(BreakOverlayContent.isShown(key, in: defaults), "unset shows \(key)")
      defaults.set(false, forKey: key)
      XCTAssertFalse(BreakOverlayContent.isShown(key, in: defaults), key)
      defaults.set(true, forKey: key)
      XCTAssertTrue(BreakOverlayContent.isShown(key, in: defaults), key)
    }
  }

  func testTheTwoSwitchesAreIndependent() {
    defaults.set(false, forKey: SettingsKey.overlayShowCat)
    XCTAssertTrue(BreakOverlayContent.isShown(SettingsKey.overlayShowTip, in: defaults))
    defaults.set(true, forKey: SettingsKey.overlayShowCat)
    defaults.set(false, forKey: SettingsKey.overlayShowTip)
    XCTAssertTrue(BreakOverlayContent.isShown(SettingsKey.overlayShowCat, in: defaults))
  }

  func testCatShowsOnlyOnTheMainScreenWhenTurnedOn() {
    XCTAssertTrue(BreakOverlayContent.showsCat(isPrimary: true, catEnabled: true))
    XCTAssertFalse(BreakOverlayContent.showsCat(isPrimary: true, catEnabled: false))
    XCTAssertFalse(BreakOverlayContent.showsCat(isPrimary: false, catEnabled: true))
    XCTAssertFalse(BreakOverlayContent.showsCat(isPrimary: false, catEnabled: false))
  }

  func testMessagesTakeRoomOnlyWhenOneShows() {
    XCTAssertTrue(BreakOverlayContent.showsMessages(showsTip: true, hasToday: true))
    XCTAssertTrue(BreakOverlayContent.showsMessages(showsTip: true, hasToday: false))
    XCTAssertTrue(
      BreakOverlayContent.showsMessages(showsTip: false, hasToday: true),
      "today's progress still shows without the tip")
    XCTAssertFalse(BreakOverlayContent.showsMessages(showsTip: false, hasToday: false))
  }
}
