# Yirfo HealthQueue — Audit (Step 1)

Audit date: 2026-12-12. No code was changed for this audit.

**Sources of truth**

| Source | Location used | Notes |
|---|---|---|
| SRS (behavior) | `Cahier des charges – YirfoHealthQueue v1.6 (complet).pdf` (local project root, 48 pages) | Sections cited as "SRS §n". v1.5 copy in `docs/cahier-des-charges-v1.5.pdf` on `deploy/api-v1.0.1` is older; v1.6 adds §27 (multi-clinic, SUPER_ADMIN). |
| Stitch (visuals) | `app/stitch_yirfohealthqueue_design_system/` (local project) | 58 screens × light/dark = 116 `code.html` exports + `yirfohealthqueue_design_system.md`. |
| Flutter app | `app/lib/` (local project, ~22.9k Dart lines) | **Not in this GitHub repo yet** (see "Blocking items"). |
| Backend | `backend/` (local project) and live `GET /api/openapi.json` (version `1.6.0`) | Live OpenAPI used as the contract reference. |
| Live app | https://luminous-sprinkles-cd85f2.netlify.app | Release build, `main.dart.js` ~4.1 MB. |
| Live API | https://yirfohealthqueue.onrender.com/api/v1 | Render free tier. |

Status legend used in the requirement tables: **Done** = implemented end to end in the app against an existing backend route; **Partial** = implemented but incomplete, or differs from the SRS/Stitch; **Missing** = not implemented in the app. Statuses are from code reading and live API probes; they will be re-checked in Step 4.

---

## 0. Blocking items (need Patricia)

1. **Flutter source and Stitch exports are not in GitHub.** `main` has only a README; `deploy/api-v1.0.1` has `app/README.md` only. The app that is live exists only in the local folder `C:\Users\yirfo\Desktop\yirfo-healthqueue` (branch `docs/openapi`, many uncommitted changes). Steps 2–3 need it pushed (suggested: commit the local `app/` + `backend/` changes to a branch such as `flutter-source`, then Step 2 branches from it).
2. **No working live login.** Every seeded demo account (`super@`, `admin@`, `patient@`, `reception.centre@`, `kabore@yirfo.bf`) returns `401 INVALID_CREDENTIALS` on the live API, so Atlas was not seeded with demo data. The real super-admin password is not in the project folder. Per-role live flows could not be reproduced (see §3).
3. **Devin has no write access to `Patricia1-ai1215/Yirfo`** (push returns 403), so this branch cannot be pushed until the Devin GitHub app is installed on that account with access to `Yirfo`.

---

## 1. Live deployment checks

All requests were sent from the VM with `curl`, using `Origin: https://luminous-sprinkles-cd85f2.netlify.app` where relevant.

| # | Check | Exact request | Status / response | Verdict |
|---|---|---|---|---|
| L1 | Netlify root | `GET https://luminous-sprinkles-cd85f2.netlify.app/` | `200` | OK |
| L2 | SPA deep links (`_redirects` rule) | `GET /login`, `GET /screens/sa4` | `200`, `200` (index.html served) | OK — the `/* /index.html 200` rule is in place |
| L3 | `API_BASE_URL` baked in the build | `grep` in live `main.dart.js` | contains `https://yirfohealthqueue.onrender.com/api/v1` | OK |
| L4 | CORS preflight | `OPTIONS /api/v1/auth/login` with `Access-Control-Request-Method: POST`, `Access-Control-Request-Headers: content-type,authorization` | `204`, `access-control-allow-origin: https://luminous-sprinkles-cd85f2.netlify.app`, methods `GET,HEAD,PUT,PATCH,POST,DELETE`, headers `content-type,authorization` | OK |
| L5 | Cold start | first request after idle | answered after **≈57 s**; following requests < 0.5 s | **Root cause of long spinners** (see B1) |
| L6 | Health | `GET https://yirfohealthqueue.onrender.com/health` | `200` | OK (`/api/v1/health` does not exist → `404`, expected) |
| L7 | Atlas seed | `POST /api/v1/auth/login` `{"email":"<seed email>","password":"<seed password>"}` for super admin, admin, patient, receptionist, doctor | `401 {"error":{"code":"INVALID_CREDENTIALS",...}}` for all 5 | **Atlas not seeded** — no demo accounts |
| L8 | Invalid login | `POST /api/v1/auth/login` `{"email":"nobody@example.com","password":"wrongpass123"}` | `401 INVALID_CREDENTIALS` | OK (envelope `error.code/message/requestId`) |
| L9 | Clinic creation without token | `POST /api/v1/platform/clinics` | `401 {"error":{"code":"UNAUTHORIZED","message":"Authentication required"}}` | OK (route exists, guarded) |
| L10 | Clinic logo upload route used by the app | `POST /api/v1/platform/clinics/{id}/images/upload-url` | not in live OpenAPI 1.6.0; backend only has `/admin/clinics/:id/images/*` | **Broken** (see B2) |
| L11 | OpenAPI | `GET /api/openapi.json` | `200`, `info.version = 1.6.0` | Used for §4 |

