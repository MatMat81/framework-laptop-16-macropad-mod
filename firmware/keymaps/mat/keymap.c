// Copyright 2022 Framework Computer
// SPDX-License-Identifier: GPL-2.0-or-later
//
// Framework Laptop 16 RGB Macropad - 4 Ebenen mit eigenen Farben
// (im Stil von Roland Hubers "Modified Macro Pad").
//
// Oberste Reihe auf JEDER Ebene: Ebene 0 | Ebene 1 | Ebene 2 | Ebene 3
// Die Taste der aktiven Ebene leuchtet weiss, die anderen in der Farbe
// ihrer Ebene. Alle übrigen Tasten leuchten in der Farbe der aktiven Ebene.
//
//   Ebene 0  lila    Ebene 1  grün    Ebene 2  blau    Ebene 3  orange
//   Alle Tasten senden F13-F24 (+Strg/Alt/Shift), Belegung in PowerToys.
//
// HELLIGKEIT:
//   Die weiss leuchtende Taste der aktiven Ebene (oberste Reihe) lange
//   gedrueckt halten (ab 0,8 Sekunden). Geht auch direkt beim Ebenenwechsel. Die Helligkeit faehrt dann langsam
//   herunter bis fast aus und wieder hoch, immer im Wechsel. Beim Loslassen
//   wird die aktuelle Helligkeit uebernommen und dauerhaft gespeichert.
//   Wird die Taste laenger als 1 Minute gehalten (z.B. etwas liegt drauf),
//   bricht die Rampe ab und die alte Helligkeit bleibt.
//   DOPPELKLICK auf dieselbe Taste schaltet die Beleuchtung aus bzw. wieder an.
//   Bei ausgeschaltetem Licht leuchtet das Pad nach jedem Druck auf eine
//   Ebenen-Taste 10 Sekunden lang auf.
//
// FLASH-MODUS (Sicherung gegen versehentliches Auslösen):
//   1. Auf Ebene 3 die rote Taste unten rechts (BOOT) drücken.
//      Das ganze Pad blinkt rot, nur oben links und unten links leuchten weiss.
//   2. Innerhalb von 30 Sekunden diese beiden weissen Tasten
//      (oben links + unten links) gleichzeitig drücken -> Flash-Modus.
//   Jede andere Taste oder 30 Sekunden warten bricht ab, ohne dass
//   ein Tastendruck an den PC geht.

#include QMK_KEYBOARD_H
#include "factory.h"

enum my_keycodes {
    BOOT_ARM = SAFE_RANGE, // schaltet den Flash-Modus nur "scharf"
};

enum my_layers {
    L_NUM = 0,
    L_NAV,
    L_DOC,
    L_WIN,
    L_FACTORY, // wird nur vom Framework-Werkstest benutzt
};


