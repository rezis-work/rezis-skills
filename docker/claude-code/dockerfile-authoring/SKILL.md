---
name: dockerfile-authoring
description: >-
  Write and optimize Dockerfiles: pin the base image, order layers so the
  cache survives source edits, add a .dockerignore, use multi-stage builds,
  BuildKit cache mounts, a non-root user, and exec-form CMD. Use when creating
  or reviewing a Dockerfile, shrinking an image, speeding up docker build,
  containerizing a Node API, a Go binary, or a Vite/React static site, or
  choosing Alpine versus Debian slim versus scratch.
---

# Dockerfile authoring

A Dockerfile is the recipe. The build context is the directory (or URL) sent to the daemon. `docker build` walks the recipe and produces an image. Each instruction adds a layer on an overlay filesystem. A container is a runnable instance of that image (class versus instance).

Course source: DevOps Directive, [Complete Docker Course](https://www.youtube.com/watch?v=RqTEHSBrYFw) (building images starts at 1:28:37). Companion files: [module 06](https://github.com/sidpalas/devops-directive-docker-course/tree/main/06-building-container-images). Templates in `references/` follow that course's final shape and correct two path bugs in the published files (see below).

When you write a Dockerfile, start from `references/node.Dockerfile`, `references/golang.Dockerfile`, or `references/react-vite.Dockerfile` and adapt. Save `references/dockerignore` as `.dockerignore` next to the build context. Save `references/nginx.conf` next to the React Dockerfile.

## Order of work

1. Make a naive image that runs.
2. Then tighten security, build speed, and clarity. Do not start by micro-optimizing a file that does not build.

## Checklist

- [ ] `# syntax=docker/dockerfile:1` when using `RUN --mount` or `COPY --link`.
- [ ] Base image is pinned to a specific tag. For anything you ship, append `@sha256:<digest>` from `docker buildx imagetools inspect <image>:<tag>`. Never ship `latest` or an untagged name (Docker treats that as `latest`).
- [ ] Dependencies are copied and installed before the rest of the source, so a code change does not bust the dependency layer.
- [ ] `.dockerignore` excludes `node_modules`, build output, `.git`, and local env files. Host `node_modules` are the wrong OS/arch and must not be copied in.
- [ ] `WORKDIR` is set. The course uses `/usr/src/app` for Node and `/app` for Go.
- [ ] Production stage does not install dev dependencies and does not run the dev server (`npm run dev`, `go run`, Vite).
- [ ] `CMD` is exec form (`["node", "index.js"]`). Shell form makes a shell PID 1 and swallows signals.
- [ ] Process runs as a non-root user. Official Node images already have `node`. Scratch images need a copied `/etc/passwd` plus `USER`.
- [ ] `EXPOSE` documents the port. It does not publish it.
- [ ] Secrets used at build time are `RUN --mount=type=secret`, never `ARG` or `ENV`. `ARG` values remain in image history.
- [ ] Language lockfiles are installed exactly (`npm ci`, `go mod download` from `go.sum`).
- [ ] One `RUN` for steps that always execute together (example: `apt-get update` and `apt-get install` in the same layer, then delete apt lists in that same layer).
- [ ] Final stage is only what the process needs at runtime. Compilers stay in an earlier stage.

## Good versus bad

```dockerfile
# Bad: floating tag, root, dev server, cache busted by copying source first
FROM node
COPY . .
RUN npm install
CMD npm run dev
```

```dockerfile
# Good: pin, install from the lockfile first, production command, non-root
FROM node:24.22-bookworm-slim
WORKDIR /usr/src/app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --omit=dev
COPY --chown=node:node ./src ./src
USER node
EXPOSE 3000
CMD ["node", "src/index.js"]
```

The course's Node progression (Ubuntu plus apt, then `node:latest` near 1 GB, then Alpine near 200 MB, then lockfile-first copy, `npm ci --only=production`, `USER node`, cache mount) is the teaching sequence. The published final file is `node:19.6-bullseye-slim`, not Alpine. Node still treats Alpine (musl) as a risky default; prefer a Debian slim variant unless you have a reason to use musl. Node 19 and Debian bullseye are end of life. Pin a supported Node LTS on a current Debian slim tag, then a digest. `node:24.22-bookworm-slim` and `node:22.22-bookworm-slim` are real tags; recheck the patch before you commit it.

`npm ci --only=production` is what the 2023 course ran. Current npm prefers `npm ci --omit=dev`. Setting `ENV NODE_ENV=production` before `npm ci` also skips devDependencies. Set that env only in the production stage so the dev stage still installs nodemon.

## Cache

Order instructions from least frequently changed to most frequently changed: base image, OS packages, lockfiles, dependency install, then source.

BuildKit cache mounts keep downloaded packages across builds even when the layer is invalidated:

```dockerfile
RUN --mount=type=cache,target=/usr/src/app/.npm \
    npm set cache /usr/src/app/.npm && \
    npm ci --omit=dev
```

```dockerfile
RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    go mod download
```

`COPY --link` (needs the syntax directive, course used `docker/dockerfile:1.5`) stores the copy in its own layer so changing the second-stage base does not invalidate it. The source path must be absolute. The course's React file has `COPY --link --from=build usr/src/app/dist/ ...` with no leading slash, which is relative to `WORKDIR` and looks in the wrong directory. Use `/usr/src/app/dist/`.

## Multi-stage

Name stages with `AS`. `docker build --target dev` builds that stage. The last stage is the default.

- Go: build on `golang:*` (Debian, which has a linker), compile a static binary, copy it onto `scratch`. The course cut an image from about 500 MB to about 17 MB this way.
- React/Vite: `npm run build` on Node, then copy `dist/` into `nginxinc/nginx-unprivileged`. That image listens on 8080, not 80, because an unprivileged user cannot bind ports below 1024. The course's official nginx image was about 23 MB and ran as root; the unprivileged image was about 76 MB and is the one to ship.
- The build stage can be a larger Debian image. Only the final stage's size and attack surface matter.

Go static linking, as filmed (needs gcc, which Alpine did not have, so the build stage is Debian):

```dockerfile
RUN go build \
    -ldflags="-linkmode external -extldflags -static" \
    -tags netgo \
    -o /out/api .
```

`CGO_ENABLED=0` is the simpler equivalent and does not need an external linker. The course added `-tags netgo` because networking broke without it under their link flags. `CGO_ENABLED=0` uses the pure-Go resolver by default. The course's `-o healthcheck` writes `/app/healthcheck`, which collides with the `healthcheck/` source directory, while the `COPY` looks for `/app/healthcheck/healthcheck`. Write binaries to `/out/` and copy those paths.

`scratch` has no shell, no package manager, and no CA certificates. Copy `/etc/ssl/certs/ca-certificates.crt` from the build stage if the process calls HTTPS.

## Base image choice

Size is the lower bound of the final image, not the only criterion. Also weigh libc compatibility, whether you can debug or install packages, and known CVEs (re-scan; do not trust a 2023 count).

The course compared, for Node: full Debian (large, easy, more CVEs), slim (much smaller, fewer utilities), Alpine (small, musl, called experimental by Node), Google distroless (no shell or package manager, language LTS builds), and Chainguard (small, low CVE count, stricter). Slim Debian was his general-purpose recommendation. Chainguard or distroless when you want a locked-down runtime.

## Instructions worth knowing

| Instruction | Use |
| --- | --- |
| `FROM` | Base or previous stage. Pin it. |
| `WORKDIR` | Default directory for `RUN`, `COPY`, `CMD`. |
| `COPY` | Files from the context or `--from` a stage. Prefer `COPY` over `ADD` (ADD also unpacks URLs and archives). |
| `RUN` | Build-time command. Exec form or shell form. Heredoc groups lines into one layer: `RUN <<EOF` ... `EOF`. |
| `ENV` | Set for build and runtime. |
| `ARG` | Build time only, overridable with `--build-arg`. Still stored in history. Not for secrets. |
| `USER` | User for later `RUN` and the container process. |
| `EXPOSE` | Documentation. |
| `LABEL org.opencontainers.image.authors` | OCI image metadata. Also `source`, `revision`, `version`. |
| `CMD` | Default process. Replaced by arguments to `docker run`. |
| `ENTRYPOINT` | Executable that always runs. `docker run` arguments append. `--entrypoint` replaces it and drops `CMD`. |

For an application that always starts the same way, put the whole command in `CMD` and skip `ENTRYPOINT`. Use `ENTRYPOINT` for a utility image that expects extra arguments (`jq`, `cowsay`).

Build-time secret (not baked into a layer):

```dockerfile
RUN --mount=type=secret,id=npmrc,target=/root/.npmrc npm ci
```

```bash
docker build --secret id=npmrc,src=$HOME/.npmrc .
```

## Multi-arch

```bash
docker buildx build --platform linux/amd64,linux/arm64 -t ghcr.io/OWNER/app:1.2.3 --push .
```

Buildx uses QEMU to build architectures other than the host. Needed for Apple Silicon laptops and cheaper ARM cloud VMs. Details of tagging and registries are in the `container-registries` skill.

## Build command

```bash
docker build -f Dockerfile -t app:dev --target dev .
docker build -f Dockerfile -t app:1.2.3 --target production .
```

The context path is the last argument. A Dockerfile outside the context is fine (`-f`); files outside the context cannot be `COPY`'d.
