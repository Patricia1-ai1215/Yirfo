import argon2 from 'argon2';
import mongoose, { type HydratedDocument } from 'mongoose';

import { AppError, ErrorCode } from '../../shared/errors.js';
import type { IUser } from './user.model.js';
import { User, STAFF_ROLES } from './user.model.js';
import { RefreshToken } from './refresh-token.model.js';
import { Clinic } from '../clinics/clinic.model.js';
import { Doctor } from '../doctors/doctor.model.js';
import { isTemporaryPasswordExpired } from './temporary-password.js';
import {
  hashToken,
  issueSession,
  revokeAllForUser,
  revokeFamily,
  type SessionTokens,
} from './token.service.js';

const MAX_FAILED_LOGINS = 5; // cahier 23.1: 5 failures → lock
const LOCK_MINUTES = 15;

// The public shape of a user. passwordHash, failedLogins and lockedUntil are
// NEVER part of it (cahier 8.3 API3: output DTOs without secrets).
function toUserDTO(user: HydratedDocument<IUser>) {
  return {
    id: user._id.toString(),
    name: user.name,
    email: user.email,
    role: user.role,
    clinicId: user.clinicId?.toString() ?? null,
    doctorId: user.doctorId?.toString() ?? null,
    phone: user.phone ?? null,
    isOwner: user.isOwner === true,
    mustChangePassword: user.mustChangePassword,
    createdAt: user.createdAt,
  };
}

export interface AuthResult extends SessionTokens {
  user: ReturnType<typeof toUserDTO>;
}

/**
 * R35 — staff of a clinic that is not ACTIVE cannot use the API at all:
 * same 403 at login, at refresh and on every request (authenticate gate).
 * SUPER_ADMIN and PATIENT have no clinicId and pass through.
 */
async function assertClinicActiveForStaff(user: HydratedDocument<IUser>): Promise<void> {
  if (!STAFF_ROLES.includes(user.role) || !user.clinicId) return;
  const clinic = await Clinic.findById(user.clinicId, { status: 1 }).lean();
  if (!clinic || clinic.status !== 'ACTIVE') {
    throw new AppError(
      403,
      ErrorCode.CLINIC_NOT_ACTIVE,
      'Your clinic is not active — contact the platform administrator',
    );
  }
}

export interface RegisterInput {
  name: string;
  email: string;
  password: string;
  phone?: string;
}

export interface LoginInput {
  email: string;
  password: string;
}

export interface UpdateMyProfileInput {
  name: string;
  phone?: string | null;
}

export interface ChangePasswordInput {
  currentPassword: string;
  newPassword: string;
  refreshToken?: string;
}

/**
 * Public registration creates a PATIENT, always (cahier section 2).
 * The Zod schema already stripped any injected `role`/`isActive`/… fields.
 */
export async function register(input: RegisterInput): Promise<AuthResult> {
  const exists = await User.exists({ email: input.email });
  if (exists) throw AppError.emailTaken();

  const user = await User.create({
    name: input.name,
    email: input.email,
    passwordHash: await argon2.hash(input.password, { type: argon2.argon2id }),
    role: 'PATIENT',
    phone: input.phone ?? null,
    createdBy: 'public-register',
  });

  return { user: toUserDTO(user), ...(await issueSession(user)) };
}