const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {
    // Alle Tasten (ausser oberste Reihe) senden F13-F24 mit je nach Ebene
    // anderen Zusatztasten. Was sie tun, legst du in Windows fest
    // (PowerToys Keyboard Manager). Pro Ebene:
    //   Reihe 2-4 (12 Tasten): F13..F24 mit Zusatz A
    //   Reihe 5-6 ( 8 Tasten): F13..F20 mit Zusatz B
    //   Ebene 0: A = Shift          B = Strg+Shift
    //   Ebene 1: A = Strg           B = keine (nur F13-F20)
    //   Ebene 2: A = Alt            B = Alt+Shift
    //   Ebene 3: A = Strg+Alt       B = Strg+Alt+Shift  (letzte Taste = BOOT)
    /* Ebene 0 */
    [L_NUM] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        S(KC_F13), S(KC_F14), S(KC_F15), S(KC_F16),
        S(KC_F17), S(KC_F18), S(KC_F19), S(KC_F20),
        S(KC_F21), S(KC_F22), S(KC_F23), S(KC_F24),
        C(S(KC_F13)), C(S(KC_F14)), C(S(KC_F15)), C(S(KC_F16)),
        C(S(KC_F17)), C(S(KC_F18)), C(S(KC_F19)), C(S(KC_F20))
    ),
    /* Ebene 1 */
    [L_NAV] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        C(KC_F13), C(KC_F14), C(KC_F15), C(KC_F16),
        C(KC_F17), C(KC_F18), C(KC_F19), C(KC_F20),
        C(KC_F21), C(KC_F22), C(KC_F23), C(KC_F24),
        KC_F13, KC_F14, KC_F15, KC_F16,
        KC_F17, KC_F18, KC_F19, KC_F20
    ),
    /* Ebene 2 */
    [L_DOC] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        A(KC_F13), A(KC_F14), A(KC_F15), A(KC_F16),
        A(KC_F17), A(KC_F18), A(KC_F19), A(KC_F20),
        A(KC_F21), A(KC_F22), A(KC_F23), A(KC_F24),
        A(S(KC_F13)), A(S(KC_F14)), A(S(KC_F15)), A(S(KC_F16)),
        A(S(KC_F17)), A(S(KC_F18)), A(S(KC_F19)), A(S(KC_F20))
    ),
    /* Ebene 3 */
    [L_WIN] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        C(A(KC_F13)), C(A(KC_F14)), C(A(KC_F15)), C(A(KC_F16)),
        C(A(KC_F17)), C(A(KC_F18)), C(A(KC_F19)), C(A(KC_F20)),
        C(A(KC_F21)), C(A(KC_F22)), C(A(KC_F23)), C(A(KC_F24)),
        C(A(S(KC_F13))), C(A(S(KC_F14))), C(A(S(KC_F15))), C(A(S(KC_F16))),
        C(A(S(KC_F17))), C(A(S(KC_F18))), C(A(S(KC_F19))), BOOT_ARM
    ),
    /* Werkstest von Framework (A bis X), nicht über Tasten erreichbar */
    [L_FACTORY] = LAYOUT(
        KC_A,    KC_B,    KC_C,    KC_D,
        KC_E,    KC_F,    KC_G,    KC_H,
        KC_I,    KC_J,    KC_K,    KC_L,
        KC_M,    KC_N,    KC_O,    KC_P,
        KC_Q,    KC_R,    KC_S,    KC_T,
        KC_U,    KC_V,    KC_W,    KC_X
    ),
};

// Farbe pro Ebene (R, G, B). Hier kannst du die Farben ändern.
static const uint8_t layer_colors[4][3] = {
    [L_NUM] = {150,   0, 255}, // lila
    [L_NAV] = {  0, 255,  60}, // grün
    [L_DOC] = {  0, 110, 255}, // blau
    [L_WIN] = {255, 120,   0}, // orange
};

// ---- Flash-Modus: BOOT druecken, dann binnen 30 s bestaetigen ----
// Bestaetigungs-Tasten laut keyboards/framework/macropad/macropad.h:
//   oben links  = H1  -> Zeile 2, Spalte 1
//   unten links = K99 -> Zeile 1, Spalte 0
#define BOOT_CONFIRM_MS 30000
static bool     boot_armed = false;
static uint16_t boot_timer = 0;
static bool     confirm_top = false;
static bool     confirm_bottom = false;

static bool is_confirm_top(keypos_t k)    { return k.row == 2 && k.col == 1; }
static bool is_confirm_bottom(keypos_t k) { return k.row == 1 && k.col == 0; }

static bool boot_led_forced = false; // Licht war aus und wurde fuers Blinken angemacht

static void boot_disarm(void) {
    boot_armed = confirm_top = confirm_bottom = false;
    if (boot_led_forced) {
        rgb_matrix_disable_noeeprom();
        boot_led_forced = false;
    }
}

// ---- Helligkeit per Langdruck ----
#define DIM_HOLD_MS    800    // ab wann Langdruck
#define DIM_TIMEOUT_MS 60000  // Sicherung: nach 1 Minute abbrechen
#define DIM_MIN        8      // dunkelste Stufe (nicht ganz aus)
#define DIM_SPEED_MS   12     // ms pro Helligkeitsstufe (~3 s von hell bis dunkel)
static bool     dim_holding = false;  // aktive Ebenen-Taste gedrueckt
static bool     dim_ramping = false;  // Rampe laeuft
static bool     dim_aborted = false;  // Timeout erreicht
static uint16_t dim_timer   = 0;
static uint8_t  dim_start_val = 0;
// Doppelklick = Licht aus/an
#define TAP_MAX_MS     350    // so kurz muss ein "Klick" sein
#define DOUBLE_TAP_MS  500    // max. Abstand zwischen den beiden Klicks
static bool     tap_count_pending = false;
static uint16_t last_tap_time = 0;
static uint8_t  last_tap_target = 0;
static bool     swallow_release = false;
// Licht aus: Ebenen-Taste laesst das Pad 10 s aufleuchten
#define WAKE_LIGHT_MS  10000
static bool     temp_lit = false;
static uint16_t temp_timer = 0;

