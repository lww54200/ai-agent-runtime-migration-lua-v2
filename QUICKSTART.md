# QUICKSTART

Get a reviewer-verifiable run in under 3 minutes.

## 1. Run tests

```bash
cd ai-agent-runtime-migration-lua-v2
npm test
```

Expected output:

```text
12/12 tests passed
```

If Lua is not installed, the same command runs deterministic fallback checks and ends with:

```text
15/15 fallback tests passed
```

## 2. Run the Lua example, if Lua is installed

```bash
lua examples.lua
```

Sample output starts with a JSON migration bundle and ends with:

```text
imported agent: agent-demo-001 into lua-sandbox
```

## 3. Inspect sample input and output

Sample input:

```bash
cat sample_data/agent_state.json
```

Sample output bundle:

```bash
cat output/sample_bundle.json
```

The bundle includes:

- `identity`: agent metadata.
- `rights_constraints`: export/import permissions and runtime allowlist.
- `consent_flags`: consent scope and flags.
- `state`: portable memory/capabilities/runtime config.
- `integrity`: deterministic state hash.
