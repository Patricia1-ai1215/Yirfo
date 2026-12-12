import { z } from 'zod';

import { listQuerySchema } from '../../shared/pagination.js';
import { openingHoursSchema } from '../admin/admin.schema.js';

const id24 = z.string().regex(/^[0-9a-fA-F]{24}$/, 'Invalid id');

export const listSuperAdminClinicsSchema = z.object({
  query: listQuerySchema.extend({
    q: z.string().trim().min(1).max(80).optional(),
    city: z.string().trim().min(1).max(80).optional(),
    isActive: z.enum(['true', 'false']).optional(),
  }),
});

export const createSuperAdminClinicSchema = z.object({
  body: z.object({
    name: z.string().trim().min(2).max(120),
    address: z.string().trim().min(2).max(200),
    city: z.string().trim().min(2).max(80),
    phone: z.string().trim().min(6).max(30).optional(),
    timezone: z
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
      }, 'Unknown IANA timezone')
      .default('Africa/Ouagadougou'),
    openingHours: openingHoursSchema.default([]),
    avgConsultationMinutesDefault: z.coerce.number().int().min(1).max(240).default(10),
  }),
});

export const updateClinicStatusSchema = z.object({
  params: z.object({ id: id24 }),
  body: z.object({
    isActive: z.boolean(),
  }),
});
