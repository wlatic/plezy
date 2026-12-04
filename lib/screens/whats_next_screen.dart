import '../i18n/strings.g.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../focus/focusable_button.dart';
import '../focus/locked_hub_controller.dart';
import '../media/ids.dart';
import '../media/media_hub.dart';
import '../media/catalog_item_ref.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../providers/catalog_sources_provider.dart';
import '../services/more_like_this.dart';
import '../utils/app_logger.dart';
import '../utils/media_navigation_helper.dart';
import '../utils/provider_extensions.dart';
import '../widgets/app_icon.dart';
import '../widgets/hub_section.dart';
import '../widgets/optimized_media_image.dart';

/// Shown when a film, or the last episode of a show with nothing after it,
/// finishes: one pick from the library to play now, more from the library,
/// and new titles to request. Built from TMDB's "more like this" for what was
/// just watched (the whole show for an episode), falling back to the
/// server's own similar titles. Nothing plays on its own; Back leaves.
class WhatsNextScreen extends StatefulWidget {
  const WhatsNextScreen({super.key, required this.finished});

  final MediaItem finished;

  /// Whether [item] ending should lead here: films and episodes, not
  /// trailers, extras, music or live TV.
  static bool appliesTo(MediaItem item) =>
      (item.kind == MediaKind.movie || item.kind == MediaKind.episode) && item.serverId != null;

  @override
  State<WhatsNextScreen> createState() => _WhatsNextScreenState();
}

class _WhatsNextScreenState extends State<WhatsNextScreen> {
  final _playFocus = FocusNode(debugLabel: 'whats_next_play');
  final _focusMemory = HubFocusMemory();
  final _hubKeys = [GlobalKey<HubSectionState>(), GlobalKey<HubSectionState>()];
  bool _loading = true;
  MediaItem? _pick;
  List<MediaItem> _fromLibrary = const [];
  List<MediaItem> _toRequest = const [];

  MediaItem get _finished => widget.finished;
  bool get _isEpisode => _finished.kind == MediaKind.episode;
  String get _finishedTitle => (_isEpisode ? _finished.grandparentTitle : null) ?? _finished.title ?? '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _playFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final suggestions = await WhatsNextSuggestions.load(context, _finished);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _pick = suggestions.pick;
      _fromLibrary = suggestions.fromLibrary;
      _toRequest = suggestions.toRequest;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pick != null) {
        _playFocus.requestFocus();
      } else {
        _focusHub(0);
      }
    });
  }

  List<MediaHub> get _hubs => [
    if (_fromLibrary.isNotEmpty) _hub('library', t.jellyfinPlus.watchNowGroup, _fromLibrary),
    if (_toRequest.isNotEmpty) _hub('request', t.jellyfinPlus.downloadGroupPage, _toRequest),
  ];

  MediaHub _hub(String id, String title, List<MediaItem> items) => MediaHub(
    id: 'whats-next.$id',
    identifier: 'whats-next.$id',
    title: title,
    type: 'mixed',
    items: items,
    size: items.length,
    more: false,
    serverId: _finished.serverId,
    serverName: _finished.serverName,
  );

  void _focusHub(int index) {
    if (index < 0) {
      if (_pick != null) _playFocus.requestFocus();
      return;
    }
    if (index < _hubs.length) _hubKeys[index].currentState?.requestFocusFromMemory();
  }

  Future<void> _playPick() async {
    final pick = _pick;
    if (pick == null) return;
    // A film plays straight away; a show opens on its page, where Play
    // starts the right episode.
    await navigateToMediaItem(context, pick, playDirectly: pick.kind == MediaKind.movie);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pick = _pick;
    final hubs = _hubs;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.jellyfinPlus.youFinished(title: _finishedTitle)),
        leading: IconButton(
          icon: const AppIcon(Symbols.close_rounded, fill: 1),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : pick == null && hubs.isEmpty
          ? Center(child: Text(t.jellyfinPlus.nothingToSuggest, style: theme.textTheme.titleMedium))
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (pick != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: OptimizedMediaImage(
                            client: context.tryGetMediaClientForServer(serverIdOrNull(pick.serverId)),
                            imagePath: pick.thumbPath,
                            width: 140,
                            height: 210,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.jellyfinPlus.watchNext, style: theme.textTheme.labelLarge),
                              const SizedBox(height: 4),
                              Text(pick.title ?? '', style: theme.textTheme.headlineSmall),
                              if (pick.year != null) Text('${pick.year}', style: theme.textTheme.bodyMedium),
                              if (pick.summary case final String summary when summary.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(summary, maxLines: 4, overflow: TextOverflow.ellipsis),
                              ],
                              const SizedBox(height: 16),
                              FocusableButton(
                                focusNode: _playFocus,
                                autofocus: true,
                                useBackgroundFocus: true,
                                onPressed: _playPick,
                                onNavigateDown: () => _focusHub(0),
                                child: FilledButton.icon(
                                  onPressed: _playPick,
                                  icon: AppIcon(
                                    pick.kind == MediaKind.movie ? Symbols.play_arrow_rounded : Symbols.info_rounded,
                                    fill: 1,
                                  ),
                                  label: Text(pick.kind == MediaKind.movie ? t.jellyfinPlus.play : t.jellyfinPlus.open),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                for (var i = 0; i < hubs.length; i++)
                  HubSection(
                    key: _hubKeys[i],
                    hub: hubs[i],
                    focusMemory: _focusMemory,
                    icon: i == 0 && _fromLibrary.isNotEmpty ? Symbols.video_library_rounded : Symbols.explore_rounded,
                    inset: true,
                    onVerticalNavigation: (isUp) {
                      final target = isUp ? i - 1 : i + 1;
                      if (target >= hubs.length) return true;
                      _focusHub(target);
                      return true;
                    },
                    onBack: () => Navigator.pop(context),
                  ),
              ],
            ),
    );
  }
}