static bool lights_logically_on(void) {
    return rgb_matrix_is_enabled() && !temp_lit;
}

static void wake_light(void) {
    if (!rgb_matrix_is_enabled() || temp_lit) {
        if (!rgb_matrix_is_enabled()) rgb_matrix_enable_noeeprom();
        temp_lit = true;
        temp_timer = timer_read();
    }
}

// PC schlaeft / Bildschirm aus (vom MacropadTool gemeldet, Befehl F6):
// Licht aus, ohne die gespeicherte Einstellung zu aendern.
static void music_stop(void);
static bool host_sleep = false;
static bool host_sleep_restore = false;

static void host_sleep_set(bool sleep) {
    if (sleep && !host_sleep) {
        music_stop();
        host_sleep_restore = lights_logically_on();
        temp_lit = false;
        rgb_matrix_disable_noeeprom();
        host_sleep = true;
    } else if (!sleep && host_sleep) {
        host_sleep = false;
        if (host_sleep_restore) rgb_matrix_enable_noeeprom();
    }
}

// Aufwachen nach USB-Standby: Licht wie vorher
void suspend_wakeup_init_user(void) {
    host_sleep_set(false);
}

static void dim_set(uint8_t val, bool save) {
    if (save) {
        rgb_matrix_sethsv(rgb_matrix_get_hue(), rgb_matrix_get_sat(), val);
    } else {
        rgb_matrix_sethsv_noeeprom(rgb_matrix_get_hue(), rgb_matrix_get_sat(), val);
    }
}

static void dim_scan(void) {
    if (!dim_holding || dim_aborted) {
        return;
    }
    uint16_t elapsed = timer_elapsed(dim_timer);
    if (elapsed >= DIM_TIMEOUT_MS) {
        dim_aborted = true;
        if (dim_ramping) {
            dim_set(dim_start_val, false); // alte Helligkeit zurueck
        }
        dim_ramping = false;
        return;
    }
    if (elapsed < DIM_HOLD_MS) {
        return;
    }
    dim_ramping = true;
    // Dreieck: von der aktuellen Helligkeit erst runter bis DIM_MIN,
    // dann hoch bis 255, dann wieder runter ...
    uint16_t range = 255 - DIM_MIN;
    uint32_t pos = (uint32_t)(elapsed - DIM_HOLD_MS) / DIM_SPEED_MS + (255 - dim_start_val);
    uint16_t x = pos % (2 * range);
    uint8_t val = (x < range) ? (255 - x) : (DIM_MIN + (x - range));
    dim_set(val, false);
}

// ---- Musik-Modus: das MacropadTool schickt ~30x pro Sekunde 4 Pegel (Befehl F7) ----
#define MUSIC_TIMEOUT_MS 600   // kommt nichts mehr, zeigt das Pad wieder normal an
static bool     music_active = false;
static bool     music_forced = false; // Licht war aus und wurde fuer die Musik angemacht
static uint16_t music_timer = 0;
static uint8_t  music_level[4] = {0, 0, 0, 0};
static uint8_t  music_peak[4] = {0, 0, 0, 0};    // Spitzenwert-Punkt je Spalte
static uint16_t music_peak_t[4] = {0, 0, 0, 0};
static uint8_t  music_hue = 0;                   // Grundfarbe, wandert und springt beim Beat
static uint16_t music_beat_t = 0;
static bool     music_beat_seen = false;
#define MUSIC_BEAT_MS 220   // so lange leuchtet ein Beat nach
#define MUSIC_PEAK_HOLD 350 // Spitzen-Punkt bleibt kurz stehen, faellt dann

// aktueller Spitzenwert einer Spalte (haelt kurz, faellt dann ~1 Stufe pro 3 ms)
static uint8_t music_peak_now(uint8_t c) {
    uint16_t e = timer_elapsed(music_peak_t[c]);
    if (e <= MUSIC_PEAK_HOLD) return music_peak[c];
    uint16_t d = (e - MUSIC_PEAK_HOLD) / 3;
    return d >= music_peak[c] ? 0 : music_peak[c] - d;
}

// Beat-Nachleuchten 255 -> 0
static uint8_t music_beat_now(void) {
    if (!music_beat_seen) return 0;
    uint16_t e = timer_elapsed(music_beat_t);
    if (e >= MUSIC_BEAT_MS) return 0;
    return 255 - (uint32_t)e * 255 / MUSIC_BEAT_MS;
}

