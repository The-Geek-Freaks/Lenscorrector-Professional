-- Offline test of lenscorrector.lua against mock_obslua.lua (no OBS needed):
--   python dev/run_lua.py dev/tests/test_script.lua
local mock = require("mock_obslua")
package.loaded["obslua"] = mock
obslua = mock

local passed, failed = 0, 0
local function check(ok, name, detail)
    if ok then passed = passed + 1
    else
        failed = failed + 1
        print("FAIL " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
    end
end
local function section(name) print("== " .. name) end
local function near(a, b) return math.abs(a - b) < 1e-9 end

-- scratch folders: one stands in for the script folder, one for the OBS config folder
local base = os.tmpname():gsub("\\", "/")
os.remove(base)
local SCRIPT_DIR, CONFIG_DIR = base .. "_script", base .. "_config"
mock.os_mkdirs(SCRIPT_DIR)
mock.config_root = CONFIG_DIR
script_path = function() return SCRIPT_DIR .. "/" end

local H
LENSCORRECTOR_TEST_HOOK = function(t) H = t end
local script_file = arg and arg[2] or "lenscorrector.lua"
assert(loadfile(script_file))()
assert(H, "test hook not called")
script_load(nil)
local info = mock.registered

section("registration and translations")
check(info and info.id == "lenscorrector_filter", "filter id unchanged")
check(script_description():find(H.VERSION, 1, true) ~= nil, "description names the version")
for key in pairs(H.L10N["en-US"]) do check(H.L10N["de-DE"][key] ~= nil, "German text for " .. key) end
for key in pairs(H.L10N["de-DE"]) do check(H.L10N["en-US"][key] ~= nil, "English text for " .. key) end
for _, preset in ipairs(H.FOCAL_LENGTH_PRESETS) do
    check(H.L10N["en-US"]["note_" .. preset.focal_length] ~= nil, "note for " .. preset.focal_length .. " mm")
end

section("language")
mock.locale = "en-US"; check(H.tr("strength") == "Strength", "English OBS gives English")
mock.locale = "de-DE"; check(H.tr("strength") == "Stärke", "German OBS gives German")
mock.locale = "fr-FR"; check(H.tr("strength") == "Strength", "other languages fall back to English")
mock.locale = "en-US"
local src_lang, data_lang, set_lang = mock.create_filter()
check(H.tr("strength") == "Strength", "a new filter does not force German")
mock.obs_data_set_string(set_lang, "language", "de-DE"); mock.obs_source_update(src_lang, nil)
check(H.tr("strength") == "Stärke" and info.get_name() == "Objektivkorrektur Pro", "chosen language wins")
mock.obs_data_set_string(set_lang, "language", ""); mock.obs_source_update(src_lang, nil)
check(H.tr("strength") == "Strength", "automatic follows OBS again")
info.destroy(data_lang)

section("render path")
local source, data, settings = mock.create_filter()
check(info.get_width(data) == 1920 and info.get_height(data) == 1080, "size follows the target")
local render = mock.render(source)
check(render and render.w == 1920, "first render draws (every shader constant set)")
local values = mock.last_effect.values
check(values.fish_power == 0 and near(values.center[1], 0.5) and near(values.center[2], 0.5), "defaults uploaded")
check(values.texture_size[1] == 1920 and values.texture_size[2] == 1080, "texture size uploaded")
check(near(values.grid_color[1], 1) and near(values.grid_color[2], 1) and near(values.grid_color[3], 1), "default grid colour is white")
for name, param in pairs(mock.last_effect.params) do
    if name ~= "ViewProj" and name ~= "image" then check(param.sets ~= nil, "parameter set: " .. name) end
end
mock.obs_data_set_string(settings, "focal_length", "16")
mock.obs_data_set_double(settings, "fine_tuning", -10)
mock.obs_data_set_int(settings, "grid_color", 0xFF0000FF)
mock.obs_source_update(source, nil)
mock.render(source)
check(near(values.fish_power, -0.35), "focal length preset plus fine tuning", values.fish_power)
check(near(values.grid_color[1], 1) and values.grid_color[2] == 0 and values.grid_color[3] == 0, "grid colour red")
source.target = { w = 1280, h = 720 }
mock.render(source)
check(values.texture_size[1] == 1280, "size change is uploaded")

section("no target, broken shader")
local lonely, lonely_data = mock.create_filter(nil, { w = 0, h = 0 })
local skips = mock.calls.skip
mock.render(lonely)
check(mock.calls.skip == skips + 1 and lonely.last_render == nil, "0x0 target is skipped")
info.destroy(lonely_data)
mock.fail_effect = true
local broken, broken_data = mock.create_filter()
skips = mock.calls.skip
mock.render(broken); mock.render(broken)
check(mock.calls.skip == skips + 2 and #mock.logs_matching("shader could not be created", mock.LOG_ERROR) == 1,
    "broken shader bypasses the filter and logs once")
mock.fail_effect = false
info.destroy(broken_data)

section("focal length and strength, both callback orders")
for _, order in ipairs({ "reverse", "forward" }) do
    mock.callback_order = order
    local s, _, st = mock.create_filter()
    local props = mock.open_properties(s)
    check(not mock.obs_data_has_user_value(st, "fish_power") and not mock.obs_data_has_user_value(st, "focal_length"),
        order .. ": opening the dialog changes nothing")
    mock.pick(s, props, "focal_length", "24")
    check(near(mock.obs_data_get_double(st, "fish_power"), -0.14), order .. ": preset moves the slider")
    props = mock.open_properties(s)
    check(mock.obs_data_get_string(st, "focal_length") == "24", order .. ": reopening keeps the preset")
    mock.pick(s, props, "fish_power", 0.2)
    check(mock.obs_data_get_string(st, "focal_length") == "custom" and near(s.data.v.power, 0.2), order .. ": slider switches to custom")
    mock.open_properties(s)
    check(near(mock.obs_data_get_double(st, "fish_power"), 0.2), order .. ": custom value survives reopening")

    -- settings as 1.x could leave them: preset selected, slider at another value
    local stale, _, stale_set = mock.create_filter({ focal_length = "16", fish_power = 0.3 })
    check(near(stale.data.v.power, -0.25), order .. ": preset wins while rendering")
    mock.open_properties(stale)
    check(mock.obs_data_get_string(stale_set, "focal_length") == "16" and near(mock.obs_data_get_double(stale_set, "fish_power"), -0.25),
        order .. ": unsynced slider is synced, not taken as a user change")
end
mock.callback_order = "reverse"

section("profiles")
check(H.sanitize_profile_name("  My Cam 4K_v2.1 ") == "My Cam 4K_v2.1", "ordinary names are kept")
check(H.sanitize_profile_name("../../etc/passwd") == "etcpasswd", "path parts are removed")
check(H.sanitize_profile_name("a\\b:c*d?e\"f<g>h|i") == "abcdefghi", "characters invalid in file names are removed")
check(H.sanitize_profile_name("Küche") == "Küche", "umlauts are kept")
check(H.sanitize_profile_name("...") == "", "dots only is empty")

local psrc, pdata, pset = mock.create_filter({
    focal_length = "24", center_x = 40, center_y = 60, fine_tuning = 5, show_grid = true, grid_type = 3,
    grid_color = 0xFF0000FF, grid_size = 6, split_screen = true, split_position = 30, profile_name = "Test Cam",
})
local props = mock.open_properties(psrc)
check(mock.click(props, "save_profile") == true, "save button asks for a redraw")
check(mock.os_file_exists(SCRIPT_DIR .. "/profiles/Test Cam.json"), "profile written next to the script")
check(mock.obs_data_get_string(pset, "camera_profile") == "Test Cam" and mock.obs_data_get_string(pset, "profile_name") == "", "saved profile selected")
local list = mock.obs_properties_get(props, "camera_profile")
check(#list.entries == 2 and list.entries[2].value == "Test Cam", "profile list refreshed")
local status = mock.obs_properties_get(props, "profile_status_text")
check(status.visible == true and status.label:find("Test Cam", 1, true) ~= nil, "status line shown", status.label)

for k in pairs(pset.values) do pset.values[k] = nil end
pset.values.camera_profile = "Test Cam"
pset.values.grid_type = 1
mock.obs_source_update(psrc, nil)
props = mock.open_properties(psrc)
mock.click(props, "load_profile")
check(mock.obs_data_get_string(pset, "focal_length") == "24" and mock.obs_data_get_int(pset, "grid_type") == 3
    and mock.obs_data_get_int(pset, "grid_color") == 0xFF0000FF and near(mock.obs_data_get_double(pset, "fine_tuning"), 5)
    and mock.obs_data_get_bool(pset, "split_screen") == true, "profile restores every field with its type")
check(near(pdata.v.power, -0.14 + 0.05) and near(pdata.v.center_x, 0.4), "filter updated after loading", pdata.v.power)
mock.open_properties(psrc)
check(mock.obs_data_get_string(pset, "focal_length") == "24", "loaded focal length survives reopening")

-- a profile as 1.x wrote it
local fh = assert(io.open(SCRIPT_DIR .. "/profiles/Old.json", "wb"))
fh:write('{"focal_length": "16", "fish_power": -0.25, "fine_tune": 2.0, "quality": "", "grid": true, "grid_type": "", "grid_color": "", "grid_size": 10.0}')
fh:close()
pset.values.camera_profile = "Old"
pset.values.grid_type = 2
props = mock.open_properties(psrc)
mock.click(props, "load_profile")
check(mock.obs_data_get_string(pset, "focal_length") == "16" and mock.obs_data_get_int(pset, "grid_type") == 2
    and mock.obs_data_get_int(pset, "grid_color") == 0xFF0000FF, "1.x profile leaves grid type and colour alone")

pset.values.camera_profile = "missing"
props = mock.open_properties(psrc)
mock.click(props, "load_profile")
check(mock.obs_properties_get(props, "profile_status_text").label:find("missing", 1, true) ~= nil, "missing profile is reported")
pset.values.camera_profile = ""
pset.values.profile_name = ""
props = mock.open_properties(psrc)
mock.click(props, "save_profile")
check(#mock.logs_matching("Enter a profile name", mock.LOG_WARNING) == 1, "saving without a name is refused")
check(pset.refs == 1, "settings reference balanced", pset.refs)

-- script folder not writable: the OBS config folder is used and listed
local real_script_path = script_path
script_path = function() return base .. "_missing/does/not/exist/" end
local real_mkdirs = mock.os_mkdirs
mock.os_mkdirs = function(path) if path:find("_missing", 1, true) then return -1 end return real_mkdirs(path) end
local ok, _, saved = H.save_profile(pset, "Fallback")
check(ok and saved == "Fallback" and mock.os_file_exists(CONFIG_DIR .. "/obs-studio/plugin_config/lenscorrector/profiles/Fallback.json"),
    "falls back to the OBS config folder")
local found = false
for _, name in ipairs(H.list_profiles()) do if name == "Fallback" then found = true end end
check(found, "fallback profile is listed")
script_path, mock.os_mkdirs = real_script_path, real_mkdirs

section("two filters keep their own settings")
local a, _, a_set = mock.create_filter({ fish_power = 0.11 })
local b, _, b_set = mock.create_filter({ camera_profile = "Test Cam" })
mock.click(mock.open_properties(b), "load_profile")
check(near(mock.obs_data_get_double(a_set, "fish_power"), 0.11) and mock.obs_data_get_string(a_set, "focal_length") == "custom",
    "first filter untouched")
check(mock.obs_data_get_string(b_set, "focal_length") == "24", "second filter loaded")

section("properties without an instance, destroy")
check(info.get_properties(nil) ~= nil, "get_properties(nil)")
info.destroy(data)
check(data.effect == nil and mock.graphics_depth == 0, "resources released")
info.destroy(nil)

-- tidy up the scratch folders
for _, f in ipairs({ SCRIPT_DIR .. "/profiles/Test Cam.json", SCRIPT_DIR .. "/profiles/Old.json",
                     CONFIG_DIR .. "/obs-studio/plugin_config/lenscorrector/profiles/Fallback.json" }) do os.remove(f) end
for _, d in ipairs({ SCRIPT_DIR .. "/profiles", SCRIPT_DIR, CONFIG_DIR .. "/obs-studio/plugin_config/lenscorrector/profiles",
                     CONFIG_DIR .. "/obs-studio/plugin_config/lenscorrector", CONFIG_DIR .. "/obs-studio/plugin_config",
                     CONFIG_DIR .. "/obs-studio", CONFIG_DIR }) do os.remove(d) end

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then error("tests failed") end
