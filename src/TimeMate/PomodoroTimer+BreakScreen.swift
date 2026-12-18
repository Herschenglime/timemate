//  Dismiss-on-activity and reopen-on-idle for the break screen.

import Combine
import Foundation

/// The break screen put away with the mouse or keyboard (`OverlayDismissGesture`), and
/// brought back after "Show again after" seconds without input (`BreakOverlayReopenPolicy`).
extension PomodoroTimer {
  /// The "Dismiss with mouse or keyboard" setting.
  var overlayDismissGestureEnabled: Bool {
    defaults.object(forKey: SettingsKey.overlayDismissGesture) as? Bool ?? true
  }

  /// The "Show again after" seconds; `BreakOverlayReopenPolicy.never` when off.
  var overlayReopenDelay: Int {
    BreakOverlayReopenPolicy.sanitized(
      defaults.object(forKey: SettingsKey.overlayReopenDelay) as? Int)
  }

  /// Whether a break ending now would wait on its break screen: the screen can appear
  /// and wasn't put away. A break whose screen was put away while the user kept working
  /// moves on at its end like one without a break screen.
  var breakScreenShowsAtEnd: Bool {
    breakScreenCanShow && !isBreakScreenDismissed
  }

  /// Whether a running break is on: its screen can be put away or come back.
  private var isBreakRunning: Bool {
    state == .active && isBreak && !isBreakPostponed && !isWaitingToContinue
  }

  /// Puts the break screen of the running break away; the break keeps running.
  func dismissBreakScreen() {
    guard isBreakRunning, !isBreakScreenDismissed else { return }
    isBreakScreenDismissed = true
    // The break's end no longer waits on the screen: the scheduled notification says so.
    syncFallbackNotification()
  }

  /// Brings back a break screen that was put away.
  func reopenBreakScreen() {
    guard isBreakScreenDismissed else { return }
    isBreakScreenDismissed = false
    syncFallbackNotification()
  }

  /// Schedules the next look at the idle time while the break screen is put away, at
  /// the earliest moment the user can have been away for the "Show again after" time.
  func updateReopenWatch() {
    reopenWatch = nil
    guard isBreakScreenDismissed, isBreakRunning else { return }
    let delay = overlayReopenDelay
    guard delay != BreakOverlayReopenPolicy.never else { return }
    reopenWatch = scheduleIdleCheck(
      BreakOverlayReopenPolicy.nextCheckDelay(idleSeconds: idleSeconds(), delay: delay)
    ) { [weak self] in self?.checkReopen() }
  }

  /// Brings the break screen back once the user has been away long enough; otherwise
  /// looks again later. Not in the break's last seconds.
  func checkReopen() {
    reopenWatch = nil
    guard isBreakScreenDismissed, isBreakRunning else { return }
    let delay = overlayReopenDelay
    let secondsLeft = secondsRemaining
    guard secondsLeft > BreakOverlayReopenPolicy.endMargin else { return }
    if BreakOverlayReopenPolicy.shouldReopen(
      idleSeconds: idleSeconds(), delay: delay, secondsLeft: secondsLeft)
    {
      reopenBreakScreen()
    } else {
      updateReopenWatch()
    }
  }
}
