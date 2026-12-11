import crypto from 'node:crypto';

import argon2 from 'argon2';
import { connectDb, disconnectDb } from '../config/db.js';
import { env } from '../config/env.js';
import { logger } from '../shared/logger.js';
import { User } from '../modules/auth/user.model.js';
import { temporaryPasswordExpiry } from '../modules/auth/temporary-password.js';

// R20/R39 — the SUPER_ADMIN exists only through this script (or the seed).
// No API route can ever produce this role: the platform owner is bootstrapped
// from the server itself.
// Usage:  npm run create-super-admin -- super@example.com "Platform Owner"
async function main(): Promise<void> {
  const [emailArg, nameArg] = process.argv.slice(2);
  if (!emailArg || !nameArg) {
    // eslint-disable-next-line no-console
    console.error('Usage: npm run create-super-admin -- <email> "<full name>"');
    process.exit(1);
  }
  const email = emailArg.trim().toLowerCase();

  await connectDb(env.MONGODB_URI);

  const exists = await User.exists({ email });
  if (exists) {
    // eslint-disable-next-line no-console
    console.error(`[create-super-admin] an account already exists for ${email}`);
    await disconnectDb();
    process.exit(1);
  }

  // R19 — temporary password, random, hashed, changed at first login.
  const temporaryPassword = crypto.randomBytes(12).toString('base64url');
  await User.create({
    name: nameArg,
    email,
    passwordHash: await argon2.hash(temporaryPassword, { type: argon2.argon2id }),
    role: 'SUPER_ADMIN',
    clinicId: null,
    mustChangePassword: true,
    temporaryPasswordExpiresAt: temporaryPasswordExpiry(),
    createdBy: 'script:create-super-admin',
  });

  // eslint-disable-next-line no-console
  console.log(
    [
      '',
      '[create-super-admin] account created.',
      `  email:    ${email}`,
      `  password: ${temporaryPassword}`,
      '  (shown ONCE — the SUPER_ADMIN must change it at first login)',
      '',
    ].join('\n'),
  );
  logger.info('[create-super-admin] done');
}

main()
  .then(async () => {
    await disconnectDb();
    process.exit(0);
  })
  .catch(async (error) => {
    logger.fatal({ err: error }, '[create-super-admin] failed');
    await disconnectDb().catch(() => undefined);
    process.exit(1);
  });
