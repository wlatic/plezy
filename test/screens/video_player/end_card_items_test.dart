import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/media/media_backend.dart';
import 'package:plezy/media/media_item.dart';
import 'package:plezy/media/media_kind.dart';
import 'package:plezy/screens/video_player/widgets/end_card_overlay.dart';
import 'package:plezy/screens/whats_next_screen.dart';

MediaItem _item(String id) => MediaItem(id: id, backend: MediaBackend.jellyfin, kind: MediaKind.movie, title: id);
List<MediaItem> _n(String p, int n) => [for (var i = 0; i < n; i++) _item('$p$i')];

void main() {
  test('three of each when both sides have plenty', () {
    final items = endCardItems(
      WhatsNextSuggestions(pick: _item('pick'), fromLibrary: _n('own', 8), toRequest: _n('ask', 8)),
    );
    expect(items.map((i) => i.id), ['pick', 'own0', 'own1', 'ask0', 'ask1', 'ask2']);
  });

  test('a short side gives its slots to the other', () {
    expect(endCardItems(WhatsNextSuggestions(fromLibrary: _n('own', 8), toRequest: _n('ask', 1)), count: 6).length, 6);
    expect(
      endCardItems(WhatsNextSuggestions(fromLibrary: _n('own', 1), toRequest: _n('ask', 8))).map((i) => i.id).first,
      'own0',
    );
    expect(endCardItems(const WhatsNextSuggestions()).isEmpty, isTrue);
  });

  test('Download titles can be left out', () {
    final items = endCardItems(
      WhatsNextSuggestions(fromLibrary: _n('own', 8), toRequest: _n('ask', 8)),
      count: 4,
      includeDownloads: false,
    );
    expect(items.map((i) => i.id), ['own0', 'own1', 'own2', 'own3']);
  });
}
