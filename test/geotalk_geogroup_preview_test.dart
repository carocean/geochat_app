import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:framework/core_lib/_page.dart';
import 'package:framework/core_lib/_page_context.dart';
import 'package:framework/core_lib/_ultimate.dart';
import 'package:geochat_app/portals/geotalk/geotalk.dart';
import 'package:geochat_app/portals/geotalk/integrations/group_bill_preview.dart';
import 'package:geochat_app/portals/geotalk/pages/geogroup_preview.dart';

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

Future<void> _workbench(WidgetTester tester, GeoGroupPreview? fixture) async {
  final site = _Site();
  final portal = GeotalkPortal(geoGroupPreview: fixture).buildPortal(site);
  for (final page in portal.buildPages!(site)) {
    site.pages['@.page:${page.url}'] = page;
  }
  for (final path in ['/contacts', '/discoveries', '/mines']) {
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

const _entry = ValueKey('geogroup-preview');
const _path = 'station:fixture';
const _account = 'fixture:member';
const _reports = [
  NearbyGroupReport(_path, '距离恰好五公里的示例动态', 5000),
  NearbyGroupReport(_path, '超出范围的示例动态', 5000.1),
  NearbyGroupReport('other:fixture', '其他群示例动态', 0),
  NearbyGroupReport(_path, '无效距离的示例动态', double.nan),
  NearbyGroupReport(_path, '负距离的示例动态', -1),
];

GeoGroupPreview _preview({Duration Function()? elapsed}) => GeoGroupPreview(
      groupId: _path,
      accountId: _account,
      isMember: true,
      elapsedClock: elapsed,
      deliveries: [
        GroupDelivery(_path, '已送达本成员的群消息', [_account]),
        GroupDelivery(_path, '仅送达另一成员的群消息', ['fixture:other']),
        GroupDelivery('other:fixture', '其他群的群消息', [_account]),
      ],
    );

Future<void> _open(WidgetTester tester, GeoGroupPreview preview) async {
  await _workbench(tester, preview);
  final entry = find.byKey(_entry);
  await tester.ensureVisible(entry);
  await tester.pumpAndSettle();
  await tester.tap(entry);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('actual Chats leaves station sample and default route unchanged',
      (tester) async {
    await _workbench(tester, null);
    expect(find.text('福田火车站'), findsOneWidget);
    expect(find.byKey(_entry), findsNothing);
  });

  testWidgets('actual group route discloses only my selected fixture units',
      (tester) async {
    GroupBillExample bill(
            String id, String group, String label, Map<String, int> units) =>
        GroupBillExample(
          id: id,
          groupId: group,
          label: label,
          participantUnits: units,
        );
    final group = GeoGroupPreview(
      groupId: _path,
      accountId: _account,
      isMember: true,
      deliveries: const [],
      billExamples: [
        bill('ok', _path, '本群示例', {_account: 17, 'other': 92}),
        bill('ok', 'other-group', '另一群', {_account: 45}),
        bill('hidden', _path, '仅另一成员账单', {'other': 73}),
        bill('collision', _path, '冲突甲', {_account: 19}),
        bill('collision', _path, '冲突乙', {'other': 23}),
      ],
    );
    await _open(tester, group);
    expect(find.text('群账单（离线示例）'), findsOneWidget);
    expect(find.text('本群示例'), findsOneWidget);
    for (final hidden in ['另一群', '仅另一成员账单', '冲突甲', '冲突乙']) {
      expect(find.text(hidden), findsNothing);
    }
    const review = Key('group-bill-review');
    final first = group.billChoices.single;
    expect(find.byKey(review), findsNothing);
    await tester.tap(find.byKey(ObjectKey(first)));
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：17 个示例单位'), findsOneWidget);
    expect(find.textContaining('92'), findsNothing);
    expect(find.byType(EditableText), findsNothing);

    group.setLocationEvidence(Object(), reliable: true);
    expect(group.completeSurvey(group.beginSurvey()!, _reports), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(review), findsOneWidget);

    // Rotate twice before Flutter can paint. Old selected choice and callback
    // must not disclose units in the replacement projection.
    final stale = tester.widget<ListTile>(find.byKey(ObjectKey(first))).onTap!;
    group.setMember(false);
    group.setMember(true);
    stale();
    await tester.pumpAndSettle();
    expect(group.reviewBill(first), isNull);
    expect(find.byKey(review), findsNothing);
    await tester.tap(find.byKey(ObjectKey(group.billChoices.single)));
    await tester.pumpAndSettle();
    expect(find.byKey(review), findsOneWidget);
    group.setMember(false);
    await tester.pumpAndSettle();
    expect(find.text('当前不是群成员'), findsOneWidget);
    expect(find.text('本群示例'), findsNothing);
    expect(find.byKey(review), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    group.dispose();
  });

  testWidgets('bill refresh is one-use and resets only the live bill selection',
      (tester) async {
    final group = _preview();
    GroupBillExample bill(int units) => GroupBillExample(
          id: 'shared-fixture',
          groupId: _path,
          label: '分摊示例',
          participantUnits: {_account: units},
        );
    expect(group.completeBillRefresh(group.beginBillRefresh()!, [bill(5)]),
        isTrue);
    group.setLocationEvidence(Object(), reliable: true);
    expect(group.completeSurvey(group.beginSurvey()!, _reports), isTrue);
    await _open(tester, group);
    final oldChoice = group.billChoices.single;
    final oldRow = find.byKey(ObjectKey(oldChoice));
    await tester.tap(oldRow);
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：5 个示例单位'), findsOneWidget);
    final oldTap = tester.widget<ListTile>(oldRow).onTap!;

    final older = group.beginBillRefresh()!;
    final latest = group.beginBillRefresh()!;
    expect(group.completeBillRefresh(older, [bill(99)]), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：5 个示例单位'), findsOneWidget);

    expect(group.completeBillRefresh(latest, [bill(12)]), isTrue);
    expect(group.completeBillRefresh(latest, [bill(99)]), isFalse);
    oldTap();
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：5 个示例单位'), findsNothing);
    expect(find.byKey(const Key('group-bill-review')), findsNothing);
    expect(find.text('距离恰好五公里的示例动态'), findsOneWidget);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
    await tester.tap(find.byKey(ObjectKey(group.billChoices.single)));
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：12 个示例单位'), findsOneWidget);

    final revoked = group.beginBillRefresh()!;
    group.setMember(false);
    expect(group.beginBillRefresh(), isNull);
    group.setMember(true);
    expect(group.completeBillRefresh(revoked, [bill(99)]), isFalse);
    Iterable<GroupBillExample> swapWhileReading() sync* {
      expect(group.completeBillRefresh(group.beginBillRefresh()!, const []),
          isTrue);
      yield bill(99);
    }

    expect(
        group.completeBillRefresh(
            group.beginBillRefresh()!, swapWhileReading()),
        isFalse);
    await tester.pumpAndSettle();
    expect(find.text('分摊示例'), findsNothing);
    expect(find.byKey(const Key('group-bill-review')), findsNothing);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
    final afterClose = group.beginBillRefresh()!;
    await tester.pumpWidget(const SizedBox.shrink());
    group.dispose();
    expect(group.completeBillRefresh(afterClose, [bill(99)]), isFalse);
  });

  testWidgets('closing the group route retires its bill callbacks',
      (tester) async {
    final group = _preview();
    addTearDown(group.dispose);
    expect(
        group.completeBillRefresh(group.beginBillRefresh()!, [
          GroupBillExample(
            id: 'fixture-close',
            groupId: _path,
            label: '离线分摊测试',
            participantUnits: {_account: 7},
          ),
        ]),
        isTrue);
    await _open(tester, group);
    final choice = group.billChoices.single;
    final row = find.byKey(ObjectKey(choice));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：7 个示例单位'), findsOneWidget);
    final oldTap = tester.widget<ListTile>(row).onTap!;

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect(identical(group.billChoices.single, choice), isTrue);
    final entry = find.byKey(_entry);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    expect(oldTap, returnsNormally);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('group-bill-review')), findsNothing);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('我的分摊：7 个示例单位'), findsOneWidget);
  });

  testWidgets('a survey never resolves ordinary delivery recipients',
      (tester) async {
    final preview = _preview();
    await _open(tester, preview);
    expect(find.text('离线预览，不会发送消息'), findsOneWidget);
    expect(find.text('群账单（离线示例）'), findsNothing);
    expect(find.text('目前无法感应附近动态'), findsOneWidget);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
    expect(find.text('仅送达另一成员的群消息'), findsNothing);
    expect(find.text('其他群的群消息'), findsNothing);

    preview.setLocationEvidence(Object(), reliable: true);
    expect(preview.completeSurvey(preview.beginSurvey()!, _reports), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('距离恰好五公里的示例动态'), findsOneWidget);
    expect(find.text('超出范围的示例动态'), findsNothing);
    expect(find.text('其他群示例动态'), findsNothing);
    expect(find.text('无效距离的示例动态'), findsNothing);
    expect(find.text('负距离的示例动态'), findsNothing);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
    expect(find.text('仅送达另一成员的群消息'), findsNothing);
    expect(find.byType(EditableText), findsNothing);

    expect(preview.completeSurvey(preview.beginSurvey()!, const []), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('范围内没有动态'), findsOneWidget);
    expect(find.text('距离恰好五公里的示例动态'), findsNothing);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);

    final obscured = preview.beginSurvey()!;
    expect(preview.completeSurvey(obscured, null), isTrue);
    expect(preview.completeSurvey(obscured, _reports), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('目前无法感应附近动态'), findsOneWidget);
    expect(find.text('距离恰好五公里的示例动态'), findsNothing);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
  });

  testWidgets('revoked membership hides both sections and old nearby snapshots',
      (tester) async {
    final preview = _preview();
    preview.setLocationEvidence(Object(), reliable: true);
    expect(preview.completeSurvey(preview.beginSurvey()!, _reports), isTrue);
    await _open(tester, preview);
    expect(find.text('距离恰好五公里的示例动态'), findsOneWidget);

    final oldSurvey = preview.beginSurvey()!;
    preview.setMember(false);
    expect(preview.beginSurvey(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('当前不是群成员'), findsOneWidget);
    expect(find.text('距离恰好五公里的示例动态'), findsNothing);
    expect(find.text('已送达本成员的群消息'), findsNothing);
    expect(preview.deliveries, isEmpty);

    preview.setMember(true);
    preview.setLocationEvidence(Object(), reliable: true);
    expect(preview.completeSurvey(oldSurvey, _reports), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('目前无法感应附近动态'), findsOneWidget);
    expect(find.text('已送达本成员的群消息'), findsOneWidget);
    expect(preview.completeSurvey(preview.beginSurvey()!, _reports), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('距离恰好五公里的示例动态'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    preview.dispose();
  });
  testWidgets('resumed Chats rereads the absolute nearby deadline',
      (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var now = Duration.zero;
    final preview = _preview(elapsed: () => now);
    const nearby = '距离恰好五公里的示例动态';
    const group = '已送达本成员的群消息';
    preview.setLocationEvidence(Object(), reliable: true);
    expect(preview.completeSurvey(preview.beginSurvey()!, _reports), isTrue);
    final pending = preview.beginSurvey()!;

    try {
      await _open(tester, preview);
      expect(find.text(nearby), findsOneWidget);
      expect(find.text(group), findsOneWidget);

      // Losing focus alone must not invalidate a still-fresh survey.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = GeoGroupPreview.surveyLifetime - const Duration(milliseconds: 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text(nearby), findsOneWidget);

      // Simulate platform suspension: advance the injected elapsed time
      // without allowing the scheduled Dart timer to run. No host update.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = GeoGroupPreview.surveyLifetime;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(find.text(nearby), findsNothing);
      expect(find.text('目前无法感应附近动态'), findsOneWidget);
      expect(find.text(group), findsOneWidget);
      expect(find.text('仅送达另一成员的群消息'), findsNothing);
      expect(preview.completeSurvey(pending, _reports), isFalse);
      expect(preview.completeSurvey(preview.beginSurvey()!, _reports), isTrue);
      await tester.pump();
      expect(find.text(nearby), findsOneWidget);
      expect(find.text(group), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      preview.dispose();
    }
  });

  testWidgets('late location callbacks cannot extend or rebind presence',
      (tester) async {
    var now = Duration.zero;
    final preview = _preview(elapsed: () => now);
    const rangeText = '距离恰好五公里的示例动态';
    const groupText = '已送达本成员的群消息';
    await _open(tester, preview);
    final firstBinding = Object(), secondBinding = Object();
    preview.setLocationEvidence(firstBinding, reliable: true);
    final priorLocation = preview.beginSurvey()!;
    preview.setLocationEvidence(secondBinding, reliable: true);
    expect(preview.completeSurvey(priorLocation, _reports), isFalse);
    final superseded = preview.beginSurvey()!;
    final accepted = preview.beginSurvey()!;
    expect(preview.completeSurvey(superseded, _reports), isFalse);
    now = const Duration(seconds: 29);
    expect(preview.completeSurvey(accepted, _reports), isTrue);
    expect(preview.completeSurvey(accepted, _reports), isFalse);
    await tester.pump();
    expect(find.text(rangeText), findsOneWidget);
    expect(find.text(groupText), findsOneWidget);

    now += const Duration(milliseconds: 999);
    await tester.pump(const Duration(milliseconds: 999));
    expect(find.text(rangeText), findsOneWidget);
    now += const Duration(milliseconds: 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text(rangeText), findsNothing);
    expect(find.text('目前无法感应附近动态'), findsOneWidget);
    expect(find.text(groupText), findsOneWidget);

    final withdrawn = preview.beginSurvey()!;
    preview.setLocationEvidence(secondBinding, reliable: false);
    expect(preview.beginSurvey(), isNull);
    // Even reuse of a host location identity after loss cannot revive a lease.
    preview.setLocationEvidence(secondBinding, reliable: true);
    expect(preview.completeSurvey(withdrawn, _reports), isFalse);
    final delayed = preview.beginSurvey()!;
    now += GeoGroupPreview.surveyLifetime;
    expect(preview.completeSurvey(delayed, _reports), isFalse);
    final usable = preview.beginSurvey()!;
    expect(preview.completeSurvey(usable, _reports), isTrue);
    await tester.pump();
    expect(find.text(rangeText), findsOneWidget);
    preview.setLocationEvidence(secondBinding, reliable: false);
    await tester.pump();
    expect(find.text(rangeText), findsNothing);
    expect(find.text(groupText), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    preview.dispose();
  });
}
