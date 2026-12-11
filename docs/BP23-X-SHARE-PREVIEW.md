# BP23: offline X sharing preview

[GeoChat BP v4.3.1, page 23](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/TRANSCRIPT.md#page-23)
proposes an X entrance, exchange between the two products, and X as one
source of friend discovery. This patch explores only the **exchange** idea,
not X sign-in, the X feed/profile experience, or friend discovery. The
[visual plan](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-23)
shows X as a separate Discoveries item, not part of Official News or AI Knows.

The application does not supply a fixture by default, so **Discoveries** has no
X item. In a local harness, build the actual GeoTalk portal with an
`XSharePreview` of synthetic examples. In **Discoveries → X 分享预览**, choose
a direction, then select a public example from that source to see its summary.
Changing directions drops the selection; reopening does not restore it.
1.2.0: replacing the local snapshot also clears details. A row callback
from a previous direction or snapshot cannot reopen a summary, even after
returning to the same direction. A fresh tap on the current list is required.
An empty direction never falls back to another source. Examples not marked
public are excluded, and the fixture itself is an immutable snapshot.

This is a read-only prototype with no sharing action. It does not connect to X,
copy or open a URL, publish or import content, search for contacts, persist
selection, access accounts, or implement third-party content policy. The
example flag is not platform authorization; do not feed this harness real
account data. Real integration would need independent authorization and
product decisions.

Run the actual workbench route with the pinned Flutter 3.16.9 SDK:

```sh
flutter test --no-pub test/geotalk_x_share_preview_test.dart
```
