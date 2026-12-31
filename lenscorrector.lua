--[[
  Lenscorrector Professional for OBS Studio
  Lens distortion correction filter with focal length presets, alignment grids,
  split-screen comparison and camera profiles.

  Author:  TheGeekFreaks
  Version: 2.0.0
  Source:  https://github.com/The-Geek-Freaks/Lenscorrector-Professional
]]

local obs = obslua
local bit = require("bit")

local VERSION = "2.0.0"

local function log_info(msg)  obs.blog(obs.LOG_INFO,    "[Lenscorrector] " .. tostring(msg)) end
local function log_warn(msg)  obs.blog(obs.LOG_WARNING, "[Lenscorrector] " .. tostring(msg)) end
local function log_error(msg) obs.blog(obs.LOG_ERROR,   "[Lenscorrector] " .. tostring(msg)) end

-- ---------------------------------------------------------------------------
-- Translations
-- ---------------------------------------------------------------------------
local L10N = {
    ["en-US"] = {
        filter_name = "Lens Correction Pro",
        main_settings = "Lens Correction",
        focal_length = "Focal Length",
        focal_length_desc = "Picks a typical correction strength for this focal length. Moving the strength slider switches back to Custom.",
        focal_length_custom = "Custom",
        strength = "Strength",
        strength_desc = "Negative values correct barrel distortion (fisheye, wide angle), positive values correct pincushion distortion.",
        center_x = "Center X",
        center_y = "Center Y",
        center_desc = "Optical centre of the lens in percent of the image.",
        advanced_settings = "Advanced Settings",
        fine_tune = "Fine Tuning",
        fine_tune_desc = "Added to the strength in hundredths, for small corrections on top of a focal length preset.",
        performance_mode = "Performance Mode",
        performance_mode_desc = "Uses the simpler of the two formulas. The result differs slightly for negative strength.",
        visual_aids = "Visual Aids",
        show_grid = "Show Grid",
        grid_type = "Grid Type",
        grid_standard = "Standard",
        grid_perspective = "Perspective",
        grid_diagonal = "Diagonal",
        grid_golden = "Golden Ratio",
        grid_opacity = "Grid Opacity",
        grid_color = "Grid Color",
        grid_size = "Grid Size",
        grid_size_desc = "Number of grid cells across the width of the image.",
        split_screen = "Split Screen",
        split_screen_desc = "Shows the uncorrected image left of the line and the corrected image right of it.",
        split_position = "Split Position",
        camera_profile = "Camera Profile",
        profile_name = "Profile Name",
        profile_name_desc = "Name for saving. Leave empty to overwrite the profile selected above.",
        save_profile = "Save Profile",
        load_profile = "Load Profile",
        profile_saved = "Profile saved: %s",
        profile_loaded = "Profile loaded: %s",
        profile_save_failed = "Could not save the profile: %s",
        profile_load_failed = "Could not load the profile: %s",
        profile_no_name = "Enter a profile name first.",
        profile_none_selected = "Select a profile first.",
        language = "Language",
        language_auto = "Automatic (OBS language)",
        language_desc = "Applies to all Lenscorrector filters. The new language shows the next time this dialog is opened.",
        info = "Lenscorrector Professional %s",
        description = "Lens distortion correction with focal length presets, alignment grids, split-screen comparison and camera profiles.",
        how_to = "Add it via <i>Filters &rarr; + &rarr; %s</i>, pick the focal length of your lens and fine-tune the strength with the grid switched on.",
        note_8 = "extreme fisheye (circular)", note_10 = "very strong distortion", note_12 = "strong fisheye",
        note_14 = "noticeable fisheye", note_16 = "typical diagonal fisheye", note_18 = "wide angle with fisheye",
        note_20 = "wide angle", note_24 = "strong wide angle", note_28 = "moderate wide angle",
        note_35 = "classic reportage wide angle", note_40 = "slight wide angle", note_50 = "normal lens",
        note_70 = "short telephoto", note_100 = "telephoto",
    },
    ["de-DE"] = {
        filter_name = "Objektivkorrektur Pro",
        main_settings = "Objektivkorrektur",
        focal_length = "Brennweite",
        focal_length_desc = "Wählt eine typische Korrekturstärke für diese Brennweite. Wer den Stärke-Regler bewegt, wechselt zurück auf Benutzerdefiniert.",
        focal_length_custom = "Benutzerdefiniert",
        strength = "Stärke",
        strength_desc = "Negative Werte korrigieren tonnenförmige Verzeichnung (Fisheye, Weitwinkel), positive Werte kissenförmige.",
        center_x = "Zentrum X",
        center_y = "Zentrum Y",
        center_desc = "Optische Mitte des Objektivs in Prozent des Bildes.",
        advanced_settings = "Erweiterte Einstellungen",
        fine_tune = "Feinabstimmung",
        fine_tune_desc = "Wird in Hundertsteln zur Stärke addiert, für kleine Korrekturen zusätzlich zu einer Brennweite.",
        performance_mode = "Performance-Modus",
        performance_mode_desc = "Nutzt die einfachere der beiden Formeln. Bei negativer Stärke weicht das Ergebnis leicht ab.",
        visual_aids = "Visuelle Hilfen",
        show_grid = "Gitter anzeigen",
        grid_type = "Gittertyp",
        grid_standard = "Standard",
        grid_perspective = "Perspektive",
        grid_diagonal = "Diagonal",
        grid_golden = "Goldener Schnitt",
        grid_opacity = "Gitter-Deckkraft",
        grid_color = "Gitterfarbe",
        grid_size = "Gittergröße",
        grid_size_desc = "Anzahl der Gitterzellen über die Bildbreite.",
        split_screen = "Geteilter Bildschirm",
        split_screen_desc = "Zeigt links der Linie das unkorrigierte und rechts das korrigierte Bild.",
        split_position = "Teilungsposition",
        camera_profile = "Kameraprofil",
        profile_name = "Profilname",
        profile_name_desc = "Name zum Speichern. Leer lassen, um das oben gewählte Profil zu überschreiben.",
        save_profile = "Profil speichern",
        load_profile = "Profil laden",
        profile_saved = "Profil gespeichert: %s",
        profile_loaded = "Profil geladen: %s",
        profile_save_failed = "Profil konnte nicht gespeichert werden: %s",
        profile_load_failed = "Profil konnte nicht geladen werden: %s",
        profile_no_name = "Bitte zuerst einen Profilnamen eingeben.",
        profile_none_selected = "Bitte zuerst ein Profil auswählen.",
        language = "Sprache",
        language_auto = "Automatisch (OBS-Sprache)",
        language_desc = "Gilt für alle Lenscorrector-Filter. Die neue Sprache erscheint beim nächsten Öffnen dieses Dialogs.",
        info = "Lenscorrector Professional %s",
        description = "Objektivkorrektur mit Brennweiten-Voreinstellungen, Hilfsgittern, Vorher-nachher-Teilung und Kameraprofilen.",
        how_to = "Hinzufügen über <i>Filter &rarr; + &rarr; %s</i>, Brennweite des Objektivs wählen und die Stärke bei eingeschaltetem Gitter feinjustieren.",
        note_8 = "extremes Fisheye (zirkular)", note_10 = "sehr starke Verzeichnung", note_12 = "starkes Fisheye",
        note_14 = "deutliches Fisheye", note_16 = "typisches diagonales Fisheye", note_18 = "Weitwinkel mit Fisheye",
        note_20 = "Weitwinkel", note_24 = "starker Weitwinkel", note_28 = "moderater Weitwinkel",
        note_35 = "klassisches Reportage-Weitwinkel", note_40 = "leichter Weitwinkel", note_50 = "Normalobjektiv",
        note_70 = "leichtes Tele", note_100 = "Tele",
    },
}

