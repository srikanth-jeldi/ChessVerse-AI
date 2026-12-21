import { readFile, stat } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';

export async function uploadZokoBuild({ file, gameId, token, notes, fetchImpl = fetch }) {
  if (!file || !/^[a-f0-9-]{36}$/i.test(gameId ?? '') || !token) {
    throw new Error('Provide a ZIP, ZOKO_GAME_ID and ZOKO_API_TOKEN.');
  }
  const { size } = await stat(file);
  if (!size || size > 50_000_000) throw new Error('ZIP must be between 1 byte and 50 MB.');
  const base = `https://www.zokogames.com/api/v1/games/${gameId}/builds/uploads`;
  async function api(url, body) {
    const response = await fetchImpl(url, {
      method: 'POST', redirect: 'error',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!response.ok) throw new Error(`Zoko API returned HTTP ${response.status}.`);
    return response.json();
  }
  const upload = await api(base, { size });
  if (!upload.uploadId || upload.multipart || !upload.put?.url) {
    throw new Error('Unexpected upload response; use the console to inspect the draft.');
  }
  const destination = new URL(upload.put.url);
  if (destination.protocol !== 'https:') throw new Error('Upload URL must use HTTPS.');
  const headers = { ...upload.put.headers, 'Content-Type': 'application/zip' };
  // The signed storage URL receives only storage headers, never the API token.
  if (Object.keys(headers).some(key => key.toLowerCase() === 'authorization')) {
    throw new Error('Unexpected authorization header for storage upload.');
  }
  const response = await fetchImpl(destination.href, {
    method: 'PUT', redirect: 'error', headers, body: await readFile(file),
  });
  if (!response.ok) throw new Error(`Storage upload returned HTTP ${response.status}.`);
  const result = await api(`${base}/${encodeURIComponent(upload.uploadId)}/confirm`, { releaseNotes: notes });
  if (!result.ok || result.validation?.ok !== true) {
    throw new Error('Zoko validation did not pass. Inspect the uploaded draft in the console.');
  }
  return { version: result.version, activated: result.activated };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  uploadZokoBuild({ file: process.argv[2], gameId: process.env.ZOKO_GAME_ID,
    token: process.env.ZOKO_API_TOKEN, notes: process.env.ZOKO_RELEASE_NOTES ?? 'ChessVerseAI preview update.' })
    .then(result => console.log(`Zoko build ${result.version} validated. Activate in Console.`))
    .catch(error => { console.error(error.message); process.exitCode = 1; });
}
