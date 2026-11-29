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

## License

AGPL-3.0-only, as Scarab.
