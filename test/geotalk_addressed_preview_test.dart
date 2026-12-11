import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/pages/addressed_preview.dart';
import 'package:geochat_app/portals/geotalk/pages/topic_fixture.dart';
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

Future<void> _workbench(WidgetTester tester, AddressedPreview? fixture,
    {TopicFixture? topic,
    ValueNotifier<AddressedPreview?>? addressedSource}) async {
  final site = _Site();
  final portal = GeotalkPortal(
          addressedPreview: fixture,
          addressedPreviewSource: addressedSource,
          topicFixture: topic)
      .buildPortal(site);
  for (final page in portal.buildPages!(site)) {
    site.pages['@.page:${page.url}'] = page;
  }
  for (final path in [
    '/contacts',
    if (topic == null) '/discoveries',
    '/mines'
  ]) {
    site.pages['@.page:$path'] = LogicPage(
      title: path,
      url: path,
      buildPage: (_) => const SizedBox.shrink(),
    );
  }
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
}

AddressedPreview _fixture() => AddressedPreview(
      viewerId: 'demo:self',
      knownAccounts: const {'demo:stranger': '非联系人示例'},
      examples: const [
        AddressedExample('demo:stranger', 'demo:self', '陌生人来信样例'),
        AddressedExample('demo:self', 'demo:stranger', '给陌生人的样例'),
        AddressedExample('demo:stranger', 'demo:self-other', '无关账号正文'),
      ],
    );

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('real Chats page does not show the default-off entry',
      (tester) async {
    await _workbench(tester, null);
    expect(find.byKey(const Key('addressed-preview-entry')), findsNothing);
    expect(find.text('@你我他'), findsOneWidget);
    expect(find.text('地微运动'), findsOneWidget);
  });

  testWidgets('opens distinct inbox and exact participant message details',
      (tester) async {
    await _workbench(tester, _fixture());
    final entry = find.byKey(const Key('addressed-preview-entry'));
    await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('离线预览，不会发送消息'), findsOneWidget);
    expect(find.text('地微运动'), findsNothing);
    expect(find.text('无关账号正文'), findsNothing);
    expect(find.text('陌生人来信样例'), findsOneWidget);
    expect(find.text('给陌生人的样例'), findsOneWidget);
    await _tap(tester, '陌生人来信样例');
    expect(find.text('发件账号：demo:stranger'), findsOneWidget);
    expect(find.text('收件账号：demo:self'), findsOneWidget);
  });

  testWidgets('exact known non-contact ID only, editing clears prior match',
      (tester) async {
    await _workbench(tester, _fixture());
    final entry = find.byKey(const Key('addressed-preview-entry'));
    await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final account = find.byKey(const Key('addressed-account-id'));
    await tester.enterText(account, 'demo:stranger');
    await _tap(tester, '核对账号');
    expect(find.text('非联系人示例（demo:stranger）'), findsOneWidget);
    for (final wrong in ['demo:strange', 'demo:stranger ', 'Demo:stranger']) {
      await tester.enterText(account, wrong);
      await tester.pumpAndSettle();
      expect(find.text('非联系人示例（demo:stranger）'), findsNothing);
      await _tap(tester, '核对账号');
      expect(find.text('未找到这个确切账号'), findsOneWidget);
    }
    expect(find.text('发送'), findsNothing);
  });
  testWidgets('mute suppresses only synthetic notices, not inbox or dot',
      (tester) async {
    final preview = _fixture();
    await _workbench(tester, preview);
    await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('addressed-preview-entry'));
    final dot = find.byKey(const Key('addressed-unread-indicator'));
    Future<void> tapKey(String name) async {
      await tester.tap(find.byKey(Key(name)));
      await tester.pumpAndSettle();
    }

    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tapKey('addressed-settings');
    await tapKey('addressed-mute');
    expect(preview.muted, isTrue);
    const mutedMessage =
        AddressedExample('demo:stranger', 'demo:self', '静音来信样例');
    expect(preview.receiveFixture('receipt-1', mutedMessage), isTrue);
    expect(preview.receiveFixture('receipt-1', mutedMessage), isFalse);
    expect(
        preview.receiveFixture(
            'receipt-other',
            const AddressedExample(
                'demo:stranger', 'demo:self-other', '其他收件者')),
        isFalse);
    expect(preview.notificationPreviews, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('静音来信样例'), findsOneWidget);
    expect(find.text('其他收件者'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dot, findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tapKey('addressed-settings');
    await tapKey('addressed-mute');
    expect(preview.muted, isFalse);
    expect(preview.notificationPreviews, 0); // no retroactive notice
    expect(preview.receiveFixture('receipt-1', mutedMessage), isFalse);
    expect(
        preview.receiveFixture('receipt-2',
            const AddressedExample('demo:stranger', 'demo:self', '解除静音来信')),
        isTrue);
    expect(preview.notificationPreviews, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, '静音来信样例');
    expect(preview.hasUnread, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, '解除静音来信');
    expect(preview.hasUnread, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dot, findsNothing);
  });
  testWidgets('BP16 inbox shows and clears unread state by exact receipt',
      (tester) async {
    final preview = _fixture()..setMuted(true);
    const sameMessage =
        AddressedExample('demo:stranger', 'demo:self', '两次相同正文');
    expect(preview.receiveFixture('receipt-A', sameMessage), isTrue);
    expect(preview.receiveFixture('receipt-B', sameMessage), isTrue);
    expect(preview.receiveFixture('receipt-A', sameMessage), isFalse);
    expect(preview.notificationPreviews, 0);
    await _workbench(tester, preview);
    await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('addressed-preview-entry'));
    final dot = find.byKey(const Key('addressed-unread-indicator'));
    expect(dot, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final rowA = find.byKey(const ValueKey('addressed-receipt:receipt-A'));
    final rowB = find.byKey(const ValueKey('addressed-receipt:receipt-B'));
    Finder unreadWithin(Finder row) =>
        find.descendant(of: row, matching: find.text('未读'));
    expect(find.text('未读'), findsNWidgets(2));
    expect(unreadWithin(rowA), findsOneWidget);
    expect(unreadWithin(rowB), findsOneWidget);
    await tester.tap(rowA);
    await tester.pumpAndSettle();
    expect(find.text('两次相同正文'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(unreadWithin(rowA), findsNothing);
    expect(unreadWithin(rowB), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dot, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(unreadWithin(rowB), findsOneWidget);
    await tester.tap(rowB);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('未读'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(dot, findsNothing);
    expect(preview.notificationPreviews, 0);
  });

  for (final openSettings in [false, true]) {
    testWidgets(
        'BP16 fixture replacement retires open ${openSettings ? 'settings' : 'receipt'}',
        (tester) async {
      final previous = _fixture()..setMuted(true);
      final replacement = AddressedPreview(
        viewerId: 'demo:replacement',
        knownAccounts: const {'demo:stranger': '相同联系人新标签'},
        examples: const [],
      );
      addTearDown(previous.dispose);
      addTearDown(replacement.dispose);
      expect(
          previous.receiveFixture('reused-receipt',
              const AddressedExample('demo:stranger', 'demo:self', '旧正文')),
          isTrue);
      expect(
          replacement.receiveFixture(
              'reused-receipt',
              const AddressedExample(
                  'demo:stranger', 'demo:replacement', '新正文')),
          isTrue);

      final source = ValueNotifier<AddressedPreview?>(previous);
      addTearDown(source.dispose);
      await _workbench(tester, null, addressedSource: source);
      await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
      await tester.pumpAndSettle();
      final entry = find.byKey(const Key('addressed-preview-entry'));
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('addressed-account-id')), 'demo:stranger');
      await _tap(tester, '核对账号');
      expect(find.text('非联系人示例（demo:stranger）'), findsOneWidget);
      ValueChanged<bool>? staleMute;
      if (openSettings) {
        await tester.tap(find.byKey(const Key('addressed-settings')));
        await tester.pumpAndSettle();
        final toggle = tester
            .widget<SwitchListTile>(find.byKey(const Key('addressed-mute')));
        expect(toggle.value, isTrue);
        staleMute = toggle.onChanged;
      } else {
        await _tap(tester, '旧正文');
        expect(find.text('收件账号：demo:self'), findsOneWidget);
      }

      source.value = replacement;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('旧正文'), findsNothing);
      expect(find.byKey(const Key('addressed-mute')), findsNothing);
      expect(find.text('消息预览已切换，请从地微重新打开。'), findsOneWidget);
      expect(replacement.muted, isFalse);
      expect(replacement.isFixtureUnread('reused-receipt'), isTrue);
      if (openSettings) {
        // Even a rapid off -> original -> replacement sequence cannot reopen
        // old settings or make a callback captured from them actionable.
        source.value = null;
        source.value = previous;
        staleMute!(false);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('addressed-mute')), findsNothing);
        expect(previous.muted, isTrue);
        source.value = replacement;
        await tester.pumpAndSettle();
      }

      // Both the child and the old inbox are retired; never silently change
      // the identity under an already-open detail or settings control.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('消息预览已切换，请从地微重新打开。'), findsOneWidget);
      expect(find.byKey(const Key('addressed-account-id')), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
          find.byKey(const Key('addressed-unread-indicator')), findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('新正文'), findsOneWidget);
      expect(find.text('旧正文'), findsNothing);
      expect(find.text('相同联系人新标签（demo:stranger）'), findsNothing);
      expect(find.text('未读'), findsOneWidget);
      await _tap(tester, '新正文');
      expect(find.text('收件账号：demo:replacement'), findsOneWidget);
      expect(replacement.hasUnread, isFalse);
      expect(previous.hasUnread, openSettings);
      expect(previous.muted, isTrue);
      expect(replacement.notificationPreviews, 1);
    });
  }

  testWidgets('BP16 mute and known-account receipt do not confer BP17 access',
      (tester) async {
    final preview = _fixture();
    final decisions = FixtureContactDecisions(viewerId: 'demo:self');
    addTearDown(decisions.dispose);
    const author = 'demo:stranger';
    final pending = decisions.begin(author);
    final topic = TopicFixture(
      id: 'topic:addressed-isolation',
      label: '独立公开话题',
      contactDecision: decisions,
      entries: const [
        TopicFixtureEntry(id: 'public:1', title: '公开条目', outline: '公开正文'),
        TopicFixtureEntry(
          id: 'private:1',
          title: '联系人专属条目',
          outline: '联系人专属正文',
          sourceAuthorId: author,
        ),
      ],
    );
    await _workbench(tester, preview, topic: topic);
    await tester.dragFrom(const Offset(400, 490), const Offset(0, -450));
    await tester.pumpAndSettle();
    Future<void> tapKey(String name) async {
      await tester.tap(find.byKey(Key(name)));
      await tester.pumpAndSettle();
    }

    await tapKey('addressed-preview-entry');
    await tester.enterText(
        find.byKey(const Key('addressed-account-id')), author);
    await _tap(tester, '核对账号');
    expect(find.text('非联系人示例（demo:stranger）'), findsOneWidget);
    await tapKey('addressed-settings');
    await tapKey('addressed-mute');
    expect(preview.muted, isTrue);
    expect(
      preview.receiveFixture(
        'cross-preview-1',
        const AddressedExample(author, 'demo:self', '已静音独立来信'),
      ),
      isTrue,
    );
    expect(preview.hasUnread, isTrue);
    expect(preview.notificationPreviews, 0);
    expect(decisions.allows(author), isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('已静音独立来信'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('addressed-unread-indicator')), findsOneWidget);

    await tester.tap(find.descendant(
      of: find.byType(GeoBottomNavigationBar),
      matching: find.text('发现'),
    ));
    await tester.pumpAndSettle();
    await _tap(tester, '说说');
    expect(find.text('可见条目：0'), findsOneWidget);
    expect(find.text('联系人专属条目'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, '话题');
    await _tap(tester, '独立公开话题');
    expect(find.text('可见条目：1'), findsOneWidget);
    expect(find.text('联系人专属条目'), findsNothing);
    await _tap(tester, '公开条目');
    expect(find.text('公开正文'), findsOneWidget);
    expect(find.text('联系人专属正文'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Positive control: an independently accepted exact decision, not the
    // receipt, is the event that permits this fixture's contact-only row.
    expect(
      decisions.complete(
        pending,
        FixtureContactDecision.allowed,
        viewerId: 'demo:self',
        authorId: author,
      ),
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(find.text('联系人专属条目'), findsOneWidget);
    expect(find.text('可见条目：2'), findsOneWidget);
  });
}
