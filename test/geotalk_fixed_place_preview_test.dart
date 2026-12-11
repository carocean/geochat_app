import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/fixed_place_preview.dart';
import 'package:geochat_app/portals/geotalk/parts/bottom_navigation_bar.dart';

class _Scene {
  String get name => 'geotalk';
  String get theme => '/grey';
}

class _Site with IServiceProvider {
  final pages = <String, LogicPage>{};

  @override
  Object? getService(String name) =>
      name == '@.scene.current' ? _Scene() : pages[name];
}

Future<void> _workbench(WidgetTester tester, FixedPlacePreview? preview) async {
  final site = _Site();
  final portal = GeotalkPortal(fixedPlacePreview: preview).buildPortal(site);
  for (final page in portal.buildPages!(site)) {
    site.pages['@.page:${page.url}'] = page;
  }
  // Use the real portal, workbench, bottom bar and discovery part. Unrelated
  // tabs are inert to isolate the offline fixture from networking and assets.
  for (final path in ['/messages', '/contacts', '/mines']) {
    site.pages['@.page:$path'] = LogicPage(
      title: path,
      url: path,
      buildPage: (_) => const SizedBox.shrink(),
    );
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(MaterialApp(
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
  await tester.pumpAndSettle();
  await _tapTab(tester, '发现');
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(GeoBottomNavigationBar),
    matching: find.text(label),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

const _origin = FixtureCoordinate(0, 179.99);
const _near = FixtureCoordinate(0, -179.99);
const _far = FixtureCoordinate(0, -179.9);
const _invalid = FixtureCoordinate(double.nan, 0);

const _broadcast = FixedPlaceChannel(
  role: FixedPlaceRole.broadcast,
  anchor: _origin,
  radiusMeters: 5000,
  outwardMessage: '广播车站公告',
);
const _aReality = FixedPlaceChannel(
  role: FixedPlaceRole.aReality,
  anchor: _origin,
  radiusMeters: 5000,
  outwardMessage: '车站 AReality 公告',
);

void main() {
  test('same fixed geometry gives both roles the same outward envelope', () {
    expect(_origin.distanceTo(_near), closeTo(2224, 2));
    for (final channel in [_broadcast, _aReality]) {
      expect(channel.nearby(_near), FixedPlaceNearby.inside);
      expect(channel.nearby(_far), FixedPlaceNearby.outside);
      expect(channel.outwardFor(_near), isNotNull);
      expect(channel.outwardFor(_far), isNull);
      expect(channel.outwardFor(null), isNull);
      expect(channel.nearby(_invalid), FixedPlaceNearby.unknown);
      expect(channel.anchor, same(_origin));
    }
    final inclusive = FixedPlaceChannel(
      role: FixedPlaceRole.aReality,
      anchor: _origin,
      radiusMeters: _origin.distanceTo(_near)!,
      outwardMessage: 'synthetic boundary',
    );
    expect(inclusive.nearby(_near), FixedPlaceNearby.inside);
  });

  test('outward reach does not imply inward sensing capability', () {
    expect(_broadcast.canSense(_near), isFalse);
    expect(_aReality.canSense(_near), isTrue);
    expect(_aReality.canSense(_far), isFalse);
    expect(_aReality.canSense(_invalid), isFalse);
    expect(_aReality.canSense(null), isFalse);
    const invalidRadius = FixedPlaceChannel(
      role: FixedPlaceRole.aReality,
      anchor: _origin,
      radiusMeters: double.infinity,
      outwardMessage: 'must not leak',
    );
    expect(invalidRadius.outwardFor(_near), isNull);
    expect(invalidRadius.canSense(_near), isFalse);
  });

  testWidgets('GeoTalk read route separates fixed roles as observer moves',
      (tester) async {
    final observer = ValueNotifier<FixtureCoordinate?>(_near);
    addTearDown(observer.dispose);
    final access = ValueNotifier(true);
    addTearDown(access.dispose);
    final preview = FixedPlacePreview(
      broadcast: _broadcast,
      aReality: _aReality,
      observer: observer,
      sensingAccess: access,
      dynamics: const [
        FixedPlaceDynamic('范围内事件', _near),
        FixedPlaceDynamic('范围外事件', _far),
        FixedPlaceDynamic('坏坐标事件', _invalid),
      ],
    );
    await _workbench(tester, preview);
    await _tap(tester, '固定地点预览');
    expect(find.text('离线只读演示'), findsOneWidget);
    final broadcast = find.byKey(const ValueKey(FixedPlaceRole.broadcast));
    final aReality = find.byKey(const ValueKey(FixedPlaceRole.aReality));
    expect(find.text('广播车站公告'), findsOneWidget);
    expect(find.text('车站 AReality 公告'), findsOneWidget);
    expect(find.text('不感知周边动态'), findsOneWidget);
    expect(find.descendant(of: broadcast, matching: find.text('范围内事件')),
        findsNothing);
    expect(find.descendant(of: aReality, matching: find.text('范围内事件')),
        findsOneWidget);
    expect(find.text('范围外事件'), findsNothing);
    expect(find.text('坏坐标事件'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    final retainedTap = tester
        .widget<ListTile>(
          find.ancestor(
              of: find.text('范围内事件'), matching: find.byType(ListTile)),
        )
        .onTap!;
    access.value = false;
    retainedTap();
    await tester.pumpAndSettle();
    expect(find.text('AReality 动态详情'), findsNothing);
    expect(find.text('广播车站公告'), findsOneWidget);
    access.value = true;
    await tester.pumpAndSettle();

    await _tap(tester, '范围内事件');
    expect(find.text('AReality 动态详情'), findsOneWidget);
    expect(find.text('范围内事件'), findsOneWidget);
    access.value = false;
    await tester.pumpAndSettle();
    expect(find.text('范围内事件'), findsNothing);
    expect(find.text('动态当前不可用'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('广播车站公告'), findsOneWidget);
    expect(find.text('车站 AReality 公告'), findsOneWidget);
    expect(find.text('范围内事件'), findsNothing);

    access.value = true;
    await tester.pumpAndSettle();
    await _tap(tester, '范围内事件');
    observer.value = _far;
    await tester.pumpAndSettle();
    expect(find.text('范围内事件'), findsNothing);
    expect(find.text('动态当前不可用'), findsOneWidget);
    observer.value = null;
    await tester.pumpAndSettle();
    expect(find.text('范围内事件'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    observer.value = _far;
    await tester.pumpAndSettle();
    expect(find.text('位于范围外'), findsNWidgets(2));
    expect(find.text('广播车站公告'), findsNothing);
    expect(find.text('车站 AReality 公告'), findsNothing);
    expect(find.text('范围内事件'), findsNothing);

    observer.value = null;
    await tester.pumpAndSettle();
    expect(find.text('位置不可用'), findsNWidgets(2));
    expect(find.text('范围内事件'), findsNothing);

    observer.value = _near;
    await tester.pumpAndSettle();
    expect(find.text('范围内事件'), findsOneWidget);
  });

  testWidgets('fixed dynamic detail stays retired after scope is restored',
      (tester) async {
    final observer = ValueNotifier<FixtureCoordinate?>(_near);
    final access = ValueNotifier(true);
    addTearDown(observer.dispose);
    addTearDown(access.dispose);
    await _workbench(
      tester,
      FixedPlacePreview(
        broadcast: _broadcast,
        aReality: _aReality,
        observer: observer,
        sensingAccess: access,
        dynamics: const [FixedPlaceDynamic('本地车站事件', _near)],
      ),
    );
    await _tap(tester, '固定地点预览');
    await _tap(tester, '本地车站事件');
    observer.value = _far;
    observer.value = _near; // Loss and restoration before the next frame.
    await tester.pumpAndSettle();
    expect(find.text('动态当前不可用'), findsOneWidget);
    expect(find.text('本地车站事件'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('广播车站公告'), findsOneWidget);
    await _tap(tester, '本地车站事件');
    expect(find.text('本地车站事件'), findsOneWidget);
    access.value = false;
    await tester.pumpAndSettle();
    access.value = true;
    await tester.pumpAndSettle();
    expect(find.text('动态当前不可用'), findsOneWidget);
    expect(find.text('本地车站事件'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, '本地车站事件');
    expect(find.text('本地车站事件'), findsOneWidget);
  });

  testWidgets('missing fixture grant leaves both outward announcements',
      (tester) async {
    final observer = ValueNotifier<FixtureCoordinate?>(_near);
    addTearDown(observer.dispose);
    await _workbench(
      tester,
      FixedPlacePreview(
        broadcast: _broadcast,
        aReality: _aReality,
        observer: observer,
        dynamics: const [FixedPlaceDynamic('不应显示的动态', _near)],
      ),
    );
    await _tap(tester, '固定地点预览');
    expect(find.text('广播车站公告'), findsOneWidget);
    expect(find.text('车站 AReality 公告'), findsOneWidget);
    expect(find.text('不应显示的动态'), findsNothing);
    expect(find.text('感知周边动态'), findsNothing);
  });

  testWidgets('default GeoTalk has no fixed-place fixture entry',
      (tester) async {
    await _workbench(tester, null);
    expect(find.text('固定地点预览'), findsNothing);
  });
}
