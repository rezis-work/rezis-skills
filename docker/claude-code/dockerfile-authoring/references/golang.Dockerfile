# syntax=docker/dockerfile:1
# Pattern from the course's api-golang Dockerfile.8.
# The video pinned golang:1.19-bullseye (EOL). Use the go version required by go.mod.
# golang:1.27.4-bookworm exists; change the tag if go.mod asks for a different minor.
# Binaries are written to /out so they do not collide with the healthcheck/
# source directory (the published course Dockerfile's -o path and COPY path disagree).

FROM golang:1.27.4-bookworm AS build-base

WORKDIR /app

COPY go.mod go.sum ./

RUN --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    go mod download

FROM build-base AS dev

# Course pins (2023): github.com/cosmtrek/air@v1.43.0 and
# github.com/go-delve/delve/cmd/dlv@v1.20.2.
# The air module path is now github.com/air-verse/air. Pin a real release tag.
RUN go install github.com/air-verse/air@v1.67.5 && \
    go install github.com/go-delve/delve/cmd/dlv@v1.27.2

COPY . .

CMD ["air", "-c", ".air.toml"]

FROM build-base AS build-production

RUN useradd --uid 1001 --no-create-home --shell /usr/sbin/nologin nonroot

COPY . .

# CGO_ENABLED=0 produces a static binary without the external linker the
# course needed (`-ldflags="-linkmode external -extldflags -static" -tags netgo`).
RUN CGO_ENABLED=0 go build -o /out/healthcheck ./healthcheck/healthcheck.go
RUN CGO_ENABLED=0 go build -o /out/api .

FROM scratch AS production

ENV GIN_MODE=release

COPY --from=build-production /etc/passwd /etc/passwd
COPY --from=build-production /out/healthcheck /healthcheck
COPY --from=build-production /out/api /api

USER nonroot

EXPOSE 8080

CMD ["/api"]
