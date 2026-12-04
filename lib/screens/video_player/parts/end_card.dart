part of '../../video_player_screen.dart';

/// What to watch next, offered while a film's (or a last episode's) end
/// credits play. Credits markers can start before the last scene ends, so
/// nothing takes over: a small What's next button appears, and only when the
/// viewer presses it does the picture shrink beside the suggestions. Nothing
/// plays until they pick something. The What's next page still follows the
/// end of the item.
class _EndCardState {
  /// The What's next button is showing.
  bool visible = false;

  /// The viewer opened the suggestions: the picture is shrunk beside them.
  bool expanded = false;

  /// Set once the viewer closed the card (Watch credits / Back): it does not
  /// come back for this item.
  bool dismissed = false;
  WhatsNextSuggestions? suggestions;
  final openFocus = FocusNode(debugLabel: 'EndCardOpen');
  final tileFocus = [for (var i = 0; i < endCardSuggestionCount; i++) FocusNode(debugLabel: 'EndCardTile$i')];
  final creditsFocus = FocusNode(debugLabel: 'EndCardCredits');
  final moreFocus = FocusNode(debugLabel: 'EndCardMore');

  void reset() {
    visible = false;
    expanded = false;
    dismissed = false;
    suggestions = null;
  }

  void dispose() {
    openFocus.dispose();
    for (final node in tileFocus) {
      node.dispose();
    }
    creditsFocus.dispose();
    moreFocus.dispose();
  }
}

extension _VideoPlayerEndCardMethods on VideoPlayerScreenState {
  /// From the controls when end credits begin. True when the card takes
  /// them over (no Skip Credits button then).
  bool _onEndCreditsStarted() {
    if (_endCard.dismissed) return false;
    if (!(SettingsService.instanceOrNull?.read(SettingsService.whatsNextCard) ?? true)) return false;
    if (_endCard.visible) return true;
    final item = _currentMetadata;
    if (widget.isLive ||
        !WhatsNextScreen.appliesTo(item) ||
        _hasNextItem ||
        _followedRoom() != null ||
        PipService().isPipActive.value) {
      return false;
    }
    _setPlayerState(() {
      _endCard.visible = true;
      _endCard.expanded = false;
      _endCard.suggestions = null;
    });
    // Loaded now so the suggestions are ready when the button is pressed.
    unawaited(_loadEndCard(item));
    // On a TV the remote must be able to press it, as with Skip credits.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _endCard.visible && !_endCard.expanded) _endCard.openFocus.requestFocus();
    });
    return true;
  }

  /// The What's next button: shrink the picture and show the suggestions.
  void _expandEndCard() {
    if (!_endCard.visible || _endCard.expanded) return;
    _setPlayerState(() => _endCard.expanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_endCard.expanded) return;
      _focusEndCardFirst();
    });
  }

  Future<void> _loadEndCard(MediaItem item) async {
    final suggestions = await WhatsNextSuggestions.load(context, item);
    if (!mounted || !_endCard.visible || _currentMetadata.id != item.id) return;
    if (suggestions.isEmpty) {
      _closeEndCard();
      return;
    }
    _setPlayerState(() => _endCard.suggestions = suggestions);
    if (_endCard.expanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_endCard.expanded) return;
        _focusEndCardFirst();
      });
    }
  }

  /// Watch credits, or Back: the suggestions close and the picture returns
  /// to full size; the item plays out as usual.
  void _closeEndCard() {
    if (!_endCard.visible) return;
    _setPlayerState(() {
      _endCard.visible = false;
      _endCard.expanded = false;
      _endCard.dismissed = true;
    });
    if (mounted) _screenFocusNode.requestFocus();
  }

  void _focusEndCardFirst() {
    final suggestions = _endCard.suggestions;
    final hasItems = suggestions != null && endCardItems(suggestions).isNotEmpty;
    (hasItems ? _endCard.tileFocus.first : _endCard.moreFocus).requestFocus();
  }

  /// The viewer chose a suggestion: a film they have plays in place of this
  /// player (Watch now); a show they have opens its page, where Play starts
  /// the right episode; one they don't have opens its page with the request
  /// button (Download). Nothing is requested until they press it there.
  Future<void> _playEndCardItem(MediaItem item) async {
    if (!mounted) return;
    _episode.completionLatch.latch();
    if (!item.isCatalogItem && item.kind == MediaKind.movie) {
      await navigateToVideoPlayer(context, metadata: item, usePushReplacement: true);
      return;
    }
    await _leaveForWhatsNext(open: item);
  }

  /// Leaves the player for the full What's next page, or for [open]'s page.
  Future<void> _leaveForWhatsNext({MediaItem? open}) async {
    final finished = _currentMetadata;
    final navigator = Navigator.of(context);
    _setPlayerState(() {
      _endCard.visible = false;
      _endCard.expanded = false;
    });
    _episode.completionLatch.latch();
    await _handleBackButton();
    if (!navigator.mounted) return;
    if (open != null) {
      await navigateToMediaItem(navigator.context, open);
    } else {
      await navigator.push(MaterialPageRoute<void>(builder: (_) => WhatsNextScreen(finished: finished)));
    }
  }
}
