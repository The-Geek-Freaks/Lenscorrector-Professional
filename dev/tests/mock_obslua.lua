-- Minimal obslua mock: runs an OBS Lua filter script outside OBS (LuaJIT via lupa).
-- It covers the API surface the script uses, records calls for assertions and
-- mirrors two OBS rules that are easy to break:
--   * Direct3D 11 refuses to draw while a shader constant has never been set.
--   * Building properties fires every "modified" callback (see open_properties).
local M = {}

M.log = {}
M.locale = "en-US"
M.calls = { filter_end = 0, skip = 0 }
M.registered = nil
M.config_root = nil   -- set by the test to a temp directory

-- constants ---------------------------------------------------------------------
M.LOG_ERROR, M.LOG_WARNING, M.LOG_INFO, M.LOG_DEBUG = 100, 200, 300, 400
M.OBS_SOURCE_TYPE_FILTER = 1
M.OBS_SOURCE_VIDEO = 1
M.OBS_SOURCE_CUSTOM_DRAW = 8
M.GS_RGBA = 3
M.OBS_NO_DIRECT_RENDERING = 0
M.OBS_COMBO_TYPE_LIST = 1
M.OBS_COMBO_FORMAT_INT = 1
M.OBS_COMBO_FORMAT_STRING = 2
M.OBS_COMBO_FORMAT_FLOAT = 3
M.OBS_GROUP_NORMAL = 1
M.OBS_GROUP_CHECKABLE = 2
M.OBS_TEXT_DEFAULT = 0
M.OBS_TEXT_INFO = 3
M.OBS_TEXT_INFO_NORMAL = 0
M.OBS_TEXT_INFO_WARNING = 1

function M.blog(level, msg) table.insert(M.log, { level = level, msg = msg }) end
function M.script_log(level, msg) M.blog(level, msg) end
function M.obs_get_locale() return M.locale end

-- obs_data ------------------------------------------------------------------------
local function new_data(values)
    return { __obs_data = true, values = values or {}, defaults = {}, refs = 1 }
end
M.new_data = new_data
function M.obs_data_create() return new_data() end
function M.obs_data_addref(d) d.refs = d.refs + 1 end
function M.obs_data_release(d) d.refs = d.refs - 1; assert(d.refs >= 0, "obs_data over-released") end
local function setter(d, key, value) d.values[key] = value end
local function default_setter(d, key, value) d.defaults[key] = value end
local function getter(fallback, want)
    return function(d, key)
        local v = d.values[key]
        if v == nil then v = d.defaults[key] end
        -- like libobs: a value of another type reads as the type's zero value
        if v == nil or type(v) ~= want then return fallback end
        return v
    end
end
M.obs_data_set_double, M.obs_data_set_bool, M.obs_data_set_string, M.obs_data_set_int = setter, setter, setter, setter
M.obs_data_set_default_double, M.obs_data_set_default_bool = default_setter, default_setter
M.obs_data_set_default_string, M.obs_data_set_default_int = default_setter, default_setter
M.obs_data_get_double = getter(0.0, "number")
M.obs_data_get_int = function(d, key) return math.floor(M.obs_data_get_double(d, key)) end
M.obs_data_get_bool = getter(false, "boolean")
M.obs_data_get_string = getter("", "string")
function M.obs_data_has_user_value(d, key) return d.values[key] ~= nil end
function M.obs_data_erase(d, key) d.values[key] = nil end
function M.obs_data_apply(target, src) for k, v in pairs(src.values) do target.values[k] = v end end