export async function login(input: LoginInput): Promise<AuthResult> {
  const user = await User.findOne({ email: input.email }).select(
    '+failedLogins +lockedUntil +temporaryPasswordExpiresAt',
  );

  // Same error for unknown email and wrong password (cahier 23.1).
  if (!user) throw AppError.invalidCredentials();

  // A locked account is rejected even if the password is now correct (23.1).
  if (user.lockedUntil && user.lockedUntil.getTime() > Date.now()) {
    throw new AppError(
      429,
      ErrorCode.ACCOUNT_LOCKED,
      'Account temporarily locked after too many failed attempts. Try again later.',
    );
  }

  const passwordOk = await argon2.verify(user.passwordHash, input.password);
  if (!passwordOk) {
    user.failedLogins += 1;
    if (user.failedLogins >= MAX_FAILED_LOGINS) {
      user.lockedUntil = new Date(Date.now() + LOCK_MINUTES * 60 * 1000);
      user.failedLogins = 0;
    }
    await user.save();
    throw AppError.invalidCredentials();
  }

  // Only check disability AFTER credentials are valid — never confirm that an
  // account exists to an unauthenticated caller.
  if (!user.isActive) {
    throw new AppError(403, ErrorCode.ACCOUNT_DISABLED, 'This account has been disabled');
  }

  // R35 — a staff account of a suspended/pending clinic is refused here.
  await assertClinicActiveForStaff(user);

  if (isTemporaryPasswordExpired(user)) {
    throw new AppError(
      403,
      ErrorCode.TEMPORARY_PASSWORD_EXPIRED,
      'The temporary password has expired — contact your clinic administrator',
    );
  }

  user.failedLogins = 0;
  user.lockedUntil = null;
  await user.save();

  return { user: toUserDTO(user), ...(await issueSession(user)) };
}

export async function me(userId: string) {
  const user = await User.findById(userId);
  if (!user || !user.isActive) throw AppError.unauthorized('Session no longer valid');
  await assertClinicActiveForStaff(user);
  return toUserDTO(user);
}

export async function updateMe(userId: string, input: UpdateMyProfileInput) {
  let updatedUser: HydratedDocument<IUser> | undefined;
  await mongoose.connection.transaction(async (session) => {
    const user = await User.findById(userId).session(session);
    if (!user || !user.isActive) throw AppError.unauthorized('Session no longer valid');
    await assertClinicActiveForStaff(user);

    user.name = input.name;
    if (input.phone !== undefined) user.phone = input.phone;
    await user.save({ session });

    if (user.role === 'DOCTOR' && user.doctorId) {
      await Doctor.updateOne(
        { _id: user.doctorId, userId: user._id },
        { $set: { fullName: user.name } },
        { session },
      );
    }
    updatedUser = user;
  });

  if (!updatedUser) throw AppError.unauthorized('Session no longer valid');
  return toUserDTO(updatedUser);
}

export async function changePassword(userId: string, input: ChangePasswordInput): Promise<void> {
  const user = await User.findById(userId).select('+temporaryPasswordExpiresAt');
  if (!user) throw AppError.unauthorized('Session no longer valid');
  if (isTemporaryPasswordExpired(user)) {
    throw new AppError(
      403,
      ErrorCode.TEMPORARY_PASSWORD_EXPIRED,
      'The temporary password has expired — contact your clinic administrator',
    );
  }

  const currentOk = await argon2.verify(user.passwordHash, input.currentPassword);
  if (!currentOk) {
    throw AppError.unauthorized('Current password is incorrect', ErrorCode.INVALID_CREDENTIALS);
  }

  user.passwordHash = await argon2.hash(input.newPassword, { type: argon2.argon2id });
  user.mustChangePassword = false;
  user.temporaryPasswordExpiresAt = null;
  user.failedLogins = 0;
  user.lockedUntil = null;
  await user.save();

  // Real-world default: keep the current device's session, revoke everyone else.
  if (input.refreshToken) {
    const current = await RefreshToken.findOne({
      tokenHash: hashToken(input.refreshToken),
      userId,
    }).lean();
    if (current) {
      await RefreshToken.updateMany(
        { userId, revokedAt: null, familyId: { $ne: current.familyId } },
        { $set: { revokedAt: new Date() } },
      );
      return;
    }
  }
  await revokeAllForUser(userId);
}

export async function logout(userId: string, refreshToken?: string): Promise<void> {
  if (refreshToken) {
    await revokeFamily(refreshToken, userId); // this device only
  } else {
    await revokeAllForUser(userId); // logout everywhere
  }
}
