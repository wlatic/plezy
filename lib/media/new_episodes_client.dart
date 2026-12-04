/// What has arrived for one show the user watches.
class NewEpisodes {
  const NewEpisodes({required this.count, required this.newSeason});

  /// Episodes added recently that come after the last one watched.
  final int count;

  /// They start a season the user has not begun.
  final bool newSeason;
}

/// A server that can say which shows the user watches have new episodes.
abstract interface class NewEpisodesClient {
  /// Series id → what is new, for shows with at least one watched episode
  /// and episodes added within [window] after the last one watched.
  Future<Map<String, NewEpisodes>> fetchNewEpisodes({Duration window});
}
