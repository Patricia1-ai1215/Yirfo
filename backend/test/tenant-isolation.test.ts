import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  bearer,
  createUserDirect,
  makeClinicWithOwner,
  makePatient,
  makeStaff,
  makeSuperAdmin,
  seedClinic,
  seedDoctor,
  setupDb,
  STRONG_PASSWORD,
  teardownDb,
} from './helpers.js';
import { Clinic } from '../src/modules/clinics/clinic.model.js';
import { User } from '../src/modules/auth/user.model.js';
import { AuditLog } from '../src/modules/audit/audit-log.model.js';

// R31/R36/R37 — tenant isolation for ADMINs and owner protection.
// "The admin of clinic A reads, creates and modifies NOTHING in clinic B, on
// every /admin route" — and since section 5 of the cahier, an object of
// another clinic answers 404 (its existence is never revealed).

describe('R31 — an admin can do nothing on another clinic', () => {
  before(setupDb);
  after(teardownDb);

  let clinicA: Awaited<ReturnType<typeof seedClinic>>;
  let clinicB: Awaited<ReturnType<typeof seedClinic>>;
  let adminA: Awaited<ReturnType<typeof makeClinicWithOwner>>;
  let ownerB: Awaited<ReturnType<typeof makeClinicWithOwner>>;
  let doctorB: Awaited<ReturnType<typeof seedDoctor>>;

  before(async () => {
    adminA = await makeClinicWithOwner({ name: 'Isolation A' });
    clinicA = adminA.clinic;
    ownerB = await makeClinicWithOwner({ name: 'Isolation B' });
    clinicB = ownerB.clinic;
    doctorB = await seedDoctor(clinicB._id.toString(), { fullName: 'Dr Isolation B' });
    await makeStaff('RECEPTIONIST', { clinicId: clinicB._id.toString() });
  });

  it('GET /admin/clinics/<B> → 404; GET /admin/clinics/me → own clinic', async () => {
    const foreign = await request(app)
      .get(`/api/v1/admin/clinics/${clinicB._id}`)
      .set(await bearer(adminA.accessToken));
    assert.equal(foreign.status, 404);

    const own = await request(app)
      .get('/api/v1/admin/clinics/me')
      .set(await bearer(adminA.accessToken));
    assert.equal(own.status, 200);
    assert.equal(own.body.data.id, clinicA._id.toString());
    assert.equal(own.body.data.code, (clinicA as any).code);
  });

  it('PATCH /admin/clinics/<B> → 404', async () => {
    const res = await request(app)
      .patch(`/api/v1/admin/clinics/${clinicB._id}`)
      .set(await bearer(adminA.accessToken))
      .send({ name: 'Hacked Name' });
    assert.equal(res.status, 404);
    const untouched = await Clinic.findById(clinicB._id).lean();
    assert.equal(untouched!.name, 'Isolation B');
  });

  it('transfer-ownership on another clinic id → 404', async () => {
    const target = await makeStaff('ADMIN', { clinicId: clinicA._id.toString() });
    const res = await request(app)
      .post(`/api/v1/admin/clinics/${clinicB._id}/transfer-ownership`)
      .set(await bearer(adminA.accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: target.userId });
    assert.equal(res.status, 404);
  });

  it('POST /admin/clinics/<B>/doctors → 404', async () => {
    const res = await request(app)
      .post(`/api/v1/admin/clinics/${clinicB._id}/doctors`)
      .set(await bearer(adminA.accessToken))
      .send({
        fullName: 'Dr Pirate',
        speciality: 'Médecine générale',
        slotMinutes: 20,
        schedule: [{ weekday: 1, start: '08:00', end: '12:00' }],
      });
    assert.equal(res.status, 404);
    const doctors = await request(app)
      .get(`/api/v1/clinics/${clinicB._id}/doctors`)
      .set(await bearer(ownerB.accessToken));
    assert.ok(!doctors.body.data.some((d: any) => d.fullName === 'Dr Pirate'));
  });

  it('PUT /admin/doctors/<B-doctor>/schedule → 404', async () => {
    const res = await request(app)
      .put(`/api/v1/admin/doctors/${doctorB._id}/schedule`)
      .set(await bearer(adminA.accessToken))
      .send({ schedule: [{ weekday: 1, start: '09:00', end: '17:00' }] });
    assert.equal(res.status, 404);
  });

  it('PATCH /admin/users/<B-user> and reset-password → 404', async () => {
    const patch = await request(app)
      .patch(`/api/v1/admin/users/${ownerB.userId}`)
      .set(await bearer(adminA.accessToken))
      .send({ isActive: false });
    assert.equal(patch.status, 404);
    assert.equal((await request(app).post('/api/v1/auth/refresh').send({ refreshToken: ownerB.refreshToken })).status, 200);

    const reset = await request(app)
      .post(`/api/v1/admin/users/${ownerB.userId}/reset-password`)
      .set(await bearer(adminA.accessToken));
    assert.equal(reset.status, 404);
  });

  it('image routes of another clinic → 404', async () => {
    const res = await request(app)
      .post(`/api/v1/admin/clinics/${clinicB._id}/images/upload-url`)
      .set(await bearer(adminA.accessToken))
      .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1000 });
    assert.equal(res.status, 404);
  });

  it('the audit journal only shows MY clinic entries (R40)', async () => {
    // Generate one action in each clinic.
    await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(adminA.accessToken))
      .send({ name: 'Staff A', email: `staffA-${Date.now()}@test.dev`, role: 'RECEPTIONIST' });
    await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(ownerB.accessToken))
      .send({ name: 'Staff B', email: `staffB-${Date.now()}@test.dev`, role: 'RECEPTIONIST' });

    const logs = await request(app)
      .get('/api/v1/admin/audit-logs')
      .set(await bearer(adminA.accessToken));
    assert.equal(logs.status, 200);
    assert.ok(logs.body.data.length >= 1);
    assert.ok(
      logs.body.data.every((log: any) => log.clinicId === clinicA._id.toString()),
      'admin A must never see an entry from clinic B',
    );
  });

  it('stats are scoped to MY clinic only', async () => {
    await seedDoctor(clinicA._id.toString(), { fullName: 'Dr Isolation A' });
    await seedDoctor(clinicB._id.toString(), { fullName: 'Dr B Bis' });

    const stats = await request(app).get('/api/v1/admin/stats').set(await bearer(adminA.accessToken));
    assert.equal(stats.status, 200);
    assert.equal(stats.body.data.doctors, 1); // only clinic A's doctor
    assert.equal(stats.body.data.clinic.status, 'ACTIVE');
  });
});

