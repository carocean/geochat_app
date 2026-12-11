# GeoTalk Official News acceptance preview (1.2.0)

[GeoChat BP v4.3.1, page 22](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-22)
describes an Official News destination and sends submissions to official
broadcasts for review by their own news organizations. The adjacent examples
for Downtown (page 18) and ordinary broadcasts (page 13) do not grant newsroom
authority.

This offline slice is **off by default**. Only a caller that explicitly
injects an `OfficialNewsPreview` into `GeotalkPortal` sees the `官方新闻` row in the
existing GeoTalk Discoveries tab. This is not the completed BP World layout.
The existing generic `投稿` row is unchanged. The injected preview remains
owned by its caller, which must dispose it when done. Test publishers and
stories are fictional; the normal app creates none.

## Edition boundaries

- A channel's kind and publisher come from the fixture host's indexed channel
  registry. Only an exact registered newsroom channel can receive a submission.
- Submission snapshots are immutable and keyed by story, target channel and
  submitted revision. A retry cannot overwrite the earlier snapshot.
- Approval checks current fixture review authority for that exact channel and
  revision, and repeat approval creates no new feed entry. A sibling channel
  from the same publisher does not inherit approval.
- The public feed and detail page read from the same published-edition index.
  Pending exact lookups show a generic unavailable result, without exposing
  a title, author, publisher or body from either the draft or an older edition.
- New submissions do not themselves change which archived editions are visible.
  A separately injected publisher policy may withdraw an exact published
  edition. Losing reviewer authority is not withdrawal. A retired edition
  cannot be reopened by retrying approval, and an open detail clears without
  falling back to other revisions. Before navigating, the feed rechecks that
  its route is current and the selected edition is still the exact published
  item. A tap captured before withdrawal or while the feed is already covered
  cannot open an obsolete or duplicate detail. There is no withdrawal or
  edit-policy UI.

The app has no new public deep-link registration, production reviewer identity,
composer, persistence, external feeds, location filtering, ranking, or third-party
publication. A future Nearby view must select only from eligible published news,
not convert other broadcasts into news. The fixture review callback is local
test policy, not a substitute for server authentication or authorization.

## Reproduce

Use Flutter 3.16.9 / Dart 3.2.6 and the checked-in lockfile. With the matching
Pub cache available:

```sh
dart pub get --offline --enforce-lockfile
flutter test --no-pub test/geotalk_official_news_preview_test.dart
```

The widget tests exercise the real configured GeoTalk Workbench and Discoveries
tab, with unrelated tabs stubbed; they also exercise direct exact lookup
through the same detail widget. They make no external request and do not test a
native build, production account, or editor workflow.

On the consolidated workbench, Downtown, AI Knows and Official News use
separately injected sources. An approval, owner switch, geographic context or
recommendation on one route does not publish to another, even with the same
story ID. No publisher endpoint, credentials or submission UI is installed.
