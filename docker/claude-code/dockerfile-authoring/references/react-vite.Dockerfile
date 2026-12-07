# syntax=docker/dockerfile:1
# Pattern from the course's client-react Dockerfile.5.
# Dev server: stop at the build stage and run `npm run dev` (see compose skill).
# Production: static files on unprivileged nginx, which listens on 8080.
# The course image was nginxinc/nginx-unprivileged:1.23-alpine-perl because that
# tag included curl for a /ping healthcheck. 1.31.7-alpine-perl is a current tag
# of the same image. Confirm curl is still in it before relying on that healthcheck.
# COPY source is an absolute path. The published course file omitted the leading slash.

FROM node:24.22-bookworm-slim AS build

WORKDIR /usr/src/app

COPY package.json package-lock.json ./

RUN --mount=type=cache,target=/usr/src/app/.npm \
    npm set cache /usr/src/app/.npm && \
    npm ci

COPY . .

RUN npm run build

FROM nginxinc/nginx-unprivileged:1.31.7-alpine-perl AS production

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --link --from=build /usr/src/app/dist/ /usr/share/nginx/html

EXPOSE 8080
