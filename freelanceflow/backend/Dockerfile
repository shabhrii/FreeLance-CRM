# syntax=docker/dockerfile:1

FROM node:20-alpine AS builder
RUN apk add --no-cache openssl
WORKDIR /app

# Copy Prisma schema (referenced at ../database/prisma/schema.prisma from /app/backend)
COPY database/prisma ./database/prisma

# Install all dependencies for Prisma generation and TypeScript compilation
WORKDIR /app/backend
COPY backend/package.json backend/package-lock.json ./
RUN npm ci

# Generate Prisma Client and build TypeScript
COPY backend/tsconfig.json ./
COPY backend/src ./src
RUN npx prisma generate --schema=../database/prisma/schema.prisma && npm run build

FROM node:20-alpine AS runner
RUN apk add --no-cache openssl
WORKDIR /app/backend

ENV NODE_ENV=production
ENV PORT=8080

# Install production dependencies only, then copy generated Prisma client & compiled JS
COPY backend/package.json backend/package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force
COPY --from=builder /app/backend/node_modules/.prisma ./node_modules/.prisma
COPY --from=builder /app/backend/dist ./dist
COPY --from=builder /app/database/prisma ../database/prisma

EXPOSE 8080
USER node
CMD ["node", "dist/index.js"]
