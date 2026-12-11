# GeoTalk Topic acceptance fixture (1.2.0)

[BP page 19](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-19)
describes discovering publications by topic and following topic tags from
other surfaces. [BP page 17](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-17)
describes a contacts-oriented Moments surface. The BP does not define a
mixed-feed audience policy. This fixture models the conservative distinction:
a topic tag identifies the topic but never grants access to the source.

[BP page 16](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-16)
describes receipt without adding a contact. Receipt and navigation do not
provide inputs to the contact decision fixture.

The workbench's existing Discoveries cards accept an injected synthetic
fixture. Topic opens its single keyword; Moments opens a contact-source
preview that displays source rows only when access is granted. Either path opens the same topic by its
stable ID. Public direct posts and contact references are projected only
after checking publication and source visibility. Deduplication and count
use only the resulting rows. Contact updates re-project both open surfaces;
an unavailable decision excludes contact rows. A retained topic ID resolves
against current access and does not pack a source row or grant.

The fixture's host issues a new opaque request per viewer and source author.
Issuing one clears that author's previous allow while the decision is pending.
A result can settle only its matching pending generation and relationship, once.
A late, repeated, or unrelated result cannot restore a row or its count.
An already-open detail also rechecks visibility on every decision change.
The independently published row for the same topic stays readable even while
the contact decision is pending or denied. The synthetic fresh-allow test
does not define production mutuality or historical visibility after re-add.

Run from the application checkout with Flutter 3.16.9 and the checked-in lock after resolving dependencies:

```sh
FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub test/geotalk_topic_fixture_test.dart
```

The widget harness uses the real GeoTalk portal, workbench, tab bar, and
Discoveries part, with unrelated parts stubbed out. It checks route identity,
tab re-entry, denied-source noninterference (IDs, count, title and outline),
duplicates and unpublished rows, revocation, unavailable access, and the
default-disabled path. It also tests a late allow, mismatched identities,
replayed results, and independent public detail continuity. It also checks that an official-news edition with the
same synthetic stable ID is not a topic row and that withdrawing the news
edition leaves the topic unchanged. The fixture is offline and read-only; it neither
registers an external deep link nor provides a production index, privacy
boundary, authorization policy, or transport. Real backend checks remain
necessary even if the client projection tests pass.

### 1.2.0: ambiguous visible topic IDs

The topic and source lists first apply their own existing visibility filters.
Repeated references to the very same row collapse, but two distinct visible
rows with the same ID are ambiguous: neither becomes the detail target. The
result no longer depends on which conflicting row was supplied first. Hidden
and unpublished rows still cannot affect a visible row or count. Unrelated
rows retain their input order.

Run the actual dependency-free projection from the repository root with
Dart 3.2.6: `dart run test/tools/topic_row_projection_check.dart`.
This checks the list contract, not Flutter rendering or the navigation stack.

## Broadcast and GroupChat references (1.2.0)

In the opt-in GeoTalk workbench, **Discoveries → Broadcast topic preview** opens
the synthetic Broadcast source. Its tag opens the exact topic ID also reached
via **Discoveries → Topics**. A similar-looking topic ID never matches.

The topic is an index of source references, not a way to publish a private
post. A GroupChat reference requires explicit current membership in its exact
fixture group. Contacts and tag navigation do not grant that membership.
Changed fixture membership reprojects the open list, count, and retained detail.
Broadcast and GroupChat identities are namespaced by source (and exact group
for group posts), so the same source-local ID does not collapse two rows.
Legacy public Topic and Moments fixture IDs retain their existing behavior.

Run `flutter test --no-pub test/geotalk_topic_fixture_test.dart` with the
pinned dependencies resolved. No real group posts, permissions, invitations,
publish flow, backend lookup, or device acceptance are part of this fixture.
