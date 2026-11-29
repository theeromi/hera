# syntax=docker/dockerfile:1
# HERA: one container serves the web console and the backend on port 8787, with one data folder (/data).

ARG NODE_VERSION=24.22.2

# Compile the backend once on the build machine. Its runtime packages (express, cors) are plain
# JavaScript, so the same files go into the amd64 and arm64 images.
FROM --platform=$BUILDPLATFORM node:${NODE_VERSION}-alpine AS build
WORKDIR /app
COPY backend/package.json backend/package-lock.json backend/tsconfig.json ./
RUN npm ci
COPY backend/src ./src
RUN npm run build && npm prune --omit=dev

# The image. openssh-client is how HERA reads (and, with your approval, acts on) your hosts.
FROM node:${NODE_VERSION}-alpine
RUN apk add --no-cache openssh-client
WORKDIR /app
ENV NODE_ENV=production \
    PORT=8787 \
    HERA_DATA_DIR=/data \
    HERA_FRONTEND_DIR=/app/frontend
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY backend/package.json ./
COPY frontend ./frontend
RUN mkdir -p /data && chown node:node /data
USER node
VOLUME /data
EXPOSE 8787
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s \
  CMD ["node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}/health`).then((r) => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
CMD ["node", "dist/server.js"]
