import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { uploadZokoBuild } from './upload-zoko-build.mjs';

test('uploads without forwarding the API token to storage', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'zoko-test-'));
  try {
    const file = join(dir, 'preview.zip');
    await writeFile(file, 'test zip');
    const calls = [];
    const fetchImpl = async (url, options) => {
      calls.push({ url: String(url), options });
      const json = calls.length === 1
        ? { uploadId: 'upload-1', multipart: false, put: { url: 'https://storage.example/build', headers: {} } }
        : { ok: true, version: 14, validation: { ok: true, issues: [] }, activated: false };
      return { ok: true, json: async () => json };
    };
    const result = await uploadZokoBuild({ file, gameId: '9010c830-fd0d-4d67-828c-793f9d4352c9',
      token: 'test-token', notes: 'test', fetchImpl });
    assert.equal(result.version, 14);
    assert.equal(calls.length, 3);
    assert.equal(calls[1].options.headers.Authorization, undefined);
    assert.match(calls[2].url, /upload-1\/confirm$/);
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});

test('rejects missing configuration before contacting the API', async () => {
  await assert.rejects(uploadZokoBuild({ file: 'unused', token: '' }), /Provide a ZIP/);
});
