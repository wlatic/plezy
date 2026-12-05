import '../i18n/strings.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../media/media_kind.dart';
import '../models/library_explore_focus.dart';
import '../utils/dialogs.dart';
import 'app_icon.dart';

/// The outcome of [showLibraryExploreFocusDialog]: a focus to save, or
/// [cleared] to go back to the library's usual Explore rows.
class LibraryExploreFocusChoice {
  const LibraryExploreFocusChoice(this.focus);

  static const cleared = LibraryExploreFocusChoice(null);

  final LibraryExploreFocus? focus;
}

/// Lets the user pick what [libraryTitle]'s Explore tab explores: shows or
/// movies, and which genres. Null when cancelled.
Future<LibraryExploreFocusChoice?> showLibraryExploreFocusDialog(
  BuildContext context, {
  required String libraryTitle,
  required MediaKind libraryKind,
  LibraryExploreFocus? current,
}) => showScopedDialog<LibraryExploreFocusChoice>(
  context: context,
  builder: (context) => _ExploreFocusDialog(
    libraryTitle: libraryTitle,
    initialKind: current?.kind ?? (libraryKind == MediaKind.movie ? MediaKind.movie : MediaKind.show),
    initialGenres: current?.genres ?? const [],
    initialAnime: current?.anime ?? false,
    hasCurrent: current != null,
  ),
);

class _ExploreFocusDialog extends StatefulWidget {
  const _ExploreFocusDialog({
    required this.libraryTitle,
    required this.initialKind,
    required this.initialGenres,
    required this.initialAnime,
    required this.hasCurrent,
  });

  final bool initialAnime;

  final String libraryTitle;
  final MediaKind initialKind;
  final List<int> initialGenres;
  final bool hasCurrent;

  @override
  State<_ExploreFocusDialog> createState() => _ExploreFocusDialogState();
}

class _ExploreFocusDialogState extends State<_ExploreFocusDialog> {
  late MediaKind _kind = widget.initialKind;
  late final Set<int> _genres = {...widget.initialGenres};
  late bool _anime = widget.initialAnime;
  final _saveFocus = FocusNode(debugLabel: 'explore_focus_save');

  @override
  void dispose() {
    _saveFocus.dispose();
    super.dispose();
  }

  /// Down from the last choice goes to Save: with the genres hidden, the
  /// list is short and the remote would otherwise stop on it.
  KeyEventResult _downToSave(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.arrowDown) return KeyEventResult.ignored;
    _saveFocus.requestFocus();
    return KeyEventResult.handled;
  }

  void _setKind(MediaKind kind) => setState(() {
    _anime = false;
    if (kind == _kind) return;
    _kind = kind;
    // Keep the genres both kinds share (Documentary, Comedy, ...).
    _genres.removeWhere((g) => !TmdbGenres.of(kind).containsKey(g));
  });

  @override
  Widget build(BuildContext context) {
    final genres = TmdbGenres.of(_kind);
    Widget choiceTile(bool selected, String label, IconData icon, VoidCallback onTap) => ListTile(
      autofocus: selected,
      leading: AppIcon(icon, fill: 1),
      title: Text(label),
      trailing: AppIcon(selected ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded),
      onTap: onTap,
    );
    Widget kindTile(MediaKind kind, String label, IconData icon) =>
        choiceTile(!_anime && kind == _kind, label, icon, () => _setKind(kind));

    return AlertDialog(
      title: Text(t.jellyfinPlus.exploreQuestion(library: widget.libraryTitle)),
      content: SizedBox(
        width: 520,
        height: _anime ? null : 520,
        child: ListView(
          shrinkWrap: _anime,
          children: [
            Text(t.jellyfinPlus.exploreExplain, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            kindTile(MediaKind.show, t.jellyfinPlus.shows, Symbols.tv_rounded),
            kindTile(MediaKind.movie, t.jellyfinPlus.movies, Symbols.movie_rounded),
            Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _anime ? _downToSave : null,
              child: choiceTile(
                _anime,
                t.jellyfinPlus.animeSources,
                Symbols.auto_awesome_rounded,
                () => setState(() => _anime = true),
              ),
            ),
            if (!_anime) const Divider(),
            if (!_anime)
              for (final entry in genres.entries)
                CheckboxListTile(
                  value: _genres.contains(entry.key),
                  title: Text(entry.value),
                  onChanged: (on) => setState(() => on == true ? _genres.add(entry.key) : _genres.remove(entry.key)),
                ),
          ],
        ),
      ),
      actions: [
        if (widget.hasCurrent)
          TextButton(
            onPressed: () => Navigator.pop(context, LibraryExploreFocusChoice.cleared),
            child: Text(t.jellyfinPlus.usualPicks),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.jellyfinPlus.holyarrs.cancel)),
        FilledButton(
          focusNode: _saveFocus,
          onPressed: !_anime && _genres.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  LibraryExploreFocusChoice(
                    _anime
                        ? const LibraryExploreFocus.anime()
                        : LibraryExploreFocus(
                            kind: _kind,
                            // Keep the list's order, not the order they were ticked.
                            genres: [
                              for (final g in genres.keys)
                                if (_genres.contains(g)) g,
                            ],
                          ),
                  ),
                ),
          child: Text(t.common.save),
        ),
      ],
    );
  }
}
