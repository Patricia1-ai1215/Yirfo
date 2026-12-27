import { createHash, randomUUID } from 'node:crypto';
import type { Request, Response } from 'express';
import { SignJWT, jwtVerify } from 'jose';

import { env } from '../../config/env.js';
import { now, zonedDay } from '../../shared/clock.js';
import { AppError, ErrorCode } from '../../shared/errors.js';
import { Doctor } from '../doctors/doctor.model.js';
import { Clinic } from '../clinics/clinic.model.js';
import { User } from '../auth/user.model.js';
import { QueueTicket } from '../tickets/queue-ticket.model.js';

/**
 * Waiting-room display service (dedicated module / microservice boundary).
 *
 * - Own bearer token (scope: display, 30d) minted by receptionist/admin,
 *   NEVER a user session.
 * - Own SSE channel `GET /clinics/:id/display/stream`, pushed by the queue
 *   broadcasting layer on EVERY mutation (callNext, done, absent, recall,
 *   revert, pause, check-in, walk-in).
 * - Explicit client-authorized waiver of SRS R15: the payload includes the
 *   called patient's name so the TV screen and the voice announcement speak
 *   and display the same information ("<name> est appelé à la salle <room>").
 *   No phone, email or other personal field is ever exposed.
 */

export interface DisplayCall {
  number: number;
  patientName: string | null;
  doctorName: string | null;
  recallCount: number;
  calledAt: string;
}

export interface DisplayWaiting {
  number: number;
  patientName: string | null;
  doctorName: string | null;
}

export interface DisplaySnapshot {
  day: string;
  queuePaused: boolean;
  pausedReason: string | null;
  called: DisplayCall[];
  waiting: DisplayWaiting[];
  waitingCount: number;
}

interface DisplayClient {
  id: string;
  clinicId: string;
  day: string;
  res: Response;
  heartbeat: NodeJS.Timeout;
}

const clients = new Map<string, DisplayClient>();
const HEARTBEAT_MS = 15_000;

function displaySecret(): Uint8Array {
  // Dedicated derived secret — display tokens never authenticate as users.
  return createHash('sha256').update(`${env.JWT_ACCESS_SECRET}:display`).digest();
}

/** Mints a long-lived screen token (30 days) for the waiting-room display. */
export async function signDisplayToken(clinicId: string): Promise<{ token: string }> {
  const token = await new SignJWT({ scope: 'display', cid: clinicId })
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt()
    .setExpirationTime('30d')
    .sign(displaySecret());
  return { token };
}

export async function verifyDisplayToken(clinicId: string, token: string): Promise<void> {
  try {
    const { payload } = await jwtVerify(token, displaySecret());
    if (payload.scope !== 'display' || payload.cid !== clinicId) {
      throw new Error('scope/clinic mismatch');
    }
  } catch {
    throw new AppError(401, ErrorCode.INVALID_QR, 'Invalid display token');
  }
}

export async function extractDisplayToken(req: Request, clinicId: string): Promise<void> {
  const [scheme, token] = (req.headers.authorization ?? '').split(' ');
  if (scheme !== 'Bearer' || !token) {
    throw new AppError(401, ErrorCode.UNAUTHORIZED, 'Display token required');
  }
  await verifyDisplayToken(clinicId, token);
}