static void music_stop(void) {
    music_active = false;
    if (music_forced) {
        music_forced = false;
        rgb_matrix_disable_noeeprom();
    }
}

// ---- Licht-Modus (im MacropadTool einstellbar, Befehl F9, gespeichert) ----
//   0 = Licht dauernd an
//   1 = Licht geht nach x Sekunden ohne Tastendruck aus, Tasten funktionieren immer
//   2 = Dunkel-Modus: wie 1, aber solange das Pad dunkel ist, weckt der erste
//       Druck nur das Licht (Taste wird nicht gesendet). Ebenen-Tasten wechseln
//       die Ebene und wecken das Licht; danach sind die Tasten aktiv.
static bool     idle_dark = false;
static uint32_t idle_timer = 0;
static uint32_t idle_swallow = 0; // Tasten, deren Loslassen verschluckt wird
static uint8_t  light_mode(void);
static uint32_t light_timeout_ms(void);

static void idle_activity(void) {
    idle_dark  = false;
    idle_timer = timer_read32();
}

void matrix_scan_user(void) {
    dim_scan();
    if (light_mode() != 0 && !idle_dark && !boot_armed &&
        timer_elapsed32(idle_timer) >= light_timeout_ms()) {
        idle_dark = true;
    }
    if (music_active && timer_elapsed(music_timer) >= MUSIC_TIMEOUT_MS) {
        music_stop();
    }
    if (temp_lit && !boot_armed && timer_elapsed(temp_timer) >= WAKE_LIGHT_MS) {
        temp_lit = false;
        rgb_matrix_disable_noeeprom(); // wieder dunkel
    }
    if (boot_armed && timer_elapsed(boot_timer) >= BOOT_CONFIRM_MS) {
        boot_disarm(); // 30 Sekunden ohne Bestaetigung -> abbrechen
    }
}

// Laeuft vor allem anderen; "false" heisst: Taste wird verschluckt.
// ---- Ebene 1 als normaler Ziffernblock (umschaltbar im MacropadTool, Befehl F8) ----
// Wird dauerhaft mit den Tastenfarben gespeichert (user_colors.flags[0]).
static const uint16_t numpad_keys[20] = {
    KC_BSPC, KC_PSLS, KC_PAST, KC_PMNS,
    KC_P7,   KC_P8,   KC_P9,   KC_PPLS,
    KC_P4,   KC_P5,   KC_P6,   KC_PPLS,
    KC_P1,   KC_P2,   KC_P3,   KC_PENT,
    KC_P0,   KC_P0,   KC_PDOT, KC_PENT,
};
static uint32_t numpad_down = 0; // welche Tasten gerade als Ziffernblock gedrueckt sind
static bool numpad_on(void);
static void numpad_set(bool on);

static int8_t key_index_of(uint8_t row, uint8_t col);

