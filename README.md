# plugin-mcp

The MCP plugin for [Scarab](https://github.com/thulasi-ram/scarab-ci): an MCP
server that apps such as claude.ai reach through the endpoint Scarab serves for
its installation. Each tool calls Scarab's API for the person using the app,
and only with the operations its entry in `manifest.json` names.

Usage: [MCP plugin](https://thulasi-ram.github.io/scarab-ci/usage/mcp-plugin/).

## Install

1. **Operator:** list the image repository in the Helm values:

   ```yaml
   plugins:
     enabled: true
     trustedPublishers:
       - ghcr.io/scarab-ci/plugin-mcp
   ```

2. **Org admin:** fetch the manifest at a full commit of this repository,
   `github.com/scarab-ci/plugin-mcp//manifest.json@<commit>`, and install the
   image built from the same commit, pinned by digest. Each push to `main`
   publishes `ghcr.io/scarab-ci/plugin-mcp` for linux/amd64 and linux/arm64,
   tagged `sha-<commit>` and `edge`:

   ```sh
   docker buildx imagetools inspect ghcr.io/scarab-ci/plugin-mcp:sha-<commit>
   ```

## Verify a release

The image of a release is signed with
[cosign](https://docs.sigstore.dev/cosign/), and has a build provenance (which
workflow built it, from which commit) and an SBOM for each platform. They help
you check that what you install is what this repository built. They do not say
that it has no bugs.

Releases up to `v0.1.2` have none of this, and the commands below fail on them.

There is no public key to fetch. The signature's certificate names the workflow
file and the tag it ran for, and GitHub vouches for both:

| | |
|---|---|
| Identity | `https://github.com/scarab-ci/plugin-mcp/.github/workflows/image.yml@refs/tags/v<version>` |
| Issuer | `https://token.actions.githubusercontent.com` |

Use cosign 3.1.7 or later:

```sh
VERSION=X.Y.Z
DIGEST=$(docker buildx imagetools inspect "ghcr.io/scarab-ci/plugin-mcp:$VERSION" --format '{{.Manifest.Digest}}')

cosign verify "ghcr.io/scarab-ci/plugin-mcp@$DIGEST" \
  --certificate-identity "https://github.com/scarab-ci/plugin-mcp/.github/workflows/image.yml@refs/tags/v$VERSION" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

Add `--certificate-github-workflow-sha <commit>`, with the commit you install
`manifest.json` at, to check that the image was built from the same one. Then
install the image by the digest you checked.

The provenance and the SBOMs need the [GitHub CLI](https://cli.github.com/),
signed in:

```sh
gh attestation verify "oci://ghcr.io/scarab-ci/plugin-mcp@$DIGEST" \
  --repo scarab-ci/plugin-mcp \
  --cert-identity "https://github.com/scarab-ci/plugin-mcp/.github/workflows/image.yml@refs/tags/v$VERSION"
```

Add `--predicate-type https://cyclonedx.org/bom` to check the SBOMs instead, and
`--format json` to get their text.

Images of main (`edge`, `sha-<commit>`) are signed too, with `@refs/heads/main`
at the end of the identity. A release is built again from the same commit, so its
digest is not the one of `sha-<commit>`. `sha-<commit>` is set before the image
is signed, and stays when the signing fails. `candidate-v<version>` is a
release's image before its scan: do not install it.

A release is scanned for known CVEs before its version tag is set, and the newest
release every Monday (`.github/workflows/image-scan.yml`).

## Connect from Claude Code

Needs Scarab 0.20.1 or later. The org must list `claude.ai` among its client
metadata hosts; the same host serves Claude Code's metadata document,
`https://claude.ai/oauth/claude-code-client-metadata`.

```sh
claude mcp add --transport http <name> <endpoint URL>
```

Use the endpoint URL exactly as Scarab shows it, with no trailing `/`. Run
`/mcp` in Claude Code to sign in. The browser opens Scarab's consent page,
which asks for a passkey.

Other native clients work when their metadata document lists a loopback
redirect: `http://localhost/...`, `http://127.0.0.1/...` or `http://[::1]/...`.

More: [Connect from Claude Code](https://thulasi-ram.github.io/scarab-ci/usage/mcp-plugin/#connect-from-claude-code).

## Develop

```sh
cargo test
cargo clippy --all-targets --all-features -- -D warnings
docker build -t plugin-mcp .
```

The tests need no database and make no network calls. The `scarab-plugin`
dev-dependency (the manifest types) is pinned to a Scarab release tag.

`tests/fixtures/plugin_api_routes.json` maps each Scarab API route the tools
call to its operation. Scarab keeps a copy at
`crates/scarab-server/tests/fixtures/plugins/mcp-plugin-api-routes.json` and
checks each route is served with that operation. When this file changes,
change that copy in the same release.

### Release

Tag `v<version>` on `main`. The tag's `image` run builds, scans and signs the
image, and then tags it `<version>`, `<major>.<minor>` and `latest`. When the
scan finds a critical CVE with a fix, or a base image past its end of life, the
run fails and no version tag is set. Fix it on `main` and tag the next version.

## License

AGPL-3.0-only, as Scarab.