**Deployed-only vs local:** the only deployed-only causes found are **cold starts (L5)** and **missing Atlas data (L7)**. `API_BASE_URL`, CORS and the redirect rule are correct. Nothing to change in `CORS_ORIGINS`.

---

## 2. Bugs found (reproducible from code + live API)

| ID | Bug | Evidence | SRS | Impact |
|---|---|---|---|---|
| B1 | **Requests time out during Render cold start.** `ApiClient` uses `connectTimeout: 10s`, `receiveTimeout: 15s` (`app/lib/core/network/api_client.dart`); the first request takes ≈57 s (L5). The splash (`AuthBloc` → `GET /auth/me`) and the first login/listing call fail with `NETWORK_ERROR` "Connexion impossible…" or keep spinning; there is no "server is waking up" state and no automatic retry. | L5, `api_client.dart` lines 11–12, 83–84 | §12 (performance/availability), §20/§25 (four states per screen) | Long spinners, then error, on first use |
| B2 | **Super admin "Créer une clinique" with a photo calls routes that do not exist.** `PlatformRemoteDataSource.uploadClinicLogo` posts to `/platform/clinics/{id}/images/upload-url` and `/images/confirm`. Live API has no such route (L10) → `404` after the clinic is already created. The clinic itself (`POST /platform/clinics`) is sent with the correct payload `{clinic:{name,city,address,phone?,timezone,openingHours,avgConsultationMinutesDefault}, admin:{name,email}}`. | `platform_remote_data_source.dart`, live OpenAPI | §27.4, §26 | Clinic appears to fail / ends in error when a photo is added. Stitch SA4 has "Photo de la clinique", but the SRS §26 only defines images for the clinic ADMIN (`/admin/clinics/me/images/*`). **Decision:** no backend change; photo upload moves to the ADMIN flow (A5, §26) in Step 3. |
| B3 | **Clinic creation could not be verified live** (no valid super-admin login, L7). Other likely causes of the reported failure, to confirm once logged in: `409 EMAIL_TAKEN` if the admin email already exists; `422 VALIDATION_ERROR` if phone < 8 chars or name/city/address < 2 chars; `403 FORBIDDEN` if the logged-in account is not `SUPER_ADMIN`. | platform.schema.ts | §27.4, R32 | — |
| B4 | **Receptionist cannot finish, mark absent, recall or undo a call.** The app never calls `POST /tickets/:id/done`, `/absent`, `/recall`, `/revert` (all exist on the live API). | §4 table | §21.2, US13, US23, R11 | Queue cannot progress from the app |
| B5 | **No "Inscrire ma clinique" entry on the login screen.** `auth_pages.dart` login has "Mot de passe oublié ?" and "Créer un compte patient" only. | Stitch 2 shows "Inscrire ma clinique" | §27.2, US48 | Clinic onboarding (M1) only reachable by URL |
| B6 | **Patient history uses appointments, not visits.** P13 dispatches `MyAppointmentsRequested`; `GET /patients/me/visits` is never called. | `patient_appointment_screens.dart` | §4 US10, §7 | History incomplete (walk-in tickets missing) |
| B7 | **Waiting-room TV screen (R5) is static.** `GET /clinics/:id/display` and `POST /clinics/:id/display/token` are never called. | §4 table | §21.2, US28, R15 | Option not functional |
| B8 | **No live updates for receptionist queue.** `GET /clinics/:id/queue/stream` (SSE) is not used; queue only reloads on demand. Patient ticket uses SSE with 5 s polling fallback (OK). | §4 table | §9, §21.1 | Queue not "en direct" |
| B9 | **Generic placeholder screens with sample data are still compiled into release.** `screen_page.dart` falls back to `_OverviewContent/_ListContent/_StatusContent…` with hardcoded values ("Visites 3", "En attente 08", "Cliniques 12"); system screens S1–S6 use these placeholders. | `screen_page.dart` lines 260–300, live `main.dart.js` contains "Visites" | §20, §25 | "Messy" UI, fake numbers possible |
| B10 | **Theme does not use Stitch typography.** No `fontFamily` anywhere (Roboto/system instead of **Inter**); text scale differs from the design system (e.g. body-lg 16 px → app 14 px, headline-lg 28 px → app 24 px, title-lg 18 px → app 17 px). Colors match the token file. 40 hardcoded style values remain in feature widgets (reception, clinics, platform, admin, appointments). | `app_theme.dart`, `yirfohealthqueue_design_system.md` | §20 | Visual mismatch on every screen |

