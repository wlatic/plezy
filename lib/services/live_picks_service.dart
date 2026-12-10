import 'dart:convert';

import 'package:http/http.dart' as http;

import '../i18n/strings.g.dart';
import '../media/live_picks_client.dart';
import '../media/media_hub.dart';
import '../media/media_server_client.dart';
import '../models/live_pick.dart';
import '../utils/app_logger.dart';
import '../utils/platform_http_client_stub.dart'
    if (dart.library.io) '../utils/platform_http_client_io.dart'
    as platform;
import 'settings_service.dart';

/// Talks to the household's live-picks service (fixtures matched to IPTV
/// channels) and builds the home row from it.
abstract final class LivePicksService {
  static const _timeout = Duration(seconds: 20);

  /// Home must not wait on this row; a slow answer shows on the next refresh.
  static const _homeTimeout = Duration(seconds: 5);

  static Future<Map<String, dynamic>> _get(
    String base,
    String path,
    Map<String, Object> query,
    Duration timeout,
  ) async {
    final client = platform.createPlatformClient();
    try {
      final root = Uri.parse(base.endsWith('/') ? base.substring(0, base.length - 1) : base);
      final uri = root.replace(path: '${root.path}$path', queryParameters: query.isEmpty ? null : query);
      final response = await client.get(uri).timeout(timeout);
      if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}', uri);
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } finally {
      client.close();
    }
  }

  static Future<List<LivePick>> fetch(LivePicksConfig config, {String? serverId, Duration timeout = _timeout}) async {
    final url = config.url;
    final interests = config.interests;
    if (url == null || (interests != null && interests.isEmpty)) return const [];
    final body = await _get(url, '/events', {'i': ?interests}, timeout);
    final events = body['events'];
    if (events is! List) return const [];
    return [
      for (final event in events)
        if (LivePick.fromJson(event, serverId: serverId) case final pick? when !pick.isOver()) pick,
    ];
  }

  /// What the service follows when the user has not chosen.
  static Future<List<String>> defaultInterests(String url) async {
    final interests = (await _get(url, '/interests', const {}, _timeout))['interests'];
    return interests is List ? interests.whereType<String>().toList() : const [];
  }

  /// Teams and sports matching [query], as (name, league).
  static Future<List<({String name, String label})>> search(String url, String query) async {
    final results = (await _get(url, '/search', {'q': query}, _timeout))['results'];
    return [
      if (results is List)
        for (final result in results)
          if (result case {'name': final String name, 'label': final String label}) (name: name, label: label),
    ];
  }

  /// What the TV home shows above the row for the focused event.
  static String _summary(LivePick pick) {
    final channel = pick.channels.firstOrNull;
    return [
      ?pick.subtitle,
      channel == null ? t.livePicks.noChannel : t.livePicks.onChannel(name: channel.name),
    ].join('\n');
  }

  /// [hubs] with the row put first (right under Continue Watching). No row
  /// without a service, with nothing on, or when it does not answer in time.
  static Future<List<MediaHub>> prepend(List<MediaHub> hubs, MediaServerClient client) async {
    if (!(SettingsService.instanceOrNull?.read(SettingsService.livePicksRow) ?? true)) return hubs;
    if (client is! LivePicksConfigClient) return hubs;
    try {
      final config = await (client as LivePicksConfigClient).fetchLivePicksConfig();
      final picks = await fetch(config, serverId: client.serverId, timeout: _homeTimeout);
      if (picks.isEmpty) return hubs;
      return [
        MediaHub(
          id: 'live-picks',
          identifier: 'live-picks',
          title: t.livePicks.row,
          type: 'clip',
          items: [for (final pick in picks) pick.toMediaItem(summary: _summary(pick))],
          size: picks.length,
          serverId: hubs.firstOrNull?.serverId,
          serverName: hubs.firstOrNull?.serverName,
        ),
        ...hubs,
      ];
    } catch (e) {
      appLogger.w('Live picks: could not load', error: e);
      return hubs;
    }
  }
}
