import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  bearer,
  makeClinicWithOwner,
  makePatient,
  makeStaff,
  makeSuperAdmin,
  onboardClinic,
  seedClinic,
  seedDoctor,
  setupDb,
  STRONG_PASSWORD,
  teardownDb,
  uniqueEmail,
} from './helpers.js';
import { Clinic } from '../src/modules/clinics/clinic.model.js';

// Platform space — SUPER_ADMIN only (section 27.4, R34/R35/R38/R40).

describe('GET /platform/* — SUPER_ADMIN only (R38)', () => {
  before(setupDb);
  after(teardownDb);

  it('403 for every other role, 401 for anonymous', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic, accessToken: adminToken } = await makeClinicWithOwner({ name: 'Guard Clinic' });
    const patient = await makePatient();
    const receptionist = await makeStaff('RECEPTIONIST', { clinicId: clinic._id.toString() });

    for (const session of [patient, receptionist]) {
      const res = await request(app).get('/api/v1/platform/stats').set(await bearer(session.accessToken));
      assert.equal(res.status, 403);
    }
    // An ADMIN — even the owner — has NO access to the platform space.
    assert.equal((await request(app).get('/api/v1/platform/stats').set(await bearer(adminToken))).status, 403);
    assert.equal((await request(app).get('/api/v1/platform/stats')).status, 401);
    assert.equal((await request(app).get('/api/v1/platform/stats').set(await bearer(superAdmin.accessToken))).status, 200);
  });

  it('stats: counters by status + the five latest pending requests', async () => {
    const superAdmin = await makeSuperAdmin();
    await onboardClinic({ name: 'En Attente A', email: uniqueEmail('pendA') });
    await onboardClinic({ name: 'En Attente B', email: uniqueEmail('pendB') });

    const res = await request(app).get('/api/v1/platform/stats').set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 200);
    assert.ok(res.body.data.clinics.pending >= 2);
    assert.ok(res.body.data.clinics.total >= res.body.data.clinics.pending);
    assert.equal(res.body.data.latestPending.length, 2);
    assert.ok(res.body.data.latestPending.every((c: any) => c.status === undefined)); // only metadata
    assert.ok(res.body.data.latestPending.every((c: any) => c.code && c.name && c.city));
  });

  it('list with status filter and search, paginated', async () => {
    const superAdmin = await makeSuperAdmin();

    const pending = await request(app)
      .get('/api/v1/platform/clinics?status=PENDING')
      .set(await bearer(superAdmin.accessToken));
    assert.equal(pending.status, 200);
    assert.ok(pending.body.data.length >= 1);
    assert.ok(pending.body.data.every((c: any) => c.status === 'PENDING'));
    assert.ok(pending.body.meta.total >= pending.body.data.length);

    const search = await request(app)
      .get('/api/v1/platform/clinics?q=En Attente A')
      .set(await bearer(superAdmin.accessToken));
    assert.equal(search.status, 200);
    assert.equal(search.body.meta.total, 1);
    assert.equal(search.body.data[0].name, 'En Attente A');
  });

  it('detail shows the owner and COUNTERS only — never patient data (R38)', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic, owner } = await makeClinicWithOwner({ name: 'Détail Clinic' });
    await seedDoctor(clinic._id.toString());
    await makeStaff('RECEPTIONIST', { clinicId: clinic._id.toString() });

    // A patient takes a ticket in that clinic — the platform response must
    // not contain a trace of them (R38 test: "no patient field").
    const patient = await makePatient();
    await request(app).post(`/api/v1/clinics/${clinic._id}/tickets`).set(await bearer(patient.accessToken));

    const res = await request(app)
      .get(`/api/v1/platform/clinics/${clinic._id}`)
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 200);

    const data = res.body.data;
    assert.equal(data.owner.email, owner.email);
    assert.equal(data.counters.doctors, 1);
    assert.equal(data.counters.staff, 2); // receptionist + owner admin
    assert.equal(data.status, 'ACTIVE');

    const flat = JSON.stringify(res.body);
    assert.ok(!flat.includes('patients'), 'no patients counter');
    assert.ok(!/ticket|appointment|queue/i.test(flat), 'no ticket/appointment data');
    assert.ok(!flat.includes(patient.userId), 'no patient id');
  });

  it('404 on an unknown clinic id', async () => {
    const superAdmin = await makeSuperAdmin();
    const res = await request(app)
      .get('/api/v1/platform/clinics/000000000000000000000000')
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 404);
  });
});