---

## 3. Per-role live reproduction

| Role | Login (live) | Flows tested live | Result |
|---|---|---|---|
| SUPER_ADMIN | Seed account → `401 INVALID_CREDENTIALS`; real password not available | none | **Blocked** — need the real super-admin login (or a new one created with `npm run create-super-admin -- <email> <name>` on Render, which prints a temporary password) |
| ADMIN | `401 INVALID_CREDENTIALS` | none | **Blocked** — no clinic/admin exists in Atlas |
| RECEPTIONIST | `401 INVALID_CREDENTIALS` | none | **Blocked** |
| DOCTOR | `401 INVALID_CREDENTIALS` | none | **Blocked** |
| PATIENT | `401 INVALID_CREDENTIALS` | none (self-registration would create real data in Atlas; not done without your OK) | **Blocked** |

Do **not** run `npm run seed` on Atlas: it deletes every collection before inserting demo data.

---

## 4. App ↔ backend contract check

The app makes 57 distinct calls (`app/lib/features/*/data/datasources`). All use `AppConfig.apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3000/api/v1')` ✔ (Step 3 requirement already met). Errors are mapped from the backend envelope `{error:{code,message,details[]}}` by `failure_mapper.dart`, including per-field `details` ✔. A `401` triggers one token refresh via `POST /auth/refresh` with rotation ✔.

**App calls that do not exist on the live API**

| Method | Path | Feature | Live result |
|---|---|---|---|
| POST | `/platform/clinics/{id}/images/upload-url` | Platform (SA4) | 404 (B2) |
| POST | `/platform/clinics/{id}/images/confirm` | Platform (SA4) | 404 (B2) |

(`GET/PATCH /admin/clinics/me` match the live `/admin/clinics/{id}` route with `id = me`, per R31 — OK.)

**Live routes required by the SRS that the app never calls**

| Method | Path | SRS | Missing feature |
|---|---|---|---|
| POST | `/tickets/{id}/done` · `/absent` · `/recall` · `/revert` | §7, §21.2, R11 | Receptionist ticket actions (B4) |
| GET | `/clinics/{id}/queue/stream` | §9, §21 | Live queue (B8) |
| GET / POST | `/clinics/{id}/display`, `/clinics/{id}/display/token` | §21.2, R15 | TV screen (B7) |
| GET | `/patients/me/visits` | §7, US10 | Patient history (B6) |
| POST | `/admin/clinics/me/transfer-ownership` | §27.3, R36, US56 | Ownership transfer |
| POST | `/admin/users/{id}/reset-password` | §23, R19 | Admin resets a staff password |
| POST | `/admin/clinics/me/doctors` | §7 | Add doctor profile to an existing account |
| POST / DELETE | `/admin/clinics/me/images/upload-url`, `/confirm`, `/images/{kind}` | §26, US44–US47 | Clinic logo/cover by ADMIN |
| GET | `/clinics/{id}/audit-logs` | §21 R13 | (reception audit — optional in UI) |
| PATCH | `/appointments/{id}/status` | §7, US16 | Doctor uses the batch route `PATCH /doctors/me/today/status` instead — acceptable |

---

## 5. Roles and multi-clinic rules (SRS §2, §27)

