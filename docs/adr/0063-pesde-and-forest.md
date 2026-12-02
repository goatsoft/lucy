# 0063: Publish on pesde and Forest instead of Wally

## Status

Accepted. Supersedes the Wally publishing parts of ADR 0009 and ADR 0012.

## Context

ADR 0009 and ADR 0012 assumed Lucy would publish its Luau package to Wally
(`goatsoft/lucy`) and use Wally to install TestEZ for development. In practice,
Wally's registry ownership and scope approval process is gatekept and slow,
blocking releases.

Both **pesde** (`pesde.dev`) and **Forest** (`forest.dev`) support Roblox Luau
packages natively with self-service scopes, modern manifests, and explicit
packaging controls.

## Decision

- Publish Lucy (`goatsoft/lucy`) on **pesde** (`pesde.toml`) and **Forest**
  (`forest.json` + `.forestignore`), alongside the copy-in CLI (`scripts/add.luau`).
- Remove `wally.toml`, `wally.lock`, and the `wally` entry in `rokit.toml`.
- Keep `default.project.json` at the root for Rojo and direct-source consumers.
- Keep the published Luau package strictly limited to the runtime library:
  - `pesde.toml` uses an `includes` allow-list (`pesde.toml`, `README.md`,
    `LICENSE`, `docs/**/*.md`, `src/**/*.luau`) with explicit negations for
    `!docs/adr/**`, `!docs/plans/**`, `!src/**/*.spec.luau` and
    `!src/Testing/**` (plus `.pesdeignore`). `build_files = ["src"]` keeps only
    `src/` synced into Roblox.
  - `.forestignore` excludes `**/*.spec.luau`, `Testing/`, `src/Testing/`,
    `docs/`, `adr/`, `plans/`, and all repo tooling and site folders.
- Manage the `TestEZ` dev dependency in `forest.json`'s `DevPackages` mount
  (local only, never published).
- Enforce manifest sync, packaging allow/ignore rules, and exclusion of ADRs and
  plans from both packages and agent skills in CI via `scripts/check-package.ts`.

## Consequences

- Games install Lucy with `pesde add goatsoft/lucy`, `forest install goatsoft/lucy`,
  or the copy-in CLI.
- `pesde.toml`, `forest.json`, and `plugins/lucy/.claude-plugin/plugin.json` must
  keep their `version` in sync on release (checked in CI).
- Historical ADRs (`0008`, `0009`, `0011`, `0012`, `0013`, `0021`, `0023`, `0027`)
  remain unchanged as historical record.
