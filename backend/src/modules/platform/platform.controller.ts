import type { Request, Response } from 'express';

import { AppError } from '../../shared/errors.js';
import { listPlatformAuditLogs } from '../audit/audit.service.js';
import * as service from './platform.service.js';

function actor(req: Request): { id: string; label: string } {
  if (!req.user) throw AppError.unauthorized();
  return { id: req.user.id, label: `superadmin:${req.user.id}` };
}

export async function stats(_req: Request, res: Response): Promise<void> {
  res.json({ data: await service.platformStats() });
}

export async function listClinics(req: Request, res: Response): Promise<void> {
  const query = res.locals.validated!.query as unknown as { status?: string; q?: string; page: number; limit: number };
  res.json(await service.listPlatformClinics(query));
}

export async function getClinic(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  res.json({ data: await service.getClinicDetail(id) });
}

export async function createClinic(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Parameters<typeof service.createClinicByPlatform>[1];
  // R19/R39 — the temporary password is displayed exactly once, in this response.
  res.status(201).json({ data: await service.createClinicByPlatform(actor(req), body) });
}

export async function approve(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  res.json({ data: await service.approveClinic(actor(req), id) });
}

export async function suspend(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  const { reason } = res.locals.validated!.body as unknown as { reason: string };
  res.json({ data: await service.suspendClinic(actor(req), id, reason) });
}

export async function reactivate(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  res.json({ data: await service.reactivateClinic(actor(req), id) });
}

export async function auditLogs(req: Request, res: Response): Promise<void> {
  const query = res.locals.validated!.query as unknown as { action?: string; page: number; limit: number };
  res.json(await listPlatformAuditLogs(query));
}
