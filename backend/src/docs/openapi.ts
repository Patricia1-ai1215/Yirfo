/**
 * OpenAPI 3.0.3 contract of the YirfoHqueue API — served by Swagger UI
 * at /api/docs (browsable, try-it-out) and machine-readable at /api/openapi.json.
 *
 * The docs test asserts that EVERY backend route appears here, so this file
 * cannot drift behind the code. Response shapes mirror the DTOs in the
 * services; error codes mirror shared/errors.ts.
 */
import { schemas, type SchemaObj } from './openapi-schemas.js';

const VERSION = '1.6.0'; // keep in sync with package.json

// ---------- tiny helpers ----------
const ref = (name: string): SchemaObj => ({ $ref: `#/components/schemas/${name}` });
const resp = (name: string): SchemaObj => ({ $ref: `#/components/responses/${name}` });
const obj = (
  properties: Record<string, unknown>,
  required: string[] = [],
  additionalProperties = false,
): SchemaObj => ({
  type: 'object',
  properties,
  required,
  additionalProperties,
});
const json = (schema: SchemaObj, description: string) => ({ description, content: { 'application/json': { schema } } });
const ok = (schema: SchemaObj, description = 'Success') => json(schema, description);
const created = (schema: SchemaObj, description = 'Created') => json(schema, description);
const noContent = (description = 'No content — success') => ({ description });

/** { data: X } — single-object envelope used by most endpoints. */
const dataOf = (schemaName: string) => obj({ data: ref(schemaName) }, ['data']);
/** { data: [X], meta: PageMeta } — list envelope (cahier section 7). */
const pageOf = (schemaName: string) =>
  obj({ data: { type: 'array', items: ref(schemaName) }, meta: ref('PageMeta') }, ['data', 'meta']);

const body = (schemaName: string): SchemaObj => ({
  required: true,
  content: { 'application/json': { schema: ref(schemaName) } },
});

const USER = [{ bearerAuth: [] }];
const DISPLAY = [{ displayAuth: [] }];

// ---------- reusable parameters ----------
const pageParam: SchemaObj = {
  name: 'page',
  in: 'query',
  schema: { type: 'integer', minimum: 1, default: 1 },
  description: 'Page number (1-based)',
};
const limitParam: SchemaObj = {
  name: 'limit',
  in: 'query',
  schema: { type: 'integer', minimum: 1, maximum: 50, default: 20 },
  description: 'Items per page (hard cap 50)',
};
const clinicIdParam: SchemaObj = {
  name: 'id',
  in: 'path',
  required: true,
  schema: { type: 'string', pattern: '^(me|[0-9a-fA-F]{24})$' },
  description: "Clinic reference: 'me' (canonical for ADMIN routes) or the clinic's own 24-hex id. On /admin routes, any OTHER clinic answers 404 (R31).",
};
const idParam = (name: string, description: string): SchemaObj => ({
  name,
  in: 'path',
  required: true,
  schema: { type: 'string', pattern: '^[0-9a-fA-F]{24}$' },
  description,
});

