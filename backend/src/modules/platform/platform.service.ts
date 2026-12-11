import type { Types } from 'mongoose';

import argon2 from 'argon2';

import { AppError, ErrorCode } from '../../shared/errors.js';
import { pageMeta, escapeRegExp, type PageMeta } from '../../shared/pagination.js';
import { writeAudit } from '../audit/audit-log.model.js';
import { User } from '../auth/user.model.js';
import { Clinic, generateClinicCode, type IClinic } from '../clinics/clinic.model.js';
import { Doctor } from '../doctors/doctor.model.js';
import { revokeStaffSessionsForClinic } from '../auth/token.service.js';
import { temporaryPasswordExpiry } from '../auth/temporary-password.js';

/**
 * Platform space — SUPER_ADMIN only (section 27.4, rules R34/R38/R39/R40).
 * Every response below carries clinic METADATA and COUNTERS only: no patient
 * name, no ticket, no appointment, no clinic-scoped audit entry ever crosses
 * this module (R38 is enforced here and tested per endpoint).
 */

interface PopulatedOwner {
  _id: Types.ObjectId;
  name: string;
  email: string;
}

/** Owner shape exposed by the DTO (id, never internal keys). */
interface OwnerInfo {
  id: string;
  name: string;
  email: string;
}

type ClinicDoc = IClinic & { _id: Types.ObjectId };

interface PlatformClinicDTO {
  id: string;
  name: string;
  city: string;
  address: string;
  phone: string | null;
  code: string;
  status: string;
  statusReason: string | null;
  isListed: boolean;
  createdVia: string;
  approvedAt: Date | null;
  suspendedAt: Date | null;
  createdAt?: Date;
  owner: OwnerInfo | null;
}

/** A clinic whose ownerId has been populated with the owner's name/email. */
type ClinicWithOwner = Omit<ClinicDoc, 'ownerId'> & {
  ownerId?: PopulatedOwner | null;
};

function toDTO(clinic: ClinicWithOwner): PlatformClinicDTO {
  const owner = clinic.ownerId;
  return {
    id: clinic._id.toString(),
    name: clinic.name,
    city: clinic.city,
    address: clinic.address,
    phone: clinic.phone ?? null,
    code: clinic.code,
    status: clinic.status,
    statusReason: clinic.statusReason ?? null,
    isListed: clinic.isListed,
    createdVia: clinic.createdVia,
    approvedAt: clinic.approvedAt ?? null,
    suspendedAt: clinic.suspendedAt ?? null,
    createdAt: clinic.createdAt,
    owner: owner
      ? { id: owner._id.toString(), name: owner.name, email: owner.email }
      : null,
  };
}

export async function platformStats() {
  const [active, pending, suspended, total, latestPending] = await Promise.all([
    Clinic.countDocuments({ status: 'ACTIVE' }),
    Clinic.countDocuments({ status: 'PENDING' }),
    Clinic.countDocuments({ status: 'SUSPENDED' }),
    Clinic.countDocuments({}),
    Clinic.find({ status: 'PENDING' })
      .sort({ createdAt: -1 })
      .limit(5)
      .populate<{ ownerId: PopulatedOwner | null }>('ownerId', 'name email')
      .lean(),
  ]);

  return {
    clinics: { active, pending, suspended, total },
    latestPending: latestPending.map((c) => ({
      id: c._id.toString(),
      name: c.name,
      city: c.city,
      code: c.code,
      createdAt: c.createdAt,
      owner: c.ownerId
        ? { id: c.ownerId._id.toString(), name: c.ownerId.name, email: c.ownerId.email }
        : null,
    })),
  };
}

export async function listPlatformClinics(filters: {
  status?: string;
  q?: string;
  page: number;
  limit: number;
}): Promise<{ data: PlatformClinicDTO[]; meta: PageMeta }> {
  const filter: Record<string, unknown> = {};
  if (filters.status) filter.status = filters.status;
  if (filters.q) {
    const rx = new RegExp(escapeRegExp(filters.q), 'i');
    filter.$or = [{ name: rx }, { city: rx }, { code: rx }];
  }

  const [items, total] = await Promise.all([
    Clinic.find(filter)
      .sort({ createdAt: -1 })
      .skip((filters.page - 1) * filters.limit)
      .limit(filters.limit)
      .populate<{ ownerId: PopulatedOwner | null }>('ownerId', 'name email')
      .lean(),
    Clinic.countDocuments(filter),
  ]);

  return { data: items.map((c) => toDTO(c as ClinicWithOwner)), meta: pageMeta(total, filters.page, filters.limit) };
}

export async function getClinicDetail(id: string) {
  const clinic = (await Clinic.findById(id)
    .populate<{ ownerId: PopulatedOwner | null }>('ownerId', 'name email')
    .lean()) as ClinicWithOwner | null;
  if (!clinic) throw AppError.notFound('Clinic not found');

  // R38 — counters only. Counting patients would already be one step too far.
  const [doctors, staff] = await Promise.all([
    Doctor.countDocuments({ clinicId: clinic._id }),
    User.countDocuments({ clinicId: clinic._id, role: { $in: ['RECEPTIONIST', 'ADMIN'] } }),
  ]);

  return { ...toDTO(clinic), counters: { doctors, staff } };
}

async function loadClinicOr404(id: string): Promise<ClinicDoc> {
  const clinic = (await Clinic.findById(id).lean()) as ClinicDoc | null;
  if (!clinic) throw AppError.notFound('Clinic not found');
  return clinic;
}

