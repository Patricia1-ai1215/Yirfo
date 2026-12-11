import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  bearer,
  clearDb,
  makeClinicWithOwner,
  makePatient,
  setupDb,
  STRONG_PASSWORD,
  teardownDb,
} from './helpers.js';
import { StaffInvitation } from '../src/modules/staff-invitations/staff-invitation.model.js';
import { User } from '../src/modules/auth/user.model.js';
import { Doctor } from '../src/modules/doctors/doctor.model.js';

const ADMIN_API = '/api/v1/admin/staff-invitations';
const ACCEPT_API = '/api/v1/clinics/staff-invitations/accept';

before(setupDb);
after(teardownDb);
beforeEach(clearDb);

async function registerWithEmail(email: string) {
  const response = await request(app)
    .post('/api/v1/auth/register')
    .send({ name: 'Awa Kaboré', email, password: STRONG_PASSWORD });
  assert.equal(response.status, 201);
  return response.body as { user: { id: string; role: string }; accessToken: string };
}

describe('staff invitations', () => {
  it('converts the invited patient to a clinic receptionist exactly once', async () => {
    const owner = await makeClinicWithOwner();
    const email = 'receptionist@test.dev';
    const patient = await registerWithEmail(email);

    const created = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email, role: 'RECEPTIONIST' });

    assert.equal(created.status, 201);
    assert.equal(created.body.data.email, email);
    assert.equal(created.body.data.role, 'RECEPTIONIST');
    assert.equal(created.body.data.token.length, 43);
    assert.ok(created.body.data.expiresAt);

    const stored = await StaffInvitation.findOne({ email }).lean();
    assert.ok(stored);
    assert.notEqual(stored.tokenHash, created.body.data.token);
    assert.equal(stored.status, 'PENDING');

    const accepted = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(patient.accessToken))
      .send({ token: created.body.data.token });

    assert.equal(accepted.status, 200);
    assert.equal(accepted.body.data.user.id, patient.user.id);
    assert.equal(accepted.body.data.user.role, 'RECEPTIONIST');
    assert.equal(accepted.body.data.user.clinicId, owner.clinic._id.toString());

    const current = await request(app)
      .get('/api/v1/auth/me')
      .set(await bearer(patient.accessToken));
    assert.equal(current.body.user.role, 'RECEPTIONIST');

    const replayPatient = await makePatient();
    const replay = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(replayPatient.accessToken))
      .send({ token: created.body.data.token });
    assert.equal(replay.status, 404);
  });

  it('creates a linked doctor profile with the invited clinic schedule', async () => {
    const owner = await makeClinicWithOwner();
    const email = 'doctor@test.dev';
    const patient = await registerWithEmail(email);

    const created = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({
        email,
        role: 'DOCTOR',
        doctor: {
          speciality: 'Cardiologie',
          slotMinutes: 30,
          schedule: [{ weekday: 1, start: '08:00', end: '12:00' }],
        },
      });
    assert.equal(created.status, 201);

    const accepted = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(patient.accessToken))
      .send({ token: created.body.data.token });

    assert.equal(accepted.status, 200);
    assert.equal(accepted.body.data.user.role, 'DOCTOR');
    assert.ok(accepted.body.data.user.doctorId);

    const doctor = await Doctor.findById(accepted.body.data.user.doctorId).lean();
    assert.equal(doctor?.clinicId.toString(), owner.clinic._id.toString());
    assert.equal(doctor?.userId?.toString(), patient.user.id);
    assert.equal(doctor?.speciality, 'Cardiologie');
    assert.equal(doctor?.slotMinutes, 30);
    assert.deepEqual(doctor?.schedule, [{ weekday: 1, start: '08:00', end: '12:00' }]);
  });

  it('binds only the email invited by an ADMIN and allows reissuing safely', async () => {
    const owner = await makeClinicWithOwner();
    const targetEmail = 'target@test.dev';
    const target = await registerWithEmail(targetEmail);
    const otherPatient = await makePatient();

    const first = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: targetEmail, role: 'RECEPTIONIST' });
    const second = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: targetEmail, role: 'DOCTOR', doctor: { speciality: 'Pédiatrie' } });

    assert.equal(first.status, 201);
    assert.equal(second.status, 201);
    assert.equal(
      (await StaffInvitation.findOne({ tokenHash: { $exists: true }, email: targetEmail, status: 'PENDING' }).lean())
        ?.role,
      'DOCTOR',
    );

    const revoked = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(target.accessToken))
      .send({ token: first.body.data.token });
    assert.equal(revoked.status, 404);

    const wrongAccount = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(otherPatient.accessToken))
      .send({ token: second.body.data.token });
    assert.equal(wrongAccount.status, 403);

    const accepted = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(target.accessToken))
      .send({ token: second.body.data.token });
    assert.equal(accepted.status, 200);
    assert.equal(accepted.body.data.user.role, 'DOCTOR');
  });

  it('rejects non-admin invitation creation, missing doctor metadata, and non-patient acceptance', async () => {
    const owner = await makeClinicWithOwner();
    const patient = await makePatient();

    const forbidden = await request(app)
      .post(ADMIN_API)
      .set(await bearer(patient.accessToken))
      .send({ email: 'someone@test.dev', role: 'RECEPTIONIST' });
    assert.equal(forbidden.status, 403);

    const missingDoctor = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: 'doctor@test.dev', role: 'DOCTOR' });
    assert.equal(missingDoctor.status, 422);

    const invitation = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: 'staff@test.dev', role: 'RECEPTIONIST' });
    assert.equal(invitation.status, 201);

    const staff = await request(app)
      .post('/api/v1/auth/register')
      .send({ name: 'Another Patient', email: 'other@test.dev', password: STRONG_PASSWORD });
    assert.equal(staff.status, 201);
    const accept = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(staff.body.accessToken))
      .send({ token: invitation.body.data.token });
    assert.equal(accept.status, 403);

    const invalid = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(patient.accessToken))
      .send({ token: 'not-a-valid-token-at-all' });
    assert.equal(invalid.status, 422);
  });

  it('rejects duplicate invitations when the email already belongs to clinic staff', async () => {
    const owner = await makeClinicWithOwner();
    const staff = await makePatient();
    await User.findByIdAndUpdate(staff.userId, {
      $set: { role: 'RECEPTIONIST', clinicId: owner.clinic._id },
    });

    const response = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: (await User.findById(staff.userId).lean())!.email, role: 'RECEPTIONIST' });
    assert.equal(response.status, 409);
  });

  it('rejects invitations after their expiry time', async () => {
    const owner = await makeClinicWithOwner();
    const patient = await registerWithEmail('expired-invite@test.dev');
    const invitation = await request(app)
      .post(ADMIN_API)
      .set(await bearer(owner.accessToken))
      .send({ email: 'expired-invite@test.dev', role: 'RECEPTIONIST' });
    assert.equal(invitation.status, 201);

    await StaffInvitation.updateOne(
      { email: 'expired-invite@test.dev' },
      { $set: { expiresAt: new Date(Date.now() - 1000) } },
    );

    const response = await request(app)
      .post(ACCEPT_API)
      .set(await bearer(patient.accessToken))
      .send({ token: invitation.body.data.token });
    assert.equal(response.status, 404);
  });
});
