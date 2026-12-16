# Build and run the Bird API as a static binary on a distroless base.
#
# The runtime stage is gcr.io/distroless/static-debian12, which carries a CA
# bundle but no shell and no package manager. The binary therefore has to be
# fully static: CGO_ENABLED=0 leaves it with no libc dependency, and the CA
# bundle is what lets it reach Supabase, BallDontLie and the AWS APIs over TLS.

# Both bases are pinned by digest, not just by tag. golang:1.25-bookworm and
# distroless :nonroot are both rebuilt regularly, so the same tag resolves to
# different bytes over time -- which means the image CI builds on a pull
# request need not be the image the deploy builds from the same commit. Go
# dependencies are already pinned by go.sum; this closes the same gap for the
# base layers. Bump these deliberately.
FROM golang:1.27-bookworm@sha256:d4287285014a0f2664e06158c254c19ac707abbdc2120e66cf6a5b6b6d29ed8f AS build

WORKDIR /src

# Dependencies are copied first so a change to application code does not
# invalidate the module download layer.
COPY go.mod go.sum ./
RUN go mod download

COPY . .

# -trimpath keeps build-machine paths out of panic traces, which otherwise leak
# the absolute path of whatever runner built the image.
RUN CGO_ENABLED=0 GOOS=linux go build \
        -trimpath \
        -ldflags="-s -w" \
        -o /out/server ./cmd/server

FROM gcr.io/distroless/static-debian12:nonroot@sha256:afa5c872c891853ca7fcf1f12c3edb23f7eeef36189728842dd51042ff57f7ab

COPY --from=build /out/server /server

# Informational only; the port the server actually binds comes from PORT.
EXPOSE 8080

USER nonroot:nonroot

ENTRYPOINT ["/server"]