| Role | Scope | Created by | Home screen in app |
|---|---|---|---|
| PATIENT | Global account; data isolated per clinic | Public registration (`POST /auth/register`) | P1 |
| RECEPTIONIST | One clinic: queue, arrivals, walk-ins, pause | Clinic ADMIN (temporary password or invitation) | R1 |
| DOCTOR | One clinic; sees only own patients/day/history | Clinic ADMIN | D1 |
| ADMIN | One clinic: staff, doctors, schedules, hours, images, audit, clinic profile. First admin = owner (`isOwner`) | Clinic onboarding (`POST /onboarding/clinics`), SUPER_ADMIN (`POST /platform/clinics`), or invitation by owner | A1 |
| SUPER_ADMIN | Platform only: validate, suspend (reason), reactivate, create clinics; **no patient data** | `npm run create-super-admin` only (R39) | SA1 |

Multi-clinic rules: R31 clinicId from token/DB only (never body/URL; `/admin/clinics/:id` must equal own clinic or `me`, else 404) · R32 atomic onboarding (clinic + first admin, 409 email taken, 5/hour/IP) · R33 6-char unambiguous immutable code; unknown or non-active code → same 404 · R34 PENDING→ACTIVE, ACTIVE↔SUSPENDED, SUPER_ADMIN only, reason required, invalid → 409 · R35 non-active clinic: staff get `403 CLINIC_NOT_ACTIVE` on login/refresh/every request, patients 403 on new ticket/appointment, clinic hidden from list · R36 single owner, protected, only owner creates ADMIN, transfer with password · R37 last active admin cannot be deactivated (409) · R38 SUPER_ADMIN never reads patient data · R39 SUPER_ADMIN by script only · R40 audit logs carry clinicId.

App: router sends each role to its home and blocks other roles' screens (`_canOpenScreen`) ✔; `mustChangePassword` forces `/change-password` ✔; clinic status screen M3 exists ✔; `CLINIC_NOT_ACTIVE` message mapped ✔. Server-side rules R31–R40 are backend responsibilities (not re-tested here).

---

## 6. Screen-by-screen audit (Stitch ↔ Flutter)

"Stitch copy" = share of Stitch light-mode text labels (excluding sample names/dates where obvious) found in the Dart source; "Icons" = share of Stitch Material Symbols with a Flutter `Icons.*` equivalent used. All screens share B10 (typography) and need dark-mode comparison in Step 2.

