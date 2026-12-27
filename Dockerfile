# syntax=docker/dockerfile:1

# Node and Alpine are pinned together: the runtime stage copies the
# `node` binary out of the official image onto a bare Alpine base, so
# both must ship the same musl / libstdc++ ABI. Bump them as a pair.
ARG NODE_IMAGE=node:24-alpine3.25
ARG ALPINE_IMAGE=alpine:3.25

# ---------------------------------------------------------------
# Stage 1 — install dependencies (cached until package*.json change)
# ---------------------------------------------------------------
FROM ${NODE_IMAGE} AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm \
    npm ci --no-audit --no-fund

# ---------------------------------------------------------------
# Stage 2 — build
#
# NEXT_PUBLIC_* values are inlined into the client bundle at build
# time, so they must be provided as build args (docker-compose.yml
# forwards them from .env.local). Server-only secrets (service role
# key, ENCRYPTION_KEY, META_APP_SECRET, ...) are read at runtime and
# must NOT be baked into the image.
# ---------------------------------------------------------------
FROM ${NODE_IMAGE} AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .

ARG NEXT_PUBLIC_SUPABASE_URL
ARG NEXT_PUBLIC_SUPABASE_ANON_KEY
ARG NEXT_PUBLIC_SITE_URL
ARG NEXT_PUBLIC_APP_LOCALE=en
ENV NEXT_PUBLIC_SUPABASE_URL=$NEXT_PUBLIC_SUPABASE_URL \
    NEXT_PUBLIC_SUPABASE_ANON_KEY=$NEXT_PUBLIC_SUPABASE_ANON_KEY \
    NEXT_PUBLIC_SITE_URL=$NEXT_PUBLIC_SITE_URL \
    NEXT_PUBLIC_APP_LOCALE=$NEXT_PUBLIC_APP_LOCALE \
    NEXT_TELEMETRY_DISABLED=1

# Drop source maps from the server bundle: nothing reads them at runtime.
RUN npm run build \
 && find .next/standalone -name '*.map' -delete

# ---------------------------------------------------------------
# Stage 3 — minimal runtime (standalone output)
#
# A bare Alpine base plus the `node` binary only: no npm, npx,
# corepack, yarn or C headers, which the standalone server never
# uses. libstdc++ (which pulls libgcc) is the binary's only runtime
# dependency besides musl. busybox `wget` stays available for
# platform health checks and scheduled cron pings.
# ---------------------------------------------------------------
FROM ${ALPINE_IMAGE} AS runner
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0

RUN apk add --no-cache libstdc++ \
 && addgroup -S -g 1001 nextjs \
 && adduser -S -u 1001 -G nextjs nextjs

COPY --from=builder /usr/local/bin/node /usr/local/bin/node
COPY --from=builder --chown=nextjs:nextjs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nextjs /app/.next/static ./.next/static
COPY --from=builder --chown=nextjs:nextjs /app/public ./public

USER nextjs
EXPOSE 3000
CMD ["node", "server.js"]
