import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import 'livetv_channel.dart';

/// A channel that should be showing a [LivePick].
class LivePickChannel {
  const LivePickChannel({required this.name, required this.url, this.number});

  final String name;
  final String url;
  final String? number;

  static LivePickChannel? fromJson(Object? json) {
    if (json is! Map) return null;
    final url = json['url'];
    final name = json['name'];
    if (url is! String || name is! String) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) return null;
    return LivePickChannel(name: name, url: url, number: json['number']?.toString());
  }

  Map<String, Object?> toJson() => {'name': name, 'url': url, 'number': number};
}

/// A live event the household follows (a match, a fight night), from the
/// live-picks service, with the IPTV channels it was matched to.
class LivePick {
  const LivePick({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.subtitle,
    this.sport,
    this.logos = const [],
    this.timeKnown = true,
    this.channels = const [],
    this.serverId,
  });

  /// Key under which a [MediaItem] stand-in carries its pick.
  static const rawKey = 'livePick';

  final String id;
  final String title;
  final String? subtitle;
  final String? sport;
  final DateTime start;
  final DateTime end;

  /// Both sides' badges; empty for fights and guide-only events.
  final List<String> logos;

  /// False while only the day is fixed.
  final bool timeKnown;

  /// Surest match first; empty when no channel was found yet.
  final List<LivePickChannel> channels;

  /// The media server whose home row shows this. Playback uses it only to
  /// satisfy the player's client lookups; the stream is the channel's own URL.
  final String? serverId;

  bool isLive([DateTime? now]) {
    final at = now ?? DateTime.now();
    return timeKnown && !at.isBefore(start) && at.isBefore(end);
  }

  bool isOver([DateTime? now]) => !(now ?? DateTime.now()).isBefore(end);

  static LivePick? fromJson(Object? json, {String? serverId}) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final start = DateTime.tryParse(json['start']?.toString() ?? '');
    final end = DateTime.tryParse(json['end']?.toString() ?? '');
    if (id is! String || title is! String || start == null || end == null) return null;
    final logos = json['logos'];
    final channels = json['channels'];
    return LivePick(
      id: id,
      title: title,
      subtitle: json['subtitle'] as String?,
      sport: json['sport'] as String?,
      start: start.toLocal(),
      end: end.toLocal(),
      logos: logos is List ? logos.whereType<String>().toList() : const [],
      timeKnown: json['timeKnown'] != false,
      channels: channels is List ? channels.map(LivePickChannel.fromJson).nonNulls.toList() : const [],
      serverId: serverId ?? json['serverId'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'sport': sport,
    'start': start.toUtc().toIso8601String(),
    'end': end.toUtc().toIso8601String(),
    'logos': logos,
    'timeKnown': timeKnown,
    'channels': [for (final channel in channels) channel.toJson()],
    'serverId': serverId,
  };

  /// A rendering-only stand-in for the home row. It carries no server id, as
  /// for catalog titles: nothing on the server matches it.
  MediaItem toMediaItem({String? summary}) => MediaItem(
    id: 'live-pick-$id',
    backend: MediaBackend.jellyfin,
    kind: MediaKind.clip,
    title: title,
    summary: summary,
    raw: {rawKey: toJson()},
  );

  /// [channels] as player channels, so channel up/down moves between them.
  List<LiveTvChannel> toLiveTvChannels() => [
    for (final channel in channels)
      LiveTvChannel(
        key: channel.url,
        title: channel.name,
        number: channel.number,
        serverId: serverId,
        liveDvrKey: directDvrKey,
      ),
  ];

  /// Marks a [LiveTvChannel] whose key is the stream URL itself.
  static const directDvrKey = 'direct-url';
}

extension LivePickMediaItemX on MediaItem {
  bool get isLivePick => raw?[LivePick.rawKey] != null;

  LivePick? get livePick => LivePick.fromJson(raw?[LivePick.rawKey]);
}

extension DirectLiveTvChannelX on LiveTvChannel {
  bool get isDirectStream => liveDvrKey == LivePick.directDvrKey;
}
