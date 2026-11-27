// Nano Banana (Gemini image model) with any number of reference images.
// Usage: node tools/art/nb.mjs <prompt.txt> <output.png> [ref1.png ref2.png ...]
// Env: GEMINI_API_KEY (required), MODEL, ASPECT (default 1:1), SIZE (1K/2K/4K, default 2K).
import { readFile } from 'node:fs/promises';
import { extname } from 'node:path';
import { savePng } from './save_png.mjs';

const MODEL = process.env.MODEL || 'gemini-3.1-flash-image-preview';
const [promptFile, output, ...refs] = process.argv.slice(2);
if (!promptFile || !output) {
  console.error('Usage: node tools/art/nb.mjs <prompt.txt> <output.png> [refs...]');
  process.exit(1);
}
const key = process.env.GEMINI_API_KEY;
if (!key) { console.error('GEMINI_API_KEY is not set.'); process.exit(1); }

const mime = { '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp' };
const parts = [];
for (const r of refs) {
  parts.push({ inlineData: { mimeType: mime[extname(r).toLowerCase()] || 'image/png', data: (await readFile(r)).toString('base64') } });
}
parts.push({ text: await readFile(promptFile, 'utf8') });

const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
  body: JSON.stringify({
    contents: [{ parts }],
    generationConfig: {
      responseModalities: ['IMAGE'],
      imageConfig: { aspectRatio: process.env.ASPECT || '1:1', imageSize: process.env.SIZE || '2K' },
    },
  }),
});
if (!res.ok) { console.error(`HTTP ${res.status} ${(await res.text()).slice(0, 400)}`); process.exit(1); }
const json = await res.json();
const part = json.candidates?.[0]?.content?.parts?.find(p => p.inlineData);
if (!part) { console.error(`No image: ${JSON.stringify(json).slice(0, 400)}`); process.exit(1); }
await savePng(output, part.inlineData);
const u = json.usageMetadata || {};
console.log(`OK ${output}  tokens in=${u.promptTokenCount ?? '?'} out=${u.candidatesTokenCount ?? '?'}`);
