import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/media/media_item.dart';
import 'package:plezy/models/live_pick.dart';
import 'package:plezy/services/live_pick_reminders.dart';
import 'package:plezy/services/settings_service.dart';

import '../test_helpers/prefs.dart';

Map<String, Object?> event({
  String id = 'a',
  String start = '2026-12-12T15:00:00+00:00',
  String end = '2026-12-12T17:00:00+00:00',
}) => {
  'id': id,
  'title': 'Luton v Wigan',
  'subtitle': 'League One',
  'sport': 'soccer',
  'start': start,
  'end': end,
  'logos': ['http://x/1.png', 'http://x/2.png'],
  'timeKnown': true,
  'channels': [
    {'name': 'Wigan Athletic', 'number': '2219', 'url': 'http://tv/1', 'logo': null, 'match': 'team'},
    {'name': 'Bad', 'number': '1', 'url': 'file:///etc/passwd'},
  ],
};

void main() {
  group('LivePick', () {
    test('survives the trip through a MediaItem and the home cache', () {
      final pick = LivePick.fromJson(event(), serverId: 's1')!;
      final restored = MediaItem.fromJson(pick.toMediaItem().toJson()).livePick!;
      expect(restored.start, pick.start);
      expect(restored.serverId, 's1');
      expect(restored.channels.single.url, 'http://tv/1');
      expect(restored.logos, hasLength(2));
    });

    test('keeps only http channels', () {
      expect(LivePick.fromJson(event())!.channels.map((c) => c.name), ['Wigan Athletic']);
    });

    test('is live between its start and end only', () {
      final pick = LivePick.fromJson(event())!;
      expect(pick.isLive(DateTime.utc(2026, 12, 12, 14, 59)), isFalse);
      expect(pick.isLive(DateTime.utc(2026, 12, 12, 15)), isTrue);
      expect(pick.isLive(DateTime.utc(2026, 12, 12, 17)), isFalse);
      expect(pick.isOver(DateTime.utc(2026, 12, 12, 17)), isTrue);
    });

    test('refuses an event without a time', () {
      expect(LivePick.fromJson({...event(), 'start': null}), isNull);
    });

    test('player channels are marked as direct streams', () {
      expect(LivePick.fromJson(event())!.toLiveTvChannels().single.isDirectStream, isTrue);
    });
  });

  group('LivePickReminders', () {
    late List<String> shown;
    late LivePickReminders reminders;

    setUp(() async {
      resetSharedPreferencesForTest();
      await SettingsService.getInstance();
      await SettingsService.instance.write(SettingsService.livePickReminders, const <LivePick>[]);
      shown = [];
      reminders = LivePickReminders(show: (pick) async => shown.add(pick.id));
    });

    test('shows once, five minutes before', () async {
      await LivePickReminders.set(LivePick.fromJson(event())!, on: true);
      await reminders.check(now: DateTime.utc(2026, 12, 12, 14, 54));
      expect(shown, isEmpty);
      await reminders.check(now: DateTime.utc(2026, 12, 12, 14, 55));
      await reminders.check(now: DateTime.utc(2026, 12, 12, 14, 56));
      expect(shown, ['a']);
      expect(LivePickReminders.isSet('a'), isFalse);
    });

    test('drops one that was missed and keeps later ones', () async {
      await LivePickReminders.set(LivePick.fromJson(event())!, on: true);
      await LivePickReminders.set(
        LivePick.fromJson(event(id: 'b', start: '2026-12-13T15:00:00Z', end: '2026-12-13T17:00:00Z'))!,
        on: true,
      );
      await reminders.check(now: DateTime.utc(2026, 12, 12, 16));
      expect(shown, isEmpty);
      expect(LivePickReminders.isSet('a'), isFalse);
      expect(LivePickReminders.isSet('b'), isTrue);
    });

    test('turning one off removes it', () async {
      final pick = LivePick.fromJson(event())!;
      await LivePickReminders.set(pick, on: true);
      await LivePickReminders.set(pick, on: false);
      expect(LivePickReminders.isSet('a'), isFalse);
    });
  });
}