-- "" follows the OBS language; set by the Language list of any filter instance.
local lang_override = ""

local function current_lang()
    if L10N[lang_override] then return lang_override end
    local locale = obs.obs_get_locale and obs.obs_get_locale() or "en-US"
    if type(locale) == "string" and locale:sub(1, 2):lower() == "de" then
        return "de-DE"
    end
    return "en-US"
end

local function tr(key)
    return L10N[current_lang()][key] or L10N["en-US"][key] or key
end

-- ---------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------
local FOCAL_LENGTH_PRESETS = {
    { focal_length = 8,   power = -0.45 }, { focal_length = 10,  power = -0.40 },
    { focal_length = 12,  power = -0.35 }, { focal_length = 14,  power = -0.30 },
    { focal_length = 16,  power = -0.25 }, { focal_length = 18,  power = -0.20 },
    { focal_length = 20,  power = -0.17 }, { focal_length = 24,  power = -0.14 },
    { focal_length = 28,  power = -0.11 }, { focal_length = 35,  power = -0.08 },
    { focal_length = 40,  power = -0.06 }, { focal_length = 50,  power = -0.03 },
    { focal_length = 70,  power = -0.01 }, { focal_length = 100, power = 0.00 },
}
local PRESET_BY_FOCAL = {}
for _, preset in ipairs(FOCAL_LENGTH_PRESETS) do PRESET_BY_FOCAL[tostring(preset.focal_length)] = preset end

local GRID_STANDARD, GRID_PERSPECTIVE, GRID_DIAGONAL, GRID_GOLDEN = 1, 2, 3, 4
local DEFAULT_GRID_COLOR = 0xFFFFFFFF   -- 0xAABBGGRR, white

