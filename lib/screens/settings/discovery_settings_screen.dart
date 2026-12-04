import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../i18n/strings.g.dart';
import '../../services/settings_service.dart';
import '../../widgets/setting_tile.dart';
import '../../widgets/settings_page.dart';
import 'settings_utils.dart';

/// Settings for the Jellyfin discovery additions: the end-credits What's
/// next card, requestable Upcoming Movies and the request badge wording.
class DiscoverySettingsScreen extends StatelessWidget {
  const DiscoverySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = t.jellyfinPlus;
    String lead(int seconds) => seconds == 0 ? s.whatsNextLeadMarker : s.whatsNextLeadSeconds(n: seconds);
    return SettingsPage(
      title: Text(s.settingsTitle),
      children: [
        SettingSwitchTile(
          pref: SettingsService.whatsNextCard,
          icon: Symbols.movie_rounded,
          title: s.whatsNextCard,
          subtitle: s.whatsNextCardDescription,
        ),
        SettingSelectionTile<int>(
          pref: SettingsService.whatsNextLeadSeconds,
          icon: Symbols.timer_rounded,
          title: s.whatsNextLead,
          subtitleBuilder: lead,
          options: [
            for (final v in const [0, 60, 120, 180]) DialogOption(value: v, title: lead(v)),
          ],
        ),
        SettingSelectionTile<int>(
          pref: SettingsService.whatsNextCount,
          icon: Symbols.view_carousel_rounded,
          title: s.whatsNextCount,
          subtitleBuilder: (v) => '$v',
          options: [
            for (final v in const [4, 6, 8]) DialogOption(value: v, title: '$v'),
          ],
        ),
        SettingSwitchTile(
          pref: SettingsService.whatsNextIncludeDownloads,
          icon: Symbols.download_rounded,
          title: s.whatsNextIncludeDownloads,
          subtitle: s.whatsNextIncludeDownloadsDescription,
        ),
        SettingSwitchTile(
          pref: SettingsService.requestableUpcoming,
          icon: Symbols.event_upcoming_rounded,
          title: s.requestableUpcoming,
          subtitle: s.requestableUpcomingDescription,
        ),
        SettingSwitchTile(
          pref: SettingsService.newEpisodeBadges,
          icon: Symbols.new_releases_rounded,
          title: s.newEpisodeBadges,
          subtitle: s.newEpisodeBadgesDescription,
        ),
        SettingSwitchTile(
          pref: SettingsService.justArrivedRow,
          icon: Symbols.inventory_2_rounded,
          title: s.justArrivedRow,
          subtitle: s.justArrivedRowDescription,
        ),
        SettingSwitchTile(
          pref: SettingsService.waitingRequestBadge,
          icon: Symbols.hourglass_top_rounded,
          title: s.waitingBadge,
          subtitle: s.waitingBadgeDescription,
        ),
      ],
    );
  }
}
