import { Router } from 'express';

import { authenticate } from '../../shared/authenticate.js';
import { authorize } from '../../shared/authorize.js';
import { validate } from '../../shared/validate.js';
import * as controller from './admin.controller.js';
import {
  adminAuditSchema,
  confirmUploadSchema,
  createDoctorSchema,
  createStaffSchema,
  createStaffInvitationSchema,
  imageKindParamSchema,
  listUsersSchema,
  transferOwnershipSchema,
  updateClinicSchema,
  updateScheduleSchema,
  updateUserSchema,
  uploadUrlSchema,
  userIdParamSchema,
} from './admin.schema.js';
import * as staffInvitationController from '../staff-invitations/staff-invitation.controller.js';
import { limitClinicImageUploads } from './image-upload-rate-limit.js';

// Mounted under /api/v1/admin — ADMIN only (R16). Every route below is bound
// to the clinic carried by the token (R31): "/me" is the canonical form, the
// clinic's own id is accepted, anything else answers 404.
const router = Router();
router.use(authenticate, authorize('ADMIN'));

router.get('/stats', controller.stats);
router.get('/users', validate(listUsersSchema), controller.listUsers);
router.post('/users', validate(createStaffSchema), controller.createUser);
router.post(
  '/staff-invitations',
  validate(createStaffInvitationSchema),
  staffInvitationController.create,
);
router.patch('/users/:id', validate(updateUserSchema), controller.updateUser);
router.post('/users/:id/reset-password', validate(userIdParamSchema), controller.resetPassword);

router.get('/clinics/:id', controller.getClinic);
router.patch('/clinics/:id', validate(updateClinicSchema), controller.updateClinic);
router.post('/clinics/:id/transfer-ownership', validate(transferOwnershipSchema), controller.transferOwnership);
router.post('/clinics/:id/doctors', validate(createDoctorSchema), controller.createDoctor);
router.post(
  '/clinics/:id/images/upload-url',
  validate(uploadUrlSchema),
  limitClinicImageUploads,
  controller.uploadUrl,
);
router.post('/clinics/:id/images/confirm', validate(confirmUploadSchema), controller.confirmUpload);
router.delete('/clinics/:id/images/:kind', validate(imageKindParamSchema), controller.deleteImage);

router.put('/doctors/:id/schedule', validate(updateScheduleSchema), controller.updateSchedule);

router.get('/audit-logs', validate(adminAuditSchema), controller.auditLogs);

export default router;