| Screen/Feature | Expected (SRS section + Stitch screen) | Current state | Gap |
|---|---|---|---|
| Splash | §20, §23 · Stitch `1._splash` | `SplashPage` logo + "YirfoHqueue" + spinner. Copy 0/3 | Wordmark "Yirfo"+"HealthQueue" and "Vérification de la session…" missing; no cold-start message/retry (B1) — **Partial** |
| Login | §23, §27.2 · Stitch `2._connexion` | `LoginPage` email/password, forgot, create patient account. Copy 7/14 | No "Inscrire ma clinique" (B5); no lock-out banner ("Trop de tentatives… 15 minutes"); missing subtitle and "Connexion sécurisée" footer — **Partial** |
| Patient registration | §23 US31 · `3._inscription_patient` | `RegisterPage`. Copy 8/11 | "Déjà inscrit ?" link, inline "Cet email est déjà utilisé" — **Partial** |
| Forgot password | §23 US36 · `4._mot_de_passe_oubli` | `ForgotPasswordPage`. Copy 5/8 | Success state "Un lien vous a été envoyé…" missing; backend has no email provider configured — **Partial** |
| Reset password | §23 · `5._r_initialisation` | `ResetPasswordPage` (token from URL). Copy 6/8 | Helper text — **Partial** |
| Temporary password | §23 R19, US35 · `6._mot_de_passe_temporaire` | `ChangePasswordPage`, forced by router. Copy 4/8 | "Mot de passe temporaire détecté", strength meter — **Partial** |
| Session expired | §23 · `7._session_expir_e` | `SessionExpiredPage`. Copy 2/2 | Visual only — **Done (visual check pending)** |
| Admin overview | §23, §27.3 · `a1` | `AdminScreens('a1')`, `GET /admin/stats`. Copy 9/25 | Clinic name + code card, "Réceptionnistes", "Tickets du jour", recent audit block — **Partial** |
| Admin staff | §23 US32, §27.3 US52/US56 · `a2` | Staff list, activate/deactivate. Copy 11/28 | "Inviter un administrateur" (owner only), "Propriétaire" badge, "Transférer la propriété" (⋮) missing — **Partial** |
| Create account | §23 US32, R19 · `a3` | Create staff + one-time temp password. Copy 11/21 | Specialty chips, success card layout — **Partial** |
| Deactivate account | §23 R17/R18/R37 · `a4` | Confirmation dialog. Copy 2/4 | Dialog title, last-admin message (409 LAST_ADMIN mapped) — **Partial** |
| My clinic | §26, §27.3 US44/US49/US57 · `a5` | Clinic profile edit, code. Copy 12/19 | Logo/cover upload (routes unused), opening hours editor, QR share sheet, "Visible dans la liste" toggle to verify — **Partial** |
| Doctors & schedule | §23 US33 · `a6` | `PUT /admin/doctors/:id/schedule`. Copy 18/43 | "Semaine type", "Calendrier & congés" sections — **Partial** |
| Audit log | §23 US34, R40 · `a7` | `GET /admin/audit-logs`. Copy 9/34 | Grouping by day, category filters — **Partial** |
| Admin settings | §20 · `a8` | Generic settings. Copy 12/22 | "Apparence & Langue", "Compte & Sécurité", audit alerts — **Partial** |
| Doctor day list | §24 US15/US37 · `d1` | `GET /doctors/me/today`. Copy 10/24 | Counters "À voir/Vus/Absents", "Sélectionner" entry — **Partial** |
| Doctor patient detail | §24 US16 · `d2` | Bottom sheet/detail. Copy 4/12 | "Marquer réalisé/absent" buttons, room — **Partial** |
| Doctor day finished | §24 · `d3` | Copy 6/12 | "Journée terminée, N patients vus", empty state — **Partial** |
| Doctor selection mode | §24 US37–US39, R22–R24 · `d4` | Batch status + undo. Copy 8/33 | "Tout sélectionner", "N mis à jour, M en échec" result, tab filters — **Partial** |
| Doctor history | §24 US40/US41, R25 · `d5` | History + summary. Copy 11/21 | "Mes consultations", "Moy. / jour" — **Partial** |
| Doctor profile | §20 · `d6` | `AccountProfileScreen`. Copy 11/20 | Settings groups — **Partial** |
| Clinic onboarding | §27.2 US48, R32 · `m1` | 3-step wizard, `POST /onboarding/clinics`. Copy 25/27 | Not reachable from login (B5) — **Partial** |
| Clinic registered | §27.2 US49 · `m2` | Code + QR. Copy 4/7 | "Code de votre clinique", "Copier le code" — **Partial** |
| Clinic status | §27.2 US55, R35 · `m3` | Pending/suspended page. Copy 6/9 | "Clinique suspendue", "Contacter le support" — **Partial** |
| Join by code | §27.2 US54, R33 · `m4` | `GET /clinics/by-code/:code`, scanner. Copy 6/7 | Found-clinic card — **Partial** |
| Patient home | §4 US06/US19 · `p1` | Copy 9/11 | Subtitle — **Partial** |
| Clinic list | §4 US02 · `p2` | `ClinicsDirectory`, `GET /clinics`. Copy 12/22 | Distance/area line, logos (US45) — **Partial** |
| Clinic detail | §4 US03, §26 US45 · `p3` | Copy 2/13 | Cover/logo, address, hours, doctor list layout — **Partial** |
| Doctor slots | §4 US03/US04, R6/R7 · `p4` | Server slots. Copy 2/18 | Doctor cards with specialty/room — **Partial** |
| Booking confirmation | §4 US04 · `p5` | Copy 3/11 | Success/conflict variants — **Partial** |
| My appointments | §4 US05 · `p6` | `GET /appointments/me`, cancel. Copy 13/29 | "À venir/Passés" tabs, "Voir le QR code" — **Partial** |
| Appointment QR | §21 R14 · `p7` | `GET /appointments/:id/qr`. Copy 5/12 | Time range, instruction text — **Partial** |
| Ticket activation | §4 US06, R8 · `p8` | `POST /clinics/:id/tickets`. Copy 2/10 | Appointment summary card — **Partial** |
| Ticket waiting | §4 US07/US08, §9 · `p9` | SSE + polling fallback ✔. Copy 9/19 | "Plus que 2 personnes" banner, pause/reconnect banners, last-update text — **Partial** |
| Ticket called | §4 · `p10` | Copy 8/12 | "Présentez-vous en salle N" — **Partial** |
| Visit finished | §4 · `p11` | Copy 8/11 | "Voir mon historique" — **Partial** |
| Cancel ticket | §4 US09 · `p12` | `DELETE /tickets/me`. Copy 1/3 | "Oui, annuler mon ticket" / "Garder ma place" — **Partial** |
| Patient history | §4 US10 · `p13` | Shows appointments (B6). Copy 8/20 | Visits from `/patients/me/visits` — **Partial** |
| Notifications | §4 US17 · `p14` | Copy 6/11 | "Tout lire", items — **Partial** |
| Patient profile | §20 US20/US29 · `p15` | Copy 15/24 | Settings groups — **Partial** |
| Reception queue | §21 US11/US12/US21/US25 · `r1` | Queue + call next. Copy 6/31 | "En cours" card with Terminer/Rappeler/Absent (B4), 10 s undo, filters RDV/Sans RDV, counters, live SSE (B8) — **Partial** |
| Desk ticket | §21 US22, R10 · `r2` | Walk-in. Copy 5/24 | Doctor/specialty choice, "File ouverte" header — **Partial** |
| Arrivals / QR | §21 US14/US26 · `r3` | Check-in + QR scan. Copy 3/8 | Header — **Partial** |
| Pause | §21 US24, R12 · `r4` | `PATCH /clinics/:id/queue`. Copy 6/16 | Reason chips (déjeuner/panne/urgence) — **Partial** |
| Waiting-room TV | §21 US28, R15 · `r5` | Static widget (B7). Copy 1/16 | Display API not used — **Missing** |
| Reception settings | §21 US27 · `r6` | Copy 9/18 | Alert toggles — **Partial** |
| No internet | §20 · `s1` | Generic placeholder (B9). Copy 2/5 | **Missing** (not wired to connectivity) |
| Server error | §20 · `s2` | Generic placeholder. Copy 4/6 | **Partial** |
| 403 | §20, R5 · `s3` | Generic placeholder. Copy 3/5 | **Partial** |
| Maintenance | §20 · `s4` | Generic placeholder. Copy 1/6 | **Missing** |
| Empty states | §20, §25 · `s5` | Generic placeholder. Copy 1/7 | Per-screen empty states to align — **Partial** |
| Toasts & dialogs | §20 · `s6` | Generic placeholder. Copy 3/10 | Shared snackbar/dialog styles — **Partial** |
| Super admin home | §27.4 US50 · `sa1` | `GET /platform/stats`. Copy 10/19 | "Vue plateforme", 5 latest pending requests list — **Partial** |
| Clinics list | §27.4 US50/US51 · `sa2` | Search + status filter. Copy 13/19 | Filter sheet — **Partial** |
| Clinic detail | §27.4, R38 · `sa3` | Approve/suspend/reactivate. Copy 7/14 | "Valider/Refuser la demande", "Aucune donnée de patient…", reason dialog — **Partial** |
| Create clinic | §27.4 · `sa4` | 2 steps, temp password shown once. Copy 20/21 | Photo upload broken (B2); not verified live (B3) — **Partial** |
| Platform journal | §27.4 R40 · `sa5` | `GET /platform/audit-logs`. Copy 11/26 | Search, category chips, counts — **Partial** |
| Super admin profile | §20 · `sa6` | `AccountProfileScreen`. Copy 18/19 | — **Partial (visual check pending)** |

