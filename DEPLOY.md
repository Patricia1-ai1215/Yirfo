# Deploying YirfoHqueue — from laptop to a public URL

This guide takes the backend from your machine to a **free** public hosting with
a browsable API documentation at `https://<your-app>.onrender.com/api/docs`.

Stack used here: **MongoDB Atlas (free M0)** + **Render (free web service)**.
Docker / Fly.io alternatives are at the bottom.

---

## 0. Prerequisites

- The Render-linked GitHub branch must contain the complete `backend/` directory.
  Do not commit local `.env` files or use `git add .` to prepare a deployment;
  configure secrets in Render instead.
- A GitHub account, a MongoDB Atlas account, and a Render account.

## 1. MongoDB Atlas — free M0 cluster (≈ 5 min)

1. <https://www.mongodb.com/cloud/atlas> → sign up → **Build a database** → **M0 FREE**.
2. **Database Access** → Add New Database User
   - user: `yirfo_api` — generate and store a unique password securely
   - grant read/write access only to the `yirfo` application database
3. **Network Access** → allow the Render service's outbound IPs where possible.
   If you choose a broader network rule because the service uses dynamic IPs,
   understand that it permits connection attempts from any address; use a strong,
   unique database password and a database-scoped role.
4. **Connect → Drivers** → copy the SRV string, it looks like:
   `mongodb+srv://yirfo_api:<password>@cluster0.xxxxx.mongodb.net/`
   - Replace `<password>` — **URL-encode special characters** (`@` → `%40`, `#` → `%23`…).
   - Append the database name: `…mongodb.net/yirfo`

## 2. Render — free web service (≈ 5 min)

1. <https://render.com> → sign in with GitHub → **New + → Web Service**.
2. Pick the `yirfo-healthqueue` repository.
3. Settings:

| Setting | Value |
|---|---|
| Root Directory | `backend` |
| Runtime | **Node** |
| Build Command | `npm ci` |
| Start Command | `npm start` |
| Health Check Path | `/health` |
| Instance Type | Free |

4. **Environment variables** (Render → Environment):

| Key | Value | Notes |
|---|---|---|
| `NODE_ENV` | `production` | |
| `MONGODB_URI` | `mongodb+srv://…/yirfo` | from Atlas step 1.4 — **Atlas handles transactions (R32) out of the box** |
| `JWT_ACCESS_SECRET` | (new `openssl rand -hex 32`) | **generate a fresh one — never reuse the dev secret** |
| `CLINIC_APPROVAL_REQUIRED` | `true` | v1.6 — new clinics wait for SUPER_ADMIN approval (R32/R34). `false` = immediate activation, for demos only |
| `CORS_ORIGINS` | `https://<your-flutter-web-domain>` | production requires exact HTTPS browser origins; Android/iOS apps don't need CORS |
| `S3_ENDPOINT` | HTTPS S3-compatible endpoint | required in production for clinic images |
| `S3_REGION` | provider region, or `auto` | |
| `S3_BUCKET` | private, non-listable bucket | grant only object upload/read/delete permissions required by the API |
| `S3_ACCESS_KEY_ID` | storage access key | supply through the hosting provider's secret manager |
| `S3_SECRET_ACCESS_KEY` | storage secret | supply through the hosting provider's secret manager |
| `S3_PUBLIC_BASE_URL` | HTTPS CDN/object base URL | patients receive only this public image URL |

Optional (already defaulted in code): `ACCESS_TOKEN_TTL=15m`,
`REFRESH_TTL_DAYS=30`, `RATE_LIMIT_AUTH_MAX=30`, `RATE_LIMIT_GLOBAL_MAX=600`,
`RATE_LIMIT_ONBOARDING_MAX=5`, and `AVG_CONSULTATION_MINUTES=10`. Production
startup refuses to run without Atlas, HTTPS browser origins, and the `S3_*`
image-storage settings; the image cleanup worker runs every minute and deletes
unconfirmed objects once they have been pending for one hour.

Configure the bucket as non-listable and allow browser `PUT` requests from only
the deployed Flutter Web origin (with the `Content-Type` request header). The
API generates short-lived upload URLs; it verifies stored file size and magic
bytes before publishing an image URL.

5. **Create Web Service** — first deploy takes ~3–5 min (argon2 compiles).

`PORT` is injected by Render automatically; the code reads it.

## 3. Verify

```
https://<your-app>.onrender.com/health     → {"status":"ok",…}
https://<your-app>.onrender.com/api/docs   → browsable API documentation
```

## 4. Create demo data (local development only)

```powershell
cd backend
npm run seed
```

**Do not run `npm run seed` against an existing or production database.** It
deletes all current users, clinics, appointments, tickets, and audit records
before creating the demo accounts. Use a separate local development database.

For a clean production base, create only the first platform administrator:

```powershell
npm run create-super-admin -- super@yirfo.bf "Platform Owner"
# → prints a one-time temporary password (R19); change it at first login
```

Then the real v1.6 flow runs by itself, without any server access:

1. A clinic opens **« Inscrire ma clinique »** → `POST /api/v1/onboarding/clinics`
   → receives its **code** + status `PENDING` (R32/R33).
2. The SUPER_ADMIN logs into the platform space and **approves** the clinic (R34).
3. The owner logs in, creates doctors/receptionists; patients join by code or list (R35).

## 5. Known limits of the free tier

- **Render free instances sleep** after ~15 min without traffic; the first
  request then takes ~50 s to wake. For the jury demo, open `/health` in a tab
  a minute before presenting (or add an UptimeRobot ping every 10 min).
- One backend instance: the SSE registry is in-memory (cahier section 9) — fine.
- Atlas M0: 512 MB storage — years of queue data, fine.
- Transactions (onboarding R32, ownership R36) require a **replica set**:
  Atlas is always one; local dev uses the `docker-compose.yml` single-node RS.

## 6. Alternatives

- **Docker anywhere**: `backend/Dockerfile` runs the production configuration.
  Supply an Atlas SRV `MONGODB_URI`, strong `JWT_ACCESS_SECRET`, HTTPS
  `CORS_ORIGINS`, and every required `S3_*` setting from the table above; the
  container intentionally refuses to start in production without them.
- **Fly.io**: `fly launch` in `backend/`, same env vars, `fly deploy`.
- **Railway**: same repo + root dir; has a shell, useful for seeding from the box.
