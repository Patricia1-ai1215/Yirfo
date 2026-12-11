# YirfoHqueue API

TypeScript/Express backend for the YirfoHqueue clinic queue and appointment
platform. The API uses MongoDB and exposes Swagger UI at `/api/docs` plus
OpenAPI JSON at `/api/openapi.json`.

## Local setup

From the repository root, configure a root `.env` from the backend example,
then start the full local stack:

```sh
cp backend/.env.example .env
docker compose up -d --build
```

Set a random `JWT_ACCESS_SECRET` of at least 32 characters in `.env`. The API
listens on port 3000 by default. Its health endpoint is `/health`.

Running `npm run dev` or `npm start` directly from `backend/` loads
`../api/.env` when present, then `backend/.env` so backend-specific values take
precedence. Environment variables supplied by the process or hosting platform
take precedence over both files. The seed and admin-provisioning commands do
not load `../api/.env`; configure them explicitly to avoid accidentally
targeting the Atlas database.

Swagger UI is available at `/api/docs`; the machine-readable contract is at
`/api/openapi.json`.

## Demo seed

`docker compose exec backend npm run seed` resets the database named by
`MONGODB_URI`, then creates
demonstration users, clinics, and doctors. Use it only with a disposable local
database; it deletes existing users, appointments, tickets, and clinic data.
Never point it at production.

Demo credentials for each role are listed in the repository root `README.md`.

## Validation

```sh
npm run typecheck
npm test
npm run smoke
npm audit
```

Tests run against an isolated in-memory MongoDB replica set by default.
Production deployment requires MongoDB replica-set transactions. S3-compatible
storage settings (`S3_ENDPOINT`, `S3_BUCKET`, `S3_ACCESS_KEY_ID`,
`S3_SECRET_ACCESS_KEY`, and `S3_PUBLIC_BASE_URL`) enable clinic image flows.
