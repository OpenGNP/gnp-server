# gnp-server

Backend API for **OpenGNP**, a feedback platform: form authoring, response collection, AI-derived topics, and analytics. Built with [Elysia](https://elysiajs.com) on [Bun](https://bun.com), backed by PostgreSQL (with pgvector) via [Drizzle ORM](https://orm.drizzle.team).

OpenGNP has three parts. Set them up in this order:

1. **gnp-server** (this repo): database + API
2. [gnp-ai](../gnp-ai): AI pipeline that turns written answers into topics
3. [gnp-client](../gnp-client): web app

## Prerequisites

| Tool | Version | Check |
| --- | --- | --- |
| [Bun](https://bun.com/docs/installation) | 1.3+ | `bun --version` |
| [Docker](https://docs.docker.com/get-docker/) | any recent | `docker --version` |

Docker is only used to run PostgreSQL. If you already have PostgreSQL 16+ with the [pgvector](https://github.com/pgvector/pgvector) extension, skip step 1 and use your own `DATABASE_URL`.

## Installation

### 1. Start PostgreSQL

```bash
docker run -d --name gnp-postgres \
  -e POSTGRES_USER=gnp -e POSTGRES_PASSWORD=gnp -e POSTGRES_DB=opengnp_db \
  -p 5432:5432 pgvector/pgvector:pg16
```

Wait a few seconds for it to start, then enable pgvector:

```bash
docker exec gnp-postgres psql -U gnp -d opengnp_db -c "CREATE EXTENSION IF NOT EXISTS vector"
```

### 2. Install dependencies

```bash
cd gnp-server
bun install
```

### 3. Configure environment

```bash
cp .env.example .env
```

Open `.env` and set the database URL to the container from step 1:

```bash
DATABASE_URL=postgres://gnp:gnp@localhost:5432/opengnp_db
```

The other values can stay as they are for local use, including the Microsoft sign-in IDs (see [Environment variables](#environment-variables)).

### 4. Create the tables

```bash
bun run push
bun run db:triggers
```

`push` should print `[✓] Changes applied`. `db:triggers` adds the functions and triggers from [src/db/triggers.sql](src/db/triggers.sql) (live dashboard updates, `updated_at`), which `push` cannot create.

### 5. Load sample data

```bash
bun run seed:dashboard   # admin account + a sample survey with 55 responses
bun run seed:demo        # the public /demo survey with 214 responses for the AI to process
```

Both seeds can be run again; they replace only their own form. `seed:dashboard` also creates a local admin account for signing in without Microsoft (see [gnp-client](../gnp-client#signing-in-without-microsoft)). Never run the seeds against a production database.

### 6. Start the server

```bash
bun run dev
```

Expected output:

```
Server running at http://localhost:3000
API docs available at http://localhost:3000/docs
```

### 7. Check it works

```bash
curl http://localhost:3000/api/health
```

Expected: `{"status":"ok","service":"gnp-backend","database":"connected"}`

You can also open http://localhost:3000/docs to browse the API.

Leave the server running and continue with [gnp-ai](../gnp-ai).

## Environment variables

| Variable | Default | Description |
| --- | --- | --- |
| `PORT` | `3000` | Port the server listens on |
| `JWT_SECRET` | `dev-secret` | Secret for signing auth tokens. Set a real value outside development |
| `DATABASE_URL` | none | PostgreSQL connection string (required) |
| `NODE_ENV` | `development` | Runtime environment |
| `CLIENT_URL` | `http://localhost:5173` | Allowed CORS origin (the web app) |
| `MICROSOFT_CLIENT_ID` | project's app ID in `.env.example` | Microsoft (Entra ID) sign-in app ID; must match the client's `VITE_MSAL_CLIENT_ID` |
| `MICROSOFT_TENANT_ID` | `common` | `common`, `organizations`, or a directory GUID |
| `MINIO_ENDPOINT`, `MINIO_PORT`, `MINIO_USE_SSL`, `MINIO_ACCESS_KEY`, `MINIO_SECRET_KEY`, `MINIO_BUCKET` | see `.env.example` | Object storage for form cover images. Optional; everything else works without it |

## Scripts

| Command | What it does |
| --- | --- |
| `bun run dev` | Start with file watching |
| `bun run start` | Start without watching |
| `bun test` | Run the test suite |
| `bun run push` | Apply [src/db/schema.ts](src/db/schema.ts) to the database |
| `bun run db:triggers` | Apply [src/db/triggers.sql](src/db/triggers.sql) (run after `push`) |
| `bun run seed:dashboard` | Admin account + sample survey |
| `bun run seed:demo` | Public demo survey (answers left for the AI) |

## Project structure

```
src/
  config/       env and database config
  controllers/  request orchestration per resource
  services/     business logic and DB queries
  routes/       Elysia route definitions, grouped under /api
  validators/   Zod request schemas
  middleware/   auth, error handling, logging
  plugins/      JWT and OpenAPI plugin setup
  db/           Drizzle schema and relations
  seed/         sample data scripts
  utils/        shared helpers
```

## Authentication

Users sign in with Microsoft (`/api/auth/microsoft`); the server verifies the ID token against `MICROSOFT_CLIENT_ID` and creates the account on first sign-in. Admin accounts can also sign in with email and password (`/api/auth/login`). The token is returned in the response body and set as an httpOnly cookie.

## Deployment

Production runs in Docker; see [deploy/README.md](deploy/README.md).
