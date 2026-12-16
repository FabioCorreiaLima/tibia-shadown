# Game server image: the HTTP API and the online world (/ws) in one process.
# Optional: render.yaml uses Render's own Node runtime and needs no Docker.
# This image is for hosts that want one (Railway, Fly.io, your own machine).
# Every secret comes from the host's environment settings, never from this file.

FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json tsconfig.json ./
RUN npm ci
COPY src ./src
RUN npm run build && npm prune --omit=dev

FROM node:22-alpine
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3333 \
    TRUST_PROXY=true
WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY package.json ./
COPY migrations ./migrations
USER node
EXPOSE 3333
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
  CMD wget -qO- "http://127.0.0.1:${PORT}/health" > /dev/null || exit 1
# Creates any new game tables first (never touches the site's tables), then starts.
# Runs node directly (no npm) so start-up errors show in the host's logs.
CMD ["sh", "-c", "node dist/database/migrate.js && exec node dist/server.js"]
