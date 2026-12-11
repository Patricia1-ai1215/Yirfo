import assert from 'node:assert/strict';
import { performance } from 'node:perf_hooks';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  bearer,
  makeClinicWithOwner,
  makePatient,
  makeStaff,
  makeSuperAdmin,
  seedDoctor,
  setupDb,
  STRONG_PASSWORD,
  TEST_NOW,
  teardownDb,
  uniqueEmail,
  useFrozenClock,
} from './helpers.js';
import { AuditLog } from '../src/modules/audit/audit-log.model.js';
import { User } from '../src/modules/auth/user.model.js';

// Administration space of ONE clinic (US18, US32–US35, rules R16–R21,
// R26–R30, plus the v1.6 R31/R36/R37 extensions).

describe('R16 — /admin/* is ADMIN-only', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  it('403 for every role other than ADMIN — including SUPER_ADMIN', async () => {
    const { clinic } = await makeClinicWithOwner({ name: 'AdminGuard Clinic' });
    const patient = await makePatient();
    const receptionist = await makeStaff('RECEPTIONIST', { clinicId: clinic._id.toString() });
    const doctor = await makeStaff('DOCTOR', { clinicId: clinic._id.toString() });
    const superAdmin = await makeSuperAdmin();

    for (const session of [patient, receptionist, doctor, superAdmin]) {
      const res = await request(app).get('/api/v1/admin/users').set(await bearer(session.accessToken));
      assert.equal(res.status, 403);
    }
    const anon = await request(app).get('/api/v1/admin/users');
    assert.equal(anon.status, 401);
  });
});

