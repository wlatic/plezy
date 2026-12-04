import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../media/ids.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/new_episodes_client.dart';
import '../mixins/disposable_change_notifier_mixin.dart';
import '../services/settings_service.dart';
import '../utils/app_logger.dart';
import '../utils/global_key_utils.dart';
import 'multi_server_provider.dart';

/// Which shows the user watches have new episodes, per online server, for
/// the New episode / New season strip on show posters. Refreshed when older
/// than [ttl] and a poster asks.
class NewEpisodesProvider extends ChangeNotifier with DisposableChangeNotifierMixin {
  NewEpisodesProvider(this._multiServer, {this.ttl = const Duration(minutes: 10)}) {
    _multiServer.addOnlineServersListener(_onServersChanged);
    _onServersChanged(_multiServer.onlineServerIds.toSet());
  }

  final MultiServerProvider _multiServer;
  final Duration ttl;
  final Map<String, NewEpisodes> _bySeriesKey = {};
  final Map<String, DateTime> _loadedAt = {};
  final Set<String> _loading = {};

  @override
  void dispose() {
    _multiServer.removeOnlineServersListener(_onServersChanged);
    super.dispose();
  }

  void _onServersChanged(Set<String> online) {
    for (final serverId in online) {
      _refresh(serverId);
    }
  }

  /// What is new for [show], or null.
  NewEpisodes? forShow(MediaItem show) {
    if (show.kind != MediaKind.show) return null;
    final serverId = show.serverId;
    if (serverId == null) return null;
    final loadedAt = _loadedAt[serverId];
    if (loadedAt == null || DateTime.now().difference(loadedAt) > ttl) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh(serverId));
    }
    return _bySeriesKey[buildGlobalKey(ServerId(serverId), show.id)];
  }

  Future<void> _refresh(String serverId) async {
    if (isDisposed || !_loading.add(serverId)) return;
    try {
      final client = _multiServer.getClientForServer(ServerId(serverId));
      if (client is! NewEpisodesClient) return;
      final found = await (client as NewEpisodesClient).fetchNewEpisodes();
      if (isDisposed) return;
      final prefix = buildGlobalKey(ServerId(serverId), '');
      _bySeriesKey.removeWhere((key, _) => key.startsWith(prefix));
      for (final entry in found.entries) {
        _bySeriesKey[buildGlobalKey(ServerId(serverId), entry.key)] = entry.value;
      }
      _loadedAt[serverId] = DateTime.now();
      safeNotifyListeners();
    } catch (e) {
      appLogger.w('New episodes: could not load for $serverId', error: e);
      _loadedAt[serverId] = DateTime.now();
    } finally {
      _loading.remove(serverId);
    }
  }
}

/// The strip text for [item], or null: needs the provider in scope and the
/// setting on.
NewEpisodes? newEpisodesFor(BuildContext context, MediaItem item) {
  if (item.kind != MediaKind.show) return null;
  if (!(SettingsService.instanceOrNull?.read(SettingsService.newEpisodeBadges) ?? true)) return null;
  return context.watch<NewEpisodesProvider?>()?.forShow(item);
}
