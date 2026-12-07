# syntax=docker/dockerfile:1
# Pattern from the course's api-node Dockerfile.9.
# The video pinned node:19.6-bullseye-slim. Node 19 and Debian bullseye are EOL.
# 24.22 and 22.22 are supported lines. Recheck the patch, then pin the digest:
#   docker buildx imagetools inspect node:24.22-bookworm-slim

FROM node:24.22-bookworm-slim AS base

WORKDIR /usr/src/app

COPY package.json package-lock.json ./

FROM base AS dev

RUN --mount=type=cache,target=/usr/src/app/.npm \
    npm set cache /usr/src/app/.npm && \
    npm install

COPY . .

CMD ["npm", "run", "dev"]

FROM base AS production

ENV NODE_ENV=production

# Course used `npm ci --only=production`. Current npm prefers --omit=dev.
RUN --mount=type=cache,target=/usr/src/app/.npm \
    npm set cache /usr/src/app/.npm && \
    npm ci --omit=dev

USER node

# Swarm healthcheck runs `node /usr/src/app/healthcheck.js`. Delete this COPY
# if the image does not ship that script.
COPY --chown=node:node ./healthcheck/healthcheck.js ./healthcheck.js
COPY --chown=node:node ./src/ ./src/

EXPOSE 3000

CMD ["node", "src/index.js"]