local function int_to_rgb(value)
    return bit.band(value, 0xFF) / 255, bit.band(bit.rshift(value, 8), 0xFF) / 255, bit.band(bit.rshift(value, 16), 0xFF) / 255
end

-- Strength that is rendered: a focal length preset wins over the slider.
local function effective_power(settings)
    local preset = PRESET_BY_FOCAL[obs.obs_data_get_string(settings, "focal_length")]
    local power = preset and preset.power or obs.obs_data_get_double(settings, "fish_power")
    return power + obs.obs_data_get_double(settings, "fine_tuning") * 0.01
end

-- ---------------------------------------------------------------------------
-- Camera profiles (JSON files, same keys as 1.x)
-- ---------------------------------------------------------------------------
local PROFILE_FIELDS = {
    { file = "focal_length",     key = "focal_length",     kind = "string" },
    { file = "fish_power",       key = "fish_power",       kind = "double" },
    { file = "center_x",         key = "center_x",         kind = "double" },
    { file = "center_y",         key = "center_y",         kind = "double" },
    { file = "fine_tune",        key = "fine_tuning",      kind = "double" },
    { file = "performance_mode", key = "performance_mode", kind = "bool" },
    { file = "grid",             key = "show_grid",        kind = "bool" },
    -- 1.x wrote the next two as empty strings; those read as 0 and are skipped.
    { file = "grid_type",        key = "grid_type",        kind = "int", valid = function(v) return v >= 1 and v <= 4 end },
    { file = "grid_color",       key = "grid_color",       kind = "int", valid = function(v) return v ~= 0 end },
    { file = "grid_opacity",     key = "grid_opacity",     kind = "double" },
    { file = "grid_size",        key = "grid_size",        kind = "double", valid = function(v) return v >= 1 end },
    { file = "split_screen",     key = "split_screen",     kind = "bool" },
    { file = "split_position",   key = "split_position",   kind = "double" },
}
local DATA_GET = {
    string = obs.obs_data_get_string, double = obs.obs_data_get_double,
    bool = obs.obs_data_get_bool, int = obs.obs_data_get_int,
}
local DATA_SET = {
    string = obs.obs_data_set_string, double = obs.obs_data_set_double,
    bool = obs.obs_data_set_bool, int = obs.obs_data_set_int,
}

