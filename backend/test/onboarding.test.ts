import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import request from 'supertest';

import {
  app,
  clearDb,
  onboardClinic,
  setupDb,
  strictOnboardingApp,
  STRONG_PASSWORD,
  teardownDb,
  uniqueEmail,
} from './helpers.js';
import { Clinic } from '../src/modules/clinics/clinic.model.js';
import { User } from '../src/modules/auth/user.model.js';
import { env } from '../src/config/env.js';

// Section 27.2 — clinic self-registration (R32, R33).
// NOTE: node:test runs each file in its own process, so the always-on
// onboarding rate limiter starts fresh here.

describe('POST /onboarding/clinics — US48/R32', () => {
  before(setupDb);
  after(teardownDb);

  it('creates the clinic and its owner administrator in one operation', async () => {
    const email = uniqueEmail('owner');
    const res = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Clinique Sourou', city: 'Koudougou', address: 'Secteur 4' },
        admin: { name: 'Fatou Owner', email, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
      });
    assert.equal(res.status, 201);

    const { clinic, admin } = res.body.data;
    assert.equal(clinic.name, 'Clinique Sourou');
    assert.equal(clinic.status, 'PENDING'); // CLINIC_APPROVAL_REQUIRED=true by default
    // R33 — 6 characters, no ambiguous 0/O/1/I.
    assert.match(clinic.code, /^[A-HJ-NP-Z2-9]{6}$/);

    const dbClinic = await Clinic.findOne({ code: clinic.code }).lean();
    assert.ok(dbClinic);
    assert.equal(dbClinic!.createdVia, 'SELF');
    assert.equal(dbClinic!.isListed, true);

    const dbAdmin = await User.findOne({ email }).lean();
    assert.ok(dbAdmin);
    assert.equal(dbAdmin!.role, 'ADMIN');
    assert.equal(dbAdmin!.isOwner, true);
    assert.equal(dbAdmin!.mustChangePassword, false);
    assert.equal(dbAdmin!.clinicId!.toString(), dbClinic!._id.toString());
    assert.equal(String(dbClinic!.ownerId), String(dbAdmin!._id));

    // The owner exists but the clinic is not ACTIVE yet → login is refused (R35).
    const earlyLogin = await request(app)
      .post('/api/v1/auth/login')
      .send({ email, password: STRONG_PASSWORD });
    assert.equal(earlyLogin.status, 403);
    assert.equal(earlyLogin.body.error.code, 'CLINIC_NOT_ACTIVE');
  });

  it('422 when passwords do not match', async () => {
    const res = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Clinique Mismatch', city: 'Ouagadougou', address: 'Rue 1' },
        admin: { name: 'Owner', email: uniqueEmail('mismatch'), password: STRONG_PASSWORD, confirmPassword: 'Different1!' },
      });
    assert.equal(res.status, 422);
  });

  it('422 on a too-short password or an invalid email', async () => {
    const short = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Clinique Short', city: 'Ouagadougou', address: 'Rue 2' },
        admin: { name: 'Owner', email: uniqueEmail('short'), password: 'short', confirmPassword: 'short' },
      });
    assert.equal(short.status, 422);

    const badEmail = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Clinique BadEmail', city: 'Ouagadougou', address: 'Rue 3' },
        admin: { name: 'Owner', email: 'not-an-email', password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
      });
    assert.equal(badEmail.status, 422);
  });

  it('409 EMAIL_TAKEN when the admin email already exists', async () => {
    const email = uniqueEmail('taken');
    const first = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Première', city: 'Ouagadougou', address: 'Rue 4' },
        admin: { name: 'Owner', email, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
      });
    assert.equal(first.status, 201);

    const second = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Seconde', city: 'Ouagadougou', address: 'Rue 5' },
        admin: { name: 'Owner', email, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
      });
    assert.equal(second.status, 409);
    assert.equal(second.body.error.code, 'EMAIL_TAKEN');
  });

  it('mass-assignment is stripped: role, status and code never come from the body', async () => {
    const res = await request(app)
      .post('/api/v1/onboarding/clinics')
      .send({
        clinic: { name: 'Clinique Injection', city: 'Ouagadougou', address: 'Rue 6', status: 'ACTIVE', code: 'AAAAAA', ownerId: 'fake' },
        admin: { name: 'Owner', email: uniqueEmail('inject'), password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD, role: 'SUPER_ADMIN', isActive: true },
      });
    assert.equal(res.status, 201);
    assert.equal(res.body.data.clinic.status, 'PENDING'); // not ACTIVE from the body
    assert.notEqual(res.body.data.clinic.code, 'AAAAAA');
    const dbAdmin = await User.findOne({ email: res.body.data.admin.email }).lean();
    assert.equal(dbAdmin!.role, 'ADMIN');
  });

  it('R32 — concurrent registrations with the same admin email: no orphan clinic', async () => {
    const email = uniqueEmail('race');
    const payload = {
      clinic: { name: 'Clinique Course', city: 'Ouagadougou', address: 'Rue Course' },
      admin: { name: 'Owner', email, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
    };
    const [a, b] = await Promise.all([
      request(app).post('/api/v1/onboarding/clinics').send(payload),
      request(app).post('/api/v1/onboarding/clinics').send(payload),
    ]);

    const statuses = [a.status, b.status].sort();
    // One wins, one is refused — and EXACTLY one clinic + one account exist.
    assert.deepEqual(statuses, [201, 409]);
    const clinics = await Clinic.find({ 'address': 'Rue Course' }).lean();
    assert.equal(clinics.length, 1, 'the losing transaction must leave NO clinic behind');
    const users = await User.find({ email }).lean();
    assert.equal(users.length, 1);
  });

  it('R32 — the 6th registration within the hour is rate-limited (429)', async () => {
    const statuses: number[] = [];
    for (let i = 0; i < 6; i += 1) {
      const res = await request(strictOnboardingApp)
        .post('/api/v1/onboarding/clinics')
        .send({
          clinic: { name: `Clinique Rate ${i}`, city: 'Ouagadougou', address: 'Rue Rate' },
          admin: { name: 'Owner', email: uniqueEmail('rate'), password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
        });
      statuses.push(res.status);
    }
    assert.deepEqual(statuses.slice(0, 5), [201, 201, 201, 201, 201]);
    assert.equal(statuses[5], 429);
    assert.equal(
      (await request(strictOnboardingApp).get('/health')).status,
      200,
      'limiter must not affect other routes',
    );
  });

  it('CLINIC_APPROVAL_REQUIRED=false → the clinic is ACTIVE immediately', async () => {
    const original = env.CLINIC_APPROVAL_REQUIRED;
    (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = false;
    try {
      const { body } = await onboardClinic({ name: 'Clinique Directe' });
      assert.equal(body.data.clinic.status, 'ACTIVE');
    } finally {
      (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = original;
    }
  });
});

describe('R33 — the clinic code is server-owned and immutable', () => {
  before(setupDb);
  after(teardownDb);

  it('PATCH /admin/clinics/me cannot change the code (stripped by the schema)', async () => {
    // Onboard while approval is OFF so the clinic is ACTIVE immediately and
    // the owner can work right away (approval itself is tested elsewhere).
    const original = env.CLINIC_APPROVAL_REQUIRED;
    (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = false;
    let body: any;
    try {
      body = (await onboardClinic({ name: 'Clinique Code', email: uniqueEmail('codeowner') })).body;
    } finally {
      (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = original;
    }
    const { code } = body.data.clinic;

    const login = await request(app)
      .post('/api/v1/auth/login')
      .send({ email: body.data.admin.email, password: STRONG_PASSWORD });
    assert.equal(login.status, 200);

    const patched = await request(app)
      .patch('/api/v1/admin/clinics/me')
      .set('Authorization', `Bearer ${login.body.accessToken}`)
      .send({ code: 'HACKED', name: 'Clinique Code Renommée' });
    assert.equal(patched.status, 200);
    assert.equal(patched.body.data.code, code); // unchanged
    assert.equal(patched.body.data.name, 'Clinique Code Renommée'); // other fields applied
  });

  it('two concurrent onboardings receive two DISTINCT codes', async () => {
    const emailA = uniqueEmail('codeA');
    const emailB = uniqueEmail('codeB');
    const [a, b] = await Promise.all([
      request(app)
        .post('/api/v1/onboarding/clinics')
        .send({
          clinic: { name: 'Clinique Code A', city: 'Ouagadougou', address: 'Rue A' },
          admin: { name: 'Owner A', email: emailA, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
        }),
      request(app)
        .post('/api/v1/onboarding/clinics')
        .send({
          clinic: { name: 'Clinique Code B', city: 'Ouagadougou', address: 'Rue B' },
          admin: { name: 'Owner B', email: emailB, password: STRONG_PASSWORD, confirmPassword: STRONG_PASSWORD },
        }),
    ]);
    assert.equal(a.status, 201);
    assert.equal(b.status, 201);
    assert.notEqual(a.body.data.clinic.code, b.body.data.clinic.code);
  });
});

describe('GET /clinics/by-code/:code — US54/R33', () => {
  before(setupDb);
  after(teardownDb);

  it('resolves an ACTIVE clinic by code, case-insensitive, tolerant of spaces/dashes', async () => {
    const original = env.CLINIC_APPROVAL_REQUIRED;
    (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = false;
    const { body } = await onboardClinic({ name: 'Clinique ParCode', city: 'Ouahigouya' });
    (env as { CLINIC_APPROVAL_REQUIRED: boolean }).CLINIC_APPROVAL_REQUIRED = original;
    const code = body.data.clinic.code as string;

    const patient = await request(app)
      .post('/api/v1/auth/register')
      .send({ name: 'Kader S', email: uniqueEmail('patient'), password: STRONG_PASSWORD });

    const direct = await request(app)
      .get(`/api/v1/clinics/by-code/${code}`)
      .set('Authorization', `Bearer ${patient.body.accessToken}`);
    assert.equal(direct.status, 200);
    assert.equal(direct.body.data.name, 'Clinique ParCode');

    const sloppy = await request(app)
      .get(`/api/v1/clinics/by-code/${code.toLowerCase().slice(0, 3)}-${code.slice(3).toLowerCase()}`)
      .set('Authorization', `Bearer ${patient.body.accessToken}`);
    assert.equal(sloppy.status, 200);
    assert.equal(sloppy.body.data.id, direct.body.data.id);
  });

  it('404 for an unknown code AND for a non-ACTIVE clinic — same answer', async () => {
    const patient = await request(app)
      .post('/api/v1/auth/register')
      .send({ name: 'Kader T', email: uniqueEmail('patient'), password: STRONG_PASSWORD });
    const auth = { Authorization: `Bearer ${patient.body.accessToken}` };

    const unknown = await request(app).get('/api/v1/clinics/by-code/ZZZ999').set(auth);
    assert.equal(unknown.status, 404);

    // A PENDING clinic cannot be joined by code either (it stays invisible).
    const { body } = await onboardClinic({ name: 'Clinique Cachée', email: uniqueEmail('hidden') });
    const pending = await request(app)
      .get(`/api/v1/clinics/by-code/${body.data.clinic.code}`)
      .set(auth);
    assert.equal(pending.status, 404);
    assert.equal(pending.body.error.code, 'NOT_FOUND');
  });
});
