import crypto from 'node:crypto';
import type { Types } from 'mongoose';

import argon2 from 'argon2';
import mongoose from 'mongoose';

import { AppError, ErrorCode } from '../../shared/errors.js';
import { pageMeta, type PageMeta } from '../../shared/pagination.js';
import { writeAudit } from '../audit/audit-log.model.js';
import { listAdminAuditLogs } from '../audit/audit.service.js';
import { revokeAllForUser } from '../auth/token.service.js';
import { temporaryPasswordExpiry } from '../auth/temporary-password.js';
import { User, type IUser } from '../auth/user.model.js';
import { Clinic, type IClinic } from '../clinics/clinic.model.js';
import { Doctor, type IDoctor } from '../doctors/doctor.model.js';
import { QueueTicket } from '../tickets/queue-ticket.model.js';
import { Appointment } from '../appointments/appointment.model.js';
import { now, zonedDay } from '../../shared/clock.js';

/**
 * Administration space of ONE clinic (cahier section 23 + v1.6 section 27.3,
 * rules R16–R21 and R31/R36/R37):
 * - the clinic always comes from the token, never from the body/URL (R31);
 * - only the OWNER creates ADMIN accounts (R36);
 * - the owner cannot be deactivated or downgraded by another admin (R36);
 * - each clinic always keeps at least one active admin (R18/R37);
 * - temporary passwords are shown exactly once (R19).
 */

const ADMIN_ROLE = 'ADMIN';

function toUserDTO(user: IUser & { _id: Types.ObjectId }) {
  return {
    id: user._id.toString(),
    name: user.name,
    email: user.email,
    role: user.role,
    clinicId: user.clinicId?.toString() ?? null,
    doctorId: user.doctorId?.toString() ?? null,
    isOwner: user.isOwner ?? false,
    isActive: user.isActive,
    mustChangePassword: user.mustChangePassword,
    createdBy: user.createdBy ?? null,
    createdAt: user.createdAt,
  };
}

/** Full clinic view for its own administrator (includes the code, R33). */
function toClinicDTO(clinic: IClinic & { _id: Types.ObjectId }) {
  return {
    id: clinic._id.toString(),
    name: clinic.name,
    address: clinic.address,
    city: clinic.city,
    phone: clinic.phone ?? null,
    timezone: clinic.timezone,
    openingHours: clinic.openingHours,
    avgConsultationMinutesDefault: clinic.avgConsultationMinutesDefault,
    queuePaused: clinic.queuePaused,
    // v1.6 — identity and visibility of the clinic (R33/US57).
    code: clinic.code,
    status: clinic.status,
    isListed: clinic.isListed,
    createdVia: clinic.createdVia,
    ownerId: clinic.ownerId?.toString() ?? null,
    logoUrl: clinic.logoUrl ?? null,
    coverUrl: clinic.coverUrl ?? null,
  };
}

function toDoctorDTO(doctor: IDoctor & { _id: Types.ObjectId }) {
  return {
    id: doctor._id.toString(),
    clinicId: doctor.clinicId.toString(),
    userId: doctor.userId?.toString() ?? null,
    fullName: doctor.fullName,
    speciality: doctor.speciality,
    slotMinutes: doctor.slotMinutes,
    schedule: doctor.schedule,
  };
}

/** R19 — random readable temporary password, shown once. */
export function generateTemporaryPassword(): string {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  const bytes = crypto.randomBytes(14);
  return [...bytes].map((b) => alphabet[b % alphabet.length]).join('') + '9!';
}

export interface AdminActor {
  id: string;
  label: string;
  clinicId: string;
  isOwner: boolean;
}

// ---- Users of MY clinic (R31 — everything below is token-scoped) ----

export async function listUsers(
  actor: AdminActor,
  filters: { role?: string; page: number; limit: number },
) {
  const filter: Record<string, unknown> = { clinicId: actor.clinicId };
  if (filters.role) filter.role = filters.role;

  const [items, total] = await Promise.all([
    User.find(filter)
      .sort({ createdAt: -1 })
      .skip((filters.page - 1) * filters.limit)
      .limit(filters.limit)
      .lean(),
    User.countDocuments(filter),
  ]);
  return {
    data: items.map((u) => toUserDTO(u as IUser & { _id: Types.ObjectId })),
    meta: pageMeta(total, filters.page, filters.limit),
  };
}

export interface CreateStaffInput {
  name: string;
  email: string;
  role: 'RECEPTIONIST' | 'DOCTOR' | 'ADMIN';
  phone?: string;
  doctor?: { speciality: string; slotMinutes: number; schedule: { weekday: number; start: string; end: string }[] };
}

