import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/broadcast_application_preview.dart';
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

Future<void> _workbench(WidgetTester tester,
    ValueNotifier<BroadcastApplicationConditions>? preview) async {
  await tester.binding.setSurfaceSize(const Size(650, 1050));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final site = _Site();
  final portal =
      GeotalkPortal(broadcastApplicationConditions: preview).buildPortal(site);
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

Future<void> _choose(WidgetTester tester, String key, String label) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _selectDistrict(WidgetTester tester) async {
  await _choose(tester, 'bp14-point', '示例地点：图书馆');
  await _choose(tester, 'bp14-scope', '行政区');
}

const _application = '申请固定广播预演';
const _prepare = '准备本地申请';
const _firm = '企业官方广播';
const _personal = '个人广播';

const _firmOnly = BroadcastApplicationConditions(
  firmOfficial: BroadcastConditions.met,
  personal: BroadcastConditions.unknown,
);
const _personalOnly = BroadcastApplicationConditions(
  firmOfficial: BroadcastConditions.notMet,
  personal: BroadcastConditions.met,
);

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, _prepare));

void main() {
  testWidgets('default GeoTalk Discoveries has no application preview',
      (tester) async {
    await _workbench(tester, null);
    expect(find.text(_application), findsNothing);
  });

  testWidgets('each broadcast class needs its own current conditions',
      (tester) async {
    final conditions = ValueNotifier(_firmOnly);
    addTearDown(conditions.dispose);
    await _workbench(tester, conditions);
    await _tap(tester, _application);
    expect(find.text('离线预演，不提交申请，不开通广播'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
    await _tap(tester, _personal);
    expect(find.text('条件待确认'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
    await _tap(tester, _firm);
    expect(_button(tester).onPressed, isNull);
    await _selectDistrict(tester);
    await _tap(tester, _prepare);
    expect(find.text('已准备：企业官方广播'), findsOneWidget);
    expect(find.text('未提交，也未取得推送或感知权限'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
    await _tap(tester, _personal);
    expect(find.text('已准备：企业官方广播'), findsNothing);
    expect(_button(tester).onPressed, isNull);
    conditions.value = _personalOnly;
    await tester.pumpAndSettle();
    await _tap(tester, _prepare);
    expect(find.text('已准备：个人广播'), findsOneWidget);
    expect(find.text('已准备：企业官方广播'), findsNothing);
  });

  testWidgets('retired preparation action fails after eligibility changes back',
      (tester) async {
    final conditions = ValueNotifier(_firmOnly);
    addTearDown(conditions.dispose);
    await _workbench(tester, conditions);
    await _tap(tester, _application);
    await _tap(tester, _firm);
    await _selectDistrict(tester);
    final retired = _button(tester).onPressed!;
    conditions.value = _personalOnly;
    conditions.value = _firmOnly;
    retired(); // No new frame; an old action must not become current again.
    await tester.pumpAndSettle();
    expect(find.text('已准备：企业官方广播'), findsNothing);
    await _tap(tester, _prepare);
    expect(find.text('已准备：企业官方广播'), findsOneWidget);
    conditions.value = _personalOnly;
    await tester.pumpAndSettle();
    expect(find.text('已准备：企业官方广播'), findsNothing);
    expect(_button(tester).onPressed, isNull);
    conditions.value = _firmOnly;
    await tester.pumpAndSettle();
    expect(find.text('已准备：企业官方广播'), findsNothing);
    expect(_button(tester).onPressed, isNotNull);
    final closed = _button(tester).onPressed!;
    await tester.pageBack();
    await tester.pumpAndSettle();
    closed();
    await tester.pumpAndSettle();
    await _tap(tester, _application);
    expect(find.text('已准备：企业官方广播'), findsNothing);
    expect(_button(tester).onPressed, isNull);
  });
  testWidgets('fixed map point and scopes stay distinct in the local draft',
      (tester) async {
    final conditions = ValueNotifier(_firmOnly);
    addTearDown(conditions.dispose);
    await _workbench(tester, conditions);
    await _tap(tester, _application);
    await _tap(tester, _firm);
    await _choose(tester, 'bp14-scope', '周边半径');
    await _choose(tester, 'bp14-radius', '1000 米');
    expect(_button(tester).onPressed, isNull); // No map point.
    await _choose(tester, 'bp14-point', '示例地点：图书馆');
    final staleRadius = _button(tester).onPressed!;
    await _choose(tester, 'bp14-radius', '5000 米');
    staleRadius();
    await tester.pumpAndSettle();
    expect(find.textContaining('草稿 ·'), findsNothing);
    await _tap(tester, _prepare);
    expect(find.text('草稿 · 示例地点：图书馆'), findsOneWidget);
    expect(find.text('草稿 · 周边半径：5000 米'), findsOneWidget);
    expect(find.textContaining('北区'), findsNothing);

    await _choose(tester, 'bp14-scope', '行政区');
    expect(find.byKey(const ValueKey('bp14-radius')), findsNothing);
    expect(find.textContaining('草稿 ·'), findsNothing);
    final stalePoint = _button(tester).onPressed!;
    await _choose(tester, 'bp14-point', '示例地点：车站');
    stalePoint();
    await tester.pumpAndSettle();
    expect(find.textContaining('草稿 ·'), findsNothing);
    await _tap(tester, _prepare);
    expect(find.text('草稿 · 示例地点：车站'), findsOneWidget);
    expect(find.text('草稿 · 示例行政区：南区'), findsOneWidget);
    expect(find.textContaining('草稿 · 周边半径'), findsNothing);

    await _choose(tester, 'bp14-scope', '周边半径');
    expect(find.text('选择半径'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
    expect(find.textContaining('草稿 ·'), findsNothing);
  });
}
