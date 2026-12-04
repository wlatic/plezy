import '../media/catalog_item_ref.dart';
import '../media/media_hub.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../models/catalog/catalog_item.dart';
import '../models/catalog/catalog_metadata.dart';
import '../utils/app_logger.dart';
import 'catalog/catalog_source.dart';
import 'catalog/seerr_catalog_source.dart';
import 'settings_service.dart';

/// Turns the home Upcoming Movies row (films Radarr is waiting for, from
/// the Home Screen Sections plugin) into one you can act on, through Seerr:
/// each Radarr film becomes its TMDB title marked as waiting to download, so
/// it opens a full page; then Seerr's other upcoming films follow, with their
/// own request state, so a film nobody asked for yet can be requested.
abstract final class UpcomingMoviesRow {
  static bool isUpcomingMovies(MediaHub hub) => hub.identifier?.endsWith('.UpcomingMovies') ?? false;

  static Future<MediaHub> enrich(MediaHub hub, SeerrCatalogSource seerr, {int limit = 20}) async {
    try {
      final upcoming = (await seerr.fetchRow(CatalogRowId.upcomingMovies)).items;
      String norm(String? s) => (s ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final used = <String>{};
      final items = <MediaItem>[];

      Future<CatalogItem?> findFor(MediaItem radarr) async {
        final title = norm(radarr.title);
        bool sameFilm(CatalogItem c) =>
            c.kind == MediaKind.movie && norm(c.title) == title && (radarr.year == null || c.year == radarr.year);
        final inUpcoming = upcoming.where(sameFilm).firstOrNull;
        if (inUpcoming != null) return inUpcoming;
        try {
          return (await seerr.search(radarr.title ?? '', limit: 10)).where(sameFilm).firstOrNull;
        } catch (_) {
          return null;
        }
      }

      final matches = await Future.wait([for (final radarr in hub.items) findFor(radarr)]);
      for (var i = 0; i < hub.items.length; i++) {
        final match = matches[i];
        if (match == null) {
          items.add(hub.items[i]);
          continue;
        }
        used.add(match.identityKey);
        // Radarr already has it: requested, waiting for its release.
        final state = match.serverState;
        final waiting = state?.availability == null && state?.request == null
            ? CatalogServerState(request: CatalogRequestState.approved)
            : state;
        items.add(
          match
              .enrichedWith(
                CatalogItem(
                  source: match.source,
                  kind: match.kind,
                  title: match.title,
                  ids: match.ids,
                  serverState: waiting,
                ),
              )
              .toMediaItem(),
        );
      }
      for (final film in upcoming) {
        if (items.length >= limit) break;
        if (film.kind != MediaKind.movie || !used.add(film.identityKey)) continue;
        if (film.serverState?.availability != null) continue;
        items.add(film.toMediaItem());
      }
      return MediaHub(
        id: hub.id,
        identifier: hub.identifier,
        title: hub.title,
        type: hub.type,
        items: items,
        size: items.length,
        more: false,
        serverId: hub.serverId,
        serverName: hub.serverName,
      );
    } catch (e) {
      appLogger.w('Upcoming Movies: Seerr unavailable, keeping Radarr list', error: e);
      return hub;
    }
  }

  /// Set by the profile session to the connected Seerr source, if any.
  static SeerrCatalogSource? Function()? seerrSource;

  static Future<List<MediaHub>> enrichAll(List<MediaHub> hubs) async {
    if (!(SettingsService.instanceOrNull?.read(SettingsService.requestableUpcoming) ?? true)) return hubs;
    final seerr = seerrSource?.call();
    if (seerr == null || !hubs.any(isUpcomingMovies)) return hubs;
    return Future.wait([for (final hub in hubs) isUpcomingMovies(hub) ? enrich(hub, seerr) : Future.value(hub)]);
  }

  static bool isRequestable(MediaItem item) => item.isCatalogItem;
}
