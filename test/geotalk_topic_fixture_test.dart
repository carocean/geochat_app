import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/topic_fixture.dart';
import 'package:geochat_app/portals/geotalk/pages/official_news_preview.dart';
import 'package:geochat_app/portals/geotalk/parts/bottom_navigation_bar.dart';

const _label = '车站出行';
const _id = 'topic:station:01';
const _viewer = 'viewer:1';
const _author = 'contact:1';
const _public = TopicFixtureEntry(
  id: 'post:1',
  title: '公开话题帖',
  outline: '公开简介',
);
const _hidden = TopicFixtureEntry(
  id: 'moments:1',
  title: '仅联系人可见的标题',
  outline: '仅联系人可见的简介',
  sourceAuthorId: _author,
);
const _unpublished = TopicFixtureEntry(
  id: 'post:2',
  title: '未发布的标题',
  outline: '未发布的简介',
  published: false,
);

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

Future<void> _workbench(WidgetTester tester, TopicFixture? fixture,
    {OfficialNewsPreview? news}) async {
  final site = _Site();
  final portal = GeotalkPortal(topicFixture: fixture, officialNewsPreview: news)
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

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

RouteSettings _topicRoute(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.byKey(const Key('topic-row-count'))))!
        .settings;

List<String> _rows(WidgetTester tester) => tester
    .widgetList<ListTile>(find.byType(ListTile))
    .map((row) => (row.key! as ValueKey<String>).value)
    .toList();

String? _count(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('topic-row-count'))).data;

TopicFixture _fixture(
  FixtureContactDecisions decision,
  List<TopicFixtureEntry> entries,
) =>
    TopicFixture(
      id: _id,
      label: _label,
      entries: entries,
      contactDecision: decision,
    );

bool _settle(
  FixtureContactDecisions decisions,
  FixtureContactRequest request,
  FixtureContactDecision result, {
  String viewer = _viewer,
  String author = _author,
}) =>
    decisions.complete(request, result, viewerId: viewer, authorId: author);

FixtureContactDecisions _decisions(FixtureContactDecision initial) {
  final decisions = FixtureContactDecisions(viewerId: _viewer);
  _settle(decisions, decisions.begin(_author), initial);
  return decisions;
}

