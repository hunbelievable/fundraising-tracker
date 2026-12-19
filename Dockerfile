# ============================================================
# M4K Fundraising Tracker — Dockerfile
# Multi-stage build: build stage + lean production stage
# Final image is ~200MB instead of 1GB+
# ============================================================

# ── Stage 1: Dependencies ────────────────────────────────────
FROM node:20-alpine AS deps
WORKDIR /app
# git is needed for the mustache-historian GitHub dependency
RUN apk add --no-cache git
COPY package.json package-lock.json* ./
RUN git config --global url."https://github.com/".insteadOf ssh://git@github.com/ \
 && npm ci

# ── Stage 2: Build ───────────────────────────────────────────
FROM node:20-alpine AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# ── Stage 3: Production runner ───────────────────────────────
FROM node:20-alpine AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

RUN addgroup -S m4k && adduser -S m4k -G m4k

COPY --from=builder /app/.next/standalone ./
RUN if [ -d "/app/public" ]; then cp -r /app/public ./public; fi
COPY --from=builder /app/.next/static ./.next/static

# mustache-historian reads its CSVs from disk at runtime; copy them
# explicitly so they are present whatever Next's file tracing picks up.
COPY --from=builder /app/node_modules/mustache-historian/data ./node_modules/mustache-historian/data

RUN chown -R m4k:m4k /app
USER m4k

EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["node", "server.js"]
