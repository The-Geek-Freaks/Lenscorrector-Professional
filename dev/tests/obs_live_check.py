"""Live check of Lenscorrector Professional inside a real OBS Studio (obs-websocket 5).

The source is an image whose red channel encodes x and whose green channel
encodes y. After the filter, every pixel therefore tells where it was read
from, and that is compared with a Python model of the shader. The second half
drives the properties and the camera profiles the way the Filters dialog does.

    docker build -t obs-rig dev/rig
    docker run --rm -e RIG_SCRIPTS=lenscorrector.lua -v "$PWD":/work obs-rig dev/tests/obs_live_check.py
"""
import json
import math
import os
import sys
import tempfile

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "rig"))
from obsrig import Checks, Rig, close, obs_color  # noqa: E402

KIND = "lenscorrector_filter"
SCENE, SRC, FLT = "Lenscorrector Test (temp)", "Lenscorrector Test Image", "Lenscorrector Test Filter"
W, H = 320, 180
POINTS = [(160, 90), (4, 4), (315, 175), (160, 6), (312, 90), (80, 45), (240, 135), (40, 120), (290, 30), (200, 100)]
PRESET_POWER = {"8": -0.45, "12": -0.35, "16": -0.25, "24": -0.14, "50": -0.03, "100": 0.0}

DEFAULTS = {
    "focal_length": "custom", "fish_power": 0.0, "fine_tuning": 0.0, "center_x": 50.0, "center_y": 50.0,
    "performance_mode": False, "show_grid": False, "grid_type": 1, "grid_opacity": 0.7,
    "grid_color": obs_color(255, 255, 255), "grid_size": 10.0, "split_screen": False, "split_position": 50.0,
}


def source_pixel(u: float, v: float) -> tuple[float, float, float]:
    """Bilinear sample of the gradient image at (u, v)."""
    fx = min(max(u * W - 0.5, 0.0), W - 1.0)
    fy = min(max(v * H - 0.5, 0.0), H - 1.0)
    return fx * 255.0 / (W - 1), fy * 255.0 / (H - 1), 128.0


def line_distance(value: float, spacing: float) -> float:
    m = math.fmod(abs(value), spacing)
    return min(m, spacing - m)


def grid_distance(u: float, v: float, s: dict) -> tuple[float, float]:
    """(distance to the nearest grid line, half line width), both in pixels."""
    px, py = (u - 0.5) * W, (v - 0.5) * H
    cell = W / max(s["grid_size"], 1.0)
    half = max(1.0, W / 1280.0)
    kind = s["grid_type"]
    if kind == 4:
        dist = min(abs(abs(u - 0.5) - 0.118) * W, abs(abs(v - 0.5) - 0.118) * H) / 1.5
    elif kind == 3:
        dist = min(line_distance(px + py, cell), line_distance(px - py, cell)) / 1.41421356
    elif kind == 2:
        radius = math.hypot(px, py)
        angle = abs(math.atan2(py, px + 1e-6))
        dist = min(radius * math.sin(line_distance(angle, math.pi / 8.0)), line_distance(radius, cell))
    else:
        dist = min(line_distance(px, cell), line_distance(py, cell))
    return dist, half


def model(x: int, y: int, s: dict):
    """Expected RGB at (x, y), or None where a grid edge makes the pixel ambiguous."""
    u, v = (x + 0.5) / W, (y + 0.5) / H
    su, sv = u, v
    split = s["split_position"] / 100.0
    if not s["split_screen"] or u > split:
        power = PRESET_POWER.get(s["focal_length"], s["fish_power"]) + s["fine_tuning"] * 0.01
        cx, cy = s["center_x"] / 100.0, s["center_y"] / 100.0
        dx, dy = u - cx, v - cy
        amount = power * math.hypot(dx, dy) * 2.0
        scale = 1.0 + amount
        if not s["performance_mode"] and power < 0.0:
            scale = 1.0 / (1.0 - amount)
        su, sv = cx + dx * scale, cy + dy * scale
    su, sv = min(max(su, 0.001), 0.999), min(max(sv, 0.001), 0.999)
    colour = list(source_pixel(su, sv))
    if s["show_grid"]:
        dist, half = grid_distance(u, v, s)
        if abs(dist - half) < 0.3:
            return None
        if dist < half:
            c = s["grid_color"]
            grid = [c & 0xFF, (c >> 8) & 0xFF, (c >> 16) & 0xFF]
            colour = [a + (b - a) * s["grid_opacity"] for a, b in zip(colour, grid)]
    if s["split_screen"]:
        if abs(abs(u - split) - 0.002) < 0.0002:
            return None
        if abs(u - split) < 0.002:
            colour = [255.0, 255.0, 255.0]
    return tuple(round(c) for c in colour)


