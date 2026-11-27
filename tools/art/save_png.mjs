// Saves a Gemini inlineData image as a real PNG file.
// The Gemini API returns JPEG for image models and has no option for PNG output, so we
// convert once on arrival (Python + Pillow) and keep every later step lossless.
import { writeFile, unlink } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';

export async function savePng(file, inlineData) {
  const bytes = Buffer.from(inlineData.data, 'base64');
  if (inlineData.mimeType === 'image/png') {
    await writeFile(file, bytes);
    return;
  }
  const tmp = `${file}.tmp-src`;
  await writeFile(tmp, bytes);
  try {
    execFileSync('python', ['-c',
      'import sys; from PIL import Image; Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], "PNG")',
      tmp, file]);
  } finally {
    await unlink(tmp);
  }
}
