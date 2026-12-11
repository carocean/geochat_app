# BP21 AI Knows preview (1.2.0)

[GeoChat BP v4.3.1, page 21](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-21) positions AI Knows as an AIGC service across multiple model providers. The slide artwork shows separate Chat and For you views; the transcript alone does not capture all the screen text.

This opt-in slice adds an offline, read-only route in the real GeoTalk Discoveries tab. The Chat examples are scoped to the host's current synthetic owner, with no private fallback when the scope is withdrawn. For you consumes only a separately supplied public fixture; private conversations do not appear there or become recommendations. The default portal does not install the route. BP15 geographic groups, Downtown, and the separately versioned Summon preview remain independent.

The offline host supplies one atomic public observation with an observation time and selected card ID/revision pairs. Only an unambiguous exact match is shown, and only while the observation time is strictly before the selection's expiry. A fresh observation can withdraw a card without touching the separate Chat scope. An already-open For you tab rebuilds when observations arrive. The fixture does not authenticate a publisher or enforce an authoritative time source. Its offline sequence and optional elapsed-time rules are described below.

The injection is an in-process test fixture, not an authentication decision. It has no composer, inference, provider credentials, publication, persistence, location tracking, personalization, or production data source.

With the pinned Flutter 3.16.9 dependencies already cached:

```sh
dart pub get --offline --enforce-lockfile
flutter test --no-pub test/geotalk_ai_knows_preview_test.dart
```

The offline host feeds complete public snapshots through `AiKnowsPublicFeed`
with a strictly increasing sequence (initial snapshot: zero). Older or repeated
snapshots are ignored even while the tab is hidden. A newer snapshot may replace
the selected set (including a withdrawal), but its time cannot rewind past the
previously observed high-water mark. A new, explicitly selected unexpired edition
can still appear. This ordering is in-memory for one trusted feed only; it is
not publisher authentication or persisted revocation.


An opt-in offline host may inject a monotonic elapsed-time function into
`AiKnowsPublicFeed`. The feed starts from the trusted initial observation;
it schedules only the next pending expiry and catches up on route entry and
app resume. Timing alone cannot select, publish, or withdraw any new edition,
and does not consume the sequence reserved for host snapshots. Omission of
this function preserves the host-observation-only behavior. The clock and
public timer never consult the owner or private Chat. These are offline fixture
checks, not mobile background scheduling or provider validation.

## Offline alternate model routes

The [BP21 transcript](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-21) calls for adapting to multiple model providers. The preview can
now inject named synthetic model routes and provider-tagged owner examples.
With routes supplied, Chat starts without a selection; choosing one displays
only examples for that exact route and current owner. No example is used as a
fallback, including an untagged example or one for an ambiguous route ID.
An owner change or withdrawal clears the selection, even if the previous
owner returns before the next frame. The existing fixture with no routes
continues to show only its untagged examples. This adds no model requests,
network, API keys, composer, geographic ranking or publishing. The public
For you fixture does not read the selected private route.

## Public recommendation detail (1.2.0)

In GeoTalk → Discoveries → AI Knows → For you, tap a shown recommendation
to read the exact selected edition. Private Chat and owner changes do not
affect the detail. If the feed withdraws, replaces, or expires that edition,
the open view shows that it is unavailable. Its contents do not reappear,
even if withdrawal and reselection both occur between the tap and the
detail route’s first frame or between two later frames. Return to the list
and tap the edition again. A replacement does not silently substitute
for the opened edition. This remains a read-only offline widget fixture,
not a production feed, inference request, or new publication mechanism.
