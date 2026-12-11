import { now } from '../../shared/clock.js';

export const TEMPORARY_PASSWORD_TTL_MS = 72 * 60 * 60 * 1000;

type TemporaryPasswordUser = {
  mustChangePassword: boolean;
  temporaryPasswordExpiresAt?: Date | null;
  createdAt?: Date;
};

export function temporaryPasswordExpiry(): Date {
  return new Date(now().getTime() + TEMPORARY_PASSWORD_TTL_MS);
}

export function isTemporaryPasswordExpired(
  user: TemporaryPasswordUser,
  at: Date = now(),
): boolean {
  if (!user.mustChangePassword) return false;

  // Existing accounts created before this field was introduced get the
  // original 72-hour window from account creation, rather than an extension.
  const expiresAt =
    user.temporaryPasswordExpiresAt ??
    (user.createdAt
      ? new Date(user.createdAt.getTime() + TEMPORARY_PASSWORD_TTL_MS)
      : new Date(0));

  return expiresAt.getTime() <= at.getTime();
}
