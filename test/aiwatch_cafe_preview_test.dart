import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/integrations/aiwatch_cafe_preview.dart';
import 'package:geochat_app/portals/geotalk/integrations/summon_preview.dart';
import 'package:geochat_app/portals/geotalk/parts/bottom_navigation_bar.dart';

class _Scene {
  String get name => 'geotalk';
  String get theme => '/grey';
}

class _Site with IServiceProvider {
  final Map<String, LogicPage> pages = {};
  final Object? aiwatch;
  _Site(this.aiwatch);

  @override
  dynamic getService(String name) {
    if (name == '@.scene.current') return _Scene();
    if (name == aiWatchCafePreviewService) return aiwatch;
    return pages[name];
  }
}

Future<void> _mount(WidgetTester t, {Object? host, bool observe = true}) async {
  final site = _Site(host);
  final portal = GeotalkPortal().buildPortal(site);
  for (final page in portal.buildPages!(site)) {
    site.pages['@.page:${page.url}'] = page;
  }
  for (final path in ['/messages', '/contacts', '/discoveries', '/mines']) {
    // The real workbench and navigation are mounted. Replace unrelated
    // demo parts so the offline fixture cannot load demo network resources.
    site.pages['@.page:$path'] = LogicPage(
      title: path,
      url: path,
      buildPage: (_) => const SizedBox.shrink(),
    );
  }
  await t.pumpWidget(MaterialApp(
      navigatorObservers: [
        if (host is AiWatchCafeHost && observe) host.routeObserver
      ],
      home: Builder(builder: (context) {
        final page = site.pages['@.page:/workbench']!;
        return page.buildPage!(PageContext(
          page: page,
          site: site,
          context: context,
          sourceScene: 'geotalk',
          sourceTheme: '/grey',
        ));
      })));
  await t.pumpAndSettle();
}

Future<void> _tab(WidgetTester t, String label) async {
  await t.tap(find.descendant(
    of: find.byType(GeoBottomNavigationBar),
    matching: find.text(label),
  ));
  await t.pumpAndSettle();
}

const _a = AiWatchCafeScope('fixture-a', 'session-a');
const _b = AiWatchCafeScope('fixture-b', 'session-b');
const _open = Key('aiwatch-cafe-open');
const _panel = Key('aiwatch-cafe-read');
const _close = Key('aiwatch-cafe-close');

Map<String, Object> _offer(AiWatchCafeScope scope, int sequence, String text) =>
    {
      'producer': 'aiwatch-fixture',
      'schema': 'geo.aiwatch.cafe.read.v1',
      'venue': scope.venue,
      'session': scope.session,
      'sequence': sequence,
      'lines': [text],
    };

class _QueuedTimer implements Timer {
  final void Function() callback;
  bool _active = true;
  _QueuedTimer(this.callback);
  @override
  void cancel() => _active = false;
  @override
  bool get isActive => _active;
  @override
  int get tick => 0;
}

