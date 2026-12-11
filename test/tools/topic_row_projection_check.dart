import '../../lib/portals/geotalk/pages/topic_row_projection.dart';

void require(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void main() {
  const post = TopicFixtureEntry(id: 'x', title: 'Public', outline: 'A');
  const contact = TopicFixtureEntry(
    id: 'x',
    title: 'Contact',
    outline: 'B',
    sourceAuthorId: 'synthetic-author',
  );
  const other = TopicFixtureEntry(id: 'y', title: 'Other', outline: 'C');
  final same = distinctVisibleTopicRows([post, post, other]);
  require(same.length == 2 && identical(same.first, post), 'same object dedup');
  for (final input in [
    [post, contact, post, other],
    [contact, post, contact, other],
  ]) {
    final rows = distinctVisibleTopicRows(input);
    require(rows.length == 1 && identical(rows.single, other),
        'ambiguous visible ID must not select content by input order');
  }
  final filtered = distinctVisibleTopicRows(
      [contact, post, other].where((row) => !row.isContactReference));
  require(filtered.length == 2 && identical(filtered.first, post),
      'unavailable content must not change the visible result');
  final rows = distinctVisibleTopicRows([other, other, post]);
  require(identical(rows.first, other), 'unique rows retain input order');
  print(
      'PASS: distinct replay, ambiguous collision, order, and hidden isolation');
}
