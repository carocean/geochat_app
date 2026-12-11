# BP16 addressed messages preview (1.2.0)

[GeoChat BP page 16](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-16) presents known-account addressing independent of contacts, an entry in Chats, and a separate view of sent and received messages with details. The mockup also shows settings. This patch does not infer an identity syntax, discovery, delivery, or notification policy from the mockup.

An explicitly supplied fixture makes the existing **@你我他** position actionable in the actual GeoTalk Chats page. The default portal retains the original static sample and has no preview route. The fixture resolves only a supplied exact account ID; no trim, case folding, prefix resolution, contact lookup, or account enumeration. The reader shows only fixture rows whose exact sender or recipient is the fixture viewer. The participant filter prevents mixing synthetic examples; it is not server authorization. Neither typing an ID nor opening a row sends, stores, discovers or publishes anything. The settings screen in the original artwork explicitly says that muting still receives messages without a notification and leaves a red dot. This fixture models that distinction: muted receipts are retained and unread, but generate no synthetic alert count; unmuting never replays them. Unmuted, newly accepted receipts increment an in-memory alert counter, not an OS notification. Local receipt IDs deduplicate arrivals and reading one exact row clears only that row's unread state. These are fixture rules; the BP does not define receipt identity or the exact read-clear transition. The setting and arrivals disappear with the fixture; blacklist, interactions, OS delivery and production settings remain out of scope.

The opt-in inbox labels each unread fixture receipt with the text **未读** so the
state is not conveyed only by the aggregate red dot. Receipt IDs, not sender
names or message text, distinguish arrivals: opening one detail clears only its
label, while another receipt with identical text stays unread and keeps the
Chats red dot visible. Muting does not change these labels. Static sent and
received examples have no receipt ID and never get a label. The per-row label
and read-clear behavior are prototype choices, not production read receipts.

For a fixture that can change while an inbox, detail, or settings overlay is
open, supply a `ValueListenable<AddressedPreview?>` as the portal's
`addressedPreviewSource`. It takes precedence over the static
`addressedPreview` argument; a null source value switches the preview off.
Replacing the fixture object retires the inbox and its child overlays even
when Chats is covered. Go back to Chats and explicitly reopen the preview.
Retired controls cannot change mute or clear unread state, and restoring the
old fixture does not reactivate a retired opening. The replacement's receipt
IDs and mute setting are its own, even if peer or receipt IDs match. This is
synthetic UI state isolation, not a production account-switch implementation.

BP16 has no write access to the [BP17/BP19 contact fixture](geotalk-topic-fixture.md). Receiving, querying a known account, reading, or toggling mute cannot grant Moments visibility. Independent public Topic entries remain visible; only a separately supplied exact contact decision admits the contact-only source in these offline previews.

With the existing pinned dependencies and Flutter 3.16.9, from the repository root:

```sh
dart pub --suppress-analytics get --offline --enforce-lockfile
CI=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub test/geotalk_addressed_preview_test.dart
```
