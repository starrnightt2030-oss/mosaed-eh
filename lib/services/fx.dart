import 'package:flutter/services.dart';

enum Sound { tap, scan, found, saved, sent, delivered, failed, removed, done }

/// Short sounds and touch feedback. Each can be turned off in the settings.
class Fx {
  static const _channel = MethodChannel('mosaed/sounds');

  var sounds = true;
  var touch = true;

  void play(Sound s) {
    if (sounds) {
      // A sound that cannot play must never stop the work it goes with.
      _channel.invokeMethod<void>(s.name).ignore();
    }
    if (!touch) return;
    switch (s) {
      case Sound.tap:
        HapticFeedback.selectionClick().ignore();
      case Sound.failed || Sound.removed:
        HapticFeedback.mediumImpact().ignore();
      case Sound.done:
        HapticFeedback.heavyImpact().ignore();
      case _:
        HapticFeedback.lightImpact().ignore();
    }
  }
}
