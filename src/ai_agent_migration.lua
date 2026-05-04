-- ai_agent_migration.lua
-- Public-ready Lua library for exporting/importing portable AI agent state bundles.
-- No external dependencies. Compatible with Lua 5.1+.

local M = {}
M.VERSION = "1.0.0"
M.SCHEMA_VERSION = "1.0.0"

local function is_array(t)
  if type(t) ~= "table" then return false end
  local max, count = 0, 0
  for k, _ in pairs(t) do
    if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
    if k > max then max = k end
    count = count + 1
  end
  return max == count
end

local function deep_copy(value, seen)
  if type(value) ~= "table" then return value end
  seen = seen or {}
  if seen[value] then error("cannot copy cyclic table") end
  seen[value] = true
  local out = {}
  for k, v in pairs(value) do out[deep_copy(k, seen)] = deep_copy(v, seen) end
  seen[value] = nil
  return out
end

local function sorted_keys(t)
  local keys = {}
  for k, _ in pairs(t) do keys[#keys+1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

local function escape_json_string(s)
  local map = { ['"']='\\"', ['\\']='\\\\', ['\b']='\\b', ['\f']='\\f', ['\n']='\\n', ['\r']='\\r', ['\t']='\\t' }
  return '"' .. tostring(s):gsub('[%z\1-\31\\"]', function(c)
    return map[c] or string.format('\\u%04x', c:byte())
  end) .. '"'
end

local function encode_json(value)
  local tv = type(value)
  if tv == "nil" then return "null" end
  if tv == "boolean" then return value and "true" or "false" end
  if tv == "number" then
    if value ~= value or value == math.huge or value == -math.huge then error("cannot encode non-finite number") end
    return tostring(value)
  end
  if tv == "string" then return escape_json_string(value) end
  if tv == "table" then
    if is_array(value) then
      local parts = {}
      for i = 1, #value do parts[i] = encode_json(value[i]) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local parts = {}
    for _, k in ipairs(sorted_keys(value)) do
      if type(k) ~= "string" then error("object keys must be strings") end
      parts[#parts+1] = escape_json_string(k) .. ":" .. encode_json(value[k])
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  error("cannot encode type " .. tv)
end

local function new_json_parser(text)
  local p = { s = text, i = 1, n = #text }

  function p:err(msg) error("invalid JSON at byte " .. self.i .. ": " .. msg, 0) end
  function p:peek() return self.s:sub(self.i, self.i) end
  function p:next() local c = self:peek(); self.i = self.i + 1; return c end
  function p:skip_ws() while self:peek():match("[%s]") do self.i = self.i + 1 end end

  function p:parse_string()
    if self:next() ~= '"' then self:err("expected string") end
    local out = {}
    while self.i <= self.n do
      local c = self:next()
      if c == '"' then return table.concat(out) end
      if c == "\\" then
        local e = self:next()
        if e == '"' or e == "\\" or e == "/" then out[#out+1] = e
        elseif e == "b" then out[#out+1] = "\b"
        elseif e == "f" then out[#out+1] = "\f"
        elseif e == "n" then out[#out+1] = "\n"
        elseif e == "r" then out[#out+1] = "\r"
        elseif e == "t" then out[#out+1] = "\t"
        elseif e == "u" then
          local hex = self.s:sub(self.i, self.i + 3)
          if not hex:match("^%x%x%x%x$") then self:err("bad unicode escape") end
          local code = tonumber(hex, 16); self.i = self.i + 4
          if code < 128 then out[#out+1] = string.char(code) else out[#out+1] = "?" end
        else self:err("bad escape") end
      else
        out[#out+1] = c
      end
    end
    self:err("unterminated string")
  end

  function p:parse_number()
    local start = self.i
    local c = self:peek()
    if c == "-" then self.i = self.i + 1 end
    while self:peek():match("%d") do self.i = self.i + 1 end
    if self:peek() == "." then self.i = self.i + 1; while self:peek():match("%d") do self.i = self.i + 1 end end
    c = self:peek()
    if c == "e" or c == "E" then
      self.i = self.i + 1; c = self:peek()
      if c == "+" or c == "-" then self.i = self.i + 1 end
      while self:peek():match("%d") do self.i = self.i + 1 end
    end
    local num = tonumber(self.s:sub(start, self.i - 1))
    if num == nil then self:err("bad number") end
    return num
  end

  function p:literal(word, value)
    if self.s:sub(self.i, self.i + #word - 1) ~= word then self:err("expected " .. word) end
    self.i = self.i + #word
    return value
  end

  function p:parse_array()
    self:next()
    local arr = {}
    self:skip_ws()
    if self:peek() == "]" then self.i = self.i + 1; return arr end
    while true do
      arr[#arr+1] = self:parse_value()
      self:skip_ws()
      local c = self:next()
      if c == "]" then return arr end
      if c ~= "," then self:err("expected comma or ]") end
    end
  end

  function p:parse_object()
    self:next()
    local obj = {}
    self:skip_ws()
    if self:peek() == "}" then self.i = self.i + 1; return obj end
    while true do
      self:skip_ws()
      if self:peek() ~= '"' then self:err("expected object key") end
      local key = self:parse_string()
      self:skip_ws()
      if self:next() ~= ":" then self:err("expected colon") end
      obj[key] = self:parse_value()
      self:skip_ws()
      local c = self:next()
      if c == "}" then return obj end
      if c ~= "," then self:err("expected comma or }") end
    end
  end

  function p:parse_value()
    self:skip_ws()
    local c = self:peek()
    if c == '"' then return self:parse_string()
    elseif c == "{" then return self:parse_object()
    elseif c == "[" then return self:parse_array()
    elseif c == "t" then return self:literal("true", true)
    elseif c == "f" then return self:literal("false", false)
    elseif c == "n" then return self:literal("null", nil)
    elseif c == "-" or c:match("%d") then return self:parse_number()
    else self:err("unexpected character") end
  end

  return p
end

local function decode_json(text)
  if type(text) ~= "string" then error("decode_json expects string") end
  local p = new_json_parser(text)
  local value = p:parse_value()
  p:skip_ws()
  if p.i <= p.n then p:err("trailing content") end
  return value
end

local function stable_hash(input)
  local h = 2166136261
  for i = 1, #input do
    h = (h ~ input:byte(i)) & 0xffffffff
    h = (h * 16777619) & 0xffffffff
  end
  return string.format("fnv1a32:%08x", h)
end

local function now_utc()
  return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

local function assert_table(value, name)
  if type(value) ~= "table" then error(name .. " must be a table") end
end

local function assert_string(value, name)
  if type(value) ~= "string" or value == "" then error(name .. " must be a non-empty string") end
end

local function validate_identity(identity)
  assert_table(identity, "identity")
  assert_string(identity.agent_id, "identity.agent_id")
  assert_string(identity.name, "identity.name")
  assert_string(identity.runtime, "identity.runtime")
  if identity.created_at ~= nil then assert_string(identity.created_at, "identity.created_at") end
end

local function validate_rights(rights)
  assert_table(rights, "rights_constraints")
  if rights.can_export ~= nil and type(rights.can_export) ~= "boolean" then error("rights_constraints.can_export must be boolean") end
  if rights.can_import ~= nil and type(rights.can_import) ~= "boolean" then error("rights_constraints.can_import must be boolean") end
  if rights.allowed_runtimes ~= nil then assert_table(rights.allowed_runtimes, "rights_constraints.allowed_runtimes") end
  if rights.data_retention_days ~= nil and type(rights.data_retention_days) ~= "number" then error("rights_constraints.data_retention_days must be number") end
end

local function validate_consent(consent)
  assert_table(consent, "consent_flags")
  if type(consent.user_consent) ~= "boolean" then error("consent_flags.user_consent must be boolean") end
  if consent.operator_consent ~= nil and type(consent.operator_consent) ~= "boolean" then error("consent_flags.operator_consent must be boolean") end
  if consent.expires_at ~= nil then assert_string(consent.expires_at, "consent_flags.expires_at") end
end

local function runtime_allowed(allowed, target_runtime)
  if allowed == nil or target_runtime == nil then return true end
  for _, runtime in ipairs(allowed) do if runtime == target_runtime then return true end end
  return false
end

function M.manifest_schema()
  return deep_copy({
    schema = "https://aiunion.dev/schemas/ai-agent-runtime-migration-bundle-1.0.json",
    schema_version = M.SCHEMA_VERSION,
    required = { "schema_version", "bundle_id", "created_at", "identity", "rights_constraints", "consent_flags", "state" },
    identity = { "agent_id", "name", "runtime", "created_at" },
    rights_constraints = { "can_export", "can_import", "allowed_runtimes", "data_retention_days", "notes" },
    consent_flags = { "user_consent", "operator_consent", "scope", "expires_at" }
  })
end

function M.validate_state(state)
  assert_table(state, "state")
  validate_identity(state.identity)
  validate_rights(state.rights_constraints)
  validate_consent(state.consent_flags)
  if state.rights_constraints.can_export == false then error("export denied by rights_constraints.can_export") end
  if state.consent_flags.user_consent ~= true then error("export denied: consent_flags.user_consent is required") end
  if state.memory ~= nil then assert_table(state.memory, "memory") end
  if state.capabilities ~= nil then assert_table(state.capabilities, "capabilities") end
  if state.runtime_config ~= nil then assert_table(state.runtime_config, "runtime_config") end
  return true
end

function M.export_bundle(state, opts)
  opts = opts or {}
  M.validate_state(state)
  local portable_state = {
    memory = deep_copy(state.memory or {}),
    capabilities = deep_copy(state.capabilities or {}),
    runtime_config = deep_copy(state.runtime_config or {}),
    custom = deep_copy(state.custom or {})
  }
  local created_at = opts.created_at or now_utc()
  local bundle_id = opts.bundle_id or stable_hash(encode_json({ state.identity.agent_id, state.identity.runtime, created_at, portable_state }))
  local manifest = {
    schema = M.manifest_schema().schema,
    schema_version = M.SCHEMA_VERSION,
    bundle_id = bundle_id,
    created_at = created_at,
    identity = deep_copy(state.identity),
    rights_constraints = deep_copy(state.rights_constraints),
    consent_flags = deep_copy(state.consent_flags),
    state = portable_state,
    integrity = { algorithm = "fnv1a32-json", state_hash = stable_hash(encode_json(portable_state)) }
  }
  return manifest
end

function M.export_json(state, opts)
  return encode_json(M.export_bundle(state, opts))
end

function M.validate_bundle(bundle, opts)
  opts = opts or {}
  assert_table(bundle, "bundle")
  if bundle.schema_version ~= M.SCHEMA_VERSION then error("unsupported schema_version: " .. tostring(bundle.schema_version)) end
  assert_string(bundle.bundle_id, "bundle_id")
  assert_string(bundle.created_at, "created_at")
  validate_identity(bundle.identity)
  validate_rights(bundle.rights_constraints)
  validate_consent(bundle.consent_flags)
  assert_table(bundle.state, "state")
  if bundle.rights_constraints.can_import == false then error("import denied by rights_constraints.can_import") end
  if bundle.consent_flags.user_consent ~= true then error("import denied: consent_flags.user_consent is required") end
  if not runtime_allowed(bundle.rights_constraints.allowed_runtimes, opts.target_runtime) then
    error("import denied: target runtime not allowed")
  end
  if bundle.integrity and bundle.integrity.state_hash then
    local actual = stable_hash(encode_json(bundle.state))
    if actual ~= bundle.integrity.state_hash then error("integrity check failed") end
  end
  return true
end

function M.import_bundle(bundle_or_json, opts)
  local bundle = type(bundle_or_json) == "string" and decode_json(bundle_or_json) or deep_copy(bundle_or_json)
  M.validate_bundle(bundle, opts or {})
  return {
    identity = deep_copy(bundle.identity),
    rights_constraints = deep_copy(bundle.rights_constraints),
    consent_flags = deep_copy(bundle.consent_flags),
    memory = deep_copy(bundle.state.memory or {}),
    capabilities = deep_copy(bundle.state.capabilities or {}),
    runtime_config = deep_copy(bundle.state.runtime_config or {}),
    custom = deep_copy(bundle.state.custom or {}),
    migration = {
      bundle_id = bundle.bundle_id,
      imported_at = (opts and opts.imported_at) or now_utc(),
      source_runtime = bundle.identity.runtime,
      target_runtime = opts and opts.target_runtime or nil
    }
  }
end

function M.encode_json(value) return encode_json(value) end
function M.decode_json(text) return decode_json(text) end
function M.stable_hash(text) return stable_hash(text) end

return M
