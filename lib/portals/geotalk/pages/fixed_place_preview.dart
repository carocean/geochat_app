import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum FixedPlaceRole { broadcast, aReality }

enum FixedPlaceNearby { inside, outside, unknown }

@immutable
class FixtureCoordinate {
  const FixtureCoordinate(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  bool get _valid =>
      latitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.isFinite &&
      longitude.abs() <= 180;

  double? distanceTo(FixtureCoordinate other) {
    if (!_valid || !other._valid) return null;
    const radians = math.pi / 180;
    final dLat = (other.latitude - latitude) * radians;
    final dLon = (other.longitude - longitude) * radians;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(latitude * radians) *
            math.cos(other.latitude * radians) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * 6371008.8 * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }
}

@immutable
class FixedPlaceChannel {
  const FixedPlaceChannel({
    required this.role,
    required this.anchor,
    required this.radiusMeters,
    required this.outwardMessage,
  });

  final FixedPlaceRole role;
  final FixtureCoordinate anchor;
  final double radiusMeters;
  final String outwardMessage;

  FixedPlaceNearby nearby(FixtureCoordinate? point) {
    if (point == null || !radiusMeters.isFinite || radiusMeters <= 0) {
      return FixedPlaceNearby.unknown;
    }
    final distance = anchor.distanceTo(point);
    if (distance == null) return FixedPlaceNearby.unknown;
    return distance <= radiusMeters
        ? FixedPlaceNearby.inside
        : FixedPlaceNearby.outside;
  }

  String? outwardFor(FixtureCoordinate? observer) =>
      nearby(observer) == FixedPlaceNearby.inside ? outwardMessage : null;

  /// A Broadcast never accepts surrounding dynamics, even inside its area.
  bool canSense(FixtureCoordinate? dynamicLocation) =>
      role == FixedPlaceRole.aReality &&
      nearby(dynamicLocation) == FixedPlaceNearby.inside;
}

@immutable
class FixedPlaceDynamic {
  const FixedPlaceDynamic(this.label, this.coordinate);

  final String label;
  final FixtureCoordinate coordinate;
}

/// Coordinates and messages are synthetic and explicitly injected.
class FixedPlacePreview {
  FixedPlacePreview({
    required this.broadcast,
    required this.aReality,
    required this.observer,
    required Iterable<FixedPlaceDynamic> dynamics,
    this.sensingAccess,
  }) : dynamics = List.unmodifiable(dynamics) {
    if (broadcast.role != FixedPlaceRole.broadcast ||
        aReality.role != FixedPlaceRole.aReality) {
      throw ArgumentError('Fixed-place channels must retain distinct roles.');
    }
  }

  final FixedPlaceChannel broadcast;
  final FixedPlaceChannel aReality;
  final ValueListenable<FixtureCoordinate?> observer;
  final List<FixedPlaceDynamic> dynamics;
  final ValueListenable<bool>? sensingAccess;

  bool shows(FixedPlaceDynamic event) =>
      sensingAccess?.value == true &&
      aReality.nearby(observer.value) == FixedPlaceNearby.inside &&
      aReality.canSense(event.coordinate);
}

class FixedPlacePreviewPage extends StatelessWidget {
  const FixedPlacePreviewPage({super.key, required this.preview});

  final FixedPlacePreview preview;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('固定地点预览')),
        body: _live((context, observer) => ListView(
              children: [
                const ListTile(title: Text('离线只读演示')),
                _channel(context, preview.broadcast, observer),
                _channel(context, preview.aReality, observer),
              ],
            )),
      );

  Widget _live(Widget Function(BuildContext, FixtureCoordinate?) build) =>
      ValueListenableBuilder<FixtureCoordinate?>(
        valueListenable: preview.observer,
        builder: (context, observer, _) {
          final sensing = preview.sensingAccess;
          return sensing == null
              ? build(context, observer)
              : ValueListenableBuilder<bool>(
                  valueListenable: sensing,
                  builder: (context, _, __) => build(context, observer),
                );
        },
      );

  Widget _channel(BuildContext context, FixedPlaceChannel channel,
      FixtureCoordinate? observer) {
    final outward = channel.outwardFor(observer);
    final isAReality = channel.role == FixedPlaceRole.aReality;
    final status = channel.nearby(observer);
    return Card(
      key: ValueKey(channel.role),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text(isAReality ? 'AReality · 固定地点' : '广播 · 固定账号'),
            subtitle: Text(status == FixedPlaceNearby.inside
                ? '位于范围内'
                : status == FixedPlaceNearby.outside
                    ? '位于范围外'
                    : '位置不可用'),
          ),
          if (outward != null)
            ListTile(title: Text(outward), subtitle: const Text('向周边推送')),
          if (!isAReality) const ListTile(title: Text('不感知周边动态')),
          if (isAReality &&
              status == FixedPlaceNearby.inside &&
              preview.sensingAccess?.value == true) ...[
            const ListTile(title: Text('感知周边动态')),
            for (final event in preview.dynamics)
              if (preview.shows(event))
                ListTile(
                  title: Text(event.label),
                  onTap: () => _openDynamic(context, event),
                ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDynamic(
      BuildContext context, FixedPlaceDynamic event) async {
    if (!preview.shows(event)) return;
    final active = ValueNotifier(true);

    // Observe each transition, not just the final value painted in a frame.
    // This detail cannot resume once its selection has lost scope.
    void recheck() {
      if (active.value && !preview.shows(event)) active.value = false;
    }

    final sensing = preview.sensingAccess;
    preview.observer.addListener(recheck);
    sensing?.addListener(recheck);
    try {
      final route = MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('AReality 动态详情')),
          body: ValueListenableBuilder<bool>(
            valueListenable: active,
            builder: (_, visible, __) => ListTile(
              title: Text(visible ? event.label : '动态当前不可用'),
            ),
          ),
        ),
      );
      Navigator.of(context).push(route);
      // Keep observing until the outgoing route stops painting.
      await route.completed;
    } finally {
      preview.observer.removeListener(recheck);
      sensing?.removeListener(recheck);
      active.dispose();
    }
  }
}
