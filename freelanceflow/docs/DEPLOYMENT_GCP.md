# Deploying FreelanceFlow CRM on Google Cloud Platform

This guide deploys:
- **Backend API**: Google Cloud Run (Dockerized Express + Prisma API via `backend/Dockerfile`)
- **Database**: Google Cloud SQL for PostgreSQL (`database/prisma/schema.prisma`)
- **Frontend SPA**: Firebase Hosting (`frontend/dist` via `firebase.json`)
- **Authentication**: Existing Supabase Auth project

---

## 1. Prerequisites

Install and authenticate the required CLIs locally:
1. [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
2. [Firebase CLI (`firebase-tools`)](https://firebase.google.com/docs/cli): `npm install -g firebase-tools`
3. [Cloud SQL Auth Proxy](https://cloud.google.com/sql/docs/postgres/sql-proxy) (needed to push the Prisma schema from your machine to Cloud SQL)

Set your GCP project and region variables:

```bash
export PROJECT_ID="your-gcp-project-id"
export REGION="us-central1"
export DB_INSTANCE="freelanceflow-db"
export DB_NAME="freelanceflow"
export DB_USER="freelanceflow_user"
export DB_PASS="CHANGE_ME_STRONG_PASSWORD"
export SERVICE_NAME="freelanceflow-api"
export AR_REPO="freelanceflow"

gcloud config set project "$PROJECT_ID"
gcloud auth login
```

Enable the required GCP services:

```bash
gcloud services enable \
  run.googleapis.com \
  sqladmin.googleapis.com \
  cloudbuild.googleapis.com \
  artifactregistry.googleapis.com \
  secretmanager.googleapis.com
```

---

## 2. Provision Cloud SQL (PostgreSQL)

Create a Cloud SQL PostgreSQL instance, database, and user:

```bash
gcloud sql instances create "$DB_INSTANCE" \
  --database-version=POSTGRES_15 \
  --tier=db-f1-micro \
  --region="$REGION"

gcloud sql databases create "$DB_NAME" --instance="$DB_INSTANCE"

gcloud sql users create "$DB_USER" \
  --instance="$DB_INSTANCE" \
  --password="$DB_PASS"
```

Note the instance connection name (`PROJECT_ID:REGION:INSTANCE_NAME`):

```bash
export INSTANCE_CONNECTION_NAME=$(gcloud sql instances describe "$DB_INSTANCE" --format='value(connectionName)')
echo "$INSTANCE_CONNECTION_NAME"
```

### Push the Prisma Schema to Cloud SQL

Start the Cloud SQL Auth Proxy in a separate terminal:

```bash
cloud-sql-proxy "$INSTANCE_CONNECTION_NAME" --port=5432
```

Then push `database/prisma/schema.prisma` to Cloud SQL from the repo root:

```bash
# PowerShell: $env:DATABASE_URL="postgresql://DB_USER:DB_PASS@127.0.0.1:5432/freelanceflow"
export DATABASE_URL="postgresql://${DB_USER}:${DB_PASS}@127.0.0.1:5432/${DB_NAME}"
npm run prisma:push --workspace=backend
```

---

## 3. Store Backend Secrets in Secret Manager

Create secrets for sensitive values (`DATABASE_URL` uses the Cloud Run Unix socket format):

```bash
printf "postgresql://%s:%s@localhost/%s?host=/cloudsql/%s" \
  "$DB_USER" "$DB_PASS" "$DB_NAME" "$INSTANCE_CONNECTION_NAME" | \
  gcloud secrets create DATABASE_URL --data-file=-

printf "https://YOUR_PROJECT_REF.supabase.co" | \
  gcloud secrets create SUPABASE_URL --data-file=-

printf "YOUR_SUPABASE_SERVICE_ROLE_KEY" | \
  gcloud secrets create SUPABASE_SERVICE_ROLE_KEY --data-file=-

printf "YOUR_GROQ_API_KEY" | \
  gcloud secrets create GROQ_API_KEY --data-file=-
```

Grant the Compute Engine default service account (used by Cloud Run by default) access to Cloud SQL and Secret Manager:

```bash
PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
RUN_SA="${PROJECT_NUMBER}-compute@developer.gserviceaccount.com"

gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:${RUN_SA}" \
  --role="roles/cloudsql.client"

gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:${RUN_SA}" \
  --role="roles/secretmanager.secretAccessor"
```

---

## 4. Build & Deploy Backend to Cloud Run

Create an Artifact Registry repository for the Docker image:

```bash
gcloud artifacts repositories create "$AR_REPO" \
  --repository-format=docker \
  --location="$REGION"
```

Build the container image using `cloudbuild.yaml` (which builds `backend/Dockerfile` from the monorepo root):

```bash
gcloud builds submit --config=cloudbuild.yaml \
  --substitutions=_REGION="$REGION",_REPO="$AR_REPO",_SERVICE="$SERVICE_NAME",_CLOUD_SQL_INSTANCE="$INSTANCE_CONNECTION_NAME"
```

Attach the Secret Manager secrets to the Cloud Run service:

```bash
gcloud run services update "$SERVICE_NAME" \
  --region="$REGION" \
  --set-secrets="DATABASE_URL=DATABASE_URL:latest,SUPABASE_URL=SUPABASE_URL:latest,SUPABASE_SERVICE_ROLE_KEY=SUPABASE_SERVICE_ROLE_KEY:latest,GROQ_API_KEY=GROQ_API_KEY:latest"
```

Retrieve the deployed backend URL and test `/api/health`:

```bash
export BACKEND_URL=$(gcloud run services describe "$SERVICE_NAME" --region="$REGION" --format='value(status.url)')
curl "${BACKEND_URL}/api/health"
```

---

## 5. Build & Deploy Frontend to Firebase Hosting

Vite reads `VITE_*` variables at build time from `frontend/`. Create `frontend/.env.production` (do not commit this file):

```env
VITE_SUPABASE_URL="https://YOUR_PROJECT_REF.supabase.co"
VITE_SUPABASE_ANON_KEY="YOUR_SUPABASE_ANON_KEY"
VITE_API_URL="https://YOUR_CLOUD_RUN_URL/api"
```

Build the frontend and deploy with Firebase Hosting:

```bash
npm run build --workspace=frontend
firebase login
firebase use --add "$PROJECT_ID"
firebase deploy --only hosting
```

---

## 6. Lock Down CORS & Supabase Auth URLs

1. Restrict Cloud Run CORS to your Firebase Hosting domains:

```bash
gcloud run services update "$SERVICE_NAME" \
  --region="$REGION" \
  --update-env-vars="CORS_ORIGIN=https://${PROJECT_ID}.web.app,https://${PROJECT_ID}.firebaseapp.com"
```

2. In your **Supabase Dashboard -> Authentication -> URL Configuration**, add `https://${PROJECT_ID}.web.app` to **Site URL** and **Redirect URLs**.
