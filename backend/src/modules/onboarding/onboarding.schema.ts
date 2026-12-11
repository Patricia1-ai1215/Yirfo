import { z } from 'zod';

const validTimezone = z
  .string()
  .trim()
  .max(64)
  .refine((tz) => {
    try {
      new Intl.DateTimeFormat('en-CA', { timeZone: tz });
      return true;
    } catch {
      return false;
    }
  }, 'Unknown IANA timezone');

/**
 * Section 27.2 — three data groups in one request: the clinic, its owner
 * account, and the confirmation. Unknown fields are stripped (API3): a role
 * injected here is silently dropped and PATIENT/ADMIN are never produced by
 * this route.
 */
export const onboardClinicSchema = z
  .object({
    body: z.object({
      clinic: z.object({
        name: z.string().trim().min(2).max(120),
        city: z.string().trim().min(2).max(80),
        address: z.string().trim().min(2).max(200),
        phone: z.string().trim().min(8).max(20).optional(),
        timezone: validTimezone.default('Africa/Ouagadougou'),
      }),
      admin: z.object({
        name: z.string().trim().min(2).max(60),
        email: z.string().trim().toLowerCase().pipe(z.email('Enter a valid email address')),
        password: z.string().min(8, 'Password must be at least 8 characters').max(72),
        confirmPassword: z.string().min(8).max(72),
      }),
    }),
  })
  .refine((b) => b.body.admin.password === b.body.admin.confirmPassword, {
    message: 'Passwords do not match',
    path: ['body', 'admin', 'confirmPassword'],
  });

export type OnboardClinicBody = z.infer<typeof onboardClinicSchema>['body'];
