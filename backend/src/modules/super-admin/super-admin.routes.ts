import { Router } from 'express';

import { authenticate } from '../../shared/authenticate.js';
import { authorize } from '../../shared/authorize.js';
import { validate } from '../../shared/validate.js';
import * as controller from './super-admin.controller.js';
import {
  createSuperAdminClinicSchema,
  listSuperAdminClinicsSchema,
  updateClinicStatusSchema,
} from './super-admin.schema.js';

// Mounted under /api/v1/super-admin — SUPER_ADMIN only (clinics lifecycle, zero patient data).
const router = Router();
router.use(authenticate, authorize('SUPER_ADMIN'));

router.get('/clinics', validate(listSuperAdminClinicsSchema), controller.listClinics);
router.post('/clinics', validate(createSuperAdminClinicSchema), controller.createClinic);
router.patch('/clinics/:id/status', validate(updateClinicStatusSchema), controller.updateClinicStatus);

export default router;
