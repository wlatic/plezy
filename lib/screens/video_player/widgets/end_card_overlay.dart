import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../focus/focusable_button.dart';
import '../../../media/catalog_item_ref.dart';
import '../../../media/ids.dart';
import '../../../media/media_item.dart';
import '../../../utils/provider_extensions.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/optimized_media_image.dart';
import '../../whats_next_screen.dart';

/// Fraction of the screen the picture keeps while the end card is up.
const double endCardVideoScale = 0.42;

/// How many suggestions the end card shows.
const int endCardSuggestionCount = 6;

/// The suggestions the end card offers: unwatched library titles first, then
/// titles to request if the library has too few.
List<MediaItem> endCardItems(WhatsNextSuggestions suggestions) => [
  ?suggestions.pick,
  ...suggestions.fromLibrary.where((item) => !item.isWatched),
  ...suggestions.toRequest,
].take(endCardSuggestionCount).toList();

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
            label: const Text("What's next"),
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
            Text('Finding something to watch next…', style: theme.textTheme.titleMedium?.copyWith(color: muted)),
          ],
        ),
      );
    }

    final items = endCardItems(suggestions);
    final selected = items.firstOrNull;
    final tileWidth = (size.width - 96 - 12 * (endCardSuggestionCount - 1)) / endCardSuggestionCount;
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
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: OptimizedMediaImage(
                  client: owned ? context.tryGetMediaClientForServer(serverIdOrNull(item.serverId)) : null,
                  imagePath: item.thumbPath,
                  width: tileWidth,
                  height: tileHeight,
                  fit: BoxFit.cover,
                ),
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
                  Text(owned ? 'Watch now' : 'Download', style: theme.textTheme.labelLarge?.copyWith(color: textColor)),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Positioned.fill(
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
                  width: size.width * (1 - endCardVideoScale) - 128,
                  // Level with the bottom of the shrunken picture.
                  height: size.height * endCardVideoScale - 40,
                  child: shown == null
                      ? Text(
                          'Nothing like this to suggest yet.',
                          style: theme.textTheme.titleMedium?.copyWith(color: textColor),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              shown.isCatalogItem
                                  ? 'Not in your library yet — Download to ask for it'
                                  : 'In your library',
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
                    for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: 12), tile(i)],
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
                        child: const Text('Watch credits'),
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
                        child: const Text('More suggestions'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