describe('R36 — ownership is protected', () => {
  before(setupDb);
  after(teardownDb);

  it('a non-owner admin cannot create an ADMIN account (403)', async () => {
    const { clinic, accessToken: ownerToken } = await makeClinicWithOwner({ name: 'OwnerGate Clinic' });
    const notOwner = await makeStaff('ADMIN', { clinicId: clinic._id.toString(), isOwner: false });

    const denied = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(notOwner.accessToken))
      .send({ name: 'Admin Fantôme', email: `ghost-${Date.now()}@test.dev`, role: 'ADMIN' });
    assert.equal(denied.status, 403);

    const allowed = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(ownerToken))
      .send({ name: 'Admin Invité', email: `invited-${Date.now()}@test.dev`, role: 'ADMIN' });
    assert.equal(allowed.status, 201);
    assert.equal(allowed.body.data.user.role, 'ADMIN');
  });

  it('the owner cannot be deactivated or have their password reset by another admin', async () => {
    const { clinic, userId: ownerId } = await makeClinicWithOwner({ name: 'OwnerShield Clinic' });
    const otherAdmin = await makeStaff('ADMIN', { clinicId: clinic._id.toString(), isOwner: false });

    const deactivate = await request(app)
      .patch(`/api/v1/admin/users/${ownerId}`)
      .set(await bearer(otherAdmin.accessToken))
      .send({ isActive: false });
    assert.equal(deactivate.status, 409);
    assert.equal(deactivate.body.error.code, 'OWNER_PROTECTED');

    const reset = await request(app)
      .post(`/api/v1/admin/users/${ownerId}/reset-password`)
      .set(await bearer(otherAdmin.accessToken));
    assert.equal(reset.status, 409);
    assert.equal(reset.body.error.code, 'OWNER_PROTECTED');
  });

  it('the last active administrator of a clinic cannot be deactivated (R37)', async () => {
    const { userId, accessToken } = await makeClinicWithOwner({ name: 'LastAdmin Clinic' });
    const res = await request(app)
      .patch(`/api/v1/admin/users/${userId}`)
      .set(await bearer(accessToken))
      .send({ isActive: false });
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'LAST_ADMIN');
  });
});

