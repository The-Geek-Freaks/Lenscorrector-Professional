# Changelog - Lenscorrector Professional

## Version 2.0.0 (December 31, 2026)

The script was rewritten. The filter id, all setting names, the correction formulas and the profile file format are unchanged, so scenes and profiles of 1.x keep working.

### Fixed
- **Loading a profile broke the grid**: 1.x wrote grid type, grid colour and quality into the profile as empty text, and loading it set the grid type to "none" and the colour to transparent black. Profiles now store every setting with its real type, and profiles written by 1.x load without touching grid type and colour.
- **Profile buttons worked on the wrong filter** when the script was used on more than one source (they always used the filter created last). They now use the filter whose dialog is open.
- **A loaded profile was not applied** until another control was moved.
- **A console window flashed** on Windows every time the filter dialog was opened, and again when saving, because folders were listed and created through shell commands. The script now uses the file functions of OBS, which also handle profile names with umlauts.
- **The interface was German for everyone** until a language was chosen by hand. It now follows the language of OBS.
- **Grid cells were about three times wider than tall** on 16:9 sources and lines had different thickness in x and y. Grids are now measured in pixels: square cells, equally thick lines, centred on the image. In the perspective grid the rays no longer get wider towards the edges.
- The focal length notes in the list were German in the English interface.
- With a focal length preset selected, moving the strength slider had no effect. It now switches to *Custom*.
- The log was filled with debug lines on every change of a setting.
- If the shader cannot be built, the source is passed through unchanged and the reason is written to the script log.
- The profile group was added to the dialog twice.

### Added
- Profiles fall back to the OBS configuration folder when the folder next to the script cannot be written.
- Profile names are cleaned, so a name can never point outside the profiles folder.
- Status line under the profile buttons; saving with an empty name overwrites the selected profile.
- *Automatic* entry in the language list, tooltips for the controls.
- The shader uses only what Direct3D 11, OpenGL and Metal accept (the grid of 1.x used integer bit operations), and OpenGL, the renderer of OBS on Linux and macOS, is now tested.
- Tests in `dev/`: offline tests against a mock of the OBS API, and a live check that runs the filter inside a real OBS Studio (Linux/OpenGL in a container, Windows/Direct3D 11 with a portable OBS, macOS/OpenGL) and compares rendered pixels with a model of the correction. GitHub Actions runs them for every push.
- `LICENSE` file (GPL-3.0, as stated in the README since the first release).

### Removed
- The *Quality* list. It never had an effect.
- Code for a preview texture that OBS never called.

## Version 1.1.0 (May 7, 2025)

### Performance Optimizations
- **Buffered Rendering**: Implementation of `OBS_NO_DIRECT_RENDERING` for optimal rendering performance
- **Resource Management**: Improved GPU resource release and memory management
- **Parameter Change Detection**: Shader parameters are only updated when values actually change
- **More Efficient Shader Calculation**: Performance mode uses a simplified algorithm instead of frame-skipping

### Stability & Error Handling
- **Robust Error Handling**: Comprehensive implementation of `pcall` for critical operations
- **Null Checks**: All parameters are checked for `nil` values
- **Improved Initialization**: Default values for all parameters in the `create` function
- **Error Logging**: Detailed debug outputs for easier troubleshooting

### Visual Improvements
- **Adaptive Grid Lines**: Grid line thickness adapts to the image resolution
- **Correct Color Representation**: Color values are now correctly displayed in all screen modes
- **Improved Grid Precision**: More accurate grid display for all grid types
- **Flicker-free Performance Mode**: No more visible artifacts in performance mode

### Additional Improvements
- **UV Coordinate Clamping**: Prevents artifacts at image edges with strong corrections
- **Improved Split-Screen Function**: More reliable display of the comparison image
- **Code Organization**: Better structuring for easier maintenance

## Version 1.0.0 (January 2, 2025)

- Initial release of Lenscorrector Professional
- Support for focal length correction from 8mm to 100mm
- Various grid types: Standard, Perspective, Diagonal, Golden Ratio
- Camera profiles for saving and loading settings
- Multilingual support (German/English)
