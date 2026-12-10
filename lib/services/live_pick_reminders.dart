import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/live_pick.dart';
import 'settings_service.dart';

/// Reminders for live picks, shown while the app is open. Kept on this device.
class LivePickReminders {
  LivePickReminders({required this.show});

  /// Presents one due reminder.
  final Future<void> Function(LivePick pick) show;

  /// How early a reminder shows, and how late one still makes sense after the
  /// app was closed at the start.
  static const lead = Duration(minutes: 5);
  static const _late = Duration(minutes: 45);

  Timer? _timer;
  bool _showing = false;

  static List<LivePick> get _all => SettingsService.instanceOrNull?.read(SettingsService.livePickReminders) ?? const [];

  static Future<void> _save(List<LivePick> picks) async =>
      SettingsService.instanceOrNull?.write(SettingsService.livePickReminders, picks);

  static bool isSet(String id) => _all.any((pick) => pick.id == id);

  static Future<void> set(LivePick pick, {required bool on}) => _save([
    for (final other in _all)
      if (other.id != pick.id) other,
    if (on) pick,
  ]);

  void start() {
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => unawaited(check()));
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  /// Shows the first due reminder and drops the ones whose time has passed.
  @visibleForTesting
  Future<void> check({DateTime? now}) async {
    if (_showing) return;
    final at = now ?? DateTime.now();
    final all = _all;
    bool tooLate(LivePick pick) => at.isAfter(pick.start.add(_late));
    final due = all.where((pick) => !tooLate(pick) && !at.isBefore(pick.start.subtract(lead))).firstOrNull;
    final left = [
      for (final pick in all)
        if (pick.id != due?.id && !tooLate(pick)) pick,
    ];
    if (left.length != all.length) await _save(left);
    if (due == null) return;
    _showing = true;
    try {
      await show(due);
    } finally {
      _showing = false;
    }
  }
}