---

## 7. Functional requirements (user stories)

| ID | Requirement (SRS) | Status |
|---|---|---|
| US01 | Patient creates account (§4) | Done |
| US02 | Browse clinics (§4) | Done |
| US03 | See free slots of a doctor (§4) | Done |
| US04 | Book a slot (§4, R6/R7) | Done |
| US05 | Cancel appointment (§4) | Done |
| US06 | Take a same-day ticket (§4, R1/R8) | Done |
| US07 | See position and estimated wait (§4) | Done |
| US08 | Live position updates (§9, SSE + polling) | Done |
| US09 | Cancel ticket (§4) | Done |
| US10 | Visit history (§4, `/patients/me/visits`) | Partial (B6) |
| US11 | Receptionist sees clinic queue (§4, §21) | Partial (no live stream, B8) |
| US12 | Call next patient (§4, R3) | Done |
| US13 | Close consultation (done) (§4) | Missing (B4) |
| US14 | Register arrival of an appointment (§4) | Done |
| US15 | Doctor's day list (§4, R9) | Done |
| US16 | Doctor marks appointment done/absent (§4) | Done (via batch route) |
| US17 | Notification when 2 people left (§4) | Partial (in-app only, to verify) |
| US18 | Admin manages clinic, doctors, schedules (§4) | Partial |
| US19 | Patient sees last ticket offline cache (§11) | Partial (to verify) |
| US20 | Switch language FR/EN (§11) | Done |
| US21 | Reception dashboard (§21) | Partial |
| US22 | Desk ticket without smartphone (§21, R10) | Done |
| US23 | Undo last call within 10 s (§21, R11) | Missing (B4) |
| US24 | Pause queue with reason (§21, R12) | Done |
| US25 | Search/filter queue (§21) | Partial |
| US26 | Scan appointment QR (§21, R14) | Done |
| US27 | Vibration/sound alert (§21) | Missing |
| US28 | Waiting-room screen (§21, R15) | Missing (B7) |
| US29 | Light/dark/system theme (§20) | Done |
| US30 | Real login, role-based access (§23) | Done (router guards) |
| US31 | Patient registration with validation (§23) | Done |
| US32 | Admin creates/deactivates staff (§23, R16–R18) | Done |
| US33 | Admin manages clinic, doctors, schedules (§23) | Partial |
| US34 | Admin audit log (§23, R21) | Done |
| US35 | Staff changes temporary password (§23, R19) | Done |
| US36 | Patient resets password (§23) | Partial (no email provider on backend) |
| US37 | Doctor selects several/all patients (§24) | Done |
| US38 | Mark selection done/absent in one action (§24, R22/R23) | Done |
| US39 | Undo last batch (§24, R24) | Done |
| US40 | Doctor history (§24, R25) | Done |
| US41 | Doctor history summary (§24) | Done |
| US42 | Essentials first, details on demand (§25) | Partial |
| US43 | Airy screens (§25) | Partial (B9, B10) |
| US44 | Admin adds logo and cover (§26) | Missing (routes unused) |
| US45 | Patient sees clinic logo/photo (§26) | Partial |
| US46 | Replace/delete image (§26) | Missing |
| US47 | Up to 5 extra photos (§26) | Missing |
| US48 | Clinic self-registration (§27.2, R32) | Partial (B5) |
| US49 | Clinic code and QR (§27.2) | Done |
| US50 | Super admin sees and validates pending clinics (§27.4) | Done (not verified live) |
| US51 | Suspend/reactivate with reason (§27.4, R34) | Done (not verified live) |
| US52 | Owner invites other admins (§27.3, R36) | Partial (to verify owner-only UI) |
| US53 | Admin sees only own clinic (§27, R31) | Done (server-side) |
| US54 | Patient joins by code/QR (§27.2, R33) | Done |
| US55 | Staff sees clear pending/suspended message (§27.2, R35) | Done |
| US56 | Transfer ownership (§27.3, R36) | Missing |
| US57 | Toggle public listing (§27.3) | Partial (to verify) |

