import 'package:flutter_test/flutter_test.dart';
import 'package:plezy/media/media_kind.dart';
import 'package:plezy/models/library_explore_focus.dart';

void main() {
  test('an anime choice survives saving and needs no genres', () {
    final read = LibraryExploreFocus.parse(const LibraryExploreFocus.anime().encode())!;
    expect(read.anime, isTrue);
    expect(read.kind, MediaKind.show);
    expect(read.isEmpty, isFalse);
  });
}
