import { Router } from 'express';

import * as controller from './display.controller.js';

/**
 * Waiting-room display (R15, section 21.4). Mounted BEFORE the user-
 * authenticated clinics router: authenticated solely with its own bearer
 * display token (minted via POST /:id/display/token).
 */
const router = Router();

router.get('/:id/display', controller.display);
router.get('/:id/display/stream', controller.displayStream);

export default router;
