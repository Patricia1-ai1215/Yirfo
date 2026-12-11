import { Router } from 'express';

import { validate } from '../../shared/validate.js';
import * as controller from './onboarding.controller.js';
import { onboardClinicSchema } from './onboarding.schema.js';

// Mounted under /api/v1/onboarding — PUBLIC (section 7), rate-limited at
// 5 registrations per hour per IP by the dedicated limiter in app.ts (R32).
// No authenticate middleware: a clinic owner has no account yet.
const router = Router();

router.post('/clinics', validate(onboardClinicSchema), controller.onboard);

export default router;