bool pre_process_record_user(uint16_t keycode, keyrecord_t *record) {
    keypos_t k = record->event.key;
    bool pressed = record->event.pressed;

    if (pressed && host_sleep) {
        host_sleep_set(false); // Tastendruck am Pad: Licht wieder wie vorher
    }

    // Licht-Modus: dunkles Pad zuerst wecken
    {
        uint8_t bit = k.row * MATRIX_COLS + k.col;
        if (pressed) {
            bool was_dark = idle_dark;
            idle_activity();
            if (was_dark && light_mode() == 2 && lights_logically_on() && !boot_armed &&
                !IS_QK_TO(keycode) && bit < 32) {
                idle_swallow |= (1UL << bit); // nur aufwecken, nichts senden
                return false;
            }
        } else if (bit < 32 && (idle_swallow & (1UL << bit))) {
            idle_swallow &= ~(1UL << bit);
            return false;
        }
    }

    if (keycode == BOOT_ARM) {
        if (pressed) {
            boot_armed = true;
            confirm_top = confirm_bottom = false;
            boot_timer = timer_read();
            if (!rgb_matrix_is_enabled()) { // Warnblinken auch bei ausgeschaltetem Licht
                rgb_matrix_enable_noeeprom();
                boot_led_forced = true;
            }
        }
        return false;
    }

    // Ziffernblock auf Ebene 1: Taste selbst senden statt Strg+F13 usw.
    {
        int8_t ki = key_index_of(k.row, k.col);
        if (ki >= 0) {
            if (record->event.pressed) {
                if (!boot_armed && numpad_on() && get_highest_layer(layer_state) == L_NAV) {
                    // Ziffern brauchen NumLock, sonst sendet Windows z.B. Pos1 statt 7:
                    // NumLock bei Bedarf automatisch einschalten
                    uint16_t kc = numpad_keys[ki];
                    if (kc >= KC_P1 && kc <= KC_PDOT && !host_keyboard_led_state().num_lock) {
                        tap_code(KC_NUM);
                        wait_ms(10);
                    }
                    register_code(kc);
                    numpad_down |= (1UL << ki);
                    return false;
                }
            } else if (numpad_down & (1UL << ki)) {
                unregister_code(numpad_keys[ki]);
                numpad_down &= ~(1UL << ki);
                return false;
            }
        }
    }

    if (!boot_armed) {
        // Oberste Reihe (Ebenen-Tasten) komplett selbst behandeln:
        //   Druck        -> Ebene wechseln (falls noetig), Licht kurz an
        //   lang halten  -> Helligkeit (Rampe), Loslassen speichert
        //   Doppelklick  -> Licht aus/an
        if (IS_QK_TO(keycode)) {
            uint8_t target = QK_TO_GET_LAYER(keycode);
            if (pressed) {
                if (tap_count_pending && target == last_tap_target &&
                    timer_elapsed(last_tap_time) < DOUBLE_TAP_MS) {
                    tap_count_pending = false;
                    if (lights_logically_on()) {
                        rgb_matrix_disable(); // Licht aus (gespeichert)
                    } else {
                        temp_lit = false;
                        rgb_matrix_enable();  // Licht dauerhaft an (gespeichert)
                    }
                    dim_holding = false;
                    swallow_release = true;
                    return false;
                }
                wake_light();
                if (get_highest_layer(layer_state) != target) {
                    layer_move(target);
                }
                dim_holding = lights_logically_on(); // Dimmen nur bei Licht an
                dim_ramping = dim_aborted = false;
                dim_timer = timer_read();
                dim_start_val = rgb_matrix_get_val();
            } else {
                if (swallow_release) {
                    swallow_release = false;
                } else if (dim_ramping && !dim_aborted) {
                    dim_set(rgb_matrix_get_val(), true); // speichern
                    tap_count_pending = false;
                } else if (timer_elapsed(dim_timer) < TAP_MAX_MS) {
                    tap_count_pending = true; // kurzes Tippen merken
                    last_tap_target = target;
                    last_tap_time = timer_read();
                } else {
                    tap_count_pending = false;
                }
                dim_holding = dim_ramping = dim_aborted = false;
            }
            return false;
        }
        return true;
    }

    if (is_confirm_top(k) || is_confirm_bottom(k)) {
        if (is_confirm_top(k)) confirm_top = pressed;
        else                   confirm_bottom = pressed;
        if (confirm_top && confirm_bottom) {
            reset_keyboard(); // startet das Pad im Flash-Modus (RPI-RP2)
        }
        return false;
    }

    if (pressed) {
        boot_disarm(); // falsche Taste -> abbrechen, nichts senden
        return false;
    }
    return true; // Loslassen anderer Tasten normal durchlassen
}

// Helligkeit an die normale RGB-Helligkeit (Fn-Tasten/VIA) anpassen
static uint8_t scale(uint8_t c) {
    return (uint16_t)c * rgb_matrix_get_val() / 255;
}

// ---- Tasten-Vorschau vom PC (MacropadTool, RAW HID) ----
// Die gewaehlte Taste blinkt weiss, das Pad zeigt dabei die Farben dieser
// Ebene (die aktive Ebene bleibt gleich).
// Taste 0..19 = Reihen 2-6 von links oben; Matrix-Positionen laut macropad.h.
static const uint8_t preview_pos[20][2] = {
    {0, 0}, {0, 4}, {1, 1}, {1, 6},
    {0, 1}, {0, 5}, {1, 2}, {2, 5},
    {0, 2}, {0, 6}, {1, 3}, {1, 7},
    {0, 3}, {0, 7}, {1, 4}, {2, 6},
    {1, 0}, {2, 7}, {1, 5}, {2, 0},
};
static bool     preview_active = false;
static uint8_t  preview_layer  = 0;
static uint8_t  preview_key    = 0;
static uint16_t preview_ms     = 0;
static uint16_t preview_timer  = 0;

