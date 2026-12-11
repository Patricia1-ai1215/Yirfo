import { z } from 'zod';

export const acceptStaffInvitationSchema = z.object({
  body: z.object({
    token: z.string().trim().min(32).max(128),
  }),
});
