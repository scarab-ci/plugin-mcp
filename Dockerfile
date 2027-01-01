# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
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

# The version of rust-toolchain.toml. Every image here is pinned by digest.
FROM rust:1.97.0-trixie@sha256:b92b8c8574f8f3b207fcb0912fb3e2de4041580b5934d90312d53938c9a038a9 AS chef

RUN apt-get update && apt-get install -y --no-install-recommends \
        pkg-config \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src

COPY rust-toolchain.toml ./
RUN rustc --version
RUN cargo install cargo-chef --locked --version 0.1.78

# cargo-auditable writes the list of crates into the binary. Without it an SBOM
# or a CVE scan of this image sees the Debian packages and no crate.
ADD --checksum=sha256:fb53604bb3adb21bf08e2ba8277a9b6aa33e3d67345adf53f9889a71b3978cf2 \
    https://static.crates.io/crates/cargo-auditable/cargo-auditable-0.7.8.crate /tmp/cargo-auditable.crate
RUN tar -xzf /tmp/cargo-auditable.crate -C /tmp \
    && cargo install --locked --path /tmp/cargo-auditable-0.7.8 \
    && rm -rf /tmp/cargo-auditable*

FROM chef AS planner
COPY Cargo.toml Cargo.lock ./
COPY src ./src
RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS builder
COPY --from=planner /src/recipe.json recipe.json
RUN cargo chef cook --release --locked --recipe-path recipe.json

COPY Cargo.toml Cargo.lock ./
COPY src ./src

RUN cargo auditable build --release --locked --bin scarab-plugin-mcp \
    && readelf --sections --wide target/release/scarab-plugin-mcp | grep -q '\.dep-v0' \
    && cp target/release/scarab-plugin-mcp /usr/local/bin/scarab-plugin-mcp

FROM gcr.io/distroless/cc-debian13:nonroot@sha256:147226966a55b5d45e282d5c504872f2b0abcc2ef2a3a7eba44f8e175f872bdd AS plugin
COPY --from=builder /usr/local/bin/scarab-plugin-mcp /usr/local/bin/scarab-plugin-mcp
# Numeric, so `runAsNonRoot` can verify it without resolving a name (the
# restricted profile; the runtime also sets runAsUser 65532).
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/scarab-plugin-mcp"]