/** Builds the current waiting-room display state from CALLED tickets only. */
export async function displayView(clinicId: string): Promise<DisplaySnapshot> {
  const clinic = await loadClinic(clinicId);
  const day = zonedDay(now(), clinic.timezone);
  const [called, waiting] = await Promise.all([
    QueueTicket.find({ clinicId, day, status: 'CALLED' }).sort({ calledAt: -1 }).limit(10).lean(),
    QueueTicket.find({ clinicId, day, status: 'WAITING' }).sort({ number: 1 }).limit(10).lean(),
  ]);

  const allTickets = [...called, ...waiting];
  const patientIds = [...new Set(allTickets.map((t) => t.patientId?.toString()).filter(Boolean))] as string[];
  const doctorIds = [...new Set(allTickets.map((t) => t.doctorId?.toString()).filter(Boolean))] as string[];
  const [patients, doctors] = await Promise.all([
    patientIds.length
      ? User.find({ _id: { $in: patientIds } }).select({ name: 1 }).lean()
      : Promise.resolve([]),
    doctorIds.length
      ? Doctor.find({ _id: { $in: doctorIds } }).select({ fullName: 1 }).lean()
      : Promise.resolve([]),
  ]);
  const patientNames = new Map(patients.map((p) => [p._id.toString(), p.name]));
  const doctorNames = new Map(doctors.map((d) => [d._id.toString(), d.fullName]));

  return {
    day,
    queuePaused: clinic.queuePaused,
    pausedReason: clinic.queuePaused ? clinic.pausedReason ?? null : null,
    called: called.map((t) => ({
      number: t.number,
      patientName: t.patientId
        ? patientNames.get(t.patientId.toString()) ?? null
        : t.walkInName ?? null,
      doctorName: t.doctorId ? doctorNames.get(t.doctorId.toString()) ?? null : null,
      recallCount: t.recallCount ?? 0,
      calledAt: (t.calledAt ?? t.createdAt ?? now()).toISOString(),
    })),
    waiting: waiting.map((t) => ({
      number: t.number,
      patientName: t.patientId
        ? patientNames.get(t.patientId.toString()) ?? null
        : t.walkInName ?? null,
      doctorName: t.doctorId ? doctorNames.get(t.doctorId.toString()) ?? null : null,
    })),
    waitingCount: waiting.length,
  };
}

function closeClient(id: string): void {
  const client = clients.get(id);
  if (!client) return;
  clients.delete(id);
  clearInterval(client.heartbeat);
  try {
    client.res.end();
  } catch {
    // already closed
  }
}

/** Opens the dedicated display SSE channel (authenticated by display token). */
export function openDisplayStream(req: Request, res: Response, clinicId: string): void {
  res.writeHead(200, {
    'Content-Type': 'text/event-stream; charset=utf-8',
    'Cache-Control': 'no-cache, no-transform',
    Connection: 'keep-alive',
    'X-Accel-Buffering': 'no',
  });
  res.flushHeaders?.();
  // Initial keepalive so proxies/buffers don't close an "idle" SSE response.
  res.write(': connected\n\n');

  // One live connection per display (clinic): replace the previous one.
  for (const existing of clients.values()) {
    if (existing.clinicId === clinicId) closeClient(existing.id);
  }

  const id = randomUUID();
  const heartbeat = setInterval(() => {
    try {
      res.write(': heartbeat\n\n');
    } catch {
      closeClient(id);
    }
  }, HEARTBEAT_MS);
  heartbeat.unref();

  // The snapshot day is refreshed on every broadcast; initial day is unknown
  // until the first displayView, so subscribe with a wildcard day.
  clients.set(id, { id, clinicId, day: '*', res, heartbeat });
  req.on('close', () => closeClient(id));

  void displayView(clinicId)
    .then((snapshot) => {
      const client = clients.get(id);
      if (!client) return;
      client.day = snapshot.day;
      res.write(`event: display\ndata: ${JSON.stringify(snapshot)}\n\n`);
    })
    .catch(() => closeClient(id));
}

/** Pushes a fresh display snapshot to every TV connected to this clinic. */
export async function broadcastDisplay(clinicId: string, day: string): Promise<void> {
  const targets = [...clients.values()].filter(
    (c) => c.clinicId === clinicId && (c.day === day || c.day === '*'),
  );
  if (targets.length === 0) return;

  let snapshot: DisplaySnapshot;
  try {
    snapshot = await displayView(clinicId);
  } catch {
    return;
  }
  const payload = `event: display\ndata: ${JSON.stringify(snapshot)}\n\n`;
  for (const client of targets) {
    try {
      client.day = snapshot.day;
      client.res.write(payload);
    } catch {
      closeClient(client.id);
    }
  }
}

/** Test helper: closes all display SSE connections. */
export function closeAllDisplayStreams(): void {
  for (const id of [...clients.keys()]) closeClient(id);
}

async function loadClinic(clinicId: string) {
  const clinic = await Clinic.findById(clinicId).lean();
  if (!clinic) throw new AppError(404, ErrorCode.NOT_FOUND, 'Clinic not found');
  return clinic;
}