export interface CreatePlatformClinicInput {
  clinic: {
    name: string;
    city: string;
    address: string;
    phone?: string;
    timezone: string;
    openingHours: { weekday: number; open: string; close: string }[];
    avgConsultationMinutesDefault: number;
  };
  admin: { name: string; email: string };
}

export async function createClinicByPlatform(
  actor: { id: string; label: string },
  input: CreatePlatformClinicInput,
): Promise<{ clinic: PlatformClinicDTO; admin: { id: string; name: string; email: string }; temporaryPassword: string }> {
  const emailTaken = await User.exists({ email: input.admin.email });
  if (emailTaken) throw AppError.emailTaken();

  const temporaryPassword = platformTempPassword();
  const passwordHash = await argon2.hash(temporaryPassword, { type: argon2.argon2id });

  for (let attempt = 0; attempt < 5; attempt += 1) {
    const code = generateClinicCode();
    try {
      const created = await Clinic.create({
        ...input.clinic,
        code,
        status: 'ACTIVE', // created by the platform = approved by construction
        createdVia: 'PLATFORM',
        approvedAt: new Date(),
        approvedBy: actor.id,
        isListed: true,
      });
      const admin = await User.create({
        name: input.admin.name,
        email: input.admin.email,
        passwordHash,
        role: 'ADMIN',
        clinicId: created._id,
        isOwner: true,
        mustChangePassword: true, // R19 — temporary password
        temporaryPasswordExpiresAt: temporaryPasswordExpiry(),
        createdBy: actor.label,
      });
      await Clinic.updateOne({ _id: created._id }, { $set: { ownerId: admin._id } });

      writeAudit({
        userId: actor.id,
        action: 'CLINIC_CREATED',
        meta: { clinicId: created._id.toString(), name: created.name, code: created.code },
      });

      return {
        clinic: toDTO({ ...created.toObject(), ownerId: { _id: admin._id, name: admin.name, email: admin.email } } as ClinicWithOwner),
        admin: { id: admin._id.toString(), name: admin.name, email: admin.email },
        temporaryPassword,
      };
    } catch (error) {
      if ((error as { code?: number }).code === 11000) {
        const keys = (error as { keyPattern?: Record<string, unknown> }).keyPattern ?? {};
        if ('email' in keys) throw AppError.emailTaken();
        if ('code' in keys) continue;
      }
      throw error;
    }
  }

  throw new AppError(409, ErrorCode.CONFLICT, 'Could not allocate a unique clinic code, please retry');
}

function platformTempPassword(): string {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  const bytes = new Uint8Array(14);
  crypto.getRandomValues(bytes);
  return [...bytes].map((b) => alphabet[b % alphabet.length]).join('') + '9!';
}

/** R34 — PENDING → ACTIVE. Any other transition is a 409. */
export async function approveClinic(actor: { id: string }, id: string) {
  const clinic = await loadClinicOr404(id);
  if (clinic.status !== 'PENDING') {
    throw AppError.conflict(
      `Only a PENDING clinic can be approved (current status: ${clinic.status})`,
      ErrorCode.INVALID_CLINIC_TRANSITION,
    );
  }

  const updated = (await Clinic.findByIdAndUpdate(
    id,
    { $set: { status: 'ACTIVE', approvedAt: new Date(), approvedBy: actor.id } },
    { returnDocument: 'after' },
  ).lean()) as ClinicDoc | null;

  writeAudit({
    userId: actor.id,
    action: 'CLINIC_APPROVED',
    meta: { clinicId: id, name: clinic.name, code: clinic.code },
  });
  return toDTO({ ...(updated as ClinicDoc), ownerId: null } as ClinicWithOwner);
}

/**
 * R34/R35 — ACTIVE → SUSPENDED with a mandatory reason. The suspension
 * revokes every refresh token of the clinic's staff immediately; their next
 * request fails the authenticate gate (403 CLINIC_NOT_ACTIVE).
 */
export async function suspendClinic(actor: { id: string }, id: string, reason: string) {
  const clinic = await loadClinicOr404(id);
  if (clinic.status !== 'ACTIVE') {
    throw AppError.conflict(
      `Only an ACTIVE clinic can be suspended (current status: ${clinic.status})`,
      ErrorCode.INVALID_CLINIC_TRANSITION,
    );
  }

  await Clinic.findByIdAndUpdate(id, {
    $set: { status: 'SUSPENDED', statusReason: reason, suspendedAt: new Date() },
  });
  await revokeStaffSessionsForClinic(id);

  writeAudit({
    userId: actor.id,
    action: 'CLINIC_SUSPENDED',
    meta: { clinicId: id, name: clinic.name, code: clinic.code, reason },
  });
  return { id: clinic._id.toString(), status: 'SUSPENDED', statusReason: reason };
}

/** R34 — SUSPENDED → ACTIVE. */
export async function reactivateClinic(actor: { id: string }, id: string) {
  const clinic = await loadClinicOr404(id);
  if (clinic.status !== 'SUSPENDED') {
    throw AppError.conflict(
      `Only a SUSPENDED clinic can be reactivated (current status: ${clinic.status})`,
      ErrorCode.INVALID_CLINIC_TRANSITION,
    );
  }

  const updated = (await Clinic.findByIdAndUpdate(
    id,
    { $set: { status: 'ACTIVE', statusReason: null, suspendedAt: null } },
    { returnDocument: 'after' },
  ).lean()) as ClinicDoc | null;

  writeAudit({
    userId: actor.id,
    action: 'CLINIC_REACTIVATED',
    meta: { clinicId: id, name: clinic.name, code: clinic.code },
  });
  return toDTO({ ...(updated as ClinicDoc), ownerId: null } as ClinicWithOwner);
}
