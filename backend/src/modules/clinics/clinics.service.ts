import type { QueryFilter, Types } from 'mongoose';

import { AppError } from '../../shared/errors.js';
import { escapeRegExp, pageMeta, type PageMeta } from '../../shared/pagination.js';
import { Clinic, type IClinic } from './clinic.model.js';
import { Doctor, type IDoctor } from '../doctors/doctor.model.js';
import { User } from '../auth/user.model.js';

/**
 * Patient-facing clinic data (section 7). Only ACTIVE clinics exist for
 * patients: a PENDING or SUSPENDED clinic is invisible from every read below
 * (R35 — it "disappears from the list"; R33 — by-code answers the same 404).
 */
function toClinicDTO(clinic: IClinic & { _id: Types.ObjectId }) {
  return {
    id: clinic._id.toString(),
    name: clinic.name,
    address: clinic.address,
    city: clinic.city,
    phone: clinic.phone ?? null,
    openingHours: clinic.openingHours,
    logoUrl: clinic.logoUrl ?? null,
    coverUrl: clinic.coverUrl ?? null,
    queuePaused: clinic.queuePaused,
    pausedReason: clinic.queuePaused ? clinic.pausedReason ?? null : null,
  };
}

function toDoctorDTO(doctor: IDoctor & { _id: Types.ObjectId }) {
  return {
    id: doctor._id.toString(),
    clinicId: doctor.clinicId.toString(),
    fullName: doctor.fullName,
    speciality: doctor.speciality,
    slotMinutes: doctor.slotMinutes,
    schedule: doctor.schedule,
  };
}

export interface ListClinicsFilters {
  q?: string;
  city?: string;
  page: number;
  limit: number;
}

type ClinicFilter = QueryFilter<IClinic>;

export async function listClinics(
  filters: ListClinicsFilters,
): Promise<{ data: ReturnType<typeof toClinicDTO>[]; meta: PageMeta }> {
  // Section 27.2 — only ACTIVE, publicly listed clinics are browsable.
  // Unlisted clinics keep their patients: they are reachable by code/QR only.
  const filter: ClinicFilter = { status: 'ACTIVE', isListed: true };
  if (filters.city) filter.city = new RegExp(`^${escapeRegExp(filters.city)}$`, 'i');
  if (filters.q) filter.$text = { $search: filters.q };

  const [items, total] = await Promise.all([
    Clinic.find(filter)
      .skip((filters.page - 1) * filters.limit)
      .limit(filters.limit)
      .sort({ name: 1 })
      .lean(),
    Clinic.countDocuments(filter),
  ]);

  return { data: items.map(toClinicDTO), meta: pageMeta(total, filters.page, filters.limit) };
}

/** Loads an ACTIVE clinic for patients; anything else is a plain 404. */
export async function getActiveClinicOr404(clinicId: string) {
  const clinic = (await Clinic.findOne({ _id: clinicId, status: 'ACTIVE' }).lean()) as
    | (IClinic & { _id: Types.ObjectId })
    | null;
  if (!clinic) throw AppError.notFound('Clinic not found');
  return clinic;
}

export async function getClinic(clinicId: string) {
  const clinic = await getActiveClinicOr404(clinicId);
  return toClinicDTO(clinic);
}

/**
 * R33 — join by code (US54). The code is normalised (uppercase, spaces and
 * dashes removed). An unknown code and the code of a clinic that is not
 * ACTIVE give EXACTLY the same 404 — no existence leak. Unlisted clinics ARE
 * reachable here: code/QR is their intended door.
 */
export async function getClinicByCode(rawCode: string) {
  const code = rawCode.replace(/[\s-]/g, '').toUpperCase();
  const clinic = (await Clinic.findOne({ code, status: 'ACTIVE' }).lean()) as
    | (IClinic & { _id: Types.ObjectId })
    | null;
  if (!clinic) throw AppError.notFound('Clinic not found');
  return toClinicDTO(clinic);
}

export async function listDoctors(clinicId: string) {
  const clinic = await getActiveClinicOr404(clinicId);

  const doctors = await Doctor.find({ clinicId: clinic._id }).sort({ fullName: 1 }).lean();
  const doctorIds = doctors.map((d) => d._id);
  const linkedUserIds = doctors
    .map((d) => d.userId)
    .filter((id): id is Types.ObjectId => Boolean(id));
  const deactivatedUsers = await User.find({
    isActive: false,
    $or: [
      ...(linkedUserIds.length ? [{ _id: { $in: linkedUserIds } }] : []),
      { doctorId: { $in: doctorIds } },
    ],
  })
    .select({ _id: 1, doctorId: 1 })
    .lean();
  const deactivatedUserIds = new Set(
    deactivatedUsers.map((u) => u._id.toString()),
  );
  const deactivatedDoctorIds = new Set(
    deactivatedUsers
      .map((u) => u.doctorId?.toString())
      .filter((id): id is string => Boolean(id)),
  );
  const activeDoctors = doctors.filter(
    (d) =>
      (!d.userId || !deactivatedUserIds.has(d.userId.toString())) &&
      !deactivatedDoctorIds.has(d._id.toString()),
  );
  return { data: activeDoctors.map((d) => toDoctorDTO(d as IDoctor & { _id: Types.ObjectId })) };
}
