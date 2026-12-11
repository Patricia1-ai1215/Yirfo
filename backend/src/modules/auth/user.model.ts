import { Schema, model, type Types } from 'mongoose';

export const ROLES = ['PATIENT', 'RECEPTIONIST', 'DOCTOR', 'ADMIN', 'SUPER_ADMIN'] as const;
export type Role = (typeof ROLES)[number];

/** Staff roles are bound to one clinic (R5/R31) and gated by its status (R35). */
export const STAFF_ROLES: Role[] = ['RECEPTIONIST', 'DOCTOR', 'ADMIN'];

export interface IUser {
  name: string;
  email: string;
  passwordHash: string;
  role: Role;
  /** Staff only: which clinic they belong to (cahier section 6). */
  clinicId?: Types.ObjectId | null;
  /** DOCTOR only: link to the doctor profile (schedule, speciality). */
  doctorId?: Types.ObjectId | null;
  /** v1.6 R36 — the one owner administrator of a clinic. */
  isOwner: boolean;
  phone?: string | null;
  /** R17: set to false and every authenticated request stops working. */
  isActive: boolean;
  /** R19: staff accounts start with a temporary password. */
  mustChangePassword: boolean;
  temporaryPasswordExpiresAt?: Date | null;
  /** Internal write lock serializing API6 appointment reservations per patient. */
  appointmentBookingVersion: number;
  /** Security counters — not returned by any endpoint (API3). */
  failedLogins: number;
  lockedUntil?: Date | null;
  createdBy?: string;
  /** Managed by `{ timestamps: true }`; declared so DTOs can read them. */
  createdAt?: Date;
  updatedAt?: Date;
}

const userSchema = new Schema<IUser>(
  {
    name: { type: String, required: true, trim: true, minlength: 2, maxlength: 60 },
    email: {
      type: String,
      required: true,
      unique: true, // unique index (cahier section 6)
      lowercase: true,
      trim: true,
    },
    passwordHash: { type: String, required: true },
    role: { type: String, enum: [...ROLES], required: true },
    clinicId: { type: Schema.Types.ObjectId, ref: 'Clinic', default: null },
    doctorId: { type: Schema.Types.ObjectId, ref: 'Doctor', default: null },
    isOwner: { type: Boolean, default: false },
    phone: { type: String, trim: true, maxlength: 20, default: null },
    isActive: { type: Boolean, default: true },
    mustChangePassword: { type: Boolean, default: false },
    temporaryPasswordExpiresAt: { type: Date, default: null, select: false },
    appointmentBookingVersion: { type: Number, default: 0, select: false },
    failedLogins: { type: Number, default: 0, select: false },
    lockedUntil: { type: Date, default: null, select: false },
    createdBy: { type: String, default: 'public-register' },
  },
  { timestamps: true },
);

// R36 — at most ONE owner per clinic: partial unique index on clinicId where
// isOwner is true. MongoDB partial filters accept $eq/$exists but not $ne, and
// clinicId is only an ObjectId for staff, so $type is the portable guard.
userSchema.index(
  { clinicId: 1 },
  { unique: true, partialFilterExpression: { isOwner: true, clinicId: { $type: 'objectId' } } },
);

export const User = model<IUser>('User', userSchema);
