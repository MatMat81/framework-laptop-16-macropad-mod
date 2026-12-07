# Framework 16 Macropad-Mod

*[English version](README.en.md)*

Eigene QMK-Firmware und ein Windows-Werkzeug für das **RGB Macropad des Framework Laptop 16**.
Inspiriert von Roland Hubers Video
[„Framework 16 with Modified Macro Pad“](https://www.youtube.com/watch?v=_tV2mSwzBRE) und dem
Forenthema [Custom QMK firmware for Macropad](https://community.frame.work/t/custom-qmk-firmware-for-macropad/51466).
Kein Löten, keine Hardware-Änderung: nur Firmware und Software.

> **Inoffizielles Projekt.** Nicht von Framework Computer unterstützt. Bitte den
> [Haftungsausschluss](#haftungsausschluss) lesen.

## Was es kann

**Firmware (Keymap `mat`)**

- 4 Ebenen mit eigener Farbe (lila, grün, blau, orange). Die oberste Reihe wechselt immer die Ebene,
  die aktive Ebenentaste leuchtet weiß.
- Alle anderen 20 Tasten senden **F13–F24 mit Strg/Alt/Shift**, je Ebene andere Kombinationen
  (79 Kombinationen insgesamt, Tabelle in [docs/tastenbelegung.md](docs/tastenbelegung.md)).
  Was eine Taste tut, legt man unter Windows fest: mit dem MacropadTool oder mit PowerToys.
- Helligkeit: aktive Ebenentaste lange halten, die Helligkeit fährt auf und ab, beim Loslassen wird sie gespeichert.
- Doppelklick auf die aktive Ebenentaste schaltet das Licht aus/an. Bei ausgeschaltetem Licht leuchtet
  das Pad nach einem Ebenenwechsel 10 Sekunden auf.
- Flash-Modus nur mit Bestätigung (siehe unten), damit er nicht aus Versehen ausgelöst wird.
- Windows-Standby oder Bildschirm aus: Das Pad-Licht geht aus.
- **Licht-Modus** (im MacropadTool unter „Licht“, wird im Pad gespeichert und gilt auch ohne Tool):
  - *Immer an*: wie gewohnt.
  - *Aus nach Zeit*: Das Pad geht nach X Sekunden ohne Tastendruck aus; jeder Druck macht es wieder an, die Taste wirkt trotzdem.
  - *Dunkel-Modus*: geht ebenfalls nach X Sekunden aus. Im Dunkeln weckt der erste Druck nur das Licht und die Taste wirkt **nicht**.
    Ausnahme: Die Ebenentasten (oberste Reihe) wechseln sofort die Ebene. So sieht man erst die Ebene und drückt dann die richtige Taste.
- Optional: Ebene 1 als normaler Ziffernblock (im MacropadTool umschaltbar, schaltet NumLock bei Bedarf selbst ein).
- RAW-HID-Befehle, damit das MacropadTool einzelne Tasten färben, blinken lassen, die Helligkeit setzen
  den Musik-Modus anzeigen und den Licht-Modus setzen kann (Liste: [docs/raw-hid.md](docs/raw-hid.md)).

**Firmware (Keymap `mat_standard`)** – ältere Variante mit Ziffernblock, Navigation,
Dokument- und Windows-Funktionen direkt auf den Tasten, ohne F13–F24.

**MacropadTool (Windows, AutoIt)**

- Läuft im Infobereich der Taskleiste und reagiert auf die Macropad-Tasten (ohne Dauerabfrage, praktisch keine CPU-Last).
- Pro Taste ein Programm, eine Datei, einen Ordner, eine Webadresse oder eine ganze **Szene**:
  mehrere Fenster mit Position, Größe, Zustand und Stapelreihenfolge, auch Explorer-Fenster mit mehreren Tabs.
- Szenen lassen sich aus den gerade offenen Fenstern übernehmen. Schon offene Fenster werden nur an ihren Platz
  geschoben statt neu gestartet.
- „Alle Fenster auf Hauptbildschirm“ holt Fenster von abgesteckten Monitoren zurück.
- Farbe jeder Taste und Helligkeit direkt im Tool einstellen; die gewählte Taste blinkt am echten Pad.
- **Musik-Modus:** zeigt den Ton aus dem Lautsprecher als Pegel-Balken auf dem Pad.
- Oberfläche auf Deutsch, Englisch, Spanisch, Italienisch und Französisch (im Tray-Menü umschaltbar).
- Einstellungen exportieren/importieren, Autostart, Protokoll für die Fehlersuche.
- Ausführliche Anleitung: [tool/LIESMICH.txt](tool/LIESMICH.txt).

## Inhalt

| Pfad | Inhalt |
|---|---|
| `firmware/keymaps/mat/` | QMK-Keymap mit F13–F24, Licht-Funktionen und RAW HID (`keymap.c`, `rules.mk`, `config.h`, `factory_mp.c`) |
| `firmware/keymaps/mat_standard/` | ältere Keymap mit Ziffernblock/Navigation |
| `firmware/bin/` | fertig gebaute Firmware (`framework_macropad_mat.uf2`, `framework_macropad_mat_standard.uf2`) |
| `tool/` | MacropadTool: `MacropadTool.au3`, Icons, `hidapi.dll` (64 Bit), `hidapi_x86.dll` (32 Bit) |
| `docs/` | Tastenbelegung, RAW-HID-Befehle und ein Tastentest im Browser (`tastentest.html`) |
| `.github/workflows/build.yml` | baut `MacropadTool.exe` und die Firmware automatisch auf GitHub |

Die fertige **MacropadTool.exe** liegt bei den [Releases](../../releases) (zusammen mit den Firmware-Dateien).

## Voraussetzungen

- Framework Laptop 16 mit **RGB Macropad** (nicht der Ziffernblock-Modul, nicht die Tastatur).
- Windows 10/11 für das MacropadTool. Die Firmware selbst funktioniert mit jedem Betriebssystem.
- Getestet mit Frameworks QMK-Stand **v0.3.1**.

## 1. Firmware aufspielen

> **Nur das Macropad flashen, nie die Tastatur.** Wenn Tastatur und Macropad gleichzeitig im
> Bootloader sind, lassen sich die Laufwerke nicht unterscheiden.

1. Datei bereitlegen: `framework_macropad_mat.uf2` aus `firmware/bin/` oder aus dem neuesten Release.
2. Macropad in den Bootloader bringen:
   - **Mit der Original-Firmware von Framework:** Touchpad nach unten schieben, bis die Beleuchtung
     ausgeht. Auf dem Macropad die **Tasten 1 und 6** gedrückt halten und das Touchpad wieder
     hochschieben (siehe [Framework-Anleitung](https://knowledgebase.frame.work/en_us/keyboard-firmware-update-framework-laptop-16-r1LayV4Age)).
   - **Mit dieser Firmware (`mat`):** Auf Ebene 3 (orange) die rote Taste unten rechts (**BOOT**) drücken.
     Das Pad blinkt rot, oben links und unten links leuchten weiß. Innerhalb von 30 Sekunden diese
     beiden weißen Tasten gleichzeitig drücken. Jede andere Taste oder Warten bricht ab.
3. Es erscheint ein USB-Laufwerk **RPI-RP2**.
4. Beim ersten Wechsel von der Original-Firmware empfohlen: zuerst
   [`erase_flash.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/erase_flash.uf2)
   auf das Laufwerk ziehen. Das Löschen dauert etwas, danach erscheint das Laufwerk **RPI-RP2** von selbst wieder.
   So bleiben keine alten VIA-Einstellungen im Speicher, die die Ebenen überschreiben.
5. `framework_macropad_mat.uf2` auf das Laufwerk **RPI-RP2** ziehen. Das Pad startet neu und leuchtet lila (Ebene 0).
6. Optional: [docs/tastentest.html](docs/tastentest.html) im Browser öffnen und jede Taste prüfen.

### Firmware selbst bauen

Mit [QMK MSYS](https://msys.qmk.fm/) oder unter Linux:

```sh
git clone --recurse-submodules --branch v0.3.1 https://github.com/FrameworkComputer/qmk_firmware.git
cp -r firmware/keymaps/mat qmk_firmware/keyboards/framework/macropad/keymaps/
cd qmk_firmware
make framework/macropad:mat
```

Frameworks eigene Dateien bleiben unverändert: `rules.mk` der Keymap tauscht `factory.c` gegen die
angepasste Kopie `factory_mp.c` aus.

## 2. MacropadTool installieren

1. Beim neuesten [Release](../../releases) `MacropadTool_vX.Y.Z.zip` herunterladen und in einen
   eigenen Ordner entpacken (z. B. `C:\Tools\MacropadTool`). Alle Dateien müssen zusammen in einem Ordner liegen.
2. `MacropadTool.exe` starten. Es erscheint ein Symbol im Infobereich der Taskleiste.
   Solange die exe noch nicht signiert ist, kann Windows SmartScreen warnen („Weitere Informationen“ → „Trotzdem ausführen“).
3. Doppelklick auf das Symbol öffnet die Einstellungen. Taste anklicken, Programm oder Szene festlegen.
4. Im Tray-Menü „Mit Windows starten“ anhaken, wenn das Tool automatisch starten soll.

**Alternativ als Skript:** [AutoIt](https://www.autoitscript.com) 3.3.16 installieren und
`tool/MacropadTool.au3` starten (die DLLs und Icons müssen daneben liegen).

**PowerToys statt MacropadTool:** Die Tasten senden normale Tastenkombinationen. Man kann sie auch im
PowerToys Keyboard Manager belegen ([docs/tastenbelegung.md](docs/tastenbelegung.md)), aber nicht beides
gleichzeitig für dieselben Tasten.

Die Einstellungen liegen in `%APPDATA%\MacropadTool\MacropadTool.ini`.

### exe selbst bauen

Der GitHub-Actions-Workflow baut die exe bei jedem Push auf einem Windows-Rechner
(Aut2Exe, 64 Bit, **ohne UPX**). Lokal geht es genauso:

```bat
Aut2exe_x64.exe /in MacropadTool.au3 /out MacropadTool.exe /x64 /nopack /gui
```

Symbol und Versionsangaben stehen als `#pragma compile` im Skript.

## 3. Zurück zur Original-Firmware von Framework

**Weg A – Windows-Updater von Framework (am einfachsten)**

1. Beim [Framework-QMK-Release v0.3.1](https://github.com/FrameworkComputer/qmk_firmware/releases/tag/v0.3.1)
   (oder neuer) das Windows-Updater-Paket (`framework16_keyboards_windows_updater_v0.3.1.zip`) herunterladen und entpacken.
2. Das Programm für das **Macropad** ausführen und den Anweisungen folgen.

**Weg B – per UF2-Datei**

1. Herunterladen:
   - [`erase_flash.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/erase_flash.uf2)
   - [`framework_macropad_default_v0.3.1.uf2`](https://github.com/FrameworkComputer/qmk_firmware/releases/download/v0.3.1/framework_macropad_default_v0.3.1.uf2)
     (SHA256 laut Framework: `f11a214a1469b985bff9d2523dcb025ecb1ea08578d170ab636a3caa3254a5f2`)
2. Macropad in den Bootloader bringen: mit dieser Firmware über **BOOT** auf Ebene 3 (siehe oben),
   sonst Touchpad herunterschieben, Tasten 1 und 6 halten, Touchpad hochschieben.
3. `erase_flash.uf2` auf **RPI-RP2** ziehen. Das löscht Firmware und gespeicherte Farben/Helligkeit.
   Warten, bis **RPI-RP2** wieder erscheint.
4. `framework_macropad_default_v0.3.1.uf2` auf **RPI-RP2** ziehen. Das Pad startet mit der Original-Firmware.

Danach das MacropadTool beenden, im Tray-Menü vorher „Mit Windows starten“ abhaken
und bei Bedarf den Ordner `%APPDATA%\MacropadTool` löschen.

Weitere Infos: [Keyboard Firmware Update (Framework Laptop 16)](https://knowledgebase.frame.work/en_us/keyboard-firmware-update-framework-laptop-16-r1LayV4Age).

## Haftungsausschluss

Dieses Projekt ist ein privates Hobbyprojekt und steht in keiner Verbindung zu Framework Computer Inc.
„Framework“ ist eine Marke ihres Inhabers.

Die Software wird **ohne jede Gewährleistung** bereitgestellt, so wie sie ist. Das Flashen einer
fremden Firmware geschieht auf eigenes Risiko. Es kann dazu führen, dass das Macropad nicht mehr wie
erwartet funktioniert, und es kann Garantie- oder Gewährleistungsansprüche gegenüber dem Hersteller
beeinträchtigen. Der Autor haftet nicht für Schäden an Hardware, Software oder Daten, Datenverlust oder
sonstige Folgen, die aus der Nutzung entstehen, soweit gesetzlich zulässig.
Im Zweifel lässt sich die Original-Firmware jederzeit wie in Abschnitt 3 beschrieben wieder aufspielen.

## Lizenz

- Firmware (`firmware/`): **GPL-2.0-or-later**, wie QMK und Frameworks QMK-Fork.
- MacropadTool und Dokumentation (`tool/`, `docs/`): **MIT**.
- hidapi-DLLs: eigene Lizenz von [libusb/hidapi](https://github.com/libusb/hidapi), siehe `tool/third_party/hidapi/`.

Details in [LICENSE.md](LICENSE.md).

## Danke

- **Roland Huber**: Seine Beiträge haben mich auf die Idee gebracht und mir beim Umsetzen geholfen –
  das Video [„Framework 16 with Modified Macro Pad“](https://www.youtube.com/watch?v=_tV2mSwzBRE),
  seine Keymap und die 3D-Tastenaufsätze im Forenthema
  [Custom QMK firmware for Macropad](https://community.frame.work/t/custom-qmk-firmware-for-macropad/51466).
  Vielen Dank dafür!
- [Framework Computer](https://github.com/FrameworkComputer/qmk_firmware) und [QMK](https://qmk.fm)
- [libusb/hidapi](https://github.com/libusb/hidapi)
- [AutoIt](https://www.autoitscript.com)
