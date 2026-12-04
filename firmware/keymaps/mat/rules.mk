# Nur für diese Macropad-Keymap: VIA aus, damit die Ebenen nicht von
# gespeicherten VIA-Einstellungen überschrieben werden (Rolands Lösung).
# RAW bleibt an, damit Frameworks Werkzeuge das Pad weiterhin erkennen.
VIA_ENABLE = no
RAW_ENABLE = yes


# Eigene RAW-HID-Befehle fuer das MacropadTool (Vorschau, Helligkeit, Farben).
# Statt Frameworks factory.c zu aendern, wird hier eine Kopie mit einem
# kleinen Haken verwendet (factory_mp.c in diesem Ordner).
$(eval MP_SRC_ORIG = $(value SRC))
SRC = $(filter-out factory.c,$(MP_SRC_ORIG)) factory_mp.c
