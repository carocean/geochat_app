import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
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

class _CountedFeed extends ListBase<DowntownEdition> {
  final List<DowntownEdition> entries;
  _CountedFeed(this.entries);
  int reads = 0;
  @override
  int get length => entries.length;
  @override
  set length(int value) => throw UnsupportedError('read-only fixture');
  @override
  DowntownEdition operator [](int index) {
    reads++;
    return entries[index];
  }

  @override
  void operator []=(int index, DowntownEdition value) =>
      throw UnsupportedError('read-only fixture');
}

class _InstrumentedPreview extends DowntownPreview {
  late final _CountedFeed counted;
  _InstrumentedPreview()
      : super(const [
          DowntownRegion('a', '甲区', 'ra'),
          DowntownRegion('b', '乙区', 'rb'),
        ], 'a');

  void watch() {
    counted = _CountedFeed(super.feed('a'));
  }

  @override
  List<DowntownEdition> feed(String regionId) =>
      regionId == 'a' ? counted : super.feed(regionId);
}

Future<void> _workbench(WidgetTester tester, DowntownPreview? fixture) async {
  final site = _Site();
  final portal = GeotalkPortal(downtownPreview: fixture).buildPortal(site);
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

DowntownPreview fixture() => DowntownPreview(
    const [DowntownRegion('a', '甲区', 'ra'), DowntownRegion('b', '乙区', 'rb')],
    'a');
const a1 = DowntownEdition('a', 'post', 1, '甲已审', '甲正文');
const a2 = DowntownEdition('a', 'post', 2, '甲待审', '甲待审正文');
const b1 = DowntownEdition('b', 'post', 1, '乙投稿', '乙正文');

// Count the titles read by the actual widget builder, not how many children
// are mounted by the viewport. ListView(children:) can prebuild unmounted tiles.
class _CountedTitleEdition extends DowntownEdition {
  final VoidCallback onTitleRead;

  _CountedTitleEdition(int index, this.onTitleRead)
      : super('a', 'buried-$index', 1, '文章 $index', '正文 $index');

  @override
  String get title {
    onTitleRead();
    return super.title;
  }
}

void main() {
  testWidgets('in-flight district results never roll back the actual feed',
      (t) async {
    final p = fixture();
    addTearDown(p.dispose);
    for (final edition in [a1, b1]) {
      expect(p.submit(edition), isTrue);
      expect(
          p.approve(edition.regionId, edition.postId, edition.revision,
              'r${edition.regionId}'),
          isTrue);
    }
    await _workbench(t, p);
    await _tap(t, '街市');

    final older = p.beginRegionObservation();
    final latest = p.beginRegionObservation();
    bool complete(String id, Object request) =>
        p.observeRegion(id, request: request);
    expect(complete('b', latest), isTrue);
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);
    final acceptedOlder = complete('a', older);
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);
    expect(find.text('甲已审'), findsNothing);
    expect(acceptedOlder, isFalse);
    expect(complete('a', latest), isFalse);

    // A direct correction is newer, even when it confirms the same district.
    final delayed = p.beginRegionObservation();
    expect(p.observeRegion('b'), isTrue);
    expect(complete('a', delayed), isFalse);
    final unknown = p.beginRegionObservation();
    expect(complete('unknown', unknown), isFalse);
    expect(complete('a', unknown), isFalse);
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);

    // The accepted location still changes under a manual pin. Following
    // again shows the independently accepted location, not the stale one.
    await t.tap(find.byKey(const Key('downtown-region')));
    await t.pumpAndSettle();
    await _tap(t, '甲区');
    final underPin = p.beginRegionObservation();
    expect(complete('b', underPin), isTrue);
    await t.pumpAndSettle();
    expect(find.text('甲已审'), findsOneWidget);
    await t.tap(find.byKey(const Key('downtown-follow-region')));
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);
  });

  testWidgets('Downtown resets scroll on a district change, not approvals',
      (t) async {
    final p = fixture();
    addTearDown(p.dispose);
    void add(String region, int i) {
      final post = '$region-post-$i';
      expect(
          p.submit(DowntownEdition(region, post, 1, '$region row $i', 'body')),
          isTrue);
      expect(p.approve(region, post, 1, 'r$region'), isTrue);
    }

    for (var i = 0; i < 100; i++) {
      add('a', i);
      add('b', i);
    }
    await _workbench(t, p);
    await _tap(t, '街市');
    double offset() => t
        .state<ScrollableState>(
          find.descendant(
              of: find.byType(ListView), matching: find.byType(Scrollable)),
        )
        .position
        .pixels;
    await t.scrollUntilVisible(find.text('a row 60'), 400, maxScrolls: 20);
    await t.pumpAndSettle();
    final beforeApproval = offset();
    expect(beforeApproval, greaterThan(1000));
    add('a', 100);
    await t.pumpAndSettle();
    expect(offset(), beforeApproval);

    expect(p.observeRegion('b'), isTrue);
    await t.pumpAndSettle();
    expect(offset(), 0);
    expect(find.text('b row 0'), findsOneWidget);
    expect(find.text('a row 60'), findsNothing);

    await t.scrollUntilVisible(find.text('b row 60'), 400, maxScrolls: 20);
    await t.pumpAndSettle();
    expect(offset(), greaterThan(1000));
    await t.tap(find.byKey(const Key('downtown-region')));
    await t.pumpAndSettle();
    await _tap(t, '甲区');
    expect(offset(), 0);
    expect(find.text('a row 0'), findsOneWidget);
  });

  testWidgets('Discoveries keeps Downtown preview off by default', (t) async {
    await _workbench(t, null);
    await _tap(t, '街市');
    expect(find.byType(DowntownFeedPage), findsNothing);
  });
  testWidgets(
      'actual Downtown region selection preserves exact edition approval',
      (t) async {
    final p = fixture();
    addTearDown(p.dispose);
    for (final edition in [a1, a2, b1]) {
      expect(p.submit(edition), isTrue);
    }
    expect(p.submit(a1), isFalse);
    expect(p.approve('a', 'post', 3, 'ra'), isFalse);
    expect(p.approve('a', 'post', 2, 'rb'), isFalse);
    expect(p.approve('a', 'post', 1, 'ra'), isTrue);
    await _workbench(t, p);
    await _tap(t, '街市');
    expect(find.byType(DowntownFeedPage), findsOneWidget);
    expect(find.text('甲待审'), findsNothing);
    await _tap(t, '甲已审');
    expect(find.text('甲正文'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('downtown-region')));
    await t.pumpAndSettle();
    await _tap(t, '乙区');
    expect(find.text('本区暂无已审动态'), findsOneWidget);
    expect(find.text('甲已审'), findsNothing);
    expect(find.text('乙投稿'), findsNothing);
    expect(p.approve('b', 'post', 1, 'ra'), isFalse);
    expect(p.approve('b', 'post', 1, 'rb'), isTrue);
    await t.pumpAndSettle();
    await _tap(t, '乙投稿');
    expect(find.text('乙正文'), findsOneWidget);
    expect(find.text('甲正文'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets(
      'manual Downtown browsing and open detail survive fixture boundaries',
      (t) async {
    final p = DowntownPreview(const [
      DowntownRegion('a', '甲区', 'ra'),
      DowntownRegion('b', '乙区', 'rb'),
      DowntownRegion('c', '丙区', 'rc'),
    ], 'a');
    addTearDown(p.dispose);
    const c1 = DowntownEdition('c', 'post', 1, '丙已审', '丙正文');
    const c2 = DowntownEdition('c', 'post', 2, '丙待审', '丙待审正文');
    for (final edition in [a1, b1, c1, c2]) {
      expect(p.submit(edition), isTrue);
    }
    expect(p.approve('a', 'post', 1, 'ra'), isTrue);
    expect(p.approve('b', 'post', 1, 'rb'), isTrue);
    expect(p.approve('c', 'post', 1, 'rc'), isTrue);
    await _workbench(t, p);
    await _tap(t, '街市');
    expect(find.text('甲已审'), findsOneWidget);

    // Positive control: the unpinned feed follows an observation.
    expect(p.observeRegion('b'), isTrue);
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);
    expect(find.text('甲已审'), findsNothing);
    expect(p.observeRegion('not-catalogued'), isFalse);
    await t.pumpAndSettle();
    expect(find.text('乙投稿'), findsOneWidget);

    await t.tap(find.byKey(const Key('downtown-region')));
    await t.pumpAndSettle();
    await _tap(t, '甲区');
    expect(find.text('甲已审'), findsOneWidget);
    await _tap(t, '甲已审');
    expect(find.text('甲正文'), findsOneWidget);

    expect(p.observeRegion('c'), isTrue);
    expect(p.approve('c', 'post', 2, 'ra'), isFalse);
    await t.pumpAndSettle();
    expect(find.text('甲正文'), findsOneWidget);
    expect(find.text('丙正文'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('甲已审'), findsOneWidget);
    expect(find.text('丙已审'), findsNothing);

    await _tap(t, '查看当前地区');
    expect(find.text('丙已审'), findsOneWidget);
    expect(find.text('丙待审'), findsNothing);
    expect(find.text('甲已审'), findsNothing);
    expect(find.byKey(const Key('downtown-follow-region')), findsNothing);
    await _tap(t, '丙已审');
    expect(find.text('丙正文'), findsOneWidget);
    expect(find.text('甲正文'), findsNothing);
  });
  testWidgets('pending edition direct detail does not disclose different scope',
      (t) async {
    final p = fixture();
    addTearDown(p.dispose);
    for (final edition in [a1, a2, b1]) {
      p.submit(edition);
    }
    p.approve('a', 'post', 1, 'ra');
    for (final requested in [a2, b1]) {
      await t.pumpWidget(MaterialApp(
          home: DowntownEditionPage(
              preview: p,
              regionId: requested.regionId,
              postId: requested.postId,
              revision: requested.revision)));
      expect(find.text('此地区的该版本未公开'), findsOneWidget);
      expect(find.text(requested.body), findsNothing);
      expect(find.text(a1.body), findsNothing);
    }
  });

  testWidgets(
      'Downtown first paint builds only viewport cards and keeps an open edition exact',
      (t) async {
    final p = fixture();
    addTearDown(p.dispose);
    var titleReads = 0;
    for (var i = 0; i < 201; i++) {
      expect(p.submit(_CountedTitleEdition(i, () => titleReads++)), isTrue);
      expect(p.approve('a', 'buried-$i', 1, 'ra'), isTrue);
    }
    await _workbench(t, p);
    await _tap(t, '街市');
    expect(find.text('文章 0'), findsOneWidget);
    final firstPaintReads = titleReads;
    print('downtown-first-paint title_reads=$firstPaintReads total=201');
    expect(firstPaintReads, inInclusiveRange(1, 50));
    expect(find.text('文章 200'), findsNothing);
    await t.scrollUntilVisible(find.text('文章 200'), 650, maxScrolls: 32);
    await t.pumpAndSettle();
    await _tap(t, '文章 200');
    expect(find.text('正文 200'), findsOneWidget);

    const update = DowntownEdition('a', 'buried-200', 2, '远端修订', '修订正文');
    expect(p.submit(update), isTrue);
    expect(p.approve('a', 'buried-200', 2, 'rb'), isFalse);
    expect(p.approve('a', 'buried-200', 2, 'ra'), isTrue);
    await t.pumpAndSettle();
    expect(find.text('正文 200'), findsOneWidget);
    expect(find.text('修订正文'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('远端修订'), 250, maxScrolls: 8);
    await t.pumpAndSettle();
    await _tap(t, '远端修订');
    expect(find.text('修订正文'), findsOneWidget);
    expect(find.text('正文 200'), findsNothing);
  });
  testWidgets('Downtown reads only viewport entries from the selected feed',
      (t) async {
    final p = _InstrumentedPreview();
    addTearDown(p.dispose);
    const entries = 1024;
    for (var i = 0; i < entries; i++) {
      expect(
          p.submit(DowntownEdition('a', 'a-$i', 1, '甲动态 $i', '正文 $i')), isTrue);
      expect(p.approve('a', 'a-$i', 1, 'ra'), isTrue);
    }
    p.watch();
    await _workbench(t, p);
    await _tap(t, '街市');
    expect(find.text('甲动态 0'), findsOneWidget);
    expect(find.text('甲动态 1023'), findsNothing);
    final firstRead = p.counted.reads;
    print('downtown-entry-reads first=$firstRead approved=$entries');
    expect(firstRead, inInclusiveRange(1, 50));

    // Pin the existing feed without changing the selected region.
    await t.tap(find.byKey(const Key('downtown-region')));
    await t.pumpAndSettle();
    await t.tap(find.text('甲区').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('downtown-follow-region')), findsOneWidget);
    final pinnedRead = p.counted.reads;

    // An off-region approval must not re-read even the visible entries.
    const peer = DowntownEdition('b', 'b-1', 1, '乙动态', '乙正文');
    expect(p.submit(peer), isTrue);
    expect(p.approve('b', 'b-1', 1, 'rb'), isTrue);
    await t.pumpAndSettle();
    final rebuildRead = p.counted.reads - pinnedRead;
    print('downtown-entry-reads rebuild=$rebuildRead approved=$entries');
    expect(rebuildRead, 0);
    expect(find.text('乙动态'), findsNothing);
    expect(p.observeRegion('b'), isTrue);
    await t.pumpAndSettle();
    expect(p.counted.reads, pinnedRead);
    expect(find.text('乙动态'), findsNothing);

    // A new approval for the visible region must still refresh itemCount
    // and the route, even though this specific edition is offscreen initially.
    const active = DowntownEdition('a', 'a-extra', 1, '甲追加', '甲追加正文');
    expect(p.submit(active), isTrue);
    expect(p.approve('a', 'a-extra', 1, 'ra'), isTrue);
    await t.pumpAndSettle();
    final activeRead = p.counted.reads - pinnedRead;
    print('downtown-entry-reads active=$activeRead approved=${entries + 1}');
    expect(activeRead, inInclusiveRange(1, 50));
    expect(find.text('甲追加'), findsNothing);

    await _tap(t, '甲动态 0');
    expect(find.text('正文 0'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await _tap(t, '查看当前地区');
    expect(find.text('乙动态'), findsOneWidget);
    expect(find.text('甲动态 0'), findsNothing);
    expect(p.observeRegion('a'), isTrue);
    await t.pumpAndSettle();
    expect(find.text('甲动态 0'), findsOneWidget);
    expect(find.text('乙动态'), findsNothing);
  });
}
