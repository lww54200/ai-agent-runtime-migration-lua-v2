package.path = "./src/?.lua;" .. package.path
local m = require("ai_agent_migration")

local tests, passed = {}, 0
local function test(name, fn) tests[#tests+1] = { name = name, fn = fn } end
local function assert_eq(a, b, msg) if a ~= b then error((msg or "not equal") .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2) end end
local function assert_true(v, msg) if not v then error(msg or "expected true", 2) end end
local function assert_error(fn, contains)
  local ok, err = pcall(fn)
  if ok then error("expected error", 2) end
  if contains and not tostring(err):find(contains, 1, true) then error("error did not contain '" .. contains .. "': " .. tostring(err), 2) end
end

local function sample()
  return {
    identity = { agent_id = "agent-1", name = "Agent One", runtime = "runtime-a", created_at = "2026-05-05T00:00:00Z" },
    rights_constraints = { can_export = true, can_import = true, allowed_runtimes = { "runtime-b", "runtime-c" }, data_retention_days = 7 },
    consent_flags = { user_consent = true, operator_consent = true, scope = "demo" },
    memory = { facts = { "a", "b" }, nested = { score = 3 } },
    capabilities = { tools = { "read" } },
    runtime_config = { temperature = 0.1 },
    custom = { tag = "x" }
  }
end

test("manifest_schema exposes required fields", function()
  local s = m.manifest_schema()
  assert_eq(s.schema_version, "1.0.0")
  assert_true(#s.required >= 7)
end)

test("export_bundle creates deterministic manifest with opts", function()
  local b = m.export_bundle(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  assert_eq(b.bundle_id, "bundle-1")
  assert_eq(b.identity.agent_id, "agent-1")
  assert_true(b.integrity.state_hash:find("fnv1a32:", 1, true) == 1)
end)

test("export_json returns JSON string", function()
  local json = m.export_json(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  assert_true(type(json) == "string")
  assert_true(json:find('"schema_version":"1.0.0"', 1, true) ~= nil)
end)

test("import_bundle round-trips key state", function()
  local json = m.export_json(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  local imported = m.import_bundle(json, { target_runtime = "runtime-b", imported_at = "2026-05-05T00:01:00Z" })
  assert_eq(imported.identity.agent_id, "agent-1")
  assert_eq(imported.memory.nested.score, 3)
  assert_eq(imported.migration.bundle_id, "bundle-1")
end)

test("denies export without user consent", function()
  local s = sample(); s.consent_flags.user_consent = false
  assert_error(function() m.export_bundle(s) end, "user_consent")
end)

test("denies export when rights forbid it", function()
  local s = sample(); s.rights_constraints.can_export = false
  assert_error(function() m.export_bundle(s) end, "can_export")
end)

test("denies import when rights forbid it", function()
  local b = m.export_bundle(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  b.rights_constraints.can_import = false
  assert_error(function() m.import_bundle(b, { target_runtime = "runtime-b" }) end, "can_import")
end)

test("denies import into unapproved runtime", function()
  local b = m.export_bundle(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  assert_error(function() m.import_bundle(b, { target_runtime = "runtime-z" }) end, "target runtime")
end)

test("detects integrity tampering", function()
  local b = m.export_bundle(sample(), { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  b.state.memory.nested.score = 999
  assert_error(function() m.import_bundle(b, { target_runtime = "runtime-b" }) end, "integrity")
end)

test("requires identity metadata", function()
  local s = sample(); s.identity.agent_id = ""
  assert_error(function() m.export_bundle(s) end, "identity.agent_id")
end)

test("JSON decoder handles arrays and booleans", function()
  local v = m.decode_json('{"a":[1,2],"b":true,"c":"ok"}')
  assert_eq(v.a[2], 2)
  assert_eq(v.b, true)
  assert_eq(v.c, "ok")
end)

test("deep copy prevents source mutation from changing bundle", function()
  local s = sample()
  local b = m.export_bundle(s, { created_at = "2026-05-05T00:00:00Z", bundle_id = "bundle-1" })
  s.memory.nested.score = 42
  assert_eq(b.state.memory.nested.score, 3)
end)

for _, t in ipairs(tests) do
  local ok, err = pcall(t.fn)
  if ok then
    passed = passed + 1
    print("ok - " .. t.name)
  else
    print("not ok - " .. t.name .. "\n  " .. tostring(err))
    os.exit(1)
  end
end
print(string.format("%d/%d tests passed", passed, #tests))