// ---------- the spec ----------
export const openApiSpec: Record<string, unknown> = {
  openapi: '3.0.3',
  info: {
    title: 'YirfoHqueue API',
    version: VERSION,
    description: `Backend of **YirfoHqueue** — clinic appointments & live queue tracking for Ouagadougou, Burkina Faso (T4, module "Développement mobile").

**Conventions**
- All routes live under \`/api/v1\` except \`/health\`.
- Every error uses one envelope: \`{ "error": { "code", "message", "details?", "requestId" } }\` — 422 validation, 409 business conflict, 403 forbidden, 404 not found (existence is never revealed, R4).
- 401/403/404/409/422/429 responses are common to most authenticated routes and are listed once in **components/responses** — they are not repeated on every operation.
- Pagination: \`?page=&limit=\` (cap 50) → \`{ data: [...], meta: { page, limit, total, pages } }\`.
- Access token: \`Authorization: Bearer <accessToken>\` (15 min). Refresh token rotates on every \`/auth/refresh\`; presenting a revoked token revokes the whole session family (SESSION_REUSED).

**Realtime (section 9)** — two SSE streams with 25 s heartbeats, one connection per user per clinic:
- \`GET /api/v1/tickets/me/stream\` (patient) → \`event: position\` with the patient's own position only.
- \`GET /api/v1/clinics/:id/queue/stream\` (receptionist) → \`event: queue\` with full queue snapshots.

**Try it out**: log in via \`POST /api/v1/auth/login\` (demo account \`patient@yirfo.bf\` / \`Patient#2026\`), copy the \`accessToken\`, click **Authorize** (top right) and paste it. Temporary passwords expire after 72 hours; while \`mustChangePassword: true\`, only \`GET /auth/me\`, \`POST /auth/logout\`, and \`POST /auth/change-password\` are available.`,
  },
  servers: [{ url: '/', description: 'Current host — http://localhost:3000 in dev, the deployed URL in production' }],
  tags: [
    { name: 'Health', description: 'Uptime probe for load balancers and monitoring.' },
    { name: 'Auth', description: 'Register (PATIENT only), login, refresh rotation, logout, profile, password flows, lockout (cahier 23.1).' },
    { name: 'Clinics', description: 'Clinic discovery + server-computed free slots (US03, R7), and accepting clinic-issued staff invitations.' },
    { name: 'Appointments', description: 'Booking on the slot grid (R6/R7), cancellation, patient list, doctor status, single-use check-in QR (R14).' },
    { name: 'Queue — patient', description: 'Take a ticket (R8), live position & estimated wait, SSE position stream, cancel (US09).' },
    { name: 'Reception', description: 'Desk walk-ins (R10), queue list, atomic call-next (R3), done/absent/recall/revert (R11), pause (R12), check-ins (US14), stats, audit trail (R13), display token (R15).' },
    { name: 'Display', description: 'Waiting-room TV: called numbers only, never a name (R15). Uses a dedicated display token.' },
    { name: 'Doctors', description: 'Doctor day list (US15), bulk status + undo (R22–R24), history ≤ 90 days (R25). R9 scoping throughout.' },
    { name: 'Patient history', description: 'US10 — visits of the connected patient, no medical data.' },
    { name: 'Admin', description: 'Staff accounts (R16–R19), secure one-time staff invitations, MY clinic (R31: /me, code immuable R33), doctors, schedules, audit journal (R21), stats, clinic images (R26–R29, S3-gated), ownership transfer (R36).' },
    { name: 'Onboarding', description: 'v1.6 — public clinic self-registration in one transaction (R32): clinic + owner admin + short code (R33). Rate-limited 5/hour/IP.' },
    { name: 'Platform', description: 'v1.6 — SUPER_ADMIN space (section 27.4, R38): clinic validation, suspension, reactivation, direct creation, platform journal (R40). Never exposes patient data.' },
  ],
  paths: {
    '/health': {
      get: {
        tags: ['Health'],
        summary: 'Liveness probe',
        security: [],
        responses: { 200: ok(obj({ status: obj({ type: 'string', enum: ['ok'] }), uptime: { type: 'number', description: 'Process uptime in seconds' } }, ['status', 'uptime'])) },
      },
    },

    // ================= AUTH =================
    '/api/v1/auth/register': {
      post: {
        tags: ['Auth'],
        summary: 'Public registration — always creates a PATIENT',
        description: 'Role/isActive/clinicId are never accepted from the body (mass-assignment safe). 409 EMAIL_TAKEN when the email exists.',
        security: [],
        requestBody: body('RegisterInput'),
        responses: {
          201: created(ref('Session')),
          409: resp('Conflict'),
          422: resp('ValidationError'),
          429: resp('RateLimited'),
        },
      },
    },
    '/api/v1/auth/login': {
      post: {
        tags: ['Auth'],
        summary: 'Login — returns the session (user + tokens)',
        description: 'Identical error for unknown email and wrong password (no existence leak). 5 failures → 15 min lock (429 ACCOUNT_LOCKED). Disabled accounts: 403 ACCOUNT_DISABLED.',
        security: [],
        requestBody: body('LoginInput'),
        responses: {
          200: ok(ref('Session')),
          401: resp('Unauthorized'),
          403: resp('Forbidden'),
          422: resp('ValidationError'),
          429: resp('RateLimited'),
        },
      },
    },
    '/api/v1/auth/refresh': {
      post: {
        tags: ['Auth'],
        summary: 'Rotate the refresh token',
        description: 'The presented token is revoked and replaced (same family). Reusing a revoked token = theft → the WHOLE family is revoked (SESSION_REUSED).',
        security: [],
        requestBody: body('RefreshInput'),
        responses: {
          200: ok(ref('Tokens'), 'New token pair'),
          401: resp('Unauthorized'),
          422: resp('ValidationError'),
        },
      },
    },
    '/api/v1/auth/logout': {
      post: {
        tags: ['Auth'],
        summary: 'Logout',
        description: 'Body optional: { "refreshToken": "…" } revokes only that device; without a body revokes ALL sessions of the user.',
        security: USER,
        requestBody: {
          required: false,
          content: { 'application/json': { schema: obj({ refreshToken: { type: 'string' } }) } },
        },
        responses: { 204: noContent(), 401: resp('Unauthorized') },
      },
    },
    '/api/v1/auth/me': {
      get: {
        tags: ['Auth'],
        summary: 'Fresh profile of the connected user',
        description: 'DB read on every call — deactivation cuts access immediately (R17).',
        security: USER,
        responses: { 200: ok(obj({ user: ref('User') }, ['user'])), 401: resp('Unauthorized') },
      },
      patch: {
        tags: ['Auth'],
        summary: 'Update the connected user profile',
        description: 'Updates the display name and optional phone number. Email, role, clinic, and account status are not client-editable. Doctor profile names are synchronized atomically.',
        security: USER,
        requestBody: body('UpdateMyProfileInput'),
        responses: {
          200: ok(obj({ user: ref('User') }, ['user'])),
          401: resp('Unauthorized'),
          422: resp('ValidationError'),
        },
      },
    },
    '/api/v1/auth/change-password': {
      post: {
        tags: ['Auth'],
        summary: 'Change own password',
        description: 'Revokes every OTHER device. Pass the current refreshToken in the body to keep this device logged in.',
        security: USER,
        requestBody: body('ChangePasswordInput'),
        responses: { 204: noContent(), 401: resp('Unauthorized'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/auth/forgot-password': {
      post: {
        tags: ['Auth'],
        summary: 'Ask for a password reset',
        description: 'Always 202 with the same message — unknown emails are not revealed (US36). In NODE_ENV=test the body also carries the token (no mail server in this project).',
        security: [],
        requestBody: body('ForgotPasswordInput'),
        responses: {
          202: ok(obj({ message: { type: 'string' }, resetToken: { type: 'string', description: 'test env only' } }, ['message'])),
          422: resp('ValidationError'),
        },
      },
    },
    '/api/v1/auth/reset-password': {
      post: {
        tags: ['Auth'],
        summary: 'Consume a one-time reset token',
        description: 'Token is single-use; all existing sessions are revoked afterwards.',
        security: [],
        requestBody: body('ResetPasswordInput'),
        responses: { 204: noContent(), 401: resp('Unauthorized'), 422: resp('ValidationError') },
      },
    },

    // ================= CLINICS =================
    '/api/v1/clinics': {
      get: {
        tags: ['Clinics'],
        summary: 'List clinics — text search + city filter + pagination',
        security: USER,
        parameters: [
          { name: 'q', in: 'query', schema: { type: 'string', maxLength: 80 }, description: 'Full-text search on the clinic name' },
          { name: 'city', in: 'query', schema: { type: 'string', maxLength: 80 }, description: 'Exact city, case-insensitive' },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('Clinic')), 401: resp('Unauthorized') },
      },
    },
    '/api/v1/clinics/by-code/{code}': {
      get: {
        tags: ['Clinics'],
        summary: 'Join a clinic by its short code (US54/R33)',
        description: 'Case-insensitive, spaces/dashes tolerated. An unknown code and the code of a clinic that is not ACTIVE answer the SAME 404 (no existence leak). Unlisted clinics ARE reachable here — code/QR is their door.',
        security: USER,
        parameters: [{ name: 'code', in: 'path', required: true, schema: { type: 'string', minLength: 4, maxLength: 12, pattern: '^[A-Za-z0-9][A-Za-z0-9\\s-]*$' } }],
        responses: { 200: ok(dataOf('Clinic')), 401: resp('Unauthorized'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/staff-invitations/accept': {
      post: {
        tags: ['Clinics'],
        summary: 'Accept an invitation and attach the patient account to a clinic as staff',
        description: 'PATIENT only. The invitation is single-use, tied to the invited email, expires after seven days, and grants only the role and clinic selected by an ADMIN. DOCTOR invitations also create the doctor profile in the same transaction.',
        security: USER,
        requestBody: body('AcceptStaffInvitationInput'),
        responses: { 200: ok(dataOf('StaffInvitationAccepted')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}': {
      get: {
        tags: ['Clinics'],
        summary: 'Clinic detail — opening hours, pause state, images',
        security: USER,
        parameters: [clinicIdParam],
        responses: { 200: ok(dataOf('Clinic')), 401: resp('Unauthorized'), 404: resp('NotFound') },
      },
    },
    '/api/v1/clinics/{id}/doctors': {
      get: {
        tags: ['Clinics'],
        summary: 'Doctors of a clinic — with embedded schedules',
        security: USER,
        parameters: [clinicIdParam],
        responses: { 200: ok(obj({ data: { type: 'array', items: ref('Doctor') } }, ['data'])), 401: resp('Unauthorized'), 404: resp('NotFound') },
      },
    },
    '/api/v1/clinics/{id}/doctors/{did}/slots': {
      get: {
        tags: ['Clinics'],
        summary: 'Server-computed free slots of a doctor for one date (US03)',
        description: 'Grid = doctor schedule windows ÷ slotMinutes, minus BOOKED appointments and past slots (R7 — server clock, clinic timezone). PATIENT only.',
        security: USER,
        parameters: [
          clinicIdParam,
          idParam('did', 'Doctor-profile id'),
          { name: 'date', in: 'query', required: true, schema: { type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$' }, description: 'YYYY-MM-DD' },
        ],
        responses: { 200: ok(ref('SlotsResponse')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },

    // ================= DISPLAY (waiting room) =================
    '/api/v1/clinics/{id}/display': {
      get: {
        tags: ['Display'],
        summary: 'Waiting-room screen payload (R15)',
        description: 'Bearer display token (minted by POST /display/token) — NOT a user session. Returns called numbers, patient name and room (explicit client waiver of R15).',
        security: DISPLAY,
        parameters: [clinicIdParam],
        responses: { 200: ok(dataOf('DisplayView')), 401: resp('Unauthorized') },
      },
    },
    '/api/v1/clinics/{id}/display/stream': {
      get: {
        tags: ['Display'],
        summary: 'Realtime waiting-room screen stream (SSE)',
        description: 'Bearer display token. Emits `event: display` with a DisplayView snapshot on connect and on every queue mutation (callNext, done, absent, recall, revert, pause).',
        security: DISPLAY,
        parameters: [clinicIdParam],
        responses: { 200: json(dataOf('DisplayView'), 'text/event-stream'), 401: resp('Unauthorized') },
      },
    },
    '/api/v1/clinics/{id}/display/token': {
      post: {
        tags: ['Reception'],
        summary: 'Mint a 30-day display token for the waiting-room TV',
        description: 'RECEPTIONIST / ADMIN of this clinic only.',
        security: USER,
        parameters: [clinicIdParam],
        responses: { 200: ok(dataOf('Tokens'), 'data.token is the display token'), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
    },

    // ================= QUEUE — PATIENT =================
    '/api/v1/clinics/{id}/tickets': {
      post: {
        tags: ['Queue — patient'],
        summary: 'Take a ticket (US06)',
        description: 'Only during opening hours (R8, server clock) and when the queue is not paused (409 QUEUE_PAUSED). One ACTIVE ticket per patient per clinic (R1 — 409 TICKET_ALREADY_ACTIVE). Numbers are strictly increasing per clinic+day (R2).',
        security: USER,
        parameters: [clinicIdParam],
        responses: {
          201: created(dataOf('MyTicket')),
          401: resp('Unauthorized'),
          403: resp('Forbidden'),
          404: resp('NotFound'),
          409: resp('Conflict'),
          422: resp('ValidationError'),
        },
      },
    },
    '/api/v1/tickets/me': {
      get: {
        tags: ['Queue — patient'],
        summary: 'My active ticket with live position and estimated wait',
        description: '404 NO_ACTIVE_TICKET when the patient holds no active ticket. Optional ?clinicId= to scope to one clinic.',
        security: USER,
        parameters: [{ name: 'clinicId', in: 'query', schema: { type: 'string', pattern: '^[0-9a-fA-F]{24}$' } }],
        responses: { 200: ok(dataOf('MyTicket')), 401: resp('Unauthorized'), 404: resp('NotFound') },
      },
      delete: {
        tags: ['Queue — patient'],
        summary: 'Cancel my active ticket (US09)',
        description: '204 → the patient can take a new ticket. 404 NO_ACTIVE_TICKET otherwise.',
        security: USER,
        parameters: [{ name: 'clinicId', in: 'query', schema: { type: 'string', pattern: '^[0-9a-fA-F]{24}$' } }],
        responses: { 204: noContent(), 401: resp('Unauthorized'), 404: resp('NotFound') },
      },
    },
    '/api/v1/tickets/me/stream': {
      get: {
        tags: ['Queue — patient'],
        summary: 'SSE stream of MY position (section 9)',
        description: 'text/event-stream. Events: `position` — the patient\'s own PositionPayload only, recomputed on every queue change; `heartbeat` every 25 s. One connection per user per clinic (a second connection replaces the first). 404 NO_ACTIVE_TICKET before headers.',
        security: USER,
        responses: {
          200: { description: 'SSE stream', content: { 'text/event-stream': { schema: { type: 'string' } } } },
          401: resp('Unauthorized'),
          404: resp('NotFound'),
        },
      },
    },

    // ================= RECEPTION =================
    '/api/v1/clinics/{id}/tickets/walk-in': {
      post: {
        tags: ['Reception'],
        summary: 'Desk ticket for a walk-in patient (R10)',
        description: 'Number continues the same queue. An active desk ticket with the same phone → 409 WALK_IN_PHONE_TAKEN. Own clinic only (R5).',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('WalkInInput'),
        responses: { 201: created(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}/queue': {
      get: {
        tags: ['Reception'],
        summary: 'Today\'s queue — numbers + names (US11)',
        description: 'Staff of THIS clinic only (R5). Patient names are allowed here — never in patient payloads (R4).',
        security: USER,
        parameters: [clinicIdParam, pageParam, limitParam],
        responses: { 200: ok(pageOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
      patch: {
        tags: ['Reception'],
        summary: 'Pause / resume the queue with a reason (R12)',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('QueuePauseInput'),
        responses: { 200: ok(dataOf('QueuePauseInput'), 'Returns the new { queuePaused, pausedReason }'), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}/queue/stats': {
      get: {
        tags: ['Reception'],
        summary: 'Dashboard numbers (US21)',
        security: USER,
        parameters: [clinicIdParam],
        responses: { 200: ok(dataOf('QueueStats')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
    },
    '/api/v1/clinics/{id}/queue/stream': {
      get: {
        tags: ['Reception'],
        summary: 'SSE queue snapshots for the reception screen (section 9)',
        description: 'text/event-stream. Events: `queue` — full QueueSnapshot (called + waiting + pause banner) on every change; `heartbeat` every 25 s. Clinic-scoped: a foreign receptionist gets 403.',
        security: USER,
        parameters: [clinicIdParam],
        responses: {
          200: { description: 'SSE stream', content: { 'text/event-stream': { schema: { type: 'string' } } } },
          401: resp('Unauthorized'),
          403: resp('Forbidden'),
          404: resp('NotFound'),
        },
      },
    },
    '/api/v1/clinics/{id}/queue/next': {
      post: {
        tags: ['Reception'],
        summary: 'Call the next patient — atomic FIFO (R3)',
        description: 'One findOneAndUpdate — two simultaneous receptionists always get two DIFFERENT patients. 409 QUEUE_EMPTY when nobody waits; 409 QUEUE_PAUSED when paused (R12). Optional doctorId assigns the patient to a doctor of this clinic (422 for a foreign doctor).',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: { required: false, content: { 'application/json': { schema: ref('CallNextInput') } } },
        responses: { 200: ok(dataOf('CallNextResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}/appointments/{aid}/check-in': {
      post: {
        tags: ['Reception'],
        summary: 'Check a booked appointment into the queue (US14)',
        description: 'Appointment must be BOOKED and dated TODAY → 201 with the new ticket (doctor pre-assigned). 409 NOT_TODAY, 409 ALREADY_CHECKED_IN, 422 CANCELLED.',
        security: USER,
        parameters: [clinicIdParam, idParam('aid', 'Appointment id')],
        responses: { 201: created(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}/check-in/qr': {
      post: {
        tags: ['Reception'],
        summary: 'Check in via the patient\'s QR code (R14)',
        description: 'Body { token } = QR payload shown by the patient app. Single use, 5-minute validity → 201 with the ticket.',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: obj({ token: { type: 'string', minLength: 20, maxLength: 2048 } }, ['token']) } },
        },
        responses: { 201: created(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/clinics/{id}/audit-logs': {
      get: {
        tags: ['Reception'],
        summary: 'Audit trail of this clinic (R13)',
        security: USER,
        parameters: [
          clinicIdParam,
          { name: 'action', in: 'query', schema: { type: 'string', maxLength: 40 }, description: 'Filter by action, e.g. CALL_NEXT' },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('AuditLog')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
    },
    '/api/v1/clinics/{id}/appointments': {
      get: {
        tags: ['Reception'],
        summary: 'Reception day list — arrivals for one date (US14)',
        security: USER,
        parameters: [
          clinicIdParam,
          { name: 'date', in: 'query', required: true, schema: { type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$' }, description: 'YYYY-MM-DD' },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('DayAppointmentRow')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/tickets/{id}/done': {
      post: {
        tags: ['Reception'],
        summary: 'Close the consultation — DONE (US13)',
        description: 'RECEPTIONIST of the clinic or the ASSIGNED doctor only (R9). Closing a WAITING ticket or an already-closed ticket → 409 INVALID_TICKET_STATUS.',
        security: USER,
        parameters: [idParam('id', 'Ticket id')],
        responses: { 200: ok(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/tickets/{id}/absent': {
      post: {
        tags: ['Reception'],
        summary: 'Mark absent — CANCELLED + ABSENT (US13)',
        description: 'RECEPTIONIST only (doctors get 403). Cancels the ticket and cascades NO_SHOW to the linked appointment.',
        security: USER,
        parameters: [idParam('id', 'Ticket id')],
        responses: { 200: ok(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/tickets/{id}/recall': {
      post: {
        tags: ['Reception'],
        summary: 'Re-announce the called patient (R11 / US23)',
        description: 'Only while the ticket is CALLED. Increments recallCount.',
        security: USER,
        parameters: [idParam('id', 'Ticket id')],
        responses: { 200: ok(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/tickets/{id}/revert': {
      post: {
        tags: ['Reception'],
        summary: 'Undo the call — within 60 s, caller only (R11)',
        description: 'Restores WAITING with the SAME number. 409 REVERT_WINDOW_EXPIRED after 60 s or when the caller is someone else.',
        security: USER,
        parameters: [idParam('id', 'Ticket id')],
        responses: { 200: ok(dataOf('StaffTicket')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },

    // ================= APPOINTMENTS =================
    '/api/v1/appointments': {
      post: {
        tags: ['Appointments'],
        summary: 'Book an appointment (US04)',
        description: 'PATIENT only. Slot must be on the doctor grid, in the future, and free: 409 SLOT_TAKEN (R6 — atomic), 409 APPOINTMENT_OVERLAP (same patient, same day), 422 PAST_DATE / SLOT_IN_PAST / OUT_OF_SCHEDULE / APPOINTMENT_LIMIT (R7).',
        security: USER,
        requestBody: body('BookAppointmentInput'),
        responses: { 201: created(dataOf('Appointment')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/appointments/me': {
      get: {
        tags: ['Appointments'],
        summary: 'My appointments — newest first',
        security: USER,
        parameters: [
          { name: 'status', in: 'query', schema: { type: 'string', enum: ['BOOKED', 'CANCELLED', 'DONE', 'NO_SHOW'] } },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('AppointmentWithDoctor')), 401: resp('Unauthorized') },
      },
    },
    '/api/v1/appointments/{id}': {
      delete: {
        tags: ['Appointments'],
        summary: 'Cancel a future booked appointment (US05)',
        description: 'Owner only — others\' appointments are 404 (R4). The slot is freed immediately. 409 APPOINTMENT_IN_PAST / INVALID_STATUS_TRANSITION.',
        security: USER,
        parameters: [idParam('id', 'Appointment id')],
        responses: { 204: noContent(), 401: resp('Unauthorized'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/appointments/{id}/qr': {
      get: {
        tags: ['Appointments'],
        summary: 'Single-use check-in QR (R14)',
        description: 'Owner only, BOOKED only. token is a signed 5-minute payload — render it as a QR code; the desk consumes it via POST /clinics/:id/check-in/qr.',
        security: USER,
        parameters: [idParam('id', 'Appointment id')],
        responses: { 200: ok(dataOf('QrResponse')), 401: resp('Unauthorized'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/appointments/{id}/status': {
      patch: {
        tags: ['Appointments'],
        summary: 'Doctor marks DONE or NO_SHOW (US16)',
        description: 'The CONCERNED doctor only (R9). BOOKED → DONE/NO_SHOW; anything else → 409 INVALID_STATUS_TRANSITION.',
        security: USER,
        parameters: [idParam('id', 'Appointment id')],
        requestBody: {
          required: true,
          content: { 'application/json': { schema: obj({ status: obj({ type: 'string', enum: ['DONE', 'NO_SHOW'] }) }, ['status']) } },
        },
        responses: { 200: ok(dataOf('Appointment')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },

    // ================= DOCTORS =================
    '/api/v1/doctors/me/today': {
      get: {
        tags: ['Doctors'],
        summary: 'Today\'s list for the connected doctor (US15, R9)',
        description: 'Appointments + assigned tickets of TODAY merged in order, with a { toSee, seen, absent } summary.',
        security: USER,
        responses: { 200: ok(ref('DoctorDay')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },
    '/api/v1/doctors/me/today/status': {
      patch: {
        tags: ['Doctors'],
        summary: 'Bulk status update — max 50 items (R22/R23)',
        description: 'Per-item results; idempotent (setting the same status again is ok:true). Appointment: BOOKED → DONE/NO_SHOW. Ticket: CALLED → DONE. 60 s to undo via /me/status-batches/{batchId}/undo.',
        security: USER,
        requestBody: body('BulkStatusInput'),
        responses: { 200: ok(ref('BulkStatusResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/doctors/me/status-batches/{id}/undo': {
      post: {
        tags: ['Doctors'],
        summary: 'Undo a bulk batch — within 60 s (R24)',
        description: 'Author only. Restores every previous status. 409 BATCH_WINDOW_EXPIRED after 60 s or when already undone.',
        security: USER,
        parameters: [{ name: 'id', in: 'path', required: true, schema: { type: 'string', minLength: 10, maxLength: 64 }, description: 'batchId from the bulk response' }],
        responses: { 200: ok(obj({ restored: { type: 'integer' } }, ['restored'])), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/doctors/me/history': {
      get: {
        tags: ['Doctors'],
        summary: 'History of seen patients — max 90 days window (R25)',
        description: 'DONE appointments + DONE tickets of the connected doctor, newest first. from > to or a > 90-day span → 422 PERIOD_TOO_LONG.',
        security: USER,
        parameters: [
          { name: 'from', in: 'query', required: true, schema: { type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$' } },
          { name: 'to', in: 'query', required: true, schema: { type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$' } },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('HistoryRow')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/doctors/me/history/summary': {
      get: {
        tags: ['Doctors'],
        summary: 'Activity summary — 7 / 30 days or current month',
        security: USER,
        parameters: [{ name: 'range', in: 'query', schema: { type: 'string', enum: ['7', '30', 'month'], default: '7' } }],
        responses: { 200: ok(ref('HistorySummary')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },

    // ================= PATIENT HISTORY =================
    '/api/v1/patients/me/visits': {
      get: {
        tags: ['Patient history'],
        summary: 'Visit history of the connected patient (US10)',
        description: 'DONE appointments + DONE/NO_SHOW appointments, newest first. Dates, clinic, doctor, status only — strictly no medical data (R4).',
        security: USER,
        parameters: [pageParam, limitParam],
        responses: { 200: ok(pageOf('Visit')), 401: resp('Unauthorized') },
      },
    },

    // ================= ADMIN — one clinic, always the token's own (R31) =================
    '/api/v1/admin/stats': {
      get: {
        tags: ['Admin'],
        summary: 'Overview of MY clinic (v1.6: clinic-scoped)',
        description: 'Doctors, staff accounts, patients seen today (tickets + appointments, walk-ins included) and the clinic status.',
        security: USER,
        responses: { 200: ok(dataOf('AdminStats')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },
    '/api/v1/admin/users': {
      get: {
        tags: ['Admin'],
        summary: 'List the accounts of MY clinic (R31)',
        security: USER,
        parameters: [
          { name: 'role', in: 'query', schema: { type: 'string', enum: ['PATIENT', 'RECEPTIONIST', 'DOCTOR', 'ADMIN'] } },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('AdminUser')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
      post: {
        tags: ['Admin'],
        summary: 'Create a staff account of MY clinic (R16/R31/R36)',
        description: 'ADMIN only; the clinic comes from the token — never from the body (R31). role=ADMIN is allowed ONLY for the owner (R36). A temporary password is generated and returned EXACTLY ONCE (R19). DOCTOR optionally embeds the doctor profile (speciality, slotMinutes, schedule).',
        security: USER,
        requestBody: body('CreateStaffInput'),
        responses: { 201: created(dataOf('CreateStaffResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/staff-invitations': {
      post: {
        tags: ['Admin'],
        summary: 'Create a single-use staff invitation for MY clinic',
        description: 'ADMIN only. Only RECEPTIONIST and DOCTOR can be invited. The raw 256-bit claim token is returned once; share it only with the invited person. Reissuing for the same email revokes its previous pending invitation. The token expires after seven days.',
        security: USER,
        requestBody: body('CreateStaffInvitationInput'),
        responses: { 201: created(dataOf('StaffInvitation')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/users/{id}': {
      patch: {
        tags: ['Admin'],
        summary: 'Rename / (de)activate an account of MY clinic (R17/R31/R36/R37)',
        description: 'isActive=false kills the sessions immediately. Self-deactivation → 409 LAST_ADMIN (R18); the owner cannot be deactivated by another admin → 409 OWNER_PROTECTED (R36); the last active admin of the clinic is protected (R37). A user of ANOTHER clinic answers 404.',
        security: USER,
        parameters: [idParam('id', 'User id')],
        requestBody: body('UpdateUserInput'),
        responses: { 200: ok(dataOf('AdminUser')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/users/{id}/reset-password': {
      post: {
        tags: ['Admin'],
        summary: 'Issue a new temporary password (R19)',
        description: 'Revokes all sessions of the target; mustChangePassword=true; the new password is shown once. The owner password can only be changed by the owner himself (409 OWNER_PROTECTED).',
        security: USER,
        parameters: [idParam('id', 'User id')],
        responses: { 200: ok(dataOf('CreateStaffResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/admin/clinics/{id}': {
      get: {
        tags: ['Admin'],
        summary: 'MY clinic — profile, code, status, visibility (R33/R31)',
        description: "{id} = 'me' (canonical) or the clinic's own id; anything else is a 404 that hides the other clinic. The short code is immutable (R33).",
        security: USER,
        parameters: [clinicIdParam],
        responses: { 200: ok(dataOf('AdminClinic')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
      patch: {
        tags: ['Admin'],
        summary: 'Update MY clinic — profile, hours, public listing (US57)',
        description: 'The code (R33), status, ownerId and createdVia are NEVER accepted here — the schema strips them. isListed=false hides the clinic from the public list while code/QR access keeps working.',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('UpdateClinicInput'),
        responses: { 200: ok(dataOf('AdminClinic')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/clinics/{id}/transfer-ownership': {
      post: {
        tags: ['Admin'],
        summary: 'Transfer ownership to another ADMIN (R36)',
        description: 'Owner only: re-enters their password (401 INVALID_CREDENTIALS when wrong); the target must be another ACTIVE ADMIN of the SAME clinic (404 outside, 409 otherwise). The isOwner swap + clinic.ownerId update run in one transaction; audited (R40). 204 on success.',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('TransferOwnershipInput'),
        responses: { 204: noContent(), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/admin/clinics/{id}/doctors': {
      post: {
        tags: ['Admin'],
        summary: 'Create a doctor profile with schedule (in MY clinic)',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('CreateDoctorInput'),
        responses: { 201: created(dataOf('Doctor')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/clinics/{id}/images/upload-url': {
      post: {
        tags: ['Admin'],
        summary: 'Presigned upload URL for LOGO/COVER (R27)',
        description: '503 S3_NOT_CONFIGURED until the S3_* env vars are set. Returns a presigned PUT (300 s) — the client uploads the bytes directly, then calls /confirm.',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('UploadUrlInput'),
        responses: { 200: ok(dataOf('UploadUrlResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError'), 503: resp('ServiceUnavailable') },
      },
    },
    '/api/v1/admin/clinics/{id}/images/confirm': {
      post: {
        tags: ['Admin'],
        summary: 'Confirm an uploaded image (R28/R29)',
        description: 'Server checks size + magic bytes (JPEG/PNG/WebP only) then attaches the URL to the clinic; the previous object is deleted (no orphans).',
        security: USER,
        parameters: [clinicIdParam],
        requestBody: body('ConfirmUploadInput'),
        responses: { 200: ok(dataOf('Clinic')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError'), 503: resp('ServiceUnavailable') },
      },
    },
    '/api/v1/admin/clinics/{id}/images/{kind}': {
      delete: {
        tags: ['Admin'],
        summary: 'Delete LOGO or COVER (R29)',
        security: USER,
        parameters: [clinicIdParam, { name: 'kind', in: 'path', required: true, schema: { type: 'string', enum: ['LOGO', 'COVER'] } }],
        responses: { 204: noContent(), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 503: resp('ServiceUnavailable') },
      },
    },
    '/api/v1/admin/doctors/{id}/schedule': {
      put: {
        tags: ['Admin'],
        summary: 'Replace a doctor\'s schedule (US33)',
        description: 'Overlapping windows on the same weekday, or start ≥ end → 422.',
        security: USER,
        parameters: [idParam('id', 'Doctor-profile id')],
        requestBody: body('UpdateScheduleInput'),
        responses: { 200: ok(dataOf('Doctor')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/admin/audit-logs': {
      get: {
        tags: ['Admin'],
        summary: 'Audit journal of MY clinic (R21/R31)',
        security: USER,
        parameters: [
          { name: 'action', in: 'query', schema: { type: 'string', maxLength: 40 } },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('AuditLog')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },

    // ================= ONBOARDING (v1.6, R32/R33) =================
    '/api/v1/onboarding/clinics': {
      post: {
        tags: ['Onboarding'],
        summary: 'Self-register a clinic + its owner administrator (R32)',
        description: 'PUBLIC, rate-limited at 5 registrations per hour per IP. The clinic and the first ADMIN (isOwner) are created in ONE MongoDB transaction — if either fails, nothing is created. Status is PENDING while CLINIC_APPROVAL_REQUIRED=true. The 6-character code (no 0/O/1/I) is generated by the server and immutable (R33). role/status/code in the body are stripped.',
        security: [],
        requestBody: body('OnboardClinicInput'),
        responses: { 201: created(dataOf('OnboardClinicResult')), 409: resp('Conflict'), 422: resp('ValidationError'), 429: resp('RateLimited') },
      },
    },

    // ================= PLATFORM — SUPER_ADMIN only (v1.6, R38) =================
    '/api/v1/platform/stats': {
      get: {
        tags: ['Platform'],
        summary: 'Platform counters + the five latest pending clinics (27.4)',
        security: USER,
        responses: { 200: ok(dataOf('PlatformStats')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },
    '/api/v1/platform/clinics': {
      get: {
        tags: ['Platform'],
        summary: 'List every clinic — search + status filter, paginated',
        security: USER,
        parameters: [
          { name: 'status', in: 'query', schema: { type: 'string', enum: ['PENDING', 'ACTIVE', 'SUSPENDED'] } },
          { name: 'q', in: 'query', schema: { type: 'string', maxLength: 80 }, description: 'Matches name, city or code' },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('PlatformClinic')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
      post: {
        tags: ['Platform'],
        summary: 'Create a clinic directly with its first admin (R39)',
        description: 'The clinic is ACTIVE immediately (approved by construction) and the temporary password of the owner admin is shown EXACTLY ONCE in this response.',
        security: USER,
        requestBody: body('PlatformCreateClinicInput'),
        responses: { 201: created(dataOf('PlatformCreateClinicResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/platform/clinics/{id}': {
      get: {
        tags: ['Platform'],
        summary: 'Clinic detail — metadata, owner, COUNTERS (R38)',
        description: 'Doctors and staff counts only. No patient name, no ticket, no appointment ever crosses this endpoint.',
        security: USER,
        parameters: [idParam('id', 'Clinic id')],
        responses: { 200: ok(dataOf('PlatformClinicDetail')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound') },
      },
    },
    '/api/v1/platform/clinics/{id}/approve': {
      post: {
        tags: ['Platform'],
        summary: 'Approve a PENDING clinic (R34)',
        description: 'PENDING → ACTIVE only; any other transition is 409 INVALID_CLINIC_TRANSITION. After approval the staff can finally log in (R35).',
        security: USER,
        parameters: [idParam('id', 'Clinic id')],
        responses: { 200: ok(dataOf('PlatformClinic')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/platform/clinics/{id}/suspend': {
      post: {
        tags: ['Platform'],
        summary: 'Suspend an ACTIVE clinic with a mandatory reason (R34/R35)',
        description: 'ACTIVE → SUSPENDED; a missing reason is 422. The suspension revokes every refresh token of the clinic staff at once; their next request answers 403 CLINIC_NOT_ACTIVE. Patients keep their history but cannot take tickets or book.',
        security: USER,
        parameters: [idParam('id', 'Clinic id')],
        requestBody: body('SuspendClinicInput'),
        responses: { 200: ok(dataOf('SuspendClinicResult')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict'), 422: resp('ValidationError') },
      },
    },
    '/api/v1/platform/clinics/{id}/reactivate': {
      post: {
        tags: ['Platform'],
        summary: 'Reactivate a SUSPENDED clinic (R34)',
        security: USER,
        parameters: [idParam('id', 'Clinic id')],
        responses: { 200: ok(dataOf('PlatformClinic')), 401: resp('Unauthorized'), 403: resp('Forbidden'), 404: resp('NotFound'), 409: resp('Conflict') },
      },
    },
    '/api/v1/platform/audit-logs': {
      get: {
        tags: ['Platform'],
        summary: 'Platform journal — only entries without a clinic (R40)',
        description: 'Approvals, suspensions, reactivations, platform-created clinics. The SUPER_ADMIN never sees clinic staff entries.',
        security: USER,
        parameters: [
          { name: 'action', in: 'query', schema: { type: 'string', maxLength: 40 } },
          pageParam,
          limitParam,
        ],
        responses: { 200: ok(pageOf('PlatformAuditLog')), 401: resp('Unauthorized'), 403: resp('Forbidden') },
      },
    },
  },
  components: {
    securitySchemes: {
      bearerAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
        description: 'Access token from POST /api/v1/auth/login (or /register, /refresh).',
      },
      displayAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
        description: 'Waiting-room display token from POST /api/v1/clinics/{id}/display/token — 30 days, screen-scoped.',
      },
    },
    parameters: {
      PageParam: pageParam,
      LimitParam: limitParam,
      ClinicId: clinicIdParam,
    },
    responses: {
      ValidationError: json(ref('Error'), '422 — request failed validation. details lists { field, message } per issue. Domain codes: PAST_DATE, SLOT_IN_PAST, OUT_OF_SCHEDULE, APPOINTMENT_LIMIT, CLINIC_CLOSED, PERIOD_TOO_LONG …'),
      Unauthorized: json(ref('Error'), '401 — missing/expired token (UNAUTHORIZED), wrong credentials (INVALID_CREDENTIALS), bad refresh (INVALID_REFRESH_TOKEN / SESSION_REUSED), bad QR or display token (INVALID_QR), bad reset token (INVALID_RESET_TOKEN).'),
      Forbidden: json(ref('Error'), '403 — role not allowed, object outside your clinic (R5), foreign doctor (R9), disabled account (ACCOUNT_DISABLED), missing doctor profile (DOCTOR_PROFILE_MISSING).'),
      NotFound: json(ref('Error'), '404 — resource does not exist OR is not yours. Existence is never revealed across clinics/patients (R4). Codes: NOT_FOUND, NO_ACTIVE_TICKET.'),
      Conflict: json(ref('Error'), '409 — business conflict; read error.code: EMAIL_TAKEN, TICKET_ALREADY_ACTIVE, QUEUE_EMPTY, QUEUE_PAUSED, SLOT_TAKEN, APPOINTMENT_OVERLAP, WALK_IN_PHONE_TAKEN, ALREADY_CHECKED_IN, NOT_TODAY, INVALID_TICKET_STATUS, INVALID_STATUS_TRANSITION, APPOINTMENT_IN_PAST, REVERT_WINDOW_EXPIRED, BATCH_WINDOW_EXPIRED, LAST_ADMIN.'),
      RateLimited: json(ref('Error'), '429 — RATE_LIMITED (too many requests) or ACCOUNT_LOCKED (5 failed logins → 15 min).'),
      ServiceUnavailable: json(ref('Error'), '503 — S3_NOT_CONFIGURED: the clinic-images feature needs the S3_* environment variables.'),
      InternalError: json(ref('Error'), '500 — INTERNAL_ERROR. requestId is logged server-side; report it.'),
    },
    schemas,
  },
};
