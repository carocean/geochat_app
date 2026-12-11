import '../lib/portals/geotalk/integrations/group_bill_preview.dart';

var witness = 0;

void main() {
  const groups = 48000;
  final fixtures = <GroupBillExample>[];
  for (var i = 0; i < groups; ++i) {
    final id = 'fixture-$i';
    GroupBillExample row(String group, Map<String, int> units) =>
        GroupBillExample(
            id: id, groupId: group, label: id, participantUnits: units);
    fixtures.add(row('elsewhere', {'viewer': 1}));
    fixtures.add(row('group', {i.isEven ? 'viewer' : 'other': 1}));
    if (i % 5 == 0) fixtures.add(row('group', {'other': 1}));
  }
  GroupBillPreview build() => GroupBillPreview(
      groupId: 'group', viewerId: 'viewer', isMember: true, examples: fixtures);
  final fixed = build();
  if (fixed.choices.length != 19200) throw StateError('incorrect projection');
  final construction = <int>[], repeated = <int>[];
  for (var i = 0; i < 35; ++i) {
    final clock = Stopwatch()..start();
    final preview = build();
    final choices = preview.choices;
    clock.stop();
    if (i >= 10) construction.add(clock.elapsedMicroseconds);
    witness += preview.review(choices.last)!.viewerUnits;
    clock
      ..reset()
      ..start();
    for (var j = 0; j < 100; ++j) {
      final current = fixed.choices;
      witness += fixed.review(current[j])!.viewerUnits;
    }
    clock.stop();
    if (i >= 10) repeated.add(clock.elapsedMicroseconds);
  }
  int median(List<int> values) => (values..sort())[values.length ~/ 2];
  print('fixtures=${fixtures.length} visible=${fixed.choices.length} '
      'projection_us=${median(construction)} '
      'choices_100_us=${median(repeated)} witness=$witness');
}
