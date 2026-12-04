# Lizenzen / Licenses

Dieses Repository enthält Teile unter verschiedenen Open-Source-Lizenzen.
This repository contains parts under different open source licenses.

| Teil / Part | Lizenz / License | Text |
|---|---|---|
| `firmware/` – QMK-Keymaps `mat`, `mat_standard`, `factory_mp.c` und die `.uf2`-Dateien | GPL-2.0-or-later (wie QMK und Frameworks QMK-Fork / like QMK and Framework's QMK fork) | [LICENSES/GPL-2.0-or-later.txt](LICENSES/GPL-2.0-or-later.txt) |
| `tool/` – MacropadTool (AutoIt-Skript, Icons) | MIT | [LICENSES/MIT.txt](LICENSES/MIT.txt) |
| `docs/` – Dokumentation, Tastentest | MIT | [LICENSES/MIT.txt](LICENSES/MIT.txt) |
| `tool/hidapi.dll`, `tool/hidapi_x86.dll` – [libusb/hidapi](https://github.com/libusb/hidapi) 0.15.0, unverändert / unmodified | hidapi-Lizenz nach Wahl: BSD-3-Clause, GPL-3.0 oder Original-HIDAPI-Lizenz / your choice of BSD-3-Clause, GPL-3.0 or the original HIDAPI license | [tool/third_party/hidapi/](tool/third_party/hidapi/) |

`factory_mp.c` ist eine angepasste Kopie von `keyboards/framework/factory.c`
aus [FrameworkComputer/qmk_firmware](https://github.com/FrameworkComputer/qmk_firmware) (Tag v0.3.1),
Copyright 2022 Framework Computer, GPL-2.0-or-later.

Die kompilierte `MacropadTool.exe` enthält den AutoIt-Interpreter
([autoitscript.com](https://www.autoitscript.com)); für ihn gilt die AutoIt-Lizenz,
die die Weitergabe kompilierter Skripte erlaubt.
The compiled `MacropadTool.exe` contains the AutoIt interpreter, which is covered by
the AutoIt license; it permits distributing compiled scripts.
