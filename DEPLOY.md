# Deploy YirfoHealthQueue API to Render

This guide targets the backend currently being run and tested: the `api/`
directory (package version 1.0.1). It does not target the separate `backend/`
directory.

GitHub repository: <https://github.com/Patricia1-ai1215/Yirfo>

## Requirements

- GitHub access to the Yirfo repository
- A MongoDB Atlas cluster and database user
- A Render account connected to the Yirfo repository
- Node.js 24 or later for local commands

## 1. Configure MongoDB Atlas

1. In Atlas, create a database user with read/write access only to the
   application database.
2. In **Network Access**, allow the Render service's outbound addresses. Avoid
   `0.0.0.0/0` unless you deliberately accept that wider exposure.
3. Select **Connect → Drivers → Node.js** and copy the connection string.
   Replace its password placeholder with the database user's password, URL
   encoding special characters if necessary, and use the database name `yirfo`.
4. Store the finished URI only as a secret environment variable in Render. Do
   not commit it or paste it into project files.

## 2. Create the Render web service

In Render, create a Web Service from the Yirfo GitHub repository and select the
branch containing the API. Use these settings:

| Setting | Value |
|---|---|
| Root Directory | `api` |
| Runtime | Node |
| Build Command | `npm ci` |
| Start Command | `npm start` |
| Health Check Path | `/health` |

Set these environment variables in Render:

| Name | Value |
|---|---|
| `NODE_ENV` | `production` |
| `MONGODB_URI` | Your rotated Atlas URI, stored as a secret |
| `JWT_ACCESS_SECRET` | A newly generated random secret (at least 32 characters) |
| `CORS_ORIGINS` | Your Flutter web origin, if using Flutter web |

Generate a JWT secret locally with `openssl rand -hex 32`. Add the result
directly to Render's secret environment settings; do not commit or share it.

## 3. Create the first administrator

Do not run `npm run seed` against the production database; it creates demo
accounts. After Render's environment is configured, create the first admin from
a trusted local terminal. Set `MONGODB_URI` in a local, ignored `api/.env`
first, and ensure the file also contains a fresh `JWT_ACCESS_SECRET` of at
least 32 characters; environment validation requires both. The npm script
loads that file:

```powershell
cd .\api
npm run create-admin -- admin@example.com "Platform Admin"
```

The script prints a one-time temporary password. Deliver it securely and have
the administrator change it at first login. Never place the database URI or
temporary password in source control.

## 4. Verify

After deployment, open:

```text
https://<your-render-service>.onrender.com/health
```

It should return a JSON response with `"status":"ok"`. Then test login and
role-specific routes using real accounts and IDs in a staging environment
before testing any operations that modify queue or clinic data.

## Notes

- The `api/` service is version 1.0.1. Its current API does not expose
  `/api/docs`; use `api/requests.http` and the automated tests for its route
  contract.
- `docker compose up` reads `JWT_ACCESS_SECRET` from a root `.env` file; it
  intentionally has no weak default. Keep that file untracked.
- The in-memory SSE registry is intended for a single running service
  instance.
- Render free instances may sleep when idle. The first request after sleeping
  can take longer.
