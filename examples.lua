package.path = "./src/?.lua;" .. package.path
local migration = require("ai_agent_migration")

local sample = {
  identity = { agent_id = "agent-demo-001", name = "Portable Research Assistant", runtime = "openclaw-lua-demo", created_at = "2026-05-05T00:00:00Z" },
  rights_constraints = { can_export = true, can_import = true, allowed_runtimes = { "lua-sandbox", "agent-runtime-v2" }, data_retention_days = 30 },
  consent_flags = { user_consent = true, operator_consent = true, scope = "portable-state-demo" },
  memory = { facts = { "prefers concise summaries" } },
  capabilities = { tools = { "read", "write" } },
  runtime_config = { model = "local-demo-model", temperature = 0.2 }
}

local json = migration.export_json(sample, { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-demo-001" })
print(json)

local imported = migration.import_bundle(json, { target_runtime = "lua-sandbox", imported_at = "2026-05-05T00:01:00Z" })
print("imported agent: " .. imported.identity.agent_id .. " into lua-sandbox")
