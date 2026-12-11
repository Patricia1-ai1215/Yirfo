import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { SignJWT } from 'jose';

import {
  app,
  bearer,
  makePatient,
  makeStaff,
  seedClinic,
  setupDb,
  teardownDb,
  uniqueEmail,
  useFrozenClock,
} from './helpers.js';
import { env } from '../src/config/env.js';
import { User } from '../src/modules/auth/user.model.js';

// Section 9 — SSE realtime position (GET /tickets/me/stream, GET /clinics/:id/queue/stream).
// supertest buffers; a raw http request is the clean way to consume a stream.

let httpServer: http.Server | null = null;

function startServer(): Promise<number> {
  return new Promise((resolve) => {
    httpServer = app.listen(0, () => resolve((httpServer!.address() as AddressInfo).port));
  });
}

interface StreamHandle {
  events: { event: string; data: any }[];
  done: Promise<void>;
  close: () => void;
}

function openStream(port: number, path: string, headers: Record<string, string>): StreamHandle {
  const events: { event: string; data: any }[] = [];
  let body = '';
  const req = http.request(
    { host: '127.0.0.1', port, path, headers, timeout: 15000 },
    (res) => {
      res.setEncoding('utf8');
      res.on('data', (chunk) => {
        body += chunk;
        // Parse complete SSE frames from the accumulated buffer.
        const frames = body.split('\n\n');
        body = frames.pop() ?? '';
        for (const frame of frames) {
          const lines = frame.split('\n').filter((line) => line.startsWith('event:') || line.startsWith('data:'));
          const event = lines.find((l) => l.startsWith('event:'))?.slice(7).trim() ?? 'message';
          const data = lines.find((l) => l.startsWith('data:'))?.slice(6).trim();
          if (data) events.push({ event, data: JSON.parse(data) });
        }
      });
    },
  );
  const done = new Promise<void>((resolve) => {
    req.on('close', () => resolve());
    req.on('error', () => resolve());
    req.on('timeout', () => {
      req.destroy();
      resolve();
    });
  });
  req.end();
  return { events, done, close: () => req.destroy() };
}

async function waitFor(
  handle: StreamHandle,
  predicate: (payload: any, event: string) => boolean,
  timeoutMs = 4000,
): Promise<{ event: string; data: any }> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    const found = handle.events.find((e) => predicate(e.data, e.event));
    if (found) return found;
    await new Promise((r) => setTimeout(r, 50));
  }
  throw new Error(`SSE event not received in ${timeoutMs} ms — got ${JSON.stringify(handle.events)}`);
}

