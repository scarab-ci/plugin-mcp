# syntax=docker/dockerfile:1
#
# The MCP plugin for Scarab: an MCP server that apps such as claude.ai reach
# through the endpoint Scarab serves for its installation. An org admin
# installs it like any plugin that registers an endpoint: manifest.json from
# this repository at a commit, and this image pinned by digest from a
# repository the operator lists in `plugins.trustedPublishers`. The plugin
# runtime runs it in the `scarab-plugins` namespace under the restricted Pod
# Security profile. .github/workflows/image.yml publishes it as
# ghcr.io/scarab-ci/plugin-mcp.
#
# Distroless, uid 65532, nothing but the binary, libc and CA roots: it writes
# nothing, so it runs on the read-only root the runtime sets, and it has no
# shell.
#
#   docker build -t plugin-mcp .

FROM rust:1-bookworm AS chef

RUN apt-get update && apt-get install -y --no-install-recommends \
        pkg-config \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

COPY rust-toolchain.toml ./
RUN rustc --version
RUN cargo install cargo-chef --locked --version 0.1.78

FROM chef AS planner
COPY Cargo.toml Cargo.lock ./
COPY src ./src
RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS builder
COPY --from=planner /src/recipe.json recipe.json
RUN cargo chef cook --release --locked --recipe-path recipe.json

COPY Cargo.toml Cargo.lock ./
COPY src ./src

RUN cargo build --release --locked --bin scarab-plugin-mcp \
    && cp target/release/scarab-plugin-mcp /usr/local/bin/scarab-plugin-mcp

FROM gcr.io/distroless/cc-debian12:nonroot@sha256:9dac0a79194e45a7da0158a9c6da57b217585af0786db3845d1f0ec1a0dd182f AS plugin
COPY --from=builder /usr/local/bin/scarab-plugin-mcp /usr/local/bin/scarab-plugin-mcp
# Numeric, so `runAsNonRoot` can verify it without resolving a name (the
# restricted profile; the runtime also sets runAsUser 65532).
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/scarab-plugin-mcp"]
