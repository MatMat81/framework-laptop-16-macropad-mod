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
//   Ebene 0  NUMPAD   lila
//   Ebene 1  NAVI     grün
//   Ebene 2  DOCS     blau
//   Ebene 3  WINDOWS  orange
//
// HELLIGKEIT:
//   Die weiss leuchtende Taste der aktiven Ebene (oberste Reihe) lange
//   gedrueckt halten (ab 1 Sekunde). Die Helligkeit faehrt dann langsam
//   herunter bis fast aus und wieder hoch, immer im Wechsel. Beim Loslassen
//   wird die aktuelle Helligkeit uebernommen und dauerhaft gespeichert.
//   Wird die Taste laenger als 1 Minute gehalten (z.B. etwas liegt drauf),
//   bricht die Rampe ab und die alte Helligkeit bleibt.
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


// Abkürzungen für Tastenkombinationen
#define COPY    C(KC_C)
#define PASTE   C(KC_V)
#define CUT     C(KC_X)
#define UNDO    C(KC_Z)
#define REDO    C(KC_Y)
#define SAVE    C(KC_S)
#define FIND    C(KC_F)
#define SEL_ALL C(KC_A)
#define BOLD    C(KC_B)
#define ITALIC  C(KC_I)
#define UNDERLN C(KC_U)
#define PRINT   C(KC_P)
#define NEW     C(KC_N)
#define OPEN    C(KC_O)
#define CLOSE   C(KC_W)
#define WRD_L   C(KC_LEFT)
#define WRD_R   C(KC_RGHT)
#define DOC_TOP C(KC_HOME)
#define DOC_END C(KC_END)

#define DESKTOP G(KC_D)
#define EXPLORE G(KC_E)
#define LOCK    G(KC_L)
#define TASKVW  G(KC_TAB)
#define CLIPHST G(KC_V)
#define SNIP    G(S(KC_S))
#define TASKMGR C(S(KC_ESC))
#define SETTING G(KC_I)
#define SNAP_L  G(KC_LEFT)
#define SNAP_R  G(KC_RGHT)
#define MAXIMZE G(KC_UP)
#define MINIMZE G(KC_DOWN)
#define VDSK_L  G(C(KC_LEFT))
#define VDSK_R  G(C(KC_RGHT))