describe('SSE — section 9 realtime position', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  // The listening socket keeps the event loop alive — close it explicitly so
  // the test runner can exit once the suite is done.
  after(async () => {
    if (!httpServer) return;
    httpServer.closeAllConnections?.(); // kill lingering SSE sockets, then close
    await new Promise<void>((resolve) => httpServer!.close(() => resolve()));
    httpServer = null;
  });

  let port: number;
  let clinicId: string;
  let patientA: Awaited<ReturnType<typeof makePatient>>;
  let patientB: Awaited<ReturnType<typeof makePatient>>;
  let receptionist: Awaited<ReturnType<typeof makeStaff>>;

  before(async () => {
    port = await startServer();
    const clinic = await seedClinic({ name: 'SSE Clinic' });
    clinicId = clinic._id.toString();
    patientA = await makePatient();
    patientB = await makePatient();
    receptionist = await makeStaff('RECEPTIONIST', { clinicId });
  });

  it('404 when the patient has no active ticket', async () => {
    const res = await request(app)
      .get('/api/v1/tickets/me/stream')
      .set(await bearer(patientA.accessToken));
    assert.equal(res.status, 404);
    assert.equal(res.body.error.code, 'NO_ACTIVE_TICKET');
  });

  it('patient stream pushes THEIR position only — and updates after call-next', async () => {
    await request(app).post(`/api/v1/clinics/${clinicId}/tickets`).set(await bearer(patientA.accessToken));
    await request(app).post(`/api/v1/clinics/${clinicId}/tickets`).set(await bearer(patientB.accessToken));

    const streamA = openStream(port, '/api/v1/tickets/me/stream', {
      ...(await bearer(patientA.accessToken)),
    });
    try {
      // Initial snapshot: A is number 1 → position 1.
      const initial = await waitFor(streamA, (d, e) => e === 'position' && d.position === 1);
      assert.equal(initial.data.number, 1);
      assert.equal(initial.data.estimatedWaitMinutes, 10);

      // Receptionist calls A → A must receive position 0 ("your turn").
      const call = await request(app)
        .post(`/api/v1/clinics/${clinicId}/queue/next`)
        .set(await bearer(receptionist.accessToken));
      assert.equal(call.status, 200);

      const updated = await waitFor(streamA, (d) => d.position === 0);
      assert.equal(updated.data.status, 'CALLED');

      // No other patient's identifiers ever appear in A's stream.
      const serialized = JSON.stringify(streamA.events);
      assert.equal(serialized.includes(patientB.userId), false);
    } finally {
      streamA.close();
    }
  });

  it('staff stream receives queue snapshots on every change', async () => {
    const stream = openStream(port, `/api/v1/clinics/${clinicId}/queue/stream`, {
      ...(await bearer(receptionist.accessToken)),
    });
    try {
      const snapshot = await waitFor(stream, (_d, e) => e === 'queue');
      assert.equal(snapshot.data.day !== undefined, true);
      assert.ok(snapshot.data.called.length >= 1); // A was called in the previous test
      assert.ok(snapshot.data.waiting.some((row: any) => row.number === 2)); // B still waiting
    } finally {
      stream.close();
    }
  });

  it('staff stream is clinic-scoped — a foreign receptionist gets 403', async () => {
    const otherClinic = await seedClinic({ name: 'SSE Other' });
    const foreign = await makeStaff('RECEPTIONIST', { clinicId: otherClinic._id.toString() });
    const res = await request(app)
      .get(`/api/v1/clinics/${clinicId}/queue/stream`)
      .set(await bearer(foreign.accessToken));
    assert.equal(res.status, 403);
  });

  it('a second connection replaces the first (one per user per clinic, section 9)', async () => {
    const patient = await makePatient();
    await request(app).post(`/api/v1/clinics/${clinicId}/tickets`).set(await bearer(patient.accessToken));

    const first = openStream(port, '/api/v1/tickets/me/stream', { ...(await bearer(patient.accessToken)) });
    await waitFor(first, (_d, e) => e === 'position');

    const second = openStream(port, '/api/v1/tickets/me/stream', { ...(await bearer(patient.accessToken)) });
    await waitFor(second, (_d, e) => e === 'position');

    // The first stream must have been closed by the server (one per user per clinic).
    const closedWithin = await Promise.race([
      first.done.then(() => true),
      new Promise<boolean>((r) => setTimeout(() => r(false), 1500)),
    ]);
    assert.equal(closedWithin, true);
    first.close();
    second.close();
  });

  it('serves 200 simultaneous SSE clients on one instance (NFR)', async () => {
    const clinic = await seedClinic({ name: '200-client SSE clinic' });
    const passwordHash = (await User.findById(receptionist.userId))!.passwordHash;
    const staff = await User.insertMany(
      [...Array(200)].map((_, index) => ({
        name: `Load receptionist ${index}`,
        email: uniqueEmail('sse-load'),
        passwordHash,
        role: 'RECEPTIONIST' as const,
        clinicId: clinic._id,
        isActive: true,
        mustChangePassword: false,
        createdBy: 'test:sse-load',
      })),
    );
    const secret = new TextEncoder().encode(env.JWT_ACCESS_SECRET);
    const tokens = await Promise.all(
      staff.map((user) =>
        new SignJWT({ role: user.role, clinicId: clinic._id.toString() })
          .setProtectedHeader({ alg: 'HS256' })
          .setSubject(user._id.toString())
          .setIssuedAt()
          .setExpirationTime('5m')
          .sign(secret),
      ),
    );
    const streams = tokens.map((token) =>
      openStream(port, `/api/v1/clinics/${clinic._id}/queue/stream`, {
        Authorization: `Bearer ${token}`,
      }),
    );

    try {
      await Promise.all(streams.map((stream) => waitFor(stream, (_data, event) => event === 'queue', 12_000)));
      assert.equal(streams.length, 200);
      assert.ok(streams.every((stream) => stream.events.some((event) => event.event === 'queue')));
    } finally {
      streams.forEach((stream) => stream.close());
    }
  });
});
