import type { Request, Response } from 'express';

import * as service from './super-admin.service.js';

export async function listClinics(req: Request, res: Response): Promise<void> {
  const query = res.locals.validated!.query as unknown as {
    q?: string;
    city?: string;
    isActive?: 'true' | 'false';
    page: number;
    limit: number;
  };
  res.json(await service.listClinics(query));
}

export async function createClinic(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Parameters<typeof service.createClinic>[1];
  res.status(201).json({ data: await service.createClinic(req.user!.id, body) });
}

export async function updateClinicStatus(req: Request, res: Response): Promise<void> {
  const { id } = res.locals.validated!.params as unknown as { id: string };
  const { isActive } = res.locals.validated!.body as unknown as { isActive: boolean };
  res.json({ data: await service.setClinicStatus(req.user!.id, id, isActive) });
}
