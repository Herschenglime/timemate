//  Created by homielab.com

import Foundation

/// Which optional parts of the break screen show: the cat and the relaxation tip. Both
/// show unless the user turned them off in Settings.
enum BreakOverlayContent {
  /// Whether the part behind `key` (`overlayShowCat`, `overlayShowTip`) shows; unset = shown.
  static func isShown(_ key: String, in defaults: UserDefaults) -> Bool {
    defaults.object(forKey: key) as? Bool ?? true
  }

  /// Only the overlay on the main screen has the cat, and only while it isn't turned off.
  static func showsCat(isPrimary: Bool, catEnabled: Bool) -> Bool {
    isPrimary && catEnabled
  }

  /// The lines under the cat (the tip and today's progress) take up room only when one of
  /// them shows, so with both gone the countdown keeps its place in the middle.
  static func showsMessages(showsTip: Bool, hasToday: Bool) -> Bool {
    showsTip || hasToday
  }
}
