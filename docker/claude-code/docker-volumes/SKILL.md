---
name: docker-volumes
description: >-
  Persist container data with named volumes and bind mounts, and decide what
  belongs in the image versus the writable layer. Use when data disappears
  after the container is removed, mounting database files, choosing a volume
  or a bind mount, debugging slow Docker Desktop mounts, or writing volume
  blocks in Compose.
---

# Volumes and container data

Anything written inside a container at runtime lands in a thin writable layer on top of the image's read-only layers. Delete the container and that layer is gone. `--rm` deletes it on exit. A stopped container still has its writable layer until `docker rm`.

Three cases:

1. Dependencies and config known at build time. Put them in the image (`RUN`, `COPY`). Do not `docker exec` an install and expect the next container to have it.
2. Data created at runtime that must outlive the container (database files, uploads). Mount a volume or a bind mount.
3. Source code you are editing. Bind-mount the project. That is a dev-workflow use of the same mechanism; see `docker-compose`.

The course walks through this at 48:06 with an Ubuntu shell, `ping`, a file under `/my-data`, then Postgres at `/var/lib/postgresql/data`.

## Named volume

Docker manages the directory. On a Linux engine it is `/var/lib/docker/volumes/<name>/_data`. On Docker Desktop that path is inside the Linux VM, not on the Mac or Windows disk.

```bash
docker volume create my-volume
docker run --rm -it \
  --mount type=volume,source=my-volume,target=/my-data \
  ubuntu:22.04
```

Short form, same thing: `-v my-volume:/my-data`.

Create the volume implicitly by using a new name. Prefer an explicit name. Anonymous volumes (a target and no source) show up as hashes in `docker volume ls` and are easy to lose.

```bash
docker volume ls
docker volume inspect my-volume
docker volume rm my-volume          # refuses if a container still has it mounted
docker volume prune                 # deletes every volume no container uses
```

`docker compose down` does not remove named volumes. `docker compose down -v` does.

## Bind mount

The source is a host path. Writes are visible on the host immediately, and the other way around.

```bash
mkdir -p my-data
docker run --rm -it \
  --mount type=bind,source="$(pwd)/my-data",target=/my-data \
  ubuntu:22.04
```

Short form: `-v "$(pwd)/my-data":/my-data`.

Docker's own guidance, which the course repeats: prefer a named volume. A bind mount on Docker Desktop crosses from the host into the VM, and heavy read/write (a database, a huge `node_modules` tree) is slower. Use a bind mount when you need to see the files, inject a config, or live-reload source.

A config file the official image does not already contain is a bind mount. Postgres, as in the course:

```bash
docker run -d --name db \
  -v pgdata:/var/lib/postgresql/data \
  -v "$PWD/postgres.conf":/etc/postgresql/postgresql.conf \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  postgres:16.16-alpine \
  -c config_file=/etc/postgresql/postgresql.conf
```

The course image was `postgres:15.1-alpine`. Pin the major you mean to run; `16.16-alpine` is a current 16.x tag, not a promise about the next major.

Official images document the data directory and the required environment variables. Postgres refuses to start without `POSTGRES_PASSWORD`. MongoDB in the course stored data at `/data/db` and took `MONGO_INITDB_ROOT_USERNAME` and `MONGO_INITDB_ROOT_PASSWORD`. Read the image's Hub page rather than guessing the path.

## Looking inside the Desktop VM

The course uses Justin Cormack's image to enter the VM namespaces (PID 1). It is privileged and trusts that image. Do it only to see where a volume landed, not as a habit.

```bash
docker run -it --rm --privileged --pid=host \
  justincormack/nsenter1@sha256:5af0be5e42ebd55eea2c593e4622f810065c3f45bb805eaacf43f08f3d06ffd8
```

Then `ls /var/lib/docker/volumes/my-volume/_data`.

## Compose

```yaml
services:
  db:
    image: postgres:16.16-alpine
    volumes:
      - pgdata:/var/lib/postgresql/data
volumes:
  pgdata:
```

A bind mount in the long syntax:

```yaml
volumes:
  - type: bind
    source: ./api-node
    target: /usr/src/app
  - type: volume
    target: /usr/src/app/node_modules
```

The second entry is an anonymous volume that hides the host's `node_modules`. See `docker-compose`.

## Checklist

- [ ] Runtime data that must survive `docker rm` is on a named volume, not the writable layer.
- [ ] The mount target is the path the process actually writes (Postgres: `/var/lib/postgresql/data`).
- [ ] Database ports published for local use are bound to `127.0.0.1`, not `0.0.0.0`.
- [ ] Bind mounts are for source, config, and credentials the process must read from disk. They are not the default for database files on Docker Desktop.
- [ ] `.dockerignore` still excludes `node_modules` so a later `COPY` does not bake the host modules into the image.
- [ ] `docker volume prune` is not run against a machine whose stopped stacks still hold data you need. Prune only removes volumes no container references, including stopped ones, but a removed container releases the reference.

## Good versus bad

```bash
# Bad: database files live only in the writable layer
docker run -d -e POSTGRES_PASSWORD=foobarbaz postgres:16.16-alpine

# Good
docker run -d --name db \
  -v pgdata:/var/lib/postgresql/data \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  postgres:16.16-alpine
```

Changing files in a running container and calling `docker commit` is how the writable layer gets frozen into an unrepeatable image. Change the Dockerfile instead.
