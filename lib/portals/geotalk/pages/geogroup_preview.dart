import 'dart:async';

import 'package:flutter/material.dart';

import '../integrations/group_bill_preview.dart';

/// One host-provided report measured from the observation for this survey.
/// The preview does not acquire a position or calculate/verify distances.
class NearbyGroupReport {
  const NearbyGroupReport(this.groupId, this.description, this.distanceMeters);

  final String groupId;
  final String description;
  final double distanceMeters;
}

/// A host-provided ordinary group message and its already-resolved recipients.
/// Proximity has no role in addressing or presenting this delivery.
class GroupDelivery {
  GroupDelivery(this.groupId, this.description, Iterable<String> recipients)
      : recipients = Set.unmodifiable(recipients);

  final String groupId;
  final String description;
  final Set<String> recipients;
}

/// An opaque collection lease. Preserve this exact instance across host awaits.
class NearbyGroupSurvey {
  NearbyGroupSurvey._(this._expiresAt);

  final Duration _expiresAt;
}

/// A one-use bill snapshot refresh, separate from location surveys.
class GroupBillRefresh {
  GroupBillRefresh._();
}

Duration Function() _elapsedClock() {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsed;
}

/// An injected, in-memory BP15 view for one group and signed-in account fixture.
class GeoGroupPreview extends ChangeNotifier {
  GeoGroupPreview({
    required this.groupId,
    required this.accountId,
    required bool isMember,
    required Iterable<GroupDelivery> deliveries,
    Iterable<GroupBillExample> billExamples = const [],
    Duration Function()? elapsedClock,
  })  : _member = isMember,
        _deliveries = List.unmodifiable(deliveries),
        _billExamples = List.unmodifiable(billExamples),
        _elapsed = elapsedClock ?? _elapsedClock();

  static const surveyLifetime = Duration(seconds: 30);

  final String groupId;
  final String accountId;
  final List<GroupDelivery> _deliveries;
  List<GroupBillExample> _billExamples;
  GroupBillRefresh? _pendingBillRefresh;
  GroupBillPreview? _billProjection;
  GroupBillPreview get _bills => _billProjection ??= GroupBillPreview(
        groupId: groupId,
        viewerId: accountId,
        isMember: _member && !_disposed,
        examples: _billExamples,
      );

  List<GroupBillChoice> get billChoices =>
      _member && !_disposed ? _bills.choices : const [];

  GroupBillReview? reviewBill(GroupBillChoice choice) =>
      _member && !_disposed ? _bills.review(choice) : null;

  /// Begin before loading synthetic examples for this exact group fixture.
  /// A new request supersedes any in-flight refresh without changing the view.
  GroupBillRefresh? beginBillRefresh() {
    if (_disposed || !_member) return null;
    return _pendingBillRefresh = GroupBillRefresh._();
  }

  bool _acceptsBills(GroupBillRefresh refresh) =>
      !_disposed && _member && identical(_pendingBillRefresh, refresh);

  /// Accept only the latest refresh for this membership. A valid empty result
  /// clears the snapshot; a rejected result changes no choice or selection.
  bool completeBillRefresh(
      GroupBillRefresh refresh, Iterable<GroupBillExample> examples) {
    if (!_acceptsBills(refresh)) return false;
    final next = List<GroupBillExample>.unmodifiable(examples);
    if (!_acceptsBills(refresh)) return false;
    _pendingBillRefresh = null;
    _billExamples = next;
    _billProjection = null;
    notifyListeners();
    return true;
  }

  final Duration Function() _elapsed;
  bool _member;
  bool _disposed = false;
  Object? _locationBinding;
  NearbyGroupSurvey? _pendingSurvey;
  NearbyGroupSurvey? _displayedSurvey;
  List<NearbyGroupReport>? _nearby;
  Timer? _expiryTimer;

  bool get isMember => _member;
  List<NearbyGroupReport>? get nearby {
    final shown = _displayedSurvey;
    return _member && shown != null && _elapsed() < shown._expiresAt
        ? _nearby
        : null;
  }

  Iterable<GroupDelivery> get deliveries => !_member
      ? const <GroupDelivery>[]
      : _deliveries.where((delivery) =>
          delivery.groupId == groupId &&
          delivery.recipients.contains(accountId));

  /// The host supplies an opaque identity for each reliable location context.
  /// Rotate it on movement/context replacement and withdraw it when uncertain.
  void setLocationEvidence(Object? binding, {required bool reliable}) {
    if (_disposed) return;
    final next = reliable ? binding : null;
    if (identical(_locationBinding, next)) return;
    _locationBinding = next;
    _clearSurvey();
    notifyListeners();
  }

