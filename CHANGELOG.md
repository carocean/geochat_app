# GeoChat 2.0 changelog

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
