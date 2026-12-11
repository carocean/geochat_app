import 'dart:collection';

import 'package:flutter/material.dart';

/// Synthetic administrative regions and their designated review broadcasters.
@immutable
class DowntownRegion {
  final String id;
  final String label;
  final String broadcasterId;
  const DowntownRegion(this.id, this.label, this.broadcasterId);
}

@immutable
class DowntownEdition {
  final String regionId;
  final String postId;
  final int revision;
  final String title;
  final String body;
  const DowntownEdition(
      this.regionId, this.postId, this.revision, this.title, this.body);
}

// Append-only in this preview: preserve review order for indexed rendering
// and exact object membership for detail lookup without a linear scan.
class _ApprovedEditions {
  final _ordered = <DowntownEdition>[];
  final _members = HashSet<DowntownEdition>.identity();
  late final view = UnmodifiableListView(_ordered);

  bool add(DowntownEdition edition) {
    if (!_members.add(edition)) return false;
    _ordered.add(edition);
    return true;
  }

  bool contains(DowntownEdition edition) => _members.contains(edition);
}

/// Process-local, read-only-to-viewers preview; identity is supplied by a fixture.
class DowntownPreview extends ChangeNotifier {
  final List<DowntownRegion> regions;
  String _observedRegionId;
  String get observedRegionId => _observedRegionId;
  Object? _pendingRegionObservation;
  final _editions = <String, Map<String, Map<int, DowntownEdition>>>{};
  final _approvedByRegion = <String, _ApprovedEditions>{};

  DowntownPreview(Iterable<DowntownRegion> regions, String initialRegionId)
      : _observedRegionId = initialRegionId,
        regions = List.unmodifiable(regions) {
    final keys = this.regions.map((region) => region.id).toSet();
    if (keys.length != this.regions.length || !keys.contains(initialRegionId)) {
      throw ArgumentError('Expected unique regions and a known initial region');
    }
    for (final id in keys) {
      _editions[id] = {};
      _approvedByRegion[id] = _ApprovedEditions();
    }
  }

  /// Reserves the single latest process-local observation before a lookup.
  Object beginRegionObservation() {
    final request = Object();
    _pendingRegionObservation = request;
    return request;
  }

  /// Applies an immediate correction, or completes the exact latest lookup.
  /// Never alters approvals or the viewer's route-local browsing selection.
  bool observeRegion(String id, {Object? request}) {
    if (request != null) {
      if (!identical(request, _pendingRegionObservation)) return false;
      // An unknown district ends this lookup too. A replay cannot relabel it.
      _pendingRegionObservation = null;
    }
    if (!_editions.containsKey(id)) return false;
    // A valid direct observation supersedes lookups even when the ID is unchanged.
    _pendingRegionObservation = null;
    if (_observedRegionId != id) {
      _observedRegionId = id;
      notifyListeners();
    }
    return true;
  }

  bool submit(DowntownEdition edition) {
    final district = _editions[edition.regionId];
    if (district == null || edition.postId.isEmpty || edition.revision < 1) {
      return false;
    }
    final revisions = district.putIfAbsent(edition.postId, () => {});
    if (revisions.containsKey(edition.revision)) return false;
    revisions[edition.revision] = edition;
    return true;
  }

  bool approve(
      String regionId, String postId, int revision, String broadcasterId) {
    if (!regions
        .any((r) => r.id == regionId && r.broadcasterId == broadcasterId)) {
      return false;
    }
    final edition = _editions[regionId]?[postId]?[revision];
    if (edition == null) return false;
    if (_approvedByRegion[regionId]!.add(edition)) notifyListeners();
    return true;
  }

  /// A live read-only ordered view; the preview only appends new approvals.
  List<DowntownEdition> feed(String regionId) =>
      _approvedByRegion[regionId]?.view ?? const [];

  DowntownEdition? published(String regionId, String postId, int revision) {
    final edition = _editions[regionId]?[postId]?[revision];
    return edition != null &&
            _approvedByRegion[regionId]?.contains(edition) == true
        ? edition
        : null;
  }
}

class DowntownFeedPage extends StatefulWidget {
  final DowntownPreview preview;
  const DowntownFeedPage({super.key, required this.preview});

  @override
  State<DowntownFeedPage> createState() => _DowntownFeedPageState();
}

class _DowntownFeedPageState extends State<DowntownFeedPage> {
  String? _manualRegionId;
  late String _displayedRegionId;
  late int _displayedCount;

  String get _selection => _manualRegionId ?? widget.preview.observedRegionId;

  void _rememberFeed() {
    _displayedRegionId = _selection;
    _displayedCount = widget.preview.feed(_displayedRegionId).length;
  }

  void _selectRegion(String? id) {
    setState(() {
      _manualRegionId = id;
      _rememberFeed();
    });
  }

  void _previewChanged() {
    final regionId = _selection;
    final count = widget.preview.feed(regionId).length;
    // Approvals only append. Matching region and count mean the same feed,
    // even if an off-region approval or a pinned observation changed.
    if (regionId == _displayedRegionId && count == _displayedCount) return;
    setState(() {
      _displayedRegionId = regionId;
      _displayedCount = count;
    });
  }

  @override
  void initState() {
    super.initState();
    _rememberFeed();
    widget.preview.addListener(_previewChanged);
  }

  @override
  void didUpdateWidget(DowntownFeedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preview == widget.preview) return;
    oldWidget.preview.removeListener(_previewChanged);
    if (!widget.preview.regions.any((region) => region.id == _manualRegionId)) {
      _manualRegionId = null;
    }
    _rememberFeed();
    widget.preview.addListener(_previewChanged);
  }

  @override
  void dispose() {
    widget.preview.removeListener(_previewChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final regionId = _displayedRegionId;
    final feed = widget.preview.feed(regionId);
    return Scaffold(
      appBar: AppBar(title: const Text('街市')),
      body: Column(
        children: [
          DropdownButton<String>(
            key: const Key('downtown-region'),
            value: regionId,
            onChanged: (id) {
              if (id != null) _selectRegion(id);
            },
            items: [
              for (final region in widget.preview.regions)
                DropdownMenuItem(value: region.id, child: Text(region.label)),
            ],
          ),
          if (_manualRegionId != null)
            TextButton(
              key: const Key('downtown-follow-region'),
              onPressed: () => _selectRegion(null),
              child: const Text('查看当前地区'),
            ),
          Expanded(
            child: feed.isEmpty
                ? const Center(child: Text('本区暂无已审动态'))
                : ListView.builder(
                    key: ValueKey(regionId),
                    itemCount: feed.length,
                    itemBuilder: (context, index) {
                      final edition = feed[index];
                      return ListTile(
                        key: ObjectKey(edition),
                        title: Text(edition.title),
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => DowntownEditionPage(
                              preview: widget.preview,
                              regionId: edition.regionId,
                              postId: edition.postId,
                              revision: edition.revision,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class DowntownEditionPage extends StatelessWidget {
  final DowntownPreview preview;
  final String regionId;
  final String postId;
  final int revision;
  const DowntownEditionPage({
    super.key,
    required this.preview,
    required this.regionId,
    required this.postId,
    required this.revision,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('街市动态')),
        body: AnimatedBuilder(
          animation: preview,
          builder: (context, _) {
            final edition = preview.published(regionId, postId, revision);
            if (edition == null) return const Center(child: Text('此地区的该版本未公开'));
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(edition.title),
                Text(edition.body),
              ],
            );
          },
        ),
      );
}