// ---- Eigene Tastenfarben (im Pad gespeichert) ----
// pro Ebene und Taste: Modus (0 = Ebenenfarbe, 1 = eigene Farbe, 2 = aus), R, G, B
typedef struct {
    uint8_t key[4][20][4];
    uint8_t flags[4]; // flags[0] == 0xA5: Ebene 1 ist Ziffernblock (Magic, damit alte Daten "aus" bedeuten)
} user_colors_t;
_Static_assert(sizeof(user_colors_t) == EECONFIG_USER_DATA_SIZE, "EECONFIG_USER_DATA_SIZE passt nicht");
static user_colors_t user_colors;
static bool          user_colors_loaded = false;

static void user_colors_load(void) {
    if (user_colors_loaded) return;
    if (!eeconfig_is_user_datablock_valid()) {
        eeconfig_init_user_datablock(); // alles 0 = Ebenenfarben
    }
    eeconfig_read_user_datablock(&user_colors);
    user_colors_loaded = true;
}

static uint8_t light_mode(void) {
    user_colors_load();
    uint8_t m = user_colors.flags[1];
    return m <= 2 ? m : 0;
}

static uint32_t light_timeout_ms(void) {
    user_colors_load();
    uint8_t t = user_colors.flags[2]; // in 5-Sekunden-Schritten
    if (t == 0 || t == 0xFF) t = 6;   // Standard 30 s
    return (uint32_t)t * 5000;
}

static bool numpad_on(void) {
    user_colors_load();
    return user_colors.flags[0] == 0xA5;
}

static void numpad_set(bool on) {
    if (on == numpad_on()) return;
    user_colors.flags[0] = on ? 0xA5 : 0;
    eeconfig_update_user_datablock(&user_colors);
}

// ---- RAW-HID-Befehle vom MacropadTool (Byte 0 = Befehl) ----
//   F0 l k        Vorschau: Taste k (0..19) der Ebene l blinkt 5 s
//   F1            Vorschau beenden
//   F2 v s        Helligkeit 0..255 setzen (s=1: speichern)
//   F3 l k m r g b  Farbe einer Taste setzen (m = Modus, s.o.), noch nicht gespeichert
//   F4            Farben dauerhaft speichern
//   F5 l m r g b  alle 20 Tasten einer Ebene auf einmal setzen
//   F7 a b c d t h  Musik-Modus: Pegel 0..255 der 4 Spalten, t=1 Beat, h = Farbton
//   F9 m t        Licht-Modus m (0 dauernd, 1 nach Zeit aus, 2 Dunkel-Modus), t = Zeit in 5-s-Schritten
//   F8 m          m=1: Ebene 1 ist ein normaler Ziffernblock (gespeichert), m=0: F-Tasten
//   F6 s          s=1: PC schlaeft/Bildschirm aus -> Licht aus, s=0: wieder wie vorher
#define PREVIEW_MS 5000
bool raw_hid_receive_mp(uint8_t *data, uint8_t length) {
    if (length < 8 || data[0] < 0xF0 || data[0] > 0xF9) {
        return false; // nicht unser Befehl: Framework kuemmert sich
    }
    user_colors_load();
    if (data[0] == 0xF0 || data[0] == 0xF2 || data[0] == 0xF3 || data[0] == 0xF5) {
        idle_activity(); // beim Einstellen im Tool soll das Pad sichtbar sein
    }
    switch (data[0]) {
        case 0xF0:
            if (data[1] <= L_WIN && data[2] < 20) {
                preview_layer  = data[1];
                preview_key    = data[2];
                preview_ms     = PREVIEW_MS;
                preview_timer  = timer_read();
                preview_active = true;
                wake_light(); // auch bei ausgeschaltetem Licht sichtbar
            }
            break;
        case 0xF1:
            preview_active = false;
            break;
        case 0xF2:
            // data[2] = 1: speichern (beim Loslassen des Reglers), 0: nur live
            dim_set(data[1] < DIM_MIN ? DIM_MIN : data[1], data[2] != 0);
            wake_light();
            break;
        case 0xF3:
            if (data[1] <= L_WIN && data[2] < 20 && data[3] <= 2) {
                user_colors.key[data[1]][data[2]][0] = data[3];
                user_colors.key[data[1]][data[2]][1] = data[4];
                user_colors.key[data[1]][data[2]][2] = data[5];
                user_colors.key[data[1]][data[2]][3] = data[6];
            }
            break;
        case 0xF4:
            eeconfig_update_user_datablock(&user_colors);
            break;
        case 0xF9:
            if (data[1] <= 2) {
                user_colors.flags[1] = data[1];
                user_colors.flags[2] = data[2] ? data[2] : 6;
                eeconfig_update_user_datablock(&user_colors);
                idle_activity();
            }
            break;
        case 0xF8:
            numpad_set(data[1] != 0);
            break;
        case 0xF7:
            if (host_sleep || boot_armed) break;
            for (uint8_t c = 0; c < 4; c++) {
                music_level[c] = data[1 + c];
                if (music_level[c] >= music_peak_now(c)) {
                    music_peak[c]   = music_level[c];
                    music_peak_t[c] = timer_read();
                }
            }
            if (data[5]) { // Beat
                music_beat_t    = timer_read();
                music_beat_seen = true;
            }
            music_hue   = data[6];
            music_timer = timer_read();
            if (!music_active) {
                music_active = true;
                if (!rgb_matrix_is_enabled()) {
                    rgb_matrix_enable_noeeprom();
                    music_forced = true;
                }
            }
            break;
        case 0xF6:
            host_sleep_set(data[1] != 0);
            break;
        case 0xF5:
            if (data[1] <= L_WIN && data[2] <= 2) {
                for (uint8_t k = 0; k < 20; k++) {
                    user_colors.key[data[1]][k][0] = data[2];
                    user_colors.key[data[1]][k][1] = data[3];
                    user_colors.key[data[1]][k][2] = data[4];
                    user_colors.key[data[1]][k][3] = data[5];
                }
            }
            break;
    }
    return true;
}

