//  Dismiss-on-activity and reopen-on-idle for the break screen.

import CoreGraphics
import Foundation

/// "Dismiss with mouse or keyboard": once the break screen has been on screen with no
/// input for a moment, using the Mac (moving the pointer briskly, a key, a click, a
/// trackpad scroll) puts it away. The break keeps running: the screen only gets out of
/// the way. Typing or nudging the mouse while it appears keeps it up, so it can't be
/// brushed away by accident.
///
/// Pure state, fed with event times and pointer positions, so it can be tested.
struct OverlayDismissGesture {
  /// Quiet time before the gesture arms, in seconds. A little longer than the gap
  /// between key presses of a slow typist, so someone still typing when the break
  /// screen appears doesn't dismiss it.
  static let quietTimeToArm: TimeInterval = 0.7
  /// Pointer speed that dismisses, in points per second (3 points per millisecond):
  /// a deliberate move, not a drift or a bumped desk.
  static let dismissSpeed: Double = 3000

  enum Input: Equatable {
    /// The pointer moved; `location` in global screen coordinates.
    case pointerMoved(location: CGPoint)
    /// A key other than Esc (Esc keeps its double-press meaning).
    case key
    /// A click on the break screen, away from its buttons.
    case click
    /// A scroll; `precise` for trackpads and Magic Mice, false for a wheel's steps.
    case scroll(precise: Bool)
  }

  /// When the last input arrived (or the screen appeared); `nil` before either.
  private(set) var lastInputTime: TimeInterval?
  /// Whether the quiet time has passed: the next input may dismiss.
  private(set) var isArmed = false
  private var lastMotion: (location: CGPoint, time: TimeInterval)?

  /// The break screen appeared (or appeared again): wait for a fresh quiet time.
  mutating func reset(at time: TimeInterval) {
    lastInputTime = time
    isArmed = false
    lastMotion = nil
  }

  /// Handles one input at `time` (seconds on a monotonic clock, like
  /// `NSEvent.timestamp`). `allowed`: whether the screen may be dismissed yet (the skip
  /// delay is over, or the break has ended and waits). Returns whether to dismiss.
  mutating func handle(_ input: Input, at time: TimeInterval, allowed: Bool) -> Bool {
    let quiet = lastInputTime.map { time - $0 >= Self.quietTimeToArm } ?? true
    guard allowed else {
      reset(at: time)
      note(input, at: time)
      return false
    }
    if !isArmed && quiet {
      isArmed = true
      // Speed counts from the first move after arming, so the quiet gap itself
      // can't look like a fast move.
      lastMotion = nil
    }
    guard isArmed else {
      lastInputTime = time
      note(input, at: time)
      return false
    }
    switch input {
    case .key, .click:
      return true
    case .scroll(let precise):
      lastInputTime = time
      return precise
    case .pointerMoved(let location):
      defer {
        lastInputTime = time
        lastMotion = (location, time)
      }
      guard let lastMotion, time > lastMotion.time else { return false }
      let dx = location.x - lastMotion.location.x
      let dy = location.y - lastMotion.location.y
      let dt = time - lastMotion.time
      return (dx * dx + dy * dy) / (dt * dt) > Self.dismissSpeed * Self.dismissSpeed
    }
  }

  private mutating func note(_ input: Input, at time: TimeInterval) {
    if case .pointerMoved(let location) = input {
      lastMotion = (location, time)
    }
  }
}

/// "Show again after": a break screen put away with the mouse or keyboard comes back
/// once the Mac has had no input for this long while the break still runs, as a
/// reminder that it's break time.
enum BreakOverlayReopenPolicy {
  /// The setting when off.
  static let never = 0
  /// Seconds Settings offers; `never` last.
  static let choices = [15, 30, 60, 120, 180, 300, 480, never]
  static let defaultSeconds = 30
  /// Not in the break's last seconds: it would only flash up and go.
  static let endMargin = 5
  /// Earliest next look at the idle time.
  static let minimumCheckDelay: TimeInterval = 1

  /// The stored seconds; the default when unset, `never` for zero or less.
  static func sanitized(_ stored: Int?) -> Int {
    guard let stored else { return defaultSeconds }
    return stored > 0 ? min(stored, 3600) : never
  }

  /// Whether the break screen comes back now.
  static func shouldReopen(idleSeconds: TimeInterval, delay: Int, secondsLeft: Int) -> Bool {
    delay != never && idleSeconds >= TimeInterval(delay) && secondsLeft > endMargin
  }

  /// When to look again: the idle time can't reach `delay` sooner than this.
  static func nextCheckDelay(idleSeconds: TimeInterval, delay: Int) -> TimeInterval {
    max(minimumCheckDelay, TimeInterval(delay) - idleSeconds)
  }

  /// Label of a choice in Settings: "30 s", "2 min", "Never".
  static func label(seconds: Int) -> String {
    if seconds == never { return NSLocalizedString("Never", comment: "") }
    if seconds < 60 {
      return String(format: NSLocalizedString("%d s", comment: ""), seconds)
    }
    return String(format: NSLocalizedString("%d min", comment: ""), seconds / 60)
  }
}