/// What to suggest after [finished]: TMDB's "more like this" for it (the
/// whole show for an episode), else the server's own similar titles, split
/// into one unwatched library pick, more from the library, and titles to
/// request. Shared by [WhatsNextScreen] and the player's end-credits card.
class WhatsNextSuggestions {
  const WhatsNextSuggestions({this.pick, this.fromLibrary = const [], this.toRequest = const []});

  final MediaItem? pick;
  final List<MediaItem> fromLibrary;
  final List<MediaItem> toRequest;

  bool get isEmpty => pick == null && fromLibrary.isEmpty && toRequest.isEmpty;

  static Future<WhatsNextSuggestions> load(BuildContext context, MediaItem finished) async {
    final isEpisode = finished.kind == MediaKind.episode;
    final title = (isEpisode ? finished.grandparentTitle : null) ?? finished.title ?? '';
    final client = context.tryGetMediaClientForServer(serverIdOrNull(finished.serverId));
    final targetId = isEpisode ? finished.grandparentId : finished.id;
    final sources = context.read<CatalogSourcesProvider?>();
    var items = const <MediaItem>[];
    if (client != null && targetId != null) {
      final tmdb = await MoreLikeThis.load(
        sources: sources,
        client: client,
        itemId: targetId,
        kind: isEpisode ? MediaKind.show : MediaKind.movie,
        title: title,
        serverId: finished.serverId,
      );
      if (tmdb != null) {
        items = tmdb;
      } else {
        try {
          final hubs = await client.fetchRelatedHubs(targetId, count: 20);
          items = [for (final hub in hubs) ...hub.items];
        } catch (e) {
          appLogger.w("What's next: no similar titles", error: e);
        }
      }
    }
    // Unwatched library titles first: those are the ones to play next.
    final library = [
      for (final item in items)
        if (!item.isCatalogItem) item,
    ];
    library.sort((a, b) => (a.isWatched ? 1 : 0).compareTo(b.isWatched ? 1 : 0));
    final pick = library.where((item) => !item.isWatched).firstOrNull;
    return WhatsNextSuggestions(
      pick: pick,
      fromLibrary: [
        for (final item in library)
          if (item != pick) item,
      ],
      toRequest: [
        for (final item in items)
          if (item.isCatalogItem) item,
      ],
    );
  }
}
