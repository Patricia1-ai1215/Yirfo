import type { Request, Response } from 'express';

import {
  displayView,
  extractDisplayToken,
  openDisplayStream,
  signDisplayToken,
} from './display.service.js';

/** R15 (explicit client waiver) — GET /api/v1/clinics/:id/display */
export async function display(req: Request, res: Response): Promise<void> {
  const { id } = req.params as unknown as { id: string };
  await extractDisplayToken(req, id);
  res.json({ data: await displayView(id) });
}

/** Realtime waiting-room screen — GET /api/v1/clinics/:id/display/stream */
export async function displayStream(req: Request, res: Response): Promise<void> {
  const { id } = req.params as unknown as { id: string };
  await extractDisplayToken(req, id);
  openDisplayStream(req, res, id);
}

/** POST /api/v1/clinics/:id/display/token (RECEPTIONIST | ADMIN) */
export async function displayToken(req: Request, res: Response): Promise<void> {
  const { id } = req.params as unknown as { id: string };
  res.json({ data: await signDisplayToken(id) });
}
