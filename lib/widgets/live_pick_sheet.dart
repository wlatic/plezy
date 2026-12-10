import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../i18n/strings.g.dart';
import '../models/live_pick.dart';
import '../services/live_pick_reminders.dart';
import '../utils/dialogs.dart';
import '../utils/live_tv_player_navigation.dart';
import 'app_icon.dart';
import 'dialog_action_button.dart';
import 'focusable_list_tile.dart';
import 'live_pick_card_art.dart';
import 'overlay_sheet.dart';

/// Open a pick: its channels to watch, and a reminder while it is still to
/// come. A live event with a channel matched by the guide plays straight away
/// from the card; this is the way to another channel.
Future<void> showLivePickSheet(BuildContext context, LivePick pick) async {
  final channel = await OverlaySheetController.showAdaptive<LivePickChannel>(
    context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => LivePickSheet(pick: pick),
  );
  if (channel == null || !context.mounted) return;
  playLivePick(context, pick, channel: channel);
}

/// Play [pick] on [channel], or its surest one.
void playLivePick(BuildContext context, LivePick pick, {LivePickChannel? channel}) {
  final index = channel == null ? 0 : pick.channels.indexWhere((other) => other.url == channel.url);
  navigateToDirectLive(context, channels: pick.toLiveTvChannels(), index: index < 0 ? 0 : index);
}

class LivePickSheet extends StatefulWidget {
  const LivePickSheet({super.key, required this.pick});

  final LivePick pick;

  @override
  State<LivePickSheet> createState() => _LivePickSheetState();
}

class _LivePickSheetState extends State<LivePickSheet> {
  late bool _reminder = LivePickReminders.isSet(widget.pick.id);

  void _toggleReminder() {
    setState(() => _reminder = !_reminder);
    unawaited(LivePickReminders.set(widget.pick, on: _reminder));
  }

  @override
  Widget build(BuildContext context) {
    final pick = widget.pick;
    final theme = Theme.of(context);
    final upcoming = pick.timeKnown && DateTime.now().isBefore(pick.start);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(pick.title, style: theme.textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                [?pick.subtitle, livePickTimeLabel(context, pick)].join(' · '),
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            if (upcoming)
              FocusableListTile(
                autofocus: true,
                leading: AppIcon(
                  _reminder ? Symbols.notifications_active_rounded : Symbols.notifications_rounded,
                  fill: _reminder ? 1 : 0,
                ),
                title: Text(_reminder ? t.livePicks.reminderOn : t.livePicks.remindMe),
                subtitle: Text(t.livePicks.reminderNote),
                onTap: _toggleReminder,
              ),
            if (pick.channels.isEmpty)
              FocusableListTile(
                autofocus: !upcoming,
                leading: const AppIcon(Symbols.tv_off_rounded),
                title: Text(t.livePicks.noChannel),
                subtitle: Text(t.livePicks.noChannelNote),
                onTap: () => OverlaySheetController.closeAdaptive(context),
              ),
            for (final (index, channel) in pick.channels.indexed)
              FocusableListTile(
                autofocus: !upcoming && index == 0,
                leading: const AppIcon(Symbols.play_arrow_rounded, fill: 1),
                title: Text(channel.name),
                subtitle: channel.number == null ? null : Text(t.livePicks.channelNumber(number: channel.number!)),
                onTap: () => OverlaySheetController.closeAdaptive(context, channel),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tell the user [pick] is about to start, wherever they are in the app.
Future<void> showLivePickReminder(BuildContext context, LivePick pick) async {
  final watch = await showScopedDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: AppIcon(livePickIcon(pick), fill: 1),
      title: Text(pick.title),
      content: Text(
        [
          if (DateTime.now().isBefore(pick.start)) t.livePicks.startingSoon else t.livePicks.startedNow,
          ?pick.subtitle,
        ].join(' · '),
      ),
      actions: [
        // Focused first: this can appear over a film, under a press meant for it.
        DialogActionButton(
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          label: t.livePicks.dismiss,
        ),
        DialogActionButton(
          isPrimary: true,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          label: pick.channels.isEmpty ? t.livePicks.openPick : t.livePicks.watch,
        ),
      ],
    ),
  );
  if (watch != true || !context.mounted) return;
  if (pick.channels.isEmpty) {
    await showLivePickSheet(context, pick);
  } else {
    playLivePick(context, pick);
  }
}