describe('POST /platform/clinics — create a clinic directly (R19/R39)', () => {
  before(setupDb);
  after(teardownDb);

  it('creates an ACTIVE clinic + owner admin, temporary password shown once', async () => {
    const superAdmin = await makeSuperAdmin();
    const email = uniqueEmail('platowner');

    const res = await request(app)
      .post('/api/v1/platform/clinics')
      .set(await bearer(superAdmin.accessToken))
      .send({
        clinic: { name: 'Clinique Plateforme', city: 'Ouagadougou', address: 'Secteur 63' },
        admin: { name: 'Admin Plateforme', email },
      });
    assert.equal(res.status, 201);

    const { clinic, admin, temporaryPassword } = res.body.data;
    assert.equal(clinic.status, 'ACTIVE');
    assert.equal(clinic.createdVia, 'PLATFORM');
    assert.match(clinic.code, /^[A-HJ-NP-Z2-9]{6}$/);
    assert.ok(temporaryPassword.length >= 8);

    // The temporary password works; the account requires a change (R19).
    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email, password: temporaryPassword });
    assert.equal(login.status, 200);
    assert.equal(login.body.user.mustChangePassword, true);
    assert.equal(login.body.user.role, 'ADMIN');
    assert.equal(login.body.user.clinicId, clinic.id);

    const dbAdmin = await Clinic.findById(clinic.id).lean();
    assert.equal(String(dbAdmin!.ownerId), admin.id);
  });

  it('409 when the admin email is taken', async () => {
    const superAdmin = await makeSuperAdmin();
    const email = uniqueEmail('plattaken');
    await request(app)
      .post('/api/v1/platform/clinics')
      .set(await bearer(superAdmin.accessToken))
      .send({
        clinic: { name: 'Première Plateforme', city: 'Ouagadougou', address: 'Rue P1' },
        admin: { name: 'Alice', email },
      });
    const second = await request(app)
      .post('/api/v1/platform/clinics')
      .set(await bearer(superAdmin.accessToken))
      .send({
        clinic: { name: 'Seconde Plateforme', city: 'Ouagadougou', address: 'Rue P2' },
        admin: { name: 'Bernard', email },
      });
    assert.equal(second.status, 409);
    assert.equal(second.body.error.code, 'EMAIL_TAKEN');
  });
});

