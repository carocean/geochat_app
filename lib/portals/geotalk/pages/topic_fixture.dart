import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'topic_row_projection.dart';

export 'topic_row_projection.dart' show TopicFixtureEntry, TopicFixtureSource;

enum FixtureContactDecision { allowed, denied, unavailable }

/// An opaque generation issued for one viewer and source author.
@immutable
class FixtureContactRequest {
  const FixtureContactRequest._(this.viewerId, this.authorId);

  final String viewerId;
  final String authorId;
}

/// Offline relationship decisions. Only the current pending generation for
/// this exact relationship may settle; neither messages nor tags grant access.
class FixtureContactDecisions extends ChangeNotifier {
  FixtureContactDecisions({required this.viewerId});

  final String viewerId;
  final _pending = <String, FixtureContactRequest>{};
  final _settled = <String, FixtureContactDecision>{};

  FixtureContactRequest begin(String authorId) {
    final request = FixtureContactRequest._(viewerId, authorId);
    _pending[authorId] = request;
    _settled.remove(authorId);
    notifyListeners();
    return request;
  }

  bool complete(FixtureContactRequest request, FixtureContactDecision decision,
      {required String viewerId, required String authorId}) {
    if (viewerId != this.viewerId ||
        authorId != request.authorId ||
        !identical(_pending[authorId], request)) {
      return false;
    }
    _pending.remove(authorId);
    _settled[authorId] = decision;
    notifyListeners();
    return true;
  }

  bool allows(String authorId) =>
      _settled[authorId] == FixtureContactDecision.allowed;
}

/// Opt-in offline data only. One topic ID is shared by both entry paths.
class TopicFixture {
  TopicFixture({
    required this.id,
    required this.label,
    required Iterable<TopicFixtureEntry> entries,
    required this.contactDecision,
    this.groupMembership,
  }) : _entries = List.unmodifiable(entries);

  final String id;
  final String label;
  final List<TopicFixtureEntry> _entries;
  final FixtureContactDecisions contactDecision;

  /// Explicit fixture membership for the same viewer as contactDecision.
  final ValueListenable<Set<String>>? groupMembership;
  late final Listenable updates =
      Listenable.merge([contactDecision, groupMembership]);

  bool get hasBroadcast => _entries.any((row) =>
      row.published &&
      row.kind == TopicFixtureSource.broadcast &&
      row.topicId == id);

  Iterable<TopicFixtureEntry> _visible() => _entries.where((entry) {
        if (!entry.published) return false;
        if (entry.topicId != id &&
            (entry.topicId != null ||
                entry.kind == TopicFixtureSource.broadcast ||
                entry.kind == TopicFixtureSource.groupChat)) return false;
        switch (entry.kind) {
          case TopicFixtureSource.moments:
            return entry.sourceAuthorId != null &&
                contactDecision.allows(entry.sourceAuthorId!);
          case TopicFixtureSource.groupChat:
            return entry.sourceGroupId != null &&
                (groupMembership?.value.contains(entry.sourceGroupId) ?? false);
          default:
            return true;
        }
      });

  List<TopicFixtureEntry> visibleTopicRows() =>
      distinctVisibleTopicRows(_visible());

  List<TopicFixtureEntry> visibleSourceRows(
          [TopicFixtureSource source = TopicFixtureSource.moments]) =>
      distinctVisibleTopicRows(
          _visible().where((entry) => entry.kind == source));

  void openPicker(BuildContext context) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('话题')),
        body: ListTile(
          title: Text(label),
          onTap: () => openTopic(context, id),
        ),
      ),
    ));
  }

  /// Reopening a retained ID resolves the current projection, not an old row.
  void openTopic(BuildContext context, String topicId) {
    if (topicId != id) return;
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      settings: RouteSettings(
        name: '/fixture/topic/${Uri.encodeComponent(id)}',
        arguments: id,
      ),
      builder: (context) => _FixtureRows(fixture: this, isTopic: true),
    ));
  }

  void openSources(BuildContext context,
      [TopicFixtureSource source = TopicFixtureSource.moments]) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (context) =>
          _FixtureRows(fixture: this, isTopic: false, source: source),
    ));
  }
}

class _FixtureRows extends StatelessWidget {
  const _FixtureRows(
      {required this.fixture,
      required this.isTopic,
      this.source = TopicFixtureSource.moments});

  final TopicFixture fixture;
  final bool isTopic;
  final TopicFixtureSource source;

  void _openDetail(BuildContext context, TopicFixtureEntry entry) {
    Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('条目')),
        body: ListenableBuilder(
          listenable: fixture.updates,
          builder: (context, _) {
            final current = isTopic
                ? fixture.visibleTopicRows()
                : fixture.visibleSourceRows(source);
            if (!current.any((row) => identical(row, entry))) {
              return const SizedBox.shrink();
            }
            return ListView(children: [Text(entry.title), Text(entry.outline)]);
          },
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(isTopic
              ? fixture.label
              : (source == TopicFixtureSource.broadcast ? '广播' : '说说'))),
      body: ListenableBuilder(
        listenable: fixture.updates,
        builder: (context, _) {
          final rows = isTopic
              ? fixture.visibleTopicRows()
              : fixture.visibleSourceRows(source);
          return ListView(
            children: [
              Text('可见条目：${rows.length}', key: const Key('topic-row-count')),
              for (final row in rows)
                ListTile(
                  key: ValueKey(row.identity),
                  title: Text(row.title),
                  subtitle: Text(row.outline),
                  onTap: () {
                    final current = isTopic
                        ? fixture.visibleTopicRows()
                        : fixture.visibleSourceRows(source);
                    if (current.any((entry) => identical(entry, row))) {
                      _openDetail(context, row);
                    }
                  },
                  trailing: isTopic
                      ? null
                      : TextButton(
                          onPressed: () {
                            if (fixture
                                .visibleSourceRows(source)
                                .any((current) => identical(current, row))) {
                              fixture.openTopic(context, fixture.id);
                            }
                          },
                          child: Text('#${fixture.label}'),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }
}
