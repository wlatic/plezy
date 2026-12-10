import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../i18n/strings.g.dart';
import '../models/live_pick.dart';
import '../utils/formatters.dart';
import 'app_icon.dart';

/// "Live", "Today 1:25 PM", or the day alone while the time is not fixed.
String livePickTimeLabel(BuildContext context, LivePick pick) {
  if (pick.isLive()) return t.livePicks.live;
  final day = formatRelativeDayLabel(pick.start);
  if (!pick.timeKnown) return day;
  return '$day ${formatClockTime(pick.start, is24Hour: MediaQuery.alwaysUse24HourFormatOf(context))}';
}

IconData livePickIcon(LivePick pick) => switch (pick.sport) {
  'football' => Symbols.sports_football_rounded,
  'baseball' => Symbols.sports_baseball_rounded,
  'basketball' => Symbols.sports_basketball_rounded,
  'hockey' => Symbols.sports_hockey_rounded,
  'soccer' => Symbols.sports_soccer_rounded,
  'mma' => Symbols.sports_mma_rounded,
  'boxing' => Symbols.sports_mma_rounded,
  _ => Symbols.live_tv_rounded,
};

/// A live pick's artwork: both badges, or the sport, over a plain ground.
class LivePickCardArt extends StatelessWidget {
  const LivePickCardArt({super.key, required this.pick});

  final LivePick pick;

  static const _ground = [Color(0xFF1D3346), Color(0xFF0E1822)];

  @override
  Widget build(BuildContext context) {
    final live = pick.isLive();
    return LayoutBuilder(
      builder: (context, constraints) {
        final unit = constraints.maxHeight.isFinite ? constraints.maxHeight : 120.0;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _ground),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(unit * 0.12, unit * 0.12, unit * 0.12, unit * 0.28),
                child: pick.logos.length == 2
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [for (final logo in pick.logos) Flexible(child: _badge(logo, unit))],
                      )
                    : Center(child: _icon(unit)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  key: const Key('live-pick-time'),
                  color: live ? const Color(0xFFE50914) : Colors.black54,
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                  child: Text(
                    livePickTimeLabel(context, pick),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, height: 1.1),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _icon(double unit) => AppIcon(livePickIcon(pick), fill: 1, size: unit * 0.42, color: Colors.white70);

  Widget _badge(String url, double unit) => Image.network(
    url,
    height: unit * 0.5,
    fit: BoxFit.contain,
    cacheHeight: 256,
    errorBuilder: (_, _, _) => _icon(unit),
  );
}
