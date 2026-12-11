import 'package:flutter/material.dart';

/// Offline BP22 acceptance types. They do not grant production authority.
enum NewsChannelKind { newsroom, downtown, shop }

@immutable
class NewsChannel {
  const NewsChannel(this.id, this.publisher, this.kind);

  final String id;
  final String publisher;
  final NewsChannelKind kind;
}

@immutable
class NewsEditionKey {
  const NewsEditionKey(this.storyId, this.channelId, this.revision);

  final String storyId;
  final String channelId;
  final int revision;

  @override
  bool operator ==(Object other) =>
      other is NewsEditionKey &&
      other.storyId == storyId &&
      other.channelId == channelId &&
      other.revision == revision;

  @override
  int get hashCode => Object.hash(storyId, channelId, revision);
}

@immutable
class NewsDraftRevision {
  const NewsDraftRevision(
      {required this.key,
      required this.title,
      required this.body,
      required this.author});

  final NewsEditionKey key;
  final String title;
  final String body;
  final String author;
}

@immutable
class PublishedNewsEdition {
  const PublishedNewsEdition._(this.content, this.publisher);

  final NewsDraftRevision content;
  final String publisher;
}

/// One in-memory preview. Channel identities come only from its host fixture.
/// Review and withdrawal policies are independent host fixture callbacks.
typedef NewsEditionWithdrawal = bool Function(
    String actor, NewsEditionKey edition);

/// Explicitly configured offline newsroom preview.
class OfficialNewsPreview extends ChangeNotifier {
  OfficialNewsPreview(Iterable<NewsChannel> channels, this._mayReview,
      {NewsEditionWithdrawal? mayWithdraw})
      : _mayWithdraw = mayWithdraw,
        _channels = _index(channels);

  final Map<String, NewsChannel> _channels;
  final bool Function(String reviewer, String channelId) _mayReview;
  final NewsEditionWithdrawal? _mayWithdraw;
  final _withdrawn = <NewsEditionKey>{};
  final _submitted = <NewsEditionKey, NewsDraftRevision>{};
  final _published = <NewsEditionKey, PublishedNewsEdition>{};

  static Map<String, NewsChannel> _index(Iterable<NewsChannel> channels) {
    final byId = <String, NewsChannel>{};
    for (final channel in channels) {
      if (channel.id.trim().isEmpty || byId.containsKey(channel.id)) {
        throw ArgumentError('Channel IDs must be nonempty and unique.');
      }
      byId[channel.id] = channel;
    }
    return Map.unmodifiable(byId);
  }

  NewsChannel? _newsroom(String id) {
    final channel = _channels[id];
    return channel?.kind == NewsChannelKind.newsroom ? channel : null;
  }

  bool submit(NewsDraftRevision revision) {
    final key = revision.key;
    if (key.storyId.trim().isEmpty ||
        key.revision < 1 ||
        _newsroom(key.channelId) == null ||
        _submitted.containsKey(key)) {
      return false;
    }
    _submitted[key] = revision;
    return true;
  }

  bool approve(NewsEditionKey key, String reviewer) {
    final target = _newsroom(key.channelId);
    final revision = _submitted[key];
    if (target == null ||
        revision == null ||
        !_mayReview(reviewer, target.id) ||
        _withdrawn.contains(key)) {
      return false;
    }
    if (!_published.containsKey(key)) {
      _published[key] = PublishedNewsEdition._(revision, target.publisher);
      notifyListeners();
    }
    return true;
  }

  /// Retires only the exact currently published edition, never a draft or
  /// sibling edition. Delayed approvals cannot reopen a retired edition.
  bool withdraw(NewsEditionKey key, String actor) {
    if (!_published.containsKey(key) ||
        _mayWithdraw?.call(actor, key) != true) {
      return false;
    }
    // Host callbacks are synchronous, but may reenter this fixture. Require
    // the exact edition to still be published when the callback returns.
    if (_published.remove(key) == null) return false;
    _withdrawn.add(key);
    notifyListeners();
    return true;
  }

  List<PublishedNewsEdition> get feed => List.unmodifiable(_published.values);

  PublishedNewsEdition? edition(NewsEditionKey key) => _published[key];
}

class OfficialNewsFeedPage extends StatelessWidget {
  const OfficialNewsFeedPage({super.key, required this.preview});

  final OfficialNewsPreview preview;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('官方新闻')),
        body: AnimatedBuilder(
          animation: preview,
          builder: (context, _) {
            final entries = preview.feed;
            if (entries.isEmpty) {
              return const Center(child: Text('暂无已发布新闻'));
            }
            return ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final item = entries[index];
                return ListTile(
                  key: ValueKey(item.content.key),
                  title: Text(item.content.title),
                  subtitle: Text('发布机构：${item.publisher}'),
                  onTap: () {
                    final key = item.content.key;
                    // A callback captured before repaint must not open a
                    // retired edition or stack another copy of the detail.
                    if (!context.mounted ||
                        ModalRoute.of(context)?.isCurrent != true ||
                        !identical(preview.edition(key), item)) {
                      return;
                    }
                    Navigator.of(context).push<void>(MaterialPageRoute(
                      builder: (_) => OfficialNewsEditionPage(
                        preview: preview,
                        editionKey: key,
                      ),
                    ));
                  },
                );
              },
            );
          },
        ),
      );
}

/// Both feed navigation and an exact direct lookup use the same visibility
/// rule. A pending revision has no public destination and no visible metadata.
class OfficialNewsEditionPage extends StatelessWidget {
  const OfficialNewsEditionPage(
      {super.key, required this.preview, required this.editionKey});

  final OfficialNewsPreview preview;
  final NewsEditionKey editionKey;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('官方新闻')),
        body: AnimatedBuilder(
          animation: preview,
          builder: (context, _) {
            final item = preview.edition(editionKey);
            if (item == null) {
              return const Center(child: Text('此版本未公开'));
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(item.content.title),
                Text('作者：${item.content.author}'),
                Text('发布机构：${item.publisher}'),
                Text(item.content.body),
              ],
            );
          },
        ),
      );
}
