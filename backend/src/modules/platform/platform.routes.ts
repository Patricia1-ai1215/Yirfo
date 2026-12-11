import { Router } from 'express';

import { authenticate } from '../../shared/authenticate.js';
import { authorize } from '../../shared/authorize.js';
import { validate } from '../../shared/validate.js';
import * as controller from './platform.controller.js';
import {
  createPlatformClinicSchema,
  listPlatformClinicsSchema,
  platformAuditSchema,
  platformClinicParamsSchema,
  suspendClinicSchema,
} from './platform.schema.js';

// Mounted under /api/v1/platform — SUPER_ADMIN only (section 27.4, R38).
// No clinic scoping: SUPER_ADMIN has clinicId = null and never touches
// patient data (the services here return metadata and counters only).
const router = Router();
router.use(authenticate, authorize('SUPER_ADMIN'));

router.get('/stats', controller.stats);
router.get('/clinics', validate(listPlatformClinicsSchema), controller.listClinics);
router.post('/clinics', validate(createPlatformClinicSchema), controller.createClinic);
router.get('/clinics/:id', validate(platformClinicParamsSchema), controller.getClinic);
router.post('/clinics/:id/approve', validate(platformClinicParamsSchema), controller.approve);
router.post('/clinics/:id/suspend', validate(suspendClinicSchema), controller.suspend);
router.post('/clinics/:id/reactivate', validate(platformClinicParamsSchema), controller.reactivate);
router.get('/audit-logs', validate(platformAuditSchema), controller.auditLogs);

export default router;
