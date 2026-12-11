import type { Request, Response } from 'express';

import { AppError } from '../../shared/errors.js';
import {
  acceptStaffInvitation,
  createStaffInvitation,
  type CreateStaffInvitationInput,
} from './staff-invitation.service.js';

export async function create(req: Request, res: Response): Promise<void> {
  if (!req.user?.clinicId) {
    throw AppError.forbidden('No clinic bound to this account');
  }

  const body = res.locals.validated!.body as unknown as CreateStaffInvitationInput;
  const invitation = await createStaffInvitation(
    { id: req.user.id, clinicId: req.user.clinicId },
    body,
  );
  res.status(201).json({ data: invitation });
}

export async function accept(req: Request, res: Response): Promise<void> {
  if (!req.user) throw AppError.unauthorized();
  const { token } = res.locals.validated!.body as unknown as { token: string };
  const user = await acceptStaffInvitation(req.user.id, token);
  res.json({ data: { user } });
}
