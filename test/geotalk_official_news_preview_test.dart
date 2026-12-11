import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/official_news_preview.dart';
import 'package:geochat_app/portals/geotalk/pages/ai_knows_preview.dart';
import 'package:geochat_app/portals/geotalk/pages/downtown_preview.dart';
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

Future<void> _workbench(WidgetTester tester, OfficialNewsPreview? fixture,
    {AiKnowsPreview? knows, DowntownPreview? downtown}) async {
  final site = _Site();
  final portal = GeotalkPortal(
          officialNewsPreview: fixture,
          aiKnowsPreview: knows,
          downtownPreview: downtown)
      .buildPortal(site);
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

const _a1 = NewsEditionKey('story', 'A', 1);
const _a2 = NewsEditionKey('story', 'A', 2);
const _b1 = NewsEditionKey('story', 'B', 1);
const _sibling = NewsEditionKey('story', 'A-sibling', 1);
const _downtown = NewsEditionKey('story', 'district', 1);
const _shop = NewsEditionKey('story', 'shop', 1);

OfficialNewsPreview _preview(Set<String> currentGrants,
    {NewsEditionWithdrawal? mayWithdraw}) {
  return OfficialNewsPreview(
    const [
      NewsChannel('A', '甲新闻社', NewsChannelKind.newsroom),
      NewsChannel('A-sibling', '甲新闻社', NewsChannelKind.newsroom),
      NewsChannel('B', '乙新闻社', NewsChannelKind.newsroom),
      NewsChannel('district', '城区管理', NewsChannelKind.downtown),
      NewsChannel('shop', '商家广播', NewsChannelKind.shop),
    ],
    (reviewer, target) =>
        reviewer == 'reviewer' && currentGrants.contains(target),
    mayWithdraw: mayWithdraw,
  );
}

NewsDraftRevision _draft(NewsEditionKey key, String title) => NewsDraftRevision(
      key: key,
      title: title,
      body: '正文：$title',
      author: '投稿者',
    );

void main() {
  test('approval is bound to the exact channel and submitted revision', () {
    final grants = {'A', 'district', 'shop'};
    final preview = _preview(grants);
    addTearDown(preview.dispose);

    var feedChanges = 0;
    preview.addListener(() => feedChanges++);

    for (final key in [_a1, _b1, _sibling, _a2]) {
      expect(preview.submit(_draft(key, 'original')), isTrue);
    }
    expect(preview.submit(_draft(_a1, 'replacement')), isFalse);
    expect(preview.submit(_draft(_downtown, 'district')), isFalse);
    expect(preview.submit(_draft(_shop, 'shop')), isFalse);
    expect(preview.approve(_downtown, 'reviewer'), isFalse);
    expect(preview.approve(_shop, 'reviewer'), isFalse);
    const unregistered = NewsEditionKey('story', 'missing', 1);
    const neverSubmitted = NewsEditionKey('story', 'A', 3);
    expect(preview.submit(_draft(unregistered, 'missing')), isFalse);
    expect(preview.approve(neverSubmitted, 'reviewer'), isFalse);
    expect(preview.approve(_a1, 'wrong-reviewer'), isFalse);
    expect(feedChanges, 0);
    expect(preview.approve(_a1, 'reviewer'), isTrue);
    expect(preview.approve(_a1, 'reviewer'), isTrue);
    expect(feedChanges, 1);
    expect(preview.feed.single.content.title, 'original');
    expect(preview.edition(_a1)?.publisher, '甲新闻社');
    expect(preview.withdraw(_a1, 'reviewer'), isFalse);
    expect(preview.edition(_a2), isNull);
    expect(preview.edition(_b1), isNull);
    expect(preview.edition(_sibling), isNull);
    expect(preview.approve(_b1, 'reviewer'), isFalse);
    expect(preview.approve(_sibling, 'reviewer'), isFalse);

    grants
      ..remove('A')
      ..add('B');
    expect(preview.approve(_a2, 'reviewer'), isFalse);
    expect(preview.approve(_b1, 'reviewer'), isTrue);
    expect(preview.edition(_b1)?.publisher, '乙新闻社');
    expect(preview.feed.map((item) => item.content.key), [_a1, _b1]);
  });

  testWidgets(
      'authorized withdrawal clears the open exact detail without restoring an older edition',
      (tester) async {
    final grants = {'A', 'B'};
    final removal = {_a1};
    final preview = _preview(grants,
        mayWithdraw: (actor, edition) =>
            actor == 'publisher-editor' && removal.contains(edition));
    addTearDown(preview.dispose);
    var changes = 0;
    preview.addListener(() => changes++);
    expect(preview.submit(_draft(_a1, 'Retire this edition')), isTrue);
    expect(preview.submit(_draft(_a2, 'Pending second edition')), isTrue);
    expect(preview.submit(_draft(_b1, 'Independent sibling')), isTrue);
    expect(preview.approve(_a1, 'reviewer'), isTrue);
    expect(preview.approve(_b1, 'reviewer'), isTrue);
    await _workbench(tester, preview);
    await tester.ensureVisible(find.text('官方新闻'));
    await _tap(tester, '官方新闻');
    await _tap(tester, 'Retire this edition');
    expect(find.text('正文：Retire this edition'), findsOneWidget);

    grants.remove('A');
    expect(preview.withdraw(_a1, 'reviewer'), isFalse);
    expect(preview.withdraw(_a2, 'publisher-editor'), isFalse);
    expect(preview.withdraw(_b1, 'publisher-editor'), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('正文：Retire this edition'), findsOneWidget);
    expect(changes, 2);

    expect(preview.withdraw(_a1, 'publisher-editor'), isTrue);
    expect(preview.withdraw(_a1, 'publisher-editor'), isFalse);
    grants.add('A');
    expect(preview.approve(_a1, 'reviewer'), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('此版本未公开'), findsOneWidget);
    expect(find.text('Retire this edition'), findsNothing);
    expect(find.text('正文：Retire this edition'), findsNothing);
    expect(find.text('发布机构：甲新闻社'), findsNothing);
    expect(find.text('作者：投稿者'), findsNothing);
    expect(find.text('Independent sibling'), findsNothing);
    expect(changes, 3);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Independent sibling'), findsOneWidget);
    expect(find.text('Retire this edition'), findsNothing);
    expect(preview.approve(_a2, 'reviewer'), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Pending second edition'), findsOneWidget);
    expect(preview.edition(_a1), isNull);
  });

  testWidgets('stale withdrawn row cannot open a route before repaint',
      (tester) async {
    final preview = _preview({'A', 'B'}, mayWithdraw: (_, key) => key == _a1);
    addTearDown(preview.dispose);
    expect(preview.submit(_draft(_a1, 'Withdrawn headline')), isTrue);
    expect(preview.submit(_draft(_a2, 'Fresh revision')), isTrue);
    expect(preview.submit(_draft(_b1, 'Unrelated newsroom')), isTrue);
    expect(preview.approve(_a1, 'reviewer'), isTrue);
    expect(preview.approve(_b1, 'reviewer'), isTrue);
    await _workbench(tester, preview);
    await tester.ensureVisible(find.text('官方新闻'));
    await _tap(tester, '官方新闻');
    final oldTap = tester.widget<ListTile>(find.byKey(const ValueKey(_a1))).onTap!;
    expect(preview.withdraw(_a1, 'publisher-editor'), isTrue);
    expect(preview.approve(_a2, 'reviewer'), isTrue);
    // Model a gesture captured from the prior frame before it was repainted.
    oldTap();
    await tester.pumpAndSettle();
    expect(find.byType(OfficialNewsEditionPage), findsNothing);
    expect(find.text('Withdrawn headline'), findsNothing);
    expect(find.text('Unrelated newsroom'), findsOneWidget);
    await _tap(tester, 'Fresh revision');
    expect(find.text('正文：Fresh revision'), findsOneWidget);
    expect(find.text('正文：Withdrawn headline'), findsNothing);
  });

  testWidgets('a feed row can open only once while its route is covered',
      (tester) async {
    final preview = _preview({'A'});
    addTearDown(preview.dispose);
    expect(preview.submit(_draft(_a1, 'One article')), isTrue);
    expect(preview.approve(_a1, 'reviewer'), isTrue);
    await _workbench(tester, preview);
    await tester.ensureVisible(find.text('官方新闻'));
    await _tap(tester, '官方新闻');
    final tap = tester.widget<ListTile>(find.byKey(const ValueKey(_a1))).onTap!;
    tap();
    await tester.pumpAndSettle();
    tap();
    await tester.pumpAndSettle();
    expect(find.text('正文：One article'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(OfficialNewsFeedPage), findsOneWidget);
    expect(find.byType(OfficialNewsEditionPage), findsNothing);
  });

  test('duplicate catalog identities are rejected instead of reclassified', () {
    expect(
      () => OfficialNewsPreview(
        const [
          NewsChannel('duplicate', 'shop', NewsChannelKind.shop),
          NewsChannel('duplicate', 'news', NewsChannelKind.newsroom),
        ],
        (_, __) => true,
      ),
      throwsArgumentError,
    );
  });

  testWidgets('default GeoTalk discovery does not expose preview',
      (tester) async {
    await _workbench(tester, null);
    expect(find.text('投稿'), findsOneWidget);
    expect(find.text('官方新闻'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('actual GeoTalk discovery shows only published edition details',
      (tester) async {
    final grants = {'A'};
    final preview = _preview(grants);
    addTearDown(preview.dispose);
    expect(preview.submit(_draft(_a1, '甲社已审')), isTrue);
    expect(preview.submit(_draft(_a2, '甲社未审改稿')), isTrue);
    expect(preview.submit(_draft(_b1, '乙社投稿')), isTrue);
    expect(preview.submit(_draft(_sibling, '同社另频道未审')), isTrue);

    await _workbench(tester, preview);
    await tester.ensureVisible(find.text('官方新闻'));
    await _tap(tester, '官方新闻');
    expect(find.byType(OfficialNewsFeedPage), findsOneWidget);
    expect(find.text('暂无已发布新闻'), findsOneWidget);

    expect(preview.approve(_a1, 'reviewer'), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('甲社未审改稿'), findsNothing);
    expect(find.text('乙社投稿'), findsNothing);
    expect(find.text('同社另频道未审'), findsNothing);
    await _tap(tester, '甲社已审');
    expect(find.text('发布机构：甲新闻社'), findsOneWidget);
    expect(find.text('作者：投稿者'), findsOneWidget);
    expect(find.text('正文：甲社已审'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    grants.add('B');
    expect(preview.approve(_b1, 'reviewer'), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));
    await _tap(tester, '乙社投稿');
    expect(find.text('发布机构：乙新闻社'), findsOneWidget);
    expect(find.text('发布机构：甲新闻社'), findsNothing);
  });

  testWidgets(
      'official news, BP21 and Downtown stay independent on the same workbench',
      (tester) async {
    final news = _preview({'A'});
    final owner = ValueNotifier<String?>('owner');
    final now = DateTime.utc(2026, 12, 9);
    final public = AiKnowsPublicFeed(AiKnowsPublicObservation(
      now,
      [AiKnowsPublicSelection('story', 1, now.add(const Duration(hours: 1)))],
    ));
    final knows = AiKnowsPreview(
        owner: owner,
        chat: const [
          AiKnowsChatExample('owner', 'Private question', 'Private answer'),
        ],
        recommendations: const [
          AiKnowsRecommendation('story', 1, 'Public recommendation', 'Summary'),
        ],
        publicFeed: public);
    final district = DowntownPreview(const [
      DowntownRegion('district', 'District', 'district-editor'),
    ], 'district');
    addTearDown(news.dispose);
    addTearDown(owner.dispose);
    addTearDown(public.dispose);
    addTearDown(district.dispose);
    expect(
        district.submit(const DowntownEdition(
            'district', 'story', 1, 'Regional edition', 'Regional text')),
        isTrue);
    expect(district.approve('district', 'story', 1, 'district-editor'), isTrue);
    expect(news.submit(_draft(_a1, 'Official edition')), isTrue);
    expect(news.submit(_draft(_a2, 'Pending official revision')), isTrue);

    await _workbench(tester, news, knows: knows, downtown: district);
    await tester.ensureVisible(find.text('官方新闻'));
    await _tap(tester, '官方新闻');
    expect(find.text('暂无已发布新闻'), findsOneWidget);
    expect(find.text('Public recommendation'), findsNothing);
    expect(find.text('Regional edition'), findsNothing);
    expect(news.approve(_a1, 'reviewer'), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Official edition'), findsOneWidget);
    expect(find.text('Pending official revision'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('AI Knows'));
    await _tap(tester, 'AI Knows');
    expect(find.text('Private answer'), findsOneWidget);
    await _tap(tester, 'For you');
    expect(find.text('Public recommendation'), findsOneWidget);
    expect(find.text('Private answer'), findsNothing);
    expect(find.text('Official edition'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('街市'));
    await _tap(tester, '街市');
    expect(find.text('Regional edition'), findsOneWidget);
    expect(find.text('Official edition'), findsNothing);
    expect(find.text('Public recommendation'), findsNothing);
  });

  testWidgets('exact direct detail does not disclose a pending revision',
      (tester) async {
    final preview = _preview({'A'});
    addTearDown(preview.dispose);
    expect(preview.submit(_draft(_a1, '已审标题')), isTrue);
    expect(preview.submit(_draft(_a2, '未审标题')), isTrue);
    expect(preview.approve(_a1, 'reviewer'), isTrue);

    await tester.pumpWidget(MaterialApp(
      home: OfficialNewsEditionPage(preview: preview, editionKey: _a2),
    ));
    expect(find.text('此版本未公开'), findsOneWidget);
    expect(find.text('未审标题'), findsNothing);
    expect(find.text('正文：未审标题'), findsNothing);
    expect(find.text('已审标题'), findsNothing);
    expect(find.text('发布机构：甲新闻社'), findsNothing);
    expect(find.text('作者：投稿者'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
