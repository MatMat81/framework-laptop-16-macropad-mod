# Framework 16 Macropad Mod

*[Deutsche Version](README.md)*

Custom QMK firmware and a Windows tool for the **Framework Laptop 16 RGB Macropad**.
Inspired by Roland Huber's video
["Framework 16 with Modified Macro Pad"](https://www.youtube.com/watch?v=_tV2mSwzBRE) and the forum thread
[Custom QMK firmware for Macropad](https://community.frame.work/t/custom-qmk-firmware-for-macropad/51466).
No soldering, no hardware changes: firmware and software only.

> **Unofficial project.** Not supported by Framework Computer. Please read the [disclaimer](#disclaimer).

## Features

**Firmware (keymap `mat`)**

- 4 layers, each with its own color (purple, green, blue, orange). The top row always switches layers;
  the active layer key lights white.
- The other 20 keys send **F13–F24 with Ctrl/Alt/Shift**, different combinations per layer
  (79 combinations, table in [docs/tastenbelegung.md](docs/tastenbelegung.md), German).
  What a key does is set up in Windows, with MacropadTool or PowerToys.
- Brightness: hold the active layer key; brightness ramps down and up and is saved on release.
- Double-tap the active layer key to turn the lights off/on. While off, the pad lights up for 10 s after a layer change.
- Bootloader mode requires a confirmation (see below) so it can't be triggered by accident.
- Windows sleep or display off turns the pad lights off.
- **Light mode** (MacropadTool, "Licht" setting; stored on the pad, works without the tool):
  - *Always on*: as before.
  - *Off after time*: lights go off after X seconds without a key press; any press turns them on and the key still works.
  - *Dark mode*: also goes off after X seconds. In the dark the first press only wakes the lights and the key does **not** act.
    Exception: the layer keys (top row) switch layers immediately, so you see the layer first and then press the right key.
- Optional: layer 1 as a regular numpad (toggled in MacropadTool, turns NumLock on when needed).
- RAW HID commands so MacropadTool can color single keys, blink them, set the brightness, drive the music mode and set the light mode (list: [docs/raw-hid.md](docs/raw-hid.md)).

**Firmware (keymap `mat_standard`)** – older variant with numpad, navigation, document and Windows functions directly on the keys.

**MacropadTool (Windows, AutoIt)**

- Tray app that reacts to the macropad keys (event driven, practically no CPU load).
- Per key: a program, file, folder, URL or a whole **scene**: several windows with position, size, state and
  z-order, including Explorer windows with multiple tabs.
- Capture scenes from currently open windows; already open windows are moved into place instead of being started again.
- "All windows to main screen" rescues windows from disconnected monitors.
- Set each key's color and the brightness in the tool; the selected key blinks on the real pad.
- **Music mode:** shows the sound from the speakers as level bars on the pad.
- User interface in German, English, Spanish, Italian and French (switchable in the tray menu).
- Settings export/import, autostart, log file for troubleshooting.
- Full manual (German): [tool/LIESMICH.txt](tool/LIESMICH.txt).

## Contents

| Path | Contents |
|---|---|
| `firmware/keymaps/mat/` | QMK keymap with F13–F24, lighting features and RAW HID |
| `firmware/keymaps/mat_standard/` | older numpad/navigation keymap |
| `firmware/bin/` | prebuilt firmware (`.uf2`) |
| `tool/` | MacropadTool: `MacropadTool.au3`, icons, `hidapi.dll` (64-bit), `hidapi_x86.dll` (32-bit) |
| `docs/` | key map table, RAW HID commands and a browser key test (`tastentest.html`) |
| `.github/workflows/build.yml` | builds `MacropadTool.exe` and the firmware on GitHub Actions |

The ready-made **MacropadTool.exe** is attached to the [releases](../../releases), together with the firmware files.

## 1. Flashing the firmware

> **Flash only the macropad, never the keyboard.** If keyboard and macropad are in bootloader mode at the
> same time, you can't tell the drives apart.

1. Get `framework_macropad_mat.uf2` from `firmware/bin/` or the latest release.
2. Enter the bootloader:
   - **From Framework's original firmware:** slide the touchpad down until the backlight turns off, hold
     **keys 1 and 6** on the macropad and slide the touchpad back up
     ([Framework guide](https://knowledgebase.frame.work/en_us/keyboard-firmware-update-framework-laptop-16-r1LayV4Age)).
   - **From this firmware (`mat`):** on layer 3 (orange) press the red bottom-right key (**BOOT**). The pad blinks red,
     top-left and bottom-left light white. Press those two keys together within 30 seconds. Any other key or waiting cancels.
3. A USB drive **RPI-RP2** appears.
4. Recommended when switching from the original firmware for the first time: copy
   [`erase_flash.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/erase_flash.uf2)
   to the drive first. Erasing takes a while; **RPI-RP2** then reappears by itself. This removes old VIA settings.
5. Copy `framework_macropad_mat.uf2` to **RPI-RP2**. The pad restarts and lights purple (layer 0).

### Building the firmware

```sh
git clone --recurse-submodules --branch v0.3.1 https://github.com/FrameworkComputer/qmk_firmware.git
cp -r firmware/keymaps/mat qmk_firmware/keyboards/framework/macropad/keymaps/
cd qmk_firmware
make framework/macropad:mat
```

## 2. Installing MacropadTool

1. Download `MacropadTool_vX.Y.Z.zip` from the latest [release](../../releases) and extract it into its own folder.
   Keep all files together.
2. Run `MacropadTool.exe`; a tray icon appears. Until the exe is code-signed, Windows SmartScreen may warn
   ("More info" → "Run anyway").
3. Double-click the tray icon to open the settings, select a key and assign a program or scene.
4. Tick "Mit Windows starten" (start with Windows) in the tray menu for autostart.

Or run `tool/MacropadTool.au3` with [AutoIt](https://www.autoitscript.com) 3.3.16.
Settings are stored in `%APPDATA%\MacropadTool\MacropadTool.ini`.

The GitHub Actions workflow compiles the exe on a Windows runner (Aut2Exe, 64-bit, **no UPX**):
`Aut2exe_x64.exe /in MacropadTool.au3 /out MacropadTool.exe /x64 /nopack /gui`

## 3. Back to Framework's original firmware

**Option A – Framework's Windows updater:** download `framework16_keyboards_windows_updater_v0.3.1.zip` from
[Framework's QMK release v0.3.1](https://github.com/FrameworkComputer/qmk_firmware/releases/tag/v0.3.1) (or newer),
extract it and run the updater for the **macropad**.

**Option B – UF2:**

1. Download [`erase_flash.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/erase_flash.uf2) and
   [`framework_macropad_default_v0.3.1.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/framework_macropad_default_v0.3.1.uf2)
   (SHA256 per Framework: `f11a214a1469b985bff9d2523dcb025ecb1ea08578d170ab636a3caa3254a5f2`).
2. Enter the bootloader (BOOT on layer 3 as above, or touchpad down, hold keys 1 and 6, touchpad up).
3. Copy `erase_flash.uf2` to **RPI-RP2** and wait until the drive reappears.
4. Copy `framework_macropad_default_v0.3.1.uf2` to **RPI-RP2**.

Then quit MacropadTool (untick autostart first) and delete `%APPDATA%\MacropadTool` if you like.

## Disclaimer

This is a private hobby project, not affiliated with Framework Computer Inc. "Framework" is a trademark of its owner.

The software is provided **"as is", without warranty of any kind**. Flashing third-party firmware is at your own risk.
It may cause the macropad to stop working as expected and may affect warranty claims against the manufacturer.
To the extent permitted by law, the author is not liable for any damage to hardware, software or data, or any other
consequences of using it. The original firmware can be restored at any time as described in section 3.

## License

- Firmware (`firmware/`): **GPL-2.0-or-later**, like QMK and Framework's QMK fork.
- MacropadTool and docs (`tool/`, `docs/`): **MIT**.
- hidapi DLLs: [libusb/hidapi](https://github.com/libusb/hidapi) license, see `tool/third_party/hidapi/`.

See [LICENSE.md](LICENSE.md).

## Thanks

- **Roland Huber**: his posts gave me the idea and helped me build this – the video
  ["Framework 16 with Modified Macro Pad"](https://www.youtube.com/watch?v=_tV2mSwzBRE), his keymap and the 3D keycap covers in the forum thread
  [Custom QMK firmware for Macropad](https://community.frame.work/t/custom-qmk-firmware-for-macropad/51466). Many thanks!
- [Framework Computer](https://github.com/FrameworkComputer/qmk_firmware), [QMK](https://qmk.fm),
  [libusb/hidapi](https://github.com/libusb/hidapi), [AutoIt](https://www.autoitscript.com).
