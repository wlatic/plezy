import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../i18n/strings.g.dart';
import '../../media/live_picks_client.dart';
import '../../providers/multi_server_provider.dart';
import '../../services/live_picks_service.dart';
import '../../services/settings_service.dart';
import '../../utils/app_logger.dart';
import '../../utils/dialogs.dart';
import '../../utils/snackbar_helper.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/focusable_list_tile.dart';
import '../../widgets/loading_indicator_box.dart';
import '../../widgets/setting_tile.dart';
import '../../widgets/settings_page.dart';

/// Which teams and sports the live sport row follows. Saved with the
/// Jellyfin user, so every device follows the same ones.
class LivePicksScreen extends StatefulWidget {
  const LivePicksScreen({super.key});

  @override
  State<LivePicksScreen> createState() => _LivePicksScreenState();
}

class _LivePicksScreenState extends State<LivePicksScreen> {
  LivePicksConfigClient? _client;
  String? _url;
  List<String> _interests = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final clients = context.read<MultiServerProvider>().serverManager.onlineClients.values;
    for (final client in clients) {
      if (client is! LivePicksConfigClient) continue;
      try {
        final prefs = client as LivePicksConfigClient;
        final config = await prefs.fetchLivePicksConfig();
        if (config.url == null) continue;
        // Nothing saved yet: start from what the service follows by itself.
        final interests = config.interests ?? await LivePicksService.defaultInterests(config.url!);
        if (!mounted) return;
        setState(() {
          _client = prefs;
          _url = config.url;
          _interests = interests;
        });
        break;
      } catch (e) {
        appLogger.w('Live picks: could not read what to follow', error: e);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save(List<String> interests) async {
    final before = _interests;
    setState(() => _interests = interests);
    try {
      await _client!.saveLivePicksInterests(interests);
    } catch (e) {
      appLogger.w('Live picks: could not save what to follow', error: e);
      if (!mounted) return;
      setState(() => _interests = before);
      showErrorSnackBar(context, t.livePicks.couldNotSave);
    }
  }

  Future<void> _add() async {
    final typed = (await showTextInputDialog(
      context,
      title: t.livePicks.add,
      labelText: t.livePicks.addLabel,
      hintText: t.livePicks.addHint,
    ))?.trim();
    if (typed == null || typed.isEmpty || !mounted) return;
    var results = const <({String name, String label})>[];
    try {
      results = await LivePicksService.search(_url!, typed);
    } catch (e) {
      appLogger.w('Live picks: search failed', error: e);
    }
    if (!mounted) return;
    final picked = await showOptionPickerDialog<String>(
      context,
      title: t.livePicks.add,
      options: [
        for (final result in results) (icon: null, label: '${result.name} · ${result.label}', value: result.name),
        (icon: Symbols.search_rounded, label: t.livePicks.useKeyword(text: typed), value: typed),
      ],
    );
    if (picked == null || !mounted) return;
    if (_interests.any((other) => other.toLowerCase() == picked.toLowerCase())) return;
    await _save([..._interests, picked]);
  }

  Future<void> _remove(String interest) async {
    final confirmed = await showConfirmDialog(
      context,
      title: t.livePicks.remove(name: interest),
      message: t.livePicks.removeNote,
      confirmText: t.livePicks.stopFollowing,
    );
    if (!confirmed || !mounted) return;
    await _save([
      for (final other in _interests)
        if (other != interest) other,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: Text(t.livePicks.settingsTitle),
      children: [
        SettingSwitchTile(
          pref: SettingsService.livePicksRow,
          icon: Symbols.live_tv_rounded,
          title: t.livePicks.row,
          subtitle: t.livePicks.rowDescription,
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: LoadingIndicatorBox()),
          )
        else if (_client == null)
          FocusableListTile(
            leading: const AppIcon(Symbols.cloud_off_rounded),
            title: Text(t.livePicks.notSetUp),
            subtitle: Text(t.livePicks.notSetUpNote),
            onTap: () {},
          )
        else ...[
          for (final interest in _interests)
            FocusableListTile(
              leading: const AppIcon(Symbols.star_rounded, fill: 1),
              title: Text(interest),
              trailing: const AppIcon(Symbols.close_rounded),
              onTap: () => unawaited(_remove(interest)),
            ),
          FocusableListTile(
            leading: const AppIcon(Symbols.add_rounded),
            title: Text(t.livePicks.add),
            onTap: () => unawaited(_add()),
          ),
        ],
      ],
    );
  }
}
