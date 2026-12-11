import crypto from 'node:crypto';
import mongoose from 'mongoose';

import { AppError, ErrorCode } from '../../shared/errors.js';
import { now } from '../../shared/clock.js';
import { logger } from '../../shared/logger.js';
import { Clinic } from '../clinics/clinic.model.js';
import { Upload } from './upload.model.js';

/**
 * Section 26 — clinic logo & cover images. Images NEVER pass through the API:
 * the app uploads directly to an S3-compatible bucket with a short-lived
 * presigned PUT URL (R27: server decides the key, 5-minute validity, types
 * JPEG/PNG/WebP, size caps 2 MB logo / 5 MB cover).
 *
 * Without S3 credentials the feature answers 503 S3_NOT_CONFIGURED — every
 * other rule (roles, validation, confirm semantics) still applies and is tested.
 */

export const IMAGE_LIMITS: Record<'LOGO' | 'COVER', { maxBytes: number; pixels: string }> = {
  LOGO: { maxBytes: 2 * 1024 * 1024, pixels: '512px square' },
  COVER: { maxBytes: 5 * 1024 * 1024, pixels: '1280px wide, 16:9' },
};

export interface S3Config {
  endpoint: string;
  region: string;
  bucket: string;
  accessKeyId: string;
  secretAccessKey: string;
  publicBaseUrl: string;
}

export function s3Config(): S3Config | null {
  const { S3_ENDPOINT, S3_REGION, S3_BUCKET, S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY, S3_PUBLIC_BASE_URL } = process.env;
  if (!S3_ENDPOINT || !S3_BUCKET || !S3_ACCESS_KEY_ID || !S3_SECRET_ACCESS_KEY || !S3_PUBLIC_BASE_URL) return null;
  return {
    endpoint: S3_ENDPOINT.replace(/\/$/, ''),
    region: S3_REGION ?? 'auto',
    bucket: S3_BUCKET,
    accessKeyId: S3_ACCESS_KEY_ID,
    secretAccessKey: S3_SECRET_ACCESS_KEY,
    publicBaseUrl: S3_PUBLIC_BASE_URL.replace(/\/$/, ''),
  };
}

function requireS3(): S3Config {
  const config = s3Config();
  if (!config) {
    throw new AppError(503, ErrorCode.S3_NOT_CONFIGURED, 'Image storage is not configured on this deployment');
  }
  return config;
}

function hmac(key: string | Buffer | crypto.KeyObject, data: string): Buffer {
  return crypto.createHmac('sha256', key).update(data, 'utf8').digest();
}

/** AWS SigV4 query-string request — no SDK dependency. */
function presignRequest(
  config: S3Config,
  key: string,
  method: 'PUT' | 'HEAD' | 'GET' | 'DELETE',
  expiresSeconds: number,
): string {
  const nowDate = new Date();
  const amzDate = `${nowDate.toISOString().slice(0, 19).replace(/[:-]/g, '')}Z`;
  const dateStamp = amzDate.slice(0, 8);
  const credentialScope = `${dateStamp}/${config.region}/s3/aws4_request`;

  // Some S3-compatible services, including Supabase Storage, mount their S3
  // API below a path (for example `/storage/v1/s3`). SigV4 must sign that
  // prefix as part of the request URI as well as the bucket and object key.
  const endpointPath = new URL(config.endpoint).pathname.replace(/\/+$/, '');
  const objectPath = `/${config.bucket}/${key.split('/').map(encodeURIComponent).join('/')}`;
  const canonicalUri = `${endpointPath}${objectPath}`;
  const query = new URLSearchParams({
    'X-Amz-Algorithm': 'AWS4-HMAC-SHA256',
    'X-Amz-Credential': `${config.accessKeyId}/${credentialScope}`,
    'X-Amz-Date': amzDate,
    'X-Amz-Expires': String(expiresSeconds),
    'X-Amz-SignedHeaders': 'host',
  });
  query.sort();

  const canonicalRequest = [
    method,
    canonicalUri,
    query.toString(),
    `host:${new URL(config.endpoint).host}\n`,
    'host',
    'UNSIGNED-PAYLOAD',
  ].join('\n');

  const stringToSign = [
    'AWS4-HMAC-SHA256',
    amzDate,
    credentialScope,
    crypto.createHash('sha256').update(canonicalRequest).digest('hex'),
  ].join('\n');

  const signingKey = hmac(hmac(hmac(hmac(`AWS4${config.secretAccessKey}`, dateStamp), config.region), 's3'), 'aws4_request');
  const signature = crypto.createHmac('sha256', signingKey).update(stringToSign, 'utf8').digest('hex');

  return `${config.endpoint}${objectPath}?${query.toString()}&X-Amz-Signature=${signature}`;
}

