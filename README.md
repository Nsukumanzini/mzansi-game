# Mzansi Underground

An original third-person 3D neighbourhood game by Optimal Growth Technologies
SA. Phase 1 establishes a playable district in a fictional South African
neighbourhood. The playable area measures 500 × 500 metres and includes
brick homes, shops, street crossings, lighting, quiver trees, and three
driveable sedans.

## Play

- Desktop uses WASD or the arrow keys, mouse look, Shift to run, Space to jump
  or brake, E to enter or exit a nearby sedan, and Esc to pause.
- Android uses the left stick to move, right-side drag to look, and touch
  controls for running, jumping, braking, and vehicle entry and exit.
- Save progress from the pause menu. The local save stores the on-foot
  position and graphics preset. Vehicle state is reset on reload.

## Build artifacts

Open a successful run of [Godot builds](https://github.com/Nsukumanzini/mzansi-game/actions/workflows/build.yml)
and download the named artifact. GitHub may require you to sign in.

- **mzansi-underground-android** contains an ARM64 debug APK and AAB. Sideload
  the APK on a compatible Android device. Debug signing can change between
  workflow runs. A production Play release requires the owner's upload key
  and release validation.
- **mzansi-underground-web** contains the Godot Web export. Unzip and serve the
  entire directory with an HTTP static server. It uses the single-threaded
  Compatibility template and requires WebGL 2.

Android uses the native Godot Mobile renderer with Vulkan and engine-level
OpenGL compatibility fallback. Web uses Compatibility and Godot Physics.
Jolt is selected on native platforms. The district streams scene instances
in 100 m tiles and keeps shared assets available in memory. Imported mesh
LODs, prop visibility ranges, and building occluders reduce geometry work.
Frame-time-driven resolution scaling works with the native Mobile renderer.
The pause menu exposes graphics presets for both profiles.

## Headless development

The repository pins official Godot **4.7.2 stable** and its matching export
templates. CI provisions JDK 17 and Android SDK platform 36 with build tools
36.1.0. No editor interaction is needed.

```sh
python3 tools/check_assets.py
godot --headless --editor --import
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script res://tests/smoke.gd
```

For Android exports, set `JAVA_HOME` and `ANDROID_HOME` and run
`tools/android_setup.sh`. Export preset names are `Android APK`, `Android AAB`
and `Web`. The CI workflow contains the complete commands.
`tools/fetch_assets.py` verifies the Poly Haven source checksums, and
`blender -b -t 4 -P tools/build_models.py` rebuilds the original models.
Rebuild the skinned pedestrian with `tools/fetch_pedestrian_source.sh /tmp/mzansi-human`
followed by `blender -b -t 4 -P tools/build_pedestrian.py -- /tmp/mzansi-human`.
See [asset licensing](assets/LICENSES.md).

## Phase 1 limits

The district has repeated modular architecture, exterior-only buildings, and
a procedural articulated pedestrian. Vehicle handling uses Godot's
raycast-wheel simulation. The build has no traffic simulation or multiplayer.
The Web profile reduces visual effects. Physical-device performance, Android
GPU fallback behaviour, and touch ergonomics need device validation.
