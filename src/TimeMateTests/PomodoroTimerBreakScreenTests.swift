//  Dismiss-on-activity and reopen-on-idle for the break screen.

import XCTest

@testable import TimeMate

/// A break screen put away with the mouse or keyboard, on `PomodoroTimer`. Debug builds
/// count minutes as seconds, so a 40-"minute" break lasts 40 s of the fake clock.
final class PomodoroTimerBreakScreenTests: TimerTestCase {
  /// A timer whose focus session just ended and whose short break runs.
  private func makeRunningBreak(short: Int = 40, keepBreakOpen: Bool = true) {
    timer = makeTimer(short: short, keepBreakOpen: keepBreakOpen)
    timer.startTimer()
    finishSession(timer)
    XCTAssertEqual(timer.currentSessionType, .shortBreak)
    XCTAssertEqual(timer.state, .active)
  }

  func testOnlyARunningBreakCanBePutAway() {
    timer.startTimer()
    timer.dismissBreakScreen()
    XCTAssertFalse(timer.isBreakScreenDismissed, "focus has no break screen")

    makeRunningBreak()
    timer.dismissBreakScreen()
    XCTAssertTrue(timer.isBreakScreenDismissed)
    XCTAssertEqual(timer.state, .active, "the break keeps running")
  }

  func testABreakPutAwayMovesOnAtItsEnd() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    finishSession(timer)
    XCTAssertFalse(timer.isWaitingToContinue)
    XCTAssertEqual(timer.currentSessionType, .focus)
    XCTAssertEqual(timer.state, .active)
    XCTAssertFalse(timer.isBreakScreenDismissed)
  }

  func testABreakScreenLeftUpStillWaitsAtTheEnd() {
    makeRunningBreak()
    finishSession(timer)
    XCTAssertTrue(timer.isWaitingToContinue)
  }

  func testItComesBackAfterTheUserIsAway() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    XCTAssertEqual(idleChecks.count, 1)
    XCTAssertEqual(idleChecks.first?.delay, 30)
    runIdleCheck(away: true)
    XCTAssertFalse(timer.isBreakScreenDismissed)
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testItStaysAwayWhileTheUserKeepsWorking() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    idleTime = 0
    runIdleCheck(away: false)
    XCTAssertTrue(timer.isBreakScreenDismissed)
    XCTAssertEqual(idleChecks.first?.delay, 30)
  }

  func testTheCheckWaitsOnlyForTheTimeStillMissing() {
    makeRunningBreak()
    idleTime = 12
    timer.dismissBreakScreen()
    XCTAssertEqual(idleChecks.first?.delay, 18)
  }

  func testNeverKeepsItAway() {
    defaults.set(BreakOverlayReopenPolicy.never, forKey: SettingsKey.overlayReopenDelay)
    makeRunningBreak()
    timer.dismissBreakScreen()
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testItDoesNotComeBackInTheBreaksLastSeconds() {
    makeRunningBreak(short: 40)
    timer.dismissBreakScreen()
    runTicks(timer, 6)  // 34 s left; the check runs 30 s later, at 4 s left.
    runIdleCheck(away: true)
    XCTAssertTrue(timer.isBreakScreenDismissed)
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testPostponeForgetsIt() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    timer.postponeBreak(minutes: 1)
    XCTAssertFalse(timer.isBreakScreenDismissed)
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testSkipForgetsIt() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    timer.skipSession()
    XCTAssertFalse(timer.isBreakScreenDismissed)
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testPausingTheBreakForgetsIt() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    timer.pauseTimer()
    XCTAssertFalse(timer.isBreakScreenDismissed)
    XCTAssertTrue(idleChecks.isEmpty)
  }

  func testChangingTheDelayReschedulesTheCheck() {
    makeRunningBreak()
    timer.dismissBreakScreen()
    defaults.set(120, forKey: SettingsKey.overlayReopenDelay)
    drainMainQueue()
    XCTAssertEqual(idleChecks.count, 1)
    XCTAssertEqual(idleChecks.first?.delay, 120)
  }
}
