package = "ai_agent_migration"
version = "1.0.0-1"
source = {
  url = "git+https://example.invalid/ai-agent-runtime-migration-lua-v2.git",
  tag = "v1.0.0"
}
description = {
  summary = "Portable AI agent runtime migration bundle library in Lua",
  detailed = [[
    Exports and imports portable AI agent state bundles with identity metadata,
    rights constraints, consent flags, manifest schema metadata, and deterministic
    integrity checks. Designed for local/offline agent runtime migration tooling.
  ]],
  homepage = "https://example.invalid/ai-agent-runtime-migration-lua-v2",
  license = "MIT"
}
dependencies = {
  "lua >= 5.1"
}
build = {
  type = "builtin",
  modules = {
    ai_agent_migration = "src/ai_agent_migration.lua"
  }
}
