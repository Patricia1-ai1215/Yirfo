import type { Request, Response } from 'express';

import * as service from './onboarding.service.js';

/**
 * Section 27.2 — the success screen shows the clinic code, its QR and the
 * "Awaiting validation" status. The response carries exactly that.
 */
export async function onboard(req: Request, res: Response): Promise<void> {
  const body = res.locals.validated!.body as unknown as Parameters<typeof service.onboardClinic>[0];
  res.status(201).json({ data: await service.onboardClinic(body) });
}