void main() {
  testWidgets('Broadcast and Discoveries keep exact topic and group scope',
      (tester) async {
    const groupId = 'group:station';
    const broadcast = TopicFixtureEntry(
      id: 'source-local:1',
      title: '公开广播条目',
      outline: '广播正文',
      source: TopicFixtureSource.broadcast,
      topicId: _id,
    );
    const group = TopicFixtureEntry(
      id: 'source-local:1',
      title: '封闭群条目',
      outline: '封闭群正文',
      source: TopicFixtureSource.groupChat,
      sourceGroupId: groupId,
      topicId: _id,
    );
    const nearMatch = TopicFixtureEntry(
      id: 'source-local:2',
      title: '近似话题条目',
      outline: '近似正文',
      source: TopicFixtureSource.broadcast,
      topicId: '$_id:near-match',
    );
    final contacts = _decisions(FixtureContactDecision.allowed);
    final membership = ValueNotifier<Set<String>>({'group:unrelated'});
    addTearDown(contacts.dispose);
    addTearDown(membership.dispose);
    await _workbench(
      tester,
      TopicFixture(
        id: _id,
        label: _label,
        entries: const [group, nearMatch, broadcast],
        contactDecision: contacts,
        groupMembership: membership,
      ),
    );
    await _tap(tester, '话题');
    await _tap(tester, _label);
    final fromDiscoveries = _topicRoute(tester);
    expect(fromDiscoveries.arguments, _id);
    expect(_count(tester), '可见条目：1');
    expect(find.text(broadcast.title), findsOneWidget);
    expect(find.text(group.title), findsNothing);
    expect(find.text(nearMatch.title), findsNothing);
    await _back(tester);
    await _back(tester);

    await _tap(tester, '广播话题预览');
    expect(find.text(broadcast.title), findsOneWidget);
    expect(find.text(nearMatch.title), findsNothing);
    await _tap(tester, '#$_label');
    expect(_topicRoute(tester).name, fromDiscoveries.name);
    expect(_topicRoute(tester).arguments, _id);
    expect(_count(tester), '可见条目：1');

    membership.value = {groupId};
    await tester.pumpAndSettle();
    expect(_count(tester), '可见条目：2');
    expect(find.text(broadcast.title), findsOneWidget);
    expect(find.text(group.title), findsOneWidget);
    expect(find.text(nearMatch.title), findsNothing);
    await _tap(tester, group.title);
    expect(find.text(group.outline), findsOneWidget);
    membership.value = {};
    await tester.pumpAndSettle();
    expect(find.text(group.title), findsNothing);
    expect(find.text(group.outline), findsNothing);
    await _back(tester);
    expect(_count(tester), '可见条目：1');
    expect(find.text(group.title), findsNothing);
    expect(find.text(broadcast.title), findsOneWidget);
    await _tap(tester, broadcast.title);
    expect(find.text(broadcast.outline), findsOneWidget);
  });

  testWidgets('both real workbench paths lead to the identical stable topic ID',
      (tester) async {
    final decision = _decisions(FixtureContactDecision.allowed);
    addTearDown(decision.dispose);
    await _workbench(
        tester,
        _fixture(
          decision,
          [_public, _public, _hidden, _hidden, _unpublished],
        ));
    await _tap(tester, '话题');
    await _tap(tester, _label);
    final fromDiscovery = _topicRoute(tester);
    expect(fromDiscovery.arguments, _id);
    expect(_rows(tester), ['topic-row:post:1', 'topic-row:moments:1']);
    expect(_count(tester), '可见条目：2');
    expect(find.text(_unpublished.title), findsNothing);

    await _back(tester);
    await _back(tester);
    await _tapTab(tester, '通讯录');
    await _tapTab(tester, '发现');
    await _tap(tester, '说说');
    expect(_rows(tester), ['topic-row:moments:1']);
    expect(find.text(_hidden.outline), findsOneWidget);
    await _tap(tester, '#$_label');
    final fromTag = _topicRoute(tester);
    expect(fromTag.arguments, fromDiscovery.arguments);
    expect(fromTag.name, fromDiscovery.name);
    expect(_rows(tester), ['topic-row:post:1', 'topic-row:moments:1']);
  });

  testWidgets('a hidden source does not change rendered IDs, count, or text',
      (tester) async {
    final decision = _decisions(FixtureContactDecision.denied);
    addTearDown(decision.dispose);
    await _workbench(tester, _fixture(decision, [_public]));
    await _tap(tester, '话题');
    await _tap(tester, _label);
    final withoutHidden = _rows(tester);
    final countWithout = _count(tester);
    expect(withoutHidden, ['topic-row:post:1']);
    expect(countWithout, '可见条目：1');

    await _workbench(
        tester, _fixture(decision, [_hidden, _public, _unpublished]));
    await _tap(tester, '话题');
    await _tap(tester, _label);
    expect(_rows(tester), withoutHidden);
    expect(_count(tester), countWithout);
    expect(find.text(_hidden.title), findsNothing);
    expect(find.text(_hidden.outline), findsNothing);
    await _back(tester);
    await _back(tester);
    await _tap(tester, '说说');
    expect(_rows(tester), isEmpty);
    expect(_count(tester), '可见条目：0');
    expect(find.text('#$_label'), findsNothing);
  });

  testWidgets('revocation rechecks an open topic, preview and retained link',
      (tester) async {
    final decision = _decisions(FixtureContactDecision.allowed);
    addTearDown(decision.dispose);
    final fixture = _fixture(decision, [_public, _hidden]);
    await _workbench(tester, fixture);
    await _tap(tester, '说说');
    await _tap(tester, '#$_label');
    final retained = _topicRoute(tester);
    _settle(decision, decision.begin(_author), FixtureContactDecision.denied);
    await tester.pumpAndSettle();
    expect(_rows(tester), ['topic-row:post:1']);
    expect(_count(tester), '可见条目：1');
    expect(find.text(_hidden.title), findsNothing);
    await _back(tester);
    expect(_rows(tester), isEmpty);
    expect(find.text(_hidden.outline), findsNothing);
    expect(find.text('#$_label'), findsNothing);

    decision.begin(_author);
    expect(retained.arguments, fixture.id);
    final previewContext =
        tester.element(find.byKey(const Key('topic-row-count')));
    fixture.openTopic(previewContext, 'unknown-topic');
    await tester.pumpAndSettle();
    expect(_rows(tester), isEmpty);
    fixture.openTopic(previewContext, retained.arguments! as String);
    await tester.pumpAndSettle();
    expect(_topicRoute(tester).name, retained.name);
    expect(_rows(tester), ['topic-row:post:1']);
    expect(_count(tester), '可见条目：1');
  });

  testWidgets('late contact allow cannot restore retained Moments access',
      (tester) async {
    final decision = _decisions(FixtureContactDecision.allowed);
    addTearDown(decision.dispose);
    await _workbench(tester, _fixture(decision, [_public, _hidden]));

    await _tap(tester, '说说');
    await _tap(tester, '#$_label');
    final retained = _topicRoute(tester);
    await _tap(tester, _hidden.title);
    expect(find.text(_hidden.outline), findsOneWidget);

    final old = decision.begin(_author);
    final denial = decision.begin(_author);
    await tester.pumpAndSettle();
    expect(find.text(_hidden.title), findsNothing);
    expect(find.text(_hidden.outline), findsNothing);
    expect(_settle(decision, denial, FixtureContactDecision.denied), isTrue);
    final acceptedOld = _settle(decision, old, FixtureContactDecision.allowed);
    await tester.pumpAndSettle();
    expect(find.text(_hidden.title), findsNothing);
    expect(find.text(_hidden.outline), findsNothing);
    expect(acceptedOld, isFalse);

    await _back(tester);
    expect(_topicRoute(tester).arguments, retained.arguments);
    expect(_rows(tester), ['topic-row:post:1']);
    expect(_count(tester), '可见条目：1');
    await _tap(tester, _public.title);
    expect(find.text(_public.outline), findsOneWidget);
    await _back(tester);
    await _back(tester);
    expect(_rows(tester), isEmpty);
    expect(_count(tester), '可见条目：0');
    await _back(tester);
    await _tap(tester, '话题');
    await _tap(tester, _label);
    expect(_topicRoute(tester).name, retained.name);
    expect(_rows(tester), ['topic-row:post:1']);

    final fresh = decision.begin(_author);
    expect(
        _settle(decision, fresh, FixtureContactDecision.allowed,
            viewer: 'viewer:2'),
        isFalse);
    expect(
        _settle(decision, fresh, FixtureContactDecision.allowed,
            author: 'contact:2'),
        isFalse);
    final unrelated = decision.begin('contact:2');
    expect(
        _settle(decision, unrelated, FixtureContactDecision.allowed,
            author: 'contact:2'),
        isTrue);
    await tester.pumpAndSettle();
    expect(_rows(tester), ['topic-row:post:1']);
    expect(_settle(decision, fresh, FixtureContactDecision.allowed), isTrue);
    await tester.pumpAndSettle();
    expect(_count(tester), '可见条目：2');
    expect(_rows(tester), ['topic-row:post:1', 'topic-row:moments:1']);
    expect(_settle(decision, fresh, FixtureContactDecision.denied), isFalse);
  });

  testWidgets('same stable ID in newsroom never becomes a topic row',
      (tester) async {
    final decision = _decisions(FixtureContactDecision.denied);
    addTearDown(decision.dispose);
    const channel = NewsChannel('room', 'publisher', NewsChannelKind.newsroom);
    const edition = NewsEditionKey('post:1', 'room', 1);
    final news = OfficialNewsPreview([channel], (_, __) => true,
        mayWithdraw: (_, __) => true);
    addTearDown(news.dispose);
    expect(
        news.submit(const NewsDraftRevision(
            key: edition, title: '新闻稿', body: '独立新闻正文', author: '记者')),
        isTrue);
    expect(news.approve(edition, 'reviewer'), isTrue);
    await _workbench(tester, _fixture(decision, [_public, _hidden]),
        news: news);
    await _tap(tester, '官方新闻');
    expect(find.text('新闻稿'), findsOneWidget);
    expect(find.text(_public.title), findsNothing);
    await _back(tester);
    await _tap(tester, '话题');
    await _tap(tester, _label);
    expect(_rows(tester), ['topic-row:post:1']);
    expect(find.text('新闻稿'), findsNothing);
    expect(news.withdraw(edition, 'publisher'), isTrue);
    await tester.pumpAndSettle();
    expect(_rows(tester), ['topic-row:post:1']);
  });

  testWidgets('default workbench does not enable the offline fixture',
      (tester) async {
    await _workbench(tester, null);
    await _tap(tester, '话题');
    expect(find.byKey(const Key('topic-row-count')), findsNothing);
    expect(find.text(_label), findsNothing);
    await _tap(tester, '说说');
    expect(find.byType(BackButton), findsNothing);
  });
}