  /// Call immediately before acquisition. Do not mint a lease for a callback.
  NearbyGroupSurvey? beginSurvey() {
    if (_disposed || !_member || _locationBinding == null) return null;
    return _pendingSurvey = NearbyGroupSurvey._(_elapsed() + surveyLifetime);
  }

  bool _accepts(NearbyGroupSurvey survey) =>
      !_disposed &&
      _member &&
      _locationBinding != null &&
      identical(_pendingSurvey, survey) &&
      _elapsed() < survey._expiresAt;

  /// Missing/unusable survey evidence is null; a valid empty survey is [].
  bool completeSurvey(
    NearbyGroupSurvey survey,
    Iterable<NearbyGroupReport>? reports,
  ) {
    if (!_accepts(survey)) return false;
    final nearby = reports == null
        ? null
        : List<NearbyGroupReport>.unmodifiable(reports.where((report) =>
            report.groupId == groupId &&
            report.distanceMeters.isFinite &&
            report.distanceMeters >= 0 &&
            report.distanceMeters <= 5000));
    if (!_accepts(survey)) return false;
    _clearSurvey();
    _nearby = nearby;
    if (nearby != null) {
      _displayedSurvey = survey;
      _expire(survey);
    }
    notifyListeners();
    return true;
  }

  void _expire(NearbyGroupSurvey survey) {
    final remaining = survey._expiresAt - _elapsed();
    if (remaining > Duration.zero) {
      _expiryTimer = Timer(remaining, () {
        if (!_disposed && identical(_displayedSurvey, survey)) {
          _expire(survey);
        }
      });
    } else {
      _displayedSurvey = null;
      _nearby = null;
      _expiryTimer = null;
      notifyListeners();
    }
  }

  void _clearSurvey() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _pendingSurvey = null;
    _displayedSurvey = null;
    _nearby = null;
  }

  void setMember(bool value) {
    if (_disposed || _member == value) return;
    _member = value;
    _pendingBillRefresh = null;
    _billProjection = null;
    _locationBinding = null;
    _clearSurvey();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pendingBillRefresh = null;
    _billProjection = null;
    _clearSurvey();
    super.dispose();
  }
}

class GeoGroupPreviewPage extends StatefulWidget {
  const GeoGroupPreviewPage({Key? key, required this.preview})
      : super(key: key);

  final GeoGroupPreview preview;

  @override
  State<GeoGroupPreviewPage> createState() => _GeoGroupPreviewPageState();
}

class _GeoGroupPreviewPageState extends State<GeoGroupPreviewPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A suspended Dart timer may run after the first foreground frame.
    // Read the existing survey deadline again without starting a survey.
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    return Scaffold(
      appBar: AppBar(title: const Text('地理群聊预览')),
      body: AnimatedBuilder(
        animation: preview,
        builder: (context, _) {
          if (!preview.isMember) {
            return const Center(child: Text('当前不是群成员'));
          }
          final nearby = preview.nearby;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('离线预览，不会发送消息'),
              const Text('附近动态（只读）'),
              if (nearby == null)
                const ListTile(title: Text('目前无法感应附近动态'))
              else if (nearby.isEmpty)
                const ListTile(title: Text('范围内没有动态'))
              else
                for (final report in nearby)
                  ListTile(title: Text(report.description)),
              const Divider(),
              const Text('群内消息'),
              for (final delivery in preview.deliveries)
                ListTile(title: Text(delivery.description)),
              if (preview.billChoices.isNotEmpty) ...[
                const Divider(),
                _GroupBillChoices(
                  key: const Key('group-bill-choices'),
                  preview: preview,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _GroupBillChoices extends StatefulWidget {
  const _GroupBillChoices({super.key, required this.preview});

  final GeoGroupPreview preview;

  @override
  State<_GroupBillChoices> createState() => _GroupBillChoicesState();
}

class _GroupBillChoicesState extends State<_GroupBillChoices> {
  GroupBillChoice? _choice;

  @override
  void didUpdateWidget(covariant _GroupBillChoices oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.preview, widget.preview)) _choice = null;
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final choice = _choice;
    final review = choice == null ? null : preview.reviewBill(choice);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('群账单（离线示例）'),
        for (final next in preview.billChoices)
          ListTile(
            key: ObjectKey(next),
            title: Text(next.label),
            selected: next == choice && review != null,
            onTap: () {
              // A retained tap belongs to the route that built this row.
              if (!mounted || !identical(widget.preview, preview)) return;
              if (preview.reviewBill(next) == null) return;
              setState(() => _choice = next);
            },
          ),
        if (review != null)
          Text(
            '我的分摊：${review.viewerUnits} 个示例单位',
            key: const Key('group-bill-review'),
          ),
      ],
    );
  }
}
