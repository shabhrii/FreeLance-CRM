# FreelanceFlow CRM

**FreelanceFlow CRM** is an AI-powered, full-stack Customer Relationship Management (CRM) platform built for independent consultants, agencies, and freelancers. It unifies lead pipeline management, project tracking, client-side PDF invoicing, automated overdue notifications, financial analytics, and Groq-powered AI proposal generation and client health scoring.

---

## Table of Contents

- [Features](#features)
- [Architecture](#architecture)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [Database Schema](#database-schema)
- [API Reference](#api-reference)
- [Environment Variables](#environment-variables)
- [Local Development Setup](#local-development-setup)
- [Testing & Linting](#testing--linting)
- [Deployment](#deployment)

---

## Features

- **Authentication & Demo Sandbox (`Supabase Auth` + `Zustand`):**
  - Email/password sign-up and sign-in backed by Supabase Auth.
  - Built-in **1-Click Demo Workspace** (`demo@freelanceflow.com` / `demo-token` middleware fast-path) for instant evaluation without configuring credentials.
- **Client & Lead Pipeline:**
  - Full CRUD client management across lifecycle stages (`New`, `Contacted`, `Proposal Sent`, `Won`, `Lost`) with automatic `ActivityLog` tracking on creation and stage changes.
- **Project Tracking:**
  - Link projects to clients with statuses (`Not started`, `In progress`, `Completed`), start dates, and due dates.
- **Invoicing & Client-Side PDF Generation:**
  - Create invoices with itemized `InvoiceLineItem` rows, track statuses (`Unpaid`, `Paid`, `Overdue`), and render downloadable PDF invoices directly in the browser using `@react-pdf/renderer`.
- **Groq AI Assistant:**
  - **AI Proposal Generator:** Generates structured proposals (introduction, scope, timeline, pricing) from client context, budget, and timeline using `groq-sdk` (default model `openai/gpt-oss-20b`, configurable via `GROQ_MODEL`).
  - **Client Health AI:** Calculates a `0–100` client health score from days since last contact, open projects, overdue invoices, and pipeline stage, then generates a concise natural-language summary and caches the score on the client record.
- **Email Dispatch (`Resend`):**
  - Send formatted HTML proposals and notification emails directly to clients via the Resend API (`POST /api/ai/send-proposal`, `POST /api/notifications/send`).
- **Notifications & Overdue Alerts:**
  - In-app notifications feed (`unread` / `read`) plus automated overdue invoice detection (`POST /api/notifications/check-overdue`).
- **Financial Analytics Dashboard:**
  - Tracks total paid revenue, outstanding revenue, monthly revenue chart data (`Recharts`), and at-risk clients (`healthScore <= 50` or overdue invoices).

---

## Architecture

### Production (AWS EC2 + RDS + Nginx + PM2)

```text
Browser (User)
   │  HTTP (:80)
   ▼
Amazon EC2 (Ubuntu · t3.micro · EBS 20 GiB)
   ├── Nginx (Reverse Proxy & Static Host)
   │     ├── /            ──► React + Vite SPA (frontend/dist)
   │     └── /api/*       ──► Proxy to Express (:5000)
   │
   └── PM2 + systemd (freelanceflow-api)
         └── Express + TypeScript + Prisma ORM
               ├──► Amazon RDS PostgreSQL (:5432, TLS verified, Private VPC)
               ├──► Supabase Auth (JWT verification)
               ├──► Groq AI API (Proposals & Client Health)
               └──► Resend API (Transactional Emails)
```

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Frontend** | React 19, TypeScript, Vite 8, Tailwind CSS v3, React Router v7, TanStack React Query v5, Zustand v5, React Hook Form + Zod, Recharts v3, `@react-pdf/renderer`, Lucide Icons |
| **Backend** | Node.js 22 LTS, Express 4, TypeScript 5, Helmet, CORS, Morgan, `dotenv` |
| **Database & ORM** | Prisma ORM v6.4.1 (`SQLite` for local dev, `PostgreSQL` on AWS RDS in production) |
| **Authentication** | Supabase Auth (`@supabase/supabase-js`) |
| **AI & Email** | Groq SDK (`groq-sdk`), Resend REST API |
| **Testing & Quality** | Jest + Supertest + ts-jest (Backend), Vitest + Testing Library + JSDOM (Frontend), ESLint / Oxlint |
| **Infrastructure & CI/CD** | AWS EC2, AWS RDS (PostgreSQL), AWS VPC & Security Groups, Nginx, PM2, Docker / Docker Compose, GitHub Actions |

---

## Project Structure

```text
freelanceflow/
├── .github/workflows/
│   └── ci.yml                       # GitHub Actions CI (frontend lint/build, backend build)
├── backend/
│   ├── src/
│   │   ├── index.ts                 # Express app entry point, CORS, Helmet, route mounting
│   │   ├── lib/prisma.ts            # Shared PrismaClient instance
│   │   ├── middleware/auth.ts       # Supabase JWT & demo-token authentication middleware
│   │   └── modules/
│   │       ├── ai/                  # AI proposal generation, Resend email, client health score
│   │       ├── analytics/           # Revenue metrics, monthly chart data, at-risk clients
│   │       ├── clients/             # Client CRUD & ActivityLog recording
│   │       ├── invoices/            # Invoice + line items CRUD & status updates
│   │       ├── notifications/       # Notification feed, mark read, overdue invoice check
│   │       └── projects/            # Project CRUD linked to clients
│   ├── Dockerfile                   # Multi-stage backend production image
│   ├── jest.config.js               # Backend Jest configuration
│   ├── package.json
│   └── tsconfig.json
├── frontend/
│   ├── src/
│   │   ├── App.tsx                  # Public landing, auth routes, protected app shell
│   │   ├── components/              # Layout, ProtectedRoute, ClientHealth, UI primitives
│   │   ├── lib/
│   │   │   ├── api.ts               # Authenticated fetch wrapper (VITE_API_URL + Bearer token)
│   │   │   ├── supabase.ts          # Supabase browser client
│   │   │   └── utils.ts
│   │   ├── pages/
│   │   │   ├── LandingPage.tsx      # Public marketing landing page
│   │   │   ├── Dashboard.tsx        # Pipeline, analytics, client health overview
│   │   │   ├── Projects.tsx         # Project tracking workspace
│   │   │   ├── Invoices.tsx         # Invoice management & PDF export
│   │   │   ├── ProposalGenerator.tsx# Groq AI proposal writer & Resend dispatch
│   │   │   └── auth/                # Login & Register pages (with 1-Click Demo Sandbox)
│   │   └── store/authStore.ts       # Zustand auth & demo session store
│   ├── Dockerfile                   # Frontend Nginx container build
│   ├── nginx.conf                   # Container Nginx config
│   ├── package.json
│   └── vite.config.ts
├── database/
│   └── prisma/
│       └── schema.prisma            # Prisma models & datasource configuration
├── deploy/
│   ├── ecosystem.config.cjs         # PM2 process definition for backend
│   ├── nginx-freelanceflow.conf     # EC2 Nginx SPA + /api reverse proxy config
│   └── setup-ec2.sh                 # EC2 bootstrap (2 GB swap, Node 22, Nginx, PM2, RDS CA)
├── docs/
│   ├── DECISIONS.md                 # Architecture & technology decisions
│   ├── DEPLOYMENT_AWS.md            # AWS EC2 + RDS + Nginx + PM2 deployment notes
│   └── DEPLOYMENT_GCP.md            # Alternative GCP Cloud Run + Cloud SQL + Firebase guide
├── docker-compose.yml               # Local multi-container setup
├── .env.example                     # Environment variables template
└── package.json                     # NPM workspaces root (frontend, backend)
```

---

## Database Schema

Defined in `database/prisma/schema.prisma`:

- **`User`** — Freelancer account (`id`, `email`, `name`, timestamps, relation to `Client[]`). Automatically upserted from the verified JWT on first API access.
- **`Client`** — Lead/client record (`id`, `userId`, `name`, `email`, `phone`, `status`, cached `healthScore`, relations to `Project[]` and `ActivityLog[]`).
- **`Project`** — Client engagement (`id`, `clientId`, `name`, `status`, `startDate`, `dueDate`, relation to `Invoice[]`).
- **`Invoice`** — Billing record (`id`, `projectId`, `amount`, `status`, `dueDate`, relation to `InvoiceLineItem[]`).
- **`InvoiceLineItem`** — Itemized invoice entry (`id`, `invoiceId`, `description`, `quantity`, `price`).
- **`Notification`** — User alert (`id`, `userId`, `title`, `message`, `isRead`, `createdAt`).
- **`ActivityLog`** — Client audit trail (`id`, `clientId`, `action`, `details`, `createdAt`).

---

## API Reference

All routes under `/api/*` (except `/api/health`) require `Authorization: Bearer <supabase-jwt>` (or `demo-token` in demo mode).

| Method | Endpoint | Description |
| :--- | :--- | :--- |
| `GET` | `/api/health` | Service health check |
| `GET` | `/api/clients` | List all clients for the authenticated user |
| `GET` | `/api/clients/:id` | Get a single client |
| `POST` | `/api/clients` | Create a client and log creation activity |
| `PUT` | `/api/clients/:id` | Update client details or pipeline stage |
| `DELETE` | `/api/clients/:id` | Delete a client and its activity logs |
| `GET` | `/api/projects` | List all projects |
| `POST` | `/api/projects` | Create a project |
| `PUT` | `/api/projects/:id` | Update project status or dates |
| `DELETE` | `/api/projects/:id` | Delete a project |
| `GET` | `/api/invoices` | List all invoices with line items |
| `POST` | `/api/invoices` | Create an invoice with line items |
| `PUT` | `/api/invoices/:id/status` | Update invoice payment status |
| `DELETE` | `/api/invoices/:id` | Delete an invoice |
| `POST` | `/api/ai/proposal` | Generate an AI project proposal via Groq |
| `POST` | `/api/ai/send-proposal` | Email a generated proposal via Resend |
| `GET` | `/api/ai/health/:clientId` | Compute & summarize client health score |
| `GET` | `/api/analytics` | Fetch revenue totals, monthly chart data, and at-risk clients |
| `GET` | `/api/notifications` | Fetch user notifications |
| `PATCH` | `/api/notifications/:id/read` | Mark a notification as read |
| `POST` | `/api/notifications/send` | Send a notification / email |
| `POST` | `/api/notifications/check-overdue` | Scan for overdue invoices and create notifications |

---

## Environment Variables

See `.env.example` for a ready-to-copy template.

### Backend (`backend/.env` or `backend/.env.production`)

| Variable | Required | Description |
| :--- | :--- | :--- |
| `PORT` | No | Server port (defaults to `5000`) |
| `NODE_ENV` | No | `development` or `production` |
| `CORS_ORIGIN` | No | Comma-separated allowed origins in production (allows all if unset) |
| `DATABASE_URL` | Yes | Prisma connection string (`file:../../database/prisma/dev.db` for local SQLite, or PostgreSQL URI for RDS/Supabase) |
| `SUPABASE_URL` | Yes* | Supabase project URL (`https://<ref>.supabase.co`) |
| `SUPABASE_SERVICE_ROLE_KEY` | Yes* | Supabase secret/service role key (`sb_secret_...` or legacy `service_role`) |
| `GROQ_API_KEY` | For AI | Groq API key (`gsk_...`) |
| `GROQ_MODEL` | No | Groq model ID (defaults to `openai/gpt-oss-20b`) |
| `RESEND_API_KEY` | For Email | Resend API key (`re_...`) for dispatching proposal/notification emails |

*\*Not required if only testing with the 1-Click Demo Sandbox.*

### Frontend (`frontend/.env` or `frontend/.env.production`)

| Variable | Required | Description |
| :--- | :--- | :--- |
| `VITE_SUPABASE_URL` | Yes* | Supabase project URL |
| `VITE_SUPABASE_ANON_KEY` | Yes* | Supabase publishable/anon key (`sb_publishable_...` or legacy `anon`) |
| `VITE_API_URL` | Yes | Backend API base URL (`http://localhost:5000/api` locally, `/api` behind Nginx on EC2) |

---

## Local Development Setup

### Prerequisites
- **Node.js 22 LTS** (recommended for `@supabase/supabase-js@2.116.0` and `vitest@5`)
- **npm** (comes with Node.js)

### 1. Install Dependencies
From the repository root (`freelanceflow/`):

```bash
npm install
```

### 2. Configure Environment Files
Copy `.env.example` values into `backend/.env` and `frontend/.env`:

- For quick local SQLite development, ensure `database/prisma/schema.prisma` has `provider = "sqlite"` and set `DATABASE_URL="file:../../database/prisma/dev.db"` in `backend/.env`.
- For PostgreSQL locally, set `provider = "postgresql"` and provide your PostgreSQL connection string.

### 3. Generate Prisma Client & Sync Database

```bash
npm run prisma:generate --workspace=backend
npm run prisma:push --workspace=backend
```

### 4. Start Frontend & Backend in Dev Mode

```bash
npm run dev
```

- Frontend runs on `http://localhost:5173`
- Backend runs on `http://localhost:5000` (health check at `http://localhost:5000/api/health`)

---

## Testing & Linting

```bash
# Backend unit & API tests (Jest + Supertest)
npm test --workspace=backend

# Frontend component tests (Vitest + Testing Library)
npm test --workspace=frontend

# Production TypeScript & Vite builds
npm run build

# Lint workspaces
npm run lint
```

GitHub Actions CI (`.github/workflows/ci.yml`) automatically runs lint and build checks on pushes and pull requests to `main`.

---

## Deployment

### Option 1: AWS Production (EC2 + RDS + Nginx + PM2) — *Current Production Setup*
1. Provision an Ubuntu **EC2 (`t3.micro`)** instance (ports `22`, `80`, `443` open) and an **Amazon RDS PostgreSQL (`db.t4g.micro`)** instance connected privately to EC2 inside the VPC.
2. Run `deploy/setup-ec2.sh` on EC2 to configure 2 GB swap, Node.js 22 LTS, Nginx, PM2, and download `rds-global-bundle.pem`.
3. Configure Nginx with `deploy/nginx-freelanceflow.conf` to serve `frontend/dist` and reverse-proxy `/api/` to `127.0.0.1:5000`.
4. Ensure `database/prisma/schema.prisma` uses `provider = "postgresql"`, populate `backend/.env` and `frontend/.env.production` (`VITE_API_URL="/api"`), run `npm run prisma:push --workspace=backend`, build both workspaces, and start `deploy/ecosystem.config.cjs` with PM2.
5. Add your EC2 URL/domain to **Supabase -> Authentication -> URL Configuration**.

See [docs/DEPLOYMENT_AWS.md](file:///c:/Rishabh/TY/CC/cp/FreeLance-CRM/freelanceflow/docs/DEPLOYMENT_AWS.md) for the AWS deployment reference.

### Option 2: Docker Compose (Containerized Local/VM)
Build and run both services with Docker Compose:

```bash
docker compose up --build -d
```

- Frontend Nginx container listens on port `80`
- Backend Express container listens on port `5000` with persistent SQLite volume `sqlite_data`

### Option 3: Google Cloud Platform
An alternative Cloud Run + Cloud SQL + Firebase Hosting configuration is also included in `cloudbuild.yaml`, `firebase.json`, and `docs/DEPLOYMENT_GCP.md`.
