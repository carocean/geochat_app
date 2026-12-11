# AIWatch café companion preview (1.2.0)

[GeoChat BP20][geo] assigns the phone a companion role with generated
interfaces and screen previews. [AIWatch BP7][watch] describes requesting
text or reading café conversation instead of audio. This fixture covers the
explicit **read** choice only. It does not treat seating, presence, or reading
as authorizing composition, audio, or a contact relationship.

The shipped app registers no `geochat.aiwatch.cafe-fixture.v1` service.
For offline verification, install an `AiWatchCafeHost` on a test GeoTalk site
and supply a synthetic venue/session scope. Install the host's
`routeObserver` in the same Navigator's observer list; the fixture remains
hidden without that binding, so transient route covers retire the session.
The Messages tab offers the
read-only control; explicitly opening it yields the host's opaque route handle.
Feed that handle and an absolute deadline in the host's monotonic time
(`host.moment`) to `offer`. The short deadline originates at fixture production
and is not refreshed at delivery. Do not reconstruct a route from names.
A fixture snapshot contains exactly:

- producer `aiwatch-fixture` and schema `geo.aiwatch.cafe.read.v1`;
- the active fixture venue and session, plus an increasing positive sequence;
- one to five short, plain-text lines, with no extra action fields.

A reused sequence, wrong producer/schema/scope, extra input capability,
expired deadline, or deadline more than 15 seconds away is rejected without
changing the display. A newer valid snapshot replaces the old one; a queued
expiry callback for the old snapshot cannot clear it. If a timer fires before
the host clock reaches the deadline, the timer waits only for the remainder;
it does not change the deadline. Scope change, switching
tabs, closing or covering the route, and leaving the foreground retire the
opening. Returning to the foreground does not restore the frame, even if its deadline
has not passed. Opening again for the same venue and session gives a new route.
The separate Summon preview keeps its own interface and does not decode this
fixture schema.

Run the actual GeoTalk workbench tests with
`flutter test --no-pub test/aiwatch_cafe_preview_test.dart` after restoring
the project's pinned Flutter 3.16.9 dependencies. The test mounts the real
portal/workbench and replaces unrelated demo parts with inert content. The
fixture does not authenticate a watch or establish a production wire protocol.
No pairing, wearable synchronization, microphone, actual café records,
network calls, input, send, permission changes, or persistence are added.

## Independent replay compatibility

The acceptance fixture is regenerated from [AIWatch v0.1.0 café replay][replay]
at commit `ef77e3ebff83970296f8b7892bbbf80449c13d8d`, not a copy of the
producer in this repository. The dev-only adapter verifies the exact commit
and Python blob digest, then drives two synthetic messages through the external
producer. It projects only text plus synthetic scope and sequence. Avatar,
empty reading, composing, a local simulated send, reopening with simulated
send history, and leaving produce no cross-repository snapshot. Author and
event IDs are never projected, and the prior logged-in author, room membership,
or an AIWatch device are neither required nor inferred.

With that AIWatch commit already fetched in a separate local Git checkout,
regenerate and verify bytes from this repository root:

```sh
python3 test/tools/replay_aiwatch_cafe.py /path/to/aiwatch-checkout > /tmp/aiwatch-cafe-bp7.json
cmp /tmp/aiwatch-cafe-bp7.json test/fixtures/aiwatch_cafe_bp7_replay.json
flutter test --no-pub test/aiwatch_cafe_preview_test.dart
```

The test opens the actual GeoTalk reading route and offers the two regenerated
snapshots with a host-clock deadline under test control. The Python producer
does not emit a deadline, authenticated membership, or a production message
envelope. The checked-in fixture records acceptance, not a runtime bridge.
Neither producer checkout nor executable Python is needed by the app.

[geo]: https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-20
[watch]: https://github.com/carocean/cj.studio.aiwatch/blob/ef77e3ebff83970296f8b7892bbbf80449c13d8d/TRANSCRIPT.md#page-07
[replay]: https://github.com/carocean/cj.studio.aiwatch/blob/ef77e3ebff83970296f8b7892bbbf80449c13d8d/prototypes/cafe_text_replay.py
