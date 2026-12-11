import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Private, synthetic response. It never doubles as a public recommendation.
class AiKnowsChatExample {
  const AiKnowsChatExample(this.owner, this.question, this.answer,
      {this.providerId});

  final String owner;
  final String question;
  final String answer;
  final String? providerId;
}

/// A named synthetic route only. No model endpoint or credentials.
class AiKnowsProvider {
  const AiKnowsProvider(this.id, this.label);

  final String id;
  final String label;
}

/// Public, separately supplied synthetic recommendation.
class AiKnowsRecommendation {
  const AiKnowsRecommendation(this.id, this.revision, this.title, this.summary);

  final String id;
  final int revision;

  final String title;
  final String summary;
}

/// Host selection of one exact separately published revision.
class AiKnowsPublicSelection {
  const AiKnowsPublicSelection(this.id, this.revision, this.expiresAt);

  final String id;
  final int revision;
  final DateTime expiresAt;
}

/// Atomic feed selection and current observation from the host.
class AiKnowsPublicObservation {
  AiKnowsPublicObservation(
    this.now,
    Iterable<AiKnowsPublicSelection> selections,
  ) : selections = List.unmodifiable(selections);

  final DateTime now;
  final List<AiKnowsPublicSelection> selections;
}

/// Orders trusted, complete host snapshots for the lifetime of this feed.
class AiKnowsPublicFeed extends ChangeNotifier
    implements ValueListenable<AiKnowsPublicObservation> {
  AiKnowsPublicFeed(
    AiKnowsPublicObservation initial, {
    Duration Function()? elapsed,
  })  : _value = initial,
        _elapsed = elapsed,
        _clockNow = initial.now,
        _lastElapsed = elapsed?.call() ?? Duration.zero {
    _scheduleExpiry();
  }

  final Duration Function()? _elapsed;
  DateTime _clockNow;
  Duration _lastElapsed;
  Timer? _timer;
  bool _disposed = false;

  DateTime _advanceClock() {
    final elapsed = _elapsed?.call();
    if (elapsed != null && elapsed > _lastElapsed) {
      _clockNow = _clockNow.add(elapsed - _lastElapsed);
      _lastElapsed = elapsed;
    }
    return _clockNow;
  }

  void _scheduleExpiry() {
    _timer?.cancel();
    _timer = null;
    if (_elapsed == null || _disposed) return;
    Duration? next;
    for (final edition in _value.selections) {
      final until = edition.expiresAt.difference(_clockNow);
      if (until > Duration.zero && (next == null || until < next)) next = until;
    }
    if (next != null) _timer = Timer(next, refreshTime);
  }

  /// Advance without accepting a new publication snapshot or sequence.
  void refreshTime() {
    if (_disposed || _elapsed == null) return;
    final now = _advanceClock();
    if (now.isAfter(_value.now)) {
      _value = AiKnowsPublicObservation(now, _value.selections);
      _scheduleExpiry();
      notifyListeners();
    } else {
      _scheduleExpiry();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  int _sequence = 0;
  AiKnowsPublicObservation _value;

  @override
  AiKnowsPublicObservation get value => _value;

  /// Sequence zero identifies the initial snapshot. On a new sequence, retain
  /// the highest observed time so a host clock correction cannot undo expiry.
  bool observe(int sequence, AiKnowsPublicObservation observation) {
    if (_disposed || sequence <= _sequence) return false;
    _sequence = sequence;
    _advanceClock();
    if (observation.now.isAfter(_clockNow)) _clockNow = observation.now;
    _value = AiKnowsPublicObservation(_clockNow, observation.selections);
    _scheduleExpiry();
    notifyListeners();
    return true;
  }
}

/// Inputs to this opt-in offline surface. The host owns the current scope.
/// A null owner is a withdrawn scope, not a shared/private fallback.
class AiKnowsPreview {
  AiKnowsPreview({
    required this.owner,
    required Iterable<AiKnowsChatExample> chat,
    required Iterable<AiKnowsRecommendation> recommendations,
    required this.publicFeed,
    List<AiKnowsProvider> providers = const [],
  })  : _providerMode = providers.isNotEmpty,
        _providers = _uniqueProviders(providers),
        _chat = List.unmodifiable(chat),
        _recommendations = List.unmodifiable(recommendations);

  static List<AiKnowsProvider> _uniqueProviders(
      Iterable<AiKnowsProvider> providers) {
    final byId = <String, AiKnowsProvider>{};
    final conflicts = <String>{};
    for (final provider in providers) {
      if (provider.id.isEmpty) continue;
      if (byId.containsKey(provider.id)) conflicts.add(provider.id);
      byId[provider.id] = provider;
    }
    return List.unmodifiable(byId.values.where((provider) =>
        !conflicts.contains(provider.id) && provider.label.trim().isNotEmpty));
  }

  final bool _providerMode;
  final List<AiKnowsProvider> _providers;
  final ValueListenable<String?> owner;
  final List<AiKnowsChatExample> _chat;
  final List<AiKnowsRecommendation> _recommendations;
  final AiKnowsPublicFeed publicFeed;

  Iterable<AiKnowsRecommendation> _currentPublic(
      AiKnowsPublicObservation observation) sync* {
    final seen = <String>{};
    final ambiguous = <String>{};
    for (final selection in observation.selections) {
      if (!seen.add(selection.id)) ambiguous.add(selection.id);
    }
    for (final selection in observation.selections) {
      if (ambiguous.contains(selection.id) ||
          !observation.now.isBefore(selection.expiresAt)) {
        continue;
      }
      final matches = _recommendations.where((draft) =>
          draft.id == selection.id && draft.revision == selection.revision);
      if (matches.length == 1) yield matches.single;
    }
  }

  Iterable<AiKnowsChatExample> _currentChat(String? owner, String? providerId) {
    if (owner == null ||
        (_providerMode && !_providers.any((item) => item.id == providerId))) {
      return const [];
    }
    return _chat.where((example) =>
        example.owner == owner && example.providerId == providerId);
  }
}

class AiKnowsPreviewPage extends StatefulWidget {
  const AiKnowsPreviewPage({super.key, required this.preview});

  final AiKnowsPreview preview;

  @override
  State<AiKnowsPreviewPage> createState() => _AiKnowsPreviewPageState();
}

class _AiKnowsPreviewPageState extends State<AiKnowsPreviewPage>
    with WidgetsBindingObserver {
  AiKnowsPreview get preview => widget.preview;
  String? _providerId;
  int _scopeGeneration = 0;

  void _ownerChanged() {
    _scopeGeneration++;
    if (_providerId != null) setState(() => _providerId = null);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    preview.owner.addListener(_ownerChanged);
    _refreshAfterFrame();
  }

  @override
  void didUpdateWidget(AiKnowsPreviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preview != preview) {
      _scopeGeneration++;
      _providerId = null;
    }
    if (oldWidget.preview.owner != preview.owner) {
      oldWidget.preview.owner.removeListener(_ownerChanged);
      preview.owner.addListener(_ownerChanged);
    }
    if (oldWidget.preview.publicFeed != preview.publicFeed) {
      _refreshAfterFrame();
    }
  }

  void _refreshAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) preview.publicFeed.refreshTime();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) preview.publicFeed.refreshTime();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    preview.owner.removeListener(_ownerChanged);
    super.dispose();
  }

  Widget _providerPicker(String owner, AiKnowsPreview scope, int generation) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          children: [
            for (final provider in scope._providers)
              ChoiceChip(
                key: ValueKey('ai-knows-provider-${provider.id}'),
                label: Text(provider.label),
                selected: _providerId == provider.id,
                onSelected: (selected) {
                  if (!mounted ||
                      generation != _scopeGeneration ||
                      scope != preview ||
                      scope.owner.value != owner) return;
                  if (selected) {
                    setState(() => _providerId = provider.id);
                  } else if (_providerId == provider.id) {
                    setState(() => _providerId = null);
                  }
                },
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('AI Knows · 离线预览'),
            bottom: const TabBar(tabs: [
              Tab(text: 'Chat'),
              Tab(text: 'For you'),
            ]),
          ),
          body: TabBarView(children: [
            ValueListenableBuilder<String?>(
              valueListenable: preview.owner,
              builder: (context, owner, child) => ListView(
                key: const ValueKey('ai-knows-private'),
                children: [
                  const ListTile(title: Text('个人示例，不会发布')),
                  if (owner != null && preview._providerMode)
                    _providerPicker(owner, preview, _scopeGeneration),
                  for (final example
                      in preview._currentChat(owner, _providerId))
                    ListTile(
                      title: Text(example.question),
                      subtitle: Text(example.answer),
                    ),
                ],
              ),
            ),
            ValueListenableBuilder<AiKnowsPublicObservation>(
              valueListenable: preview.publicFeed,
              builder: (context, observation, child) => ListView(
                key: const ValueKey('ai-knows-public'),
                children: [
                  const ListTile(title: Text('公开推荐示例')),
                  for (final example in preview._currentPublic(observation))
                    ListTile(
                      title: Text(example.title),
                      subtitle: Text(example.summary),
                      onTap: () {
                        final scope = preview;
                        final feed = scope.publicFeed;
                        bool isSelected() => scope
                            ._currentPublic(feed.value)
                            .any((row) => identical(row, example));
                        if (!isSelected()) return;
                        final available = ValueNotifier(true);
                        void observe() {
                          if (available.value && !isSelected()) {
                            available.value = false;
                            feed.removeListener(observe);
                          }
                        }

                        // Establish continuity at the tap, not at the
                        // detail's first frame. A synchronous withdrawal
                        // and reselection in that gap retires this opening.
                        feed.addListener(observe);
                        final route = MaterialPageRoute<void>(
                          builder: (_) => _PublicRecommendationDetail(
                            available: available,
                            recommendation: example,
                          ),
                        );
                        route.completed.whenComplete(() {
                          feed.removeListener(observe);
                          available.dispose();
                        });
                        Navigator.of(context).push<void>(route);
                      },
                    ),
                ],
              ),
            ),
          ]),
        ),
      );
}

/// A detail is valid for one continuous observation of the selected edition.
/// Once retired, opening the same edition requires a new explicit tap.
class _PublicRecommendationDetail extends StatelessWidget {
  const _PublicRecommendationDetail({
    required this.available,
    required this.recommendation,
  });

  final ValueListenable<bool> available;
  final AiKnowsRecommendation recommendation;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('公开推荐详情')),
        body: ValueListenableBuilder<bool>(
          valueListenable: available,
          builder: (context, value, child) => value
              ? ListView(children: [
                  ListTile(
                    title: Text(recommendation.title),
                    subtitle: Text(recommendation.summary),
                  ),
                ])
              : const Center(child: Text('这条推荐已不可用')),
        ),
      );
}
