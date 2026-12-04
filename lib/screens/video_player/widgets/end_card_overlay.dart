import '../../../i18n/strings.g.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../focus/focusable_button.dart';
import '../../../media/catalog_item_ref.dart';
import '../../../media/ids.dart';
import '../../../media/media_item.dart';
import '../../../utils/provider_extensions.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/optimized_media_image.dart';
import '../../../services/settings_service.dart';
import '../../whats_next_screen.dart';

/// Height of the details area above the row, as a share of the screen.
const double endCardDetailsScale = 0.42;

/// The most suggestions the end card can show (one focus node each).
const int endCardSuggestionCount = 8;

/// The suggestions the end card offers: half from the library (unwatched,
/// Watch now) and half to ask for (Download), so both always show when both
/// exist; a short side's slots go to the other.
List<MediaItem> endCardItems(WhatsNextSuggestions suggestions, {int? count, bool? includeDownloads}) {
  final settings = SettingsService.instanceOrNull;
  final total = (count ?? settings?.read(SettingsService.whatsNextCount) ?? 6).clamp(2, endCardSuggestionCount);
  final withDownloads = includeDownloads ?? settings?.read(SettingsService.whatsNextIncludeDownloads) ?? true;
  final owned = [?suggestions.pick, ...suggestions.fromLibrary.where((item) => !item.isWatched)];
  final toAsk = withDownloads ? suggestions.toRequest : const <MediaItem>[];
  final half = total ~/ 2;
  final ownedCount = owned.length.clamp(0, total - toAsk.length.clamp(0, half));
  final askCount = toAsk.length.clamp(0, total - ownedCount);
  return [...owned.take(ownedCount), ...toAsk.take(askCount)];
}

/// While end credits play: a small What's next button, and once pressed, a
/// row of suggestions beside the shrunken picture, with the selected one's
/// details, Watch credits and More suggestions. Nothing plays until the
/// viewer picks something.
class VideoPlayerEndCardOverlay extends StatefulWidget {
  const VideoPlayerEndCardOverlay({
    super.key,
    required this.visible,
    required this.expanded,
    required this.onOpen,
    required this.openFocus,
    required this.suggestions,
    required this.tileFocus,
    required this.creditsFocus,
    required this.moreFocus,
    required this.onSelect,
    required this.onWatchCredits,
    required this.onMore,
  });

  final bool visible;
  final bool expanded;
  final VoidCallback onOpen;
  final FocusNode openFocus;
  final WhatsNextSuggestions? suggestions;

  /// One per tile, [endCardSuggestionCount] long.
  final List<FocusNode> tileFocus;
  final FocusNode creditsFocus;
  final FocusNode moreFocus;
  final ValueChanged<MediaItem> onSelect;
  final VoidCallback onWatchCredits;
  final VoidCallback onMore;

  @override
  State<VideoPlayerEndCardOverlay> createState() => _VideoPlayerEndCardOverlayState();
}