describe('POST /admin/users — staff accounts (R16, R19, R31, R36)', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  let owner: Awaited<ReturnType<typeof makeClinicWithOwner>>;
  let clinic: Awaited<ReturnType<typeof makeClinicWithOwner>>['clinic'];

  before(async () => {
    owner = await makeClinicWithOwner({ name: 'StaffClinic' });
    clinic = owner.clinic;
  });

  it('creates a RECEPTIONIST bound to MY clinic, with a one-time temporary password', async () => {
    const res = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'Fatou Traoré', email: `fatou-${Date.now()}@yirfo.bf`, role: 'RECEPTIONIST' });
    assert.equal(res.status, 201);
    assert.equal(res.body.data.user.role, 'RECEPTIONIST');
    assert.equal(res.body.data.user.clinicId, clinic._id.toString());
    assert.equal(res.body.data.user.mustChangePassword, true);
    assert.ok(res.body.data.temporaryPassword.length >= 8);
    const storedUser = await User.findById(res.body.data.user.id).select('+temporaryPasswordExpiresAt');
    assert.equal(
      storedUser?.temporaryPasswordExpiresAt?.getTime(),
      TEST_NOW.getTime() + 72 * 60 * 60 * 1000,
    );

    // R19 — the temporary password works only for the forced password change.
    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: res.body.data.user.email, password: res.body.data.temporaryPassword });
    assert.equal(login.status, 200);

    const protectedRequest = await request(app)
      .get('/api/v1/admin/users')
      .set(await bearer(login.body.accessToken));
    assert.equal(protectedRequest.status, 403);
    assert.equal(protectedRequest.body.error.code, 'PASSWORD_CHANGE_REQUIRED');

    const profile = await request(app)
      .get('/api/v1/auth/me')
      .set(await bearer(login.body.accessToken));
    assert.equal(profile.status, 200);

    const change = await request(app)
      .post('/api/v1/auth/change-password')
      .set(await bearer(login.body.accessToken))
      .send({
        currentPassword: res.body.data.temporaryPassword,
        newPassword: STRONG_PASSWORD,
        refreshToken: login.body.refreshToken,
      });
    assert.equal(change.status, 204);
  });

  it('refuses an expired temporary password and its password-change session (R19)', async () => {
    const created = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'Expired Staff', email: `expired-${Date.now()}@yirfo.bf`, role: 'RECEPTIONIST' });
    const { user, temporaryPassword } = created.body.data;
    await User.updateOne(
      { _id: user.id },
      { $set: { temporaryPasswordExpiresAt: new Date(TEST_NOW.getTime() - 1) } },
    );

    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: user.email, password: temporaryPassword });
    assert.equal(login.status, 403);
    assert.equal(login.body.error.code, 'TEMPORARY_PASSWORD_EXPIRED');
  });

  it('creates a DOCTOR with the linked profile (user.doctorId set)', async () => {
    const res = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({
        name: 'Dr Nouveau',
        email: `nouveau-${Date.now()}@yirfo.bf`,
        role: 'DOCTOR',
        doctor: { speciality: 'Cardiologie', slotMinutes: 30, schedule: [{ weekday: 1, start: '08:00', end: '12:00' }] },
      });
    assert.equal(res.status, 201);
    assert.ok(res.body.data.user.doctorId);

    const doctors = await request(app)
      .get(`/api/v1/clinics/${clinic._id}/doctors`)
      .set(await bearer(owner.accessToken));
    assert.ok(doctors.body.data.some((d: any) => d.speciality === 'Cardiologie'));
  });

  it('422 when a DOCTOR has no profile; a body clinicId is stripped (R31)', async () => {
    const missingProfile = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'X', email: `y-${Date.now()}@yirfo.bf`, role: 'DOCTOR' });
    assert.equal(missingProfile.status, 422);

    // Even if the caller injects clinicId, the account lands in MY clinic.
    const injected = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({
        name: 'Injected',
        email: `inj-${Date.now()}@yirfo.bf`,
        role: 'RECEPTIONIST',
        clinicId: '000000000000000000000000',
      });
    assert.equal(injected.status, 201);
    assert.equal(injected.body.data.user.clinicId, clinic._id.toString());
  });

  it('409 EMAIL_TAKEN on duplicate email; role ADMIN is owner-only (R36)', async () => {
    const email = `dup-${Date.now()}@yirfo.bf`;
    const first = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'Dup', email, role: 'ADMIN' });
    assert.equal(first.status, 201); // owner CAN create an ADMIN
    const second = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'Dup', email, role: 'ADMIN' });
    assert.equal(second.status, 409);

    // A NON-owner admin is refused (403) before any account is created.
    const notOwner = await makeStaff('ADMIN', { clinicId: clinic._id.toString(), isOwner: false });
    const denied = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(notOwner.accessToken))
      .send({ name: 'Ghost', email: `ghost-${Date.now()}@yirfo.bf`, role: 'ADMIN' });
    assert.equal(denied.status, 403);
  });
});

