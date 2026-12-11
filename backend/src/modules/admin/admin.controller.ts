import type { Request, Response } from 'express';

import { AppError } from '../../shared/errors.js';
import { resolveOwnClinicOr404 } from '../../shared/authorize.js';
import * as service from './admin.service.js';
import type { AdminActor } from './admin.service.js';
import * as images from './image.service.js';

/**
 * All handlers below build the actor from the verified token: the clinic id
 * and the owner flag NEVER come from the request (R31).
 */
function actor(req: Request): AdminActor {
  if (!req.user) throw AppError.unauthorized();
  if (!req.user.clinicId) throw AppError.forbidden('No clinic bound to this account');
  return {
    id: req.user.id,
    label: `admin:${req.user.id}`,
    clinicId: req.user.clinicId,
    isOwner: req.user.isOwner,
  };
}

// ---- Staff accounts (R16–R19, R36) ----

export async function listUsers(req: Request, res: Response): Promise<void> {
  const query = res.locals.validated!.query as unknown as { role?: string; page: number; limit: number };
  res.json(await service.listUsers(actor(req), query));
}

export async function createUser(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Parameters<typeof service.createStaff>[1];
  const result = await service.createStaff(actor(req), body);
  // The temporary password is shown exactly once (R19).
  res.status(201).json({ data: result });
}

export async function updateUser(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  const body = res.locals.validated!.body as unknown as { name?: string; isActive?: boolean };
  res.json({ data: await service.updateUser(actor(req), id, body) });
}

export async function resetPassword(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  res.json({ data: await service.resetUserPassword(actor(req), id) });
}

// ---- My clinic (R31: /me canonical; :id accepted only when it is my own) ----

export async function getClinic(req: Request, res: Response): Promise<void> {
  res.json({ data: await service.getOwnClinic(resolveOwnClinicOr404(req)) });
}

export async function updateClinic(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Record<string, unknown>;
  res.json({ data: await service.updateClinic(resolveOwnClinicOr404(req), body) });
}

export async function transferOwnership(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as { password: string; targetUserId: string };
  resolveOwnClinicOr404(req); // :id must be "me" or my own clinic id (R31)
  await service.transferOwnership(actor(req), body.password, body.targetUserId);
  res.status(204).send();
}

export async function createDoctor(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Parameters<typeof service.createDoctorProfile>[1];
  res.status(201).json({ data: await service.createDoctorProfile(resolveOwnClinicOr404(req), body) });
}

export async function updateSchedule(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  const body = res.locals.validated!.body as unknown as { schedule: { weekday: number; start: string; end: string }[]; slotMinutes?: number };
  res.json({ data: await service.updateSchedule(actor(req), id, body) });
}

// ---- Journal & overview (R13/R21/R31) ----

export async function auditLogs(req: Request, res: Response): Promise<void> {
  const query = res.locals.validated!.query as unknown as { action?: string; page: number; limit: number };
  const a = actor(req);
  res.json(await service.listAdminAuditLogs({ clinicId: a.clinicId, ...query }));
}

export async function stats(req: Request, res: Response): Promise<void> {
  res.json({ data: await service.adminStats(actor(req)) });
}

// ---- Clinic images (R26–R30) ----

export async function uploadUrl(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as { kind: 'LOGO' | 'COVER'; contentType: 'image/jpeg' | 'image/png' | 'image/webp'; sizeBytes: number };
  res.json({ data: await images.createUploadUrl(actor(req).id, resolveOwnClinicOr404(req), body) });
}

export async function confirmUpload(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as { kind: 'LOGO' | 'COVER'; key: string };
  res.json({ data: await images.confirmUpload(actor(req).id, resolveOwnClinicOr404(req), body.kind, body.key) });
}

export async function deleteImage(req: Request, res: Response): Promise<void> {
  const { kind } = res.locals.validated!.params as unknown as { kind: 'LOGO' | 'COVER' };
  await images.deleteImage(resolveOwnClinicOr404(req), kind);
  res.status(204).send();
}
