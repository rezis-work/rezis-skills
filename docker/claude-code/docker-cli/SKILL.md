---
name: docker-cli
description: >-
  Inspect and clean up Docker objects: images, containers, volumes, networks,
  logs, exec, history, and prune. Use when a container is crashing, disk is
  full of images, you need logs or a shell in a running container, or you are
  looking up a docker CLI subcommand.
---

# Docker CLI and object management

Four object types show up in almost every session: images, containers, volumes, networks. `docker --help` and `docker <command> --help` are the reference the course (3:06:58) tells you to use. Prefer the explicit form (`docker container ls`) when teaching or scripting; the short form (`docker ps`) is the same command.

## When a container is misbehaving

1. `docker ps -a` — running and stopped. Without `-a`, stopped containers are hidden.
2. `docker logs --tail 100 <name>` — add `-f` to follow. `docker logs` and `docker container logs` are the same.
3. `docker inspect <name>` — JSON. For a network problem, look at `NetworkSettings`. `docker inspect -f '{{.State.Status}} {{.State.Error}}' <name>` prints one field.
4. `docker top <name>` — processes inside, from the host. No shell required.
5. `docker exec -it <name> sh` — a new process in a running container. `docker attach` connects to the container's existing stdin/stdout instead; detach with Ctrl-P Ctrl-Q, because Ctrl-C can signal the app.
6. `docker diff <name>` — files changed in the writable layer. If the fix is only there, it will vanish with the container. Put it in the Dockerfile.
7. `docker stats` — live CPU and memory. A memory limit kill (OOM) shows up as a non-zero exit after the container was otherwise healthy.

`docker kill` sends SIGKILL. `docker stop` sends SIGTERM, then SIGKILL after a grace period. Stop first.

`docker wait <name>` blocks until exit and prints the code. Useful in scripts.

## Images

```bash
docker image ls
docker image history <image>     # layers, including the base image's
docker image inspect <image>
docker image tag src:old dst:new
docker image rm <image>          # fails if a container still references it
docker image prune               # dangling images (no tag)
docker image prune -a            # every image no container uses; destructive
docker pull namespace/app:1.4.2
docker push namespace/app:1.4.2
```

`docker history` is how the course read back a two-line Dockerfile (`echo hello`, `echo goodbye`) on top of Ubuntu's own layers.

`docker save` / `docker load` move an image as a tar. `docker export` dumps a container filesystem and drops the layer history. Neither replaces a registry.

`docker commit` turns the writable layer into an image. Do not use it to capture an `apt-get install` you ran by hand. The next build will not know about it.

`docker scan` was Snyk inside the Docker CLI. It is gone. Scan with Trivy or Docker Scout; see `container-security`.

## Volumes and networks

```bash
docker volume create my-volume
docker volume ls          # names you chose, plus anonymous hashes
docker volume inspect my-volume
docker volume rm my-volume
docker volume prune

docker network ls
docker network create my-network
docker network inspect my-network
docker network connect my-network <container>
docker network disconnect my-network <container>
docker network rm my-network
docker network prune
```

Named volumes are the ones to keep. Anonymous volumes are usually leftovers from a compose `target:` mount over `node_modules`. Inspect before pruning if a stopped database container might still point at one. `docker volume rm` will not delete a volume a container (including a stopped one) is using.

## Disk

```bash
docker system df
docker system df -v
```

Reclaim in this order: stopped containers you recognize (`docker container prune`), dangling images (`docker image prune`), build cache (`docker builder prune`), then unused volumes (`docker volume prune`). `docker system prune -a --volumes` removes all of that, including unused named volumes. Do not run it on a machine whose databases live in local volumes unless those volumes are still referenced by a container you intend to keep.

## Compose and Swarm objects

This skill is the local engine. Stacks and services are a different set:

```bash
docker compose ps
docker compose logs -f api-node
docker service ls
docker service logs <service>
docker stack ps <stack>
```

A container name like `example-app_api-node.1.<id>` is a Swarm task. `docker logs` still works on the container id. Updating the service is `docker stack deploy`, not `docker restart`, or the next deploy will recreate the old spec.

## Good versus bad

```bash
# Bad: prune everything because the disk is full, including the database volume
docker system prune -a --volumes -f

# Good: see what is large, then remove the objects you named
docker system df -v
docker container rm $(docker ps -aq --filter status=exited)
docker image prune
```
