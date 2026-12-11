import '../lib/portals/geotalk/integrations/group_bill_preview.dart';

void check(bool condition, String reason) {
  if (!condition) throw StateError(reason);
}

GroupBillExample bill(String id, String group, Map<String, int> units) =>
    GroupBillExample(
      id: id,
      groupId: group,
      label: 'Synthetic $id',
      participantUnits: units,
    );

void main(List<String> args) {
  final shares = {'viewer-a': 3, 'viewer-b': 11};
  final dinner = bill('dinner', 'group-a', shares);
  shares['viewer-a'] = 999;
  final examples = [
    dinner,
    bill('dinner', 'group-b', {'viewer-a': 12}),
    bill('unrelated', 'group-a', {'viewer-b': 7}),
    bill('malformed', 'group-a', {'viewer-a': 1, 'viewer-b': 0}),
    bill('duplicate', 'group-a', {'viewer-a': 7}),
    bill('duplicate', 'group-a', {'viewer-b': 8}),
  ];

  GroupBillPreview view({
    String group = 'group-a',
    String viewer = 'viewer-a',
    bool member = true,
  }) =>
      GroupBillPreview(
        groupId: group,
        viewerId: viewer,
        isMember: member,
        examples: examples,
      );

  final first = view();
  final choice = first.choices.single;
  if (args.contains('--expect-cached')) {
    check(identical(first.choices, first.choices),
        'immutable choices were rebuilt on access');
  }
  final review = first.review(choice);
  check(choice.label == 'Synthetic dinner', 'wrong group or fixture');
  check(review?.viewerUnits == 3, 'wrong or mutated viewer allocation');

  final refreshed = view();
  check(refreshed.review(choice) == null, 'choice reused after refresh');
  check(refreshed.review(refreshed.choices.single)?.viewerUnits == 3,
      'cannot explicitly review the new view');

  final otherViewer = view(viewer: 'viewer-b');
  check(otherViewer.review(choice) == null, 'foreign viewer choice accepted');
  final otherDinner = otherViewer.choices
      .firstWhere((item) => item.label == 'Synthetic dinner');
  check(otherViewer.review(otherDinner)?.viewerUnits == 11,
      'viewer swap did not change visible allocation');

  final otherGroup = view(group: 'group-b');
  check(otherGroup.review(choice) == null, 'foreign group choice accepted');
  check(otherGroup.review(otherGroup.choices.single)?.viewerUnits == 12,
      'same bill ID in a different group was conflated');

  final withdrawn = view(member: false);
  check(withdrawn.choices.isEmpty && withdrawn.review(choice) == null,
      'withdrawn member can still see a bill');
  check(view(viewer: '').choices.isEmpty, 'missing viewer not rejected');
  check(view(group: '').choices.isEmpty, 'missing group not rejected');
  check(view(viewer: 'viewer-c').choices.isEmpty, 'nonparticipant sees a bill');
  final reordered = GroupBillPreview(
    groupId: 'group-a',
    viewerId: 'viewer-a',
    isMember: true,
    examples: examples.reversed,
  );
  check(reordered.choices.single.label == choice.label,
      'reverse order chose a duplicate');
  var immutable = false;
  try {
    first.choices.clear();
  } on UnsupportedError {
    immutable = true;
  }
  check(immutable && first.choices.single == choice,
      'choice list could be mutated');
  final large = <GroupBillExample>[];
  final expected = <String, int>{};
  for (var i = 0; i < 12000; ++i) {
    final id = 'large-$i';
    large.add(bill(id, 'group-b', {'viewer-a': 900}));
    if (i % 4 == 0) {
      large.add(bill(id, 'group-a', {'viewer-b': 12}));
    } else {
      large.add(bill(id, 'group-a', {'viewer-a': i + 1, 'viewer-b': 12}));
      if (i % 4 == 1) {
        expected['Synthetic $id'] = i + 1;
      }
    }
    if (i % 4 == 2) {
      large.add(bill(id, 'group-a', {'viewer-b': 0}));
      large.add(bill(id, 'group-a', {'viewer-a': 54}));
    }
    if (i % 4 == 3) {
      large.add(bill(id, 'group-a', {'viewer-a': 17}));
    }
  }
  for (final ordered in [large, large.reversed]) {
    final snapshot = GroupBillPreview(
      groupId: 'group-a',
      viewerId: 'viewer-a',
      isMember: true,
      examples: ordered,
    );
    check(
        snapshot.choices.length == expected.length, 'wrong large result size');
    final names = ordered == large
        ? expected.keys.toList()
        : expected.keys.toList().reversed.toList();
    final options = snapshot.choices;
    for (var i = 0; i < names.length; ++i) {
      final item = options[i];
      check(item.label == names[i], 'choice order changed at $i');
      check(snapshot.review(item)?.viewerUnits == expected[names[i]],
          'viewer units changed at $i');
    }
  }
  print('BP24 synthetic scope, current selection, and own units passed');
}
