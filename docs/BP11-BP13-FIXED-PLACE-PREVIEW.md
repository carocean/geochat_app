# Fixed-place read preview (1.2.0)

[GeoChat BP page 11](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-11)
describes a fixed AReality feature that pushes outward and senses surrounding
dynamics. [Page 13](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-13)
describes a fixed Broadcast account that pushes outward but does not sense
them. Shared use of a map point does not make the roles interchangeable.

The opt-in GeoTalk Discoveries route displays both roles with read-only
synthetic data. The proof fixture places both at the same anchor; a simulated
observer receives preloaded outward messages only within each fixed area's
radius. Only AReality can project a nearby synthetic dynamic. The observer
point cannot move either anchor. In the test, the 5 km circle is a fixture
input, not a production setting. Distances are spherical (mean Earth radius),
the edge is inclusive, and missing or nonfinite/invalid inputs withhold rows.
Projection changes while the route is open when the observer changes.
An explicit synthetic host grant is required for the AReality dynamic preview.
A selected detail rechecks the current observer scope and that grant while
open; a lost grant or observer scope retires that selection, even if eligibility
returns in the same UI frame. Once restored, the live list can offer the event
again, but the retired detail stays unavailable until the user opens a new
selection. This does not suppress either outward message.
Broadcast has no inward detail route. This is live fixture visibility, not
a rule for retaining or replaying historical content.

No actual location is acquired. Neither role delivers messages, starts a
sensor, controls a device, authorizes a real account, or publishes anything.
The app does not enable this preview by default. No production geofencing,
accuracy/consent policy, retention, or transport is introduced.

```sh
flutter test test/geotalk_fixed_place_preview_test.dart
```