Non-functional (SRS §11, §12, §20, §25): API URL via `--dart-define` **Done** · four states per screen **Partial** (no cold-start state, B1) · visible validation errors **Done** (field errors mapped) · 48 dp targets **Partial** · central spacing scale (4/8/16/24/32/48) **Done** in `app_spacing.dart`, but `pageHorizontal = 20` is off-scale · Inter typography **Missing** (B10) · tokens centralized **Partial** (40 hardcoded values).

Automated checks on the current local source (Flutter 3.50.3): `flutter analyze` → 8 infos (`prefer_const_constructors`), 0 errors/warnings; `flutter test` → 29/29 passed.

---

## 8. Changes needed outside the app (for your approval — nothing changed)

| Item | Change | Why |
|---|---|---|
| Atlas data | Create a SUPER_ADMIN on Render with `npm run create-super-admin -- <email> "<name>"` (prints a temporary password), then create a test clinic + staff from the app. **Do not** run `npm run seed` on Atlas. | L7, §3 |
| Backend | **No change (decided 2026-12-12).** The SA4 photo will not call non-existent `/platform/...images` routes; the clinic photo is added by the clinic ADMIN in A5 through the existing `/admin/clinics/me/images/*` routes (SRS §26). SA4 photo field: removed, or kept only if a later approved backend change adds a SUPER_ADMIN route. | B2 |
| CORS_ORIGINS | No change. | L4 |
| Render cold starts | No backend change required; handled in the app in Step 3 (longer timeout for the first call, "Le serveur démarre…" state, retry). Optionally a paid instance or an external pinger to `/health`. | L5 |
| Netlify | Keep `_redirects` (`/* /index.html 200`) in `build/web`. | L2 |
