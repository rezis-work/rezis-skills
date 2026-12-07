---
name: docker-deploy
description: >-
  Deploy a containerized app with Docker Swarm: docker stack deploy, health
  checks, start-first rolling updates, and secrets mounted as files. Use when
  productionizing a Compose file onto a VM, adding zero-downtime updates, or
  wiring Swarm secrets. Not for local docker compose up.
---

# Deploying with Docker Swarm

The course deploys the demo app to one cloud VM with Swarm (4:07:17). Railway and Kubernetes are mentioned as other targets and are not specified here. Compose is the right local tool and a poor production supervisor: a new image means stop then start (downtime), there is no rollback, secrets are plain environment variables, and the project is stuck on one host. Healthchecks and `docker compose` as a plugin did land later; the course still treats Swarm as the step up because of rolling updates and secrets.

A single-node Swarm is `docker swarm init`. It feels like Compose. The scheduling, the secret store, and the update order are the parts that matter. Multi-node volumes need a volume plugin (CSI support was new when the course was filmed). The course does not configure that, and a Postgres data directory on one node's local disk will not follow a rescheduled task. For data you cannot lose, use a managed database or a volume plugin you have restored from backup. The course says this outright.

## What the course changed from the Compose file

Reference: `references/stack.swarm.yml`.

- Delete the Vite dev service.
- Delete `build:`. Swarm does not build. Push an immutable tag first (`container-registries`) and set `image:`.
- Add `version: "3.8"` if `docker stack deploy` complains. Compose v2 local files omit `version`; stack deploy still parses the legacy schema. The course set `3.7`.
- Delete `restart:`. Stack deploy warns that Swarm ignores it. Tasks are restarted by the orchestrator; use `deploy.restart_policy` if you need a limit.
- Add `deploy.update_config.order: start-first` so the new task is up before the old one is killed. `stop-first` is the opposite. `deploy.replicas` is the scale (the course set the Go API to 2).
- Add a `healthcheck`. Swarm will not route to the new task, and will not stop the old one, until the check passes. `docker ps` shows `starting`, then `healthy`.
- Move credentials to secrets. `external: true` means the secret already exists and is not defined in git.

```bash
printf '%s' 'the-password' | docker secret create postgres-passwd -
printf '%s' 'postgres://postgres:the-password@db:5432/postgres' | docker secret create database-url -
docker stack deploy -c stack.swarm.yml example-app
docker service ls
docker stack ps example-app
docker stack rm example-app
```

`echo -n` is how the course first wrote the secret and accidentally stored the letters `-n`. `printf '%s'` does not add a newline and does not take a flag that can be eaten by the pipe.

The service sees the secret as a file: `/run/secrets/database-url` and `/run/secrets/postgres-passwd`. The app reads `DATABASE_URL_FILE` (or `POSTGRES_PASSWORD_FILE` for the official Postgres image) and falls back to the environment variable for local Compose. Do not commit the secret values. The sample Makefile in the course used a placeholder password on purpose.

Postgres also needs `PGUSER` set when the password comes from a file, which is why the course's service sets `PGUSER=postgres`.

## Healthchecks

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://127.0.0.1:8080/ping"]
  interval: 30s
  timeout: 5s
  retries: 3
  start_period: 10s
```

- `CMD` runs the binary directly. `CMD-SHELL` runs a shell. `scratch` images have no shell, so the Go healthcheck is a static binary: `["CMD", "/healthcheck"]`.
- The Node image has no curl. The course added a small `healthcheck.js` (`node /usr/src/app/healthcheck.js`) that GETs `/ping` and exits non-zero unless the status is 200.
- Nginx in the course already had curl and a `/ping` location that returns 200. Confirm the tag you pin still contains curl (`dockerfile-authoring`).
- Postgres: `["CMD-SHELL", "pg_isready -U postgres"]`.
- `start_period` is how long a failing check does not count as a failure, so a slow boot is not killed.

`init: true` stays a service-level field, next to `deploy`, not inside it.

`read_only: true` on the stateless APIs matches the security module. Do not set it on Postgres. `docker stack deploy` ignores the short `tmpfs:` key. If the read-only process still needs `/tmp`, add a long mount (`type: tmpfs`, `target: /tmp`), which is what the reference file does.

## One VM, the way the course did it

1. Create a VM (the course used Ubuntu on a small instance) with a public IP and an SSH key.
2. Firewall: inbound 22, 80, and 443. The course also opened 3000 and 8080 to hit the APIs directly. Close those if the nginx service is the only public route. Multi-node Swarm also needs 2377/tcp, 7946/tcp+udp, and 4789/udp between nodes. A single node does not.
3. Install Docker Engine. The course piped `https://get.docker.com` to a shell. Read the script, or use the distro packages from the Docker docs. Let the SSH user talk to the daemon with `sudo usermod -aG docker "$USER"` and a new login. The video `chown`ed the socket; that ownership is lost the next time the daemon recreates it.
4. From the laptop, point the client at the VM and init:

```bash
export DOCKER_HOST=ssh://ubuntu@203.0.113.10
docker swarm init
```

5. Build and push the three images. Deploy the stack. `docker stack deploy` of an updated file is declarative: changing the file and deploying again converges the services.

DNS: an A record at the VM's address. The course terminated TLS at Cloudflare ("flexible") so the origin still spoke HTTP. That is only acceptable when the threat model allows an unencrypted hop from the CDN to the VM. Otherwise terminate TLS on the VM (nginx and a certificate, or an ingress proxy).

## Rolling update

Change the image tag in the stack file (a new digest, not a retagged `latest`) and `docker stack deploy` again. `start-first` plus a passing healthcheck is the zero-downtime path the course demonstrated. `deploy.update_config.failure_action: rollback` rolls back if new tasks do not become healthy. The course named rollback as a Swarm feature and did not set `failure_action` in the sample file; add it when a bad image should not stay partially applied.

```yaml
deploy:
  replicas: 2
  update_config:
    order: start-first
    failure_action: rollback
  rollback_config:
    order: start-first
```

## Checklist

- [ ] Images are in a registry the VM can pull, tagged with a commit or version, not built on the server.
- [ ] No `build:` and no `restart:` keys in the stack file.
- [ ] Every app service has a healthcheck the process can actually run (binary exists, port is the in-container port).
- [ ] `update_config.order` is `start-first` for services that must not drop traffic.
- [ ] Secrets were created with `printf`, are `external: true`, and the app reads the file.
- [ ] Postgres data is on a named volume, and you know it is pinned to this node until you add a shared volume driver.
- [ ] The firewall does not publish the database port.

## Good versus bad

```yaml
# Bad: local build, password in the file, no healthcheck, restart key Swarm rejects
services:
  api:
    build: ./api
    environment:
      DATABASE_URL: postgres://postgres:foobarbaz@db:5432/postgres
    restart: unless-stopped

# Good: see references/stack.swarm.yml
```
