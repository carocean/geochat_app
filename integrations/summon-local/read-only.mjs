// Optional, trusted local composition only. GeoChat does not start a listener,
// authenticate a principal from a string, or ship this module in Flutter.
const bad = () => new Error('preview_unavailable');
const number = (v) => Number.isSafeInteger(v) && v > 0;
const scope = (v) => {
  if (!v || typeof v.owner !== 'string' || !v.owner || v.scene !== 'geotalk' || !number(v.epoch)) throw bad();
  return Object.freeze({owner: v.owner, scene: v.scene, epoch: v.epoch});
};
const matches = (a, b) => a.owner === b.owner && a.scene === b.scene && a.epoch === b.epoch;

/**
 * Host-supplied handles and monotonic scope epoch, not app/user input.
 * The binding is per trusted local scene lifetime. No transport or auth setup.
 */
export function bindLocalSummonPreview({resolveGeo, resolveSummon, readSummon, now}) {
  let highest = 0;
  let current = null;
  function revoke() { current = null; }
  function issue({geoHandle, summonHandle, session, generation}) {
    if (!number(generation) || generation <= highest || typeof session !== 'string' || !/^[a-zA-Z][a-zA-Z0-9._-]{0,95}$/.test(session ?? '')) throw bad();
    const original = scope(resolveGeo(geoHandle));
    const begin = now();
    if (!Number.isSafeInteger(begin) || begin < 0 || resolveSummon(summonHandle) !== original.owner) throw bad();
    highest = generation;
    const registration = Object.freeze({owner: original.owner, scene: original.scene, session, generation});
    current = registration;
    let used = false;
    return Object.freeze({
      registration,
      read() {
        if (used || current !== registration) throw bad();
        used = true;
        try {
          if (!matches(original, scope(resolveGeo(geoHandle))) ||
              resolveSummon(summonHandle) !== original.owner) throw bad();
          const view = readSummon(summonHandle, {sessionId: session});
          const at = now();
          if (!Number.isSafeInteger(at) || at < begin || at - begin >= 30000 ||
              !Number.isSafeInteger(view.expiresAt) || at >= view.expiresAt ||
              current !== registration ||
              !matches(original, scope(resolveGeo(geoHandle))) ||
              resolveSummon(summonHandle) !== original.owner ||
              view.ownerId !== original.owner || view.sessionId !== session ||
              view.program?.revision !== 1 || view.program?.authorityGranted !== false ||
              view.program?.semanticsVerified !== false ||
              view.draft?.revision !== 0 || view.saveCount !== 0 || !view.draft.values ||
              Object.values(view.draft.values).some((v) => v !== null)) throw bad();
          const body = JSON.stringify({schema: 'geochat.summon-preview.v1', ...registration,
            program: view.program, draft: view.draft});
          if (Buffer.byteLength(body) > 24000 || current !== registration) throw bad();
          return body;
        } catch (_) { throw bad(); }
      },
    });
  }
  return Object.freeze({issue, revoke});
}