def main() -> int:
    t = Checks()
    rig = Rig()
    print(rig.version())
    t.check("filter kind registered", KIND in rig.filter_kinds())

    tmp = tempfile.mkdtemp(prefix="lens_live_")
    image_path = os.path.join(tmp, "gradient.png")
    img = Image.new("RGB", (W, H))
    img.putdata([(round(x * 255 / (W - 1)), round(y * 255 / (H - 1)), 128) for y in range(H) for x in range(W)])
    img.save(image_path)

    profiles_dir = os.path.join(os.getcwd(), "profiles")
    made_profiles_dir = not os.path.isdir(profiles_dir)

    rig.scene(SCENE)
    try:
        rig.image_source(SCENE, SRC, image_path)
        shot = rig.screenshot(SRC, W, H)
        t.check("baseline image", all(close(shot.getpixel(p), source_pixel((p[0] + 0.5) / W, (p[1] + 0.5) / H), 2) for p in POINTS),
                shot.getpixel((80, 45)))

        rig.add_filter(SRC, FLT, KIND, {})

        def render_matches(name: str, overrides: dict, extra_points=(), tol: int = 2) -> None:
            s = dict(DEFAULTS)
            s.update(overrides)
            rig.replace(SRC, FLT, overrides)
            shot = rig.screenshot(SRC, W, H)
            worst, where, used = 0, None, 0
            for x, y in list(POINTS) + list(extra_points):
                want = model(x, y, s)
                if want is None:
                    continue
                used += 1
                got = shot.getpixel((x, y))
                diff = max(abs(int(a) - int(b)) for a, b in zip(got[:3], want))
                if diff > worst:
                    worst, where = diff, f"({x},{y}) got {got[:3]} want {want}"
            t.check(name, worst <= tol and used >= 8, f"max diff {worst} over {used} pixels" + (f" at {where}" if worst > tol else ""))

        # -- geometry -----------------------------------------------------------
        render_matches("defaults are the identity", {})
        render_matches("focal length 16 mm", {"focal_length": "16"})
        render_matches("focal length 8 mm", {"focal_length": "8"})
        render_matches("custom strength +0.3 (pincushion)", {"fish_power": 0.3})
        render_matches("custom strength -0.4 (barrel)", {"fish_power": -0.4})
        render_matches("performance mode, negative strength", {"fish_power": -0.4, "performance_mode": True})
        render_matches("fine tuning on top of a preset", {"focal_length": "24", "fine_tuning": -12.0})
        render_matches("off-centre lens", {"fish_power": -0.3, "center_x": 30.0, "center_y": 62.0})
        rig.replace(SRC, FLT, {"focal_length": "16"})
        moved = rig.screenshot(SRC, W, H).getpixel((4, 4))
        t.check("correction really moves the corners", moved[0] > 8 and moved[1] > 8, moved)

        # -- visual aids ------------------------------------------------------------
        split_points = [(159, 60), (160, 60), (150, 60), (170, 60), (100, 30), (220, 150)]
        render_matches("split screen: left original, right corrected, white line",
                       {"focal_length": "12", "split_screen": True}, split_points)
        render_matches("split screen at 25 %", {"focal_length": "12", "split_screen": True, "split_position": 25.0},
                       [(79, 90), (80, 90), (60, 40), (120, 40)])
        green = obs_color(0, 255, 0)
        grid_points = {
            1: [(160, 40), (159, 40), (176, 74), (192, 100), (60, 90), (61, 89)],
            2: [(200, 90), (200, 102), (160, 122), (192, 90), (120, 50)],
            3: [(170, 100), (180, 94), (150, 100), (176, 106), (140, 70)],
            4: [(197, 30), (122, 30), (160, 111), (160, 68), (160, 90), (230, 150)],
        }
        for kind, label in ((1, "standard"), (2, "perspective"), (3, "diagonal"), (4, "golden ratio")):
            render_matches(f"grid {label}", {"show_grid": True, "grid_type": kind, "grid_color": green, "grid_opacity": 1.0},
                           grid_points[kind])
        render_matches("grid over a corrected image, half opacity",
                       {"focal_length": "16", "show_grid": True, "grid_color": green, "grid_opacity": 0.5, "grid_size": 5.0},
                       grid_points[1])
        rig.replace(SRC, FLT, {"show_grid": True, "grid_color": green, "grid_opacity": 1.0})
        shot = rig.screenshot(SRC, W, H)
        t.check("grid line is drawn and square cells leave the image visible",
                close(shot.getpixel((160, 40)), (0, 255, 0), 2) and not close(shot.getpixel((176, 74)), (0, 255, 0), 60),
                (shot.getpixel((160, 40)), shot.getpixel((176, 74))))

        # -- focal length and strength in the dialog -----------------------------------
        rig.replace(SRC, FLT, {})
        rig.helper("props", SRC, FLT)
        t.check("opening the dialog changes nothing", rig.settings(SRC, FLT) == {}, rig.settings(SRC, FLT))
        rig.helper("pick", SRC, FLT, "focal_length", "s", "24")
        s = rig.settings(SRC, FLT)
        t.check("focal length puts its strength on the slider", abs(s.get("fish_power", 0) + 0.14) < 1e-9, s)
        rig.helper("props", SRC, FLT)
        t.check("reopening keeps the focal length", rig.settings(SRC, FLT).get("focal_length") == "24")
        rig.helper("pick", SRC, FLT, "fish_power", "f", "0.2")
        s = rig.settings(SRC, FLT)
        t.check("moving the strength slider switches to custom", s.get("focal_length") == "custom" and abs(s.get("fish_power", 0) - 0.2) < 1e-9, s)
        applied = dict(DEFAULTS)
        applied.update(s)
        shot = rig.screenshot(SRC, W, H)
        t.check("the custom strength is rendered", all(close(shot.getpixel(p), model(p[0], p[1], applied), 2) for p in POINTS))

        # -- camera profiles ---------------------------------------------------------------
        red = obs_color(255, 0, 0)
        wanted = {"focal_length": "24", "center_x": 40.0, "center_y": 60.0, "fine_tuning": 5.0, "show_grid": True,
                  "grid_type": 3, "grid_color": red, "grid_size": 6.0, "split_screen": True, "split_position": 30.0,
                  "profile_name": "Rig Cam"}
        rig.replace(SRC, FLT, wanted)
        rig.helper("click", SRC, FLT, "save_profile")
        profile_file = os.path.join(profiles_dir, "Rig Cam.json")
        t.check("profile file written", os.path.isfile(profile_file), profile_file)
        saved = json.load(open(profile_file, encoding="utf-8")) if os.path.isfile(profile_file) else {}
        t.check("profile stores grid type and colour as numbers", saved.get("grid_type") == 3 and saved.get("grid_color") == red, saved)
        s = rig.settings(SRC, FLT)
        t.check("saved profile is selected, name field cleared", s.get("camera_profile") == "Rig Cam" and s.get("profile_name", "") == "", s)

        rig.replace(SRC, FLT, {"camera_profile": "Rig Cam", "fish_power": 0.4, "grid_type": 1})
        rig.helper("click", SRC, FLT, "load_profile")
        s = rig.settings(SRC, FLT)
        t.check("profile loaded completely", s.get("focal_length") == "24" and s.get("grid_type") == 3 and s.get("grid_color") == red
                and abs(s.get("center_x", 0) - 40.0) < 1e-9 and s.get("split_screen") is True and abs(s.get("grid_size", 0) - 6.0) < 1e-9, s)
        loaded = dict(DEFAULTS)
        loaded.update(s)
        shot = rig.screenshot(SRC, W, H)
        usable = [p for p in POINTS if model(p[0], p[1], loaded) is not None]
        t.check("loaded profile is rendered at once", all(close(shot.getpixel(p), model(p[0], p[1], loaded), 2) for p in usable))

        # a file as version 1.x wrote it: grid type and colour as empty strings
        os.makedirs(profiles_dir, exist_ok=True)
        with open(os.path.join(profiles_dir, "Old 1x.json"), "w", encoding="utf-8") as fh:
            json.dump({"focal_length": "16", "fish_power": -0.25, "center_x": 50.0, "center_y": 50.0, "fine_tune": 0.0,
                       "quality": "", "performance_mode": False, "grid": True, "grid_type": "", "grid_opacity": 0.7,
                       "grid_color": "", "grid_size": 10.0, "split_screen": False, "split_position": 50.0}, fh)
        rig.replace(SRC, FLT, {"camera_profile": "Old 1x", "grid_type": 2, "grid_color": red})
        rig.helper("click", SRC, FLT, "load_profile")
        s = rig.settings(SRC, FLT)
        t.check("1.x profile loads without breaking the grid", s.get("focal_length") == "16" and s.get("grid_type") == 2
                and s.get("grid_color") == red and s.get("show_grid") is True, s)

        rig.replace(SRC, FLT, {"profile_name": "../../outside/evil", "fish_power": 0.1})
        rig.helper("click", SRC, FLT, "save_profile")
        t.check("profile names cannot leave the profiles folder",
                os.path.isfile(os.path.join(profiles_dir, "outsideevil.json")) and not os.path.exists(os.path.join(os.getcwd(), "..", "outside")),
                sorted(os.listdir(profiles_dir)))

        rig.replace(SRC, FLT, {"camera_profile": "does not exist", "fish_power": 0.1})
        rig.helper("click", SRC, FLT, "load_profile")
        t.check("missing profile changes nothing", abs(rig.settings(SRC, FLT).get("fish_power", 0) - 0.1) < 1e-9)

        # two filters: the buttons act on the filter whose dialog is open
        other = FLT + " 2"
        rig.replace(SRC, FLT, {"fish_power": 0.11})
        rig.add_filter(SRC, other, KIND, {"camera_profile": "Rig Cam"})
        rig.helper("click", SRC, other, "load_profile")
        t.check("loading on the second filter leaves the first alone",
                rig.settings(SRC, FLT) == {"fish_power": 0.11} and rig.settings(SRC, other).get("focal_length") == "24",
                (rig.settings(SRC, FLT), rig.settings(SRC, other).get("focal_length")))
    finally:
        rig.cleanup()
        for name in ("Rig Cam.json", "Old 1x.json", "outsideevil.json"):
            path = os.path.join(profiles_dir, name)
            if os.path.isfile(path):
                os.remove(path)
        if made_profiles_dir and os.path.isdir(profiles_dir) and not os.listdir(profiles_dir):
            os.rmdir(profiles_dir)
        os.remove(image_path)
        os.rmdir(tmp)

    log = rig.log_text()
    if log is not None:
        bad = [ln for ln in log.splitlines() if "Lenscorrector" in ln and ("error" in ln.lower() or "warn" in ln.lower())
               and "does not exist" not in ln]
        bad += [ln for ln in log.splitlines() if "device_draw" in ln or "Error compiling shader" in ln]
        t.check("no Lenscorrector errors in the OBS log", not bad, bad[:3])
        t.check("shader was built", "[Lenscorrector] v" in log and "shader ready" in log)
    return t.summary()


if __name__ == "__main__":
    sys.exit(main())
