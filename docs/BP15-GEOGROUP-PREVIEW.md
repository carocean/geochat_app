# BP15 geographic group offline preview (1.1.0)

[GeoChat BP v4.3.1, page 15](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-15)
adds nearby sensing to a group without turning its ordinary chats into
messages pushed to surrounding people. This preview shows those views
separately for one synthetic group and account in GeoTalk's Chats workbench.

- **Nearby activity (read-only):** a current host survey supplies measured
  distances from one location context. The preview displays only exact-group
  reports from 0 through 5,000 metres inclusive. Invalid distances and reports
  from other groups are excluded. A missing, expired, or withdrawn survey is
  distinct from a valid empty survey.
- **Group messages:** exact group ID, current membership and an explicit
  original recipient determine visibility. A new, empty, or withdrawn survey
  can change nearby activity but cannot address, suppress or send ordinary
  group messages. The preview has no composer or nearby-push operation.
- **Location evidence:** set a stable opaque host identity for the current
  reliable location context. Change it when that context changes; pass
  `reliable: false` or no identity when the evidence or permission is lost.
  Either invalidation clears visible evidence and all pending callbacks,
  even if the same identity becomes usable again. The preview does not
  decide whether the measured position or distances are reliable.
- **Survey lifetime:** call `beginSurvey()` immediately before acquisition and
  pass the returned lease to `completeSurvey()` unaltered. Starting a newer
  collection supersedes pending earlier callbacks. A lease is one-use and
  expires 30 seconds from collection start, not callback arrival. An expired
  result is rejected and displayed evidence disappears at the same deadline
  without new host traffic. This is an offline preview limit, not a verified
  production GPS policy. No lease is issued without reliable current location
  evidence and membership.
- **Resuming (1.2.0):** the first foreground render rechecks the existing
  absolute survey deadline without waiting for a delayed Dart timer or
  asking the host for new location evidence. A still-fresh survey stays
  visible; expiry changes only the nearby section, not addressed messages.
- **Membership:** loss hides both sections and invalidates both location
  evidence and pending surveys. Recovering membership can restore already
  addressed ordinary delivery, but nearby activity requires fresh location
  evidence and a new survey.

The main app does not inject this optional preview. The synthetic preview
does not reinterpret the original station sample row as a working geogroup,
request permissions, collect positions, or call a backend. A real host still
needs trusted inputs and consent handling, measured-distance calculation,
server-side authorization and delivery, and device acceptance.
Both feeds are in memory; this is not an authorization or persistence layer.

From this checkout using Flutter 3.16.9 and its Dart SDK, with the committed
lockfile and package cache installed:

```sh
dart pub get --offline --enforce-lockfile
flutter test --no-pub test/geotalk_geogroup_preview_test.dart
```

The widget tests enter the real GeoTalk workbench and Chats page; only the
unrelated tabs are stubbed. They drive synthetic location and membership
changes against group/address isolation and verify that no composer appears.
The fake monotonic clock checks the exact deadline, delayed results, repeat
callbacks and rebinding attempts. Ordinary addressed delivery remains visible
while nearby evidence is unavailable, ages out, or is withdrawn.

A foreground regression advances elapsed time independently of Dart timers to
verify this at the exact boundary through the actual Chats route. It does not
measure a device clock or OS suspend behavior.
