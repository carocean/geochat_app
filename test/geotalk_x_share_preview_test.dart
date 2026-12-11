import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/x_share_preview.dart';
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

Future<void> _workbench(WidgetTester tester, XSharePreview? fixture) async {
  final site = _Site();
  final portal = GeotalkPortal(xSharePreview: fixture).buildPortal(site);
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

Future<void> _tap(WidgetTester tester, String label) async {
  final item = find.text(label);
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('default Discoveries has no X fixture entry', (tester) async {
    await _workbench(tester, null);
    expect(find.text('X 分享预览'), findsNothing);
    expect(find.text('街市'), findsOneWidget);
  });

  testWidgets('GeoTalk selects public examples in only the current direction',
      (tester) async {
    await _workbench(
      tester,
      XSharePreview(const [
        XShareExample(
          origin: XShareOrigin.geoChat,
          title: '地微公开活动',
          summary: '地微示例正文',
          publicExample: true,
        ),
        XShareExample(
          origin: XShareOrigin.x,
          title: 'X 公开活动',
          summary: 'X 示例正文',
          publicExample: true,
        ),
        XShareExample(
          origin: XShareOrigin.geoChat,
          title: '不公开的地微示例',
          summary: '不应显示的正文',
        ),
        XShareExample(
          origin: XShareOrigin.x,
          title: '不公开的 X 示例',
          summary: '另一不应显示的正文',
        ),
      ]),
    );
    await _tap(tester, 'X 分享预览');
    expect(find.text('离线示例，不发送、不导入。'), findsOneWidget);
    expect(find.text('地微公开活动'), findsOneWidget);
    expect(find.text('地微示例正文'), findsNothing);
    expect(find.text('X 公开活动'), findsNothing);
    expect(find.text('不公开的地微示例'), findsNothing);
    await _tap(tester, '地微公开活动');
    expect(find.text('地微示例正文'), findsOneWidget);
    await _tap(tester, 'X → 地微');
    expect(find.text('X 公开活动'), findsOneWidget);
    expect(find.text('地微公开活动'), findsNothing);
    expect(find.text('地微示例正文'), findsNothing);
    expect(find.text('不公开的 X 示例'), findsNothing);
    expect(find.text('X 示例正文'), findsNothing);
    await _tap(tester, 'X 公开活动');
    expect(find.text('X 示例正文'), findsOneWidget);
    await _tap(tester, '地微 → X');
    expect(find.text('地微示例正文'), findsNothing);
    expect(find.text('X 示例正文'), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    await _tap(tester, '地微公开活动');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, 'X 分享预览');
    expect(find.text('拟分享内容'), findsNothing);
  });

  testWidgets('old GeoTalk row cannot select across a direction round trip',
      (tester) async {
    await _workbench(
      tester,
      XSharePreview(const [
        XShareExample(
          origin: XShareOrigin.geoChat,
          title: '旧方向示例',
          summary: '旧方向正文',
          publicExample: true,
        ),
        XShareExample(
          origin: XShareOrigin.x,
          title: '当前方向示例',
          summary: '当前方向正文',
          publicExample: true,
        ),
      ]),
    );
    await _tap(tester, 'X 分享预览');
    final staleTap = tester
        .widget<ListTile>(
          find.ancestor(
              of: find.text('旧方向示例'), matching: find.byType(ListTile)),
        )
        .onTap!;
    await _tap(tester, 'X → 地微');
    staleTap();
    await tester.pumpAndSettle();
    expect(find.text('旧方向正文'), findsNothing);
    await _tap(tester, '当前方向示例');
    expect(find.text('当前方向正文'), findsOneWidget);
    await _tap(tester, '地微 → X');
    staleTap();
    await tester.pumpAndSettle();
    expect(find.text('拟分享内容'), findsNothing);
    await _tap(tester, '旧方向示例');
    expect(find.text('旧方向正文'), findsOneWidget);
  });

  testWidgets(
      'replacing the snapshot retires detail and retained row callbacks',
      (tester) async {
    XSharePreview fixture(String title, String summary) => XSharePreview([
          XShareExample(
            origin: XShareOrigin.geoChat,
            title: title,
            summary: summary,
            publicExample: true,
          ),
        ]);
    Future<void> mount(XSharePreview preview) => tester.pumpWidget(
          MaterialApp(home: XSharePreviewPage(preview: preview)),
        );
    await mount(fixture('旧快照', '旧快照正文'));
    final staleTap = tester
        .widget<ListTile>(
          find.ancestor(of: find.text('旧快照'), matching: find.byType(ListTile)),
        )
        .onTap!;
    await _tap(tester, '旧快照');
    expect(find.text('旧快照正文'), findsOneWidget);
    await mount(fixture('新快照', '新快照正文'));
    staleTap();
    await tester.pumpAndSettle();
    expect(find.text('旧快照正文'), findsNothing);
    expect(find.text('拟分享内容'), findsNothing);
    await _tap(tester, '新快照');
    expect(find.text('新快照正文'), findsOneWidget);
  });

  testWidgets('an empty direction does not fall back to the other source',
      (tester) async {
    await _workbench(
      tester,
      XSharePreview(const [
        XShareExample(
          origin: XShareOrigin.x,
          title: '只有 X 公开示例',
          summary: 'X 示例正文',
          publicExample: true,
        ),
      ]),
    );
    await _tap(tester, 'X 分享预览');
    expect(find.text('此方向没有公开示例。'), findsOneWidget);
    expect(find.text('只有 X 公开示例'), findsNothing);
    await _tap(tester, 'X → 地微');
    expect(find.text('此方向没有公开示例。'), findsNothing);
    expect(find.text('只有 X 公开示例'), findsOneWidget);
  });
}