describe('R17/R18/R37 — deactivate accounts, protect admins per clinic', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  let owner: Awaited<ReturnType<typeof makeClinicWithOwner>>;
  let secondAdmin: Awaited<ReturnType<typeof makeStaff>>;
  let receptionist: Awaited<ReturnType<typeof makeStaff>>;

  before(async () => {
    owner = await makeClinicWithOwner({ name: 'R17 Clinic' });
    secondAdmin = await makeStaff('ADMIN', { clinicId: owner.clinic._id.toString(), isOwner: false });
    receptionist = await makeStaff('RECEPTIONIST', { clinicId: owner.clinic._id.toString() });
  });

  it('an admin cannot deactivate themselves — 409 LAST_ADMIN (R18)', async () => {
    const res = await request(app)
      .patch(`/api/v1/admin/users/${owner.userId}`)
      .set(await bearer(owner.accessToken))
      .send({ isActive: false });
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'LAST_ADMIN');
  });

  it('the OWNER cannot be deactivated by the other admin — 409 OWNER_PROTECTED (R36)', async () => {
    const res = await request(app)
      .patch(`/api/v1/admin/users/${owner.userId}`)
      .set(await bearer(secondAdmin.accessToken))
      .send({ isActive: false });
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'OWNER_PROTECTED');
  });

  it('deactivating a normal account revokes sessions immediately (R17)', async () => {
    const res = await request(app)
      .patch(`/api/v1/admin/users/${secondAdmin.userId}`)
      .set(await bearer(owner.accessToken))
      .send({ isActive: false });
    assert.equal(res.status, 200);
    assert.equal(res.body.data.isActive, false);

    const refresh = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: secondAdmin.refreshToken });
    assert.equal(refresh.status, 401);

    const probe = await request(app).get('/api/v1/admin/users').set(await bearer(secondAdmin.accessToken));
    assert.equal(probe.status, 401);
  });

  it('re-activation works, reset-password issues a new temp password (R19)', async () => {
    const reactivate = await request(app)
      .patch(`/api/v1/admin/users/${secondAdmin.userId}`)
      .set(await bearer(owner.accessToken))
      .send({ isActive: true });
    assert.equal(reactivate.status, 200);

    const res = await request(app)
      .post(`/api/v1/admin/users/${receptionist.userId}/reset-password`)
      .set(await bearer(owner.accessToken));
    assert.equal(res.status, 200);
    const temp = res.body.data.temporaryPassword;

    const oldSession = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: receptionist.refreshToken });
    assert.equal(oldSession.status, 401);

    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: receptionist.email, password: temp });
    assert.equal(login.status, 200);
    void STRONG_PASSWORD;
  });
});

