import { z } from 'zod';

// Fail fast at boot: a wrong environment must stop the server, not a
// receptionist at 7 a.m. (cahier section 3.1 — env validated by Zod).

// .env files only hold strings — an optional variable left as `VAR=` must
// count as "not set", not fail URL validation (empty string is falsy, so the
// consumers below already treat it as absent).
const emptyToUndefined = (v: unknown) => (typeof v === 'string' && v.trim() === '' ? undefined : v);
const optionalUrl = z.preprocess(emptyToUndefined, z.string().url().optional());

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug']).default('info'),

  MONGODB_URI: z.string().url(),
  MONGODB_URI_TEST: optionalUrl,

  JWT_ACCESS_SECRET: z.string().min(32),
  ACCESS_TOKEN_TTL: z.string().regex(/^\d+[smh]$/, 'Must be like 15m, 30s or 1h').default('15m'),
  REFRESH_TTL_DAYS: z.coerce.number().int().min(1).max(365).default(30),

  CORS_ORIGINS: z.string().default(''),
  RATE_LIMIT_AUTH_MAX: z.coerce.number().int().positive().default(30),
  RATE_LIMIT_GLOBAL_MAX: z.coerce.number().int().positive().default(600),

  AVG_CONSULTATION_MINUTES: z.coerce.number().int().min(1).max(240).default(10),

  // v1.6 — self-registered clinics start PENDING and wait for SUPER_ADMIN
  // approval when true (default). Set to false for demos/workshops.
  CLINIC_APPROVAL_REQUIRED: z
    .enum(['true', 'false'])
    .default('true')
    .transform((v) => v === 'true'),

  // v1.6 R32 — clinic self-registrations per hour per IP.
  RATE_LIMIT_ONBOARDING_MAX: z.coerce.number().int().positive().default(5),

  // Section 26 — clinic images. Required by the production refinement below.
  S3_ENDPOINT: optionalUrl,
  S3_REGION: z.string().optional(),
  S3_BUCKET: z.string().optional(),
  S3_ACCESS_KEY_ID: z.string().optional(),
  S3_SECRET_ACCESS_KEY: z.string().optional(),
  S3_PUBLIC_BASE_URL: optionalUrl,
}).superRefine((value, context) => {
  if (value.NODE_ENV !== 'production') return;

  if (!value.MONGODB_URI.startsWith('mongodb+srv://')) {
    context.addIssue({
      code: 'custom',
      path: ['MONGODB_URI'],
      message: 'Production must use the MongoDB Atlas SRV connection string',
    });
  }

  if (!value.S3_ENDPOINT?.startsWith('https://')) {
    context.addIssue({
      code: 'custom',
      path: ['S3_ENDPOINT'],
      message: 'Production object storage must use HTTPS',
    });
  }
  if (!value.S3_PUBLIC_BASE_URL?.startsWith('https://')) {
    context.addIssue({
      code: 'custom',
      path: ['S3_PUBLIC_BASE_URL'],
      message: 'Production image URLs must use HTTPS',
    });
  }

  const storageSettings: (keyof typeof value)[] = [
    'S3_ENDPOINT',
    'S3_BUCKET',
    'S3_ACCESS_KEY_ID',
    'S3_SECRET_ACCESS_KEY',
    'S3_PUBLIC_BASE_URL',
  ];
  for (const setting of storageSettings) {
    if (!value[setting]) {
      context.addIssue({
        code: 'custom',
        path: [setting],
        message: 'Required in production for clinic image storage',
      });
    }
  }

  const origins = value.CORS_ORIGINS.split(',').map((origin) => origin.trim()).filter(Boolean);
  if (origins.length === 0 || origins.some((origin) => !origin.startsWith('https://'))) {
    context.addIssue({
      code: 'custom',
      path: ['CORS_ORIGINS'],
      message: 'Production browser origins must be explicitly configured with HTTPS',
    });
  }
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  console.error(
    '[api] Invalid environment — fix these and restart:\n' +
      parsed.error.issues.map((i) => `  ${i.path.join('.')}: ${i.message}`).join('\n'),
  );
  process.exit(1);
}

export const env = parsed.data;
export const isProd = env.NODE_ENV === 'production';
export const isTest = env.NODE_ENV === 'test';