describe('R36 — transfer-ownership', () => {
  before(setupDb);
  after(teardownDb);

  it('full happy path: password re-entry, isOwner swap, clinic.ownerId updated, audit entry', async () => {
    const { clinic, userId, accessToken } = await makeClinicWithOwner({ name: 'Transfer Clinic' });
    const successor = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(accessToken))
      .send({ name: 'Nouveau Proprio', email: `successor-${Date.now()}@test.dev`, role: 'ADMIN' });
    assert.equal(successor.status, 201);
    const successorId = successor.body.data.user.id;

    const res = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: successorId });
    assert.equal(res.status, 204);

    const oldOwner = await request(app)
      .get('/api/v1/admin/clinics/me')
      .set(await bearer(accessToken));
    assert.equal(oldOwner.status, 200);

    const dbOld = await User.findById(userId).lean();
    const dbNew = await User.findById(successorId).lean();
    assert.equal(dbOld!.isOwner, false);
    assert.equal(dbNew!.isOwner, true);

    const dbClinic = await Clinic.findById(clinic._id).lean();
    assert.equal(String(dbClinic!.ownerId), successorId);

    const entry = await AuditLog.findOne({ clinicId: clinic._id, action: 'OWNERSHIP_TRANSFERRED' }).lean();
    assert.ok(entry);
    assert.equal(String(entry!.targetUserId), successorId);
  });

  it('401 when the re-entered password is wrong', async () => {
    const { accessToken } = await makeClinicWithOwner({ name: 'WrongPass Clinic' });
    const successor = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(accessToken))
      .send({ name: 'Sam', email: `s-${Date.now()}@test.dev`, role: 'ADMIN' });

    const res = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: 'WrongPassword1!', targetUserId: successor.body.data.user.id });
    assert.equal(res.status, 401);
    assert.equal(res.body.error.code, 'INVALID_CREDENTIALS');
  });

  it('404 when the target belongs to another clinic', async () => {
    const { accessToken } = await makeClinicWithOwner({ name: 'CrossClinic Owner' });
    const foreign = await makeStaff('ADMIN', { clinicId: (await seedClinic({ name: 'Autre Clinique' }))._id.toString() });

    const res = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: foreign.userId });
    assert.equal(res.status, 404);
  });

  it('409 when the target is not an active ADMIN of the clinic', async () => {
    const { clinic, accessToken } = await makeClinicWithOwner({ name: 'NotAdmin Target' });
    const receptionist = await makeStaff('RECEPTIONIST', { clinicId: clinic._id.toString() });

    const notAdmin = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: receptionist.userId });
    assert.equal(notAdmin.status, 409);

    // An INACTIVE admin is not a valid target either (created directly —
    // an inactive account cannot log in, so no session is issued).
    const inactive = await createUserDirect('ADMIN', { clinicId: clinic._id, isActive: false });
    const inactiveRes = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: (inactive as any)._id.toString() });
    assert.equal(inactiveRes.status, 409);
  });

  it('409 when transferring to oneself', async () => {
    const { userId, accessToken } = await makeClinicWithOwner({ name: 'SelfTransfer Clinic' });
    const res = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: userId });
    assert.equal(res.status, 409);
  });

  it('a non-owner admin cannot transfer ownership (403)', async () => {
    const { clinic, accessToken: ownerToken } = await makeClinicWithOwner({ name: 'NonOwner Transfer' });
    const notOwner = await makeStaff('ADMIN', { clinicId: clinic._id.toString(), isOwner: false });
    const successor = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(ownerToken))
      .send({ name: 'S2', email: `s2-${Date.now()}@test.dev`, role: 'ADMIN' });

    const res = await request(app)
      .post('/api/v1/admin/clinics/me/transfer-ownership')
      .set(await bearer(notOwner.accessToken))
      .send({ password: STRONG_PASSWORD, targetUserId: successor.body.data.user.id });
    assert.equal(res.status, 403);
  });
});

describe('R35 — a patient with history in a suspended clinic keeps reading it', () => {
  before(setupDb);
  after(teardownDb);

  it('history stays readable while new tickets are refused', async () => {
    const { clinic } = await makeClinicWithOwner({ name: 'History Clinic' });
    const patient = await makePatient();
    await request(app).post(`/api/v1/clinics/${clinic._id}/tickets`).set(await bearer(patient.accessToken));

    const superAdmin = await makeSuperAdmin();
    await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({ reason: 'suspend-history' });

    // New ticket: refused. History: still readable (patient data is global).
    const newTicket = await request(app)
      .post(`/api/v1/clinics/${clinic._id}/tickets`)
      .set(await bearer(patient.accessToken));
    assert.equal(newTicket.status, 403);

    const visits = await request(app)
      .get('/api/v1/patients/me/visits')
      .set(await bearer(patient.accessToken));
    assert.equal(visits.status, 200);
  });

  it('a patient account never becomes staff through any public endpoint (R39)', async () => {
    const res = await request(app)
      .post('/api/v1/auth/register')
      .send({
        name: 'Super Wanna Be',
        email: `evil-${Date.now()}@test.dev`,
        password: STRONG_PASSWORD,
        role: 'SUPER_ADMIN',
        clinicId: 'anything',
      });
    assert.equal(res.status, 201);
    assert.equal(res.body.user.role, 'PATIENT');
  });
});
