# Docker skills and course guide

Agent skills and a chapter-by-chapter guide for [Complete Docker Course - From BEGINNER to PRO! (Learn Containers)](https://www.youtube.com/watch?v=RqTEHSBrYFw) by [DevOps Directive](https://www.youtube.com/channel/UC4MdpjzjPuop_qWNAvR23JA) (Sid Palas). The video is 4 hours 44 minutes (17,060 seconds), uploaded 2023-04-25.

The skills are procedures an agent follows while editing a repo. This file is the course, compressed: why each idea exists, the commands the video runs, and where a 2023 detail has moved. It is not a transcript.

Sources, in the order to trust them when they disagree:

1. The video. Timestamps below open the moment: `https://youtu.be/RqTEHSBrYFw?t=<seconds>`.
2. The companion repo, [sidpalas/devops-directive-docker-course](https://github.com/sidpalas/devops-directive-docker-course), which is the code on screen. A few published paths do not match the commands (called out in the Dockerfile skill).
3. The written course: [courses.devopsdirective.com](https://courses.devopsdirective.com/docker-beginner-to-pro/lessons/00-introduction/01-main).

Two bonus videos (Railway and Kubernetes) are outside this guide. Swarm is the deploy path the main video actually performs.

## Install the skills

Skills live in tool-specific trees so you can copy one tree and have a valid skills directory. They are not loaded automatically from this repository, because Cursor and Claude Code only scan `.cursor/skills/` and `.claude/skills/` (and a few user-level folders), not `docker/cursor/`.

Cursor also reads `.claude/skills/` in a project. If you install both trees into the same repo, Cursor will see every skill twice. Install the tree for the tool you are using.

**Cursor, this project**

```bash
mkdir -p .cursor/skills
cp -R docker/cursor/. .cursor/skills/
```

**Cursor, every project on this machine**

```bash
mkdir -p ~/.cursor/skills
cp -R docker/cursor/. ~/.cursor/skills/
```

User-level Cursor skills stay on that computer. A cloud agent or an SSH session does not receive `~/.cursor/skills/`; put the skills in the repo for those.

**Claude Code, this project**

```bash
mkdir -p .claude/skills
cp -R docker/claude-code/. .claude/skills/
```

**Claude Code, every project on this machine**

```bash
mkdir -p ~/.claude/skills
cp -R docker/claude-code/. ~/.claude/skills/
```

Restart the session (or open a new chat) so the tool reloads skills. Each skill is a folder with `SKILL.md`. The folder name is the skill name. Invoke it with `/dockerfile-authoring` and the rest, or mention the task in ordinary language. The `description` in the frontmatter is what the agent uses to decide the skill applies.

The two trees are the same instructions. Only the parent directory differs.

## The skills

| Skill | Use it when you are |
| --- | --- |
| `dockerfile-authoring` | Writing or reviewing a Dockerfile, shrinking an image, speeding up `docker build`, or containerizing Node, Go, or a Vite/React app. Templates: Node, Go, React/nginx, `.dockerignore`, nginx config. |
| `docker-compose` | Defining a multi-service app, a dev stack with bind mounts and hot reload, a debug overlay, or in-container tests. |
| `docker-volumes` | Deciding why a file disappeared with the container, mounting Postgres data, or choosing a named volume versus a bind mount. |
| `docker-networking` | Writing `docker run`, publishing ports, putting containers on a network, picking a restart policy, or running another CPU architecture. |
| `container-registries` | Logging in, tagging, pushing to Docker Hub or GHCR, pinning a digest, or adding a GitHub Actions build-and-push job. |
| `container-security` | Reviewing image and runtime hardening, scanning with Trivy, Docker Scout, or Snyk, dropping capabilities, or keeping secrets out of layers. |
| `docker-cli` | Debugging a crashing container, reading logs, reclaiming disk, or looking up image, container, volume, and network subcommands. |
| `docker-deploy` | Turning a Compose file into a Swarm stack with health checks, a start-first rolling update, and secrets as files. |

## What changed after the recording

The procedures follow the video. These are the places a command from 2023 will mislead you on a current engine:

| In the video | Now |
| --- | --- |
| `docker scan` (Snyk inside the Docker CLI) | Removed. Use `trivy image`, `docker scout cves`, or `snyk container test`. |
| `docker-compose` and `version: "3.9"` | Compose v2 is `docker compose`. Omit `version` for local files. `docker stack deploy` still wants a legacy `version: "3.x"` file and rejects `restart:`. |
| `npm ci --only=production` | Prefer `npm ci --omit=dev`. |
| Node 19 and `golang:1.19` | Both are end of life. Pin a supported release. The templates use tags that exist: `node:24.22-bookworm-slim`, `golang:1.27.4-bookworm`. Match `go.mod`. |
| Alpine as the Node base he typed first | He corrects this in the same chapter. Node on musl is a compatibility risk. The repo's final Node file is Debian slim. |
| `github.com/cosmtrek/air@v1.43.0` | The module path is `github.com/air-verse/air`. The template pins `v1.67.5`. Delve in the template is `v1.27.2`. |
| `DOCKER_BUILDKIT=1` for cache mounts | BuildKit is the default builder. |
| `docker trust sign` as the signing demo | Still documented. New pipelines should sign with cosign and verify at deploy. |
| `chown` on the Docker socket so the SSH user can run the daemon | Use `usermod -aG docker`. A recreated socket drops a one-off chown. |
| `--link db` | Legacy. A user-defined bridge resolves container names without it. |

Image digests are not written into the templates. A digest copied from a third party goes stale the day the tag moves. Run `docker buildx imagetools inspect <image>:<tag>` and append `@sha256:...` yourself.

## The demo application

From [1:13:00](https://youtu.be/RqTEHSBrYFw?t=4380) onward almost every command is this app. Three tiers, each as small as possible:

```mermaid
flowchart LR
  browser[Browser]
  vite[Vite dev server :5173]
  nginx[nginx unprivileged :8080]
  node[Node API :3000]
  go[Go API :8080]
  db[(Postgres :5432)]
  browser --> vite
  browser --> nginx
  vite --> node
  vite --> go
  nginx --> node
  nginx --> go
  node --> db
  go --> db
```

- **client-react** — Vite + React. Proxies `/api/golang` and `/api/node`. Dev server on port 5173. Production build is static files served by nginx.
- **api-node** — Express, Morgan, `pg`. `GET /` returns JSON `{ api: "node", now }` from `SELECT NOW()`. Listens on 3000 or `PORT`. Needs `DATABASE_URL`.
- **api-golang** — Gin and pgx, same response with `api: "golang"`. Listens on 8080. `GIN_MODE=release` in production.
- **db** — `postgres:15.1-alpine` in the video, with `POSTGRES_PASSWORD` and a volume on `/var/lib/postgresql/data`.

On the host, before containers, he runs Postgres in Docker and the three processes with nvm / a Go workspace. The point of the rest of the course is to stop doing that by hand. Inside a container network the Vite and nginx proxies must target the service names (`api-node`, `api-golang`), not `localhost`.

## 1. Introduction

[0:00](https://youtu.be/RqTEHSBrYFw?t=0) · 4 min 40 s

The goal is to be productive on a team that uses containers for development and for deployment, not to memorize every flag. Sections 1–4 are why containers exist and the kernel features under them. The rest builds, runs, and deploys the demo app. Swarm is the orchestrator in this video. Shipyard, the sponsor, is the ephemeral-environment demo in chapter 14.

Prerequisites he names: a rough picture of a web app (client, API, database) and basic shell. Docker-specific ideas are taught from scratch.

## 2. History and motivation

[4:40](https://youtu.be/RqTEHSBrYFw?t=280) · 25 min 47 s

Containers exist to make the machine you develop on and the machine you deploy to the same artifact.

**Development, before.** A new laptop meant a long, error-prone install of languages, libraries, and databases. **After.** `docker compose up`.

**Deployment, before.** Create a server, configure it (he uses Ansible as the example), copy the app, start it, hope the OS packages match what you tested. **After.** The server needs a container runtime. You run an image with a fixed set of options.

An image is the packaged filesystem: OS libraries, the language runtime, application dependencies, and your code. A container is a running instance of that image. He uses the class/instance analogy and it holds: you build one image and start as many containers as you need.

### OCI

Docker was an early implementation, not the definition. The Open Container Initiative standardized three specs so other tools could share artifacts:

| Spec | What it fixes |
| --- | --- |
| Image | How the filesystem and metadata are serialized. |
| Runtime | How an engine turns that image into an isolated process. |
| Distribution | How registries push and pull. |

"Docker image" in this course means Docker's implementation of the OCI image spec. Podman, containerd, and a Kubernetes node can run the same image.

### Bare metal, VMs, containers

```mermaid
flowchart TB
  subgraph bare [Bare metal]
    hw1[Hardware]
    os1[Host OS]
    bins1[Shared libraries]
    appA[App A]
    appB[App B]
    hw1 --> os1 --> bins1
    bins1 --> appA
    bins1 --> appB
  end
  subgraph vm [Virtual machines]
    hw2[Hardware]
    hyp[Hypervisor]
    g1[Guest kernel and OS]
    g2[Guest kernel and OS]
    hw2 --> hyp
    hyp --> g1
    hyp --> g2
  end
  subgraph ctr [Containers]
    hw3[Hardware or VM]
    kos[Host kernel]
    rt[Container runtime]
    c1[Image A libraries plus app]
    c2[Image B libraries plus app]
    hw3 --> kos --> rt
    rt --> c1
    rt --> c2
  end
```

**Bare metal.** One kernel, one shared library directory. Two apps that need different versions of the same library are in dependency hell. You run fewer apps per machine, so utilization is poor. A bad upgrade takes out every neighbor. Provisioning new hardware is hours to weeks. Startup is minutes.

**Virtual machines.** A hypervisor carves the machine into virtual hardware, and each guest has its own kernel. Type 1 hypervisors run on the hardware (AWS Nitro, VMware vSphere). Type 2 hypervisors run on a host OS (VirtualBox). Isolation and utilization get much better. Images are gigabytes because every guest carries an OS. Boot is still on the order of a minute. Cloud provisioning is minutes.

**Containers.** Processes on the host kernel, isolated with namespaces and cgroups, each with its own userspace from the image. No second kernel, so images are often megabytes and start in seconds. Isolation is real and weaker than a VM: a kernel bug, or a sloppy config (`--privileged`, host network, root), collapses it. They are light enough to run in development, which is why dev/prod parity becomes practical.

The usual production picture is all three: a physical host, VMs on a hypervisor, containers inside the VMs. An orchestrator (Kubernetes, Nomad, Swarm) is what schedules those containers across the VMs. He returns to this at deploy time.

His comparison, reduced to the trade he actually draws:

| | Bare metal | VM | Container |
| --- | --- | --- | --- |
| Dependency isolation | Poor (shared libs) | Strong | Strong (separate userspace) |
| Security isolation | Strongest | Strong | Weaker, and easy to misconfigure |
| Startup | Minutes | ~minute | Seconds |
| Image size | n/a | Gigabytes | Megabytes when built carefully |
| Dev/prod parity | Rarely worth it | Heavy | Normal |
| Special hardware, placement, tuning | Full control | Whatever the hypervisor passes through | Whatever the runtime passes through |

## 3. Technology overview

[30:27](https://youtu.be/RqTEHSBrYFw?t=1827) · 10 min 3 s

Three kernel pieces. Docker is a product in front of them, not a fourth kind of magic.

**Namespaces** make a global resource look private. The PID namespace is the one to remember: the app is PID 1 inside the container and cannot see host processes. The user namespace maps root in the container to an unprivileged uid on the host, which is why a container breakout does not have to be a host root breakout. Other namespaces cover mounts, networks, UTS (hostname), IPC, and cgroup view.

**cgroups** limit and account for CPU, memory, and block I/O so one process cannot starve the rest. He cites `cpu.shares`, `memory.limit_in_bytes`, and a block I/O throttle. The noisy neighbor is the failure mode they prevent.

**OverlayFS** (a union mount) stacks image layers. The upper layer wins, including whiteouts for deleted files. Layers are why images share a base and why you order Dockerfile instructions for cache. Namespaces and cgroups make containers possible; the union filesystem makes them cheap to ship.

```mermaid
flowchart TB
  lower["Lower layer: file1, file2a, file4"]
  upper["Upper layer: file2b, file3, whiteout file4"]
  view["What the process sees: file1, file2b, file3"]
  lower --> view
  upper --> view
```

### Docker Desktop

```mermaid
flowchart LR
  subgraph client [Client on the host OS]
    cli[docker CLI]
    gui[Docker Desktop GUI]
    creds[Credential helper]
  end
  subgraph vm [Linux VM]
    daemon[dockerd and the Engine API]
    containers[Containers, networks, volumes]
  end
  registry[(Registry)]
  cli --> daemon
  gui --> daemon
  daemon --> containers
  daemon --> registry
```

The CLI you type into is not the thing that runs containers. It calls the Engine API. On macOS and Windows that API is inside a Linux VM, because this course is about Linux containers. Windows offers WSL2 or Hyper-V as the backend; he recommends WSL2. The GUI is where you set the VM's CPU, memory, and disk. Changing them requires Apply & Restart.

A registry is not part of Desktop. The daemon pulls from one when the image is not local. Docker Hub is the default.

**Engine** is the open-source core: CLI, dockerd, API. It installs on Linux only. **Desktop** adds the VM, the GUI, the credential helper, and extensions. The course installs Desktop because the students are on macOS and Windows. A Linux server usually wants Engine alone (chapter 15).

He also notes Desktop's optional single-node Kubernetes. This video does not use it.

## 4. Installation and setup

[40:30](https://youtu.be/RqTEHSBrYFw?t=2430) · 6 min 45 s

Install from the Docker docs for your OS ([docs.docker.com](https://docs.docker.com/get-docker/)). He uses the macOS Intel DMG, drags it to Applications, and opens it. Personal use is free. Commercial use at a company above 250 employees or 10 million dollars in annual revenue requires a paid subscription. Check the current terms; the threshold is the one he states on camera.

First containers:

```bash
docker run docker/whalesay cowsay "hey team"
```

Each pull line is one overlay layer. Then a useful one:

```bash
docker run -d \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 5432:5432 \
  postgres:15.1-alpine
```

`-p 5432:5432` is host port, then container port. He connects with pgAdmin and runs `SELECT * FROM information_schema.tables`. The password is required; the official image exits without it. Publishing is required because the container network is not the host network.

## 5. Third-party images

[47:15](https://youtu.be/RqTEHSBrYFw?t=2835) · under a minute on its own

Docker Hub (`hub.docker.com`) is the registry he searches: Alpine, Ubuntu, nginx, BusyBox, and a large catalog past that. He treats "use an image someone else maintains" as a normal development tool, then spends chapter 6 on the data those images write.

The use cases he actually demos, all in the next chapter's README walkthrough:

- **Databases**, one version per project, with a volume and the env vars the Hub page documents.
- **Another Linux** for a shell: `docker run --rm -it ubuntu:22.04`.
- **Another language runtime**, a REPL at a pinned version, without installing it on the laptop.
- **CLIs you do not want installed.** The course pipes a JSON file into `stedolan/jq`:

```bash
docker run --rm -i stedolan/jq '.key_1 + .key_2' < sample-data/test.json
```

`stedolan/jq` is the image he runs. The maintained image today is `ghcr.io/jqlang/jq`. AWS and gcloud images work the same way if you bind-mount the credential directory. Wrap the long `docker run` in a shell function or alias.

He points at Jessie Frazelle's 2015 talk for the attitude: almost anything you would apt-install can be a container instead. Privileged containers with your home directory mounted are a sharp tool. The volume chapter's nsenter demo is the one place he does it, with a warning.

## 6. Container data and volumes

[48:06](https://youtu.be/RqTEHSBrYFw?t=2886) · 24 min 54 s

Three layers of the question "where does the data go?":

```mermaid
flowchart TB
  img["Image layers, read-only: base OS, apt packages, COPY, npm ci"]
  rw["Writable layer: anything the process creates at runtime"]
  vol["Volume or bind mount: survives docker rm"]
  img --> rw
  vol -.-> rw
```

**Known at build time.** Installing `iputils-ping` inside a shell is gone when that container is removed. He shows it twice: with `--rm`, the next Ubuntu has no `ping`; without `--rm`, `docker start` and `docker attach` return to the same writable layer and `ping` is still there. The durable fix is a Dockerfile:

```dockerfile
FROM ubuntu:22.04
RUN apt-get update && apt-get install -y iputils-ping
```

```bash
docker build -t my-ubuntu-image .
docker run --rm -it my-ubuntu-image ping -c 1 google.com
```

**Known only at runtime.** `docker volume create my-volume`, then `--mount type=volume,source=my-volume,target=/my-data`. A file written there is still there in a new container that mounts the same volume. On Desktop that directory is inside the VM at `/var/lib/docker/volumes/my-volume/_data`. He enters the VM with:

```bash
docker run -it --rm --privileged --pid=host \
  justincormack/nsenter1@sha256:5af0be5e42ebd55eea2c593e4622f810065c3f45bb805eaacf43f08f3d06ffd8
```

That image is privileged on purpose. Trust it or do not run it.

**Bind mount.** `--mount type=bind,source="$(pwd)/my-data",target=/my-data`. The file shows up on the host path, and an edit on the host shows up in the next container. `-v` is the short spelling of `--mount`. He prefers volumes by default because a Desktop bind mount crosses the VM boundary and is slower under heavy IO. Bind mounts are for seeing the files, injecting config, and (later) live-reloading source.

Postgres, the pattern every database chapter uses:

```bash
docker run -d --name db \
  -v pgdata:/var/lib/postgresql/data \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  postgres:15.1-alpine
```

A custom config is a second mount plus the image's flag:

```bash
docker run -d --name db \
  -v pgdata:/var/lib/postgresql/data \
  -v "$PWD/postgres.conf":/etc/postgresql/postgresql.conf \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  postgres:15.1-alpine \
  -c config_file=/etc/postgresql/postgresql.conf
```

The course README also writes the equivalent for MongoDB (`/data/db`, root user env vars, port 27017), Redis, MySQL, Elasticsearch, and Neo4j. The shape is always: volume on the data directory the Hub page names, env vars the image requires, publish the port, bind-mount a config only when the defaults are wrong.

`-it` is `--interactive` plus `--tty`. `--rm` deletes the container on exit. `docker ps -a` shows stopped containers; `docker ps` does not.

## 7. Demo application

[1:13:00](https://youtu.be/RqTEHSBrYFw?t=4380) · 15 min 37 s

Module `05-example-web-application` in the companion repo. He runs each piece on the host so you can see the seams Docker will own:

| Piece | How he starts it | Listens |
| --- | --- | --- |
| Postgres 15.1-alpine | `make run-postgres` → `docker run` with a volume and `POSTGRES_PASSWORD` | 5432 |
| Node 19.4, `npm install`, `npm run dev` | `DATABASE_URL=postgres://postgres:foobarbaz@localhost:5432/postgres` | 3000 |
| Go 1.19, `go mod download`, `go run main.go` | same URL | 8080 |
| Vite React, `npm run dev` | proxies in `vite.config.js` | 5173 |

`index.js` / `main.go` open a pool and serve one route. The React page renders two `CurrentTime` components. A 404 for `/favicon.ico` in the Node log is the browser, not a bug. The exercise is the wiring: ports, the URL, and matching language versions across laptops. Containerizing that wiring is the rest of the course.

## 8. Building container images

[1:28:37](https://youtu.be/RqTEHSBrYFw?t=5317) · 55 min 9 s

A Dockerfile plus a build context. `docker build` (context path last) produces an image. `.dockerignore` keeps host `node_modules`, `.git`, and docs out of the context. Copying host `node_modules` into a Linux image is a reliable way to get a binary that will not load.

Instructions are uppercase by convention. `#` comments. The reference he keeps open is the Dockerfile builder reference.

He builds each service as a sequence of numbered Dockerfiles in module 06. The direction is the same every time: make it run, then security, speed, and clarity.

### Node API

Naive file: `FROM ubuntu`, `apt-get` for Node and npm (needs `-y`), `COPY . .`, `npm install`, `CMD ["npm", "run", "dev"]`. About 1 GB, and any source edit reruns `npm install` because `COPY` sits above it.

Then, in order:

1. Official Node image instead of apt. Still huge if the tag is `latest`.
2. Pin `node:19.6-alpine`. He quotes a drop to about 200 MB. He later takes this back: Alpine is musl, and Node has treated that as experimental. The file in the repo is `node:19.6-bullseye-slim`.
3. `WORKDIR /usr/src/app`.
4. `COPY package*.json` and `npm install` before `COPY` of the source.
5. `.dockerignore` for `node_modules`, and copy `src/` rather than the whole context.
6. `CMD ["node", "index.js"]` instead of the dev script.
7. `USER node` and `COPY --chown=node:node`.
8. `ENV NODE_ENV=production`.
9. `npm ci --only=production` so the lockfile wins and devDependencies stay out. He attributes about 30 MB to that.
10. `EXPOSE 3000` as documentation.
11. A BuildKit cache mount on the npm cache directory.

Final shape in the repo (Dockerfile.9) also splits `AS dev` and `AS production` so the dev stage can run nodemon. See the skill templates for a current-tag version of that file.

### Go API

Same climb: unpinned `golang`, `WORKDIR /app`, `COPY . .`, `go mod download`, `CMD ["go", "run", "main.go"]` (about 900 MB). Pin `1.19-alpine` (cuts it roughly in half), then compile during the build:

```dockerfile
RUN go build -o api-golang .
CMD ["./api-golang"]
```

`.dockerignore` includes the Makefile, README, and Dockerfiles so editing them does not bust the cache. Copy `go.mod` and `go.sum` before the rest of the source.

Multi-stage is the large cut. The build stage needs a compiler; the shipped file is a static binary. `FROM scratch` is an empty root filesystem. He measured about 16.8 MB. Alpine could not link the static binary the way he asked, so the build stage is `golang:1.19-bullseye` (has gcc) and only the last stage is scratch:

```dockerfile
RUN go build \
  -ldflags="-linkmode external -extldflags -static" \
  -tags netgo \
  -o /out/api .
```

He adds `-tags netgo` because DNS broke without it. `CGO_ENABLED=0` is the shorter way to a static binary and does not need the external linker. The published Dockerfile writes `-o healthcheck` (a path that collides with the `healthcheck/` directory) and copies `/app/healthcheck/healthcheck`. The skill template writes `/out/healthcheck` and copies that. `ENV GIN_MODE=release`, `EXPOSE 8080`, cache mounts on `/go/pkg/mod` and the Go build cache.

Non-root on scratch: `useradd -u 1001 nonroot` in the build stage, `COPY --from=build /etc/passwd /etc/passwd`, `USER nonroot`. He says the gain is small on an image whose only file is the binary, and he does it anyway as defense in depth.

### React client

The dev Dockerfile is the Node one with `npm run dev`. Production is a second stage: `npm run build`, then copy `dist/` into nginx. Official `nginx:1.22-alpine` was about 23 MB and runs as root. He switches to `nginxinc/nginx-unprivileged:1.23-alpine-perl` (about 76 MB in his measurement) and `EXPOSE 8080`, because an unprivileged process cannot bind port 80.

`COPY --link` needs `# syntax=docker/dockerfile:1.5` (the directive he puts on the sample). The source path must be absolute. The file in the repo omits the leading slash (`usr/src/app/dist/`), which is relative to `WORKDIR` and will not find `dist/`. Use `/usr/src/app/dist/`.

nginx config, the part that is easy to get wrong: Docker's DNS is `127.0.0.11`. A literal `proxy_pass http://api-node:3000` is resolved once at start. A variable forces re-resolution:

```nginx
resolver 127.0.0.11 valid=10s ipv6=off;
set $api_node_upstream http://api-node:3000/;
proxy_pass $api_node_upstream;
```

`/ping` returns 200. That is the Swarm healthcheck later. `/` serves the SPA with `try_files` back to `index.html`.

### Rules he writes down at the end of the chapter

Pinned versions (base image, apt packages, lockfiles). Tag plus digest when the tag must not move. Smallest base that is still workable, re-scanned, not chosen on size alone. Order layers by how often they change. Cache mounts for package downloads. `COPY --link` across stages. Combine commands that always run together, including the heredoc form:

```dockerfile
RUN <<EOF
apt-get update
apt-get install -y --no-install-recommends iputils-ping
rm -rf /var/lib/apt/lists/*
EOF
```

`WORKDIR`, `EXPOSE`, and `ENV` so the next reader does not guess. `.dockerignore` and narrow `COPY`. Non-root. Production dependencies only. Secrets via `--mount=type=secret`, never `ARG`. Multi-stage wherever the build tools are not the runtime.

`ARG` is available at build time and still recorded in image metadata, which is why it is the wrong place for a token. `ENV` is in the running container.

`CMD` versus `ENTRYPOINT`, from the sample he runs four ways:

| `docker run` | What executes |
| --- | --- |
| image alone | entrypoint, then CMD |
| image plus arguments | entrypoint, then those arguments (CMD is replaced) |
| `--entrypoint echo` | echo, CMD dropped |
| `--entrypoint` plus arguments | that entrypoint and those arguments |

An application that always starts the same way puts the whole command in exec-form `CMD`. A utility image puts the binary in `ENTRYPOINT` and default args in `CMD`.

`ADD` is `COPY` plus URL download and archive unpack. He says to prefer `COPY` unless you need the extra behavior.

Multi-arch, which he demonstrates rather than explains in depth:

```bash
docker buildx build \
  --platform linux/amd64,linux/arm64,linux/arm/v7 \
  -t namespace/multi-arch-test:demo \
  --push .
```

QEMU runs the foreign architectures. He cares because Apple Silicon laptops and cheaper ARM cloud VMs were already common in 2023.

Base images he tabulates for Node, with the caveat that the CVE column was a point-in-time scan: full Debian (easy, large, more CVEs), slim (his default), Alpine (small, musl risk), distroless (no shell, LTS builds, no package manager), Chainguard (smallest on his slide, designed around provenance). Re-scan. Do not treat the 2023 counts as current.

## 9. Container registries

[2:23:46](https://youtu.be/RqTEHSBrYFw?t=8626) · 9 min 59 s

A registry is a collection of repositories of images. You push from a laptop or from CI; teammates and the production VM pull. Public pull of a public image needs no account. Push, and any pull of a private repository, needs auth.

He names Docker Hub, GHCR, GitLab, Google, Amazon ECR, Azure, JFrog, Nexus, and Harbor. Desktop's credential helper stores the token in the OS keychain. Google's registry is the example of a helper that is not `docker login` (`gcloud`).

```bash
docker login
docker build -t my-scratch-image .
docker tag my-scratch-image namespace/my-scratch-image:abc123
docker push namespace/my-scratch-image:abc123
```

No hostname means Docker Hub. GHCR:

```bash
echo "$TOKEN" | docker login ghcr.io -u USERNAME --password-stdin
docker tag my-scratch-image ghcr.io/OWNER/my-scratch-image:abc123
docker push ghcr.io/OWNER/my-scratch-image:abc123
```

He creates a GitHub personal access token with the packages scope, pushes, and revokes it on camera. In Actions, prefer `GITHUB_TOKEN` with `packages: write` over a long-lived PAT.

Leaving the tag off pushes `latest`. Several tags can point at one digest (he shows five Ubuntu tags, including a digest, that were the same image on the day he checked). Treat pushed tags as immutable. Local-only tags can be reused because nobody else is pulling them. Tags he likes in CI: timestamp, build id, git SHA, semver, and combinations. The Action in chapter 13 emits branch, semver, and `YYYYMMDD-<sha>`.

## 10. Running containers

[2:33:45](https://youtu.be/RqTEHSBrYFw?t=9225) · 28 min 51 s

`docker run` and Compose create the same objects. He uses run to show flags, then deletes the long Makefile in favor of one YAML file. [composerize](https://www.composerize.com/) turns a `docker run` you already have into a service block. He uses it as a translator, then edits.

### Flags he demos

```bash
docker run ubuntu sleep 5                 # holds the terminal
docker run -d ubuntu sleep 99             # prints the id, returns
docker run --rm --entrypoint echo ubuntu hello
docker run --rm --env MY_ENV=hello ubuntu printenv
docker run --rm ubuntu ps                 # ps is PID 1
docker run --rm --init ubuntu ps          # docker-init is PID 1
docker run --rm -it ubuntu                # shell; without -it, bash exits
docker run -d --name sleeper ubuntu sleep 99
docker network create my-network
docker run -d --network my-network ubuntu sleep 99
docker run --rm --platform linux/arm64 ubuntu dpkg --print-architecture
docker run --rm --platform linux/amd64 ubuntu dpkg --print-architecture
docker run -d --restart unless-stopped ubuntu   # bash exits 0 and is started again
```

`--name` collides if a stopped container still holds the name. `--rm` avoids that. `docker ps -a` shows the stopped one; `docker rm` clears it.

Restart policies: `no`, `on-failure` (non-zero exit only), `always`, `unless-stopped`. `unless-stopped` does not restart a container you stopped yourself when the daemon reboots. `always` does.

He lists, and does not dwell on, the flags that matter more in production than on a laptop: `--cap-add` / `--cap-drop`, `--cgroup-parent`, `--cpu-shares`, `--cpuset-cpus`, device and GPU flags, `--health-cmd`, `--memory`, `--pids-limit`, `--privileged`, `--read-only`, `--security-opt` for seccomp or AppArmor, and dockerd `--userns-remap`. Chapter 11 is those flags as a security model. Chapter 15 puts the ones he uses into the stack file.

### The app, with docker run

He creates a user-defined bridge (`my-network`), then starts Postgres, Node, Go, Vite, and nginx on it, with `--restart unless-stopped`, published ports, and `DATABASE_URL` pointing at the hostname `db`. He also passes `--link db`. On a user-defined network that link is redundant: DNS already answers the container name. The default bridge would not. New commands should create a network and skip `--link`.

The Vite config baked for host development proxies to `localhost`. He bind-mounts a copy that proxies to `api-node:3000` and `api-golang:8080`. nginx does not need that mount; its config was written for the Docker DNS names. Host port 80 maps to container port 8080.

`make docker-stop` and `make docker-remove` are the cleanup he gets tired of.

### The same app as Compose

Module `08-running-containers/docker-compose.yml`. Two networks: `frontend` (nginx or Vite, plus both APIs) and `backend` (both APIs and Postgres). The browser tier never gets a route to the database. `depends_on` waits until the dependency has started, not until Postgres accepts connections. `init: true` is `--init`. A named volume `pgdata` holds `/var/lib/postgresql/data`. Compose can build (`build.context`, `build.dockerfile`) as well as run.

```bash
docker compose build
docker compose up          # one terminal, logs colored per service
docker compose up -d
docker compose stop
```

He tells you to set `version: "3.9"` to opt into the newest Compose features of that year. Compose v2 ignores the `version` key. Leave it off local files. A non-default filename needs `-f`, the same idea as `-f` for a Dockerfile.

`docker compose up --build` in module 08 is the "clone the repo and have the app in five minutes" moment.

## 11. Container security

[3:02:36](https://youtu.be/RqTEHSBrYFw?t=10956) · 4 min 22 s

Short chapter, sharp claim: a container is as secure as its configuration. Root, `--privileged`, and `--network host` together are not an isolation boundary.

**Image.** Fewer packages, so multi-stage builds and no dev dependencies. Scan. The video names `docker scan` (Snyk) and Trivy. Non-root. No credentials in layers; assume the image will be pulled by someone you did not expect, and inject secrets at runtime. Sign images and verify them. Pin at least major.minor so you take patch fixes, or pin the digest if you want nothing to move until you say so. Chainguard is the base-image vendor he points at for a security-focused build.

**Runtime.** `--userns-remap` on dockerd. Per container: `--read-only` when the process does not need to write, `--cap-drop=all` and add back, `--cpus` and `--memory` so one task cannot exhaust the node, and seccomp or AppArmor via `--security-opt`. The default seccomp profile is already there; replacing it is optional.

His CI later fails the job on critical Trivy findings. A scan that does not fail a job is a report nobody owns.

## 12. Interacting with Docker objects

[3:06:58](https://youtu.be/RqTEHSBrYFw?t=11218) · 11 min 38 s

`docker --help` and `docker image --help` (and the same for container, volume, network). He wants the habit, not a memorized list.

**Images.** `history` shows every layer, including the base image's. `inspect` is the JSON metadata. `ls`, `pull`, `push`, `tag`, `rm`. `prune` removes dangling images (no tag, no container). `save` / `load` are a tar pipe. `import` builds an image from a tarball; he says he does not use it. `docker scan ubuntu:22.04` is the demo that no longer runs; use Trivy or Scout.

**Containers.** `attach` versus `exec`: attach joins the existing stdio, exec starts a new process (`docker exec -it <id> sh`). `logs` and `logs -f`. `ls` is `ps`; `-a` includes stopped. `prune` removes stopped containers. `rm` removes one. `stop` is SIGTERM then SIGKILL; `kill` is SIGKILL, which is how he escapes `sleep 999` after Ctrl-C does nothing to the attached process. `top` lists processes. `wait` blocks on exit code. `diff` is the writable-layer file list. `commit` exists; do not use it as a workflow.

**Volumes.** `create`, `inspect` (the mountpoint inside the VM), `ls` (named volumes and anonymous hashes), `prune`, `rm`. He prefers named volumes because anonymous ones are hard to recognize later.

**Networks.** The volume commands, plus `connect` and `disconnect` for a container that was started on the wrong network. Declaring the network at create time is still the right default.

Disk usage is `docker system df`. Reclaim stopped containers and dangling images before `docker system prune -a --volumes`, which will delete unused named volumes.

## 13. Development workflow

[3:18:36](https://youtu.be/RqTEHSBrYFw?t=11916) · 33 min 29 s

The production Dockerfiles are a bad daily loop: every save is a rebuild. He lists what he wants, then builds it in module 11.

1. **One command.** `docker compose -f docker-compose-dev.yml up --build`.
2. **Edit without rebuilding.** Bind-mount the source over `WORKDIR`. An anonymous volume on `/usr/src/app/node_modules` (no `source`) hides the host's `node_modules` and keeps the container's. Go modules in his setup live outside the project, so the Go service only bind-mounts the source onto `/app`.
3. **Reload.** Vite does this. Node uses nodemon via `npm run dev`. Go uses air (`github.com/cosmtrek/air` at v1.43.0 in the video, `.air.toml` for the build command and the paths). He splits the Dockerfile into `base`, `dev`, and `production`, and sets `build.target: dev`. The last stage would otherwise win.
4. **Debug.** A second file overrides only `command` and `ports`. Compose merges files left to right.

```bash
docker compose -f docker-compose-dev.yml -f docker-compose-debug.yml up --build
```

Node script, the important bit being the bind address:

```text
nodemon --inspect=0.0.0.0:9229 src/index.js
```

Publish `9229:9229`. The editor attaches; it does not launch the process. His first attach failed because the debug request went to port 3000. Go is Delve on 4000:

```text
dlv debug /app/main.go --listen=:4000 --headless=true --accept-multiclient --continue --api-version=2
```

`launch.json` uses `request: attach`, `localRoot` of the workspace, `remoteRoot` of `/usr/src/app` or `/app`, and `substitutePath` so a breakpoint on the host maps into the container. React Query Devtools are a browser panel, not a port.

5. **Tests.** A third file overrides `command` to `npm run test` (Jest, via the `test` script) or `go test -v ./...`. He runs one service through the dev file plus the test file so the toolchain from the dev image is what executes. The tests in the repo are placeholders (`true === true`, `1 == 1`). The mechanism is the point.
6. **CI, not laptops, for images you deploy.** `.github/workflows/image-ci.yml` runs on push to a branch and on tags `v*`. Steps: checkout, `docker/metadata-action` for tags, `docker/login-action` with `DOCKERHUB_USERNAME` and `DOCKERHUB_TOKEN` repository secrets, `docker/build-push-action` with an explicit Dockerfile and context, then `aquasecurity/trivy-action` failing on `CRITICAL`. He points at [BretFisher/docker-cicd-automation](https://github.com/BretFisher/docker-cicd-automation) for PR comments and the rest of a pipeline.
7. **An environment per pull request.** Chapter 14.

If Vite or nodemon does not see saves on Docker Desktop, the bind mount is not delivering filesystem events across the VM. Polling (`server.watch.usePolling` for Vite) is the fix. His demo on macOS did reload without it.

The anonymous `node_modules` volume is populated once, from the image. After you change dependencies, remove that volume or the container keeps the old tree.

## 14. Ephemeral environments

[3:52:05](https://youtu.be/RqTEHSBrYFw?t=13925) · 15 min 12 s

An ephemeral environment is a full copy of the app, short-lived, usually one per pull request, so a reviewer can click the change instead of reading a diff. Shipyard is the product he wires up. The ideas transfer: the platform has to know the public route, the path prefix, and which volumes to clone.

He installs the GitHub app on the course repo, picks the module 08 Compose file, and drops the Vite service (the nginx build is the one that matches production). Named volumes are snapshotted from the base environment into PR environments. That is how seeded Postgres data would show up without a migration job on every PR.

Compose labels, which is the entire integration:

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

`route.rewrite` strips `/api/node` because the Express app serves `/`. He forgot it on the first deploy and pushed a follow-up. The Go service gets the same pair with `/api/golang/`.

The first project provisions a Kubernetes cluster and he waits on the order of ten minutes. Later deploys are a build plus a rollout. Environments sleep after a configurable idle time ("since last visit"). The URL is behind GitHub or Google login; visitors are an allow-list, not a public site. A PR comment carries the URL once you enable GitHub checks. Branch filters and a Slack notification exist; he leaves the filters on the default (every PR to main).

The web terminal can show pods, logs, and an exec session. The CLI (`shipyard get environments`, `shipyard logs`, `shipyard port-forward`) needs an API token from the profile page. Port-forward to Postgres is how he would load seed data into the base volume so later PR environments inherit it.

The coupon and trial length in the video description are promotional and expired as a teaching point. The mechanism is the labels and the volume snapshot.

## 15. Deploying containers

[4:07:17](https://youtu.be/RqTEHSBrYFw?t=14837) · 35 min 42 s

OCI images are why "17 ways to run containers on AWS" (Corey Quinn, 2021) can exist: Lambda, ECS, EKS, and the rest accept the same artifact. He picks a platform by security (defaults or real knobs), ergonomics (ship a new version, read logs, traces), scale (one host, many hosts, GPUs), persistent storage across hosts, and cost.

He built three targets and only films Swarm. Railway (Nixpacks, `railway.toml`, public URLs because private networking was missing in early 2023, `PORT` per service) and Kubernetes (Traefik ingress, Bitnami Postgres, more YAML) are in the companion repo's module 12 and the written course. They are not in the timed video.

### Why not `docker compose up` on the VM

- A new image is stop-then-start. That is downtime, even if it is short.
- No first-class rollback.
- Secrets are environment variables in the file.
- One host.

Healthchecks and "Compose is a separate binary" used to be on this list. He says both are obsolete: Compose has healthchecks, and `docker compose` is a plugin. People still repeat the old objections. Swarm is what gives him rolling updates and a secret store. He runs a one-node swarm so the operational picture stays close to Compose.

### The sequence on camera

1. Ubuntu VM, small size, public IP, SSH key. He uses a provider he already has; any VM is fine.
2. Firewall: 22, 80, 443. He also opens 3000 and 8080 to poke the APIs. Do not open 5432. Multi-node Swarm additionally needs 2377/tcp, 7946/tcp and udp, and 4789/udp between managers and workers. One node does not.
3. Install Engine with the `https://get.docker.com` script. Read it before piping to a shell. He `chown`s the socket so the ubuntu user can talk to dockerd. The durable fix is `sudo usermod -aG docker "$USER"` and a new login.
4. From the laptop:

```bash
export DOCKER_HOST=ssh://ubuntu@203.0.113.10
docker info
docker swarm init
```

5. Copy the Compose file to a stack file. Delete the Vite service. Delete every `build:` key. Set `image:` to the tags he pushed (`...-client-react-nginx:5`, `...-api-node:9`, `...-api-golang:8` in the video). Add `version: '3.7'` because stack deploy asked for it. Remove `restart:`; the warning says Swarm does not support that key.
6. `docker stack deploy -c docker-swarm.yml example-app`. Deploying again is how you change the running spec. `docker service ls`, `docker stack rm example-app`.

### Secrets

Created outside the file, marked `external: true` so Swarm does not expect them inline:

```bash
printf '%s' 'foobarbaz' | docker secret create postgres-passwd -
printf '%s' 'postgres://postgres:foobarbaz@db:5432/postgres' | docker secret create database-url -
```

His first attempt used `echo -n` and the secret's contents were the characters `-n` plus the password. `printf '%s'` writes no newline and no flag. Services list the secret by name. The file appears at `/run/secrets/<name>` on a tmpfs. Official Postgres reads `POSTGRES_PASSWORD_FILE` and wants `PGUSER` set when you do that. The Node and Go apps grow a `DATABASE_URL_FILE` branch: env var for Compose, file for Swarm. A scratch image has no `cat`, which is why he inspects the file from the Node container.

### Rolling update and health

```yaml
deploy:
  mode: replicated
  replicas: 1
  update_config:
    order: start-first
```

`start-first` boots the new task before stopping the old one. `stop-first` is the reverse. He sets the Go API to `replicas: 2` to show scale is a number in the file.

```yaml
healthcheck:
  test: ["CMD", "curl", "-f", "http://localhost:8080/ping"]
  interval: 30s
  timeout: 5s
  retries: 3
  start_period: 10s
```

Nginx uses curl against `/ping`. Node uses `node healthcheck.js` because curl was not installed (a 2 second GET, exit non-zero unless status 200). Go uses a second static binary, `/healthcheck`, because scratch has no shell and `CMD-SHELL` would fail. Postgres uses `pg_isready`. `start_period` is grace during boot. `docker ps` shows `health: starting` and then `healthy`. Until the new task is healthy, the old one keeps the traffic.

`read_only: true` on the two APIs. Not on Postgres. `init: true` stays beside `deploy`, not under it.

`failure_action: rollback` is a real `update_config` field. He describes rollback as a reason to use Swarm and does not set the field in the sample. Set it if a bad digest should not remain half-applied.

### DNS and TLS

An A record to the VM. He then shows Cloudflare proxying HTTPS and connecting to the origin over HTTP ("flexible"). He says that is a hack: fine only if the hop from Cloudflare to the VM is acceptable in your threat model. Otherwise terminate TLS on nginx (Let's Encrypt, a volume for the certificates) or at a Swarm ingress such as Traefik.

### The database disclaimer

A volume on one node survives container restarts and does not survive a disk failure, and it will not follow the task to another node. He tells you to add backups and a restore drill, or to use a managed database (RDS, Cloud SQL). Multi-node Swarm storage is a volume plugin problem. He names CSI support landing in Swarm and sends people to Bret Fisher's Docker Swarm Mastery for the rest. This guide stops where the video stops.

## 16. Wrap-up

[4:42:59](https://youtu.be/RqTEHSBrYFw?t=16979) · 1 min 21 s

The arc he recaps: why containers exist, the virtualization steps that got us here, namespaces / cgroups / overlay, Docker Desktop versus Engine, other people's images, the demo app, Dockerfiles, registries, running and networking, security, the CLI, a dev loop with debuggers and CI, ephemeral environments, and one real deploy. The Discord link in the video description is his, not part of the skills.

## Command index

Pinned to what the video runs or what the companion Makefile runs. Placeholders are `namespace`, `OWNER`, and IP addresses.

```bash
# First run
docker run docker/whalesay cowsay "hey team"
docker run -d -e POSTGRES_PASSWORD=foobarbaz -p 5432:5432 postgres:15.1-alpine

# Writable layer versus image
docker run --rm -it ubuntu:22.04
docker build -t my-ubuntu-image .
docker volume create my-volume
docker run --rm -it --mount type=volume,source=my-volume,target=/my-data ubuntu:22.04
docker run --rm -it --mount type=bind,source="$(pwd)/my-data",target=/my-data ubuntu:22.04

# Build
docker build -t api-node:dev --target dev ./api-node
docker build -t api-node:1.4.2 --target production ./api-node

# Registry
docker login
echo "$TOKEN" | docker login ghcr.io -u USERNAME --password-stdin
docker tag api-node:1.4.2 namespace/api-node:1.4.2
docker push namespace/api-node:1.4.2

# Run and network
docker network create my-network
docker run -d --name db --network my-network \
  -v pgdata:/var/lib/postgresql/data \
  -e POSTGRES_PASSWORD=foobarbaz \
  -p 127.0.0.1:5432:5432 \
  --restart unless-stopped \
  postgres:16.16-alpine
docker ps -a
docker logs -f db
docker exec -it db sh
docker stop db && docker rm db

# Compose
docker compose up --build
docker compose -f compose.dev.yaml -f compose.debug.yaml up --build
docker compose -f compose.dev.yaml -f compose.test.yaml run --build --rm api-node

# Scan
trivy image --exit-code 1 --severity CRITICAL,HIGH namespace/api-node:1.4.2

# Swarm, client pointed at the VM
export DOCKER_HOST=ssh://ubuntu@203.0.113.10
docker swarm init
printf '%s' "$POSTGRES_PASSWORD" | docker secret create postgres-passwd -
docker stack deploy -c stack.swarm.yml example-app
docker service ls
docker stack rm example-app
```

## Diagram: from a save to a rolled update

```mermaid
flowchart LR
  edit[Edit source]
  dev[compose dev bind mount and nodemon or air]
  ci[GitHub Actions build]
  scan[Trivy]
  reg[(Registry tag and digest)]
  stack[docker stack deploy]
  hc[Healthcheck passes]
  edit --> dev
  edit --> ci --> scan --> reg --> stack --> hc
```

Local iteration never pushes. The image the VM runs is the one CI pushed. Swarm starts the new task, waits for the healthcheck, then stops the old one.
