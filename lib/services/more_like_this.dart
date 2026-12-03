import '../media/library_tmdb_index.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_server_client.dart';
import '../models/catalog/catalog_item.dart';
import '../providers/catalog_sources_provider.dart';
import '../utils/app_logger.dart';
import 'catalog/catalog_source.dart';

/// TMDB's "more like this" for a library title, through HolyArrs (else
/// Seerr), with titles already in the library swapped for the library's own
/// items so they open and play as usual. Everything else stays a catalog
/// item that opens with a Request button.
abstract final class MoreLikeThis {
  /// Null when no request service is connected, the title has no TMDB id,
  /// or the lookup fails, so callers can fall back to the server's own list.
  static Future<List<MediaItem>?> load({
    required CatalogSourcesProvider? sources,
    required MediaServerClient client,
    required String itemId,
    required MediaKind kind,
    required String title,
    required String? serverId,
  }) async {
    if (kind != MediaKind.movie && kind != MediaKind.show) return null;
    final CatalogSource? source = sources?.holyarrsSource ?? sources?.seerrSource;
    if (source == null) return null;
    try {
      final tmdb = (await client.fetchExternalIds(itemId)).tmdb;
      if (tmdb == null) return null;
      final detail = await source.fetchDetail(
        CatalogItem(
          source: source.id,
          kind: kind,
          title: title,
          ids: CatalogItemIds(tmdb: tmdb),
        ),
        castLimit: 0,
      );
      final related = detail.related;
      if (related.isEmpty) return null;
      LibraryTmdbIndex? index;
      try {
        index = await sources?.libraryTmdbIndex?.get();
      } catch (_) {}
      String? ownedId(CatalogItem item) {
        final tmdbId = item.ids.tmdb;
        final at = tmdbId == null ? null : index?.items[LibraryTmdbIndex.key(item.kind, tmdbId)];
        return at != null && at.serverId == serverId ? at.itemId : null;
      }

      final ownedIds = [for (final item in related) ?ownedId(item)];
      var libraryItems = const <MediaItem>[];
      if (client is LibraryTmdbIndexClient && ownedIds.isNotEmpty) {
        try {
          libraryItems = await (client as LibraryTmdbIndexClient).fetchItemsByIds(ownedIds);
        } catch (_) {}
      }
      final byId = {for (final item in libraryItems) item.id: item};
      return [
        for (final item in related)
          if (byId[ownedId(item)] case final MediaItem owned) owned else item.toMediaItem(),
      ];
    } catch (e) {
      appLogger.w('More Like This from TMDB failed', error: e);
      return null;
    }
  }
}
