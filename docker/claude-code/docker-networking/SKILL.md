---
name: docker-networking
description: >-
  Run containers and connect them: publish ports, user-defined bridge
  networks, service DNS, restart policies, platform, and --init. Use when
  writing docker run, publishing a port, containers cannot reach each other,
  choosing a restart policy, or running an image built for another CPU.
---

# Running containers and networking

`docker run` creates a container from an image. Compose records the same options in YAML; use this skill for the flags and the network model, and `docker-compose` when the app has more than one service. The course demos these flags from 2:33:45.

## Flags used constantly

| Flag | What it does |
| --- | --- |
| `-d`, `--detach` | Background. Prints the container id. Without it, the process owns the terminal. |
| `--name` | Fixed name. Two containers cannot share a name. Docker's random names are fine when a compose project already scopes them. |
| `--rm` | Remove the container when the process exits, so the name and the writable layer do not linger. |
| `-e`, `--env`, `--env-file` | Runtime environment. This is how the course passed `DATABASE_URL` and `POSTGRES_PASSWORD`. |
| `--init` | Docker's init becomes PID 1 and the app is a child. Use it when the process mishandles signals or zombies. `ps` then shows `docker-init` as PID 1. |
| `-i`, `-t` | `-i` keeps stdin open. `-t` allocates a TTY. `-it` together is an interactive shell. |
| `--entrypoint` | Replace the image entrypoint. Arguments replace `CMD`. |
| `--mount`, `-v` | Volume or bind mount. See `docker-volumes`. |
| `--network` | Attach to a named network. |
| `--platform` | Run an amd64 image on arm64 or the reverse, via emulation. |
| `-p`, `--publish` | `host:container`. `127.0.0.1:5432:5432` listens on loopback only. |
| `--restart` | `no` (default), `on-failure`, `always`, `unless-stopped`. |
| `--read-only` | Writable layer is read-only. Add a tmpfs if the process needs `/tmp`. |

```bash
docker run --rm -it ubuntu:22.04
docker run -d --name sleeper ubuntu:22.04 sleep 99
docker run --rm --entrypoint echo ubuntu hello
docker run --rm --env MY_ENV=hello ubuntu printenv
docker run --rm --init ubuntu ps
docker run --rm --platform linux/arm64 ubuntu:22.04 dpkg --print-architecture
docker run -d --restart unless-stopped --name db \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  -v pgdata:/var/lib/postgresql/data \
  postgres:16.16-alpine
```

`unless-stopped` and `always` restart the container even when the process exits 0. The course demonstrated that with Ubuntu's default bash, which exits immediately and is started again until you `docker stop` it. `on-failure` restarts only on a non-zero exit. A manual `docker stop` stays stopped across daemon restarts for `unless-stopped`; `always` starts it again when the daemon starts.

`--rm` and `--restart` together are not useful: a restart policy expects the container to still exist.

## Networks

`docker network ls` on a fresh engine shows `bridge`, `host`, and `none`.

- `bridge` (default): private network, NAT to publish ports. The *default* bridge does not resolve containers by name.
- A user-defined bridge (`docker network create my-network`) does DNS by container name. This is what you want for an app.
- `host`: the container shares the host network namespace. No port publishing, and the isolation the course compared to a Cheeto-lock disappears. Do not use it to "make ports easier."
- `none`: no network.

```bash
docker network create my-network
docker run -d --name db --network my-network \
  -e POSTGRES_PASSWORD=foobarbaz \
  -v pgdata:/var/lib/postgresql/data \
  postgres:16.16-alpine
docker run -d --name api-node --network my-network \
  -e DATABASE_URL=postgres://postgres:foobarbaz@db:5432/postgres \
  -p 3000:3000 \
  api-node:9
```

The hostname in the URL is the container name `db`, which DNS on `my-network` answers. The course also passed `--link db`. `--link` is legacy: it wrote `/etc/hosts` entries on the default bridge. On a user-defined network it is unnecessary. Do not add it to new commands.

From the host you use the published port (`localhost:3000`). From another container you use the container port and the DNS name (`db:5432`), not `localhost`. `localhost` inside a container is that container.

Two networks, as in the course Compose file: `frontend` for the client and the APIs, `backend` for the APIs and the database. A container can join both. The client then has no route to Postgres.

```bash
docker network connect my-network <container>
docker network disconnect my-network <container>
docker network inspect my-network
```

Connecting after the fact works. Prefer declaring the network at create time.

## Publish map

`-p 80:8080` means host port 80 forwards to port 8080 in the container. The unprivileged nginx image listens on 8080, so the course published `80:8080`. `EXPOSE` in the Dockerfile does not publish anything.

Vite's dev server and Node's inspector must bind `0.0.0.0` or the published port accepts connections the process never sees.

## Restart, health, and resources

Healthchecks, memory limits, capability drops, and read-only root filesystems are runtime security and deploy concerns. The flags exist on `docker run` (`--health-cmd`, `--memory`, `--cpus`, `--cap-drop=all`, `--read-only`, `--security-opt`). For a single local container, set them on `docker run`. For the demo app's production shape, set them in the Swarm file (`docker-deploy`) rather than inventing a second source of truth.

## Good versus bad

```bash
# Bad: default bridge, so the name "db" does not resolve; port open on every interface
docker run -d --name api -e DATABASE_URL=postgres://postgres:x@db:5432/postgres -p 5432:5432 api

# Good: user-defined network, DB not published except to loopback if you need a GUI
docker network create app
docker run -d --name db --network app -v pgdata:/var/lib/postgresql/data \
  -e POSTGRES_PASSWORD=x -p 127.0.0.1:5432:5432 postgres:16.16-alpine
docker run -d --name api --network app -e DATABASE_URL=postgres://postgres:x@db:5432/postgres \
  -p 127.0.0.1:3000:3000 api
```
