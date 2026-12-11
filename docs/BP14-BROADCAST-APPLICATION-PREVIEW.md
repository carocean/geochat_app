# BP14 broadcast application preview (1.2.0)

[GeoChat BP page 14 (v4.3.1)](https://github.com/carocean/cj.studio.geochat.bp/blob/v4.3.1/BP.md#page-14)
distinguishes firm official and personal broadcasts, and says applications have
necessary conditions. It does not define those conditions. The illustration
also shows selecting a fixed map object and choosing a surrounding radius
or an administrative district; it is not a production coverage policy. This opt-in
GeoTalk Discoveries route demonstrates the product distinction without
inventing production rules.

An embedding fixture can supply a
`ValueListenable<BroadcastApplicationConditions>` to
`GeotalkPortal(broadcastApplicationConditions: ...)`. The launcher is absent
without explicit injection. Each class independently has unknown, unmet, or
met conditions. Select one named synthetic map point and one scope. The radius
scope requires an explicit illustrative size (1,000 or 5,000 metres) and has
no district field in the draft. The district scope uses the selected point’s
synthetic district and has no radius field. These names and permitted sizes
are fixtures, not geography data or production limits.

Selection alone does not create anything. A deliberate prepare action for a
currently eligible and complete selection creates only a route-local draft.
Changing the class, point, scope, or size clears any draft. Switching away
from and back to radius requires a fresh size choice. Withdrawing eligibility
clears the draft; old actions cannot apply after any of these changes or after
eligibility returns. Leaving the preview discards selection and draft.

The fixture neither submits an application nor creates an account, associates
a real map point, sends a notice, persists a draft, or grants BP13 push or BP11
sensing authority. It uses no location, identity or network service.

With the project's compatible Flutter SDK and dependencies available, run:

```sh
flutter test test/geotalk_broadcast_application_preview_test.dart
```

Tests open the actual GeoTalk workbench Discoveries tab and cover default-off
entry, independent applicant classes, point and scope selection, distinct
draft payloads, explicit preparation, stale actions, withdrawal, and reopening
without stale state.
