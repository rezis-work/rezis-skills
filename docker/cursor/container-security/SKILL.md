---
name: container-security
description: >-
  Harden container images and runtime: small base images, non-root, no secrets
  in layers, pinned versions, vulnerability scans, dropped capabilities, a
  read-only root filesystem, and resource limits. Use when reviewing container
  security, scanning an image, or locking down docker run or a Swarm service.
---

# Container security

A container is not a security boundary by itself. `docker run --user root --privileged --network host` removes most of the isolation. The course (3:02:36) splits the problem in two: what is inside the image, and what the process can do if that image is compromised.

## Image

- Small final stage. Multi-stage builds exist so compilers and package managers stay out of the shipped image. The course's Go binary on `scratch` and the React app on unprivileged nginx are the examples.
- Do not install dev dependencies in the production stage (`npm ci --omit=dev`, no Delve, no air, no Vite).
- Non-root `USER`. Official Node images provide `node`. For scratch, `useradd` in the build stage, `COPY /etc/passwd`, then `USER`. Unprivileged nginx cannot bind port 80; it listens on 8080.
- No secrets in the image. Not in `ENV`, not in `ARG` (args remain in history), not in a copied `.env`. Inject them at runtime. Build-time credentials use `RUN --mount=type=secret`.
- Pin base images and OS packages. Pinning `major.minor` lets patch rebuilds float; pinning `tag@sha256:digest` does not. The course treats both as valid, with the digest as the stricter choice. Application lockfiles (`package-lock.json`, `go.sum`) are the same idea for libraries.
- Sign images you ship. The written course shows `docker trust sign` / `docker trust inspect --pretty` (Docker Content Trust). For new pipelines, sign with cosign (sigstore) and verify on deploy. Do not skip signing because Content Trust is old; pick one mechanism and actually verify.

Re-scan after you change a base tag. CVE counts from the 2023 recording are not evidence about today's image.

### Scanning

The video ran `docker scan`, which called Snyk and listed CVEs by severity and the version that fixed them. That subcommand has been removed from current Docker. Use one of these:

```bash
trivy image --severity HIGH,CRITICAL namespace/app:1.4.2
trivy image --exit-code 1 --ignore-unfixed --severity CRITICAL namespace/app:1.4.2

docker scout cves namespace/app:1.4.2

snyk container test namespace/app:1.4.2
```

Trivy is what the course's GitHub Action runs (`aquasecurity/trivy-action`, fail the job on critical vulnerabilities, `ignore-unfixed: true`). Docker Scout is the scanner built into current Docker Desktop. The Snyk CLI is the successor of the `docker scan` integration, not a different product. Fix or accept each finding; a scan that nobody gates is a log line.

The course also named Chainguard images as a low-CVE, provenance-oriented base, and distroless when you want a runtime with no shell and no package manager. Debian slim was his default when the team still needs ordinary debugging tools.

## Runtime

If the process is compromised, limit what it can touch.

| Control | `docker run` | Notes from the course |
| --- | --- | --- |
| Read-only root filesystem | `--read-only` | Set on the Node and Go Swarm services. Add a tmpfs for `/tmp` if the process writes there. Useless for Postgres, which must write its data directory (that directory is a volume). |
| Drop capabilities | `--cap-drop=all` then `--cap-add` only what you need | Default containers already lack many capabilities. Dropping all is the tighter start. |
| CPU and memory | `--cpus=0.5 --memory 1024m` | Stops one container from starving the node (cgroups). |
| Seccomp / AppArmor | `--security-opt` | Docker's default seccomp profile is already on. Replace it only with a profile you have tested. |
| No privileged, no host network | omit `--privileged`, do not use `--network host` | The course's "Cheeto lock" configuration. |
| User namespaces | dockerd `--userns-remap` | Root inside the container maps to an unprivileged uid on the host. This is a daemon setting, not a `docker run` flag. |

Swarm adds the same ideas as service fields: `read_only: true`, `user:`, resource reservations under `deploy.resources`. Secrets are files on a tmpfs at `/run/secrets/<name>`, not environment variables. The course switched `DATABASE_URL` to `DATABASE_URL_FILE` and had the app read that file. Creating the secret with `echo -n` accidentally stored the characters `-n` in the secret; the working command is `printf '%s' 'value' | docker secret create name -`.

## Checklist

- [ ] Final stage has no shell tools you do not need, or you have accepted them and scanned them.
- [ ] `USER` is not root. The uid exists in `/etc/passwd` inside the image.
- [ ] `docker history` and `docker inspect` show no passwords, tokens, or private keys.
- [ ] Base image is a tag plus digest, or a tag you rebuild on a schedule and re-scan.
- [ ] CI fails the build on the severity you refuse to ship (the course failed on `CRITICAL`).
- [ ] The process runs with `--read-only` and `--cap-drop=all` unless a specific write or capability is required.
- [ ] Database passwords and connection strings are Swarm secrets or a secret manager, not `environment:` in a committed Compose file. A local dev Compose file is the exception, and it stays off the production VM.

## Good versus bad

```bash
# Bad
docker run --user root --privileged --network host -e DATABASE_URL=postgres://postgres:prod-password@db/app app:latest

# Better
docker run --read-only --cap-drop=all --tmpfs /tmp \
  --cpus=0.5 --memory 512m \
  -e DATABASE_URL_FILE=/run/secrets/database-url \
  app:1.4.2@sha256:<digest>
```

On Swarm the secret file is mounted for you when the service lists `secrets:`. Do not bake a fake `/run/secrets` file into the image.
