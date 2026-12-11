import { z } from 'zod';

import { listQuerySchema } from '../../shared/pagination.js';

export const listClinicsSchema = z.object({
  query: listQuerySchema.extend({
    q: z.string().trim().min(1).max(80).optional(),
    city: z.string().trim().min(1).max(80).optional(),
  }),
});

export const clinicIdParamSchema = z.object({
  params: z.object({
    id: z.string().regex(/^[0-9a-fA-F]{24}$/, 'Invalid clinic id'),
  }),
});

/**
 * R33 — the patient types or scans the short clinic code (6 chars, no 0/O/1/I).
 * Lenient at the edge (spaces/dashes tolerated, any case) and normalised in
 * the service; bounded length keeps the lookup indexed and cheap.
 */
export const clinicCodeParamSchema = z.object({
  params: z.object({
    code: z
      .string()
      .trim()
      .min(4)
      .max(12)
      .regex(/^[A-Za-z0-9][A-Za-z0-9\s-]*$/, 'Invalid clinic code'),
  }),
});
