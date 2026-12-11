import 'dart:convert';

enum TopicFixtureSource { topic, moments, broadcast, groupChat }

/// One synthetic publication or source reference.
class TopicFixtureEntry {
  const TopicFixtureEntry({
    required this.id,
    required this.title,
    required this.outline,
    this.sourceAuthorId,
    this.sourceGroupId,
    this.source = TopicFixtureSource.topic,
    this.topicId,
    this.published = true,
  });

  final String id;
  final String title;
  final String outline;
  final String? sourceAuthorId;
  final String? sourceGroupId;
  final TopicFixtureSource source;
  final String? topicId;
  TopicFixtureSource get kind =>
      sourceAuthorId != null && source == TopicFixtureSource.topic
          ? TopicFixtureSource.moments
          : source;
  bool get isContactReference => kind == TopicFixtureSource.moments;
  String get identity {
    switch (kind) {
      case TopicFixtureSource.topic:
      case TopicFixtureSource.moments:
        return 'topic-row:$id';
      case TopicFixtureSource.broadcast:
        return 'broadcast-row:$id';
      case TopicFixtureSource.groupChat:
        return 'group-row:${jsonEncode([sourceGroupId, id])}';
    }
  }

  final bool published;
}

/// Collapse identical references but omit ambiguous IDs in this projection.
/// The caller must apply source visibility before this function.
List<TopicFixtureEntry> distinctVisibleTopicRows(
    Iterable<TopicFixtureEntry> entries) {
  final firstById = <String, TopicFixtureEntry>{};
  final ambiguous = <String>{};
  for (final entry in entries) {
    final first = firstById.putIfAbsent(entry.identity, () => entry);
    if (!identical(first, entry)) ambiguous.add(entry.identity);
  }
  return firstById.values
      .where((entry) => !ambiguous.contains(entry.identity))
      .toList(growable: false);
}
