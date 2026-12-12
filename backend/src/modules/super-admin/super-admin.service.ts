import type { Types } from 'mongoose';

import { AppError } from '../../shared/errors.js';
import { escapeRegExp, pageMeta } from '../../shared/pagination.js';
import { writeAudit } from '../audit/audit-log.model.js';
import { Clinic, type IClinic } from '../clinics/clinic.model.js';

function toPlatformClinicDTO(clinic: IClinic & { _id: Types.ObjectId; createdAt?: Date }) {
  return {
    id: clinic._id.toString(),
    name: clinic.name,
    address: clinic.address,
    city: clinic.city,
    phone: clinic.phone ?? null,
    timezone: clinic.timezone,
    isActive: clinic.isActive,
    ownerId: clinic.ownerId?.toString() ?? null,
    createdAt: clinic.createdAt,
  };
}

export async function listClinics(filters: {
  q?: string;
  city?: string;
  isActive?: 'true' | 'false';
  page: number;
  limit: number;
}) {
  const filter: Record<string, unknown> = {};
  if (filters.city) filter.city = new RegExp(`^${escapeRegExp(filters.city)}$`, 'i');
  if (filters.q) filter.$text = { $search: filters.q };
  if (filters.isActive !== undefined) filter.isActive = filters.isActive === 'true';

  const [items, total] = await Promise.all([
    Clinic.find(filter)
      .sort({ createdAt: -1 })
      .skip((filters.page - 1) * filters.limit)
      .limit(filters.limit)
      .lean(),
    Clinic.countDocuments(filter),
  ]);

  return {
    data: items.map((c) => toPlatformClinicDTO(c as IClinic & { _id: Types.ObjectId; createdAt?: Date })),
    meta: pageMeta(total, filters.page, filters.limit),
  };
}

export async function createClinic(
  actorId: string,
  input: {
    name: string;
    address: string;
    city: string;
    phone?: string;
    timezone: string;
    openingHours: { weekday: number; open: string; close: string }[];
    avgConsultationMinutesDefault: number;
  },
) {
  const clinic = await Clinic.create({
    ...input,
    phone: input.phone ?? null,
    isActive: true,
  });

  writeAudit({
    clinicId: clinic._id.toString(),
    userId: actorId,
    action: 'CLINIC_CREATED',
    meta: { name: clinic.name, city: clinic.city },
  });

  return toPlatformClinicDTO(clinic);
}

export async function setClinicStatus(actorId: string, clinicId: string, isActive: boolean) {
  const clinic = await Clinic.findByIdAndUpdate(
    clinicId,
    { $set: { isActive } },
    { returnDocument: 'after' },
  ).lean();
  if (!clinic) throw AppError.notFound('Clinic not found');

  writeAudit({
    clinicId,
    userId: actorId,
    action: 'CLINIC_STATUS_UPDATED',
    meta: { isActive },
  });

  return toPlatformClinicDTO(clinic as IClinic & { _id: Types.ObjectId; createdAt?: Date });
}
