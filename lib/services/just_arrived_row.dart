import '../i18n/strings.g.dart';
import '../media/library_tmdb_index.dart';
import '../media/media_hub.dart';
import '../media/media_server_client.dart';
import '../utils/app_logger.dart';
import 'catalog/seerr_catalog_source.dart';
import 'settings_service.dart';

/// "Just arrived for you": what the user requested (through Seerr) that is
/// now in the library, newest first. Goes once watched, or after [window].
abstract final class JustArrivedRow {
  static const window = Duration(days: 14);

  /// Set by the profile session to the connected Seerr source, if any.
  static SeerrCatalogSource? Function()? seerrSource;

  /// [hubs] with the row put first (right under Continue Watching).
  static Future<List<MediaHub>> prepend(List<MediaHub> hubs, MediaServerClient client, {int limit = 20}) async {
    if (!(SettingsService.instanceOrNull?.read(SettingsService.justArrivedRow) ?? true)) return hubs;
    final seerr = seerrSource?.call();
    if (seerr == null || client is! LibraryTmdbIndexClient) return hubs;
    try {
      final me = (client as LibraryTmdbIndexClient).libraryUserId.replaceAll('-', '').toLowerCase();
      final since = DateTime.now().toUtc().subtract(window);
      final arrived = await seerr.client.getArrivedRequests();
      final ids = <String>[];
      for (final request in arrived) {
        final by = request.requestedByJellyfinUser?.replaceAll('-', '').toLowerCase();
        if (by != me || request.addedAt.isBefore(since)) continue;
        if (!ids.contains(request.jellyfinItemId)) ids.add(request.jellyfinItemId);
      }
      if (ids.isEmpty) return hubs;
      final items = await (client as LibraryTmdbIndexClient).fetchItemsByIds(ids);
      // Keep Seerr's newest-first order; drop what has been watched.
      final byId = {for (final item in items) item.id.replaceAll('-', '').toLowerCase(): item};
      final fresh = [
        for (final id in ids)
          if (byId[id.replaceAll('-', '').toLowerCase()] case final item? when !item.isWatched) item,
      ].take(limit).toList();
      if (fresh.isEmpty) return hubs;
      final row = MediaHub(
        id: 'just-arrived',
        identifier: 'just-arrived',
        title: t.jellyfinPlus.justArrivedRow,
        type: 'mixed',
        items: fresh,
        size: fresh.length,
        more: false,
        serverId: hubs.firstOrNull?.serverId,
        serverName: hubs.firstOrNull?.serverName,
      );
      return [row, ...hubs];
    } catch (e) {
      appLogger.w('Just arrived: could not load', error: e);
      return hubs;
    }
  }
}
