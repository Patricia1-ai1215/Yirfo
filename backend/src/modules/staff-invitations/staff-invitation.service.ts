import crypto from 'node:crypto';
import mongoose, { type Types } from 'mongoose';

import { AppError, ErrorCode } from '../../shared/errors.js';
import { writeAudit } from '../audit/audit-log.model.js';
import { hashToken } from '../auth/token.service.js';
import { User } from '../auth/user.model.js';
import { Clinic } from '../clinics/clinic.model.js';
import { Doctor } from '../doctors/doctor.model.js';
import {
  StaffInvitation,
  type IStaffInvitation,
  type StaffInvitationRole,
} from './staff-invitation.model.js';

const INVITATION_TTL_MS = 7 * 24 * 60 * 60 * 1000;

export interface CreateStaffInvitationInput {
  email: string;
  role: StaffInvitationRole;
  doctor?: {
    speciality: string;
    slotMinutes: number;
    schedule: { weekday: number; start: string; end: string }[];
  };
}

export interface StaffInvitationActor {
  id: string;
  clinicId: string;
}

function toUserDTO(user: {
  _id: Types.ObjectId;
  name: string;
  email: string;
  role: string;
  clinicId?: Types.ObjectId | null;
  doctorId?: Types.ObjectId | null;
  phone?: string | null;
  isOwner?: boolean;
  mustChangePassword: boolean;
  createdAt?: Date;
}) {
  return {
    id: user._id.toString(),
    name: user.name,
    email: user.email,
    role: user.role,
    clinicId: user.clinicId?.toString() ?? null,
    doctorId: user.doctorId?.toString() ?? null,
    phone: user.phone ?? null,
    isOwner: user.isOwner === true,
    mustChangePassword: user.mustChangePassword,
    createdAt: user.createdAt?.toISOString(),
  };
}

export async function createStaffInvitation(
  actor: StaffInvitationActor,
  input: CreateStaffInvitationInput,
) {
  const email = input.email.trim().toLowerCase();
  const clinic = await Clinic.findOne({ _id: actor.clinicId, status: 'ACTIVE' })
    .select('_id')
    .lean();
  if (!clinic) {
    throw new AppError(
      403,
      ErrorCode.CLINIC_NOT_ACTIVE,
      'Your clinic is not active',
    );
  }

  const existingUser = await User.findOne({ email })
    .select('role clinicId isActive')
    .lean();
  if (existingUser && !existingUser.isActive) {
    throw AppError.conflict('This account is inactive and cannot accept invitations');
  }
  if (
    existingUser &&
    (existingUser.role !== 'PATIENT' || existingUser.clinicId != null)
  ) {
    throw AppError.conflict('This email is already linked to a staff account');
  }
  if (input.role === 'DOCTOR' && !input.doctor) {
    throw AppError.validation('A DOCTOR invitation requires a doctor profile');
  }

  const token = crypto.randomBytes(32).toString('base64url');
  const expiresAt = new Date(Date.now() + INVITATION_TTL_MS);

  const session = await mongoose.startSession();
  try {
    await session.withTransaction(async () => {
      await StaffInvitation.updateMany(
        { email, status: 'PENDING' },
        { $set: { status: 'REVOKED' } },
        { session },
      );

      await StaffInvitation.create(
        [
          {
            clinicId: actor.clinicId,
            email,
            role: input.role,
            doctor: input.role === 'DOCTOR' ? input.doctor : null,
            tokenHash: hashToken(token),
            status: 'PENDING',
            createdBy: actor.id,
            expiresAt,
          },
        ],
        { session },
      );
    });
  } catch (error) {
    if (
      typeof error === 'object' &&
      error !== null &&
      'code' in error &&
      error.code === 11000
    ) {
      throw AppError.conflict('An invitation for this email was just created');
    }
    throw error;
  } finally {
    await session.endSession();
  }

  writeAudit({
    clinicId: actor.clinicId,
    userId: actor.id,
    action: 'STAFF_INVITATION_CREATED',
    meta: { role: input.role, expiresAt: expiresAt.toISOString() },
  });

  return { email, role: input.role, token, expiresAt };
}

export async function acceptStaffInvitation(userId: string, rawToken: string) {
  const tokenHash = hashToken(rawToken.trim());
  const session = await mongoose.startSession();
  let result: ReturnType<typeof toUserDTO> | undefined;
  let clinicId = '';
  let role: StaffInvitationRole | undefined;

  try {
    await session.withTransaction(async () => {
      const invitation = (await StaffInvitation.findOne({
        tokenHash,
        status: 'PENDING',
        expiresAt: { $gt: new Date() },
      })
        .session(session)
        .lean()) as (IStaffInvitation & { _id: Types.ObjectId }) | null;

      if (!invitation) {
        throw AppError.notFound('Invitation is invalid, expired, or already used');
      }

      const user = await User.findById(userId).session(session);
      if (!user || !user.isActive) throw AppError.unauthorized();
      if (user.email.toLowerCase() !== invitation.email) {
        throw AppError.forbidden('This invitation belongs to another email address');
      }
      if (user.role !== 'PATIENT' || user.clinicId) {
        throw AppError.conflict('Only an unassigned patient account can accept this invitation');
      }

      const clinic = await Clinic.findOne({
        _id: invitation.clinicId,
        status: 'ACTIVE',
      })
        .select('_id')
        .session(session)
        .lean();
      if (!clinic) {
        throw new AppError(
          403,
          ErrorCode.CLINIC_NOT_ACTIVE,
          'The clinic is not active',
        );
      }

      const claimed = await StaffInvitation.findOneAndUpdate(
        {
          _id: invitation._id,
          status: 'PENDING',
          expiresAt: { $gt: new Date() },
        },
        {
          $set: {
            status: 'ACCEPTED',
            acceptedBy: user._id,
            acceptedAt: new Date(),
          },
        },
        { returnDocument: 'before', session },
      );
      if (!claimed) {
        throw AppError.conflict('This invitation has already been used');
      }

      user.role = invitation.role;
      user.clinicId = invitation.clinicId;
      user.isOwner = false;
      user.mustChangePassword = false;
      user.doctorId = null;

      if (invitation.role === 'DOCTOR') {
        const profile = await Doctor.create(
          [
            {
              clinicId: invitation.clinicId,
              userId: user._id,
              fullName: user.name,
              speciality: invitation.doctor?.speciality ?? '',
              slotMinutes: invitation.doctor?.slotMinutes ?? 20,
              schedule: invitation.doctor?.schedule ?? [],
            },
          ],
          { session },
        );
        user.doctorId = profile[0]!._id;
      }

      await user.save({ session });
      result = toUserDTO(user);
      clinicId = invitation.clinicId.toString();
      role = invitation.role;
    });
  } finally {
    await session.endSession();
  }

  if (!result || !role) {
    throw AppError.conflict('The invitation could not be accepted');
  }

  writeAudit({
    clinicId,
    userId,
    targetUserId: userId,
    action: 'STAFF_INVITATION_ACCEPTED',
    meta: { role },
  });

  return result;
}