export async function createStaff(actor: AdminActor, input: CreateStaffInput) {
  // R36 — only the owner invites another administrator.
  if (input.role === ADMIN_ROLE && !actor.isOwner) {
    throw AppError.forbidden('Only the clinic owner can create an ADMIN account');
  }

  const exists = await User.exists({ email: input.email });
  if (exists) throw AppError.emailTaken();

  const temporaryPassword = generateTemporaryPassword();
  const user = await User.create({
    name: input.name,
    email: input.email,
    passwordHash: await argon2.hash(temporaryPassword, { type: argon2.argon2id }),
    role: input.role,
    clinicId: actor.clinicId, // R31 — from the token, never from the body
    phone: input.phone ?? null,
    mustChangePassword: true, // R19: change required at first login
    temporaryPasswordExpiresAt: temporaryPasswordExpiry(),
    createdBy: actor.label,
  });

  if (input.role === 'DOCTOR') {
    if (!input.doctor) {
      throw AppError.validation('A DOCTOR account requires the doctor profile (speciality, schedule)');
    }
    const profile = await Doctor.create({
      clinicId: actor.clinicId,
      userId: user._id,
      fullName: input.name,
      speciality: input.doctor.speciality,
      slotMinutes: input.doctor.slotMinutes,
      schedule: input.doctor.schedule,
    });
    user.doctorId = profile._id;
    await user.save();
  }

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: input.role === ADMIN_ROLE ? 'ADMIN_INVITED' : 'STAFF_CREATED',
    targetUserId: user._id.toString(),
    meta: { role: input.role, email: input.email },
  });

  return { user: toUserDTO(user), temporaryPassword };
}

export interface UpdateUserPatch {
  name?: string;
  isActive?: boolean;
}

export async function updateUser(
  actor: AdminActor,
  targetId: string,
  patch: UpdateUserPatch,
) {
  // R31 — a user of ANOTHER clinic does not exist for this admin (404).
  const target = await User.findById(targetId);
  if (!target || target.clinicId?.toString() !== actor.clinicId) {
    throw AppError.notFound('User not found');
  }

  if (patch.isActive === false) {
    // R36 — the owner can be neither deactivated nor downgraded by anyone else.
    if (target.isOwner && target._id.toString() !== actor.id) {
      throw AppError.conflict(
        'The clinic owner cannot be deactivated by another administrator',
        ErrorCode.OWNER_PROTECTED,
      );
    }
    // R18 — an admin cannot deactivate themselves...
    if (target._id.toString() === actor.id && target.role === ADMIN_ROLE) {
      throw AppError.conflict(
        'An administrator cannot deactivate their own account',
        ErrorCode.LAST_ADMIN,
      );
    }
    // R37 — ...and every clinic keeps at least one active administrator.
    if (target.role === ADMIN_ROLE) {
      const otherActiveAdmins = await User.countDocuments({
        role: ADMIN_ROLE,
        isActive: true,
        clinicId: actor.clinicId,
        _id: { $ne: target._id },
      });
      if (otherActiveAdmins === 0) {
        throw AppError.conflict(
          'The last active administrator cannot be deactivated',
          ErrorCode.LAST_ADMIN,
        );
      }
    }
  }

  if (patch.name !== undefined) target.name = patch.name;
  if (patch.isActive !== undefined) target.isActive = patch.isActive;
  await target.save();

  // R17 — deactivation revokes every refresh token right away.
  if (patch.isActive === false) await revokeAllForUser(target._id.toString());

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: 'STAFF_UPDATED',
    targetUserId: target._id.toString(),
    meta: { ...patch },
  });
  return toUserDTO(target);
}

export async function resetUserPassword(actor: AdminActor, targetId: string) {
  // R31 — 404 outside the clinic; R36 — resetting the owner's password would
  // be an account takeover, only the owner can change their own password.
  const target = await User.findById(targetId);
  if (!target || target.clinicId?.toString() !== actor.clinicId) {
    throw AppError.notFound('User not found');
  }
  if (target.isOwner && target._id.toString() !== actor.id) {
    throw AppError.conflict(
      'Only the owner can change their own password',
      ErrorCode.OWNER_PROTECTED,
    );
  }

  const temporaryPassword = generateTemporaryPassword();
  target.passwordHash = await argon2.hash(temporaryPassword, { type: argon2.argon2id });
  target.mustChangePassword = true;
  target.temporaryPasswordExpiresAt = temporaryPasswordExpiry();
  target.failedLogins = 0;
  target.lockedUntil = null;
  await target.save();

  await revokeAllForUser(target._id.toString());

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: 'PASSWORD_RESET',
    targetUserId: target._id.toString(),
  });
  return { user: toUserDTO(target), temporaryPassword };
}

// ---- My clinic (R31/R33) ----

export async function getOwnClinic(clinicId: string) {
  const clinic = (await Clinic.findById(clinicId).lean()) as (IClinic & { _id: Types.ObjectId }) | null;
  if (!clinic) throw AppError.notFound('Clinic not found');
  return toClinicDTO(clinic);
}

export async function updateClinic(clinicId: string, patch: Record<string, unknown>) {
  const clinic = (await Clinic.findByIdAndUpdate(clinicId, { $set: patch }, { returnDocument: 'after' }).lean()) as
    | (IClinic & { _id: Types.ObjectId })
    | null;
  if (!clinic) throw AppError.notFound('Clinic not found');
  return toClinicDTO(clinic);
}

