// Edits an existing image with Nano Banana (Gemini image model): sends the image plus instructions.
// Usage: node tools/concept/edit.mjs <input.png> <output.png> <instructions.txt> [aspect]
// (needs GEMINI_API_KEY in env; aspect defaults to 3:2; optional env MODEL, SIZE=1K/2K/4K)
import { readFile } from 'node:fs/promises';
import { savePng } from '../art/save_png.mjs';

const MODEL = process.env.MODEL || 'gemini-3.1-flash-image-preview';
const [input, output, instrFile, aspect = '3:2'] = process.argv.slice(2);
if (!input || !output || !instrFile) {
  console.error('Usage: node tools/concept/edit.mjs <input.png> <output.png> <instructions.txt> [aspect]');
  process.exit(1);
}
const key = process.env.GEMINI_API_KEY;
if (!key) { console.error('GEMINI_API_KEY nije postavljen.'); process.exit(1); }

const image = (await readFile(input)).toString('base64');
const prompt = await readFile(instrFile, 'utf8');
const res = await fetch(
  `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
    body: JSON.stringify({
      contents: [{ parts: [{ inlineData: { mimeType: 'image/png', data: image } }, { text: prompt }] }],
      generationConfig: { responseModalities: ['IMAGE'], imageConfig: { aspectRatio: aspect, ...(process.env.SIZE ? { imageSize: process.env.SIZE } : {}) } },
    }),
  });
if (!res.ok) { console.error(`HTTP ${res.status} ${(await res.text()).slice(0, 300)}`); process.exit(1); }
const json = await res.json();
const part = json.candidates?.[0]?.content?.parts?.find(p => p.inlineData);
if (!part) { console.error(`No image: ${JSON.stringify(json).slice(0, 300)}`); process.exit(1); }
await savePng(output, part.inlineData);
console.log(`OK   ${output}`);
