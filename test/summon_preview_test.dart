import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_principal.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/integrations/summon_preview.dart';
import 'package:geochat_app/portals/geotalk/parts/bottom_navigation_bar.dart';
import 'package:geochat_app/portals/geotalk/pages/geogroup_preview.dart';

final fixture = File('test/fixtures/summon_preview_v1.json').readAsStringSync();

class _Scene {
  String get name => 'geotalk';
  String get theme => '/grey';
}

class _Principal extends DefaultPrincipal {
  @override
  String get openId => 'lab-owner';
}

class _Site with IServiceProvider {
  final Map<String, LogicPage> pages = {};
  final SummonPreviewHost? host;

  _Site(this.host);

  @override
  dynamic getService(String name) {
    switch (name) {
      case '@.scene.current':
        return _Scene();
      case '@.principal':
        return _Principal();
      case summonPreviewService:
        return host;
      default:
        return pages[name];
    }
  }
}

Future<void> mount(WidgetTester t, SummonPreviewHost? host,
    {GeoGroupPreview? group}) async {
  final site = _Site(host);
  final portal = GeotalkPortal(geoGroupPreview: group).buildPortal(site);
  for (final page in portal.buildPages!(site)) {
    site.pages['@.page:${page.url}'] = page;
  }
  // These unrelated existing page parts use demo network resources. Keep the
  // real portal/workbench and bottom navigation, replacing only part content.
  for (final path in [
    if (group == null) '/messages',
    '/contacts',
    '/discoveries',
    '/mines'
  ]) {
    site.pages['@.page:$path'] = LogicPage(
      title: path,
      url: path,
      buildPage: (_) => const SizedBox.shrink(),
    );
  }
  await t.pumpWidget(MaterialApp(
    home: Builder(builder: (context) {
      final page = site.pages['@.page:/workbench']!;
      return page.buildPage!(PageContext(
        page: page,
        site: site,
        context: context,
        sourceScene: 'geotalk',
        sourceTheme: '/grey',
      ));
    }),
  ));
  await t.pumpAndSettle();
}

SummonLease lease({
  String owner = 'lab-owner',
  String scene = 'geotalk',
  String session = 'sample-note',
  Duration duration = const Duration(seconds: 20),
}) =>
    SummonLease(
      owner: owner,
      scene: scene,
      session: session,
      generation: 1,
      validFor: duration,
    );

final open = find.byKey(const Key('summon-open'));
final panel = find.byKey(const Key('summon-preview'));

Future<void> tab(WidgetTester t, String label) async {
  await t.tap(find.descendant(
    of: find.byType(GeoBottomNavigationBar),
    matching: find.text(label),
  ));
  await t.pumpAndSettle();
}

