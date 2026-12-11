import argon2 from 'argon2';
import assert from 'node:assert/strict';
import { afterEach, before, beforeEach } from 'node:test';
import { MongoMemoryServer } from 'mongodb-memory-server';
import mongoose from 'mongoose';
import request from 'supertest';

import { createApp } from '../src/app.js';
import { User } from '../src/modules/auth/user.model.js';
import { Clinic, generateClinicCode } from '../src/modules/clinics/clinic.model.js';
import { Doctor, type IScheduleSlot } from '../src/modules/doctors/doctor.model.js';
import { Appointment } from '../src/modules/appointments/appointment.model.js';
import { Counter, QueueTicket } from '../src/modules/tickets/queue-ticket.model.js';
import { setClock, weekdayOfDate } from '../src/shared/clock.js';

// Test database: a disposable in-memory Mongo, or MONGODB_URI_TEST when the
// CI provides a real service (cahier section 13). A single-node REPLICA SET
// is required because the v1.6 onboarding (R32) and ownership transfer (R36)
// run inside MongoDB transactions.
let mongod: MongoMemoryServer | null = null;

export async function setupDb(): Promise<void> {
  const uri = process.env.MONGODB_URI_TEST;
  if (uri) {
    await mongoose.connect(uri, { dbName: `yirfo-test-${Date.now()}` });
  } else {
    // Single-node replica set — transactions (R32 onboarding, R36 ownership)
    // require one. MMS starts mongod with --replSet but does NOT initiate
    // the set, so we run replSetInitiate ourselves and wait for the primary.
    mongod = await MongoMemoryServer.create({ instance: { replSet: 'rs0' } });
    const port = mongod.instanceInfo!.port;
    const { MongoClient } = await import('mongodb');
    const direct = new MongoClient(`mongodb://127.0.0.1:${port}/?directConnection=true`);
    await direct.connect();
    await direct
      .db('admin')
      .command({ replSetInitiate: { _id: 'rs0', members: [{ _id: 0, host: `127.0.0.1:${port}` }] } });
    await direct.close();

    // Wait until the member is PRIMARY (election takes a moment).
    for (let i = 0; i < 60; i += 1) {
      const probe = new MongoClient(`mongodb://127.0.0.1:${port}/?directConnection=true`);
      try {
        await probe.connect();
        const status = await probe.db('admin').command({ replSetGetStatus: 1 });
        const primary = (status.members ?? []).some((m: { stateStr: string }) => m.stateStr === 'PRIMARY');
        if (primary) break;
      } catch {
        // not initiated yet
      } finally {
        await probe.close();
      }
      await new Promise((resolve) => setTimeout(resolve, 250));
    }

    await mongoose.connect(`mongodb://127.0.0.1:${port}/yirfo-test?replicaSet=rs0`);
  }
}

export async function teardownDb(): Promise<void> {
  await mongoose.disconnect();
  if (mongod) {
    await mongod.stop();
    mongod = null;
  }
}

export async function clearDb(): Promise<void> {
  const collections = mongoose.connection.collections;
  await Promise.all(Object.values(collections).map((collection) => collection.deleteMany({})));
}

export const app = createApp();

/**
 * A second app instance with a low onboarding rate limit — used only by the
 * R32 rate-limit test so other suites never trip the 5-per-hour guard.
 */
export const strictOnboardingApp = createApp({ onboardingRateLimit: 5 });

export const STRONG_PASSWORD = 'Passw0rd!23';
export const WRONG_PASSWORD = 'NopeNope1!';

let seq = 0;
export function uniqueEmail(prefix = 'user'): string {
  return `${prefix}-${Date.now()}-${++seq}@test.dev`;
}

export interface RegisterBody {
  user: { id: string; email: string; name: string; role: string; [key: string]: unknown };
  accessToken: string;
  refreshToken: string;
}

