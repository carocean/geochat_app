# GeoChat 2.0 changelog

## 1.2.0

Source snapshot only (Flutter version 1.2.0+3). New product previews
remain opt-in and use synthetic fixtures. No live services or device build.


- Retire old [BP24 group bill taps](docs/BP24-GROUP-BILL-REVIEW.md)
  when the group preview closes or changes fixture. Reopening starts without
  a selected bill even if the same read-only example is still available.

- Keep [BP21 public recommendation details](docs/BP21-AI-KNOWS-PREVIEW.md)
  unavailable when a withdrawal occurs before their first frame, even if
  the same edition is selected again. Reopening requires a fresh tap.

- Keep [Downtown district observations](docs/BP18-DOWNTOWN-PREVIEW.md) in request order so a late lookup cannot roll the follow-mode feed back.

- Ignore stale or duplicate [BP22 Official News](docs/BP22-OFFICIAL-NEWS-PREVIEW.md) taps rather than opening a withdrawn edition or stacking its detail.

- Retire open [BP16 inbox, detail and settings views](docs/BP16-ADDRESSED-PREVIEW.md) when the supplied fixture changes. The replacement requires entry from Chats.

- On return to [GeoTalk’s geographic group preview](docs/BP15-GEOGROUP-PREVIEW.md), recheck the nearby survey deadline without changing addressed group messages.

- The [BP23 offline X preview](docs/BP23-X-SHARE-PREVIEW.md) requires a fresh example tap after changing direction or replacing the local snapshot.

- Retire a selected [fixed-place AReality detail](docs/BP11-BP13-FIXED-PLACE-PREVIEW.md) when sensing scope is lost. Restoring scope requires a fresh selection and does not change outward broadcasts.

- Start at the first approved item when switching [Downtown districts](docs/BP18-DOWNTOWN-PREVIEW.md); new approvals in the same district preserve scroll.

- The opt-in [BP16 addressed inbox](docs/BP16-ADDRESSED-PREVIEW.md) labels each unread receipt and clears only the opened receipt, even when two messages have identical text.

- Keep the AIWatch café fixture visible until its absolute deadline, and verify that returning to GeoTalk never restores its previous text.

- The opt-in [BP19 topic fixture](docs/geotalk-topic-fixture.md) gives public Broadcast tags the same exact topic route as Discoveries. Closed GroupChat fixture rows require current membership and cannot suppress a public Broadcast row that reuses their source-local ID.

- Open an exact public [AI Knows recommendation](docs/BP21-AI-KNOWS-PREVIEW.md) without attaching private Chat. The open detail retires on withdrawal, replacement, or expiry.

- An opt-in BP24 fixture refresh accepts only the current host ticket. New snapshots clear superseded choices without replacing group messages or nearby reports.

- Reject ambiguous visible BP19 topic row IDs without changing visibility or display order for unrelated rows.
- The opt-in [BP24 group bill review](docs/BP24-GROUP-BILL-REVIEW.md) shows only the current member’s fictional units in the GeoTalk group page; revocation retires the selection. The standalone fixture also reuses its immutable choice list. No payment flow is added.
- Add an opt-in [X sharing preview](docs/BP23-X-SHARE-PREVIEW.md) for synthetic public examples in either direction. Nothing is sent, imported, or saved.
- The opt-in [AI Knows Chat preview](docs/BP21-AI-KNOWS-PREVIEW.md) allows explicitly choosing a synthetic model route without cross-owner fallback or changing the separate public feed.
- Verify the opt-in [AIWatch café preview](docs/BP20-AIWATCH-CAFE-PREVIEW.md) against the independent v0.1.0 replay with a synthetic, read-only projection. No runtime service is added.
- Extend the opt-in BP14 draft preview with a synthetic fixed map point and distinct surrounding-radius and administrative scopes. No request is submitted.
- The opt-in [BP14 broadcast application preview](docs/BP14-BROADCAST-APPLICATION-PREVIEW.md) separates firm official and personal fixture conditions; no application is submitted.
- Keep opt-in AReality detail visibility bound to the current fixture scope and sensing grant without blocking outward notices.
- The opt-in [BP11/BP13 fixed-place read preview](docs/BP11-BP13-FIXED-PLACE-PREVIEW.md) keeps a fixed Broadcast account outward-only while the co-located AReality fixture can also sense nearby dynamics. The default app is unchanged.
- The opt-in [BP16 addressed inbox](docs/BP16-ADDRESSED-PREVIEW.md) receives known-account fixture messages without creating a contact or granting access to Moments. Muting suppresses alerts, not unread receipt.
- The optional [BP17/BP19 contact fixture](docs/geotalk-topic-fixture.md) rejects stale relationship decisions in open source and topic views while preserving independent public publications.
- The optional [BP19 Topic fixture](docs/geotalk-topic-fixture.md) uses one stable topic route from Discoveries and Moments tags, without granting access to contact-only sources.
- An explicitly withdrawn official news edition disappears from its feed and open detail. Loss of reviewer access does not withdraw a publication; replayed approval cannot reopen a retired edition.
- GeoTalk Discoveries can show a separate, opt-in [official news preview](docs/BP22-OFFICIAL-NEWS-PREVIEW.md) for exactly the newsroom edition reviewed by the publisher fixture. It does not inherit Downtown or AI Knows visibility.
- In the opt-in [AI Knows public preview](docs/BP21-AI-KNOWS-PREVIEW.md),
  an injected elapsed clock can retire recommendations without a new snapshot.
  Private Chat and the default app are unchanged.

## 1.1.0

Source-only snapshot of the GeoChat 2.0 Flutter framework. The existing
Flutter version coordinate moves from 1.0.0+1 to 1.1.0+2. The opt-in demos
are not enabled by default; no live services or device build are included.

- Add the [BP15 geographic group preview](docs/BP15-GEOGROUP-PREVIEW.md),
  separating near-field observations and ordinary addressed delivery. A
  survey lease expires and cannot be rebound after location or membership
  changes.
- Add the [BP18 Downtown preview](docs/BP18-DOWNTOWN-PREVIEW.md), preserving
  selected-region and exact-edition approval while limiting list work to
  the visible viewport.
- Verify the Summon preview and BP15 group together in the same GeoTalk
  workbench without turning a private note into group activity.

- Verify the optional read-only preview against tagged Summon using independent local principal handles, without a new network endpoint.
- Add an opt-in, read-only [Summon v1 preview](docs/SUMMON-PREVIEW-V1.md)
  on the GeoTalk workbench. The default application enables no Summon host,
  microphone, camera, network service, or write path.
