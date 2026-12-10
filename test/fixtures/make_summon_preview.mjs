// Run with an exact local checkout of Summon v0.2.0. No model or service.
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
const path = pathToFileURL(resolve(process.argv[2], 'runtime/src/interaction-program.js'));
const { compileInteractionProgram, createInteractionDraft } = await import(path);
const program = compileInteractionProgram({
  schema: 'temporary-interaction.v1',
  title: '读书心得 📝',
  fields: [
    { id: 'title', label: '标题', type: 'text', required: true, maxLength: 160 },
    { id: 'body', label: '内容', type: 'multiline', required: false, maxLength: 1600 },
  ],
  save: { primitive: 'local-draft.save' },
});
const data = {
  schema: 'geochat.summon-preview.v1',
  owner: 'lab-owner', scene: 'geotalk', session: 'sample-note', generation: 1,
  program, draft: createInteractionDraft(program)
};
console.log(JSON.stringify(data, null, 2));
