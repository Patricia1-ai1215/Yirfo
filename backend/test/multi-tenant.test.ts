import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  bearer,
  makePatient,
  makeStaff,
  onboardClinicFixture,
  seedDoctor,
  setupDb,
  teardownDb,
  useFrozenClock,
} from './helpers.js';

describe('Multi-tenant isolation, clinic onboarding & SUPER_ADMIN', () => {
  before(setupDb);
  after(teardownDb);
  useFrozenClock();

  let clinicA: Awaited<ReturnType<typeof onboardClinicFixture>>;
  let clinicB: Awaited<ReturnType<typeof onboardClinicFixture>>;
  let staffBUserId: string;
  let doctorBId: string;
  let superAdmin: Awaited<ReturnType<typeof makeStaff>>;

  before(async () => {
    clinicA = await onboardClinicFixture('Clinique Alpha');
    clinicB = await onboardClinicFixture('Clinique Beta');
    superAdmin = await makeStaff('SUPER_ADMIN');

    // Create staff and doctor inside Clinic B
    const staffRes = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(clinicB.accessToken))
      .send({
        name: 'Dr Beta',
        email: `dr.beta.${Date.now()}@yirfo.bf`,
        role: 'DOCTOR',
        doctor: {
          speciality: 'Généraliste',
          room: 'Salle 1',
          slotMinutes: 20,
          schedule: [{ weekday: 1, start: '08:00', end: '12:00' }],
        },
      });
    assert.equal(staffRes.status, 201);
    staffBUserId = staffRes.body.data.user.id;
    doctorBId = staffRes.body.data.user.doctorId;

    // Also add a doctor to Clinic A with the SAME room name "Salle 1" (per-clinic uniqueness)
    const docARes = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(clinicA.accessToken))
      .send({
        name: 'Dr Alpha',
        email: `dr.alpha.${Date.now()}@yirfo.bf`,
        role: 'DOCTOR',
        doctor: {
          speciality: 'Pédiatrie',
          room: 'Salle 1',
          slotMinutes: 20,
          schedule: [{ weekday: 1, start: '08:00', end: '12:00' }],
        },
      });
    assert.equal(docARes.status, 201);
  });

  it('onboard-clinic sets isOwner=true and binds clinicId to the created clinic', () => {
    assert.equal(clinicA.user.isOwner, true);
    assert.equal(clinicA.user.clinicId, clinicA.clinic.id);
    assert.equal(clinicA.clinic.ownerId, clinicA.user.id);
  });

  it('Admin A cannot read, create, modify or deactivate Clinic B resources', async () => {
    // 1. Admin A listUsers only sees Clinic A users, never Clinic B's Dr Beta
    const listA = await request(app).get('/api/v1/admin/users').set(await bearer(clinicA.accessToken));
    assert.equal(listA.status, 200);
    assert.ok(listA.body.data.every((u: any) => u.clinicId === clinicA.clinic.id));
    assert.ok(!listA.body.data.some((u: any) => u.id === staffBUserId));

    // 2. Passing clinicId in body is stripped — staff is still created inside Clinic A
    const createInBody = await request(app)
      .post('/api/v1/admin/users')
      .set(await bearer(clinicA.accessToken))
      .send({
        name: 'Recep A',
        email: `recep.a.${Date.now()}@yirfo.bf`,
        role: 'RECEPTIONIST',
        clinicId: clinicB.clinic.id,
      });
    assert.equal(createInBody.status, 201);
    assert.equal(createInBody.body.data.user.clinicId, clinicA.clinic.id);

    // 3. Admin A cannot update or reset password of Clinic B's staff -> 404
    const patchBUser = await request(app)
      .patch(`/api/v1/admin/users/${staffBUserId}`)
      .set(await bearer(clinicA.accessToken))
      .send({ isActive: false });
    assert.equal(patchBUser.status, 404);

    const resetBUser = await request(app)
      .post(`/api/v1/admin/users/${staffBUserId}/reset-password`)
      .set(await bearer(clinicA.accessToken));
    assert.equal(resetBUser.status, 404);

    // 4. Admin A cannot update Clinic B profile, add doctor to B, or upload image to B -> 403
    const patchBClinic = await request(app)
      .patch(`/api/v1/admin/clinics/${clinicB.clinic.id}`)
      .set(await bearer(clinicA.accessToken))
      .send({ name: 'Hacked Name' });
    assert.equal(patchBClinic.status, 403);

    const addDocToB = await request(app)
      .post(`/api/v1/admin/clinics/${clinicB.clinic.id}/doctors`)
      .set(await bearer(clinicA.accessToken))
      .send({ fullName: 'Intruder', speciality: 'None' });
    assert.equal(addDocToB.status, 403);

    const imgUploadB = await request(app)
      .post(`/api/v1/admin/clinics/${clinicB.clinic.id}/images/upload-url`)
      .set(await bearer(clinicA.accessToken))
      .send({ kind: 'LOGO', contentType: 'image/png', sizeBytes: 1000 });
    assert.equal(imgUploadB.status, 403);

    // 5. Admin A cannot update Clinic B doctor's schedule -> 404
    const schedB = await request(app)
      .put(`/api/v1/admin/doctors/${doctorBId}/schedule`)
      .set(await bearer(clinicA.accessToken))
      .send({ schedule: [{ weekday: 2, start: '09:00', end: '11:00' }] });
    assert.equal(schedB.status, 404);

    // 6. Admin A audit logs never contain Clinic B entries
    const logsA = await request(app).get('/api/v1/admin/audit-logs').set(await bearer(clinicA.accessToken));
    assert.equal(logsA.status, 200);
    assert.ok(logsA.body.data.every((l: any) => l.clinicId === clinicA.clinic.id));
  });

  it('SUPER_ADMIN can create, list, suspend and reactivate clinics — and cannot access patient data', async () => {
    // List clinics
    const list = await request(app).get('/api/v1/super-admin/clinics').set(await bearer(superAdmin.accessToken));
    assert.equal(list.status, 200);
    assert.ok(list.body.data.length >= 2);

    // Non-SUPER_ADMIN cannot use /super-admin/*
    const forbiddenAdmin = await request(app)
      .get('/api/v1/super-admin/clinics')
      .set(await bearer(clinicA.accessToken));
    assert.equal(forbiddenAdmin.status, 403);

    // SUPER_ADMIN cannot read patient/staff/admin data
    for (const path of [
      '/api/v1/appointments/me',
      '/api/v1/tickets/me',
      '/api/v1/patients/me/visits',
      '/api/v1/doctors/me/today',
      '/api/v1/admin/users',
      `/api/v1/clinics/${clinicA.clinic.id}/queue`,
      `/api/v1/clinics/${clinicA.clinic.id}/appointments?date=2026-12-07`,
    ]) {
      const res = await request(app).get(path).set(await bearer(superAdmin.accessToken));
      assert.equal(res.status, 403, `Expected 403 for SUPER_ADMIN on ${path}, got ${res.status}`);
    }

    // Suspend Clinic B -> patient cannot take ticket, staff cannot use API -> 403 CLINIC_SUSPENDED
    const suspend = await request(app)
      .patch(`/api/v1/super-admin/clinics/${clinicB.clinic.id}/status`)
      .set(await bearer(superAdmin.accessToken))
      .send({ isActive: false });
    assert.equal(suspend.status, 200);
    assert.equal(suspend.body.data.isActive, false);

    const patient = await makePatient();
    const ticketRes = await request(app)
      .post(`/api/v1/clinics/${clinicB.clinic.id}/tickets`)
      .set(await bearer(patient.accessToken));
    assert.equal(ticketRes.status, 403);
    assert.equal(ticketRes.body.error.code, 'CLINIC_SUSPENDED');

    const adminBProbe = await request(app).get('/api/v1/admin/stats').set(await bearer(clinicB.accessToken));
    assert.equal(adminBProbe.status, 403);
    assert.equal(adminBProbe.body.error.code, 'CLINIC_SUSPENDED');

    // Reactivate Clinic B -> ticket works again
    const reactivate = await request(app)
      .patch(`/api/v1/super-admin/clinics/${clinicB.clinic.id}/status`)
      .set(await bearer(superAdmin.accessToken))
      .send({ isActive: true });
    assert.equal(reactivate.status, 200);
    assert.equal(reactivate.body.data.isActive, true);

    const ticketOk = await request(app)
      .post(`/api/v1/clinics/${clinicB.clinic.id}/tickets`)
      .set(await bearer(patient.accessToken));
    assert.equal(ticketOk.status, 201);

    // Seed doctor helper still works in Clinic A
    const extraDoc = await seedDoctor(clinicA.clinic.id);
    assert.ok(extraDoc._id);
  });
});
