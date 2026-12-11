import { Schema, model, type Types } from 'mongoose';

export const STAFF_INVITATION_ROLES = ['RECEPTIONIST', 'DOCTOR'] as const;
export type StaffInvitationRole = (typeof STAFF_INVITATION_ROLES)[number];

export interface IStaffInvitation {
  clinicId: Types.ObjectId;
  email: string;
  role: StaffInvitationRole;
  tokenHash: string;
  status: 'PENDING' | 'ACCEPTED' | 'REVOKED';
  doctor?: {
    speciality: string;
    slotMinutes: number;
    schedule: { weekday: number; start: string; end: string }[];
  } | null;
  createdBy: Types.ObjectId;
  acceptedBy?: Types.ObjectId | null;
  acceptedAt?: Date | null;
  expiresAt: Date;
  createdAt?: Date;
}

const staffInvitationSchema = new Schema<IStaffInvitation>(
  {
    clinicId: { type: Schema.Types.ObjectId, ref: 'Clinic', required: true },
    email: { type: String, required: true, lowercase: true, trim: true },
    role: { type: String, enum: [...STAFF_INVITATION_ROLES], required: true },
    tokenHash: { type: String, required: true, unique: true },
    status: {
      type: String,
      enum: ['PENDING', 'ACCEPTED', 'REVOKED'],
      required: true,
      default: 'PENDING',
    },
    doctor: {
      speciality: { type: String, trim: true, minlength: 2, maxlength: 80 },
      slotMinutes: { type: Number, min: 5, max: 120, default: 20 },
      schedule: {
        type: [
          new Schema(
            {
              weekday: { type: Number, required: true, min: 0, max: 6 },
              start: {
                type: String,
                required: true,
                match: /^([01]\d|2[0-3]):[0-5]\d$/,
              },
              end: {
                type: String,
                required: true,
                match: /^([01]\d|2[0-3]):[0-5]\d$/,
              },
            },
            { _id: false },
          ),
        ],
        default: [],
      },
    },
    createdBy: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    acceptedBy: { type: Schema.Types.ObjectId, ref: 'User', default: null },
    acceptedAt: { type: Date, default: null },
    expiresAt: { type: Date, required: true, index: { expires: 0 } },
  },
  { timestamps: true },
);

staffInvitationSchema.index(
  { email: 1 },
  {
    unique: true,
    partialFilterExpression: { status: 'PENDING' },
  },
);

export const StaffInvitation = model<IStaffInvitation>(
  'StaffInvitation',
  staffInvitationSchema,
);
