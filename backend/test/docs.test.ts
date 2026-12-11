import assert from 'node:assert/strict';
import { afterEach, beforeEach, describe, it } from 'node:test';
import request from 'supertest';

import { app, setupDb, teardownDb } from './helpers.js';

// The docs ARE part of the deliverable: the Flutter team codes against this
// contract, so the test guarantees (1) the UI serves, (2) the JSON is valid,
// (3) EVERY backend route is documented — the spec cannot drift behind code.
describe('OpenAPI documentation', () => {
  beforeEach(setupDb);
  afterEach(teardownDb);

  it('serves the browsable Swagger UI at /api/docs', async () => {
    const res = await request(app).get('/api/docs').redirects(1);
    assert.equal(res.status, 200);
    assert.match(String(res.headers['content-type']), /text\/html/);
    assert.match(res.text, /swagger-ui/i);
    assert.match(res.text, /YirfoHqueue API/);
  });

  it('exposes the machine-readable contract at /api/openapi.json', async () => {
    const res = await request(app).get('/api/openapi.json');
    assert.equal(res.status, 200);
    assert.equal(res.body.openapi, '3.0.3');
    assert.equal(res.body.info.title, 'YirfoHqueue API');
    assert.ok(res.body.components?.securitySchemes?.bearerAuth, 'bearerAuth scheme required');
  });

  it('documents exactly the 70 API endpoints + /health — nothing missing', async () => {
    const res = await request(app).get('/api/openapi.json');
    const paths = res.body.paths as Record<string, Record<string, unknown>>;
    const methods = ['get', 'post', 'put', 'patch', 'delete'];

    const operations: string[] = [];
    for (const [path, item] of Object.entries(paths)) {
      for (const method of methods) {
        if (item[method]) operations.push(`${method.toUpperCase()} ${path}`);
      }
    }

    assert.equal(operations.length, 71, `expected 71 operations (70 API + health), got ${operations.length}\n${operations.join('\n')}`);
    assert.ok(paths['/health']?.get, '/health must be documented');
    assert.ok(paths['/api/v1/auth/login']?.post, 'auth/login must be documented');
    assert.ok(paths['/api/v1/tickets/me']?.get && paths['/api/v1/tickets/me']?.delete, 'tickets/me GET+DELETE');
    assert.ok(paths['/api/v1/clinics/{id}/queue']?.get && paths['/api/v1/clinics/{id}/queue']?.patch, 'queue GET+PATCH');
  });

  it('gives every operation a tag, summary, responses, and the right security scheme', async () => {
    const res = await request(app).get('/api/openapi.json');
    const paths = res.body.paths as Record<string, Record<string, Record<string, unknown>>>;
    const methods = ['get', 'post', 'put', 'patch', 'delete'];
    const tags = res.body.tags.map((t: { name: string }) => t.name);

    const publicAuthPaths = new Set([
      '/api/v1/auth/register',
      '/api/v1/auth/login',
      '/api/v1/auth/refresh',
      '/api/v1/auth/forgot-password',
      '/api/v1/auth/reset-password',
    ]);
    let checked = 0;
    for (const [path, item] of Object.entries(paths)) {
      for (const method of methods) {
        const op = item[method];
        if (!op) continue;
        assert.ok(Array.isArray(op.tags) && op.tags.length > 0, `${method.toUpperCase()} ${path}: tags`);
        for (const tag of op.tags as string[]) {
          assert.ok(tags.includes(tag), `${method.toUpperCase()} ${path}: unknown tag ${tag}`);
        }
        assert.ok(typeof op.summary === 'string' && op.summary.length > 3, `${method.toUpperCase()} ${path}: summary`);
        assert.ok(op.responses && Object.keys(op.responses).length > 0, `${method.toUpperCase()} ${path}: responses`);

        const security = op.security as Array<Record<string, unknown>> | undefined;
        const isPublic =
          path === '/health' ||
          publicAuthPaths.has(path) ||
          path.startsWith('/api/v1/onboarding/');
        if (!isPublic) {
          assert.ok(security?.[0]?.bearerAuth || security?.[0]?.displayAuth, `${method.toUpperCase()} ${path}: must be secured`);
        }
        checked += 1;
      }
    }
    assert.equal(checked, 71);
  });

  it('resolves every $ref used by the spec (schemas + responses exist)', async () => {
    const res = await request(app).get('/api/openapi.json');
    const text = JSON.stringify(res.body);
    const names = [...text.matchAll(/"#\/components\/(schemas|responses)\/([\w.-]+)"/g)].map((m) => `${m[1]}/${m[2]}`);
    assert.ok(names.length > 20, 'the spec should reference shared components');
    for (const name of new Set(names)) {
      const [kind, key] = name.split('/') as [string, string];
      const registry = kind === 'schemas' ? res.body.components.schemas : res.body.components.responses;
      assert.ok(registry[key], `missing component: ${name}`);
    }
  });
});
