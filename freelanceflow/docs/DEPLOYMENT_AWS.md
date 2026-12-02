# Deploying FreelanceFlow CRM on AWS (EC2 + RDS + Nginx + PM2)

- **EC2 Instance**: `freelanceflow-server` (`16.178.166.148`, `ap-southeast-2`, `t3.micro`, Ubuntu)
- **RDS PostgreSQL**: `freelanceflow-db.cfsuweuom9x2.ap-southeast-2.rds.amazonaws.com:5432` (database `freelanceflow`)
- **Reverse Proxy & SPA Host**: Nginx (`deploy/nginx-freelanceflow.conf`)
- **Process Manager**: PM2 (`deploy/ecosystem.config.cjs`)

## Overview of Steps
1. Fix key permissions & SSH into EC2 (`16.178.166.148`).
2. Run `deploy/setup-ec2.sh` to add 2 GB swap, install Node 20, Nginx, PM2, and download the AWS RDS CA bundle.
3. Upload project files to `/var/www/freelanceflow`.
4. Configure `/var/www/freelanceflow/backend/.env` and `/var/www/freelanceflow/frontend/.env.production`.
5. Install dependencies, push Prisma schema to RDS, build backend & frontend, configure Nginx, and start PM2.
6. Add `http://16.178.166.148` to Supabase Authentication Redirect URLs.
