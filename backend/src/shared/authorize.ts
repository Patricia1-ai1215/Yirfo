import type { NextFunction, Request, Response } from 'express';

import { AppError } from './errors.js';
import type { Role } from '../modules/auth/user.model.js';

/**
 * Role gate (cahier rule R5 / OWASP API5). Usage:
 *   authorize('RECEPTIONIST')            — exact roles allowed
 *   authorize()                          — any authenticated user
 */
export function authorize(...roles: Role[]) {
  return (req: Request, _res: Response, next: NextFunction): void => {
    if (!req.user) return next(AppError.unauthorized());
    if (roles.length > 0 && !roles.includes(req.user.role)) return next(AppError.forbidden());
    next();
  };
}

/**
 * Clinic scoping for staff routes (R5, extended to ADMIN by v1.6 R31: "the
 * admin of clinic A must not be able to do anything on clinic B"). The clinic
 * id comes from :id in the path. Place AFTER authorize(...) in the chain.
 *
 * R5 routes answer 403 — section 5 of the cahier: "403 pour un rôle ou une
 * clinique interdits". (The /admin/clinics/:id case is different: R31 asks
 * for a 404 that hides the other clinic — see resolveOwnClinicOr404.)
 */
export function authorizeClinicScope(paramName = 'id') {
  return (req: Request, _res: Response, next: NextFunction): void => {
    const user = req.user;
    if (!user) return next(AppError.unauthorized());

    const targetClinicId = req.params[paramName];
    const scopedRoles: Role[] = ['RECEPTIONIST', 'DOCTOR', 'ADMIN'];
    if (scopedRoles.includes(user.role) && user.clinicId !== targetClinicId) {
      return next(AppError.forbidden('You can only act within your own clinic'));
    }
    next();
  };
}

/**
 * v1.6 R31 — resolver for /admin/clinics/:id (or :id = "me"). Returns the
 * caller's clinicId when the target matches, otherwise a 404 that hides the
 * existence of other clinics. Used by the admin clinic endpoints.
 */
export function resolveOwnClinicOr404(req: Request, paramName = 'id'): string {
  const user = req.user;
  if (!user?.clinicId) throw AppError.unauthorized();

  const target = req.params[paramName];
  if (target === 'me' || target === user.clinicId) return user.clinicId;
  // Another clinic's id: 404, never 403 — do not reveal that it exists.
  throw AppError.notFound('Clinic not found');
}
