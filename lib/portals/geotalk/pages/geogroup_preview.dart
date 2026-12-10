import 'dart:async';

import 'package:flutter/material.dart';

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
    Duration Function()? elapsedClock,
  })  : _member = isMember,
        _deliveries = List.unmodifiable(deliveries),
        _elapsed = elapsedClock ?? _elapsedClock();

  static const surveyLifetime = Duration(seconds: 30);

  final String groupId;
  final String accountId;
  final List<GroupDelivery> _deliveries;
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
    _locationBinding = null;
    _clearSurvey();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clearSurvey();
    super.dispose();
  }
}

class GeoGroupPreviewPage extends StatelessWidget {
  const GeoGroupPreviewPage({Key? key, required this.preview})
      : super(key: key);

  final GeoGroupPreview preview;

  @override
  Widget build(BuildContext context) => Scaffold(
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
              ],
            );
          },
        ),
      );
}