export async function registerPatient(name = 'Awa Kaboré'): Promise<RegisterBody> {
  const res = await request(app)
    .post('/api/v1/auth/register')
    .send({ name, email: uniqueEmail('patient'), password: STRONG_PASSWORD });
  assert.equal(res.status, 201);
  return res.body as RegisterBody;
}

export async function bearer(token: string): Promise<{ Authorization: string }> {
  return { Authorization: `Bearer ${token}` };
}

// ---------------- Deterministic clock (R7/R8 tests) ----------------

/** A Monday, 07:30 in Ouagadougou (UTC+0, no DST) — early enough to book morning slots. */
export const MONDAY = '2026-12-07';
export const TEST_NOW = new Date('2026-12-07T07:30:00.000Z');
assert.equal(weekdayOfDate(MONDAY), 1, 'MONDAY fixture must be a Monday');
export { setClock };

/** Freeze fixtures and tests to a stable clinic-local day — call in hooks. */
export function useFrozenClock(): void {
  before(() => setClock(TEST_NOW));
  beforeEach(() => setClock(TEST_NOW));
  afterEach(() => setClock(null));
}

// ---------------- Fixtures ----------------

export const OPEN_ALL_WEEK = [0, 1, 2, 3, 4, 5, 6].map((weekday) => ({ weekday, open: '00:00', close: '23:59' }));

export async function seedClinic(
  overrides: Partial<{
    name: string;
    city: string;
    openingHours: { weekday: number; open: string; close: string }[];
    timezone: string;
    status: 'PENDING' | 'ACTIVE' | 'SUSPENDED';
    isListed: boolean;
    createdVia: 'SELF' | 'PLATFORM';
    code: string;
  }> = {},
) {
  return Clinic.create({
    name: overrides.name ?? 'Clinique Yirfo Centre',
    address: 'Avenue Kwame Nkrumah',
    city: overrides.city ?? 'Ouagadougou',
    openingHours: overrides.openingHours ?? OPEN_ALL_WEEK,
    timezone: overrides.timezone ?? 'Africa/Ouagadougou',
    status: overrides.status ?? 'ACTIVE',
    isListed: overrides.isListed ?? true,
    createdVia: overrides.createdVia ?? 'PLATFORM',
    code: overrides.code ?? generateClinicCode(), // R33 — server-generated
  });
}

/** Doctor schedule 07:00–19:00 every day by default — slots exist all week. */
export async function seedDoctor(clinicId: string, overrides: Partial<{
  fullName: string;
  slotMinutes: number;
  schedule: IScheduleSlot[];
}> = {}) {
  return Doctor.create({
    clinicId,
    fullName: overrides.fullName ?? 'Dr Joseph Kaboré',
    speciality: 'Médecine générale',
    slotMinutes: overrides.slotMinutes ?? 20,
    schedule:
      overrides.schedule ??
      [0, 1, 2, 3, 4, 5, 6].map((weekday) => ({ weekday, start: '07:00', end: '19:00' })),
  });
}

export async function createUserDirect(
  role: 'PATIENT' | 'RECEPTIONIST' | 'DOCTOR' | 'ADMIN' | 'SUPER_ADMIN',
  overrides: Record<string, unknown> = {},
) {
  return User.create({
    name: 'Test User',
    email: uniqueEmail(role.toLowerCase()),
    passwordHash: await argon2.hash(STRONG_PASSWORD, { type: argon2.argon2id }),
    role,
    ...overrides,
  });
}

export interface Session {
  userId: string;
  accessToken: string;
  refreshToken: string;
}

/** Creates a staff user directly in the DB then logs in through the API. */
export async function makeStaff(
  role: 'RECEPTIONIST' | 'DOCTOR' | 'ADMIN' | 'SUPER_ADMIN',
  overrides: Record<string, unknown> = {},
): Promise<Session & { email: string }> {
  const user = await createUserDirect(role, overrides);
  const res = await request(app)
    .post('/api/v1/auth/login')
    .send({ email: user.email, password: STRONG_PASSWORD });
  assert.equal(res.status, 200, `staff login failed for ${role}`);
  return { userId: res.body.user.id, email: user.email, accessToken: res.body.accessToken, refreshToken: res.body.refreshToken };
}