-- very small JSON codec for flat objects
local function json_encode(values)
    local keys, parts = {}, {}
    for k in pairs(values) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v, enc = values[k], nil
        if type(v) == "number" then enc = string.format("%.17g", v)
        elseif type(v) == "boolean" then enc = tostring(v)
        else enc = '"' .. tostring(v):gsub('[\\"]', "\\%0") .. '"' end
        parts[#parts + 1] = '"' .. k .. '": ' .. enc
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end
local function json_decode(text)
    if type(text) ~= "string" or not text:match("^%s*{.*}%s*$") then return nil end
    local values = {}
    local pos = 1
    while true do
        local ks, ke, k = text:find('"([^"]+)"%s*:%s*', pos)
        if not ks then break end
        local rest = text:sub(ke + 1)
        if rest:sub(1, 1) == '"' then
            local s = rest:match('^"(.-[^\\])"') or (rest:sub(1, 2) == '""' and "")
            if s == nil then return nil end
            values[k] = s:gsub("\\(.)", "%1")
            pos = ke + #s + 3
        else
            local raw = rest:match("^[^,}]+")
            local trimmed = raw:gsub("%s+$", "")
            if trimmed == "true" then values[k] = true
            elseif trimmed == "false" then values[k] = false
            else values[k] = tonumber(trimmed) end
            pos = ke + #raw + 1
        end
    end
    return values
end
function M.obs_data_get_json(d) return json_encode(d.values) end
function M.obs_data_create_from_json(text)
    local values = json_decode(text)
    if not values then return nil end
    return new_data(values)
end
function M.obs_data_save_json(d, path)
    local fh = io.open(path, "wb")
    if not fh then return false end
    fh:write(json_encode(d.values))
    fh:close()
    return true
end
function M.obs_data_create_from_json_file(path)
    local fh = io.open(path, "rb")
    if not fh then return nil end
    local text = fh:read("*a")
    fh:close()
    return M.obs_data_create_from_json(text)
end

-- vectors -------------------------------------------------------------------------
function M.vec2() return { x = 0, y = 0 } end
function M.vec4() return { x = 0, y = 0, z = 0, w = 0 } end

-- graphics ------------------------------------------------------------------------
M.graphics_depth = 0
function M.obs_enter_graphics() M.graphics_depth = M.graphics_depth + 1 end
function M.obs_leave_graphics() M.graphics_depth = M.graphics_depth - 1; assert(M.graphics_depth >= 0) end

M.fail_effect = false   -- set to true to simulate a shader that does not compile
function M.gs_effect_create(code, name)
    if M.fail_effect then return nil end
    local effect = { code = code, name = name, params = {}, values = {} }
    for typ, uname in code:gmatch("uniform%s+([%w_]+)%s+([%w_]+)%s*;") do
        effect.params[uname] = { name = uname, type = typ, effect = effect }
    end
    M.last_effect = effect
    return effect
end
function M.gs_effect_destroy(effect) effect.destroyed = true end
function M.gs_effect_get_param_by_name(effect, name) return effect.params[name] end
local function store(param, value, typ)
    assert(param.type == typ, param.name .. " is " .. param.type .. ", set as " .. typ)
    param.effect.values[param.name] = value
    param.sets = (param.sets or 0) + 1
end
function M.gs_effect_set_float(param, v)
    assert(type(v) == "number" and v == v, "number expected for " .. param.name)
    store(param, v, "float")
end
function M.gs_effect_set_vec2(param, v) store(param, { v.x, v.y }, "float2") end
function M.gs_effect_set_vec4(param, v) store(param, { v.x, v.y, v.z, v.w }, "float4") end

-- sources / filters -----------------------------------------------------------------
function M.obs_register_source(info) M.registered = info end
function M.obs_filter_get_target(source) return source.target end
function M.obs_source_get_base_width(t) return t.w end
function M.obs_source_get_base_height(t) return t.h end
function M.obs_source_process_filter_begin(source) source.in_pass = true; return true end
function M.obs_source_process_filter_end(source, effect, w, h)
    assert(source.in_pass, "filter_end without begin")
    source.in_pass = false
    for name, param in pairs(effect.params) do
        if name ~= "ViewProj" and not param.type:find("^texture") and effect.values[name] == nil then
            error("device_draw (D3D11): Not all shader parameters were set (" .. name .. ")")
        end
    end
    M.calls.filter_end = M.calls.filter_end + 1
    source.last_render = { effect = effect, w = w, h = h }
end
function M.obs_source_skip_video_filter(source) assert(source, "skip with nil source"); M.calls.skip = M.calls.skip + 1 end
function M.obs_source_get_settings(source) source.settings.refs = source.settings.refs + 1; return source.settings end
function M.obs_source_update(source, settings)
    if settings and settings ~= source.settings then M.obs_data_apply(source.settings, settings) end
    M.registered.update(source.data, source.settings)
end

-- properties ------------------------------------------------------------------------
local function new_props() return { __props = true, items = {} } end
local function add_item(props, item)
    for _, existing in ipairs(props.items) do
        assert(existing.key ~= item.key, "duplicate property: " .. tostring(item.key))
    end
    table.insert(props.items, item)
    return item
end
function M.obs_properties_create() return new_props() end
function M.obs_properties_destroy(props) props.destroyed = true end
function M.obs_properties_add_float_slider(props, key, label, min, max, step)
    return add_item(props, { kind = "float_slider", key = key, label = label, min = min, max = max, step = step })
end
function M.obs_properties_add_bool(props, key, label) return add_item(props, { kind = "bool", key = key, label = label }) end
function M.obs_properties_add_color(props, key, label) return add_item(props, { kind = "color", key = key, label = label }) end
function M.obs_properties_add_list(props, key, label, ctype, cformat)
    return add_item(props, { kind = "list", key = key, label = label, ctype = ctype, cformat = cformat, entries = {} })
end
local function list_add(prop, label, value) table.insert(prop.entries, { label = label, value = value }); return #prop.entries - 1 end
M.obs_property_list_add_string, M.obs_property_list_add_int, M.obs_property_list_add_float = list_add, list_add, list_add
function M.obs_property_list_clear(prop) prop.entries = {} end
function M.obs_property_set_modified_callback(prop, cb) prop.modified = cb end
function M.obs_property_set_long_description(prop, text) prop.tooltip = text end
function M.obs_property_set_description(prop, text) prop.label = text end
function M.obs_property_set_visible(prop, vis) prop.visible = vis end
function M.obs_properties_add_group(props, key, label, gtype, group)
    assert(not group.owned, "properties object added as a group twice")
    group.owned = true
    return add_item(props, { kind = "group", key = key, label = label, gtype = gtype, group = group })
end
function M.obs_properties_add_button(props, key, label, cb)
    return add_item(props, { kind = "button", key = key, label = label, callback = cb })
end
function M.obs_properties_add_text(props, key, text, ttype)
    return add_item(props, { kind = "text", key = key, label = text, ttype = ttype })
end
function M.obs_property_text_set_info_type(prop, t) prop.info_type = t end
function M.obs_properties_get(props, key)
    for _, item in ipairs(props.items) do
        if item.key == key then return item, props end
        if item.kind == "group" then
            local found, parent = M.obs_properties_get(item.group, key)
            if found then return found, parent end
        end
    end
    return nil
end

-- platform ----------------------------------------------------------------------------
local WINDOWS = package.config:sub(1, 1) == "\\"
function M.os_get_config_path_ptr(name)
    assert(M.config_root, "test must set mock.config_root")
    return M.config_root .. "/" .. name
end
function M.os_mkdirs(path)
    if WINDOWS then os.execute('mkdir "' .. path:gsub("/", "\\") .. '" >nul 2>&1')
    else os.execute('mkdir -p "' .. path .. '" 2>/dev/null') end
    return 0
end
function M.os_file_exists(path)
    local fh = io.open(path, "rb")
    if fh then fh:close() return true end
    return false
end
function M.os_opendir(path)
    local cmd = WINDOWS and ('dir /b "' .. path:gsub("/", "\\") .. '" 2>nul') or ('ls -1 "' .. path .. '" 2>/dev/null')
    local pipe = io.popen(cmd)
    if not pipe then return nil end
    local names = {}
    for line in pipe:lines() do names[#names + 1] = line:gsub("\r$", "") end
    pipe:close()
    return { names = names, index = 0 }
end
function M.os_readdir(dir)
    dir.index = dir.index + 1
    local name = dir.names[dir.index]
    if not name then return nil end
    return { d_name = name, directory = false }
end
function M.os_closedir(dir) dir.closed = true end

-- test helpers --------------------------------------------------------------------------
-- Create a filter instance the way OBS does: apply defaults, call create.
function M.create_filter(user_values, target)
    local info = assert(M.registered, "script_load() not called")
    local settings = new_data()
    info.get_defaults(settings)
    for k, v in pairs(user_values or {}) do settings.values[k] = v end
    local source = { settings = settings, target = target or { w = 1920, h = 1080 } }
    source.data = info.create(settings, source)
    return source, source.data, settings
end

local function collect_modified(props, out)
    for _, item in ipairs(props.items) do
        if item.kind == "group" then collect_modified(item.group, out) end
        if item.modified then out[#out + 1] = item end
    end
end

-- OBS 30 and later call the callbacks last to first, older versions first to
-- last. Scripts must not rely on either; tests run with both.
M.callback_order = "reverse"

-- What obs_source_properties() does when the Filters dialog opens: build the
-- properties, then call every modified callback with the current settings.
-- Callbacks always get the top-level properties.
function M.open_properties(source)
    local props = M.registered.get_properties(source.data)
    local list = {}
    collect_modified(props, list)
    local first, last, step = 1, #list, 1
    if M.callback_order == "reverse" then first, last, step = #list, 1, -1 end
    for i = first, last, step do list[i].modified(props, list[i], source.settings) end
    return props
end

-- What the dialog does when the user changes a control.
function M.pick(source, props, key, value)
    local prop = M.obs_properties_get(props, key)
    assert(prop, "no such property: " .. key)
    source.settings.values[key] = value
    if prop.modified then prop.modified(props, prop, source.settings) end
    M.obs_source_update(source, nil)
end

function M.click(props, key)
    local prop = M.obs_properties_get(props, key)
    assert(prop and prop.kind == "button", "no such button: " .. key)
    return prop.callback(props, prop)
end

function M.render(source)
    M.registered.video_render(source.data)
    return source.last_render
end

function M.logs_matching(pattern, level)
    local out = {}
    for _, e in ipairs(M.log) do
        if (not level or e.level == level) and e.msg:find(pattern) then out[#out + 1] = e.msg end
    end
    return out
end

function M.reset_log() M.log = {} end

return M
