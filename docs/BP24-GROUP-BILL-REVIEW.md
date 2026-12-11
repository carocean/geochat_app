# BP24 synthetic group-bill review (1.2.0)

The [GeoChat BP, page 24](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-24)
places shared consumption bills in group chat. The GeoTalk workbench can show an
opt-in, read-only review inside the BP15 geographic group page when its injected
group fixture includes synthetic bill records. Tap a visible bill to see only
the current member's allocation in fictional units. It is not a currency
engine, invoice, wallet, or payment flow.

A host constructs a new projection for its current group and viewer, or
supplies no membership. Only unambiguous records from that exact group which
include that viewer's allocation can be reviewed. A selection is local to the
exact projection and does not survive host replacement, even with the same
fixture. The review exposes only a fictional unit count for the current viewer;
no participant list or balances are surfaced. Host assertions in this fixture
are not production identity, membership, or authorization. Revoke and
re-grant membership to clear any selection even when both updates occur
before the next frame. Location survey updates are independent of bill access.

An injected host can refresh just the fictional bill snapshot. Call
`beginBillRefresh()` **before** requesting the examples and carry the exact
ticket into `completeBillRefresh(ticket, examples)`. Only the newest ticket
issued by this group view during the current membership is accepted, once.
Revocation, group-view disposal and a newer request invalidate pending
tickets. An accepted empty list removes the bill section; a rejected
completion leaves the current view untouched. Every accepted refresh clears
any old selection, including when the bill IDs and labels are unchanged.
Ordinary deliveries and location survey state are retained. This is an
in-memory fixture interface, not a network loader or production freshness
claim; the host controls when to ask for the next snapshot.

No platform calls, payment request, settlement, payment links, collection,
saving, transfer, personal information or real amount input is wired in.
Do not pass real records. The default app is unchanged.

## Verify

From the repository root with Dart 3.2.6:

```sh
dart tools/check_group_bill_preview.dart
flutter test --no-pub test/geotalk_geogroup_preview_test.dart
```

This test covers inter-group IDs, exact selection lifetime, withdrawn
membership, the viewer's own allocation, malformed and ambiguous records.
The Flutter test opens the actual GeoTalk workbench's group page, verifies that
other groups and other members' records are not shown, and exercises stale
taps, membership loss, independent location updates, out-of-order bill refreshes,
and an empty replacement snapshot. It does not use
payment or network services.

### Repeated reads of the same snapshot

Only the choice list is memoized. The first access creates an unmodifiable
list; later reads return that same list. A new projection still owns entirely
new choice handles. Filtering, fixture order and duplicate rejection are
unchanged. This trades retaining one list for avoiding repeated full copies;
it does not cache between group membership views.

```sh
dart tools/check_group_bill_preview.dart --expect-cached
dart compile exe tools/bench_group_bill_preview.dart -o /tmp/geochat-bp24-bench
/tmp/geochat-bp24-bench
```

For comparison, copy the benchmark source into the same `tools/` path in a
clean checkout of the previous snapshot and compile it with the same SDK.
The benchmark runs 10 warmups and 25 samples, reports medians in microseconds
and keeps fixture construction outside the timed block. In three alternating
Linux x64 Dart 3.2.6 AOT runs per revision, over 105,600 synthetic rows and
19,200 visible choices, the three medians for 100 repeated choice reads
were 57.7–69.4 ms before and 0.011–0.013 ms after. Projection plus first access
was 26.7–34.5 ms before and 30.7–38.7 ms after. The latter overlaps and did
not show a speedup; this change targets repeated reads of a fixed view, not
construction. The benchmark does not measure Flutter, memory usage, or a
real group. The checker also tests large fixtures in both orders and rejects
a repeated-copy implementation when invoked with `--expect-cached`.

### Closing and reopening the group route (1.2.0)

A bill tap belongs to the open group route and the fixture that built the
row. Closing that route retires its captured taps, even when the same live
fixture remains attached to Chats. A new route opens without a selected
bill; only a tap on its current row can show the member's example units.
The group workbench regression exercises a retained tap after closing and
reopening the real preview route, then verifies a fresh tap still works.
This does not affect group messages or the nearby survey.