async function s3Head(config: S3Config, key: string): Promise<{ size: number } | null> {
  const res = await fetch(presignRequest(config, key, 'HEAD', 60), {
    method: 'HEAD',
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok) return null;
  return { size: Number(res.headers.get('content-length') ?? 0) };
}

async function s3GetHeadBytes(config: S3Config, key: string): Promise<Uint8Array | null> {
  const res = await fetch(presignRequest(config, key, 'GET', 60), {
    headers: { Range: 'bytes=0-15' },
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok && res.status !== 206) return null;
  return new Uint8Array(await res.arrayBuffer());
}

async function s3Delete(config: S3Config, key: string): Promise<void> {
  const res = await fetch(presignRequest(config, key, 'DELETE', 60), {
    method: 'DELETE',
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok && res.status !== 404) {
    throw new Error(`S3 delete failed with HTTP ${res.status}`);
  }
}

function keyFromPublicUrl(config: S3Config, url: string | null | undefined): string | null {
  const prefix = `${config.publicBaseUrl}/`;
  return url?.startsWith(prefix) ? url.slice(prefix.length) : null;
}

/** R28 — detect the real type from the first bytes (a fake .jpg dies here). */
function detectImageType(header: Uint8Array): string | null {
  const starts = (sig: number[]) => sig.every((b, i) => header[i] === b);
  if (starts([0xff, 0xd8, 0xff])) return 'image/jpeg';
  if (starts([0x89, 0x50, 0x4e, 0x47])) return 'image/png';
  if (starts([0x52, 0x49, 0x46, 0x46]) && header[8] === 0x57 && header[9] === 0x45 && header[10] === 0x42 && header[11] === 0x50) return 'image/webp';
  return null;
}

export interface UploadUrlInput {
  kind: 'LOGO' | 'COVER';
  contentType: 'image/jpeg' | 'image/png' | 'image/webp';
  sizeBytes: number;
}

export async function createUploadUrl(actorId: string, clinicId: string, input: UploadUrlInput) {
  // Validate the request FIRST (422), then check storage availability (503).
  const limit = IMAGE_LIMITS[input.kind];
  if (input.sizeBytes > limit.maxBytes) {
    throw AppError.validation(`File too large for ${input.kind} (max ${Math.floor(limit.maxBytes / 1024 / 1024)} MB)`, [
      { field: 'sizeBytes', message: `Maximum ${limit.maxBytes} bytes` },
    ]);
  }
  const config = requireS3();

  // R27 — the server decides the key: random, unguessable, no patient data.
  const key = `clinics/${clinicId}/${input.kind.toLowerCase()}-${crypto.randomUUID()}`;
  await Upload.create({
    clinicId,
    kind: input.kind,
    key,
    status: 'PENDING',
    expiresAt: new Date(now().getTime() + 60 * 60 * 1000),
    createdBy: actorId,
  });

  return {
    uploadUrl: presignRequest(config, key, 'PUT', 300),
    key,
    expiresIn: 300,
    publicUrl: `${config.publicBaseUrl}/${key}`,
  };
}

export async function confirmUpload(actorId: string, clinicId: string, kind: 'LOGO' | 'COVER', key: string) {
  const config = requireS3();
  const upload = await Upload.findOne({
    clinicId,
    kind,
    key,
    status: 'PENDING',
    expiresAt: { $gt: now() },
  });
  if (!upload) throw AppError.notFound('Pending upload not found');

  const head = await s3Head(config, key);
  if (!head) {
    throw AppError.validation('The object was not found in storage — upload it first', [
      { field: 'key', message: 'Object missing' },
    ]);
  }
  const limit = IMAGE_LIMITS[kind];
  if (head.size > limit.maxBytes) {
    await s3Delete(config, key);
    throw AppError.validation('Stored file exceeds the size limit', [{ field: 'sizeBytes', message: 'Too large' }]);
  }
  const header = await s3GetHeadBytes(config, key);
  const detected = header ? detectImageType(header) : null;
  if (!detected) {
    await s3Delete(config, key);
    throw AppError.validation('The stored file is not a valid JPEG/PNG/WebP image', [
      { field: 'key', message: 'Invalid image bytes' },
    ]);
  }

  const imageField = kind === 'LOGO' ? 'logoUrl' : 'coverUrl';
  const newUrl = `${config.publicBaseUrl}/${key}`;
  const session = await mongoose.startSession();
  let previousKey: string | null = null;
  try {
    await session.withTransaction(async () => {
      const clinic = await Clinic.findById(clinicId).session(session);
      if (!clinic) throw AppError.notFound('Clinic not found');

      previousKey = keyFromPublicUrl(config, clinic[imageField]);
      clinic[imageField] = newUrl;
      await clinic.save({ session });

      upload.status = 'ACTIVE';
      upload.expiresAt = null;
      upload.cleanupKey = previousKey === key ? null : previousKey;
      await upload.save({ session });
    });
  } finally {
    await session.endSession();
  }

  // Retain the old key on the active upload until deletion succeeds. The
  // background sweeper retries failed object-store deletes across restarts.
  if (previousKey && previousKey !== key) {
    try {
      await s3Delete(config, previousKey);
      await Upload.updateOne({ _id: upload._id, cleanupKey: previousKey }, { $set: { cleanupKey: null } });
    } catch (error) {
      logger.warn({ err: error, clinicId, kind }, 'Could not delete replaced clinic image; cleanup will retry');
    }
  }
  return { kind, url: `${config.publicBaseUrl}/${key}` };
}

export async function deleteImage(clinicId: string, kind: 'LOGO' | 'COVER'): Promise<void> {
  const config = requireS3();
  const clinic = await Clinic.findById(clinicId).lean();
  if (!clinic) throw AppError.notFound('Clinic not found');
  const url = kind === 'LOGO' ? clinic.logoUrl : clinic.coverUrl;
  if (!url) throw AppError.notFound('No image for this kind');
  const key = keyFromPublicUrl(config, url);
  if (!key) throw AppError.notFound('Clinic image is not stored in the configured bucket');

  const pendingCleanup = await Upload.find({
    clinicId,
    kind,
    status: 'ACTIVE',
    cleanupKey: { $ne: null },
  })
    .select('cleanupKey')
    .lean();
  for (const upload of pendingCleanup) {
    if (upload.cleanupKey) await s3Delete(config, upload.cleanupKey);
  }
  await s3Delete(config, key);
  await Clinic.updateOne({ _id: clinicId }, { $set: { [kind === 'LOGO' ? 'logoUrl' : 'coverUrl']: null } });
  await Upload.deleteMany({ clinicId, kind, $or: [{ key }, { cleanupKey: key }] });
}

/** R29 — delete abandoned S3 objects after one hour; failed deletes remain for retry. */
export async function cleanupExpiredPendingUploads(at: Date = now()): Promise<number> {
  const config = s3Config();
  if (!config) return 0;

  const uploads = await Upload.find({
    $or: [
      { status: 'PENDING', expiresAt: { $lte: at } },
      { status: 'ACTIVE', cleanupKey: { $ne: null } },
    ],
  })
    .sort({ createdAt: 1 })
    .limit(100)
    .lean();

  let deleted = 0;
  for (const upload of uploads) {
    const isPending = upload.status === 'PENDING';
    const key = isPending ? upload.key : upload.cleanupKey;
    if (!key) continue;

    try {
      await s3Delete(config, key);
      if (isPending) {
        await Upload.deleteOne({ _id: upload._id, status: 'PENDING' });
      } else {
        await Upload.updateOne(
          { _id: upload._id, status: 'ACTIVE', cleanupKey: key },
          { $set: { cleanupKey: null } },
        );
      }
      deleted += 1;
    } catch (error) {
      logger.warn({ err: error, key }, 'Clinic image cleanup failed; it will be retried');
    }
  }
  return deleted;
}

export function startImageUploadCleanup(): NodeJS.Timeout {
  const run = () => {
    void cleanupExpiredPendingUploads().catch((error) => {
      logger.error({ err: error }, 'Clinic image cleanup task failed');
    });
  };
  run();
  const timer = setInterval(run, 60 * 1000);
  timer.unref();
  return timer;
}

export { detectImageType as detectImageTypeFromBytes };
