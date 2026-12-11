import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  TEST_NOW,
  app,
  bearer,
  makeClinicWithOwner,
  makePatient,
  seedClinic,
  setupDb,
  teardownDb,
  useFrozenClock,
} from './helpers.js';
import {
  cleanupExpiredPendingUploads,
  confirmUpload,
  detectImageTypeFromBytes,
} from '../src/modules/admin/image.service.js';
import { Upload } from '../src/modules/admin/upload.model.js';

// R26–R30 — image type validation logic (the S3-dependent happy path is
// documented as requiring real storage credentials).

describe('Image magic-byte validation (R28)', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  it('recognises JPEG, PNG and WebP headers, rejects fakes', () => {
    const jpeg = [0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    const png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0, 0, 0, 0, 0];
    const webp = [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, 0, 0, 0, 0];
    const fake = [0x25, 0x50, 0x44, 0x46, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]; // '%PDF'

    assert.equal(detectImageTypeFromBytes(new Uint8Array(jpeg)), 'image/jpeg');
    assert.equal(detectImageTypeFromBytes(new Uint8Array(png)), 'image/png');
    assert.equal(detectImageTypeFromBytes(new Uint8Array(webp)), 'image/webp');
    assert.equal(detectImageTypeFromBytes(new Uint8Array(fake)), null);
  });

  it('images routes refuse non-admins (R26/R30)', async () => {
    const clinic = await seedClinic({ name: 'Img Clinic' });
    const patient = await makePatient();
    const res = await request(app)
      .post(`/api/v1/admin/clinics/${clinic._id}/images/upload-url`)
      .set(await bearer(patient.accessToken))
      .send({ kind: 'COVER', contentType: 'image/jpeg', sizeBytes: 1000 });
    assert.equal(res.status, 403);

    const del = await request(app)
      .delete(`/api/v1/admin/clinics/${clinic._id}/images/LOGO`)
      .set(await bearer(patient.accessToken));
    assert.equal(del.status, 403);
  });
});

describe('Clinic image upload controls (R26–R29)', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  const storageVariables = [
    'S3_ENDPOINT',
    'S3_REGION',
    'S3_BUCKET',
    'S3_ACCESS_KEY_ID',
    'S3_SECRET_ACCESS_KEY',
    'S3_PUBLIC_BASE_URL',
  ] as const;

  function configureStorage(endpoint = 'https://s3.example.test'): () => void {
    const previous = Object.fromEntries(storageVariables.map((name) => [name, process.env[name]]));
    process.env.S3_ENDPOINT = endpoint;
    process.env.S3_REGION = 'auto';
    process.env.S3_BUCKET = 'clinic-images';
    process.env.S3_ACCESS_KEY_ID = 'test-access-key';
    process.env.S3_SECRET_ACCESS_KEY = 'test-secret-key';
    process.env.S3_PUBLIC_BASE_URL = 'https://cdn.example.test';
    return () => {
      for (const name of storageVariables) {
        const value = previous[name];
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    };
  }

  it('limits each administrator to ten upload URLs per hour', async () => {
    const restoreStorage = configureStorage();
    try {
      const { clinic, accessToken } = await makeClinicWithOwner({ name: 'Image rate limit clinic' });
      const url = `/api/v1/admin/clinics/${clinic._id}/images/upload-url`;

      for (let count = 0; count < 10; count += 1) {
        const response = await request(app)
          .post(url)
          .set(await bearer(accessToken))
          .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1024 });
        assert.equal(response.status, 200);
      }

      const limited = await request(app)
        .post(url)
        .set(await bearer(accessToken))
        .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1024 });
      assert.equal(limited.status, 429);
      assert.equal(limited.body.error.code, 'RATE_LIMITED');
    } finally {
      restoreStorage();
    }
  });

  it('includes a path-based S3 endpoint prefix in presigned upload URLs', async () => {
    const restoreStorage = configureStorage('https://project.storage.example.test/storage/v1/s3');
    try {
      const { clinic, accessToken } = await makeClinicWithOwner({ name: 'Path-based S3 endpoint clinic' });
      const response = await request(app)
        .post(`/api/v1/admin/clinics/${clinic._id}/images/upload-url`)
        .set(await bearer(accessToken))
        .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1024 });

      assert.equal(response.status, 200);
      const uploadUrl = new URL(response.body.data.uploadUrl);
      assert.match(uploadUrl.pathname, /^\/storage\/v1\/s3\/clinic-images\/clinics\//);
      assert.ok(uploadUrl.searchParams.get('X-Amz-Signature'));
    } finally {
      restoreStorage();
    }
  });

  it('deletes the previous object on image replacement and sweeps expired pending objects', async () => {
    const restoreStorage = configureStorage();
    const originalFetch = globalThis.fetch;
    const deletedUrls: string[] = [];
    globalThis.fetch = async (input, init) => {
      const method = init?.method ?? 'GET';
      if (method === 'HEAD') {
        return new Response(null, { status: 200, headers: { 'content-length': '1024' } });
      }
      if (method === 'GET') {
        const jpegHeader = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
        return new Response(jpegHeader.buffer, { status: 206 });
      }
      if (method === 'DELETE') {
        deletedUrls.push(String(input));
        return new Response(null, { status: 204 });
      }
      return new Response(null, { status: 200 });
    };

    try {
      const { clinic, userId } = await makeClinicWithOwner({ name: 'Image replacement clinic' });
      const oldKey = `clinics/${clinic._id}/logo-old`;
      const newKey = `clinics/${clinic._id}/logo-new`;
      clinic.logoUrl = `https://cdn.example.test/${oldKey}`;
      await clinic.save();
      await Upload.create({
        clinicId: clinic._id,
        kind: 'LOGO',
        key: newKey,
        status: 'PENDING',
        expiresAt: new Date(TEST_NOW.getTime() + 60 * 60 * 1000),
        createdBy: userId,
      });

      const confirmed = await confirmUpload(userId, clinic._id.toString(), 'LOGO', newKey);
      assert.equal(confirmed.url, `https://cdn.example.test/${newKey}`);
      assert.ok(deletedUrls.some((url) => decodeURIComponent(url).includes(oldKey)));
      assert.equal((await Upload.findOne({ key: newKey }))?.cleanupKey, null);

      const abandonedKey = `clinics/${clinic._id}/cover-abandoned`;
      const abandoned = await Upload.create({
        clinicId: clinic._id,
        kind: 'COVER',
        key: abandonedKey,
        status: 'PENDING',
        expiresAt: new Date(TEST_NOW.getTime() - 1),
        createdBy: userId,
      });
      assert.equal(await cleanupExpiredPendingUploads(TEST_NOW), 1);
      assert.equal(await Upload.findById(abandoned._id), null);
      assert.ok(deletedUrls.some((url) => decodeURIComponent(url).includes(abandonedKey)));
    } finally {
      globalThis.fetch = originalFetch;
      restoreStorage();
    }
  });
});
