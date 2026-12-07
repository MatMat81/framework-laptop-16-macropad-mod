# RAW-HID-Befehle / RAW HID commands

Die Firmware `mat` nimmt über die RAW-HID-Schnittstelle des Macropads
(VID `0x32AC`, PID `0x0013`, Usage Page `0xFF60`, Usage `0x61`) eigene Befehle an.
Byte 0 ist der Befehl, danach folgen die Parameter. Das MacropadTool nutzt diese Befehle.

The `mat` firmware accepts its own commands on the macropad's RAW HID interface
(VID `0x32AC`, PID `0x0013`, usage page `0xFF60`, usage `0x61`). Byte 0 is the command, followed by its parameters.

| Befehl | Parameter | Bedeutung / Meaning |
|---|---|---|
| `F0` | `l k` | Vorschau: Taste `k` (0–19) der Ebene `l` blinkt 5 s / preview: key blinks for 5 s |
| `F1` | – | Vorschau beenden / stop preview |
| `F2` | `v s` | Helligkeit 0–255 setzen, `s=1` speichern / set brightness, `s=1` saves |
| `F3` | `l k m r g b` | Farbe einer Taste setzen (`m`: 0 Ebenenfarbe, 1 eigene Farbe, 2 aus), noch nicht gespeichert / set one key's color (not saved yet) |
| `F4` | – | Farben dauerhaft speichern / save colors to EEPROM |
| `F5` | `l m r g b` | alle 20 Tasten einer Ebene setzen / set all 20 keys of a layer |
| `F6` | `s` | `s=1`: PC schläft / Bildschirm aus → Licht aus, `s=0`: wie vorher / host asleep → lights off |
| `F7` | `a b c d t h` | Musik-Modus: Pegel 0–255 der 4 Spalten, `t=1` Beat, `h` Farbton / music mode levels, beat, hue |
| `F8` | `m` | `m=1`: Ebene 1 ist Ziffernblock (gespeichert), `m=0`: F-Tasten / layer 1 as numpad |
| `F9` | `m t` | Licht-Modus `m`: 0 immer an, 1 aus nach Zeit, 2 Dunkel-Modus; `t` = Zeit in 5-s-Schritten (gespeichert) / light mode: 0 always on, 1 off after time, 2 dark mode; `t` in 5 s steps (saved) |
