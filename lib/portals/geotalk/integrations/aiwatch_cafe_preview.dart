import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// In-process test/fixture binding only. No production service registers it.
const aiWatchCafePreviewService = 'geochat.aiwatch.cafe-fixture.v1';

class AiWatchCafeScope {
  final String venue;
  final String session;

  const AiWatchCafeScope(this.venue, this.session);
}

/// Opaque authority for this explicit opening, not a serializable credential.
class AiWatchCafeRoute {
  final AiWatchCafeScope scope;
  final bool Function() _onRoute;
  int _highestSequence = 0;

  AiWatchCafeRoute._(this.scope, this._onRoute);
}

class _CafeFrame {
  final List<String> lines;
  final Duration deadline;

  const _CafeFrame(this.lines, this.deadline);
}

class AiWatchCafeHost {
  final ValueListenable<AiWatchCafeScope?> current;
  final routeObserver = RouteObserver<ModalRoute<dynamic>>();
  final Duration Function() _now;
  final Timer Function(Duration, void Function()) _timer;
  final _frame = ValueNotifier<_CafeFrame?>(null);
  AiWatchCafeRoute? _route;
  Timer? _expiry;

  AiWatchCafeHost({
    required this.current,
    Duration Function()? clock,
    Timer Function(Duration, void Function())? schedule,
  })  : _now = clock ?? _monotonicClock(),
        _timer = schedule ?? Timer.new;

  static Duration Function() _monotonicClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  Duration get moment => _now();

  AiWatchCafeRoute? get activeRoute {
    final route = _route;
    return route != null &&
            identical(current.value, route.scope) &&
            route._onRoute()
        ? route
        : null;
  }

  AiWatchCafeRoute? _open(AiWatchCafeScope scope, bool Function() onRoute) {
    if (_route != null ||
        !onRoute() ||
        !identical(current.value, scope) ||
        scope.venue.isEmpty ||
        scope.session.isEmpty) return null;
    return _route = AiWatchCafeRoute._(scope, onRoute);
  }

  void _close(AiWatchCafeRoute? route) {
    if (route == null || !identical(_route, route)) return;
    _route = null;
    _expiry?.cancel();
    _expiry = null;
    _frame.value = null;
  }

  /// Accept only the exact fixture route and a fresh read-only envelope.
  /// [expiresAt] is an absolute deadline on this host's monotonic clock,
  /// not a new lease duration measured after an asynchronous result arrives.
  bool offer(AiWatchCafeRoute route, String raw, Duration expiresAt) {
    final remaining = expiresAt - _now();
    if (!identical(activeRoute, route) ||
        remaining <= Duration.zero ||
        remaining > const Duration(seconds: 15) ||
        raw.length > 4096 ||
        utf8.encode(raw).length > 4096) return false;

    final Object? data;
    try {
      data = jsonDecode(raw);
    } on FormatException {
      return false;
    }
    const keys = [
      'producer',
      'schema',
      'venue',
      'session',
      'sequence',
      'lines'
    ];
    if (data is! Map<String, dynamic> ||
        data.length != keys.length ||
        !keys.every(data.containsKey) ||
        data['producer'] != 'aiwatch-fixture' ||
        data['schema'] != 'geo.aiwatch.cafe.read.v1' ||
        data['venue'] != route.scope.venue ||
        data['session'] != route.scope.session) return false;

    final seq = data['sequence'];
    final lines = data['lines'];
    if (seq is! int ||
        seq <= route._highestSequence ||
        seq > 2147483647 ||
        lines is! List ||
        lines.isEmpty ||
        lines.length > 5 ||
        !lines.every(_validLine)) return false;

    final delay = expiresAt - _now();
    if (delay <= Duration.zero) return false;
    final frame = _CafeFrame(List<String>.unmodifiable(lines), expiresAt);
    route._highestSequence = seq;
    _expiry?.cancel();
    void expire() {
      // Even if an old callback was already queued, it cannot clear a new frame.
      if (!identical(activeRoute, route) || !identical(_frame.value, frame)) {
        return;
      }
      final untilDeadline = frame.deadline - _now();
      if (untilDeadline > Duration.zero) {
        _expiry = _timer(untilDeadline, expire);
        return;
      }
      _expiry = null;
      _frame.value = null;
    }

    _expiry = _timer(delay, expire);
    _frame.value = frame;
    return true;
  }

