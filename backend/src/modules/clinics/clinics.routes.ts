import { Router } from 'express';

import { validate } from '../../shared/validate.js';
import * as controller from './clinics.controller.js';
import { clinicIdParamSchema, listClinicsSchema, clinicCodeParamSchema } from './clinics.schema.js';
import { slotsQuerySchema } from '../appointments/appointments.schema.js';
import { authorize } from '../../shared/authorize.js';
import { listSlots } from '../doctors/slots.service.js';
import * as staffInvitationController from '../staff-invitations/staff-invitation.controller.js';
import { acceptStaffInvitationSchema } from '../staff-invitations/staff-invitation.schema.js';

// Mounted under /api/v1/clinics, already behind authenticate (cahier section 7:
// all clinic routes require a logged-in user).
const router = Router();

router.post(
  '/staff-invitations/accept',
  authorize('PATIENT'),
  validate(acceptStaffInvitationSchema),
  staffInvitationController.accept,
);

// R33 — join by code. Registered BEFORE "/:id" so the code is never parsed
// as an ObjectId.
router.get('/by-code/:code', validate(clinicCodeParamSchema), controller.byCode);

router.get('/', validate(listClinicsSchema), controller.list);
router.get('/:id', validate(clinicIdParamSchema), controller.getOne);
router.get('/:id/doctors', validate(clinicIdParamSchema), controller.doctors);

// US03 — server-computed free slots (cahier section 7: role PATIENT).
router.get(
  '/:id/doctors/:did/slots',
  authorize('PATIENT'),
  validate(slotsQuerySchema),
  async (req, res) => {
    const { id, did } = res.locals.validated!.params as unknown as { id: string; did: string };
    const { date } = res.locals.validated!.query as unknown as { date: string };
    res.json({ data: await listSlots(id, did, date) });
  },
);

export default router;
