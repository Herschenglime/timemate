//  Dismiss-on-activity and reopen-on-idle for the break screen.

import AppKit
import XCTest

@testable import TimeMate

/// The dismiss gesture on `BreakOverlayWindowController`, fed through
/// `handleDismissInput` with a fake event clock.
final class BreakOverlayDismissControllerTests: XCTestCase {
  private static let suiteName = "TimeMateBreakOverlayDismissControllerTests"

  private var defaults: UserDefaults!
  private var currentTime = Date(timeIntervalSince1970: 1_000_000)
  /// Seconds on the fake `NSEvent.timestamp` clock.
  private var eventTime: TimeInterval = 500
  private var timer: PomodoroTimer!
  private var controller: BreakOverlayWindowController!

  override func setUp() {
    super.setUp()
    UserDefaults().removePersistentDomain(forName: Self.suiteName)
    defaults = UserDefaults(suiteName: Self.suiteName)
    defaults.set(30, forKey: SettingsKey.focusDuration)
    defaults.set(60, forKey: SettingsKey.shortBreakDuration)
    defaults.set(5, forKey: SettingsKey.overlaySkipDelay)
    defaults.set(true, forKey: SettingsKey.overlayEnabled)
    defaults.set(false, forKey: SettingsKey.overlaySkipFullscreen)
    defaults.set(true, forKey: SettingsKey.autoStartNextSession)
    defaults.set(true, forKey: SettingsKey.keepBreakScreenOpen)
    defaults.set(false, forKey: SettingsKey.notificationsEnabled)
    defaults.set(0.0, forKey: SettingsKey.alarmVolume)

    timer = PomodoroTimer(
      defaults: defaults,
      now: { [weak self] in self?.currentTime ?? Date(timeIntervalSince1970: 0) },
      workspaceNotificationCenter: NotificationCenter(),
      history: SessionHistory(fileURL: nil),
      playSound: { _, _ in }, isFullscreenProbe: { false })
    controller = BreakOverlayWindowController(
      timer: timer, defaults: defaults, animated: false, isFullscreenProbe: { false },
      workspaceNotificationCenter: NotificationCenter(), fallbackPollInterval: nil,
      runFade: { windows, alpha, _, done in
        for window in windows { window.alphaValue = alpha }
        done()
      }, screenChangeDelay: nil,
      eventClock: { [weak self] in self?.eventTime ?? 0 })
  }

  override func tearDown() {
    controller = nil
    timer = nil
    UserDefaults().removePersistentDomain(forName: Self.suiteName)
    super.tearDown()
  }

  private func runTicks(_ count: Int) {
    for _ in 0..<count {
      currentTime = currentTime.addingTimeInterval(1)
      eventTime += 1
      timer.handleTick()
    }
  }

  /// A running short break whose screen shows, with the skip delay over.
  private func startBreakPastSkipDelay() {
    timer.startTimer()
    timer.skipSession()
    drainMainQueue()
    XCTAssertTrue(controller.isShowingOverlay)
    runTicks(5)
    XCTAssertTrue(controller.model.countdown.canSkip)
  }

  /// A brisk move: two pointer events 100 points and 10 ms apart, after a quiet second.
  @discardableResult
  private func briskMove() -> Bool {
    eventTime += 1
    controller.handleDismissInput(.pointerMoved(location: .zero), at: eventTime)
    eventTime += 0.01
    return controller.handleDismissInput(
      .pointerMoved(location: CGPoint(x: 100, y: 0)), at: eventTime)
  }

  func testMovingTheMousePutsTheBreakScreenAwayAndTheBreakRuns() {
    startBreakPastSkipDelay()
    XCTAssertTrue(briskMove())
    XCTAssertTrue(timer.isBreakScreenDismissed)
    XCTAssertFalse(controller.isShowingOverlay)
    XCTAssertEqual(timer.state, .active)
    XCTAssertEqual(timer.currentSessionType, .shortBreak)
    XCTAssertNotNil(timer.breakScreenShownAt, "the break screen still counts as shown")
    XCTAssertEqual(timer.skipLockSeconds, 0)
  }

  func testNothingPutsItAwayDuringTheSkipDelay() {
    timer.startTimer()
    timer.skipSession()
    drainMainQueue()
    runTicks(2)
    XCTAssertFalse(briskMove())
    eventTime += 1
    XCTAssertFalse(controller.handleDismissInput(.key, at: eventTime))
    XCTAssertTrue(controller.isShowingOverlay)
    XCTAssertFalse(timer.isBreakScreenDismissed)
  }

  func testTheSettingOffKeepsItUp() {
    defaults.set(false, forKey: SettingsKey.overlayDismissGesture)
    startBreakPastSkipDelay()
    XCTAssertFalse(briskMove())
    XCTAssertTrue(controller.isShowingOverlay)
  }

  func testItComesBackWithoutAnotherSkipDelay() {
    startBreakPastSkipDelay()
    briskMove()
    XCTAssertFalse(controller.isShowingOverlay)

    timer.reopenBreakScreen()
    drainMainQueue()
    XCTAssertTrue(controller.isShowingOverlay)
    XCTAssertTrue(controller.model.countdown.canSkip)
    // It needs a fresh quiet moment before it can be put away again.
    eventTime += 0.1
    XCTAssertFalse(controller.handleDismissInput(.key, at: eventTime))
    XCTAssertTrue(briskMove())
  }

  func testInputOnAnEndedBreakStartsTheNextSession() {
    timer.startTimer()
    timer.skipSession()
    drainMainQueue()
    runTicks(60)
    XCTAssertTrue(timer.isWaitingToContinue)
    XCTAssertTrue(controller.isShowingOverlay)

    eventTime += 1
    XCTAssertTrue(controller.handleDismissInput(.key, at: eventTime))
    XCTAssertFalse(timer.isWaitingToContinue)
    XCTAssertEqual(timer.currentSessionType, .focus)
    XCTAssertEqual(timer.state, .active)
    XCTAssertFalse(controller.isShowingOverlay)
  }

  func testAClickOnTheBackgroundPutsItAway() {
    startBreakPastSkipDelay()
    eventTime += 1
    XCTAssertTrue(controller.handleDismissInput(.click, at: eventTime))
    drainMainQueue()
    XCTAssertTrue(timer.isBreakScreenDismissed)
  }

  func testAClickOnAButtonOnlyDoesWhatTheButtonDoes() {
    startBreakPastSkipDelay()
    eventTime += 1
    XCTAssertTrue(controller.handleDismissInput(.click, at: eventTime))
    // The click reached "+5 min" before the gesture's turn.
    controller.model.extendBreak()
    drainMainQueue()
    XCTAssertFalse(timer.isBreakScreenDismissed)
    XCTAssertTrue(controller.isShowingOverlay)
  }
}