  static bool _validLine(Object? candidate) =>
      candidate is String &&
      candidate.trim().isNotEmpty &&
      candidate.runes.length <= 160 &&
      !candidate.runes
          .any((c) => c < 32 || c == 127 || (c >= 0xd800 && c <= 0xdfff));
}

class AiWatchCafePreviewSlot extends StatefulWidget {
  final AiWatchCafeHost host;
  final bool Function() isActiveTab;

  const AiWatchCafePreviewSlot({
    super.key,
    required this.host,
    required this.isActiveTab,
  });

  @override
  State<AiWatchCafePreviewSlot> createState() => _AiWatchCafePreviewSlotState();
}

class _AiWatchCafePreviewSlotState extends State<AiWatchCafePreviewSlot>
    with WidgetsBindingObserver, RouteAware {
  AiWatchCafeRoute? _route;
  bool _foreground = true;
  ModalRoute<dynamic>? _modal;
  bool get _current =>
      _modal != null &&
      identical(widget.host.routeObserver.navigator, _modal!.navigator) &&
      _modal!.isCurrent &&
      widget.isActiveTab();
  bool _suppressFrame = false;

  @override
  void initState() {
    super.initState();
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _listen(widget.host);
  }

  void _listen(AiWatchCafeHost host) {
    host.current.addListener(_scopeChanged);
    host._frame.addListener(_frameChanged);
  }

  void _unlisten(AiWatchCafeHost host) {
    host.current.removeListener(_scopeChanged);
    host._frame.removeListener(_frameChanged);
  }

  void _retire(AiWatchCafeHost host) {
    _suppressFrame = true;
    host._close(_route);
    _route = null;
    _suppressFrame = false;
  }

  void _scopeChanged() {
    if (mounted) setState(() => _retire(widget.host));
  }

  void _frameChanged() {
    if (mounted && !_suppressFrame) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context);
    if (!identical(next, _modal)) {
      widget.host.routeObserver.unsubscribe(this);
      _retire(widget.host);
      _modal = next;
      _subscribe(widget.host);
    }
    if (!_current) _retire(widget.host);
  }

  void _subscribe(AiWatchCafeHost host) {
    final modal = _modal;
    if (modal != null &&
        identical(host.routeObserver.navigator, modal.navigator)) {
      host.routeObserver.subscribe(this, modal);
    }
  }

  @override
  void didPushNext() => _scopeChanged();

  @override
  void didPopNext() {
    if (mounted) setState(() {});
  }

  @override
  void didPop() => _scopeChanged();

  @override
  void didUpdateWidget(AiWatchCafePreviewSlot old) {
    super.didUpdateWidget(old);
    if (!identical(old.host, widget.host)) {
      _unlisten(old.host);
      old.host.routeObserver.unsubscribe(this);
      _retire(old.host);
      _listen(widget.host);
      _subscribe(widget.host);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _foreground = state == AppLifecycleState.resumed;
      if (!_foreground) _retire(widget.host);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.host.routeObserver.unsubscribe(this);
    _unlisten(widget.host);
    _retire(widget.host);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final scope = host.current.value;
    if (!_foreground || !_current || scope == null) {
      return const SizedBox.shrink();
    }
    final route = _route;
    if (route == null) {
      return TextButton(
        key: const Key('aiwatch-cafe-open'),
        onPressed: () {
          if (!mounted ||
              !_current ||
              !_foreground ||
              _route != null ||
              !identical(widget.host, host)) return;
          setState(() => _route = host._open(
                scope,
                () => mounted && _foreground && _current,
              ));
        },
        child: const Text('查看 AIWatch 咖啡馆文字'),
      );
    }
    final frame = identical(host.activeRoute, route) ? host._frame.value : null;
    return Card(
      key: const Key('aiwatch-cafe-read'),
      child: SizedBox(
        height: 155,
        child: ListView(
          children: [
            ListTile(
              title: const Text('AIWatch 咖啡馆 · 只读示例'),
              trailing: IconButton(
                key: const Key('aiwatch-cafe-close'),
                tooltip: '关闭文字预览',
                onPressed: () {
                  if (identical(_route, route)) {
                    setState(() => _retire(host));
                  }
                },
                icon: const Icon(Icons.close),
              ),
            ),
            if (frame != null && frame.deadline > host._now())
              for (final line in frame.lines)
                ListTile(dense: true, title: Text(line)),
          ],
        ),
      ),
    );
  }
}