class _VideoPlayerEndCardOverlayState extends State<VideoPlayerEndCardOverlay> {
  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    if (!widget.expanded) {
      return Positioned(
        right: 48,
        bottom: 48,
        child: FocusableButton(
          focusNode: widget.openFocus,
          useBackgroundFocus: true,
          onPressed: widget.onOpen,
          child: FilledButton.icon(
            onPressed: widget.onOpen,
            icon: const AppIcon(Symbols.movie_rounded, fill: 1),
            label: Text(t.jellyfinPlus.whatsNextButton),
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    const textColor = Colors.white;
    final muted = Colors.white.withValues(alpha: 0.7);
    final suggestions = widget.suggestions;
    final size = MediaQuery.sizeOf(context);

    if (suggestions == null) {
      return Positioned(
        left: 48,
        bottom: 48,
        child: Row(
          children: [
            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 12),
            Text(t.jellyfinPlus.findingSuggestions, style: theme.textTheme.titleMedium?.copyWith(color: muted)),
          ],
        ),
      );
    }

    final items = endCardItems(suggestions);
    final selected = items.firstOrNull;
    // Tiles keep the size six would have, so fewer leave room rather than grow.
    final slots = items.length.clamp(6, endCardSuggestionCount);
    final tileWidth = (size.width - 96 - 12 * (slots - 1) - 24) / slots;
    // Leave room for the label under each poster.
    final tileHeight = tileWidth * 1.3;
    void focusTiles() => items.isEmpty ? widget.moreFocus.requestFocus() : widget.tileFocus[0].requestFocus();

    Widget tile(int i) {
      final item = items[i];
      final owned = !item.isCatalogItem;
      return FocusableButton(
        focusNode: widget.tileFocus[i],
        useBackgroundFocus: true,
        onPressed: () => widget.onSelect(item),
        onNavigateLeft: i > 0 ? widget.tileFocus[i - 1].requestFocus : null,
        onNavigateRight: i < items.length - 1 ? widget.tileFocus[i + 1].requestFocus : null,
        onNavigateDown: widget.creditsFocus.requestFocus,
        child: SizedBox(
          width: tileWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    // Titles not in the library are dimmed: they cannot play.
                    child: Opacity(
                      opacity: owned ? 1 : 0.55,
                      child: OptimizedMediaImage(
                        client: owned ? context.tryGetMediaClientForServer(serverIdOrNull(item.serverId)) : null,
                        imagePath: item.thumbPath,
                        width: tileWidth,
                        height: tileHeight,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  if (!owned)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          t.jellyfinPlus.notInLibrary,
                          style: theme.textTheme.labelSmall?.copyWith(color: textColor),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // What selecting it does: play it now, or ask for it.
              Row(
                children: [
                  AppIcon(
                    owned ? Symbols.play_arrow_rounded : Symbols.download_rounded,
                    fill: 1,
                    size: 18,
                    color: textColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    owned ? t.jellyfinPlus.watchNow : t.jellyfinPlus.download,
                    style: theme.textTheme.labelLarge?.copyWith(color: textColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    // The credits keep playing full size behind; a dark wash from the left
    // and bottom keeps the suggestions readable over them.
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xF2000000), Color(0xCC000000), Color(0x33000000)],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: ListenableBuilder(
          listenable: Listenable.merge(widget.tileFocus.take(items.length).toList()),
          builder: (context, _) {
            final focused = [for (var i = 0; i < items.length; i++) widget.tileFocus[i].hasFocus].indexOf(true);
            final shown = focused >= 0 ? items[focused] : selected;
            return Padding(
              padding: const EdgeInsets.fromLTRB(48, 32, 48, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Details of the selected suggestion, beside the picture.
                  SizedBox(
                    width: size.width * 0.55,
                    // Level with the bottom of the shrunken picture.
                    height: size.height * endCardDetailsScale - 40,
                    child: shown == null
                        ? Text(
                            t.jellyfinPlus.nothingToSuggest,
                            style: theme.textTheme.titleMedium?.copyWith(color: textColor),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                shown.isCatalogItem
                                    ? t.jellyfinPlus.notInLibraryDetail
                                    : t.jellyfinPlus.inLibraryDetail,
                                style: theme.textTheme.labelLarge?.copyWith(color: muted),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                shown.title ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.headlineMedium?.copyWith(color: textColor),
                              ),
                              if (shown.year != null)
                                Text('${shown.year}', style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
                              if (shown.summary case final String summary when summary.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  summary,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                                ),
                              ],
                            ],
                          ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      for (final (label, icon, group) in [
                        (
                          t.jellyfinPlus.watchNowGroup,
                          Symbols.play_circle_rounded,
                          items.where((i) => !i.isCatalogItem),
                        ),
                        (t.jellyfinPlus.downloadGroup, Symbols.download_rounded, items.where((i) => i.isCatalogItem)),
                      ])
                        if (group.isNotEmpty)
                          SizedBox(
                            width: group.length * (tileWidth + 12) + 24,
                            child: Row(
                              children: [
                                AppIcon(icon, fill: 1, size: 18, color: muted),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(color: muted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        // A wider gap where the Watch now titles end and the
                        // Download ones begin.
                        if (i > 0) SizedBox(width: items[i].isCatalogItem != items[i - 1].isCatalogItem ? 36 : 12),
                        tile(i),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      FocusableButton(
                        focusNode: widget.creditsFocus,
                        useBackgroundFocus: true,
                        onPressed: widget.onWatchCredits,
                        onNavigateUp: focusTiles,
                        onNavigateRight: widget.moreFocus.requestFocus,
                        child: OutlinedButton(
                          onPressed: widget.onWatchCredits,
                          style: OutlinedButton.styleFrom(foregroundColor: textColor),
                          child: Text(t.jellyfinPlus.watchCredits),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FocusableButton(
                        focusNode: widget.moreFocus,
                        useBackgroundFocus: true,
                        onPressed: widget.onMore,
                        onNavigateUp: focusTiles,
                        onNavigateLeft: widget.creditsFocus.requestFocus,
                        child: OutlinedButton(
                          onPressed: widget.onMore,
                          style: OutlinedButton.styleFrom(foregroundColor: textColor),
                          child: Text(t.jellyfinPlus.moreSuggestions),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