const uint16_t PROGMEM keymaps[][MATRIX_ROWS][MATRIX_COLS] = {
    /* Ebene 0: NUMPAD
     * ┌──────┬──────┬──────┬──────┐
     * │ Eb.0 │ Eb.1 │ Eb.2 │ Eb.3 │
     * ├──────┼──────┼──────┼──────┤
     * │ Num  │  /   │  *   │  -   │
     * │  7   │  8   │  9   │  +   │
     * │  4   │  5   │  6   │  =   │
     * │  1   │  2   │  3   │Enter │
     * │  0   │ Bksp │  ,   │Enter │
     * └──────┴──────┴──────┴──────┘ */
    [L_NUM] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        KC_NUM,  KC_PSLS, KC_PAST, KC_PMNS,
        KC_P7,   KC_P8,   KC_P9,   KC_PPLS,
        KC_P4,   KC_P5,   KC_P6,   KC_EQL,
        KC_P1,   KC_P2,   KC_P3,   KC_PENT,
        KC_P0,   KC_BSPC, KC_PDOT, KC_PENT
    ),
    /* Ebene 1: NAVIGATION
     * ┌──────┬──────┬──────┬──────┐
     * │ Eb.0 │ Eb.1 │ Eb.2 │ Eb.3 │
     * ├──────┼──────┼──────┼──────┤
     * │ Esc  │ Druck│ Ins  │ Entf │
     * │ Pos1 │  ↑   │ BildA│ Bksp │
     * │  ←   │ Enter│  →   │ Tab  │
     * │ Ende │  ↓   │ BildB│Leert.│
     * │ Strg │ Alt  │Shift │ Win  │
     * └──────┴──────┴──────┴──────┘ */
    [L_NAV] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        KC_ESC,  KC_PSCR, KC_INS,  KC_DEL,
        KC_HOME, KC_UP,   KC_PGUP, KC_BSPC,
        KC_LEFT, KC_ENT,  KC_RGHT, KC_TAB,
        KC_END,  KC_DOWN, KC_PGDN, KC_SPC,
        KC_LCTL, KC_LALT, KC_LSFT, KC_LGUI
    ),
    /* Ebene 2: DOCS (Office, Browser, Editor)
     * ┌──────┬──────┬──────┬──────┐
     * │ Eb.0 │ Eb.1 │ Eb.2 │ Eb.3 │
     * ├──────┼──────┼──────┼──────┤
     * │ Neu  │Öffnen│Speich│Schl. │
     * │Kopier│Einfüg│Aussch│ Alles│
     * │Rückg.│Wiederh│Suchen│Drucken│
     * │ Fett │Kursiv│Untstr│ Esc  │
     * │Wort← │Anfang│ Ende │Wort→ │
     * └──────┴──────┴──────┴──────┘ */
    [L_DOC] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        NEW,     OPEN,    SAVE,    CLOSE,
        COPY,    PASTE,   CUT,     SEL_ALL,
        UNDO,    REDO,    FIND,    PRINT,
        BOLD,    ITALIC,  UNDERLN, KC_ESC,
        WRD_L,   DOC_TOP, DOC_END, WRD_R
    ),
    /* Ebene 3: WINDOWS + Medien
     * ┌──────┬──────┬──────┬──────┐
     * │ Eb.0 │ Eb.1 │ Eb.2 │ Eb.3 │
     * ├──────┼──────┼──────┼──────┤
     * │Deskt.│Explor│Sperr.│TaskMg│
     * │Taskvw│Ablage│Snip  │Einst.│
     * │Fenst←│Maxim.│Fenst→│ Laut+│
     * │Desk ←│Minim.│Desk →│ Laut-│
     * │ Prev │ Play │ Next │ BOOT │
     * └──────┴──────┴──────┴──────┘ */
    [L_WIN] = LAYOUT(
        TO(L_NUM), TO(L_NAV), TO(L_DOC), TO(L_WIN),
        DESKTOP, EXPLORE, LOCK,    TASKMGR,
        TASKVW,  CLIPHST, SNIP,    SETTING,
        SNAP_L,  MAXIMZE, SNAP_R,  KC_VOLU,
        VDSK_L,  MINIMZE, VDSK_R,  KC_VOLD,
        KC_MPRV, KC_MPLY, KC_MNXT, BOOT_ARM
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

static void boot_disarm(void) {
    boot_armed = confirm_top = confirm_bottom = false;
}

// ---- Helligkeit per Langdruck ----
#define DIM_HOLD_MS    1000   // ab wann Langdruck
#define DIM_TIMEOUT_MS 60000  // Sicherung: nach 1 Minute abbrechen
#define DIM_MIN        8      // dunkelste Stufe (nicht ganz aus)
#define DIM_SPEED_MS   12     // ms pro Helligkeitsstufe (~3 s von hell bis dunkel)
static bool     dim_holding = false;  // aktive Ebenen-Taste gedrueckt
static bool     dim_ramping = false;  // Rampe laeuft
static bool     dim_aborted = false;  // Timeout erreicht
static uint16_t dim_timer   = 0;
static uint8_t  dim_start_val = 0;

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

void matrix_scan_user(void) {
    dim_scan();
    if (boot_armed && timer_elapsed(boot_timer) >= BOOT_CONFIRM_MS) {
        boot_disarm(); // 30 Sekunden ohne Bestaetigung -> abbrechen
    }
}

// Laeuft vor allem anderen; "false" heisst: Taste wird verschluckt.
bool pre_process_record_user(uint16_t keycode, keyrecord_t *record) {
    keypos_t k = record->event.key;
    bool pressed = record->event.pressed;

    if (keycode == BOOT_ARM) {
        if (pressed) {
            boot_armed = true;
            confirm_top = confirm_bottom = false;
            boot_timer = timer_read();
        }
        return false;
    }

    if (!boot_armed) {
        // Langdruck auf die Taste der aktiven Ebene -> Helligkeit
        if (IS_QK_TO(keycode) && QK_TO_GET_LAYER(keycode) == get_highest_layer(layer_state)) {
            if (pressed) {
                dim_holding = true;
                dim_ramping = dim_aborted = false;
                dim_timer = timer_read();
                dim_start_val = rgb_matrix_get_val();
            } else {
                if (dim_ramping && !dim_aborted) {
                    dim_set(rgb_matrix_get_val(), true); // speichern
                }
                dim_holding = dim_ramping = dim_aborted = false;
            }
            return false; // Ebene ist ohnehin schon aktiv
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

bool rgb_matrix_indicators_user(void) {
    uint8_t layer = get_highest_layer(layer_state);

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
            }
            rgb_matrix_set_color(led, scale(r), scale(g), scale(b));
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