describe('My clinic — profile, doctors, schedules (US33/R31/R33)', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  let owner: Awaited<ReturnType<typeof makeClinicWithOwner>>;

  before(async () => {
    owner = await makeClinicWithOwner({ name: 'US33 Clinic' });
    // one staff creation so the audit journal has a STAFF_CREATED entry
    const created = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(owner.accessToken))
      .send({ name: 'Audited Staff', email: `audited-${Date.now()}@yirfo.bf`, role: 'RECEPTIONIST' });
    assert.equal(created.status, 201);
  });

  it('GET/PATCH /admin/clinics/me — the code is present and immutable (R33)', async () => {
    const me = await request(app)
      .get('/api/v1/admin/clinics/me')
      .set(await bearer(owner.accessToken));
    assert.equal(me.status, 200);
    assert.match(me.body.data.code, /^[A-HJ-NP-Z2-9]{6}$/);
    assert.equal(me.body.data.ownerId, owner.userId);

    const patched = await request(app)
      .patch('/api/v1/admin/clinics/me')
      .set(await bearer(owner.accessToken))
      .send({ city: 'Bobo-Dioulasso', isListed: false, code: 'HACKED' });
    assert.equal(patched.status, 200);
    assert.equal(patched.body.data.city, 'Bobo-Dioulasso');
    assert.equal(patched.body.data.isListed, false);
    assert.equal(patched.body.data.code, me.body.data.code); // unchanged
    assert.equal(patched.body.data.status, 'ACTIVE'); // status is platform-owned

    // US57 — an unlisted clinic disappears from the public list…
    const list = await request(app)
      .get('/api/v1/clinics')
      .set(await bearer(await makePatient().then((p) => p.accessToken)));
    assert.ok(!list.body.data.some((c: any) => c.id === owner.clinic._id.toString()));
    // …but remains reachable by its id (code/QR door stays open).
    const detail = await request(app)
      .get(`/api/v1/clinics/${owner.clinic._id}`)
      .set(await bearer(await makePatient().then((p) => p.accessToken)));
    assert.equal(detail.status, 200);
  });

  it('422 on overlapping schedule windows; PUT scope is my clinic', async () => {
    const doctor = await seedDoctor(owner.clinic._id.toString());
    const overlap = await request(app)
      .put(`/api/v1/admin/doctors/${doctor._id}/schedule`)
      .set(await bearer(owner.accessToken))
      .send({
        schedule: [
          { weekday: 1, start: '08:00', end: '12:00' },
          { weekday: 1, start: '10:00', end: '14:00' },
        ],
      });
    assert.equal(overlap.status, 422);

    const good = await request(app)
      .put(`/api/v1/admin/doctors/${doctor._id}/schedule`)
      .set(await bearer(owner.accessToken))
      .send({
        schedule: [
          { weekday: 1, start: '08:00', end: '12:00' },
          { weekday: 1, start: '14:00', end: '18:00' },
        ],
        slotMinutes: 15,
      });
    assert.equal(good.status, 200);
    assert.equal(good.body.data.slotMinutes, 15);
  });

  it('scoped stats + clinic-scoped audit journal (R21/R31)', async () => {
    const stats = await request(app).get('/api/v1/admin/stats').set(await bearer(owner.accessToken));
    assert.equal(stats.status, 200);
    assert.equal(stats.body.data.clinic.status, 'ACTIVE');
    assert.ok(stats.body.data.doctors >= 1);
    assert.ok(stats.body.data.staff >= 1);
    assert.equal(typeof stats.body.data.patientsToday, 'number');

    const logs = await request(app)
      .get('/api/v1/admin/audit-logs?action=STAFF_CREATED')
      .set(await bearer(owner.accessToken));
    assert.equal(logs.status, 200);
    assert.ok(logs.body.data.length >= 1);
    assert.ok(logs.body.data.every((log: any) => log.action === 'STAFF_CREATED'));

    const dbEntries = await AuditLog.find({ clinicId: owner.clinic._id, action: 'STAFF_CREATED' }).lean();
    assert.equal(logs.body.data.length, dbEntries.length);
  });

  it('keeps paginated user listings under the 300 ms p95 target on representative data', async () => {
    await User.insertMany(
      [...Array(200)].map((_, index) => ({
        name: `Performance staff ${index}`,
        email: uniqueEmail('admin-list-perf'),
        passwordHash: owner.owner.passwordHash,
        role: 'RECEPTIONIST' as const,
        clinicId: owner.clinic._id,
        mustChangePassword: false,
        createdBy: 'test:performance',
      })),
    );

    const durations: number[] = [];
    for (let index = 0; index < 20; index += 1) {
      const startedAt = performance.now();
      const response = await request(app)
        .get('/api/v1/admin/users?page=1&limit=50')
        .set(await bearer(owner.accessToken));
      durations.push(performance.now() - startedAt);
      assert.equal(response.status, 200);
      assert.equal(response.body.data.length, 50);
    }
    durations.sort((left, right) => left - right);
    const p95 = durations[Math.ceil(durations.length * 0.95) - 1]!;
    assert.ok(p95 < 300, `p95 ${p95.toFixed(1)} ms exceeds the 300 ms SRS target`);
  });
});

describe('R26–R30 — clinic images (S3-gated)', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  let owner: Awaited<ReturnType<typeof makeClinicWithOwner>>;

  before(async () => {
    owner = await makeClinicWithOwner({ name: 'Images Clinic' });
  });

  it('422 for a forbidden type', async () => {
    const res = await request(app)
      .post('/api/v1/admin/clinics/me/images/upload-url')
      .set(await bearer(owner.accessToken))
      .send({ kind: 'LOGO', contentType: 'image/svg+xml', sizeBytes: 1000 });
    assert.equal(res.status, 422);
  });

  it('422 for an oversized logo (R27: 2 MB cap)', async () => {
    const res = await request(app)
      .post('/api/v1/admin/clinics/me/images/upload-url')
      .set(await bearer(owner.accessToken))
      .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 3 * 1024 * 1024 });
    assert.equal(res.status, 422);
  });

  it('503 S3_NOT_CONFIGURED when storage credentials are absent (documented)', async () => {
    const res = await request(app)
      .post('/api/v1/admin/clinics/me/images/upload-url')
      .set(await bearer(owner.accessToken))
      .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1000 });
    assert.equal(res.status, 503);
    assert.equal(res.body.error.code, 'S3_NOT_CONFIGURED');
  });
});
