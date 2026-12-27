import cors, { type CorsOptions } from 'cors';
import express, { type Express, type NextFunction, type Request, type Response } from 'express';
import rateLimit from 'express-rate-limit';
import helmet from 'helmet';
import swaggerUi from 'swagger-ui-express';
import { randomUUID } from 'node:crypto';
import { pinoHttp } from 'pino-http';

import { env, isProd, isTest } from './config/env.js';
import { openApiSpec } from './docs/openapi.js';
import { errorHandler, notFoundHandler } from './shared/error-handler.js';
import { logger } from './shared/logger.js';
import { AppError, ErrorCode } from './shared/errors.js';
import { authenticate } from './shared/authenticate.js';
import authRoutes from './modules/auth/auth.routes.js';
import onboardingRoutes from './modules/onboarding/onboarding.routes.js';
import clinicRoutes from './modules/clinics/clinics.routes.js';
import queueRoutes from './modules/tickets/queue.routes.js';
import displayRoutes from './modules/display/display.routes.js';
import ticketRoutes from './modules/tickets/tickets.routes.js';
import appointmentRoutes from './modules/appointments/appointments.routes.js';
import doctorRoutes from './modules/doctors/doctors.routes.js';
import adminRoutes from './modules/admin/admin.routes.js';
import platformRoutes from './modules/platform/platform.routes.js';
import visitRoutes from './modules/visits/visits.routes.js';

// Rate limiting (cahier 8.3 API2/API4). Disabled in tests for the global and
// auth limiters: the suites hit /auth far more than any real client; lockout
// behaviour has its own dedicated tests. The onboarding limiter (R32: 5 clinic
// registrations per hour per IP) stays active in EVERY environment because it
// guards a genuinely expensive business flow.
function makeLimiter(
  limit: number,
  options: { windowMs?: number; alwaysOn?: boolean } = {},
) {
  if (isTest && !options.alwaysOn) return (_req: unknown, _res: unknown, next: () => void) => next();
  return rateLimit({
    windowMs: options.windowMs ?? 15 * 60 * 1000,
    limit,
    standardHeaders: true,
    legacyHeaders: false,
    handler: (req, res) => {
      res.status(429).json({
        error: { code: ErrorCode.RATE_LIMITED, message: 'Too many requests, slow down', requestId: req.id },
      });
    },
  });
}

const corsOptions: CorsOptions = {
  origin(origin, callback) {
    const allowed = env.CORS_ORIGINS.split(',')
      .map((value) => value.trim())
      .filter(Boolean);
    // Dedicated waiting-room display microservice (separate Vercel deploy).
    allowed.push('https://yirfo-display-tv.vercel.app');
    if (!origin || allowed.includes(origin)) return callback(null, true);
    if (!isProd && allowed.length === 0) return callback(null, true); // dev convenience
    callback(null, false); // block silently — no error for the client to probe
  },
};

export interface AppOptions {
  /** R32 — clinic registrations per hour per IP (tests override this). */
  onboardingRateLimit?: number;
}

export function createApp(options: AppOptions = {}): Express {
  const app = express();

  app.disable('x-powered-by');
  app.set('trust proxy', 1); // correct client IPs behind HTTPS reverse proxies

  // Request-id + structured access logs (cahier 12: logs with requestId).
  app.use(
    pinoHttp({
      logger,
      genReqId: (req) => {
        const incoming = req as express.Request;
        incoming.id ??= randomUUID();
        return incoming.id;
      },
      redact: { paths: ['req.headers.authorization', 'req.headers.cookie'], censor: '[redacted]' },
      autoLogging: { ignore: (req) => req.url === '/health' },
    }),
  );
  app.use((req, res, next) => {
    res.setHeader('X-Request-Id', String(req.id ?? ''));
    next();
  });

  app.use(helmet());
  app.use(cors(corsOptions));
  app.use(express.json({ limit: '16kb' })); // body size limit (cahier 3.1 / API4)

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', uptime: process.uptime() });
  });

  const globalLimiter = makeLimiter(env.RATE_LIMIT_GLOBAL_MAX);
  app.use('/api/v1', globalLimiter);
  app.use('/api/v1/auth', makeLimiter(env.RATE_LIMIT_AUTH_MAX), authRoutes);

  // v1.6 R32 — clinic self-registration: 5 per hour per IP (section 27.2).
  // The default app keeps a HIGH limit in tests (the dedicated rate-limit
  // test builds its own instance with a strict 5).
  app.use(
    '/api/v1/onboarding',
    makeLimiter(options.onboardingRateLimit ?? (isTest ? 1000 : env.RATE_LIMIT_ONBOARDING_MAX), {
      windowMs: 60 * 60 * 1000,
      alwaysOn: true,
    }),
    onboardingRoutes,
  );

  // Waiting-room display (R15) — display-token auth, mounted BEFORE the
  // user-authenticated clinics routes so it never requires a user session.
  app.use('/api/v1/clinics', displayRoutes);
  app.use('/api/v1/clinics', authenticate, clinicRoutes);
  app.use('/api/v1/clinics', queueRoutes); // queue/tickets/check-in routes (R5 scoped)
  app.use('/api/v1/appointments', authenticate, appointmentRoutes);
  app.use('/api/v1/tickets', authenticate, ticketRoutes);
  app.use('/api/v1/doctors', doctorRoutes);
  app.use('/api/v1/patients', visitRoutes);
  app.use('/api/v1/admin', adminRoutes);
  app.use('/api/v1/platform', platformRoutes);

  // ---- API documentation (browsable contract for the Flutter team) ----
  // helmet's default CSP blocks Swagger UI's inline bootstrap script, so the
  // docs mount carries its own, still-reasonable policy (self + inline only).
  const docsCsp = (_req: Request, res: Response, next: NextFunction): void => {
    res.setHeader(
      'Content-Security-Policy',
      "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; font-src 'self' data:",
    );
    next();
  };
  app.use('/api/docs', docsCsp, swaggerUi.serve, swaggerUi.setup(openApiSpec, { customSiteTitle: 'YirfoHqueue API', swaggerOptions: { persistAuthorization: true } }));
  app.get('/api/openapi.json', (_req, res) => {
    res.json(openApiSpec);
  });

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}

export { AppError };