-- Profiles live next to the script (as in 1.x). If that folder cannot be
-- written (for example under Program Files), the OBS config folder is used.
local function profile_dirs()
    local dirs = {}
    local ok, base = pcall(script_path)
    if ok and type(base) == "string" and base ~= "" then
        dirs[#dirs + 1] = base:gsub("[/\\]+$", "") .. "/profiles"
    end
    if obs.os_get_config_path_ptr then
        local ok2, config = pcall(obs.os_get_config_path_ptr, "obs-studio/plugin_config/lenscorrector/profiles")
        if ok2 and type(config) == "string" and config ~= "" then dirs[#dirs + 1] = config end
    end
    return dirs
end

-- Keeps letters, digits, space, dot, dash, underscore and UTF-8 bytes; a profile
-- name can therefore never leave the profiles folder.
local function sanitize_profile_name(name)
    name = tostring(name or ""):gsub("[^%w%s%._%-\128-\255]", ""):gsub("^[%s%.]+", ""):gsub("%s+$", "")
    return name:sub(1, 80)
end

local function list_profiles()
    local seen, names = {}, {}
    for _, dir_path in ipairs(profile_dirs()) do
        local dir = obs.os_opendir(dir_path)
        if dir then
            while true do
                local entry = obs.os_readdir(dir)
                if not entry then break end
                local name = (not entry.directory) and entry.d_name:match("^(.+)%.json$")
                if name and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
            obs.os_closedir(dir)
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function find_profile(name)
    for _, dir_path in ipairs(profile_dirs()) do
        local path = dir_path .. "/" .. name .. ".json"
        if obs.os_file_exists(path) then return path end
    end
    return nil
end

local function save_profile(settings, name)
    name = sanitize_profile_name(name)
    if name == "" then return false, tr("profile_no_name") end
    local profile = obs.obs_data_create()
    for _, field in ipairs(PROFILE_FIELDS) do
        DATA_SET[field.kind](profile, field.file, DATA_GET[field.kind](settings, field.key))
    end
    local saved_to = nil
    for _, dir_path in ipairs(profile_dirs()) do
        obs.os_mkdirs(dir_path)
        local path = dir_path .. "/" .. name .. ".json"
        if obs.obs_data_save_json(profile, path) then
            saved_to = path
            break
        end
    end
    obs.obs_data_release(profile)
    if not saved_to then return false, string.format(tr("profile_save_failed"), name) end
    return true, string.format(tr("profile_saved"), name), name
end

local function load_profile(settings, name)
    name = sanitize_profile_name(name)
    if name == "" then return false, tr("profile_none_selected") end
    local path = find_profile(name)
    local profile = path and obs.obs_data_create_from_json_file(path)
    if not profile then return false, string.format(tr("profile_load_failed"), name) end
    for _, field in ipairs(PROFILE_FIELDS) do
        if obs.obs_data_has_user_value(profile, field.file) then
            local value = DATA_GET[field.kind](profile, field.file)
            if not field.valid or field.valid(value) then
                DATA_SET[field.kind](settings, field.key, value)
            end
        end
    end
    obs.obs_data_release(profile)
    -- the slider is synced to the loaded focal length the next time the dialog opens
    obs.obs_data_set_string(settings, "focal_synced", "")
    return true, string.format(tr("profile_loaded"), name)
end

-- ---------------------------------------------------------------------------
-- Shader (HLSL dialect; libobs translates it for OpenGL and Metal).
-- Kept to what all three back ends accept: float uniforms only, float literals
-- everywhere, no integer or bit operations.
-- ---------------------------------------------------------------------------
local shader_code = [[
uniform float4x4 ViewProj;
uniform texture2d image;

uniform float fish_power;
uniform float2 center;
uniform float2 texture_size;     // width, height in pixels
uniform float performance_mode;
uniform float split_screen;
uniform float split_position;

uniform float show_grid;
uniform float grid_type;         // 1 standard, 2 perspective, 3 diagonal, 4 golden ratio
uniform float grid_opacity;
uniform float4 grid_color;       // rgb, w unused
uniform float grid_size;         // cells across the width

sampler_state imageSampler {
    Filter   = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VertData {
    float4 pos : POSITION;
    float2 uv  : TEXCOORD0;
};

VertData VSDefault(VertData v_in)
{
    VertData vert_out;
    vert_out.pos = mul(float4(v_in.pos.xyz, 1.0), ViewProj);
    vert_out.uv  = v_in.uv;
    return vert_out;
}

// Where to read the source for an output pixel.
float2 corrected_uv(float2 uv)
{
    float2 dir = uv - center;
    float amount = fish_power * length(dir) * 2.0;
    float scale = 1.0 + amount;
    if (performance_mode < 0.5 && fish_power < 0.0) {
        scale = 1.0 / (1.0 - amount);
    }
    return center + dir * scale;
}

// Distance to the nearest line of a grid with the given spacing.
float line_distance(float value, float spacing)
{
    float m = fmod(abs(value), spacing);
    return min(m, spacing - m);
}

// 1.0 on a grid line, 0.0 elsewhere. Everything is measured in pixels from the
// middle of the image, so cells are square and lines equally thick.
float grid_mask(float2 uv)
{
    float2 p = (uv - float2(0.5, 0.5)) * texture_size;
    float cell = texture_size.x / max(grid_size, 1.0);
    float half_width = max(1.0, texture_size.x / 1280.0);
    float dist = half_width + 1.0;

    if (grid_type > 3.5) {
        float2 g = abs(abs(uv - float2(0.5, 0.5)) - float2(0.118, 0.118)) * texture_size;
        dist = min(g.x, g.y) / 1.5;
    } else if (grid_type > 2.5) {
        dist = min(line_distance(p.x + p.y, cell), line_distance(p.x - p.y, cell)) / 1.41421356;
    } else if (grid_type > 1.5) {
        float radius = length(p);
        float sector = 3.14159265 / 8.0;
        float angle = abs(atan2(p.y, p.x + 0.000001));
        float ray = radius * sin(line_distance(angle, sector));
        dist = min(ray, line_distance(radius, cell));
    } else {
        dist = min(line_distance(p.x, cell), line_distance(p.y, cell));
    }
    return 1.0 - step(half_width, dist);
}

float4 PSLens(VertData v_in) : TARGET
{
    float2 uv = v_in.uv;
    if (split_screen < 0.5 || uv.x > split_position) {
        uv = corrected_uv(uv);
    }
    uv = clamp(uv, float2(0.001, 0.001), float2(0.999, 0.999));
    float4 color = image.Sample(imageSampler, uv);

    if (show_grid > 0.5) {
        float line_alpha = grid_mask(v_in.uv) * grid_opacity;
        color = lerp(color, float4(grid_color.rgb, 1.0), line_alpha);
    }
    if (split_screen > 0.5 && abs(v_in.uv.x - split_position) < 0.002) {
        color = float4(1.0, 1.0, 1.0, 1.0);
    }
    return color;
}

technique Draw
{
    pass
    {
        vertex_shader = VSDefault(v_in);
        pixel_shader  = PSLens(v_in);
    }
}
]]

local FLOAT_PARAMS = {
    "fish_power", "performance_mode", "split_screen", "split_position",
    "show_grid", "grid_type", "grid_opacity", "grid_size",
}
local VEC2_PARAMS = { "center", "texture_size" }
local VEC4_PARAMS = { "grid_color" }

-- ---------------------------------------------------------------------------
-- Filter
-- ---------------------------------------------------------------------------
local source_info = {}
source_info.id = "lenscorrector_filter"
source_info.type = obs.OBS_SOURCE_TYPE_FILTER
source_info.output_flags = bit.bor(obs.OBS_SOURCE_VIDEO, obs.OBS_SOURCE_CUSTOM_DRAW)

source_info.get_name = function()
    return tr("filter_name")
end

source_info.get_defaults = function(settings)
    obs.obs_data_set_default_string(settings, "focal_length", "custom")
    obs.obs_data_set_default_double(settings, "fish_power", 0.0)
    obs.obs_data_set_default_double(settings, "fine_tuning", 0.0)
    obs.obs_data_set_default_double(settings, "center_x", 50.0)
    obs.obs_data_set_default_double(settings, "center_y", 50.0)
    obs.obs_data_set_default_bool(settings, "performance_mode", false)
    obs.obs_data_set_default_bool(settings, "show_grid", false)
    obs.obs_data_set_default_int(settings, "grid_type", GRID_STANDARD)
    obs.obs_data_set_default_double(settings, "grid_opacity", 0.7)
    obs.obs_data_set_default_int(settings, "grid_color", DEFAULT_GRID_COLOR)
    obs.obs_data_set_default_double(settings, "grid_size", 10.0)
    obs.obs_data_set_default_bool(settings, "split_screen", false)
    obs.obs_data_set_default_double(settings, "split_position", 50.0)
    obs.obs_data_set_default_string(settings, "language", "")
    obs.obs_data_set_default_string(settings, "focal_synced", "")
    obs.obs_data_set_default_string(settings, "camera_profile", "")
    obs.obs_data_set_default_string(settings, "profile_name", "")
end

source_info.update = function(data, settings)
    if not data then return end
    local v = data.v
    v.power = effective_power(settings)
    v.center_x = obs.obs_data_get_double(settings, "center_x") / 100.0
    v.center_y = obs.obs_data_get_double(settings, "center_y") / 100.0
    v.performance_mode = obs.obs_data_get_bool(settings, "performance_mode")
    v.split_screen = obs.obs_data_get_bool(settings, "split_screen")
    v.split_position = obs.obs_data_get_double(settings, "split_position") / 100.0
    v.show_grid = obs.obs_data_get_bool(settings, "show_grid")
    v.grid_type = obs.obs_data_get_int(settings, "grid_type")
    v.grid_opacity = obs.obs_data_get_double(settings, "grid_opacity")
    v.grid_size = obs.obs_data_get_double(settings, "grid_size")
    v.grid_r, v.grid_g, v.grid_b = int_to_rgb(obs.obs_data_get_int(settings, "grid_color"))
    -- only a language that was chosen on purpose overrides the OBS language
    if obs.obs_data_has_user_value(settings, "language") then
        lang_override = obs.obs_data_get_string(settings, "language")
    end
    data.dirty = true
end

source_info.create = function(settings, source)
    local data = {
        source = source,
        v = {},
        params = {},
        dirty = true,
        vec2 = obs.vec2(),
        vec4 = obs.vec4(),
    }
    -- The shader is built on first render: the graphics context is active there.
    source_info.update(data, settings)
    return data
end

source_info.destroy = function(data)
    if not data then return end
    if data.effect then
        obs.obs_enter_graphics()
        pcall(obs.gs_effect_destroy, data.effect)
        obs.obs_leave_graphics()
        data.effect = nil
    end
end

-- A Lua filter must report its size: obs-scripting always installs the size
-- callbacks, and without a Lua function they return 0. OBS asks a source for its
-- size through its first filter, so the source would become invisible.
local function target_size(data, getter)
    if not data or not data.source then return 0 end
    local target = obs.obs_filter_get_target(data.source)
    if target == nil then return 0 end
    return getter(target) or 0
end

source_info.get_width = function(data)
    return target_size(data, obs.obs_source_get_base_width)
end

source_info.get_height = function(data)
    return target_size(data, obs.obs_source_get_base_height)
end

local function ensure_effect(data)
    if data.effect or data.invalid then return end
    local ok, err = pcall(function()
        data.effect = obs.gs_effect_create(shader_code, "lenscorrector", nil)
        if not data.effect then error("gs_effect_create returned nil") end
        local zero2, zero4 = data.vec2, data.vec4
        zero2.x, zero2.y = 0, 0
        zero4.x, zero4.y, zero4.z, zero4.w = 0, 0, 0, 0
        -- Direct3D 11 drops every draw call as long as one constant of the shader
        -- has never been set, so each one gets a value right away.
        local function fetch(name, prime)
            local param = obs.gs_effect_get_param_by_name(data.effect, name)
            if not param then error("shader parameter missing: " .. name) end
            data.params[name] = param
            prime(param)
        end
        for _, name in ipairs(FLOAT_PARAMS) do fetch(name, function(p) obs.gs_effect_set_float(p, 0.0) end) end
        for _, name in ipairs(VEC2_PARAMS) do fetch(name, function(p) obs.gs_effect_set_vec2(p, zero2) end) end
        for _, name in ipairs(VEC4_PARAMS) do fetch(name, function(p) obs.gs_effect_set_vec4(p, zero4) end) end
        log_info("v" .. VERSION .. " shader ready")
    end)
    if not ok then
        if data.effect then pcall(obs.gs_effect_destroy, data.effect) end
        data.effect = nil
        data.invalid = true
        log_error("shader could not be created, the filter is bypassed: " .. tostring(err))
    end
    data.dirty = true
    data.uploaded_width = nil
end

local function upload_params(data, width, height)
    local params, v = data.params, data.v
    if data.uploaded_width ~= width or data.uploaded_height ~= height then
        local t2 = data.vec2
        t2.x, t2.y = width, height
        obs.gs_effect_set_vec2(params.texture_size, t2)
        data.uploaded_width, data.uploaded_height = width, height
    end
    if not data.dirty then return end
    obs.gs_effect_set_float(params.fish_power, v.power)
    obs.gs_effect_set_float(params.performance_mode, v.performance_mode and 1.0 or 0.0)
    obs.gs_effect_set_float(params.split_screen, v.split_screen and 1.0 or 0.0)
    obs.gs_effect_set_float(params.split_position, v.split_position)
    obs.gs_effect_set_float(params.show_grid, v.show_grid and 1.0 or 0.0)
    obs.gs_effect_set_float(params.grid_type, v.grid_type)
    obs.gs_effect_set_float(params.grid_opacity, v.grid_opacity)
    obs.gs_effect_set_float(params.grid_size, v.grid_size)

    local t2 = data.vec2
    t2.x, t2.y = v.center_x, v.center_y
    obs.gs_effect_set_vec2(params.center, t2)

    local t4 = data.vec4
    t4.x, t4.y, t4.z, t4.w = v.grid_r, v.grid_g, v.grid_b, 1.0
    obs.gs_effect_set_vec4(params.grid_color, t4)
    data.dirty = false
end

source_info.video_render = function(data)
    if not data or not data.source then return end
    ensure_effect(data)
    local target = obs.obs_filter_get_target(data.source)
    local width = target and obs.obs_source_get_base_width(target) or 0
    local height = target and obs.obs_source_get_base_height(target) or 0
    if data.invalid or not data.effect or width == 0 or height == 0 then
        obs.obs_source_skip_video_filter(data.source)
        return
    end

    -- OBS owns the draw pass between begin and end; a Lua error while setting
    -- the uniforms must not leave it open.
    local begun = false
    local ok, err = pcall(function()
        begun = obs.obs_source_process_filter_begin(data.source, obs.GS_RGBA, obs.OBS_NO_DIRECT_RENDERING)
        if not begun then return end
        upload_params(data, width, height)
        obs.obs_source_process_filter_end(data.source, data.effect, width, height)
        begun = false
    end)
    if begun then
        pcall(obs.obs_source_process_filter_end, data.source, data.effect, width, height)
    end
    if not ok then
        data.render_errors = (data.render_errors or 0) + 1
        if data.render_errors <= 3 then log_error("render error: " .. tostring(err)) end
    end
end

-- ---------------------------------------------------------------------------
-- Properties
-- ---------------------------------------------------------------------------
local function describe(prop, key)
    obs.obs_property_set_long_description(prop, tr(key))
    return prop
end

source_info.get_properties = function(data)
    local props = obs.obs_properties_create()

    -- Lens correction --------------------------------------------------------
    local main_group = obs.obs_properties_create()
    local focal_list = describe(obs.obs_properties_add_list(main_group, "focal_length", tr("focal_length"),
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING), "focal_length_desc")
    obs.obs_property_list_add_string(focal_list, tr("focal_length_custom"), "custom")
    for _, preset in ipairs(FOCAL_LENGTH_PRESETS) do
        local label = string.format("%d mm - %s", preset.focal_length, tr("note_" .. preset.focal_length))
        obs.obs_property_list_add_string(focal_list, label, tostring(preset.focal_length))
    end
    -- A focal length puts its strength on the slider; moving the slider afterwards
    -- switches to Custom. OBS also fires both callbacks whenever the properties
    -- are built, in an order that differs between OBS versions. "focal_synced"
    -- records for which focal length the slider was set, so a slider that merely
    -- has not been synced yet is not mistaken for one the user moved.
    local function sync_strength(settings, slider_moved)
        local focal = obs.obs_data_get_string(settings, "focal_length")
        local preset = PRESET_BY_FOCAL[focal]
        if not preset then
            if obs.obs_data_get_string(settings, "focal_synced") ~= "" then obs.obs_data_set_string(settings, "focal_synced", "") end
            return false
        end
        local in_sync = math.abs(obs.obs_data_get_double(settings, "fish_power") - preset.power) < 1e-6
        local was_synced = obs.obs_data_get_string(settings, "focal_synced") == focal
        if in_sync then
            if not was_synced then obs.obs_data_set_string(settings, "focal_synced", focal) end
            return false
        end
        if slider_moved and was_synced then
            obs.obs_data_set_string(settings, "focal_length", "custom")
            obs.obs_data_set_string(settings, "focal_synced", "")
        else
            obs.obs_data_set_double(settings, "fish_power", preset.power)
            obs.obs_data_set_string(settings, "focal_synced", focal)
        end
        return true
    end
    obs.obs_property_set_modified_callback(focal_list, function(_, _, settings)
        return sync_strength(settings, false)
    end)
    local strength = describe(obs.obs_properties_add_float_slider(main_group, "fish_power", tr("strength"), -0.5, 0.5, 0.01), "strength_desc")
    obs.obs_property_set_modified_callback(strength, function(_, _, settings)
        return sync_strength(settings, true)
    end)
    describe(obs.obs_properties_add_float_slider(main_group, "center_x", tr("center_x"), 0.0, 100.0, 0.01), "center_desc")
    describe(obs.obs_properties_add_float_slider(main_group, "center_y", tr("center_y"), 0.0, 100.0, 0.01), "center_desc")
    obs.obs_properties_add_group(props, "main_settings", tr("main_settings"), obs.OBS_GROUP_NORMAL, main_group)

    -- Advanced -----------------------------------------------------------------
    local advanced_group = obs.obs_properties_create()
    describe(obs.obs_properties_add_float_slider(advanced_group, "fine_tuning", tr("fine_tune"), -100.0, 100.0, 0.1), "fine_tune_desc")
    describe(obs.obs_properties_add_bool(advanced_group, "performance_mode", tr("performance_mode")), "performance_mode_desc")
    obs.obs_properties_add_group(props, "advanced_settings", tr("advanced_settings"), obs.OBS_GROUP_NORMAL, advanced_group)

    -- Visual aids ----------------------------------------------------------------
    local visual_group = obs.obs_properties_create()
    obs.obs_properties_add_bool(visual_group, "show_grid", tr("show_grid"))
    local grid_list = obs.obs_properties_add_list(visual_group, "grid_type", tr("grid_type"),
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_INT)
    obs.obs_property_list_add_int(grid_list, tr("grid_standard"), GRID_STANDARD)
    obs.obs_property_list_add_int(grid_list, tr("grid_perspective"), GRID_PERSPECTIVE)
    obs.obs_property_list_add_int(grid_list, tr("grid_diagonal"), GRID_DIAGONAL)
    obs.obs_property_list_add_int(grid_list, tr("grid_golden"), GRID_GOLDEN)
    obs.obs_properties_add_float_slider(visual_group, "grid_opacity", tr("grid_opacity"), 0.0, 1.0, 0.01)
    obs.obs_properties_add_color(visual_group, "grid_color", tr("grid_color"))
    describe(obs.obs_properties_add_float_slider(visual_group, "grid_size", tr("grid_size"), 1.0, 100.0, 1.0), "grid_size_desc")
    describe(obs.obs_properties_add_bool(visual_group, "split_screen", tr("split_screen")), "split_screen_desc")
    obs.obs_properties_add_float_slider(visual_group, "split_position", tr("split_position"), 0.0, 100.0, 0.1)
    obs.obs_properties_add_group(props, "visual_aids", tr("visual_aids"), obs.OBS_GROUP_NORMAL, visual_group)

    -- Camera profiles ---------------------------------------------------------------
    local profile_group = obs.obs_properties_create()
    local profile_list = obs.obs_properties_add_list(profile_group, "camera_profile", tr("camera_profile"),
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
    obs.obs_property_list_add_string(profile_list, "", "")
    for _, name in ipairs(list_profiles()) do
        obs.obs_property_list_add_string(profile_list, name, name)
    end
    describe(obs.obs_properties_add_text(profile_group, "profile_name", tr("profile_name"), obs.OBS_TEXT_DEFAULT), "profile_name_desc")

    -- Buttons work on the filter this dialog belongs to. They change the existing
    -- properties (profile list, status line) and return true, which makes OBS
    -- draw the dialog again.
    local function profile_action(group_props, action)
        if not data or not data.source then return false end
        local settings = obs.obs_source_get_settings(data.source)
        local ok, message = action(settings)
        obs.obs_data_release(settings)
        if ok then obs.obs_source_update(data.source, nil) else log_warn(message) end

        local list = obs.obs_properties_get(group_props, "camera_profile")
        if list then
            obs.obs_property_list_clear(list)
            obs.obs_property_list_add_string(list, "", "")
            for _, name in ipairs(list_profiles()) do
                obs.obs_property_list_add_string(list, name, name)
            end
        end
        local status = obs.obs_properties_get(group_props, "profile_status_text")
        if status then
            obs.obs_property_set_description(status, message)
            obs.obs_property_set_visible(status, true)
            if obs.obs_property_text_set_info_type then
                obs.obs_property_text_set_info_type(status, ok and obs.OBS_TEXT_INFO_NORMAL or obs.OBS_TEXT_INFO_WARNING)
            end
        end
        return true
    end
    obs.obs_properties_add_button(profile_group, "save_profile", tr("save_profile"), function(group_props)
        return profile_action(group_props, function(settings)
            local name = obs.obs_data_get_string(settings, "profile_name")
            if sanitize_profile_name(name) == "" then name = obs.obs_data_get_string(settings, "camera_profile") end
            local ok, message, saved_name = save_profile(settings, name)
            if ok then
                obs.obs_data_set_string(settings, "camera_profile", saved_name)
                obs.obs_data_set_string(settings, "profile_name", "")
            end
            return ok, message
        end)
    end)
    obs.obs_properties_add_button(profile_group, "load_profile", tr("load_profile"), function(group_props)
        return profile_action(group_props, function(settings)
            return load_profile(settings, obs.obs_data_get_string(settings, "camera_profile"))
        end)
    end)
    local status = obs.obs_properties_add_text(profile_group, "profile_status_text", " ", obs.OBS_TEXT_INFO)
    obs.obs_property_set_visible(status, false)
    obs.obs_properties_add_group(props, "profile_management", tr("camera_profile"), obs.OBS_GROUP_NORMAL, profile_group)

    -- Language -----------------------------------------------------------------------
    local language_list = obs.obs_properties_add_list(props, "language", tr("language"),
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
    obs.obs_property_list_add_string(language_list, tr("language_auto"), "")
    obs.obs_property_list_add_string(language_list, "Deutsch", "de-DE")
    obs.obs_property_list_add_string(language_list, "English", "en-US")
    -- Labels are fixed once the properties exist; a new language shows the next
    -- time the dialog is opened.
    obs.obs_property_set_long_description(language_list, tr("language_desc"))

    obs.obs_properties_add_text(props, "info", string.format(tr("info"), VERSION), obs.OBS_TEXT_INFO)
    return props
end

-- ---------------------------------------------------------------------------
-- Script entry points
-- ---------------------------------------------------------------------------
function script_description()
    return string.format(
        "<b>Lenscorrector Professional</b> v%s<br/>%s<br/><br/>%s<br/>" ..
        "<a href=\"https://github.com/The-Geek-Freaks/Lenscorrector-Professional\">GitHub</a> &middot; " ..
        "<a href=\"https://tgf.click/discord\">Discord</a>",
        VERSION, tr("description"), string.format(tr("how_to"), tr("filter_name")))
end

function script_load(settings)
    obs.obs_register_source(source_info)
    log_info("Lenscorrector Professional v" .. VERSION .. " registered")
end

-- Test hook: only active when the test environment sets this global before loading.
if rawget(_G, "LENSCORRECTOR_TEST_HOOK") then
    LENSCORRECTOR_TEST_HOOK({
        VERSION = VERSION, L10N = L10N, FOCAL_LENGTH_PRESETS = FOCAL_LENGTH_PRESETS, PROFILE_FIELDS = PROFILE_FIELDS,
        shader_code = shader_code, source_info = source_info, tr = tr, effective_power = effective_power,
        save_profile = save_profile, load_profile = load_profile, list_profiles = list_profiles,
        sanitize_profile_name = sanitize_profile_name, profile_dirs = profile_dirs, int_to_rgb = int_to_rgb,
        set_language = function(lang) lang_override = lang end,
    })
end
