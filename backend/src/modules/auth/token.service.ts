import crypto from 'node:crypto';

import { SignJWT } from 'jose';
import type { HydratedDocument } from 'mongoose';

import { env } from '../../config/env.js';
import { AppError, ErrorCode } from '../../shared/errors.js';
import { RefreshToken, type IRefreshToken } from './refresh-token.model.js';
import { User, STAFF_ROLES, type IUser } from './user.model.js';
import { Clinic } from '../clinics/clinic.model.js';
import { isTemporaryPasswordExpired } from './temporary-password.js';

const accessSecret = new TextEncoder().encode(env.JWT_ACCESS_SECRET);
const REFRESH_BYTES = 48;

export interface SessionTokens {
  accessToken: string;
  refreshToken: string;
}

export function hashToken(raw: string): string {
  return crypto.createHash('sha256').update(raw).digest('hex');
}

async function signAccessToken(user: HydratedDocument<IUser>): Promise<string> {
  return new SignJWT({
    role: user.role,
    clinicId: user.clinicId?.toString(),
    doctorId: user.doctorId?.toString(),
  })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(user._id.toString())
    .setIssuedAt()
    .setExpirationTime(env.ACCESS_TOKEN_TTL)
    .sign(accessSecret);
}

async function createRefreshToken(userId: string, familyId: string): Promise<string> {
  const raw = crypto.randomBytes(REFRESH_BYTES).toString('base64url');
  await RefreshToken.create({
    userId,
    tokenHash: hashToken(raw),
    familyId,
    expiresAt: new Date(Date.now() + env.REFRESH_TTL_DAYS * 24 * 60 * 60 * 1000),
  });
  return raw;
}

/** Issues a brand-new session (one family). Used by register and login. */
export async function issueSession(user: HydratedDocument<IUser>): Promise<SessionTokens> {
  const familyId = crypto.randomUUID();
  return {
    accessToken: await signAccessToken(user),
    refreshToken: await createRefreshToken(user._id.toString(), familyId),
  };
}

/**
 * Rotates a refresh token (cahier section 8.1):
 * - the presented token must exist, be unrevoked and unexpired;
 * - it is revoked and replaced by a NEW token in the SAME family;
 * - presenting a revoked token again = REUSE = the whole family is revoked
 *   (this is how a stolen refresh token kills itself).
 */
export async function rotateSession(rawRefresh: string): Promise<SessionTokens> {
  const stored: HydratedDocument<IRefreshToken> | null = await RefreshToken.findOne({
    tokenHash: hashToken(rawRefresh),
  });

  if (!stored) {
    throw AppError.unauthorized('Invalid refresh token', ErrorCode.INVALID_REFRESH);
  }

  if (stored.revokedAt) {
    await RefreshToken.updateMany(
      { familyId: stored.familyId, revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    throw AppError.unauthorized(
      'Refresh token reuse detected — the session family has been revoked',
      ErrorCode.SESSION_REUSED,
    );
  }

  if (stored.expiresAt.getTime() <= Date.now()) {
    throw AppError.unauthorized('Refresh token expired', ErrorCode.INVALID_REFRESH);
  }

  const user = await User.findById(stored.userId).select('+temporaryPasswordExpiresAt');
  if (!user || !user.isActive) {
    await RefreshToken.updateMany(
      { familyId: stored.familyId, revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    throw AppError.unauthorized('Session no longer valid', ErrorCode.ACCOUNT_DISABLED);
  }

  if (user.mustChangePassword) {
    const expired = isTemporaryPasswordExpired(user);
    throw new AppError(
      403,
      expired ? ErrorCode.TEMPORARY_PASSWORD_EXPIRED : ErrorCode.PASSWORD_CHANGE_REQUIRED,
      expired
        ? 'The temporary password has expired — contact your clinic administrator'
        : 'Change the temporary password before renewing this session',
    );
  }

  // v1.6 R35 — the clinic status is re-read at refresh too: a suspended
  // clinic's staff cannot renew their session even with a valid refresh token.
  if (STAFF_ROLES.includes(user.role) && user.clinicId) {
    const clinic = await Clinic.findById(user.clinicId, { status: 1 }).lean();
    if (!clinic || clinic.status !== 'ACTIVE') {
      await RefreshToken.updateMany(
        { familyId: stored.familyId, revokedAt: null },
        { $set: { revokedAt: new Date() } },
      );
      throw new AppError(
        403,
        ErrorCode.CLINIC_NOT_ACTIVE,
        'Your clinic is not active — contact the platform administrator',
      );
    }
  }

  const newRaw = crypto.randomBytes(REFRESH_BYTES).toString('base64url');
  await RefreshToken.updateOne(
    { _id: stored._id },
    { $set: { revokedAt: new Date(), replacedBy: hashToken(newRaw) } },
  );
  await RefreshToken.create({
    userId: user._id,
    tokenHash: hashToken(newRaw),
    familyId: stored.familyId,
    expiresAt: new Date(Date.now() + env.REFRESH_TTL_DAYS * 24 * 60 * 60 * 1000),
  });

  return { accessToken: await signAccessToken(user), refreshToken: newRaw };
}

/** Logout for ONE device: revokes the family the presented token belongs to. */
export async function revokeFamily(rawRefresh: string, userId: string): Promise<void> {
  const stored = await RefreshToken.findOne({ tokenHash: hashToken(rawRefresh), userId });
  if (!stored) return;
  await RefreshToken.updateMany(
    { familyId: stored.familyId, revokedAt: null },
    { $set: { revokedAt: new Date() } },
  );
}

/** Logout everywhere (or account deactivation): revokes all sessions. */
export async function revokeAllForUser(userId: string): Promise<void> {
  await RefreshToken.updateMany({ userId, revokedAt: null }, { $set: { revokedAt: new Date() } });
}

/**
 * v1.6 R35 — suspending a clinic revokes every refresh token of its staff
 * (same effect as disabling the accounts, R17). Patients keep their sessions:
 * their history stays readable; only NEW tickets/bookings are refused.
 */
export async function revokeStaffSessionsForClinic(clinicId: string): Promise<void> {
  const staff = await User.find({ clinicId, role: { $in: STAFF_ROLES } }).select('_id').lean();
  if (staff.length === 0) return;
  await RefreshToken.updateMany(
    { userId: { $in: staff.map((u) => u._id) }, revokedAt: null },
    { $set: { revokedAt: new Date() } },
  );
}
