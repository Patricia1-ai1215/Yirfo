# Deploying YirfoHealthQueue — from laptop to a public URL

This guide takes the backend from your machine to a **free** public hosting with
a browsable API documentation at `https://<your-app>.onrender.com/api/docs`.

Stack used here: **MongoDB Atlas (free M0)** + **Render (free web service)**.
Docker / Fly.io alternatives are at the bottom.

---

## 0. Prerequisites

- The project pushed to **GitHub** (Render deploys from a repo):

```powershell
cd C:\Users\yirfo\Desktop\yirfo-healthqueue
git add .
git commit -m "backend v1.6.0 — multi-clinic platform (R31–R40)"
git remote add origin https://github.com/<your-user>/yirfo-healthqueue.git
git push -u origin main
```

- A GitHub account, a MongoDB Atlas account, a Render account — all free.

## 1. MongoDB Atlas — free M0 cluster (≈ 5 min)

1. <https://www.mongodb.com/cloud/atlas> → sign up → **Build a database** → **M0 FREE**.
2. **Database Access** → Add New Database User
   - user: `yirfo_api` — password: generate one (save it!)
   - Built-in role: **Read and write to any database**
3. **Network Access** → Add IP Address → **Allow access from anywhere** `0.0.0.0/0`
   (Render's outbound IPs are dynamic; for a school project this is the pragmatic choice).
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
| `CORS_ORIGINS` | *(empty for now)* | add the Flutter web origin later; Android/iOS apps don't need CORS |

Optional (already defaulted in code): `ACCESS_TOKEN_TTL=15m`,
`REFRESH_TTL_DAYS=30`, `RATE_LIMIT_AUTH_MAX=30`, `RATE_LIMIT_GLOBAL_MAX=600`,
`RATE_LIMIT_ONBOARDING_MAX=5`, `AVG_CONSULTATION_MINUTES=10`, and the `S3_*`
set when you want clinic images.

5. **Create Web Service** — first deploy takes ~3–5 min (argon2 compiles).

`PORT` is injected by Render automatically; the code reads it.

## 3. Verify

```
https://<your-app>.onrender.com/health     → {"status":"ok",…}
https://<your-app>.onrender.com/api/docs   → browsable API documentation
```

## 4. Bootstrap the platform (run once, from your laptop)

```powershell
cd C:\Users\yirfo\Desktop\yirfo-healthqueue\backend
$env:MONGODB_URI = "mongodb+srv://…/yirfo"   # paste YOUR Atlas URI
npm run seed                    # demo clinics + accounts + SUPER_ADMIN (super@yirfo.bf / Super#2026)
```

For a CLEAN production base (no demo data), run only:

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

- **Docker anywhere**: `backend/Dockerfile` is production-ready
  (`docker build -t yirfo-api ./backend` then `docker run -p 3000:3000 -e MONGODB_URI=… -e JWT_ACCESS_SECRET=… yirfo-api`).
- **Fly.io**: `fly launch` in `backend/`, same env vars, `fly deploy`.
- **Railway**: same repo + root dir; has a shell, useful for seeding from the box.
