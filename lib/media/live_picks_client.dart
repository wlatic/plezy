/// Where the live-picks service is and which teams and sports to follow.
class LivePicksConfig {
  const LivePicksConfig({this.url, this.interests});

  /// Null when the household has no live-picks service.
  final String? url;

  /// Null until someone edits the list: the service then uses its own.
  final List<String>? interests;
}

/// A server that stores [LivePicksConfig] with the signed-in user, so every
/// device follows the same teams.
abstract interface class LivePicksConfigClient {
  Future<LivePicksConfig> fetchLivePicksConfig();

  Future<void> saveLivePicksInterests(List<String> interests);
}