void main() {
  testWidgets('actual default workbench installs neither cafe nor composer',
      (t) async {
    await _mount(t);
    expect(find.byKey(_open), findsNothing);
    expect(find.byKey(_panel), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    final missingObserver = ValueNotifier<AiWatchCafeScope?>(_a);
    await _mount(t,
        host: AiWatchCafeHost(current: missingObserver), observe: false);
    expect(find.byKey(_open), findsNothing);
    expect(find.byKey(_panel), findsNothing);
    final leases = ValueNotifier<SummonLease?>(null);
    await _mount(t,
        host: SummonPreviewHost(current: leases, read: (_) async => ''));
    expect(find.byKey(_open), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    leases.dispose();
    missingObserver.dispose();
  });

  testWidgets('workbench accepts fresh read-only exact-frame fixture only',
      (t) async {
    final scope = ValueNotifier<AiWatchCafeScope?>(_a);
    var now = Duration.zero;
    final timers = <_QueuedTimer>[];
    final host = AiWatchCafeHost(
      current: scope,
      clock: () => now,
      schedule: (_, callback) {
        final timer = _QueuedTimer(callback);
        timers.add(timer);
        return timer;
      },
    );
    await _mount(t, host: host);
    expect(host.activeRoute, isNull);
    expect(find.byKey(_panel), findsNothing);
    await t.tap(find.byKey(_open));
    await t.pump();
    final route = host.activeRoute!;
    bool receive(Map<String, Object> raw, Duration deadline) =>
        host.offer(route, jsonEncode(raw), deadline);
    const soon = Duration(seconds: 5);
    final old = _offer(_a, 1, '样例第一条');
    expect(receive({...old, 'producer': 'summon'}, soon), false);
    expect(
        receive({...old, 'schema': 'geochat.summon-preview.v1'}, soon), false);
    expect(receive({...old, 'venue': _b.venue}, soon), false);
    expect(receive({...old, 'session': _b.session}, soon), false);
    expect(receive({...old, 'compose': true}, soon), false);
    expect(receive(old, now), false);
    expect(receive(old, const Duration(seconds: 16)), false);
    expect(receive(old, soon), true);
    await t.pump();
    expect(find.text('样例第一条'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(find.byIcon(Icons.send), findsNothing);
    expect(find.byIcon(Icons.mic), findsNothing);
    expect(receive(old, soon), false);
    expect(receive(_offer(_a, 2, '样例第二条'), const Duration(seconds: 10)), true);
    now = soon;
    // Emulate the old callback already queued during replacement. It is
    // deliberately invoked despite Timer.cancel().
    expect(timers.first.isActive, false);
    timers.first.callback();
    await t.pump();
    expect(find.text('样例第一条'), findsNothing);
    expect(find.text('样例第二条'), findsOneWidget);
    now = const Duration(seconds: 10);
    timers.last.callback();
    await t.pump();
    expect(find.text('样例第二条'), findsNothing);
    expect(receive(_offer(_a, 2, '过期重放'), now + soon), false);
    await t.pumpWidget(const SizedBox.shrink());
    scope.dispose();
  });

  testWidgets(
      'watch preview follows absolute expiry and never resumes old text',
      (t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final scope = ValueNotifier<AiWatchCafeScope?>(_a);
    var now = Duration.zero;
    final timers = <_QueuedTimer>[];
    final waits = <Duration>[];
    final host = AiWatchCafeHost(
      current: scope,
      clock: () => now,
      schedule: (wait, callback) {
        waits.add(wait);
        final timer = _QueuedTimer(callback);
        timers.add(timer);
        return timer;
      },
    );
    await _mount(t, host: host);
    await t.tap(find.byKey(_open));
    await t.pump();
    final first = host.activeRoute!;
    final snapshot = jsonEncode(_offer(_a, 1, '有效窗内文字'));
    const deadline = Duration(seconds: 5);
    expect(host.offer(first, snapshot, deadline), true);
    await t.pump();
    expect(find.text('有效窗内文字'), findsOneWidget);

    now = const Duration(seconds: 2);
    timers.single.callback();
    await t.pump();
    expect(find.text('有效窗内文字'), findsOneWidget);
    expect(waits, [deadline, const Duration(seconds: 3)]);
    now = deadline;
    timers.last.callback();
    await t.pump();
    expect(find.text('有效窗内文字'), findsNothing);

    expect(
        host.offer(first, jsonEncode(_offer(_a, 2, '挂起前文字')), now + deadline),
        true);
    await t.pump();
    expect(find.text('挂起前文字'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(host.activeRoute, isNull);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('挂起前文字'), findsNothing);
    expect(host.offer(first, snapshot, now + deadline), false);
    await t.tap(find.byKey(_open));
    await t.pump();
    final second = host.activeRoute!;
    expect(identical(first, second), false);
    expect(
        host.offer(second, jsonEncode(_offer(_a, 1, '重新开启文字')), now + deadline),
        true);
    await t.pump();
    expect(find.text('重新开启文字'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    scope.dispose();
  });

  testWidgets('pinned AIWatch replay feeds only active read-only GeoTalk',
      (t) async {
    final batch = jsonDecode(
      File('test/fixtures/aiwatch_cafe_bp7_replay.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(batch['source_commit'], 'ef77e3ebff83970296f8b7892bbbf80449c13d8d');
    final captures = batch['captures'] as Map<String, dynamic>;
    for (final denied in [
      'avatar',
      'empty_read',
      'composer',
      'local_send',
      'reopened_with_sent_history',
      'left',
    ]) {
      expect(captures.containsKey(denied), isTrue);
      expect(captures[denied], isNull, reason: denied);
    }
    final first = captures['first_read'] as Map<String, dynamic>;
    final second = captures['second_read'] as Map<String, dynamic>;
    final scope = ValueNotifier<AiWatchCafeScope?>(
      const AiWatchCafeScope(
          'fixture-aiwatch-cafe', 'fixture-session-aiwatch-bp7'),
    );
    final host = AiWatchCafeHost(current: scope, clock: () => Duration.zero);
    final deadline = host.moment + const Duration(seconds: 8);
    await _mount(t, host: host);
    expect(host.activeRoute, isNull);
    expect(find.text('桂花拿铁好了。'), findsNothing);
    await t.tap(find.byKey(_open));
    await t.pump();
    final route = host.activeRoute!;
    expect(host.offer(route, jsonEncode(first), deadline), isTrue);
    await t.pump();
    expect(find.text('桂花拿铁好了。'), findsOneWidget);
    expect(find.text('窗边有空位。'), findsNothing);
    expect(host.offer(route, jsonEncode(second), deadline), isTrue);
    await t.pump();
    expect(find.text('桂花拿铁好了。'), findsOneWidget);
    expect(find.text('窗边有空位。'), findsOneWidget);
    expect(find.textContaining('fixture-author'), findsNothing);
    expect(find.textContaining('fixture-event'), findsNothing);
    expect(find.text('本地模拟发出'), findsNothing);
    expect(find.text('不要显示'), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    expect(find.byIcon(Icons.send), findsNothing);
    expect(find.byIcon(Icons.mic), findsNothing);
    await t.tap(find.byKey(_close));
    await t.pump();
    expect(host.offer(route, jsonEncode(second), deadline), isFalse);
    expect(find.text('窗边有空位。'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    scope.dispose();
  });

  testWidgets('switch, cover and close retire route even in the same venue',
      (t) async {
    final scope = ValueNotifier<AiWatchCafeScope?>(_a);
    final host = AiWatchCafeHost(current: scope);
    await _mount(t, host: host);
    Future<AiWatchCafeRoute> open() async {
      await t.tap(find.byKey(_open));
      await t.pump();
      return host.activeRoute!;
    }

    bool send(AiWatchCafeRoute route, int seq, String label) => host.offer(
          route,
          jsonEncode(_offer(route.scope, seq, label)),
          host.moment + const Duration(seconds: 2),
        );

    final first = await open();
    expect(send(first, 1, '旧场所'), true);
    await t.pump();
    scope.value = _b;
    expect(send(first, 2, '迟到'), false);
    await t.pump();
    expect(find.text('旧场所'), findsNothing);
    final second = await open();
    expect(send(second, 1, '新场所'), true);
    await t.pump();
    final nav = Navigator.of(t.element(find.byKey(_panel)));
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await t.pumpAndSettle();
    expect(host.activeRoute, isNull);
    expect(send(second, 2, '被覆盖的旧内容'), false);
    nav.pop();
    await t.pumpAndSettle();
    final third = await open();
    expect(send(third, 1, '短暂覆盖前'), true);
    final dialog = nav.push(RawDialogRoute<void>(
      pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      transitionDuration: Duration.zero,
    ));
    expect(send(third, 2, '覆盖中'), false);
    nav.pop();
    await dialog;
    await t.pumpAndSettle();
    expect(find.text('短暂覆盖前'), findsNothing);
    final onActiveTab = await open();
    expect(send(third, 3, '覆盖后旧路线'), false);
    expect(send(second, 3, '同场所旧路线'), false);
    expect(send(onActiveTab, 1, '重新打开的内容'), true);
    await _tab(t, '发现');
    expect(host.activeRoute, isNull);
    expect(send(onActiveTab, 2, '离开标签后'), false);
    await _tab(t, '地微');
    final fourth = await open();
    expect(send(fourth, 1, '关闭前'), true);
    await t.pump();
    await t.tap(find.byKey(_close));
    await t.pump();
    expect(host.activeRoute, isNull);
    expect(send(fourth, 2, '关闭后'), false);
    expect(find.byKey(_panel), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    scope.dispose();
  });
}