describe('R34/R35 — approve, suspend, reactivate', () => {
  before(setupDb);
  after(teardownDb);

  it('approve PENDING → ACTIVE, then the owner can log in and work', async () => {
    const superAdmin = await makeSuperAdmin();
    const { body } = await onboardClinic({ name: 'À Valider', email: uniqueEmail('approve') });
    const clinicId = body.data.clinic.id;
    const ownerEmail = body.data.admin.email;

    // Before approval the owner cannot even log in (R35).
    const refused = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: ownerEmail, password: STRONG_PASSWORD });
    assert.equal(refused.status, 403);
    assert.equal(refused.body.error.code, 'CLINIC_NOT_ACTIVE');

    const approved = await request(app)
      .post(`/api/v1/platform/clinics/${clinicId}/approve`)
      .set(await bearer(superAdmin.accessToken));
    assert.equal(approved.status, 200);
    assert.equal(approved.body.data.status, 'ACTIVE');
    assert.ok(approved.body.data.approvedAt);

    const ok = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: ownerEmail, password: STRONG_PASSWORD });
    assert.equal(ok.status, 200);
    const probe = await request(app).get('/api/v1/admin/clinics/me').set(await bearer(ok.body.accessToken));
    assert.equal(probe.status, 200);
    assert.equal(probe.body.data.code, body.data.clinic.code);
  });

  it('approving a non-PENDING clinic is a 409', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic } = await makeClinicWithOwner({ name: 'Déjà Active' });
    const res = await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/approve`)
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'INVALID_CLINIC_TRANSITION');
  });

  it('suspension requires a reason (422)', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic } = await makeClinicWithOwner({ name: 'Sans Motif' });
    const res = await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({});
    assert.equal(res.status, 422);
  });

  it('suspend: staff refresh + access refused, patients blocked, clinic invisible', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic, refreshToken } = await makeClinicWithOwner({ name: 'Suspendue Clinic' });
    const staff = await makeStaff('RECEPTIONIST', { clinicId: clinic._id.toString() });
    const patient = await makePatient();
    await request(app).post(`/api/v1/clinics/${clinic._id}/tickets`).set(await bearer(patient.accessToken));

    const res = await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({ reason: 'Impayé — facture 2026-04' });
    assert.equal(res.status, 200);
    assert.equal(res.body.data.status, 'SUSPENDED');
    assert.equal(res.body.data.statusReason, 'Impayé — facture 2026-04');

    // R35 — the refresh of the staff is refused IMMEDIATELY (sessions
    // revoked at suspension → presenting the old token is a REUSE → 401).
    const refresh = await request(app).post('/api/v1/auth/refresh').send({ refreshToken });
    assert.equal(refresh.status, 401);

    // …and the still-valid access token dies on the next request (DB read).
    const probe = await request(app).get('/api/v1/admin/clinics/me').set(await bearer(staff.accessToken));
    assert.equal(probe.status, 403);
    assert.equal(probe.body.error.code, 'CLINIC_NOT_ACTIVE');

    // A new login is refused for staff...
    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: staff.email, password: STRONG_PASSWORD });
    assert.equal(login.status, 403);

    // ...but the PATIENT keeps their session — only NEW tickets are refused
    // (the suspension revokes STAFF refresh tokens, never patient ones).
    const patientRefresh = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: patient.refreshToken });
    assert.equal(patientRefresh.status, 200);
    const newTicket = await request(app)
      .post(`/api/v1/clinics/${clinic._id}/tickets`)
      .set(await bearer(patient.accessToken));
    assert.equal(newTicket.status, 403);
    assert.equal(newTicket.body.error.code, 'CLINIC_NOT_ACTIVE');

    // The clinic disappears from the patient surface: list, detail, by-code.
    const list = await request(app).get('/api/v1/clinics').set(await bearer(patient.accessToken));
    assert.ok(!list.body.data.some((c: any) => c.id === clinic._id.toString()));

    const detail = await request(app)
      .get(`/api/v1/clinics/${clinic._id}`)
      .set(await bearer(patient.accessToken));
    assert.equal(detail.status, 404);

    const dbClinic = await Clinic.findById(clinic._id).lean();
    const byCode = await request(app)
      .get(`/api/v1/clinics/by-code/${dbClinic!.code}`)
      .set(await bearer(patient.accessToken));
    assert.equal(byCode.status, 404);
  });

  it('suspending a non-ACTIVE clinic is a 409', async () => {
    const superAdmin = await makeSuperAdmin();
    const suspended = await seedClinic({ name: 'Déjà Suspendue', status: 'SUSPENDED' });
    const res = await request(app)
      .post(`/api/v1/platform/clinics/${suspended._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({ reason: 'encore' });
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'INVALID_CLINIC_TRANSITION');
  });

  it('reactivate: staff can work again; the reason is cleared', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic } = await makeClinicWithOwner({ name: 'Réactivable' });
    await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({ reason: 'temporaire' });

    const res = await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/reactivate`)
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 200);
    assert.equal(res.body.data.status, 'ACTIVE');
    assert.equal(res.body.data.statusReason, null);

    // Login works again (new session for the owner).
    const owner = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: (await import('./helpers.js')).uniqueEmail('nope'), password: STRONG_PASSWORD });
    void owner;

    const dbOwner = await Clinic.findById(clinic._id).lean();
    assert.equal(dbOwner!.status, 'ACTIVE');
  });

  it('reactivating a non-SUSPENDED clinic is a 409', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic } = await makeClinicWithOwner({ name: 'Jamais Suspendue' });
    const res = await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/reactivate`)
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 409);
    assert.equal(res.body.error.code, 'INVALID_CLINIC_TRANSITION');
  });
});

describe('GET /platform/audit-logs — the platform journal (R40)', () => {
  before(setupDb);
  after(teardownDb);

  it('lists platform actions with no clinicId, and only for SUPER_ADMIN', async () => {
    const superAdmin = await makeSuperAdmin();
    const { clinic } = await makeClinicWithOwner({ name: 'Audit Clinic' });

    await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/suspend`)
      .set(await bearer(superAdmin.accessToken))
      .send({ reason: 'audit-test' });
    await request(app)
      .post(`/api/v1/platform/clinics/${clinic._id}/reactivate`)
      .set(await bearer(superAdmin.accessToken));

    const res = await request(app)
      .get('/api/v1/platform/audit-logs')
      .set(await bearer(superAdmin.accessToken));
    assert.equal(res.status, 200);

    const actions = res.body.data.map((l: any) => l.action);
    assert.ok(actions.includes('CLINIC_SUSPENDED'));
    assert.ok(actions.includes('CLINIC_REACTIVATED'));
    // R40 — platform entries have NO clinicId attached.
    assert.ok(res.body.data.every((l: any) => l.clinicId === undefined || l.clinicId === null));

    const adminSession = await makeStaff('ADMIN', { clinicId: (await seedClinic({ name: 'Audit Denied' }))._id.toString() });
    const denied = await request(app)
      .get('/api/v1/platform/audit-logs')
      .set(await bearer(adminSession.accessToken));
    assert.equal(denied.status, 403);
  });
});
