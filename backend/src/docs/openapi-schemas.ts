/**
 * OpenAPI component schemas — the exact DTOs the controllers return
 * (kept in sync with the service files by the docs test which asserts
 * every route is documented).
 */
export type SchemaObj = Record<string, unknown>;

const str = (description?: string): SchemaObj => ({ type: 'string', ...(description ? { description } : {}) });
const int = (description?: string): SchemaObj => ({ type: 'integer', ...(description ? { description } : {}) });
const num = (description?: string): SchemaObj => ({ type: 'number', ...(description ? { description } : {}) });
const boolean = (description?: string): SchemaObj => ({ type: 'boolean', ...(description ? { description } : {}) });
const nullable = (schema: SchemaObj): SchemaObj => ({ ...schema, nullable: true });
const ref = (name: string): SchemaObj => ({ $ref: `#/components/schemas/${name}` });
const arr = (items: SchemaObj, description?: string): SchemaObj => ({
  type: 'array',
  items,
  ...(description ? { description } : {}),
});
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

const id24 = (description = 'MongoDB ObjectId (24-hex)'): SchemaObj => ({
  type: 'string',
  pattern: '^[0-9a-fA-F]{24}$',
  description,
});
const hhmm = (description = 'Time of day, HH:MM'): SchemaObj => ({ type: 'string', pattern: '^([01]\\d|2[0-3]):[0-5]\\d$', description });
const day = (description = 'Calendar day, YYYY-MM-DD'): SchemaObj => ({ type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}$', description });

/** Shared pagination envelope (cahier section 7: ?page=&limit=, cap 50). */
const pageMeta = obj(
  {
    page: int('Current page (1-based)'),
    limit: int('Items per page (1–50)'),
    total: int('Total matching items'),
    pages: int('Total pages (min 1)'),
  },
  ['page', 'limit', 'total', 'pages'],
);

export const schemas: Record<string, SchemaObj> = {
  // ---- Shared ----
  PageMeta: pageMeta,
  Error: obj(
    {
      code: str(`Machine-readable error code — VALIDATION_ERROR, INVALID_CREDENTIALS, EMAIL_TAKEN,
UNAUTHORIZED, INVALID_REFRESH_TOKEN, SESSION_REUSED, ACCOUNT_LOCKED, ACCOUNT_DISABLED, PASSWORD_CHANGE_REQUIRED,
TEMPORARY_PASSWORD_EXPIRED, FORBIDDEN,
NOT_FOUND, CONFLICT, RATE_LIMITED, INTERNAL_ERROR and the domain codes: CLINIC_CLOSED, QUEUE_PAUSED,
QUEUE_EMPTY, TICKET_ALREADY_ACTIVE, NO_ACTIVE_TICKET, SLOT_TAKEN, SLOT_IN_PAST, OUT_OF_SCHEDULE,
APPOINTMENT_OVERLAP, APPOINTMENT_LIMIT, APPOINTMENT_IN_PAST, INVALID_STATUS_TRANSITION, PAST_DATE,
WALK_IN_PHONE_TAKEN, ALREADY_CHECKED_IN, NOT_TODAY, REVERT_WINDOW_EXPIRED, BATCH_WINDOW_EXPIRED,
INVALID_QR, INVALID_RESET_TOKEN, LAST_ADMIN, DOCTOR_PROFILE_MISSING, PERIOD_TOO_LONG,
S3_NOT_CONFIGURED, INVALID_IMAGE`),
      message: str('Human-readable English message (app copy is localised client-side)'),
      details: nullable(obj({}, [], true)),
      requestId: str('UUID — also sent back in the X-Request-Id response header'),
    },
    ['code', 'message', 'requestId'],
  ),

  // ---- Auth ----
  User: obj(
    {
      id: id24('User id'),
      name: str(),
      email: str('Lower-case email'),
      role: obj({ type: 'string', enum: ['PATIENT', 'RECEPTIONIST', 'DOCTOR', 'ADMIN'] }),
      clinicId: nullable(id24('Clinic id for staff accounts, null for patients')),
      doctorId: nullable(id24('Doctor-profile id when role = DOCTOR')),
      phone: nullable(str()),
      mustChangePassword: boolean('R19/R20 — true until the temporary password is changed; temporary passwords expire after 72 hours and cannot access other protected routes'),
      isActive: boolean('Admin DTOs only'),
      createdBy: nullable(str('Admin DTOs only — "public-register", "admin:<id>"…')),
      createdAt: str('ISO date-time'),
    },
    ['id', 'name', 'email', 'role', 'clinicId', 'doctorId', 'phone', 'mustChangePassword', 'createdAt'],
  ),
  Session: obj(
    {
      user: ref('User'),
      accessToken: str('JWT access token — Authorization: Bearer … (15 min by default)'),
      refreshToken: str('Opaque refresh token — single use, rotated on every refresh'),
    },
    ['user', 'accessToken', 'refreshToken'],
  ),
  Tokens: obj({ accessToken: str(), refreshToken: str() }, ['accessToken', 'refreshToken']),
  RegisterInput: obj(
    {
      name: str('2–60 characters'),
      email: str('Valid email, lower-cased by the server'),
      password: str('8–72 characters'),
      phone: nullable(str('8–20 characters')),
    },
    ['name', 'email', 'password'],
  ),
  LoginInput: obj({ email: str(), password: str() }, ['email', 'password']),
  UpdateMyProfileInput: obj(
    {
      name: str('2–60 characters'),
      phone: nullable(str('8–20 characters; null clears the phone number')),
    },
    ['name'],
  ),
  RefreshInput: obj({ refreshToken: str('The refresh token to rotate') }, ['refreshToken']),
  ChangePasswordInput: obj(
    {
      currentPassword: str(),
      newPassword: str('8–72 characters'),
      refreshToken: nullable(str('Optional — keep this device logged in after the change')),
    },
    ['currentPassword', 'newPassword'],
  ),
  ForgotPasswordInput: obj({ email: str() }, ['email']),
  ResetPasswordInput: obj({ token: str('One-time token from the reset link (test env returns it in the 202 body)'), password: str() }, ['token', 'password']),

  // ---- Clinics / doctors ----
  OpeningHoursWindow: obj(
    { weekday: int('0 = Sunday … 6 = Saturday'), open: hhmm('HH:MM'), close: hhmm('HH:MM') },
    ['weekday', 'open', 'close'],
  ),
  ScheduleWindow: obj(
    { weekday: int('0 = Sunday … 6 = Saturday'), start: hhmm('HH:MM'), end: hhmm('HH:MM') },
    ['weekday', 'start', 'end'],
  ),
  Clinic: obj(
    {
      id: id24('Clinic id'),
      name: str(),
      address: str(),
      city: str(),
      phone: nullable(str('Public contact number')),
      timezone: str('IANA timezone, default Africa/Ouagadougou'),
      openingHours: arr(ref('OpeningHoursWindow')),
      avgConsultationMinutesDefault: int(),
      queuePaused: boolean('R12 — true while reception paused the queue'),
      logoUrl: nullable(str('Null until the images flow is used (needs S3 env)')),
      coverUrl: nullable(str()),
    },
    ['id', 'name', 'address', 'city', 'phone', 'timezone', 'openingHours', 'avgConsultationMinutesDefault', 'queuePaused', 'logoUrl', 'coverUrl'],
  ),
  Doctor: obj(
    {
      id: id24('Doctor-profile id'),
      clinicId: id24(),
      userId: nullable(id24('Login account linked to this profile, if any')),
      fullName: str(),
      speciality: str(),
      slotMinutes: int('Slot grid size in minutes'),
      schedule: arr(ref('ScheduleWindow')),
    },
    ['id', 'clinicId', 'userId', 'fullName', 'speciality', 'slotMinutes', 'schedule'],
  ),
  SlotsResponse: obj(
    {
      doctorId: id24(),
      date: day(),
      slotMinutes: int(),
      slots: arr(
        obj(
          { startTime: hhmm(), endTime: hhmm(), available: boolean('False when booked, in the past, or outside the schedule (R7)') },
          ['startTime', 'endTime', 'available'],
        ),
      ),
    },
    ['doctorId', 'date', 'slotMinutes', 'slots'],
  ),

  // ---- Appointments ----
  Appointment: obj(
    {
      id: id24(),
      patientId: id24(),
      doctorId: id24(),
      clinicId: id24(),
      date: day(),
      startTime: hhmm(),
      endTime: hhmm(),
      status: obj({ type: 'string', enum: ['BOOKED', 'CANCELLED', 'DONE', 'NO_SHOW'] }),
      qrUsedAt: nullable(str('Set once the single-use QR has been consumed at the desk (R14)')),
      createdAt: str('ISO date-time'),
    },
    ['id', 'patientId', 'doctorId', 'clinicId', 'date', 'startTime', 'endTime', 'status', 'qrUsedAt'],
  ),
  AppointmentWithDoctor: obj(
    {
      id: id24(),
      patientId: id24(),
      doctorId: id24(),
      clinicId: id24(),
      date: day(),
      startTime: hhmm(),
      endTime: hhmm(),
      status: obj({ type: 'string', enum: ['BOOKED', 'CANCELLED', 'DONE', 'NO_SHOW'] }),
      qrUsedAt: nullable(str()),
      createdAt: str('ISO date-time'),
      doctorName: nullable(str('Doctor full name joined for the patient list')),
    },
    ['id', 'patientId', 'doctorId', 'clinicId', 'date', 'startTime', 'endTime', 'status', 'qrUsedAt', 'doctorName'],
  ),
  QrResponse: obj(
    {
      appointment: ref('Appointment'),
      token: str('Signed 5-minute check-in QR payload — render as QR code for the desk scanner'),
      expiresInMinutes: int(),
    },
    ['appointment', 'token', 'expiresInMinutes'],
  ),
  BookAppointmentInput: obj(
    {
      doctorId: id24(),
      date: day(),
      startTime: hhmm('Must be on the doctor slot grid for that weekday (R7)'),
    },
    ['doctorId', 'date', 'startTime'],
  ),

  // ---- Queue (patient) ----
  PositionPayload: obj(
    {
      ticketId: id24(),
      number: int('Queue number of the day'),
      status: obj({ type: 'string', enum: ['WAITING', 'CALLED'] }),
      position: int('1-based position; 0 means "c\'est à vous" (your turn)'),
      ahead: int('How many patients are still ahead'),
      estimatedWaitMinutes: int('Rounded to 5 minutes; 0 when called'),
      updatedAt: str('ISO date-time'),
    },
    ['ticketId', 'number', 'status', 'position', 'ahead', 'estimatedWaitMinutes', 'updatedAt'],
  ),
  MyTicket: obj(
    {
      id: id24('Ticket id (same value as ticketId)'),
      clinicId: id24(),
      day: day(),
      ticketId: id24(),
      number: int(),
      status: obj({ type: 'string', enum: ['WAITING', 'CALLED'] }),
      position: int(),
      ahead: int(),
      estimatedWaitMinutes: int(),
      updatedAt: str('ISO date-time'),
    },
    ['id', 'clinicId', 'day', 'ticketId', 'number', 'status', 'position', 'ahead', 'estimatedWaitMinutes', 'updatedAt'],
  ),

  // ---- Queue (staff) ----
  StaffTicket: obj(
    {
      id: id24('Ticket id'),
      clinicId: id24(),
      day: day(),
      number: int(),
      status: obj({ type: 'string', enum: ['WAITING', 'CALLED', 'DONE', 'CANCELLED'] }),
      source: obj({ type: 'string', enum: ['APP', 'DESK'] }),
      patientName: nullable(str('App patient name or walk-in name — staff only, never in patient payloads (R4)')),
      doctorName: nullable(str()),
      appointmentId: nullable(id24()),
      calledAt: nullable(str('ISO date-time')),
      recallCount: int('R11 — number of recalls'),
      createdAt: str('ISO date-time'),
    },
    ['id', 'clinicId', 'day', 'number', 'status', 'source', 'patientName', 'doctorName', 'appointmentId', 'calledAt', 'recallCount', 'createdAt'],
  ),
  CallNextResult: obj(
    {
      id: id24(),
      clinicId: id24(),
      day: day(),
      number: int(),
      status: obj({ type: 'string', enum: ['WAITING', 'CALLED', 'DONE', 'CANCELLED'] }),
      source: obj({ type: 'string', enum: ['APP', 'DESK'] }),
      patientName: nullable(str()),
      doctorName: nullable(str()),
      appointmentId: nullable(id24()),
      calledAt: nullable(str('ISO date-time')),
      recallCount: int(),
      createdAt: str('ISO date-time'),
      ticketId: id24('Same ticket id'),
      position: int('0 for the called patient — "your turn"'),
      ahead: int(),
      estimatedWaitMinutes: int(),
      updatedAt: str('ISO date-time'),
    },
    ['id', 'clinicId', 'day', 'number', 'status', 'source', 'patientName', 'doctorName', 'appointmentId', 'calledAt', 'recallCount', 'createdAt', 'ticketId', 'position', 'ahead', 'estimatedWaitMinutes', 'updatedAt'],
  ),
  WalkInInput: obj(
    {
      fullName: str('2–80 characters'),
      phone: nullable(str('8–20 characters; unique among ACTIVE desk tickets (R10)')),
    },
    ['fullName'],
  ),
  CallNextInput: obj({ doctorId: nullable(id24('Optional — assign the called patient to a doctor of this clinic')) }),
  QueuePauseInput: obj(
    {
      paused: boolean('true = pause, false = resume'),
      reason: nullable(str('2–120 characters, shown to patients')),
    },
    ['paused'],
  ),
  QueueStats: obj(
    {
      day: day(),
      waiting: int(),
      inProgress: int(),
      doneToday: int(),
      longestWaitingMinutes: int(),
      avgConsultationMinutes: int(),
    },
    ['day', 'waiting', 'inProgress', 'doneToday', 'longestWaitingMinutes', 'avgConsultationMinutes'],
  ),
  QueueRow: obj(
    {
      id: id24(),
      number: int(),
      status: obj({ type: 'string', enum: ['WAITING', 'CALLED'] }),
      source: obj({ type: 'string', enum: ['APP', 'DESK'] }),
      patientName: str(),
      appointmentId: nullable(id24()),
      doctorId: nullable(id24()),
      createdAt: str('ISO date-time'),
      calledAt: nullable(str('ISO date-time')),
      waitingMinutes: int(),
      recallCount: int(),
    },
    ['id', 'number', 'status', 'source', 'patientName', 'appointmentId', 'doctorId', 'createdAt', 'calledAt', 'waitingMinutes', 'recallCount'],
  ),
  QueueSnapshot: obj(
    {
      day: day(),
      queuePaused: boolean(),
      pausedReason: nullable(str()),
      called: arr(ref('QueueRow')),
      waiting: arr(ref('QueueRow')),
    },
    ['day', 'queuePaused', 'pausedReason', 'called', 'waiting'],
  ),
  DisplayView: obj(
    {
      day: day(),
      queuePaused: boolean(),
      pausedReason: nullable(str()),
      called: arr(
        obj(
          {
            number: int(),
            patientName: nullable(str('Called patient name (explicit R15 waiver)')),
            doctorName: nullable(str('Room label (doctor full name)')),
            recallCount: int(),
            calledAt: str('ISO date-time'),
          },
          ['number', 'patientName', 'doctorName', 'recallCount', 'calledAt'],
        ),
      ),
      waiting: arr(
        obj(
          {
            number: int(),
            patientName: nullable(str('Patient name (explicit R15 waiver)')),
            doctorName: nullable(str('Room label (doctor full name)')),
          },
          ['number', 'patientName', 'doctorName'],
        ),
      ),
      waitingCount: int(),
    },
    ['day', 'queuePaused', 'pausedReason', 'called', 'waiting', 'waitingCount'],
  ),
  DayAppointmentRow: obj(
    {
      id: id24(),
      date: day(),
      startTime: hhmm(),
      endTime: hhmm(),
      status: obj({ type: 'string', enum: ['BOOKED', 'CANCELLED', 'DONE', 'NO_SHOW'] }),
      patientName: str(),
      doctorName: nullable(str()),
      checkedIn: boolean('True once the QR was consumed / appointment checked in (US14)'),
    },
    ['id', 'date', 'startTime', 'endTime', 'status', 'patientName', 'doctorName', 'checkedIn'],
  ),

  // ---- Audit ----
  AuditLog: obj(
    {
      id: id24(),
      action: str('CHECK_IN, CALL_NEXT, DONE, ABSENT, RECALL, REVERT, QUEUE_PAUSE, QUEUE_RESUME, PASSWORD_RESET, SCHEDULE_UPDATED …'),
      userId: nullable(id24()),
      userName: nullable(str('Joined name of the acting staff member')),
      userRole: nullable(str()),
      targetUserId: nullable(id24()),
      ticketId: nullable(id24()),
      clinicId: nullable(id24()),
      meta: nullable(obj({}, [], true)),
      at: str('ISO date-time'),
    },
    ['id', 'action', 'at'],
  ),

  // ---- Doctors ----
  DayItem: obj(
    {
      type: obj({ type: 'string', enum: ['APPOINTMENT', 'TICKET'] }),
      id: id24('Appointment or ticket id'),
      time: nullable(str('HH:MM for appointments, null for queue tickets')),
      number: nullable(int('Queue number for tickets, null for appointments')),
      patientName: str(),
      source: obj({ type: 'string', enum: ['APPOINTMENT', 'QUEUE'] }),
      status: obj({ type: 'string', enum: ['BOOKED', 'WAITING', 'CALLED', 'DONE', 'NO_SHOW', 'ABSENT', 'CANCELLED'] }),
    },
    ['type', 'id', 'time', 'number', 'patientName', 'source', 'status'],
  ),
  DoctorDay: obj(
    {
      day: day(),
      summary: obj({ toSee: int(), seen: int(), absent: int() }, ['toSee', 'seen', 'absent']),
      data: arr(ref('DayItem')),
    },
    ['day', 'summary', 'data'],
  ),
  BulkStatusItem: obj(
    {
      type: obj({ type: 'string', enum: ['APPOINTMENT', 'TICKET'] }),
      id: id24(),
      status: obj({ type: 'string', enum: ['DONE', 'NO_SHOW'] }),
    },
    ['type', 'id', 'status'],
  ),
  BulkStatusInput: obj({ items: arr(ref('BulkStatusItem')) }, ['items']),
  BulkStatusResult: obj(
    {
      batchId: str('Store it to allow the 60 s undo (R24)'),
      updated: int(),
      failed: int(),
      results: arr(
        obj({ id: id24(), type: obj({ type: 'string', enum: ['APPOINTMENT', 'TICKET'] }), ok: boolean(), error: nullable(str()) }, ['id', 'type', 'ok']),
      ),
    },
    ['batchId', 'updated', 'failed', 'results'],
  ),
  HistoryRow: obj(
    {
      date: day(),
      time: nullable(str()),
      number: nullable(int()),
      patientName: str(),
      type: str('APPOINTMENT | QUEUE'),
      status: str('DONE | NO_SHOW'),
      clinicId: id24(),
    },
    ['date', 'time', 'number', 'patientName', 'type', 'status', 'clinicId'],
  ),
  HistorySummary: obj(
    { from: day(), to: day(), seen: int(), noShows: int(), days: int(), avgPerDay: num() },
    ['from', 'to', 'seen', 'noShows', 'days', 'avgPerDay'],
  ),

  // ---- Visits (patient history) ----
  Visit: obj(
    {
      type: obj({ type: 'string', enum: ['APPOINTMENT', 'QUEUE'] }),
      id: id24(),
      date: day(),
      time: nullable(str()),
      clinicName: str(),
      doctorName: nullable(str()),
      status: str('DONE | NO_SHOW — strictly no medical data (US10/R4)'),
    },
    ['type', 'id', 'date', 'time', 'clinicName', 'doctorName', 'status'],
  ),

  // ---- Admin ----
  AdminUser: obj(
    {
      id: id24('User id'),
      name: str(),
      email: str(),
      role: obj({ type: 'string', enum: ['PATIENT', 'RECEPTIONIST', 'DOCTOR', 'ADMIN', 'SUPER_ADMIN'] }),
      clinicId: nullable(id24('Clinic id for staff, null for patients and SUPER_ADMIN')),
      doctorId: nullable(id24('Doctor-profile id when role = DOCTOR')),
      isOwner: boolean('v1.6 R36 — true for the ONE owner administrator of the clinic'),
      isActive: boolean('False = sessions killed immediately (R17)'),
      mustChangePassword: boolean(),
      createdBy: nullable(str()),
      createdAt: str('ISO date-time'),
    },
    ['id', 'name', 'email', 'role', 'clinicId', 'doctorId', 'isOwner', 'isActive', 'mustChangePassword', 'createdBy', 'createdAt'],
  ),
  CreateStaffInput: obj(
    {
      name: str(),
      email: str(),
      role: obj({ type: 'string', enum: ['RECEPTIONIST', 'DOCTOR', 'ADMIN'] }),
      phone: nullable(str()),
      doctor: nullable(
        obj(
          {
            speciality: str('2–80 characters'),
            slotMinutes: int('5–120, default 20'),
            schedule: arr(ref('ScheduleWindow')),
          },
          ['speciality', 'slotMinutes', 'schedule'],
        ),
      ),
    },
    ['name', 'email', 'role'],
  ),
  CreateStaffResult: obj(
    {
      user: ref('AdminUser'),
      temporaryPassword: str('Shown exactly once; expires after 72 hours and must be changed before protected API access (R19)'),
    },
    ['user', 'temporaryPassword'],
  ),
  CreateStaffInvitationInput: obj(
    {
      email: str('Must match the email on the patient account that accepts the invitation'),
      role: obj({ type: 'string', enum: ['RECEPTIONIST', 'DOCTOR'] }),
      doctor: obj(
        {
          speciality: str(),
          slotMinutes: { ...int(), minimum: 5, maximum: 120, default: 20 },
          schedule: arr(ref('ScheduleWindow')),
        },
        ['speciality'],
      ),
    },
    ['email', 'role'],
  ),
  StaffInvitation: obj(
    {
      email: str(),
      role: obj({ type: 'string', enum: ['RECEPTIONIST', 'DOCTOR'] }),
      token: str('Raw single-use token; returned only on creation'),
      expiresAt: str('ISO date-time'),
    },
    ['email', 'role', 'token', 'expiresAt'],
  ),
  AcceptStaffInvitationInput: obj(
    { token: str('Raw single-use invitation token') },
    ['token'],
  ),
  StaffInvitationAccepted: obj(
    { user: ref('User') },
    ['user'],
  ),
  UpdateUserInput: obj(
    {
      name: nullable(str()),
      isActive: nullable(boolean('false deactivates the account and kills its sessions (R17). Protected: self (R18), the owner (R36), the last active admin of the clinic (R37).')),
    },
  ),
  CreateDoctorInput: obj(
    {
      fullName: str(),
      speciality: str(),
      slotMinutes: nullable(int('5–120, default 20')),
      schedule: nullable(arr(ref('ScheduleWindow'))),
    },
    ['fullName', 'speciality'],
  ),
  UpdateScheduleInput: obj(
    {
      schedule: arr(ref('ScheduleWindow'), 'Overlapping windows on the same weekday are rejected (422)'),
      slotMinutes: nullable(int()),
    },
    ['schedule'],
  ),
  UploadUrlResult: obj(
    {
      uploadUrl: str('Presigned PUT URL — the app PUTs the raw image bytes there (300 s)'),
      key: str('Pass it back to /confirm'),
      expiresIn: int('Seconds'),
      publicUrl: str('Final public URL of the image'),
    },
    ['uploadUrl', 'key', 'expiresIn', 'publicUrl'],
  ),
  UploadUrlInput: obj(
    {
      kind: obj({ type: 'string', enum: ['LOGO', 'COVER'] }),
      contentType: obj({ type: 'string', enum: ['image/jpeg', 'image/png', 'image/webp'] }),
      sizeBytes: int('Server-checked against the per-kind limit (422 when too large)'),
    },
    ['kind', 'contentType', 'sizeBytes'],
  ),
  ConfirmUploadInput: obj({ kind: obj({ type: 'string', enum: ['LOGO', 'COVER'] }), key: str('Key returned by /upload-url') }, ['kind', 'key']),
  AdminStats: obj(
    {
      clinic: obj({ status: str('ACTIVE'), queuePaused: boolean('R12') }, ['status', 'queuePaused']),
      doctors: int('Doctor profiles of MY clinic'),
      staff: int('RECEPTIONIST + ADMIN accounts of MY clinic'),
      patientsToday: int('Distinct patients seen today (tickets + appointments), walk-ins included'),
    },
    ['clinic', 'doctors', 'staff', 'patientsToday'],
  ),

  // ---- v1.6 multi-clinic (section 27) ----
  AdminClinic: obj(
    {
      id: id24(),
      name: str(),
      address: str(),
      city: str(),
      phone: nullable(str()),
      timezone: str(),
      openingHours: arr(ref('OpeningHoursWindow')),
      avgConsultationMinutesDefault: int(),
      queuePaused: boolean(),
      code: str('6 characters, no 0/O/1/I — IMMUTABLE (R33)'),
      status: obj({ type: 'string', enum: ['PENDING', 'ACTIVE', 'SUSPENDED'] }),
      isListed: boolean('US57 — visible in the public list'),
      createdVia: obj({ type: 'string', enum: ['SELF', 'PLATFORM'] }),
      ownerId: id24('The owner administrator (R36)'),
      logoUrl: nullable(str()),
      coverUrl: nullable(str()),
    },
    ['id', 'name', 'address', 'city', 'phone', 'timezone', 'openingHours', 'avgConsultationMinutesDefault', 'queuePaused', 'code', 'status', 'isListed', 'createdVia', 'ownerId', 'logoUrl', 'coverUrl'],
  ),
  UpdateClinicInput: obj(
    {
      name: nullable(str()),
      address: nullable(str()),
      city: nullable(str()),
      phone: nullable(str()),
      timezone: nullable(str('IANA name')),
      openingHours: nullable(arr(ref('OpeningHoursWindow'))),
      avgConsultationMinutesDefault: nullable(int('1–240')),
      isListed: nullable(boolean('US57 — code, status and owner are NEVER accepted here')),
    },
  ),
  TransferOwnershipInput: obj(
    {
      password: str('The CURRENT owner re-enters their password (R36)'),
      targetUserId: id24('Another ACTIVE ADMIN of the SAME clinic'),
    },
    ['password', 'targetUserId'],
  ),
  OnboardClinicInput: obj(
    {
      clinic: obj(
        {
          name: str(),
          city: str(),
          address: str(),
          phone: nullable(str()),
          timezone: nullable(str('Default Africa/Ouagadougou')),
        },
        ['name', 'city', 'address'],
      ),
      admin: obj(
        {
          name: str(),
          email: str(),
          password: str('8 characters minimum'),
          confirmPassword: str('Must equal password (422 otherwise)'),
        },
        ['name', 'email', 'password', 'confirmPassword'],
      ),
    },
    ['clinic', 'admin'],
  ),
  OnboardClinicResult: obj(
    {
      clinic: obj(
        { id: id24(), name: str(), city: str(), code: str('Share it with patients and staff (R33)'), status: obj({ type: 'string', enum: ['PENDING', 'ACTIVE'] }) },
        ['id', 'name', 'city', 'code', 'status'],
      ),
      admin: obj({ id: id24(), name: str(), email: str() }, ['id', 'name', 'email']),
    },
    ['clinic', 'admin'],
  ),
  PlatformClinic: obj(
    {
      id: id24(),
      name: str(),
      city: str(),
      address: str(),
      phone: nullable(str()),
      code: str(),
      status: obj({ type: 'string', enum: ['PENDING', 'ACTIVE', 'SUSPENDED'] }),
      statusReason: nullable(str('Suspension reason when SUSPENDED (R34)')),
      isListed: boolean(),
      createdVia: obj({ type: 'string', enum: ['SELF', 'PLATFORM'] }),
      approvedAt: nullable(str('ISO date-time')),
      suspendedAt: nullable(str('ISO date-time')),
      createdAt: str('ISO date-time'),
      owner: nullable(obj({ id: id24(), name: str(), email: str() }, ['id', 'name', 'email'])),
    },
    ['id', 'name', 'city', 'address', 'phone', 'code', 'status', 'statusReason', 'isListed', 'createdVia', 'approvedAt', 'suspendedAt', 'createdAt', 'owner'],
  ),
  PlatformClinicDetail: obj(
    {
      id: id24(),
      name: str(),
      city: str(),
      address: str(),
      phone: nullable(str()),
      code: str(),
      status: obj({ type: 'string', enum: ['PENDING', 'ACTIVE', 'SUSPENDED'] }),
      statusReason: nullable(str()),
      isListed: boolean(),
      createdVia: obj({ type: 'string', enum: ['SELF', 'PLATFORM'] }),
      approvedAt: nullable(str()),
      suspendedAt: nullable(str()),
      createdAt: str('ISO date-time'),
      owner: nullable(obj({ id: id24(), name: str(), email: str() }, ['id', 'name', 'email'])),
      counters: obj({ doctors: int(), staff: int() }, ['doctors', 'staff']),
    },
    ['id', 'name', 'city', 'address', 'phone', 'code', 'status', 'statusReason', 'isListed', 'createdVia', 'approvedAt', 'suspendedAt', 'createdAt', 'owner', 'counters'],
  ),
  PlatformStats: obj(
    {
      clinics: obj({ active: int(), pending: int(), suspended: int(), total: int() }, ['active', 'pending', 'suspended', 'total']),
      latestPending: arr(
        obj(
          { id: id24(), name: str(), city: str(), code: str(), createdAt: str('ISO date-time'), owner: nullable(obj({ id: id24(), name: str(), email: str() }, ['id', 'name', 'email'])) },
          ['id', 'name', 'city', 'code', 'createdAt', 'owner'],
        ),
        'The five latest PENDING registration requests (27.4)',
      ),
    },
    ['clinics', 'latestPending'],
  ),
  PlatformCreateClinicInput: obj(
    {
      clinic: obj(
        {
          name: str(),
          city: str(),
          address: str(),
          phone: nullable(str()),
          timezone: nullable(str()),
          openingHours: nullable(arr(ref('OpeningHoursWindow'))),
          avgConsultationMinutesDefault: nullable(int()),
        },
        ['name', 'city', 'address'],
      ),
      admin: obj({ name: str(), email: str() }, ['name', 'email']),
    },
    ['clinic', 'admin'],
  ),
  PlatformCreateClinicResult: obj(
    {
      clinic: ref('PlatformClinic'),
      admin: obj({ id: id24(), name: str(), email: str() }, ['id', 'name', 'email']),
      temporaryPassword: str('Shown exactly once; expires after 72 hours and must be changed before protected API access (R19)'),
    },
    ['clinic', 'admin', 'temporaryPassword'],
  ),
  SuspendClinicInput: obj({ reason: str('Mandatory (R34), 3–200 characters') }, ['reason']),
  SuspendClinicResult: obj(
    { id: id24(), status: obj({ type: 'string', enum: ['SUSPENDED'] }), statusReason: str() },
    ['id', 'status', 'statusReason'],
  ),
  PlatformAuditLog: obj(
    {
      id: id24(),
      action: str('CLINIC_CREATED | CLINIC_APPROVED | CLINIC_SUSPENDED | CLINIC_REACTIVATED'),
      at: str('ISO date-time'),
      by: nullable(obj({ name: str(), role: str() }, ['name', 'role'])),
      meta: nullable(obj({}, [], true)),
    },
    ['id', 'action', 'at', 'by', 'meta'],
  ),
};
