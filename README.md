<div align="center">
  <h1>🎥 Lenscorrector Professional for OBS Studio</h1>
  <p>A lens distortion correction filter for OBS Studio with focal length presets, alignment grids, split-screen comparison and camera profiles.</p>
  <p>One Lua file, no installation, no dependencies.</p>

  ![Version](https://img.shields.io/badge/Version-2.0.0-blue)
  ![Downloads](https://img.shields.io/github/downloads/The-Geek-Freaks/Lenscorrector-Professional/total)
  [![Tests](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/actions/workflows/tests.yml/badge.svg)](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/actions/workflows/tests.yml)
  ![OBS](https://img.shields.io/badge/OBS-30.0+-purple.svg)
  ![Windows](https://img.shields.io/badge/Windows-10%2F11-blue)
  ![macOS](https://img.shields.io/badge/macOS-11.0+-silver)
  ![Linux](https://img.shields.io/badge/Linux-Compatible-orange)
  ![License](https://img.shields.io/badge/License-GPLv3-blue.svg)
  [![Discord](https://img.shields.io/discord/397127284114325504?label=Discord&logo=discord)](https://tgf.click/discord)
</div>

<div align="center">
  <h3>Before / After</h3>
  <img src="images/before-after.png" alt="Before and After Correction" width="800"/>
  <p><i>Lens correction on a wide-angle camera</i></p>
</div>

> **AI disclosure** (as required by the [OBS Forum Resource and IP Policy](https://obsproject.com/forum/threads/forum-resource-and-ip-policy.178569/)): this project is built with AI coding assistants operated and directed by the maintainer. Version 2.0.0 is a rewrite, written by Anthropic Claude at the maintainer's request and direction: the Lua code, the effect shader, the tests in `dev/`, the CI and this documentation. It was released on the basis of automated tests alone: the tests described under [Development](#-development) run the filter inside a real OBS Studio on Windows (Direct3D 11), Linux and macOS (OpenGL) on every push, on GitHub's virtual machines with software rendering. Bug reports are welcome on the [issue tracker](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/issues).

## 📑 Table of Contents
- [✨ Features](#-features)
- [💻 Installation](#-installation)
- [🎮 Usage](#-usage)
- [🛠️ Settings](#️-settings)
- [📁 Camera profiles](#-camera-profiles)
- [⬆️ Upgrading from 1.x](#-upgrading-from-1x)
- [🔧 Troubleshooting](#-troubleshooting)
- [🧪 Development](#-development)
- [📄 License](#-license)

## ✨ Features

- **Focal length presets** from 8 mm (circular fisheye) to 100 mm: pick the focal length of your lens and get a typical correction strength.
- **Manual strength and fine tuning**: negative values correct barrel distortion (fisheye, wide angle), positive values pincushion distortion. The optical centre can be moved.
- **Alignment grids**: standard, perspective (rays and rings), diagonal and golden ratio, with square cells, any colour and opacity. Straight lines in the room should run along the grid lines.
- **Split screen**: the uncorrected image left of a movable line, the corrected image right of it.
- **Camera profiles**: save the settings of a camera and lens under a name and load them in any other filter.
- **English and German**: the interface follows the language of OBS and can be switched.
- **Works with every renderer of OBS**: Direct3D 11 on Windows, OpenGL on Linux and macOS, all three tested automatically.

<div align="center">
  <img src="images/grid-standard.png" alt="Standard Grid" width="400"/>
  <img src="images/grid-perspective.png" alt="Perspective Grid" width="400"/>
  <p><i>Standard grid (left) and perspective grid (right); screenshots of 1.x, where grid cells were not yet square</i></p>
</div>

<div align="center">
  <img src="images/split-screen.png" alt="Split Screen Comparison" width="800"/>
  <p><i>Split screen: original left, corrected right</i></p>
</div>

## 💻 Installation

1. Download `lenscorrector.lua` from the [latest release](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/releases/latest).
2. Put it anywhere you like, for example into the OBS scripts folder:
   - Windows: `%APPDATA%\obs-studio\scripts`
   - macOS: `~/Library/Application Support/obs-studio/scripts`
   - Linux: `~/.config/obs-studio/scripts`
3. In OBS Studio open **Tools → Scripts**, click **+** and select `lenscorrector.lua`.

To update, replace the file and press the reload button in **Tools → Scripts** (or restart OBS).

## 🎮 Usage

1. Right-click your camera source → **Filters**, click **+** under *Effect Filters* and choose **Lens Correction Pro**.
2. Choose the **Focal Length** of your lens. Action cameras and webcams usually sit between 8 and 16 mm.
3. Switch on **Show Grid** and adjust **Strength** or **Fine Tuning** until straight edges (door frames, shelves, the horizon) are straight.
4. Switch the grid off again and, if you like, **save a profile** for this camera.

<div align="center">
  <img src="images/settings-interface.png" alt="Settings Interface" width="600"/>
  <p><i>The filter dialog (screenshot of 1.x)</i></p>
</div>

## 🛠️ Settings

| Setting | Range | What it does |
|---|---|---|
| Focal Length | list | A typical strength for this focal length. Moving the strength slider switches back to *Custom*. |
| Strength | -0.5 to 0.5 | Negative: corrects barrel distortion. Positive: corrects pincushion distortion. |
| Center X / Y | 0 to 100 % | Optical centre of the lens. |
| Fine Tuning | -100 to 100 | Added to the strength in hundredths, on top of a focal length preset. |
| Performance Mode | tick box | Uses the simpler of the two formulas. The result differs slightly for negative strength. |
| Show Grid | tick box | Draws the alignment grid over the image. Switch it off before you go live. |
| Grid Type | list | Standard, Perspective, Diagonal, Golden Ratio. |
| Grid Opacity / Color | | Appearance of the grid. |
| Grid Size | 1 to 100 | Number of grid cells across the width of the image. |
| Split Screen / Position | | Before-and-after comparison with a movable line. |
| Camera Profile, Profile Name | | See below. |
| Language | list | Automatic (the language of OBS), Deutsch or English. Shows the next time the dialog is opened. |

The strength of the focal length presets is a starting point for typical lenses, not a measurement of yours; fine-tune it with the grid.

## 📁 Camera profiles

- **Save**: type a name into *Profile Name* and press *Save Profile*. With an empty name the profile selected in the list is overwritten.
- **Load**: select a profile in the list and press *Load Profile*.
- Profiles are small JSON files in a folder `profiles` next to the script. If that folder cannot be written (for example when the script lies under *Program Files*), they go to the OBS configuration folder (`plugin_config/lenscorrector/profiles`). To move profiles to another computer, copy the files.

## ⬆️ Upgrading from 1.x

Replace the file; your scenes, filter settings and profiles are kept. What changes:

- **The interface language follows OBS.** Version 1.x showed German to everyone until a language was chosen by hand. A language you chose is kept.
- **Grids have square cells and thinner lines**, and start from the middle of the image.
- **The *Quality* list is gone.** It never had an effect.
- **Profiles saved by 1.x load correctly.** They contain no usable grid type and colour (see the changelog); those two settings are left as they are when such a profile is loaded.

The full list is in the [changelog](CHANGELOG.md).

## 🔧 Troubleshooting

- **The filter is not in the list**: add `lenscorrector.lua` under **Tools → Scripts** first. Filters from scripts only exist while the script is loaded.
- **Smeared edges with strong positive strength**: the corrected image needs pixels from outside the source, and the nearest edge pixel is repeated there. Crop the source afterwards (OBS filter *Crop/Pad*) or reduce the strength.
- **Unchanged image**: open **Tools → Scripts → Script Log**. If the filter cannot build its shader it says so there and passes the source through unchanged. Please [report it](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/issues) with the log line, your OBS version and operating system.
- **Help**: [Discord](https://tgf.click/discord) or the [issue tracker](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/issues).

## 🧪 Development

Everything in `dev/` is for development only; users need just `lenscorrector.lua`.

```bash
# offline tests against a mock of the OBS API (LuaJIT via the Python package lupa)
python dev/run_lua.py dev/tests/test_script.lua

# the filter inside a real, headless OBS Studio on OpenGL (Docker)
docker build -t obs-rig dev/rig
docker run --rm -e RIG_SCRIPTS=lenscorrector.lua -v "$PWD":/work obs-rig dev/tests/obs_live_check.py

# Windows: compile the shader with the Direct3D compiler, then run inside a portable OBS
python dev/effect_to_hlsl.py lenscorrector.lua
python dev/rig/run_desktop.py --obs C:\path\to\obs-portable --scripts lenscorrector.lua dev/tests/obs_live_check.py
```

The live check feeds the filter an image whose colours encode the pixel position, so every output pixel tells where it was read from; that is compared with a Python model of the correction for presets, custom strength, both formulas, an off-centre lens, split screen and all grids. It also drives the dialog and saves and loads profiles. [GitHub Actions](https://github.com/The-Geek-Freaks/Lenscorrector-Professional/actions/workflows/tests.yml) runs all of this on Linux, Windows and macOS for every push.

## ☕ Donate

Lenscorrector Professional is free and open source. If it saves you time, you can support further development:

- [Ko-fi](https://ko-fi.com/thegeekfreaks)
- [PayPal](https://thegeekfreaks.de/spenden-2/)
- [YouTube channel membership](https://www.youtube.com/channel/UCFWYwf9rNEnL3mmNSNXSL3Q/join)

## 📄 License

This project is licensed under the GNU General Public License v3.0 - see the [LICENSE](LICENSE) file for details.

---

<div align="center">
  <p> TheGeekFreaks &copy; 2025-2026</p>
  <p>
    <a href="https://tgf.click/discord">Discord</a> &bull;
    <a href="https://github.com/The-Geek-Freaks">GitHub</a> &bull;
    <a href="https://www.youtube.com/TheGeekFreaks">YouTube</a>
  </p>
</div>
