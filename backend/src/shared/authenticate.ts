import type { NextFunction, Request, Response } from 'express';
import { jwtVerify } from 'jose';

import { env } from '../config/env.js';
import { User, STAFF_ROLES } from '../modules/auth/user.model.js';
import { Clinic } from '../modules/clinics/clinic.model.js';
import { AppError, ErrorCode } from './errors.js';
import { isTemporaryPasswordExpired } from '../modules/auth/temporary-password.js';

const accessSecret = new TextEncoder().encode(env.JWT_ACCESS_SECRET);

/**
 * Verifies the Bearer access token, then loads the user fresh from the DB.
 * The database read is what makes "deactivate account" take effect within
 * seconds instead of waiting out the token TTL (cahier rule R17).
 *
 * v1.6 R35 — the clinic status is ALSO re-read from the database on every
 * staff request: suspending a clinic expels its staff immediately, even with
 * an access token that is still unexpired. Patients are global accounts and
 * are not affected here (new tickets/bookings are refused by their services).
 */
export async function authenticate(req: Request, _res: Response, next: NextFunction): Promise<void> {
  const [scheme, token] = (req.headers.authorization ?? '').split(' ');
  if (scheme !== 'Bearer' || !token) {
    return next(AppError.unauthorized());
  }

  let userId: string;
  try {
    const { payload } = await jwtVerify(token, accessSecret);
    userId = String(payload.sub);
  } catch {
    return next(AppError.unauthorized('Invalid or expired access token'));
  }

  const user = await User.findById(userId).select('+temporaryPasswordExpiresAt');
  if (!user || !user.isActive) {
    return next(AppError.unauthorized('Session no longer valid'));
  }

  const clinicId = user.clinicId?.toString() ?? null;

  if (STAFF_ROLES.includes(user.role) && clinicId) {
    const clinic = await Clinic.findById(clinicId, { status: 1 }).lean();
    if (!clinic || clinic.status !== 'ACTIVE') {
      return next(
        new AppError(
          403,
          ErrorCode.CLINIC_NOT_ACTIVE,
          'Your clinic is not active — contact the platform administrator',
        ),
      );
    }
  }

  if (user.mustChangePassword) {
    const path = req.originalUrl.split('?', 1)[0];
    const isAllowed =
      (req.method === 'GET' && path === '/api/v1/auth/me') ||
      (req.method === 'POST' && path === '/api/v1/auth/logout') ||
      (req.method === 'POST' && path === '/api/v1/auth/change-password');

    if (!isAllowed) {
      return next(
        new AppError(
          403,
          ErrorCode.PASSWORD_CHANGE_REQUIRED,
          'Change the temporary password before using this service',
        ),
      );
    }

    if (
      req.method === 'POST' &&
      path === '/api/v1/auth/change-password' &&
      isTemporaryPasswordExpired(user)
    ) {
      return next(
        new AppError(
          403,
          ErrorCode.TEMPORARY_PASSWORD_EXPIRED,
          'The temporary password has expired — contact your clinic administrator',
        ),
      );
    }
  }

  req.user = {
    id: user._id.toString(),
    role: user.role,
    clinicId,
    doctorId: user.doctorId?.toString() ?? null,
    mustChangePassword: user.mustChangePassword,
    isOwner: user.isOwner === true,
  };
  next();
}
