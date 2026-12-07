---
name: docker-compose
description: >-
  Define and run multi-service apps with Docker Compose: one YAML file for
  build, networks, ports, env, and volumes; dev versus production targets;
  bind mounts and hot reload; debugger and test overlays. Use when writing
  or editing compose.yaml, running docker compose up, wiring APIs to a
  database, or setting up a containerized development workflow.
---

# Docker Compose

`docker run` is fine for one container. For several services, put the same flags in a Compose file. Compose v2 is a plugin: `docker compose` (space), not the old `docker-compose` binary. The course's module 8 file is the model for running the demo app; module 11 adds dev targets, bind mounts, a debug overlay, and a test overlay.

The top-level `version:` key is obsolete for Compose v2 and should be omitted. `docker stack deploy` is different and still wants a legacy file; that belongs to the `docker-deploy` skill.

Templates: `references/compose.yaml` (run the built images), `references/compose.dev.yaml` (source mounted, dev stage), `references/compose.debug.yaml` and `references/compose.test.yaml` (overlays).

## Commands

```bash
docker compose build
docker compose up          # attached, color-coded logs
docker compose up -d       # detached
docker compose stop
docker compose down        # also removes the default network; add -v to drop volumes
docker compose -f compose.dev.yaml up --build
docker compose -f compose.dev.yaml -f compose.debug.yaml up --build
docker compose -f compose.dev.yaml -f compose.test.yaml run --build --rm api-node
```

A file named `compose.yaml` or `docker-compose.yml` is picked up automatically. Any other name needs `-f`. Later files override earlier ones field by field. Only write the fields that change.

`build` in Compose points at a context directory and a Dockerfile, and `target` selects a stage:

```yaml
build:
  context: ./api-node
  dockerfile: Dockerfile
  target: dev
```

## Dev workflow the course built

1. One command brings the stack up (`docker compose up --build`).
2. Bind-mount source so a save does not require an image rebuild.
3. Hot reload inside the container: Vite for the React client, nodemon (`npm run dev`) for Node, [air](https://github.com/air-verse/air) for Go. The dev image installs air; an `.air.toml` tells it what to rebuild.
4. A second compose file overrides `command` and publishes the debugger port.
5. A third compose file overrides `command` to `npm test` or `go test ./...`.
6. Production images are built in CI, not on laptops. See `container-registries`.

### Bind mount plus an anonymous volume

```yaml
volumes:
  - type: bind
    source: ./api-node
    target: /usr/src/app
  - type: volume
    target: /usr/src/app/node_modules
```

The bind mount hides the image's `node_modules` with the host directory (often empty or the wrong platform). The anonymous volume mounts over `node_modules` only, so the container keeps the modules installed in the image. The same pattern applies to `dist/`.

That anonymous volume is filled from the image the first time it is created. After a dependency change, recreate it (`docker compose down -v` for that volume, or `docker volume rm`) or the container keeps the old modules.

Go dependencies in the course lived outside the project (`GOPATH`), so the Go service only needed the source bind mount at `/app`.

### Vite inside the network

The host `vite.config` proxied `/api` to `localhost:8080` and `localhost:3000`. Inside Compose those processes are other containers. Proxy to the service names (`http://api-golang:8080`, `http://api-node:3000`) and bind-mount that config over the one baked into the image. The dev server must listen on `0.0.0.0`. If saves do not trigger a reload on Docker Desktop, the bind mount is not delivering inotify events; set Vite's `server.watch.usePolling` to true.

### Debug overlay

Node must listen on all interfaces. The default `--inspect` binds 127.0.0.1, which the host cannot reach.

```text
nodemon --inspect=0.0.0.0:9229 src/index.js
```

Publish `9229:9229`. In the editor, attach to localhost:9229. Map the local workspace to the container path (`/usr/src/app`). The course's first attempt forwarded the debugger at the app port (3000); the attach port is 9229.

Go uses Delve, installed in the dev stage:

```text
dlv debug /app/main.go --listen=:4000 --headless=true --accept-multiclient --continue --api-version=2
```

Publish `4000:4000`. Attach mode, and `substitutePath` from the host module directory to `/app`.

React Query's devtools run in the browser. Breakpoints in React itself are browser devtools, not a container port.

### Tests

Keep the dev compose file (so the toolchain and bind mounts exist) and overlay a command:

```yaml
services:
  api-node:
    command: ["npm", "run", "test"]
  api-golang:
    command: ["go", "test", "-v", "./..."]
```

Run one service so Compose does not start the whole stack as daemons: `docker compose -f compose.dev.yaml -f compose.test.yaml run --build --rm api-golang`.

## Networks and startup

Give the app its own networks instead of the default bridge. The course puts the client and both APIs on `frontend`, and the APIs plus Postgres on `backend`, so the browser tier cannot open a connection to the database. Service names are DNS names on those networks (`DATABASE_URL=postgres://postgres:secret@db:5432/postgres`).

`depends_on` in the course only waits until the dependency container has started, not until Postgres accepts connections. With a healthcheck on `db`, prefer:

```yaml
depends_on:
  db:
    condition: service_healthy
```

`docker stack deploy` ignores `depends_on`. Do not put that condition in a Swarm stack file.

`init: true` is `--init`: a tiny init is PID 1 and reaps zombies and forwards signals. The course set it on the app services.

`restart: unless-stopped` is correct for local Compose. Swarm rejects the `restart` key; remove it before `docker stack deploy`.

## What does not belong in the local dev file

- Registry tags you intend to roll out (build locally, or pull a tag on purpose).
- Production secrets in environment variables. The dev file in the course uses `POSTGRES_PASSWORD` and `DATABASE_URL` because Compose has no encrypted secrets. Swarm secrets are files under `/run/secrets`. See `docker-deploy`.
- The Vite dev server in a production or preview deploy. Ship the nginx stage.

## Ephemeral environments

The course's sponsor demo (Shipyard) turns a Compose file into a short-lived environment per pull request. Routing is labels on services, not a separate proxy file:

```yaml
labels:
  shipyard.primary-route: "true"
  shipyard.route: /
```

```yaml
labels:
  shipyard.route: /api/node/
  shipyard.route.rewrite: "true"
```

`route.rewrite` strips the prefix because the API itself serves `/`, not `/api/node`. Named volumes on the base environment are snapshotted into PR environments, which is how seeded database state showed up on the next environment. Any similar preview system needs the same three facts: which service is the public route, how paths map onto containers, and which volumes must be copied rather than started empty.
