# Downtown region review preview (1.1.0)

[GeoChat BP v4.3.1, page 18](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-18)
places Downtown posts in an administrative region, reviewed by its designated
official broadcast. Readers can browse a different administrative region
without visiting it. The artwork distinguishes this from general nearby
World activity. This preview implements the offline reading and review
boundary, not the map, district hierarchy, sensing, or live operations.

An explicitly injected `DowntownPreview` activates the existing Discoveries
→ Downtown (街市) row. The selected synthetic region determines which reviewed
editions appear, and detail lookup uses that exact region, post, and revision.
Neither approval in another region nor approval of another revision makes an
edition visible. Pending submissions and existing regions are fixture data;
viewers have no posting or reviewer controls. The exact revision scheme and
in-memory storage are preview design choices, not additional BP claims.

The initial feed follows the fixture's current region. A manual choice overrides
that feed only for this route; subsequent region observations neither switch it
nor retarget an open article. **查看当前地区** (View current region) clears that
override and shows the latest observed region. An observation supplies a known
catalog ID; this is a replay input, not geolocation. Unknown IDs are rejected.
Neither observation nor browsing transfers approval among regions. Route-local
override lifetime and the return action are preview interaction decisions.

Production defaults are unchanged. There are no network requests, accounts,
real authority assertions, coordinates, district lookup, geofences, messaging,
or app persistence. Synthetic broadcaster IDs in this fixture are not an
authentication mechanism. A real implementation must enforce review and access
on its backend and define supersession or withdrawal rules independently.

Verification with Flutter 3.16.9 and the locked dependencies:

```sh
flutter test --no-pub test/geotalk_downtown_preview_test.dart
```

The widget tests use the real GeoTalk portal, workbench, and Discoveries entry
with unrelated tabs stubbed. They separately exercise the default-off
entrance, region switching and designated review, exact detail lookup, and
an observation crossing while the reader browses another district's edition.
They verify follow mode first, then assert manual selection is sticky until
the reader explicitly returns to the current district.

## Region-local feed work (1.1.0)

Each administrative region keeps its own insertion-ordered approval set. A
read traverses the selected region's approved editions only, in approval
order, and cannot modify the set. Exact-edition detail still checks the
selected region's approval. Unknown regions return an empty feed. This does
not change review authority or the existing full list rendering.

The same synthetic fixture was run on the immediately preceding tree
(`1a0f6a6`) and the candidate with Flutter 3.16.9:

```sh
flutter test --no-pub test/downtown_region_index_test.dart \
  test/geotalk_downtown_preview_test.dart
```

Each sample materializes the same selected 64-edition feed 300 times; the
test warms it for 300 reads and reports the median of seven samples. Setup,
rendering, network, and review are outside timing. In one cloud run, 20, 200,
and 800 synthetic regions (1,280, 12,800, and 51,200 total approvals) measured
respectively 4.08, 34.84, and 154.92 ms per sample before indexing versus
0.91, 0.17, and 1.42 ms after. Absolute results vary by process and load;
this is evidence for narrower selection, not an end-to-end responsiveness,
device, or memory claim. Assertions check identical counts and ordered
editions, not timing. The widget suite tests the existing opt-in
Discoveries → Downtown entry.

## Build cards on demand (1.1.0)

The lazy-card change retained the existing region and approval order. The scrollable now constructs cards only as requested by
the viewport and its cache. Each card is keyed to its immutable edition;
its detail route holds the selected region, post and revision. Approving a
new revision does not retarget the open older article. After going back,
readers can explicitly open either approved revision. The preview still
does not define replacement or withdrawal rules.

With the real Discoveries → Downtown widget fixture, 201 synthetic approvals
required 201 title reads on initial entry before this change and 14 after
`ListView.builder` (the test counts calls at tile construction, not merely
mounted widgets). The test then scrolls to the last old card, opens its exact
edition, approves a replacement revision after rejecting a wrong reviewer,
and checks that the original stays open until the reader intentionally
chooses the new revision. These counts apply to the fixed synthetic
viewport, not startup time, rendering FPS, persistence or GPS. The
next step below eliminates the remaining copy of the selected feed.

## Read selected editions by index (1.1.0)

The list builder no longer creates a selected-region snapshot on each build.
A region exposes one read-only view of its append-only approval order, so
offscreen approval entries need not be read while building visible cards.
An additional reference per approved edition, in an ordered list, trades
persistent storage for avoiding repeated snapshots. An identity set retains
exact approval validation and prevents duplicate appends; a duplicate review
does not notify listeners. A captured view observes later approvals but cannot
mutate them.

Run the same two tests above. A test drives the real Discoveries → Downtown
route with 1,024 selected-region approvals and counts source entries visited
by an instrumented list. It checks initial entry, a rebuild caused by a
different region's valid approval, and navigation to the exact edition.
Initial source entries visited fell from 1,024 to 14; the candidate also
visited 14 on the unrelated approval's rebuild.
The counts are work units in a fixed fixture, not process memory, frame
time, or device performance. This does not add revocation, pagination,
persistence, backend authorization, or geolocation.

## Scope feed refreshes to the displayed district (1.1.0)

The feed listens to preview changes but only refreshes when the selected
district changes or that district gains a newly approved edition. A pinned
district ignores a fixture location change and an approval elsewhere, without
re-reading visible cards. The limited check relies on the preview's append-only
approval list; a future editable or revocable feed would need a revision marker,
not just the list length. This change does not affect the separate article view.

The existing widget harness pins 1,024 approved entries in one district,
approves an entry in another district, and counts selected-entry reads before
and after that event. It also checks same-district approval, that pinned
browsing survives an observation, and that restarting follow mode reads the
latest observed district. These are synthetic viewport measurements, not
device render timing, GPS, or a live backend test.

## Keep scroll local to the displayed district (1.2.0)

Switching districts, either from the district selector or by following the
fixture's current region, starts at the first approved item. Appending an
approval to the district already on screen preserves the reader's scroll
position. The real Discoveries → Downtown widget test exercises both paths
with two synthetic feeds. This is not a saved bookmark, location sensing, or
a change to regional review.


## Ordering in-flight fixture observations (1.2.0)

A replay host starting an asynchronous district lookup can reserve its
identity with `beginRegionObservation()` and return it to
`observeRegion(id, request: token)`. Only the latest token from the same
fixture can complete, at most once. An unknown district consumes that
completion without changing the selected location. An ordinary valid direct
observation supersedes any pending lookup, including when it confirms the
same district. Manual browsing and already-open editions remain independent
of observed location. This process-local rule does not implement real
location acquisition or persistent history.
