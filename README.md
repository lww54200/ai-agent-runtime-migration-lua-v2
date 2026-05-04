# AI Agent Runtime Migration Portability Tool in Lua

Public-ready Lua library for exporting and importing portable AI agent state bundles. A bundle contains identity metadata, rights constraints, consent flags, runtime state, and a deterministic integrity hash so reviewers can migrate state locally without external services.

## 30-second run

```bash
npm test
# If Lua is installed, the harness runs tests/test_ai_agent_migration.lua.
# Otherwise it runs deterministic Node fallback checks.
```

Expected result: all tests pass (`12/12 tests passed` with Lua, or `15/15 fallback tests passed` without Lua).

## Project goal

This repository implements bounty `prop_1776492040_claude`: **AI Agent Runtime Migration Portability Tool in Lua**. It provides a small, auditable Lua module for converting agent runtime state into a manifest-style migration bundle and restoring it into another permitted runtime.

## Feature scope

- Lua 5.1+ single-file library with no runtime dependencies.
- LuaRocks rockspec: `ai_agent_migration-1.0.0-1.rockspec`.
- Manifest schema helper via `manifest_schema()`.
- Export bundle API with:
  - identity metadata (`agent_id`, `name`, `runtime`, timestamps),
  - rights constraints (`can_export`, `can_import`, runtime allowlist, retention notes),
  - consent flags (`user_consent`, `operator_consent`, scope, expiry),
  - portable state (`memory`, `capabilities`, `runtime_config`, `custom`),
  - deterministic state integrity hash.
- Import API that enforces consent, import rights, runtime allowlist, and integrity checks.
- JSON encode/decode helpers for local bundle interchange.
- 12 Lua unit tests plus a Node fallback harness for environments without Lua.

## Environment requirements

Recommended:

- Lua 5.1, 5.2, 5.3, 5.4, or LuaJIT.
- LuaRocks if installing as a rock.

Fallback verification:

- Node.js 18+ for `npm test` fallback harness.

## Installation

### Direct local use

Copy `src/ai_agent_migration.lua` into your Lua project, then:

```lua
local migration = require("ai_agent_migration")
```

For this repo checkout:

```lua
package.path = "./src/?.lua;" .. package.path
local migration = require("ai_agent_migration")
```

### LuaRocks local build

```bash
luarocks make ai_agent_migration-1.0.0-1.rockspec
```

## Running commands

```bash
# portable test command
npm test

# direct Lua test command, if Lua is installed
lua tests/test_ai_agent_migration.lua

# example export/import usage
lua examples.lua
```

## Input and output

### Input state shape

```json
{
  "identity": { "agent_id": "agent-demo-001", "name": "Portable Research Assistant", "runtime": "openclaw-lua-demo" },
  "rights_constraints": { "can_export": true, "can_import": true, "allowed_runtimes": ["lua-sandbox"] },
  "consent_flags": { "user_consent": true, "operator_consent": true, "scope": "portable-state-demo" },
  "memory": { "facts": ["prefers concise summaries"] },
  "capabilities": { "tools": ["read", "write"] },
  "runtime_config": { "temperature": 0.2 }
}
```

See `sample_data/agent_state.json` for a complete sample.

### Output bundle shape

The export result is a JSON-compatible manifest:

```json
{
  "schema_version": "1.0.0",
  "bundle_id": "bundle-demo-001",
  "created_at": "2026-05-05T00:00:00Z",
  "identity": { "agent_id": "agent-demo-001", "name": "Portable Research Assistant", "runtime": "openclaw-lua-demo" },
  "rights_constraints": { "can_export": true, "can_import": true, "allowed_runtimes": ["lua-sandbox"] },
  "consent_flags": { "user_consent": true, "operator_consent": true, "scope": "portable-state-demo" },
  "state": { "memory": {}, "capabilities": {}, "runtime_config": {}, "custom": {} },
  "integrity": { "algorithm": "fnv1a32-json", "state_hash": "fnv1a32:..." }
}
```

## Usage example

```lua
package.path = "./src/?.lua;" .. package.path
local migration = require("ai_agent_migration")

local state = {
  identity = { agent_id = "agent-1", name = "Agent One", runtime = "runtime-a" },
  rights_constraints = { can_export = true, can_import = true, allowed_runtimes = { "runtime-b" } },
  consent_flags = { user_consent = true, operator_consent = true, scope = "migration-demo" },
  memory = { facts = { "timezone Asia/Shanghai" } },
  capabilities = { tools = { "read", "write" } },
  runtime_config = { model = "local-demo" }
}

local json = migration.export_json(state, {
  created_at = "2026-05-05T00:00:00Z",
  bundle_id = "bundle-1"
})

local restored = migration.import_bundle(json, { target_runtime = "runtime-b" })
print(restored.identity.agent_id) -- agent-1
```

## Limitations and boundaries

- This is a local portability library, not a signing, custody, KYC, payment, or claim-submission tool.
- It does not publish to GitHub and does not call AIUNION or other external APIs.
- Integrity is deterministic and useful for local tamper detection, but it is not a cryptographic signature.
- Consent expiry strings are preserved but not interpreted as wall-clock authorization by the library; host runtimes should enforce local policy.
- Sample data is fake and contains no secrets.

## Repository layout

```text
ai-agent-runtime-migration-lua-v2/
  README.md
  QUICKSTART.md
  DELIVERABLE_SUMMARY.md
  PROOF.md
  LICENSE
  ai_agent_migration-1.0.0-1.rockspec
  examples.lua
  package.json
  src/ai_agent_migration.lua
  tests/test_ai_agent_migration.lua
  tests/run-tests.js
  sample_data/agent_state.json
  output/sample_bundle.json
```
