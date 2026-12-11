import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/ai_knows_preview.dart';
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

Future<void> _workbench(WidgetTester tester, AiKnowsPreview? fixture) async {
  final site = _Site();
  final portal = GeotalkPortal(aiKnowsPreview: fixture).buildPortal(site);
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

void main() {
  testWidgets('default Discoveries does not expose the experimental route',
      (tester) async {
    await _workbench(tester, null);
    expect(find.text('AI Knows'), findsNothing);
    expect(find.text('街市'), findsOneWidget);
  });

  testWidgets('For you detail closes access on withdrawal or exact expiry',
      (tester) async {
    final owner = ValueNotifier<String?>('first');
    final start = DateTime.utc(2026, 12, 9);
    final expiry = start.add(const Duration(minutes: 1));
    final first = AiKnowsPublicSelection('card', 1, expiry);
    final second = AiKnowsPublicSelection('card', 2, expiry);
    final feed = AiKnowsPublicFeed(AiKnowsPublicObservation(start, [first]));
    addTearDown(owner.dispose);
    addTearDown(feed.dispose);
    await _workbench(
        tester,
        AiKnowsPreview(
          owner: owner,
          chat: const [
            AiKnowsChatExample('first', 'My question', 'Private answer'),
          ],
          recommendations: const [
            AiKnowsRecommendation('card', 1, 'First edition', 'First summary'),
            AiKnowsRecommendation('card', 2, 'New edition', 'New summary'),
          ],
          publicFeed: feed,
        ));

    final entry = find.text('AI Knows');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First edition'));
    await tester.pumpAndSettle();
    expect(find.text('公开推荐详情'), findsOneWidget);
    expect(find.text('First summary'), findsOneWidget);
    expect(find.text('Private answer'), findsNothing);

    // A withdrawn selection must not be revived by a new snapshot before
    // the next frame. Reopening from the list requires an explicit new tap.
    expect(feed.observe(1, AiKnowsPublicObservation(start, [second])), isTrue);
    expect(feed.observe(2, AiKnowsPublicObservation(start, [first])), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('这条推荐已不可用'), findsOneWidget);
    expect(find.text('First summary'), findsNothing);
    expect(find.text('New summary'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('First edition'), findsOneWidget);
    await tester.tap(find.text('First edition'));
    await tester.pumpAndSettle();
    owner.value = null;
    await tester.pump();
    expect(find.text('First summary'), findsOneWidget);
    expect(feed.observe(3, AiKnowsPublicObservation(expiry, [first])), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('这条推荐已不可用'), findsOneWidget);
    expect(find.text('First summary'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('For you retires a detail withdrawn before its first frame',
      (tester) async {
    final owner = ValueNotifier<String?>(null);
    final now = DateTime.utc(2026, 12, 10);
    final selection =
        AiKnowsPublicSelection('card', 1, now.add(const Duration(minutes: 1)));
    final feed = AiKnowsPublicFeed(AiKnowsPublicObservation(now, [selection]));
    addTearDown(owner.dispose);
    addTearDown(feed.dispose);
    await _workbench(
        tester,
        AiKnowsPreview(
          owner: owner,
          chat: const [],
          recommendations: const [
            AiKnowsRecommendation('card', 1, 'Public edition', 'Public summary'),
          ],
          publicFeed: feed,
        ));
    final entry = find.text('AI Knows');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Public edition'));
    expect(feed.observe(1, AiKnowsPublicObservation(now, [])), isTrue);
    expect(feed.observe(2, AiKnowsPublicObservation(now, [selection])), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('这条推荐已不可用'), findsOneWidget);
    expect(find.text('Public summary'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Public edition'));
    await tester.pumpAndSettle();
    expect(find.text('Public summary'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'actual Discoveries keeps personal chat separate from public feed',
      (tester) async {
    final owner = ValueNotifier<String?>('first');
    final start = DateTime.utc(2026, 12, 9);
    final expiry = start.add(const Duration(seconds: 10));
    final edition1 = AiKnowsPublicSelection('card', 1, expiry);
    final edition2 = AiKnowsPublicSelection('card', 2, expiry);
    final feed = AiKnowsPublicFeed(AiKnowsPublicObservation(start, [edition1]));
    final preview = AiKnowsPreview(
      owner: owner,
      chat: const [
        AiKnowsChatExample('first', '我的私有提问', '第一位用户的答案'),
        AiKnowsChatExample('second', '另一位的私有提问', '第二位用户的答案'),
      ],
      recommendations: const [
        AiKnowsRecommendation('card', 1, '独立的公开推荐', '公开摘要'),
        AiKnowsRecommendation('card', 2, '未选中的修订', '修订摘要'),
        AiKnowsRecommendation('other', 1, '另一个公开草稿', '草稿摘要'),
        AiKnowsRecommendation('duplicate', 1, '重复一', '摘要'),
        AiKnowsRecommendation('duplicate', 1, '重复二', '摘要'),
      ],
      publicFeed: feed,
    );
    await _workbench(tester, preview);
    final entry = find.text('AI Knows');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('第一位用户的答案'), findsOneWidget);
    expect(find.text('第二位用户的答案'), findsNothing);
    expect(find.text('独立的公开推荐'), findsNothing);
    expect(find.byType(EditableText), findsNothing);

    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsOneWidget);
    expect(find.text('第一位用户的答案'), findsNothing);
    expect(find.text('第二位用户的答案'), findsNothing);

    expect(find.text('未选中的修订'), findsNothing);
    expect(find.text('另一个公开草稿'), findsNothing);
    feed.observe(
        1,
        AiKnowsPublicObservation(start, [
          edition1,
          AiKnowsPublicSelection('duplicate', 1, expiry),
        ]));
    await tester.pumpAndSettle();
    expect(find.text('重复一'), findsNothing);
    expect(find.text('重复二'), findsNothing);
    feed.observe(2, AiKnowsPublicObservation(start, [edition1, edition2]));
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsNothing);
    expect(find.text('未选中的修订'), findsNothing);
    feed.observe(3, AiKnowsPublicObservation(start, [edition2]));
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsNothing);
    expect(find.text('未选中的修订'), findsOneWidget);
    feed.observe(4, AiKnowsPublicObservation(start, const []));
    await tester.pumpAndSettle();
    expect(find.text('未选中的修订'), findsNothing);
    // The public view is detached during the stale host replay.
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(
        feed.observe(3, AiKnowsPublicObservation(start, [edition2])), isFalse);
    expect(
        feed.observe(4, AiKnowsPublicObservation(start, [edition2])), isFalse);
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(find.text('未选中的修订'), findsNothing);
    feed.observe(
        5,
        AiKnowsPublicObservation(
            expiry.subtract(const Duration(microseconds: 1)), [edition1]));
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsOneWidget);

    owner.value = null;
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsOneWidget);
    feed.observe(6, AiKnowsPublicObservation(expiry, [edition1]));
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsNothing);
    expect(
        feed.observe(5, AiKnowsPublicObservation(start, [edition1])), isFalse);
    // A later revision is allowed to publish, but may not rewind expiry.
    expect(
        feed.observe(7, AiKnowsPublicObservation(start, [edition1])), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('独立的公开推荐'), findsNothing);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('第一位用户的答案'), findsNothing);
    expect(find.text('第二位用户的答案'), findsNothing);

    owner.value = 'second';
    await tester.pumpAndSettle();
    expect(find.text('第二位用户的答案'), findsOneWidget);
    expect(find.text('第一位用户的答案'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    owner.dispose();
    feed.dispose();
  });
  testWidgets(
      'opt-in elapsed time expires the open public tab and catches up on resume',
      (tester) async {
    final owner = ValueNotifier<String?>('first');
    final wall = DateTime.utc(2026, 12, 9);
    const firstExpiry = Duration(seconds: 10);
    const secondExpiry = Duration(seconds: 40);
    final origin = tester.binding.clock.now();
    var unpumped = Duration.zero;
    Duration elapsed() =>
        tester.binding.clock.now().difference(origin) + unpumped;
    final first =
        AiKnowsPublicSelection('first-card', 1, wall.add(firstExpiry));
    final second =
        AiKnowsPublicSelection('second-card', 1, wall.add(secondExpiry));
    final feed = AiKnowsPublicFeed(
        AiKnowsPublicObservation(wall, [first, second]),
        elapsed: elapsed);
    final preview = AiKnowsPreview(
      owner: owner,
      chat: const [
        AiKnowsChatExample('first', 'My question', 'Private answer')
      ],
      recommendations: const [
        AiKnowsRecommendation('first-card', 1, 'First public item', 'Public'),
        AiKnowsRecommendation('second-card', 1, 'Second public item', 'Public'),
      ],
      publicFeed: feed,
    );
    await _workbench(tester, preview);
    final entry = find.text('AI Knows');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(find.text('First public item'), findsOneWidget);
    expect(find.text('Second public item'), findsOneWidget);
    await tester
        .pump(firstExpiry - elapsed() - const Duration(microseconds: 1));
    expect(find.text('First public item'), findsOneWidget);
    await tester.pump(const Duration(microseconds: 1));
    expect(find.text('First public item'), findsNothing);
    expect(find.text('Second public item'), findsOneWidget);
    expect(feed.observe(1, AiKnowsPublicObservation(wall, [second])), isTrue);
    expect(feed.observe(1, AiKnowsPublicObservation(wall, [first])), isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    unpumped = const Duration(minutes: 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Second public item'), findsNothing);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Private answer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    owner.dispose();
    feed.dispose();
  });
  testWidgets('Chat selects an exact provider within the current owner scope',
      (tester) async {
    final owner = ValueNotifier<String?>('one');
    final now = DateTime.utc(2026, 12, 10);
    final feed = AiKnowsPublicFeed(AiKnowsPublicObservation(now, [
      AiKnowsPublicSelection('public', 1, now.add(const Duration(minutes: 1))),
    ]));
    await _workbench(
        tester,
        AiKnowsPreview(
          owner: owner,
          providers: const [
            AiKnowsProvider('alpha', 'Model Alpha'),
            AiKnowsProvider('beta', 'Model Beta'),
            AiKnowsProvider('collision', 'Bad choice'),
            AiKnowsProvider('collision', 'Second bad choice'),
          ],
          chat: const [
            AiKnowsChatExample('one', 'Personal question', 'One alpha',
                providerId: 'alpha'),
            AiKnowsChatExample('one', 'Personal question', 'One beta',
                providerId: 'beta'),
            AiKnowsChatExample('one', 'Legacy question', 'No fallback'),
            AiKnowsChatExample('one', 'Ambiguous question', 'Bad answer',
                providerId: 'collision'),
            AiKnowsChatExample('two', 'Other question', 'Two alpha',
                providerId: 'alpha'),
          ],
          recommendations: const [
            AiKnowsRecommendation('public', 1, 'Separate public recommendation',
                'Public example'),
          ],
          publicFeed: feed,
        ));
    final entry = find.text('AI Knows');
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final alpha = find.byKey(const ValueKey('ai-knows-provider-alpha'));
    final beta = find.byKey(const ValueKey('ai-knows-provider-beta'));
    expect(alpha, findsOneWidget);
    expect(beta, findsOneWidget);
    expect(find.text('Bad choice'), findsNothing);
    expect(find.text('One alpha'), findsNothing);
    expect(find.text('No fallback'), findsNothing);
    await tester.tap(alpha);
    await tester.pumpAndSettle();
    expect(find.text('One alpha'), findsOneWidget);
    expect(find.text('One beta'), findsNothing);
    expect(find.text('Two alpha'), findsNothing);
    final formerTap = tester.widget<ChoiceChip>(alpha).onSelected!;
    owner.value = 'two';
    owner.value = 'one';
    formerTap(true);
    await tester.pumpAndSettle();
    expect(find.text('One alpha'), findsNothing);
    await tester.tap(beta);
    await tester.pumpAndSettle();
    expect(find.text('One beta'), findsOneWidget);
    expect(find.text('One alpha'), findsNothing);
    await tester.tap(find.text('For you'));
    await tester.pumpAndSettle();
    expect(find.text('Separate public recommendation'), findsOneWidget);
    expect(find.text('One beta'), findsNothing);
    owner.value = 'two';
    await tester.pumpAndSettle();
    expect(find.text('Separate public recommendation'), findsOneWidget);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Two alpha'), findsNothing);
    await tester.tap(alpha);
    await tester.pumpAndSettle();
    expect(find.text('Two alpha'), findsOneWidget);
    owner.value = null;
    await tester.pumpAndSettle();
    expect(alpha, findsNothing);
    expect(find.text('Two alpha'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    owner.dispose();
    feed.dispose();
  });
}