/**
 * R36 — ownership transfer. The owner re-enters their password (401 when
 * wrong); the target must be another ACTIVE ADMIN of the SAME clinic (404
 * when outside the clinic, 409 otherwise). The swap of isOwner flags, the
 * clinic.ownerId update and the audit entry happen in one transaction, and
 * the partial unique index on {clinicId} where isOwner=true is the final
 * arbiter against two owners.
 */
export async function transferOwnership(
  actor: AdminActor,
  password: string,
  targetUserId: string,
): Promise<void> {
  const owner = await User.findById(actor.id);
  if (!owner) throw AppError.unauthorized('Session no longer valid');

  const passwordOk = await argon2.verify(owner.passwordHash, password);
  if (!passwordOk) {
    throw AppError.unauthorized('Password is incorrect', ErrorCode.INVALID_CREDENTIALS);
  }

  if (!owner.isOwner) {
    throw AppError.forbidden('Only the clinic owner can transfer ownership');
  }

  const target = (await User.findOne({ _id: targetUserId, clinicId: actor.clinicId })) as
    | (IUser & { _id: Types.ObjectId })
    | null;
  if (!target) throw AppError.notFound('User not found');
  if (target._id.toString() === actor.id) {
    throw AppError.conflict('You already own this clinic');
  }
  if (target.role !== ADMIN_ROLE || !target.isActive) {
    throw AppError.conflict(
      'Ownership can only be transferred to an active ADMIN of this clinic',
      ErrorCode.OWNER_PROTECTED,
    );
  }

  await mongoose.connection.transaction(async (session) => {
    await User.updateOne({ _id: owner._id }, { $set: { isOwner: false } }, { session });
    await User.updateOne({ _id: target._id }, { $set: { isOwner: true } }, { session });
    await Clinic.updateOne({ _id: owner.clinicId }, { $set: { ownerId: target._id } }, { session });
  });

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: 'OWNERSHIP_TRANSFERRED',
    targetUserId: target._id.toString(),
    meta: { toEmail: target.email },
  });
}

// ---- Doctors & schedules (US33) ----

export async function createDoctorProfile(
  clinicId: string,
  input: {
    fullName: string;
    speciality: string;
    slotMinutes: number;
    schedule: { weekday: number; start: string; end: string }[];
  },
) {
  const doctor = await Doctor.create({ ...input, clinicId });
  return toDoctorDTO(doctor);
}

export async function updateSchedule(
  actor: AdminActor,
  doctorId: string,
  patch: {
    schedule: { weekday: number; start: string; end: string }[];
    slotMinutes?: number;
  },
) {
  // R31 — a doctor of another clinic does not exist for this admin (404).
  const doctor = await Doctor.findById(doctorId);
  if (!doctor || doctor.clinicId?.toString() !== actor.clinicId) {
    throw AppError.notFound('Doctor not found');
  }

  doctor.schedule = patch.schedule;
  if (patch.slotMinutes !== undefined) doctor.slotMinutes = patch.slotMinutes;
  await doctor.save();

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: 'SCHEDULE_UPDATED',
    meta: { doctorId, slotMinutes: doctor.slotMinutes },
  });
  return toDoctorDTO(doctor);
}

// ---- Overview (section 23.2: numbers of MY clinic, never global) ----

export async function adminStats(actor: AdminActor) {
  const clinicId = actor.clinicId;
  const clinic = (await Clinic.findById(clinicId, { status: 1, timezone: 1, queuePaused: 1 }).lean()) as
    | Pick<IClinic, 'status' | 'timezone' | 'queuePaused'>
    | null;

  const day = zonedDay(now(), clinic?.timezone ?? 'Africa/Ouagadougou');

  const [doctors, staff, ticketsToday, appointmentsToday] = await Promise.all([
    Doctor.countDocuments({ clinicId }),
    User.countDocuments({ clinicId, role: { $in: ['RECEPTIONIST', 'ADMIN'] } }),
    QueueTicket.find({ clinicId, day }, { patientId: 1, walkInName: 1 }).lean(),
    Appointment.find({ clinicId, date: day }, { patientId: 1 }).lean(),
  ]);

  // "Patients du jour" — distinct patients across tickets and appointments,
  // plus walk-ins (no account) counted individually.
  const seen = new Set<string>();
  let walkIns = 0;
  for (const t of ticketsToday) {
    const pid = t.patientId?.toString();
    if (pid) seen.add(pid);
    else if (t.walkInName) walkIns += 1;
  }
  for (const a of appointmentsToday) {
    const pid = a.patientId?.toString();
    if (pid) seen.add(pid);
  }

  return {
    clinic: { status: clinic?.status ?? 'ACTIVE', queuePaused: clinic?.queuePaused ?? false },
    doctors,
    staff,
    patientsToday: seen.size + walkIns,
  };
}

export { listAdminAuditLogs, toClinicDTO, toDoctorDTO, toUserDTO };
