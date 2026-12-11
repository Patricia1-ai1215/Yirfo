import type { NextFunction, Request, Response } from 'express';

import { AppError, ErrorCode } from '../../shared/errors.js';
import { now } from '../../shared/clock.js';
import { ImageUploadLimit } from './image-upload-limit.model.js';

const WINDOW_MS = 60 * 60 * 1000;
const MAX_UPLOADS_PER_WINDOW = 10;

/**
 * Mongo-backed fixed-window limiter: counts are shared by every API replica,
 * and the unique key serializes simultaneous requests from the same admin.
 */
export async function limitClinicImageUploads(
  req: Request,
  res: Response,
  next: NextFunction,
): Promise<void> {
  if (!req.user) return next(AppError.unauthorized());

  const currentTime = now();
  const windowStartedAt = new Date(Math.floor(currentTime.getTime() / WINDOW_MS) * WINDOW_MS);
  const expiresAt = new Date(windowStartedAt.getTime() + 2 * WINDOW_MS);
  const filter = { userId: req.user.id, windowStartedAt };

  try {
    let record;
    try {
      record = await ImageUploadLimit.findOneAndUpdate(
        filter,
        { $inc: { count: 1 }, $setOnInsert: { expiresAt } },
        { upsert: true, returnDocument: 'after', setDefaultsOnInsert: false },
      );
    } catch (error) {
      // Two first requests can both attempt the same upsert. The unique index
      // elects one; retry the increment on its document after the duplicate.
      if ((error as { code?: number }).code !== 11000) throw error;
      record = await ImageUploadLimit.findOneAndUpdate(
        filter,
        { $inc: { count: 1 } },
        { returnDocument: 'after' },
      );
    }

    if (!record) throw new Error('Image upload rate-limit counter was not created');
    if (record.count > MAX_UPLOADS_PER_WINDOW) {
      res.status(429).json({
        error: {
          code: ErrorCode.RATE_LIMITED,
          message: 'Maximum 10 clinic image uploads per administrator per hour',
          requestId: req.id,
        },
      });
      return;
    }
    next();
  } catch (error) {
    next(error);
  }
}
