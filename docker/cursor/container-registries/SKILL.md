---
name: container-registries
description: >-
  Tag, push, and pull images on Docker Hub and GitHub Container Registry
  (ghcr.io). Prefer immutable tags and digests over latest, and push from CI.
  Use when running docker login, docker tag, or docker push, choosing a tag
  scheme, pinning an image by digest, or writing a GitHub Actions
  build-and-push workflow.
---

# Container registries

A registry stores images so another laptop, a CI job, or a server can pull the same artifact. Public pulls of public images need no login. Pushing, and any pull of a private image, needs an authenticated client. The course (2:23:46) pushes one scratch image to Docker Hub and to GHCR.

Docker Hub names have no host: `namespace/repository:tag`. Other registries prefix the host. GHCR is `ghcr.io/OWNER/IMAGE:TAG`. The same image id can carry many tags. A digest (`sha256:...`) names the manifest bytes and does not move.

## Login

Docker Desktop's credential helper stores tokens in the macOS keychain or Windows Credential Manager. On a server, use a short-lived token and `--password-stdin` so the token is not in the process list or shell history.

```bash
docker login
# username and a Docker Hub access token, not your account password

echo "$GHCR_TOKEN" | docker login ghcr.io -u USERNAME --password-stdin
```

The course created a GitHub personal access token with the packages permission, logged in, pushed, then revoked the token. In GitHub Actions, `GITHUB_TOKEN` with `packages: write` replaces a personal token for GHCR. Cloud registries often use their own helper (`gcloud auth configure-docker` for Artifact Registry, `aws ecr get-login-password` for ECR). Follow that registry's current login doc.

## Tag and push

```bash
docker build -t my-scratch-image .
docker tag my-scratch-image namespace/my-scratch-image:abc123
docker push namespace/my-scratch-image:abc123

docker tag my-scratch-image ghcr.io/OWNER/my-scratch-image:abc123
docker push ghcr.io/OWNER/my-scratch-image:abc123
```

Omitting the tag applies `latest`. The course pushed `latest` once to show the default, then said not to use it for anything you share. Treat every tag you push as immutable: do not build again and push the same tag. A local dev tag you never push can be reused.

Useful tags, which the course combines:

- git commit SHA (short or full)
- CI build id
- date plus SHA (`20230425-abcdef0`), which is what his GitHub Action emitted
- semver (`1.4.2`), plus major.minor if you intentionally move that pointer

Pull by digest when the deployer must not move:

```bash
docker buildx imagetools inspect namespace/app:1.4.2
docker pull namespace/app:1.4.2@sha256:<digest>
```

A tag in a Dockerfile `FROM` line should get the same treatment for images you do not rebuild yourself.

## Multi-arch

```bash
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t namespace/app:1.4.2 \
  --push .
```

One tag then points at a manifest list. The course built amd64, arm64, and arm/v7 with QEMU and pushed the list to Docker Hub.

## CI

Production images are built in CI, not on a laptop. The course's workflow (`.github/workflows/image-ci.yml`) checks out, generates tags with `docker/metadata-action`, logs into Docker Hub, `docker/build-push-action`, then Trivy with `exit-code: 1` on `CRITICAL`.

A current shape of that workflow is `references/github-actions-build-push.yml`. Action majors move; the file pins majors that exist as of 2026 (`checkout` v7, `metadata-action` v6, `login-action` v4, `build-push-action` v7, `trivy-action` v0.36.0). Pin those actions to a commit SHA in a real repository.

The course workflow also emitted a `latest` tag. Keep a moving `latest` only as a convenience pointer. Deploy the date-SHA tag or the digest.

Do not scan and push in an order that marks a vulnerable image as the deployed tag. Either fail the job before the deploy step consumes the tag, or push only after the scan exits 0. The course pushed and then scanned, failing the job on critical CVEs so a human would notice; the tag was already on the registry. Prefer scanning the built image locally in the job (`trivy image --input` on the tarball, or Buildx's local output) before `push: true` if the registry must not contain a failed build.

## Checklist

- [ ] Image name includes the registry host unless it is Docker Hub.
- [ ] The tag records the commit (and a version, if you cut releases). It is not `latest` alone.
- [ ] The tag is not overwritten.
- [ ] The deploy config pulls that tag or, better, `tag@sha256:digest`.
- [ ] CI tokens are repository secrets or `GITHUB_TOKEN`, not values in the workflow file.
- [ ] The workflow file's Dockerfile path and context match the repository layout. The course built `06-building-container-images/api-node/Dockerfile.8` with context `05-example-web-application/api-node` because the course repo splits them. An app repo usually has both in the service directory.