void main() {
  test('exact real Summon fixture verifies Unicode canonical digest', () {
    final p = SummonPreview.parse(fixture, lease());
    expect(p.title, '读书心得 📝');
    expect(p.fieldLabels, ['标题', '内容']);
  });

  test('reject altered digest, populated draft, wrong scope, authority', () {
    for (final change in <void Function(dynamic)>[
      (d) => d['program']['declaration']['title'] = '改过的标题',
      (d) => d['draft']['values']['title'] = '不该带入的内容',
      (d) => d['program']['authorityGranted'] = true,
      (d) => d['draft']['revision'] = 1,
      (d) => d['program']['declaration']['fields'][0]['maxLength'] = 2001,
      (d) => d['session'] = 'other-session',
      (d) => d['owner'] = 'other-owner',
      (d) => d['generation'] = 2,
      (d) => d['schema'] = 'geochat.summon-preview.v2',
    ]) {
      final d = jsonDecode(fixture);
      change(d);
      expect(() => SummonPreview.parse(jsonEncode(d), lease()),
          throwsFormatException);
    }
  });

  testWidgets('default GeoTalk keeps existing workbench with no preview',
      (t) async {
    await mount(t, null);
    expect(open, findsNothing);
    expect(panel, findsNothing);
    await tab(t, '发现');
    expect(t.takeException(), isNull);
  });

  testWidgets('tagged preview is read-only, revocable and one-shot', (t) async {
    final active = ValueNotifier<SummonLease?>(lease());
    final original = active.value;
    var reads = 0;
    await mount(
        t,
        SummonPreviewHost(
            current: active,
            read: (_) async {
              reads++;
              return fixture;
            }));
    expect(reads, 0);
    await t.tap(open);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(find.text('读书心得 📝'), findsOneWidget);
    expect(find.text('标题'), findsOneWidget);
    expect(find.text('内容'), findsOneWidget);
    expect(find.text('必填'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    active.value = null;
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    active.value = original;
    await t.pumpAndSettle();
    expect(open, findsNothing);
    expect(reads, 1);
  });

  testWidgets(
      'leaving tab ignores pending response and returning cannot replay',
      (t) async {
    final late = Completer<String>();
    final active = ValueNotifier<SummonLease?>(lease());
    await mount(
        t, SummonPreviewHost(current: active, read: (_) => late.future));
    await t.tap(open);
    await t.pump();
    await tab(t, '发现');
    late.complete(fixture);
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    await tab(t, '地微');
    expect(panel, findsNothing);
    expect(open, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('backgrounding closes the existing card without replay',
      (t) async {
    final active = ValueNotifier<SummonLease?>(lease());
    await mount(
        t, SummonPreviewHost(current: active, read: (_) async => fixture));
    await t.tap(open);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    expect(open, findsNothing);
  });

  testWidgets('revocation while reading drops late results', (t) async {
    final late = Completer<String>();
    final active = ValueNotifier<SummonLease?>(lease());
    await mount(
        t, SummonPreviewHost(current: active, read: (_) => late.future));
    await t.tap(open);
    await t.pump();
    active.value = null;
    late.complete(fixture);
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('wrong owner and zero deadline never call the adapter',
      (t) async {
    final active = ValueNotifier<SummonLease?>(lease(owner: 'other'));
    var reads = 0;
    await mount(
        t,
        SummonPreviewHost(
            current: active,
            read: (_) async {
              reads++;
              return fixture;
            }));
    expect(open, findsNothing);
    active.value = lease(duration: Duration.zero);
    await t.pumpAndSettle();
    expect(open, findsNothing);
    expect(reads, 0);
  });

  final source = Platform.environment['SUMMON_V020_CHECKOUT'];
  for (final mode in ['live', 'revoked']) {
    testWidgets('GeoTalk reads the tagged local authenticated host: $mode',
        (t) async {
      final active = ValueNotifier<SummonLease?>(lease());
      final response = Completer<String>();
      var started = 0;
      await mount(
          t,
          SummonPreviewHost(
              current: active,
              read: (requested) {
                expect(requested.owner, 'lab-owner');
                expect(requested.session, 'sample-note');
                started++;
                return response.future;
              }));
      expect(started, 0);
      await t.tap(open);
      expect(started, 1);
      final result = await t.runAsync(() => Process.run(
          'node', ['test/fixtures/local_summon_host.mjs', source!, mode]));
      expect(result, isNotNull);
      if (mode == 'live') {
        expect(result!.exitCode, 0, reason: result.stderr.toString());
        response.complete(result.stdout as String);
        await t.pumpAndSettle();
        expect(panel, findsOneWidget);
        expect(find.text('读书心得 📝'), findsOneWidget);
        expect(find.byType(EditableText), findsNothing);
        active.value = null;
        await t.pumpAndSettle();
        expect(panel, findsNothing);
      } else {
        expect(result!.exitCode, 42, reason: result.stderr.toString());
        expect(result.stdout, isEmpty);
        active.value = null;
        response.completeError(StateError('revoked'));
        await t.pumpAndSettle();
        expect(panel, findsNothing);
      }
      expect(open, findsNothing);
    }, skip: source == null);
  }

  testWidgets('real GeoTalk keeps a Summon draft distinct from a BP15 group',
      (t) async {
    final active = ValueNotifier<SummonLease?>(lease());
    final response = Completer<String>();
    final group = GeoGroupPreview(
      groupId: 'station:together',
      accountId: 'lab-owner',
      isMember: true,
      deliveries: [
        GroupDelivery('station:together', '本成员的原有群消息', ['lab-owner']),
        GroupDelivery('station:together', '只给其他成员的群消息', ['other']),
      ],
    );
    group.setLocationEvidence(Object(), reliable: true);
    expect(
        group.completeSurvey(group.beginSurvey()!, const [
          NearbyGroupReport('station:together', '附近的地理群动态', 100),
        ]),
        isTrue);
    await mount(
        t, SummonPreviewHost(current: active, read: (_) => response.future),
        group: group);
    expect(panel, findsNothing);
    expect(find.text('福田火车站'), findsOneWidget);
    await t.tap(open);
    final result = await t.runAsync(() => Process.run(
        'node', ['test/fixtures/local_summon_host.mjs', source!, 'live']));
    expect(result!.exitCode, 0, reason: result.stderr.toString());
    response.complete(result.stdout as String);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(find.text('读书心得 📝'), findsOneWidget);
    expect(find.text('附近的地理群动态'), findsNothing);
    final entry = find.byKey(const ValueKey('geogroup-preview'));
    await t.ensureVisible(entry);
    await t.tap(entry);
    await t.pumpAndSettle();
    expect(find.text('附近的地理群动态'), findsOneWidget);
    expect(find.text('本成员的原有群消息'), findsOneWidget);
    expect(find.text('只给其他成员的群消息'), findsNothing);
    expect(find.text('读书心得 📝'), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    active.value = null;
    await t.pumpAndSettle();
    expect(find.text('本成员的原有群消息'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    expect(open, findsNothing);
    expect(find.text('读书心得 📝'), findsNothing);
    expect(find.text('福田火车站'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    group.dispose();
    active.dispose();
  }, skip: source == null);

  testWidgets('timeout does not display a subsequently completed preview',
      (t) async {
    final late = Completer<String>();
    final active = ValueNotifier<SummonLease?>(lease());
    await mount(
        t, SummonPreviewHost(current: active, read: (_) => late.future));
    await t.tap(open);
    await t.pump(const Duration(seconds: 6));
    late.complete(fixture);
    await t.pumpAndSettle();
    expect(panel, findsNothing);
    expect(find.text('Summon 预览不可用'), findsOneWidget);
  });
}
