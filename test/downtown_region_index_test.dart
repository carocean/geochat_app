import 'package:flutter_test/flutter_test.dart';
import 'package:geochat_app/portals/geotalk/pages/downtown_preview.dart';

void main() {
  test('approval order, exact revision, and region isolation remain observable',
      () {
    final p = DowntownPreview(const [
      DowntownRegion('a', 'A', 'ra'),
      DowntownRegion('b', 'B', 'rb'),
    ], 'a');
    addTearDown(p.dispose);
    const first = DowntownEdition('a', 'p', 1, 'A1', '');
    const second = DowntownEdition('a', 'p', 2, 'A2', '');
    const peer = DowntownEdition('b', 'p', 1, 'B1', '');
    var notices = 0;
    p.addListener(() => notices++);
    final viewedA = p.feed('a');
    expect(viewedA, isEmpty);
    expect(p.feed('a'), same(viewedA));
    for (final edition in [first, second, peer]) {
      expect(p.submit(edition), isTrue);
    }
    expect(p.approve('a', 'p', 2, 'rb'), isFalse);
    expect(p.approve('a', 'p', 2, 'ra'), isTrue);
    expect(p.approve('b', 'p', 1, 'rb'), isTrue);
    expect(p.published('a', 'p', 1), isNull);
    expect(p.approve('a', 'p', 1, 'ra'), isTrue);
    expect(p.approve('a', 'p', 2, 'ra'), isTrue);
    expect(notices, 3);
    expect(viewedA, orderedEquals([second, first]));
    expect(viewedA[0], same(second));
    expect(p.feed('a'), same(viewedA));
    expect(() => viewedA.add(peer), throwsUnsupportedError);
    expect(() => viewedA[0] = peer, throwsUnsupportedError);
    expect(p.feed('b'), orderedEquals([peer]));
    expect(p.feed('unknown'), isEmpty);
    expect(p.published('a', 'p', 1), same(first));
    expect(p.published('b', 'p', 2), isNull);
  });

  test('synthetic region reads return identical counts and order under scale',
      () {
    // Vary only the number of unrelated approved regions. The target result,
    // query, warmup, samples, and running process remain the same.
    for (final districts in [20, 200, 800]) {
      const editionsPerDistrict = 64;
      final regions = List.generate(districts,
          (i) => DowntownRegion('r$i', 'District $i', 'reviewer-$i'));
      final p = DowntownPreview(regions, 'r0');
      for (var j = editionsPerDistrict - 1; j >= 0; j--) {
        for (final r in regions) {
          final post = 'p$j';
          if (!p.submit(DowntownEdition(r.id, post, 1, post, '')) ||
              !p.approve(r.id, post, 1, r.broadcasterId)) {
            fail('Fixture setup failed');
          }
        }
      }
      final selected = regions.last.id;
      final expected = List.generate(
          editionsPerDistrict, (i) => 'p${editionsPerDistrict - 1 - i}');
      expect(p.feed(selected).map((e) => e.postId), orderedEquals(expected));

      int trial(int repetitions) {
        var digest = 0;
        for (var k = 0; k < repetitions; k++) {
          final entries = p.feed(selected).toList();
          digest += entries.length * 3 + entries.first.postId.codeUnitAt(1);
        }
        return digest;
      }

      expect(trial(300), 300 * (editionsPerDistrict * 3 + 54));
      final measurements = <int>[];
      for (var k = 0; k < 7; k++) {
        final watch = Stopwatch()..start();
        final digest = trial(300);
        watch.stop();
        measurements.add(watch.elapsedMicroseconds);
        expect(digest, 300 * (editionsPerDistrict * 3 + 54));
      }
      measurements.sort();
      print(
          'feed-bench regions=$districts total=${districts * editionsPerDistrict} '
          'selected=$editionsPerDistrict reads=300 '
          'median_us=${measurements[3]} samples_us=$measurements');
      p.dispose();
    }
  });
}
