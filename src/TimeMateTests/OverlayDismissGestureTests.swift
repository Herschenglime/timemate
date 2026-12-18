//  Dismiss-on-activity and reopen-on-idle for the break screen.

import XCTest

@testable import TimeMate

final class OverlayDismissGestureTests: XCTestCase {
  private let quiet = OverlayDismissGesture.quietTimeToArm

  /// A gesture whose break screen appeared at 100 s.
  private func makeGesture() -> OverlayDismissGesture {
    var gesture = OverlayDismissGesture()
    gesture.reset(at: 100)
    return gesture
  }

  /// Two moves `points` apart, `seconds` apart, starting at `time`; returns the second's result.
  private func move(
    _ gesture: inout OverlayDismissGesture, at time: TimeInterval, points: CGFloat,
    over seconds: TimeInterval, allowed: Bool = true
  ) -> Bool {
    _ = gesture.handle(.pointerMoved(location: .zero), at: time, allowed: allowed)
    return gesture.handle(
      .pointerMoved(location: CGPoint(x: points, y: 0)), at: time + seconds, allowed: allowed)
  }

  func testFastMoveAfterAQuietMomentDismisses() {
    var gesture = makeGesture()
    XCTAssertTrue(move(&gesture, at: 100 + quiet + 0.1, points: 100, over: 0.01))
  }

  func testSlowMoveDoesNotDismiss() {
    var gesture = makeGesture()
    // 10 points in 10 ms = 1 point per ms, under the 3 needed.
    XCTAssertFalse(move(&gesture, at: 100 + quiet + 0.1, points: 10, over: 0.01))
    XCTAssertTrue(gesture.isArmed)
  }

  func testTheFirstMoveAfterTheQuietMomentNeverDismisses() {
    var gesture = makeGesture()
    // A big jump measured across the quiet gap must not count as speed.
    _ = gesture.handle(.pointerMoved(location: .zero), at: 100.1, allowed: true)
    XCTAssertFalse(
      gesture.handle(
        .pointerMoved(location: CGPoint(x: 5000, y: 0)), at: 100.1 + quiet + 0.1, allowed: true))
    XCTAssertTrue(gesture.isArmed)
  }

  func testInputRightAfterTheScreenAppearsKeepsItUp() {
    var gesture = makeGesture()
    // Still typing or moving when the break screen appears.
    XCTAssertFalse(gesture.handle(.key, at: 100.2, allowed: true))
    XCTAssertFalse(gesture.handle(.key, at: 100.6, allowed: true))
    XCTAssertFalse(move(&gesture, at: 101.0, points: 500, over: 0.01))
    XCTAssertFalse(gesture.isArmed)
    // Then still for a moment: the next key dismisses.
    XCTAssertTrue(gesture.handle(.key, at: 101.02 + quiet, allowed: true))
  }

  func testKeyAndClickDismissOnceArmed() {
    var key = makeGesture()
    XCTAssertTrue(key.handle(.key, at: 100 + quiet + 0.01, allowed: true))
    var click = makeGesture()
    XCTAssertTrue(click.handle(.click, at: 100 + quiet + 0.01, allowed: true))
  }

  func testTrackpadScrollDismissesButAWheelStepDoesNot() {
    var wheel = makeGesture()
    XCTAssertFalse(wheel.handle(.scroll(precise: false), at: 101, allowed: true))
    var trackpad = makeGesture()
    XCTAssertTrue(trackpad.handle(.scroll(precise: true), at: 101, allowed: true))
  }

  func testNothingDismissesBeforeTheSkipDelayIsOver() {
    var gesture = makeGesture()
    XCTAssertFalse(gesture.handle(.key, at: 105, allowed: false))
    XCTAssertFalse(move(&gesture, at: 106, points: 500, over: 0.01, allowed: false))
    // The delay ends while the user keeps moving: a quiet moment is still needed.
    XCTAssertFalse(gesture.handle(.key, at: 106.2, allowed: true))
    XCTAssertTrue(gesture.handle(.key, at: 106.21 + quiet, allowed: true))
  }

  func testResetDisarms() {
    var gesture = makeGesture()
    _ = gesture.handle(.pointerMoved(location: .zero), at: 102, allowed: true)
    XCTAssertTrue(gesture.isArmed)
    gesture.reset(at: 103)
    XCTAssertFalse(gesture.isArmed)
    XCTAssertFalse(gesture.handle(.key, at: 103.1, allowed: true))
  }
}

final class BreakOverlayReopenPolicyTests: XCTestCase {
  func testSanitized() {
    XCTAssertEqual(BreakOverlayReopenPolicy.sanitized(nil), 30)
    XCTAssertEqual(BreakOverlayReopenPolicy.sanitized(0), BreakOverlayReopenPolicy.never)
    XCTAssertEqual(BreakOverlayReopenPolicy.sanitized(-5), BreakOverlayReopenPolicy.never)
    XCTAssertEqual(BreakOverlayReopenPolicy.sanitized(120), 120)
    XCTAssertEqual(BreakOverlayReopenPolicy.sanitized(100_000), 3600)
  }

  func testShouldReopen() {
    XCTAssertTrue(
      BreakOverlayReopenPolicy.shouldReopen(idleSeconds: 30, delay: 30, secondsLeft: 60))
    XCTAssertFalse(
      BreakOverlayReopenPolicy.shouldReopen(idleSeconds: 29, delay: 30, secondsLeft: 60))
    XCTAssertFalse(
      BreakOverlayReopenPolicy.shouldReopen(idleSeconds: 30, delay: 30, secondsLeft: 5),
      "not in the break's last seconds")
    XCTAssertFalse(
      BreakOverlayReopenPolicy.shouldReopen(
        idleSeconds: 999, delay: BreakOverlayReopenPolicy.never, secondsLeft: 60))
  }

  func testNextCheckDelay() {
    XCTAssertEqual(BreakOverlayReopenPolicy.nextCheckDelay(idleSeconds: 0, delay: 30), 30)
    XCTAssertEqual(BreakOverlayReopenPolicy.nextCheckDelay(idleSeconds: 20, delay: 30), 10)
    XCTAssertEqual(BreakOverlayReopenPolicy.nextCheckDelay(idleSeconds: 40, delay: 30), 1)
  }

  func testLabels() {
    XCTAssertEqual(BreakOverlayReopenPolicy.label(seconds: 15), "15 s")
    XCTAssertEqual(BreakOverlayReopenPolicy.label(seconds: 120), "2 min")
    XCTAssertEqual(BreakOverlayReopenPolicy.label(seconds: BreakOverlayReopenPolicy.never), "Never")
  }
}