export async function makePatient(): Promise<Session> {
  const body = await registerPatient();
  return { userId: body.user.id, accessToken: body.accessToken, refreshToken: body.refreshToken };
}

export async function makeSuperAdmin(): Promise<Session> {
  return makeStaff('SUPER_ADMIN');
}

/**
 * v1.6 — a clinic WITH its owner administrator: ONE admin user, flagged
 * isOwner, bound to the clinic; the clinic points back to him (R32/R36).
 * NOTE: a second isOwner user in the same clinic would violate the partial
 * unique index — always reuse the returned owner session.
 */
export async function makeClinicWithOwner(
  clinicOverrides: Parameters<typeof seedClinic>[0] = {},
) {
  const clinic = await seedClinic(clinicOverrides);
  const owner = await createUserDirect('ADMIN', { clinicId: clinic._id, isOwner: true });
  await Clinic.updateOne({ _id: clinic._id }, { $set: { ownerId: owner._id } });

  const res = await request(app)
    .post('/api/v1/auth/login')
    .send({ email: owner.email, password: STRONG_PASSWORD });
  assert.equal(res.status, 200, 'owner login failed');

  return {
    clinic,
    owner,
    userId: res.body.user.id,
    email: owner.email,
    accessToken: res.body.accessToken,
    refreshToken: res.body.refreshToken,
  };
}

/** DOCTOR with a linked profile (so /doctors/me/* works, R9). */
export async function makeDoctor(clinicId: string, doctorOverrides: Partial<Parameters<typeof seedDoctor>[1]> = {}) {
  const doctor = await seedDoctor(clinicId, doctorOverrides);
  const session = await makeStaff('DOCTOR', { clinicId, doctorId: doctor._id });
  await Doctor.findByIdAndUpdate(doctor._id, { userId: session.userId }); // mirror seed.ts linkage
  return { doctor, ...session };
}

export async function bookSlot(
  patientToken: string,
  doctorId: string,
  date: string,
  startTime: string,
): Promise<{ id: string; status: number; body: any }> {
  const res = await request(app)
    .post('/api/v1/appointments')
    .set(await bearer(patientToken))
    .send({ doctorId, date, startTime });
  return { id: res.body?.data?.id, status: res.status, body: res.body };
}

/** Direct DB cleanup for suites that need a pristine state per test. */
export async function wipeQueueData(): Promise<void> {
  await Promise.all([
    Appointment.deleteMany({}),
    QueueTicket.deleteMany({}),
    Counter.deleteMany({}),
  ]);
}

/** v1.6 section 27.2 — self-register a clinic through the public endpoint. */
export async function onboardClinic(
  overrides: Partial<{
    name: string;
    city: string;
    email: string;
    password: string;
    target: typeof app | typeof strictOnboardingApp;
  }> = {},
): Promise<{ status: number; body: any }> {
  const target = overrides.target ?? app;
  const res = await request(target)
    .post('/api/v1/onboarding/clinics')
    .send({
      clinic: {
        name: overrides.name ?? 'Clinique Onboardée',
        city: overrides.city ?? 'Bobo-Dioulasso',
        address: 'Rue de la Santé 12',
        phone: '+22670112233',
      },
      admin: {
        name: 'Owner Onboardé',
        email: overrides.email ?? uniqueEmail('onboard'),
        password: overrides.password ?? STRONG_PASSWORD,
        confirmPassword: overrides.password ?? STRONG_PASSWORD,
      },
    });
  assert.equal(res.status, 201, `onboarding failed: ${JSON.stringify(res.body)}`);
  return { status: res.status, body: res.body };
}