// Index 0..19 (Reihen 2-6) zu einer Matrix-Position finden
static int8_t key_index_of(uint8_t row, uint8_t col) {
    for (uint8_t i = 0; i < 20; i++) {
        if (preview_pos[i][0] == row && preview_pos[i][1] == col) return i;
    }
    return -1;
}

bool rgb_matrix_indicators_user(void) {
    uint8_t layer = get_highest_layer(layer_state);
    user_colors_load();
    if (preview_active && timer_elapsed(preview_timer) >= preview_ms) {
        preview_active = false;
    }
    if (preview_active && !boot_armed) {
        layer = preview_layer;
    }
    if (idle_dark && !boot_armed && !preview_active && !music_active) {
        rgb_matrix_set_color_all(0, 0, 0); // Licht-Modus: Pad schlaeft
        return false;
    }

    if (boot_armed) {
        // scharf geschaltet: alles blinkt rot, Bestaetigungs-Tasten weiss
        bool on = (timer_read() / 300) % 2;
        for (uint8_t row = 0; row < MATRIX_ROWS; row++) {
            for (uint8_t col = 0; col < MATRIX_COLS; col++) {
                uint8_t led = g_led_config.matrix_co[row][col];
                if (led == NO_LED) continue;
                keypos_t k = {.row = row, .col = col};
                if (is_confirm_top(k) || is_confirm_bottom(k)) {
                    rgb_matrix_set_color(led, scale(255), scale(255), scale(255));
                } else {
                    rgb_matrix_set_color(led, on ? scale(255) : 0, 0, 0);
                }
            }
        }
        return false;
    }

    if (layer > L_WIN) {
        return true; // Werkstest: Standard-Effekt lassen
    }

    for (uint8_t row = 0; row < MATRIX_ROWS; row++) {
        for (uint8_t col = 0; col < MATRIX_COLS; col++) {
            uint8_t led = g_led_config.matrix_co[row][col];
            if (led == NO_LED) {
                continue;
            }
            uint16_t kc = keymap_key_to_keycode(layer, (keypos_t){.row = row, .col = col});
            uint8_t r, g, b;

            if (IS_QK_TO(kc)) {
                uint8_t target = QK_TO_GET_LAYER(kc);
                if (target == layer) {
                    r = g = b = 255; // aktive Ebene: weiss
                } else if (target <= L_WIN) {
                    // andere Ebenen: gedimmt in ihrer eigenen Farbe
                    r = layer_colors[target][0] / 4;
                    g = layer_colors[target][1] / 4;
                    b = layer_colors[target][2] / 4;
                } else {
                    r = g = b = 0;
                }
            } else if (kc == BOOT_ARM) {
                r = 255; g = 0; b = 0; // BOOT-Taste: rot
            } else if (kc == KC_NO) {
                r = g = b = 0;
            } else {
                r = layer_colors[layer][0];
                g = layer_colors[layer][1];
                b = layer_colors[layer][2];
                int8_t ki = key_index_of(row, col);
                if (ki >= 0 && layer == L_NAV && numpad_on()) {
                    // Ziffernblock aktiv: Ziffern gruen, Rechenzeichen/Enter/Ruecktaste weiss
                    uint16_t nk = numpad_keys[ki];
                    if (!(nk >= KC_P1 && nk <= KC_P0)) {
                        r = g = b = 200;
                    }
                } else if (ki >= 0) {
                    uint8_t *uc = user_colors.key[layer][ki];
                    if (uc[0] == 1) {        // eigene Farbe
                        r = uc[1]; g = uc[2]; b = uc[3];
                    } else if (uc[0] == 2) { // Taste dunkel
                        r = g = b = 0;
                    }
                }
            }
            rgb_matrix_set_color(led, scale(r), scale(g), scale(b));
        }
    }
    if (music_active && !boot_armed) {
        // 5 Reihen x 4 Spalten als Pegel-Balken. Farbe: Verlauf ab music_hue
        // (unten -> oben), Spitzen-Punkt weiss, beim Beat blitzt alles kurz auf.
        uint8_t beat = music_beat_now();
        for (uint8_t k = 0; k < 20; k++) {
            uint8_t led = g_led_config.matrix_co[preview_pos[k][0]][preview_pos[k][1]];
            if (led == NO_LED) continue;
            uint8_t  col  = k % 4;
            uint8_t  step = 4 - k / 4;                      // 0 = unterste Reihe
            uint16_t base = (uint16_t)step * 51;            // 5 Stufen a 51
            uint8_t  lvl  = music_level[col];
            uint8_t  amount;
            if (lvl >= base + 51) amount = 255;
            else if (lvl <= base) amount = 0;
            else amount = (uint16_t)(lvl - base) * 5;
            uint8_t pk = music_peak_now(col);
            bool is_peak = pk > 12 && pk > base && pk <= base + 51 && amount < 255;
            RGB c;
            if (is_peak) {
                c.r = c.g = c.b = 255;                     // Spitzen-Punkt
            } else if (amount) {
                HSV h = {music_hue + step * 14, 255, amount};
                c = hsv_to_rgb(h);
                if (beat) {                                 // Beat: Richtung weiss aufhellen
                    uint8_t w = beat / 3;
                    c.r = c.r + (uint16_t)(255 - c.r) * w / 255;
                    c.g = c.g + (uint16_t)(255 - c.g) * w / 255;
                    c.b = c.b + (uint16_t)(255 - c.b) * w / 255;
                }
            } else {
                // leere Felder: schwach in der Grundfarbe, pulsieren beim Beat
                HSV h = {music_hue + 128, 255, 10 + beat / 5};
                c = hsv_to_rgb(h);
            }
            rgb_matrix_set_color(led, scale(c.r), scale(c.g), scale(c.b));
        }
        // Ebenen-Reihe oben: pulsiert im Takt in der Grundfarbe
        static const uint8_t top_pos[4][2] = {{2, 1}, {2, 2}, {3, 4}, {2, 4}};
        for (uint8_t i = 0; i < 4; i++) {
            uint8_t led = g_led_config.matrix_co[top_pos[i][0]][top_pos[i][1]];
            if (led == NO_LED) continue;
            HSV h = {music_hue + i * 20, 255, 20 + (uint16_t)beat * 235 / 255};
            RGB c = hsv_to_rgb(h);
            rgb_matrix_set_color(led, scale(c.r), scale(c.g), scale(c.b));
        }
    }
    if (preview_active && !boot_armed) {
        uint8_t led = g_led_config.matrix_co[preview_pos[preview_key][0]][preview_pos[preview_key][1]];
        if (led != NO_LED) {
            // abwechselnd weiss und die eigentliche Farbe der Taste,
            // damit man eine neu gewaehlte Farbe gleich sieht
            if ((timer_read() / 300) % 2) {
                rgb_matrix_set_color(led, 255, 255, 255);
            }
        }
    }
    return false;
}

// Wird von Frameworks Werkstest-Befehl aufgerufen
void enable_factory_mode(bool enable) {
    if (enable)
        layer_on(L_FACTORY);
    else
        layer_off(L_FACTORY);
}
