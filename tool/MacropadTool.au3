#NoTrayIcon
#Region ;**** Compiler-Optionen ****
#AutoIt3Wrapper_Res_Description=MacropadTool - Programme und Fenster-Szenen per Framework Macropad
#AutoIt3Wrapper_Res_Fileversion=1.8.0.0
#AutoIt3Wrapper_UseX64=y
#AutoIt3Wrapper_Icon=MacropadTool.ico
#EndRegion

; Compiler-Optionen für Aut2Exe (GitHub-Actions-Build, ohne UPX)
#pragma compile(Icon, MacropadTool.ico)
#pragma compile(x64, true)
#pragma compile(UPX, false)
#pragma compile(FileDescription, MacropadTool - Programme und Fenster-Szenen per Framework Macropad)
#pragma compile(ProductName, MacropadTool)
#pragma compile(ProductVersion, 1.8.0)
#pragma compile(FileVersion, 1.8.0.0)
#pragma compile(LegalCopyright, Copyright 2026 MatMat81 - MIT License)

; SPDX-License-Identifier: MIT
; Copyright (c) 2026 MatMat81
; https://github.com/MatMat81/framework-laptop-16-macropad-mod

; =============================================================================
;  MacropadTool  -  Systray-Werkzeug für das Framework 16 RGB Macropad
;
;  Das Macropad sendet F13-F24 mit Zusatztasten (siehe belegung-powertoys.md).
;  Dieses Tool meldet alle 79 Kombinationen bei Windows an (RegisterHotKey)
;  und startet pro Taste ein oder mehrere Programme, optional mit fester
;  Fensterposition/-größe ("Szenen").
;
;  - Kein Dauer-Polling der Tastatur: Windows meldet Tastendrücke per
;    WM_HOTKEY, die Hauptschleife schläft sonst nur.
;  - Einstellungen: %APPDATA%\MacropadTool\MacropadTool.ini
;  - Doppelklick aufs Tray-Symbol öffnet die Einstellungen.
;
;  WICHTIG: Für dieselben Tasten nicht zusätzlich PowerToys Keyboard
;  Manager verwenden, sonst kommen sich beide in die Quere.
; =============================================================================

#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include <ListViewConstants.au3>
#include <GuiListView.au3>
#include <EditConstants.au3>
#include <ComboConstants.au3>
#include <ButtonConstants.au3>
#include <StaticConstants.au3>
#include <TrayConstants.au3>
#include <WinAPIProc.au3>
#include <WinAPIError.au3>
#include <Misc.au3>

Opt("TrayMenuMode", 3)      ; kein Standardmenü, Einträge nicht automatisch abhaken
Opt("TrayOnEventMode", 1)
Opt("TrayAutoPause", 0)
Opt("GUIOnEventMode", 0)
Opt("WinTitleMatchMode", 2) ; Fenstertitel: Teilstring

; Als Skript in 32-Bit-AutoIt gestartet (z.B. aus SciTE)? Dann mit AutoIt3_x64.exe neu starten.
If Not @AutoItX64 And Not @Compiled And @OSArch = "X64" Then
    Local $sX64 = StringRegExpReplace(@AutoItExe, "(?i)AutoIt3\.exe$", "AutoIt3_x64.exe")
    If $sX64 <> @AutoItExe And FileExists($sX64) Then
        Exit RunWait('"' & $sX64 & '" "' & @ScriptFullPath & '"', @ScriptDir)
    EndIf
EndIf

; Sprache der Oberfläche (de, en, es, it, fr)
Global Const $g_sVersion = "1.8.0"
Global Const $g_aLangCodes[5] = ["en", "de", "es", "it", "fr"]
Global Const $g_aLangNames[5] = ["English", "Deutsch", "Español", "Italiano", "Français"]
Global $g_sLang = "de", $g_oTr = 0
_LangInit()

; Nach einem Sprachwechsel startet das Tool neu: kurz warten, bis die alte Instanz beendet ist
Global $g_hSingle = _Singleton("MacropadTool_Framework16", 1)
If $g_hSingle = 0 And StringInStr($CmdLineRaw, "/neustart") Then
    Local $hWaitOld = TimerInit()
    While $g_hSingle = 0 And TimerDiff($hWaitOld) < 5000
        Sleep(200)
        $g_hSingle = _Singleton("MacropadTool_Framework16", 1)
    WEnd
EndIf
If $g_hSingle = 0 Then
    MsgBox(48, "MacropadTool", _T("MacropadTool läuft bereits (siehe Infobereich der Taskleiste)."))
    Exit
EndIf

; Echte Pixel-Koordinaten verwenden (wichtig bei 150 % Skalierung / mehreren Monitoren)
DllCall("user32.dll", "bool", "SetProcessDpiAwarenessContext", "handle", -4)
Global $g_fScale = _GetScale()

; ---------------------------------------------------------------------------
;  Konstanten
; ---------------------------------------------------------------------------
Global Const $MP_MOD_ALT = 0x1, $MP_MOD_CONTROL = 0x2, $MP_MOD_SHIFT = 0x4, $MP_MOD_WIN = 0x8, $MP_MOD_NOREPEAT = 0x4000
Global Const $MP_VK_F13 = 0x7C
Global Const $WM_HOTKEY_MSG = 0x0312

; Zusatztasten pro Ebene: [Ebene][0] = Reihen 2-4 (F13-F24), [Ebene][1] = Reihen 5-6 (F13-F20)
Global Const $g_aMods[4][2] = [ _
    [$MP_MOD_SHIFT, $MP_MOD_CONTROL + $MP_MOD_SHIFT], _
    [$MP_MOD_CONTROL, 0], _
    [$MP_MOD_ALT, $MP_MOD_ALT + $MP_MOD_SHIFT], _
    [$MP_MOD_CONTROL + $MP_MOD_ALT, $MP_MOD_CONTROL + $MP_MOD_ALT + $MP_MOD_SHIFT]]
Global $g_aLayerNames[4] = [_T("Ebene 0 (lila)"), _T("Ebene 1 (grün)"), _T("Ebene 2 (blau)"), _T("Ebene 3 (orange)")]
Global Const $g_aLayerColor[4] = [0x9650FF, 0x1FBF5A, 0x2F7BF6, 0xF08A00]
; Farben, wie sie die Firmware auf den LEDs zeigt (Startwert für "Eigene Farbe")
Global Const $g_aPadColor[4] = [0x9600FF, 0x00FF3C, 0x006EFF, 0xFF7800]
Global $g_aLightText[3] = [_T("Ebenenfarbe"), _T("Eigene Farbe"), _T("Aus (dunkel)")]
Global Const $g_sIconOn = @ScriptDir & "\MacropadTool.ico"
Global Const $g_sIconOff = @ScriptDir & "\MacropadTool_aus.ico"

; Felder einer Aktion
Global Enum $A_PROG, $A_PARAM, $A_DIR, $A_WIN, $A_X, $A_Y, $A_W, $A_H, $A_STATE, $A_REUSE, $A_WAIT, $A_COUNT
Global Const $g_aFieldKeys[$A_COUNT] = ["Programm", "Parameter", "Ordner", "Fenster", "X", "Y", "B", "H", "Zustand", "Vorhanden", "Warten"]

; Windows-Strukturen und Pad-Kennung (müssen vor der Hauptschleife stehen)
Global $g_hHidDll = -1            ; hidapi.dll, einmal geladen
Global $g_hActLv = 0              ; Aktionsliste im Einstellungsfenster (für Tastenbedienung)
Global $g_sActCmd = ""            ; Tastenbefehl aus der Aktionsliste: del, edit, add, up, down, all
Global $g_sUsed = "|"             ; Fenster, die die laufende Szene schon verwendet hat
Global $g_oLastWin = ObjCreate("Scripting.Dictionary") ; Aktion -> zuletzt verwendetes Fenster
Global $g_oComErr = ObjEvent("AutoIt.Error", "_ComError") ; COM-Fehler abfangen statt abbrechen
Global Const $tagMP_MONINFO = "dword cbSize;long mL;long mT;long mR;long mB;long wL;long wT;long wR;long wB;dword flags"
Global Const $tagMP_PLACEMENT = "uint length;uint flags;uint showCmd;long minX;long minY;long maxX;long maxY;long nL;long nT;long nR;long nB"

; ---------------------------------------------------------------------------
;  Globale Zustände
; ---------------------------------------------------------------------------
Global $g_sIniDir = @AppDataDir & "\MacropadTool"
Global $g_sIni = $g_sIniDir & "\MacropadTool.ini"
Global $g_bActive = False
Global $g_sQueue = ""            ; IDs gedrückter Tasten, z.B. "|5|17"
Global $g_bOpenSettings = False
Global $g_bMoveAll = False
Global $g_bTestMode = False      ; Tastentest: nur anzeigen, nichts ausführen
Global $g_iLastPressed = -1      ; zuletzt gedrückte Taste (0..79) für die Anzeige
Global $g_aTested[80]            ; im Tastentest schon gedrückte Tasten
Global $g_bSettingsOpen = False
Global $g_sFailed = ""           ; Kombinationen, die Windows nicht hergibt
Global $g_hHid = 0               ; Verbindung zum Macropad (RAW HID)
Global $g_iHidLen = 33           ; Länge eines Berichts (1 Byte Report-ID + 32 Byte)
Global $g_hHidRetry = 0          ; Zeitpunkt der letzten erfolglosen Suche
Global $g_bHidEnabled = True     ; Pad-Beleuchtung über das Tool steuern
Global $g_bLog = True            ; Protokoll in MacropadTool.log

DirCreate($g_sIniDir)
If Not FileExists($g_sIni) Then IniWrite($g_sIni, "Allgemein", "Aktiv", "1")
$g_bLog = (IniRead($g_sIni, "Allgemein", "Log", "1") = "1")
If FileGetSize($g_sIniDir & "\MacropadTool.log") > 200000 Then FileDelete($g_sIniDir & "\MacropadTool.log")
_Log("Start, AutoIt " & @AutoItVersion & ", " & _IIf(@AutoItX64, "64", "32") & " Bit, Windows " & @OSVersion & " " & @OSBuild)
$g_bHidEnabled = (IniRead($g_sIni, "Allgemein", "PadVerbindung", "1") = "1")
Global $g_bHidCrashed = False
If IniRead($g_sIni, "Allgemein", "HidPruefung", "0") = "1" Then
    ; letzter Start ist beim Verbinden mit dem Pad abgestürzt: Verbindung vorsichtshalber aus
    $g_bHidCrashed = True
    $g_bHidEnabled = False
    IniWrite($g_sIni, "Allgemein", "PadVerbindung", "0")
    IniWrite($g_sIni, "Allgemein", "HidPruefung", "0")
    _Log("Letzter Start ist beim Verbinden mit dem Pad abgestürzt: Pad-Verbindung ausgeschaltet")
EndIf

; Unsichtbares Fenster, das die WM_HOTKEY-Nachrichten empfängt
Global $g_hMsgGui = GUICreate("MacropadTool_Msg")
GUIRegisterMsg($WM_HOTKEY_MSG, "_WM_HOTKEY")

; Standby / Bildschirm aus: Pad-Licht ausschalten (Firmware-Befehl F6)
Global $g_bSleepOff = (IniRead($g_sIni, "Allgemein", "LichtAusImStandby", "1") = "1")
Global $g_iPadWakeTry = 0, $g_hPadWake = 0  ; nach dem Aufwachen: Licht wieder an (mit Wiederholungen)
Global $g_bPadAsleep = False
GUIRegisterMsg(0x0218, "_WM_POWERBROADCAST")
; GUID_CONSOLE_DISPLAY_STATE {6FE69556-704A-47A0-8F24-C28D936FDA47}
Global $g_tDispGuid = DllStructCreate("dword a;word b;word c;byte d[8]")
DllStructSetData($g_tDispGuid, "a", 0x6FE69556)
DllStructSetData($g_tDispGuid, "b", 0x704A)
DllStructSetData($g_tDispGuid, "c", 0x47A0)
DllStructSetData($g_tDispGuid, "d", Binary("0x8F24C28D936FDA47"))
DllCall("user32.dll", "handle", "RegisterPowerSettingNotification", "handle", $g_hMsgGui, "struct*", $g_tDispGuid, "dword", 0)

; ---------------------------------------------------------------------------
;  Tray-Menü
; ---------------------------------------------------------------------------
Global $g_idTrayActive = TrayCreateItem(_T("Tastenüberwachung aktiv"))
TrayItemSetOnEvent(-1, "_TrayToggle")
Global $g_idTraySettings = TrayCreateItem(_T("Einstellungen ..."))
TrayItemSetOnEvent(-1, "_TrayOpenSettings")
TrayCreateItem(_T("Alle Fenster auf Hauptbildschirm"))
TrayItemSetOnEvent(-1, "_TrayMoveAllToPrimary")
TrayCreateItem("")
TrayCreateItem(_T("Einstellungen exportieren ..."))
TrayItemSetOnEvent(-1, "_Export")
TrayCreateItem(_T("Einstellungen importieren ..."))
TrayItemSetOnEvent(-1, "_Import")
TrayCreateItem("")
Global $g_idTrayAutostart = TrayCreateItem(_T("Mit Windows starten"))
TrayItemSetOnEvent(-1, "_TrayAutostart")
Global $g_idTraySleep = TrayCreateItem(_T("Pad-Licht aus bei Standby / Bildschirm aus"))
TrayItemSetOnEvent(-1, "_TraySleepToggle")
If $g_bSleepOff Then TrayItemSetState(-1, $TRAY_CHECKED)
; Musik-Modus: Lautstärke von Windows als Pegel-Balken aufs Pad (Firmware-Befehl F7)
Global $g_bMusic = False, $g_oMeter = 0, $g_hMeterAge = 0, $g_fMusicGain = 1.0
Global $g_aMusicLvl[4] = [0, 0, 0, 0]
Global $g_fMusAvg = 0, $g_fMusFloor = 0, $g_fMusMax = 0.05, $g_fMusHue = 0, $g_hMusBeat = 0, $g_fMusPrev = 0
Global Const $sTagMMDeviceEnum = "EnumAudioEndpoints hresult(int;dword;ptr*);GetDefaultAudioEndpoint hresult(int;int;ptr*);" & _
        "GetDevice hresult(wstr;ptr*);RegisterEndpointNotificationCallback hresult(ptr);UnregisterEndpointNotificationCallback hresult(ptr)"
Global Const $sTagMMDevice = "Activate hresult(struct*;dword;ptr;ptr*);OpenPropertyStore hresult(dword;ptr*);GetId hresult(wstr*);GetState hresult(dword*)"
Global Const $sTagAudioMeter = "GetPeakValue hresult(float*);GetMeteringChannelCount hresult(uint*);GetChannelsPeakValues hresult(uint;struct*);QueryHardwareSupport hresult(dword*)"
; Ebene 1 als normaler Ziffernblock (Firmware-Befehl F8, im Pad gespeichert)
Global $g_bGridDirty = False
Global $g_bNumpad = (IniRead($g_sIni, "Allgemein", "Ziffernblock", "0") = "1"), $g_bNumpadSync = True
; Licht-Modus (Firmware-Befehl F9): 0 = dauernd, 1 = aus nach Zeit, 2 = Dunkel-Modus
Global $g_iLightMode = Int(IniRead($g_sIni, "Allgemein", "LichtModus", "0"))
Global $g_iLightSecs = Int(IniRead($g_sIni, "Allgemein", "LichtZeit", "30"))
Global Const $g_aNumpadText[20] = ["⌫", "/", "*", "-", "7", "8", "9", "+", "4", "5", "6", "+", "1", "2", "3", "Enter", "0", "0", ",", "Enter"]
Global $g_idTrayNumpad = TrayCreateItem(_T("Ebene 1 als Ziffernblock (Numpad)"))
TrayItemSetOnEvent(-1, "_NumpadToggle")
If $g_bNumpad Then TrayItemSetState(-1, $TRAY_CHECKED)
Global $g_idTrayMusic = TrayCreateItem(_T("Musik-Modus (Sound auf dem Pad)"))
TrayItemSetOnEvent(-1, "_MusicToggle")
TrayCreateItem("")
Global $g_idTrayLang = TrayCreateMenu(_T("Sprache") & " / Language")
Global $g_aTrayLang[5]
For $iL = 0 To 4
    $g_aTrayLang[$iL] = TrayCreateItem($g_aLangNames[$iL], $g_idTrayLang, -1, $TRAY_ITEM_RADIO)
    TrayItemSetOnEvent(-1, "_TrayLang")
    If $g_aLangCodes[$iL] = $g_sLang Then TrayItemSetState(-1, $TRAY_CHECKED)
Next
TrayCreateItem(_T("Über MacropadTool ..."))
TrayItemSetOnEvent(-1, "_About")
TrayCreateItem("")
TrayCreateItem(_T("Beenden"))
TrayItemSetOnEvent(-1, "_Quit")

TraySetOnEvent($TRAY_EVENT_PRIMARYDOUBLE, "_TrayOpenSettings")
TraySetClick(8) ; Menü bei Rechtsklick
TraySetState($TRAY_ICONSTATE_SHOW)

If FileExists(_AutostartLink()) Then TrayItemSetState($g_idTrayAutostart, $TRAY_CHECKED)
If $g_bHidCrashed Then TrayTip("MacropadTool", _T("Die Verbindung zum Pad hat beim letzten Mal einen Absturz verursacht und ist jetzt aus.") & @CRLF & _T("Einschalten in den Einstellungen. Details: MacropadTool.log"), 10, 2)
_SetActive(IniRead($g_sIni, "Allgemein", "Aktiv", "1") = "1")
If StringInStr($CmdLineRaw, "/einstellungen") Then $g_bOpenSettings = True
; Pad-Einstellungen (z.B. Ziffernblock) gleich beim Start abgleichen, falls die Firmware neu geflasht wurde
If $g_bHidEnabled And $g_bNumpad Then _HidSend(0xF8, 1)
_Log("Bereit, Hotkeys angemeldet" & _IIf($g_sFailed <> "", ", belegt: " & $g_sFailed, ""))

; ---------------------------------------------------------------------------
;  Hauptschleife (schläft fast immer; Tastendrücke kommen per Nachricht)
; ---------------------------------------------------------------------------
While 1
    _ProcessQueue()
    _PowerWork()
    If $g_bMoveAll Then
        $g_bMoveAll = False
        _MoveAllToPrimary()
    EndIf
    If $g_bOpenSettings Then
        $g_bOpenSettings = False
        _SettingsGui()
    EndIf
    Sleep(100)
WEnd

; =============================================================================
;  Hotkeys
; =============================================================================
Func _HotkeyId($iLayer, $iKey)
    Return $iLayer * 20 + $iKey + 1 ; 1..80
EndFunc

Func _KeyValid($iLayer, $iKey)
    Return Not ($iLayer = 3 And $iKey = 19) ; Ebene 3, letzte Taste = BOOT
EndFunc

Func _FIndex($iKey) ; 0..11 für F13..F24
    If $iKey < 12 Then Return $iKey
    Return $iKey - 12
EndFunc

Func _IIf($bCond, $vTrue, $vFalse)
    If $bCond Then Return $vTrue
    Return $vFalse
EndFunc

Func _KeyMods($iLayer, $iKey)
    If $iKey < 12 Then Return $g_aMods[$iLayer][0]
    Return $g_aMods[$iLayer][1]
EndFunc

Func _KeyVk($iLayer, $iKey)
    Return $MP_VK_F13 + _FIndex($iKey)
EndFunc

Func _KeyCombo($iLayer, $iKey)
    If Not _KeyValid($iLayer, $iKey) Then Return "BOOT"
    Local $iMods = _KeyMods($iLayer, $iKey), $s = ""
    If BitAND($iMods, $MP_MOD_CONTROL) Then $s &= "Strg+"
    If BitAND($iMods, $MP_MOD_ALT) Then $s &= "Alt+"
    If BitAND($iMods, $MP_MOD_WIN) Then $s &= "Win+"
    If BitAND($iMods, $MP_MOD_SHIFT) Then $s &= "Shift+"
    Return $s & "F" & (13 + _FIndex($iKey))
EndFunc

Func _KeyPos($iKey) ; Position auf dem Pad, z.B. "Reihe 2 / Taste 1"
    Return _T("Reihe ") & (Int($iKey / 4) + 2) & _T(" / Taste ") & (Mod($iKey, 4) + 1)
EndFunc

Func _Section($iLayer, $iKey)
    Return "E" & $iLayer & "_T" & StringFormat("%02d", $iKey + 1)
EndFunc

Func _RegisterAll()
    Local $a, $bOk
    $g_sFailed = ""
    For $l = 0 To 3
        For $k = 0 To 19
            If Not _KeyValid($l, $k) Then ContinueLoop
            $a = DllCall("user32.dll", "bool", "RegisterHotKey", "hwnd", $g_hMsgGui, "int", _HotkeyId($l, $k), _
                    "uint", BitOR(_KeyMods($l, $k), $MP_MOD_NOREPEAT), "uint", _KeyVk($l, $k))
            $bOk = False
            If Not @error Then $bOk = ($a[0] <> 0)
            If Not $bOk Then $g_sFailed &= _KeyCombo($l, $k) & ", "
        Next
    Next
    If $g_sFailed <> "" Then
        $g_sFailed = StringTrimRight($g_sFailed, 2)
        TrayTip("MacropadTool", _T("Diese Kombinationen sind schon von einem anderen Programm belegt:") & @CRLF & $g_sFailed, 10, 2)
    EndIf
EndFunc

Func _UnregisterAll()
    For $id = 1 To 80
        DllCall("user32.dll", "bool", "UnregisterHotKey", "hwnd", $g_hMsgGui, "int", $id)
    Next
EndFunc

; Läuft im Nachrichten-Kontext: nur merken, nichts Langes tun
Func _WM_HOTKEY($hWnd, $iMsg, $wParam, $lParam)
    #forceref $hWnd, $iMsg, $lParam
    $g_sQueue &= "|" & Int($wParam)
    Return $GUI_RUNDEFMSG
EndFunc

Func _ProcessQueue()
    While $g_sQueue <> ""
        Local $a = StringSplit(StringTrimLeft($g_sQueue, 1), "|")
        $g_sQueue = ""
        For $i = 1 To $a[0]
            Local $id = Int($a[$i]) - 1
            If $id < 0 Or $id > 79 Then ContinueLoop
            $g_iLastPressed = $id
            $g_aTested[$id] = True
            If Not $g_bTestMode Then _ExecuteKey(Int($id / 20), Mod($id, 20))
        Next
    WEnd
EndFunc

Func _SetActive($bOn)
    $g_bActive = $bOn
    If $bOn Then
        _RegisterAll()
        TrayItemSetState($g_idTrayActive, $TRAY_CHECKED)
        TraySetToolTip(_T("MacropadTool - aktiv"))
        If FileExists($g_sIconOn) Then TraySetIcon($g_sIconOn)
    Else
        _UnregisterAll()
        TrayItemSetState($g_idTrayActive, $TRAY_UNCHECKED)
        TraySetToolTip(_T("MacropadTool - AUS"))
        If FileExists($g_sIconOff) Then TraySetIcon($g_sIconOff)
    EndIf
    IniWrite($g_sIni, "Allgemein", "Aktiv", _IIf($bOn, "1", "0"))
EndFunc

; =============================================================================
;  Aktionen ausführen
; =============================================================================
Func _ExecuteKey($iLayer, $iKey)
    Local $sSec = _Section($iLayer, $iKey)
    Local $aAct = _ActionsLoad($sSec)
    Local $n = UBound($aAct)
    If $n = 0 Then Return
    Local $aWnd[$n]
    $g_sUsed = "|"
    For $i = 0 To $n - 1
        $aWnd[$i] = _RunAction($aAct, $i, $sSec & "#" & $i)
    Next
    ; Stapelreihenfolge herstellen: oben in der Liste = hinten, unten = ganz vorne
    Local $hFront = 0
    For $i = 0 To $n - 1
        If Not $aWnd[$i] Then ContinueLoop
        If Not WinExists($aWnd[$i]) Then ContinueLoop
        If $aAct[$i][$A_STATE] = "minimiert" Then ContinueLoop
        WinActivate($aWnd[$i]) ; nacheinander nach vorne holen, das letzte liegt ganz oben
        $hFront = $aWnd[$i]
    Next
    If $hFront Then WinActivate($hFront)
EndFunc

Func _ComError($oErr)
    _Log("COM-Fehler 0x" & Hex($oErr.number, 8) & " " & StringStripWS($oErr.description, 3))
EndFunc

Func _IsExplorer($sProg)
    Return _ExeName($sProg) = "explorer.exe"
EndFunc

; Ordner aller Tabs eines Explorer-Fensters, mit "|" getrennt ("" wenn keiner).
; Unter Windows 11 ist jeder Tab ein eigener Eintrag mit demselben Fenster-Handle.
Func _ExplorerPath($hWnd)
    Local $oShell = ObjCreate("Shell.Application")
    If Not IsObj($oShell) Then Return ""
    Local $sAll = "", $sP
    For $oW In $oShell.Windows()
        If Not IsObj($oW) Then ContinueLoop
        If Int($oW.HWND) <> Int($hWnd) Then ContinueLoop
        $sP = String($oW.Document.Folder.Self.Path)
        If $sP = "" Or StringLeft($sP, 2) = "::" Then ContinueLoop ; Start/Dieser PC: nicht speicherbar
        If StringInStr("|" & $sAll & "|", "|" & $sP & "|") Then ContinueLoop
        $sAll &= _IIf($sAll = "", "", "|") & $sP
    Next
    Return $sAll
EndFunc

Func _PathNorm($s)
    Return StringLower(StringRegExpReplace(StringStripWS(StringReplace($s, '"', ""), 3), "\\+$", ""))
EndFunc

; Hat das Explorer-Fenster einen Tab mit diesem Ordner?
Func _ExplorerHas($hWnd, $sPath)
    Local $a = StringSplit(_ExplorerPath($hWnd), "|", 2), $sWant = _PathNorm($sPath)
    For $p In $a
        If $p <> "" And _PathNorm($p) = $sWant Then Return True
    Next
    Return False
EndFunc

; Explorer-Fenster (in dieser Szene noch frei), das alle Ordner als Tabs hat;
; sonst eines, das wenigstens den ersten Ordner zeigt
Func _ExplorerFind(Const ByRef $aPaths)
    Local $oShell = ObjCreate("Shell.Application")
    If Not IsObj($oShell) Then Return 0
    Local $sSeen = "|", $h, $hFirst = 0, $bAll
    For $oW In $oShell.Windows()
        If Not IsObj($oW) Then ContinueLoop
        $h = HWnd(Int($oW.HWND))
        If StringInStr($sSeen, "|" & String($h) & "|") Then ContinueLoop
        $sSeen &= String($h) & "|"
        If _Used($h) Then ContinueLoop
        $bAll = True
        For $k = 0 To UBound($aPaths) - 1
            If Not _ExplorerHas($h, $aPaths[$k]) Then
                $bAll = False
                If $k = 0 Then ExitLoop
            ElseIf $k = 0 And $hFirst = 0 Then
                $hFirst = $h
            EndIf
        Next
        If $bAll Then Return $h
    Next
    Return $hFirst
EndFunc

; Fehlende Ordner als neue Tabs öffnen (Strg+T, dann den neuen Tab hinnavigieren).
; Vorhandene Tabs bleiben unangetastet.
Func _ExplorerEnsureTabs($hWnd, Const ByRef $aPaths)
    For $k = 0 To UBound($aPaths) - 1
        If _ExplorerHas($hWnd, $aPaths[$k]) Then ContinueLoop
        _ExplorerNewTab($hWnd, $aPaths[$k])
    Next
EndFunc

Func _ExplorerTabCount($hWnd)
    Local $oShell = ObjCreate("Shell.Application"), $n = 0
    If Not IsObj($oShell) Then Return 0
    For $oW In $oShell.Windows()
        If Not IsObj($oW) Then ContinueLoop
        If Int($oW.HWND) = Int($hWnd) Then $n += 1
    Next
    Return $n
EndFunc

Func _ExplorerNewTab($hWnd, $sPath)
    ; Zusatztasten vom Macropad erst loslassen lassen, sonst wird aus Strg+T z.B. Strg+Alt+T
    Local $hT = TimerInit()
    While (_IsPressed("10") Or _IsPressed("11") Or _IsPressed("12") Or _IsPressed("5B")) And TimerDiff($hT) < 1500
        Sleep(30)
    WEnd
    Local $nBefore = _ExplorerTabCount($hWnd)
    WinActivate($hWnd)
    If Not WinWaitActive($hWnd, "", 2) Then Return False
    Send("^t")
    $hT = TimerInit()
    While _ExplorerTabCount($hWnd) <= $nBefore
        If TimerDiff($hT) > 3000 Then
            _Log("Explorer: neuer Tab für " & $sPath & " kam nicht")
            Return False
        EndIf
        Sleep(100)
    WEnd
    ; der neue Tab zeigt "Start" (kein Dateipfad): den letzten solchen Tab dorthin schicken
    Local $oShell = ObjCreate("Shell.Application"), $oNew = 0, $sP
    For $oW In $oShell.Windows()
        If Not IsObj($oW) Then ContinueLoop
        If Int($oW.HWND) <> Int($hWnd) Then ContinueLoop
        $sP = String($oW.Document.Folder.Self.Path)
        If $sP = "" Or StringLeft($sP, 2) = "::" Then $oNew = $oW
    Next
    If Not IsObj($oNew) Then Return False
    $oNew.Navigate2($sPath)
    Sleep(150)
    Return True
EndFunc

Func _Used($hWnd)
    Return StringInStr($g_sUsed, "|" & String($hWnd) & "|") > 0
EndFunc

; Führt eine Aktion aus und gibt das Fenster zurück (0, wenn keins)
Func _RunAction(ByRef $aAct, $i, $sId = "")
    Local $sProg = $aAct[$i][$A_PROG], $sWin = $aAct[$i][$A_WIN], $sParam = $aAct[$i][$A_PARAM]
    If StringLower(StringStripWS($sProg, 3)) = "@musik" Then ; Sonderaktion: Musik-Modus an/aus
        _MusicToggle()
        Return 0
    EndIf
    Local $iWait = Number($aAct[$i][$A_WAIT])
    If $iWait <= 0 Then $iWait = 15
    Local $hWnd = 0, $bExplorer = _IsExplorer($sProg) And $sParam <> ""
    Local $aPaths = StringSplit(StringReplace($sParam, '"', ""), "|", 2) ; Explorer: ein Ordner pro Tab
    For $k = 0 To UBound($aPaths) - 1
        $aPaths[$k] = StringStripWS($aPaths[$k], 3)
    Next
    Local $sExplorerPath = $aPaths[0]

    ; 1) vorhandenes Fenster verwenden? (wird nur verschoben, nicht neu gestartet)
    If $aAct[$i][$A_REUSE] = "1" Then
        If $bExplorer Then
            ; zuerst ein Explorer, der die Ordner schon (als Tabs) zeigt,
            ; sonst das Fenster, das diese Aktion beim letzten Mal benutzt hat
            $hWnd = _ExplorerFind($aPaths)
            If Not $hWnd Then $hWnd = _LastWindow($sId, $sProg)
        ElseIf $sWin <> "" Then
            If WinExists($sWin) Then $hWnd = WinGetHandle($sWin)
            If $hWnd And _Used($hWnd) Then $hWnd = 0
        ElseIf $sProg <> "" Then
            $hWnd = _LastWindow($sId, $sProg)
            If Not $hWnd Then $hWnd = _FindWindowByExe($sProg)
        EndIf
    EndIf

    ; 2) sonst starten und auf das neue Fenster warten
    If Not $hWnd Then
        If $sProg = "" Then Return 0
        Local $aBefore = _WindowsOfExe($sProg)
        Local $iPid
        If $bExplorer Then
            $iPid = ShellExecute("explorer.exe", '"' & $sExplorerPath & '"')
        Else
            $iPid = ShellExecute($sProg, $sParam, $aAct[$i][$A_DIR])
        EndIf
        If @error Then
            TrayTip("MacropadTool", _T("Konnte nicht starten:") & @CRLF & $sProg & " " & $sParam, 5, 3)
            Return 0
        EndIf
        Local $hTimer = TimerInit()
        While TimerDiff($hTimer) < $iWait * 1000
            If $sWin <> "" And Not $bExplorer Then
                If WinExists($sWin) Then $hWnd = WinGetHandle($sWin)
            Else
                $hWnd = _NewWindowOfExe($sProg, $aBefore, $iPid)
            EndIf
            If $hWnd Then ExitLoop
            Sleep(150)
        WEnd
        If Not $hWnd Then Return 0
        Sleep(300) ; Programm kurz fertig zeichnen lassen
    EndIf

    $g_sUsed &= String($hWnd) & "|"
    If $bExplorer Then _ExplorerEnsureTabs($hWnd, $aPaths) ; fehlende Tabs ergänzen
    If $sId <> "" Then $g_oLastWin.Item($sId) = String($hWnd)

    ; 3) platzieren
    _PlaceWindow($hWnd, $aAct, $i)
    Return $hWnd
EndFunc

; Fenster, das diese Aktion zuletzt benutzt hat, falls es noch existiert und zum Programm passt
Func _LastWindow($sId, $sProg)
    If $sId = "" Then Return 0
    If Not $g_oLastWin.Exists($sId) Then Return 0
    Local $h = HWnd(Int($g_oLastWin.Item($sId)))
    If Not WinExists($h) Then Return 0
    If _Used($h) Then Return 0
    If Not _IsAppWindow($h) Then Return 0
    If StringLower(StringRegExpReplace(_WinAPI_GetProcessFileName(WinGetProcess($h)), "^.*\\", "")) <> _ExeName($sProg) Then Return 0
    Return $h
EndFunc

Func _HasPosition(ByRef $aAct, $i)
    Return $aAct[$i][$A_X] <> "" And $aAct[$i][$A_Y] <> "" And $aAct[$i][$A_W] <> "" And $aAct[$i][$A_H] <> ""
EndFunc

Func _PlaceWindow($hWnd, ByRef $aAct, $i)
    Local $sState = $aAct[$i][$A_STATE]
    If BitAND(WinGetState($hWnd), 16) Or BitAND(WinGetState($hWnd), 32) Then WinSetState($hWnd, "", @SW_RESTORE)
    If _HasPosition($aAct, $i) Then
        Local $x = Number($aAct[$i][$A_X]), $y = Number($aAct[$i][$A_Y]), $w = Number($aAct[$i][$A_W]), $h = Number($aAct[$i][$A_H])
        ; Liegt die Zielposition auf keinem angeschlossenen Monitor? Dann auf den Hauptbildschirm.
        Local $tR = DllStructCreate("long l;long t;long r;long b")
        DllStructSetData($tR, "l", $x)
        DllStructSetData($tR, "t", $y)
        DllStructSetData($tR, "r", $x + $w)
        DllStructSetData($tR, "b", $y + $h)
        Local $aM = DllCall("user32.dll", "handle", "MonitorFromRect", "struct*", $tR, "dword", 0) ; MONITOR_DEFAULTTONULL
        If Not @error And $aM[0] = 0 Then
            Local $wa = _MonitorWorkArea(_PrimaryMonitor())
            If $w > $wa[2] - $wa[0] Then $w = $wa[2] - $wa[0]
            If $h > $wa[3] - $wa[1] Then $h = $wa[3] - $wa[1]
            $x = $wa[0] + Int(($wa[2] - $wa[0] - $w) / 2)
            $y = $wa[1] + Int(($wa[3] - $wa[1] - $h) / 2)
            _Log("Monitor fehlt: " & _ExeName($aAct[$i][$A_PROG]) & " auf den Hauptbildschirm")
        EndIf
        WinMove($hWnd, "", $x, $y, $w, $h)
    EndIf
    Switch $sState
        Case "maximiert"
            WinSetState($hWnd, "", @SW_MAXIMIZE)
        Case "minimiert"
            WinSetState($hWnd, "", @SW_MINIMIZE)
    EndSwitch
    ; Vordergrund/Hintergrund regelt _ExecuteKey am Ende der Szene
EndFunc

; ---- Fenster über den Programmpfad finden -----------------------------------
Func _ExeName($sPath)
    ; "C:\...\chrome.exe" -> "chrome.exe"; bei Verknüpfungen das Ziel auflösen
    If StringRight($sPath, 4) = ".lnk" Then
        Local $aLnk = FileGetShortcut($sPath)
        If Not @error Then $sPath = $aLnk[0]
    EndIf
    Return StringLower(StringRegExpReplace($sPath, "^.*\\", ""))
EndFunc

Func _IsAppWindow($hWnd)
    If WinGetTitle($hWnd) = "" Then Return False
    If WinGetProcess($hWnd) = @AutoItPID Then Return False
    If WinGetTitle($hWnd) = "Program Manager" Then Return False
    If Not BitAND(WinGetState($hWnd), 2) Then Return False ; sichtbar
    Local $iEx = _MpExStyle($hWnd)
    If BitAND($iEx, $WS_EX_TOOLWINDOW) Then Return False
    Return True
EndFunc

Func _MpExStyle($hWnd)
    Local $a = DllCall("user32.dll", "long", "GetWindowLongW", "hwnd", $hWnd, "int", -20) ; GWL_EXSTYLE
    If @error Then Return 0
    Return $a[0]
EndFunc

Func _WindowsOfExe($sProg)
    Local $sExe = _ExeName($sProg), $sList = "|"
    Local $aW = WinList()
    For $i = 1 To $aW[0][0]
        If Not _IsAppWindow($aW[$i][1]) Then ContinueLoop
        If StringLower(StringRegExpReplace(_WinAPI_GetProcessFileName(WinGetProcess($aW[$i][1])), "^.*\\", "")) = $sExe Then
            $sList &= String($aW[$i][1]) & "|"
        EndIf
    Next
    Return $sList
EndFunc

Func _FindWindowByExe($sProg)
    Local $s = _WindowsOfExe($sProg)
    If $s = "|" Then Return 0
    Local $a = StringSplit(StringTrimLeft($s, 1), "|")
    For $i = 1 To $a[0]
        If $a[$i] = "" Then ContinueLoop
        If _Used(HWnd($a[$i])) Then ContinueLoop ; schon von einer anderen Aktion dieser Szene belegt
        Return HWnd($a[$i]) ; oberstes noch freies Fenster dieses Programms
    Next
    Return 0
EndFunc

Func _NewWindowOfExe($sProg, $sBefore, $iPid)
    ; zuerst Fenster des gestarteten Prozesses, dann neue Fenster desselben Programms
    Local $aW = WinList()
    If $iPid > 1 Then
        For $i = 1 To $aW[0][0]
            If WinGetProcess($aW[$i][1]) = $iPid And _IsAppWindow($aW[$i][1]) Then Return $aW[$i][1]
        Next
    EndIf
    Local $sNow = _WindowsOfExe($sProg)
    Local $a = StringSplit(StringTrimLeft($sNow, 1), "|")
    For $i = 1 To $a[0]
        If $a[$i] = "" Then ContinueLoop
        If Not StringInStr($sBefore, "|" & $a[$i] & "|") Then Return HWnd($a[$i])
    Next
    Return 0
EndFunc

; =============================================================================
;  Einstellungen (INI)
; =============================================================================
Func _ActionsLoad($sSection)
    Local $n = Int(IniRead($g_sIni, $sSection, "Anzahl", "0"))
    Local $aAct[$n][$A_COUNT]
    For $i = 0 To $n - 1
        For $f = 0 To $A_COUNT - 1
            $aAct[$i][$f] = IniRead($g_sIni, $sSection, "A" & ($i + 1) & "_" & $g_aFieldKeys[$f], "")
        Next
        If $aAct[$i][$A_STATE] = "" Then $aAct[$i][$A_STATE] = "normal"
        If $aAct[$i][$A_WAIT] = "" Then $aAct[$i][$A_WAIT] = "15"
    Next
    Return $aAct
EndFunc

Func _ActionsSave($sSection, $sName, ByRef $aAct)
    IniDelete($g_sIni, $sSection)
    Local $n = UBound($aAct)
    If $n = 0 And $sName = "" Then Return
    IniWrite($g_sIni, $sSection, "Name", $sName)
    IniWrite($g_sIni, $sSection, "Anzahl", $n)
    For $i = 0 To $n - 1
        For $f = 0 To $A_COUNT - 1
            IniWrite($g_sIni, $sSection, "A" & ($i + 1) & "_" & $g_aFieldKeys[$f], $aAct[$i][$f])
        Next
    Next
EndFunc

Func _Export()
    Local $s = FileSaveDialog(_T("Einstellungen exportieren"), @MyDocumentsDir, _T("Einstellungen (*.ini)"), 16, "MacropadTool.ini")
    If @error Then Return
    If StringRight($s, 4) <> ".ini" Then $s &= ".ini"
    If FileCopy($g_sIni, $s, 1) Then
        TrayTip("MacropadTool", _T("Exportiert nach:") & @CRLF & $s, 5, 1)
    Else
        MsgBox(16, "MacropadTool", _T("Export fehlgeschlagen."))
    EndIf
EndFunc

Func _Import()
    If $g_bSettingsOpen Then
        MsgBox(48, "MacropadTool", _T("Bitte zuerst das Einstellungsfenster schließen."))
        Return
    EndIf
    Local $s = FileOpenDialog(_T("Einstellungen importieren"), @MyDocumentsDir, _T("Einstellungen (*.ini)"), 1)
    If @error Then Return
    Local $a = IniReadSectionNames($s)
    If @error Then
        MsgBox(16, "MacropadTool", _T("Das ist keine gültige Einstellungsdatei."))
        Return
    EndIf
    If MsgBox(36, "MacropadTool", _T("Aktuelle Einstellungen durch diese Datei ersetzen?") & @CRLF & @CRLF & _
            _T("Tipp: vorher exportieren, um die aktuellen Einstellungen zu sichern.")) <> 6 Then Return
    FileCopy($g_sIni, $g_sIni & ".bak", 1)
    If FileCopy($s, $g_sIni, 1) Then
        _SetActive(IniRead($g_sIni, "Allgemein", "Aktiv", "1") = "1")
        TrayTip("MacropadTool", _T("Einstellungen importiert (Sicherung: MacropadTool.ini.bak)."), 5, 1)
    Else
        MsgBox(16, "MacropadTool", _T("Import fehlgeschlagen."))
    EndIf
EndFunc

; =============================================================================
;  Tray-Funktionen
; =============================================================================
Func _TrayToggle()
    _SetActive(Not $g_bActive)
EndFunc

Func _TrayMoveAllToPrimary()
    $g_bMoveAll = True
EndFunc

Func _TrayOpenSettings()
    If Not $g_bSettingsOpen Then $g_bOpenSettings = True
EndFunc

Func _AutostartLink()
    Return @StartupDir & "\MacropadTool.lnk"
EndFunc

; ---- Standby / Bildschirm aus --------------------------------------------------
Func _WM_POWERBROADCAST($hWnd, $iMsg, $wParam, $lParam)
    Switch Int($wParam)
        Case 0x4 ; PBT_APMSUSPEND: PC geht in den Ruhezustand
            _Log("Windows: Ruhezustand")
            _PadSleep(True)
        Case 0x7, 0x12 ; PBT_APMRESUMESUSPEND / PBT_APMRESUMEAUTOMATIC
            _Log("Windows: aufgewacht")
            _PadWakeLater()
        Case 0x8013 ; PBT_POWERSETTINGCHANGE: Bildschirm an/aus (auch Modern Standby)
            Local $t = DllStructCreate("dword a;word b;word c;byte d[8];dword len;dword val", $lParam)
            If DllStructGetData($t, "a") = 0x6FE69556 Then
                Local $iVal = DllStructGetData($t, "val") ; 0 = aus, 1 = an, 2 = gedimmt
                _Log("Windows: Bildschirm " & $iVal)
                If $iVal = 0 Then
                    _PadSleep(True)
                ElseIf $iVal = 1 Then
                    _PadWakeLater()
                EndIf
            EndIf
    EndSwitch
    Return 1 ; TRUE
EndFunc

Func _PadSleep($bSleep)
    If Not $g_bSleepOff Or Not $g_bHidEnabled Then Return
    $g_iPadWakeTry = 0
    If _HidSend(0xF6, 1) Then
        $g_bPadAsleep = True
        _Log("Pad-Licht aus (Befehl gesendet)")
    Else
        _Log("Pad-Licht aus: Pad nicht erreichbar")
    EndIf
EndFunc

; nach dem Aufwachen ist das Pad evtl. noch nicht wieder da: einige Male versuchen
Func _PadWakeLater()
    If Not $g_bPadAsleep Then Return
    $g_iPadWakeTry = 15
    $g_hPadWake = 0
EndFunc

Func _PowerWork()
    If $g_iPadWakeTry <= 0 Then Return
    If $g_hPadWake <> 0 And TimerDiff($g_hPadWake) < 1000 Then Return
    $g_hPadWake = TimerInit()
    $g_iPadWakeTry -= 1
    $g_hHidRetry = 0 ; sofort neu suchen
    If _HidSend(0xF6, 0) Then
        $g_bPadAsleep = False
        $g_iPadWakeTry = 0
        _Log("Pad-Licht wieder an")
    EndIf
EndFunc

; ---- Musik-Modus -----------------------------------------------------------------
; Liest den Pegel des Standard-Ausgabegeräts (wie die Pegelanzeige im Windows-Mixer)
; über IAudioMeterInformation und schickt ihn ~30x pro Sekunde ans Pad.

Func _MusicToggle()
    $g_bMusic = Not $g_bMusic
    TrayItemSetState($g_idTrayMusic, _IIf($g_bMusic, $TRAY_CHECKED, $TRAY_UNCHECKED))
    If $g_bMusic Then
        _Log("Musik-Modus an")
        $g_oMeter = 0
        AdlibRegister("_MusicTick", 25)
    Else
        _Log("Musik-Modus aus")
        AdlibUnRegister("_MusicTick")
        $g_oMeter = 0
        ; das Pad schaltet nach 0,6 s ohne Pegel von selbst zurück
    EndIf
EndFunc

; Pegelmesser des aktuellen Standard-Lautsprechers holen (alle 3 s neu, falls z.B. Kopfhörer angesteckt)
Func _MusicMeter()
    If IsObj($g_oMeter) And TimerDiff($g_hMeterAge) < 3000 Then Return $g_oMeter
    $g_oMeter = 0
    $g_hMeterAge = TimerInit()
    Local $oEnum = ObjCreateInterface("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}", $sTagMMDeviceEnum)
    If Not IsObj($oEnum) Then Return 0
    Local $pDev = 0
    If $oEnum.GetDefaultAudioEndpoint(0, 1, $pDev) <> 0 Or Not $pDev Then Return 0 ; eRender, eMultimedia
    Local $oDev = ObjCreateInterface($pDev, "{D666063F-1587-4E43-81F1-B948E807363F}", $sTagMMDevice)
    If Not IsObj($oDev) Then Return 0
    Local $tIid = DllStructCreate("byte[16]")
    DllCall("ole32.dll", "long", "CLSIDFromString", "wstr", "{C02216F6-8C67-4B5B-9D00-D008E73E0064}", "struct*", $tIid)
    Local $pMeter = 0
    If $oDev.Activate($tIid, 23, 0, $pMeter) <> 0 Or Not $pMeter Then Return 0 ; CLSCTX_ALL
    $g_oMeter = ObjCreateInterface($pMeter, "{C02216F6-8C67-4B5B-9D00-D008E73E0064}", $sTagAudioMeter)
    Return $g_oMeter
EndFunc

Func _MusicTick()
    If Not $g_bMusic Or Not $g_bHidEnabled Or $g_bPadAsleep Then Return
    Local $oM = _MusicMeter()
    Local $fL = 0, $fR = 0
    If IsObj($oM) Then
        Local $iCh = 0
        $oM.GetMeteringChannelCount($iCh)
        If $iCh >= 2 Then
            Local $tP = DllStructCreate("float[" & $iCh & "]")
            If $oM.GetChannelsPeakValues($iCh, $tP) = 0 Then
                $fL = DllStructGetData($tP, 1, 1)
                $fR = DllStructGetData($tP, 1, 2)
            EndIf
        Else
            Local $fP = 0
            If $oM.GetPeakValue($fP) = 0 Then
                $fL = $fP
                $fR = $fP
            EndIf
        EndIf
    EndIf
    Local $fE = ($fL + $fR) / 2

    ; --- Dynamik: Pegel relativ zum gerade üblichen Bereich (Boden .. Maximum) ---
    If $fE < $g_fMusFloor Then
        $g_fMusFloor = $fE                              ; Boden folgt Pausen sofort
    Else
        $g_fMusFloor += ($fE - $g_fMusFloor) * 0.004    ; und steigt nur langsam
    EndIf
    If $fE > $g_fMusMax Then
        $g_fMusMax = $fE
    Else
        $g_fMusMax *= 0.997                            ; Maximum sinkt langsam (leise Stellen werden größer)
    EndIf
    If $g_fMusMax < 0.03 Then $g_fMusMax = 0.03
    Local $fLo = $g_fMusFloor * 0.85, $fSpan = $g_fMusMax - $fLo
    If $fSpan < 0.02 Then $fSpan = 0.02
    Local $iL = _MusicLevel(($fL - $fLo) / $fSpan), $iR = _MusicLevel(($fR - $fLo) / $fSpan)

    ; --- Beat: deutlich lauter als der Schnitt der letzten ~0,5 s und ansteigend ---
    Local $iBeat = 0
    If $fE > $g_fMusAvg * 1.3 And $fE > $g_fMusPrev And $fE > 0.02 And ($g_hMusBeat = 0 Or TimerDiff($g_hMusBeat) > 150) Then
        $iBeat = 1
        $g_hMusBeat = TimerInit()
        $g_fMusHue += 23                                ; Farbsprung im Takt
    EndIf
    $g_fMusAvg += ($fE - $g_fMusAvg) * 0.07
    $g_fMusPrev = $fE
    $g_fMusHue += 0.35 + $fE * 2                        ; Farbe wandert, bei lauter Musik schneller
    If $g_fMusHue >= 256 Then $g_fMusHue -= 256

    ; innen: aktueller Pegel links/rechts; außen: der vorherige innere Wert (wandert nach außen)
    Local $aNew[4] = [_MusicFall($g_aMusicLvl[0], Int($g_aMusicLvl[1] * 0.92)), _MusicFall($g_aMusicLvl[1], $iL), _
            _MusicFall($g_aMusicLvl[2], $iR), _MusicFall($g_aMusicLvl[3], Int($g_aMusicLvl[2] * 0.92))]
    $g_aMusicLvl = $aNew
    _HidSend(0xF7, $aNew[0], $aNew[1], $aNew[2], $aNew[3], $iBeat, Int($g_fMusHue))
EndFunc

Func _MusicLevel($f)
    If $f <= 0 Then Return 0
    If $f > 1 Then $f = 1
    Return Int(($f ^ 0.8) * 255)
EndFunc

; sofort hoch, schnell wieder runter (wirkt knackiger)
Func _MusicFall($iOld, $iNew)
    If $iNew >= $iOld Then Return $iNew
    Local $i = $iOld - 32
    If $i < $iNew Then $i = $iNew
    Return $i
EndFunc

Func _TraySleepToggle()
    $g_bSleepOff = Not $g_bSleepOff
    IniWrite($g_sIni, "Allgemein", "LichtAusImStandby", _IIf($g_bSleepOff, "1", "0"))
    TrayItemSetState($g_idTraySleep, _IIf($g_bSleepOff, $TRAY_CHECKED, $TRAY_UNCHECKED))
EndFunc

Func _TrayAutostart()
    Local $sLnk = _AutostartLink()
    If FileExists($sLnk) Then
        FileDelete($sLnk)
        TrayItemSetState($g_idTrayAutostart, $TRAY_UNCHECKED)
    Else
        If @Compiled Then
            FileCreateShortcut(@ScriptFullPath, $sLnk, @ScriptDir)
        Else
            FileCreateShortcut(@AutoItExe, $sLnk, @ScriptDir, '"' & @ScriptFullPath & '"')
        EndIf
        TrayItemSetState($g_idTrayAutostart, $TRAY_CHECKED)
    EndIf
EndFunc

Func _Quit()
    If $g_bMusic Then _MusicToggle()
    _UnregisterAll()
    _HidClose()
    If $g_hHidDll <> -1 Then
        DllCall($g_hHidDll, "int:cdecl", "hid_exit")
        DllClose($g_hHidDll)
    EndIf
    Exit
EndFunc

; =============================================================================
;  Verbindung zum Macropad (RAW HID) - braucht die Firmware "mat" mit Farbsteuerung
; =============================================================================

; Protokoll für die Fehlersuche: %APPDATA%\MacropadTool\MacropadTool.log
Func _Log($s)
    If Not $g_bLog Then Return
    FileWriteLine($g_sIniDir & "\MacropadTool.log", @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC & "." & @MSEC & "  " & $s)
EndFunc

; ---- Verbindung zum Pad über hidapi.dll (https://github.com/libusb/hidapi) ----
; 64 Bit: hidapi.dll, 32 Bit: hidapi_x86.dll, jeweils neben dem Skript.
; Alle hidapi-Funktionen sind cdecl, darum ":cdecl" bei jedem Aufruf.
Func _HidDllPath()
    Return @ScriptDir & "\" & _IIf(@AutoItX64, "hidapi.dll", "hidapi_x86.dll")
EndFunc

Func _HidOpen()
    If Not $g_bHidEnabled Then Return False
    If $g_hHid Then Return True
    ; fehlt das Pad, nicht bei jedem Aufruf neu suchen
    If $g_hHidRetry <> 0 And TimerDiff($g_hHidRetry) < 3000 Then Return False
    $g_hHidRetry = TimerInit()

    If $g_hHidDll = -1 Then
        If Not FileExists(_HidDllPath()) Then
            _Log("HID: " & _HidDllPath() & " fehlt")
            Return False
        EndIf
        $g_hHidDll = DllOpen(_HidDllPath())
        If $g_hHidDll = -1 Then
            _Log("HID: " & _HidDllPath() & " lässt sich nicht laden (falsche Bit-Version?)")
            Return False
        EndIf
        DllCall($g_hHidDll, "int:cdecl", "hid_init")
        _Log("HID: hidapi geladen (" & _IIf(@AutoItX64, "64", "32") & " Bit)")
    EndIf

    ; Absturzschutz: stürzt das Tool hier ab, schaltet es die Pad-Verbindung beim nächsten Start ab
    IniWrite($g_sIni, "Allgemein", "HidPruefung", "1")
    Local $a = DllCall($g_hHidDll, "ptr:cdecl", "hid_enumerate", "ushort", 0x32AC, "ushort", 0x0013)
    If @error Then Return _HidOpenDone("hid_enumerate nicht aufrufbar")
    Local $pFirst = $a[0], $p = $a[0], $t, $n = 0
    While $p
        $n += 1
        $t = DllStructCreate("ptr path;ushort vid;ushort pid;ptr serial;ushort rel;ptr manu;ptr prod;ushort page;ushort usage;int iface;ptr next", $p)
        _Log("HID:   Schnittstelle " & DllStructGetData($t, "iface") & ", UsagePage 0x" & Hex(DllStructGetData($t, "page"), 4) & ", Usage 0x" & Hex(DllStructGetData($t, "usage"), 2))
        If DllStructGetData($t, "page") = 0xFF60 And DllStructGetData($t, "usage") = 0x61 Then
            $a = DllCall($g_hHidDll, "ptr:cdecl", "hid_open_path", "ptr", DllStructGetData($t, "path"))
            If Not @error Then $g_hHid = $a[0]
            If $g_hHid Then ExitLoop
            _Log("HID:   hid_open_path fehlgeschlagen")
        EndIf
        $p = DllStructGetData($t, "next")
    WEnd
    If $pFirst Then DllCall($g_hHidDll, "none:cdecl", "hid_free_enumeration", "ptr", $pFirst)
    If $g_hHid Then
        $g_hHidRetry = 0
        $g_bNumpadSync = True ; Ziffernblock-Einstellung beim nächsten Senden mitschicken
        Return _HidOpenDone("verbunden")
    EndIf
    If $n = 0 Then Return _HidOpenDone("Macropad nicht gefunden")
    Return _HidOpenDone("RAW-HID-Schnittstelle fehlt (neue Firmware geflasht?)")
EndFunc

Func _HidOpenDone($sMsg)
    _Log("HID: " & $sMsg)
    ; verbunden: Absturzschutz bleibt bis zum ersten erfolgreichen Senden an
    If $g_hHid = 0 Then IniWrite($g_sIni, "Allgemein", "HidPruefung", "0")
    Return $g_hHid <> 0
EndFunc

Func _HidClose()
    If $g_hHid And $g_hHidDll <> -1 Then DllCall($g_hHidDll, "none:cdecl", "hid_close", "ptr", $g_hHid)
    $g_hHid = 0
EndFunc

; Einen Befehl ans Pad schicken (Byte 0 = Befehl F0..F5, siehe keymap.c)
Func _HidSend($b0, $b1 = 0, $b2 = 0, $b3 = 0, $b4 = 0, $b5 = 0, $b6 = 0)
    Local $aB[7] = [$b0, $b1, $b2, $b3, $b4, $b5, $b6]
    Local $t, $a
    For $iTry = 1 To 2
        If Not _HidOpen() Then Return False
        If $g_bNumpadSync And $b0 <> 0xF8 And $b0 <> 0xF9 Then
            $g_bNumpadSync = False
            If _HidSend(0xF8, _IIf($g_bNumpad, 1, 0)) And _LightModeSend() Then
                _Log("Ziffernblock und Licht-Modus ans Pad übertragen: " & _IIf($g_bNumpad, "an", "aus") & ", Modus " & $g_iLightMode & ", " & $g_iLightSecs & " s")
            Else
                $g_bNumpadSync = True
            EndIf
        EndIf
        $t = DllStructCreate("byte[33]") ; Byte 1 = Report-ID 0, dann 32 Datenbytes
        For $j = 0 To 6
            DllStructSetData($t, 1, BitAND($aB[$j], 0xFF), $j + 2)
        Next
        $a = DllCall($g_hHidDll, "int:cdecl", "hid_write", "ptr", $g_hHid, "struct*", $t, "ulong_ptr", 33)
        If Not @error Then
            If $a[0] > 0 Then
                If IniRead($g_sIni, "Allgemein", "HidPruefung", "0") = "1" Then
                    IniWrite($g_sIni, "Allgemein", "HidPruefung", "0")
                    _Log("HID: erster Befehl gesendet, alles ok")
                EndIf
                Return True
            EndIf
        EndIf
        ; Pad abgesteckt oder neu geflasht: Verbindung neu aufbauen
        _Log("HID: Senden von 0x" & Hex($b0, 2) & " fehlgeschlagen, verbinde neu")
        _HidClose()
        IniWrite($g_sIni, "Allgemein", "HidPruefung", "0")
        $g_hHidRetry = 0
    Next
    Return False
EndFunc

; ---- Licht pro Taste (in der INI im Abschnitt [Licht]: "Modus,RRGGBB") ----
Func _LightGet($iLayer, $iKey)
    Local $s = IniRead($g_sIni, "Licht", _Section($iLayer, $iKey), "0,000000")
    Local $a = StringSplit($s, ",", 2)
    Local $r[2] = [Int($a[0]), 0]
    If UBound($a) > 1 Then $r[1] = Dec(StringStripWS($a[1], 3))
    If $r[0] < 0 Or $r[0] > 2 Then $r[0] = 0
    Return $r
EndFunc

Func _LightSet($iLayer, $iKey, $iMode, $iColor)
    IniWrite($g_sIni, "Licht", _Section($iLayer, $iKey), $iMode & "," & Hex($iColor, 6))
EndFunc

Func _LightSend($iLayer, $iKey)
    Local $a = _LightGet($iLayer, $iKey)
    Return _HidSend(0xF3, $iLayer, $iKey, $a[0], BitAND(BitShift($a[1], 16), 0xFF), BitAND(BitShift($a[1], 8), 0xFF), BitAND($a[1], 0xFF))
EndFunc

; eine Taste senden und im Pad dauerhaft speichern
Func _LightApply($iLayer, $iKey)
    If Not _LightSend($iLayer, $iKey) Then Return False
    Return _HidSend(0xF4)
EndFunc

; alle Farben + Helligkeit aus der INI ans Pad (z.B. nach Import oder neuem Flashen)
Func _NumpadToggle()
    $g_bNumpad = Not $g_bNumpad
    IniWrite($g_sIni, "Allgemein", "Ziffernblock", _IIf($g_bNumpad, "1", "0"))
    TrayItemSetState($g_idTrayNumpad, _IIf($g_bNumpad, $TRAY_CHECKED, $TRAY_UNCHECKED))
    _Log("Ziffernblock auf Ebene 1: " & _IIf($g_bNumpad, "an", "aus"))
    $g_bNumpadSync = False
    $g_hHidRetry = 0
    If _HidSend(0xF8, _IIf($g_bNumpad, 1, 0)) Then
        _Log("Ziffernblock-Einstellung ans Pad übertragen")
    Else
        _Log("Ziffernblock-Einstellung: Pad nicht erreichbar")
        $g_bNumpadSync = True ; beim nächsten Verbinden nachholen
        TrayTip("MacropadTool", _T("Gespeichert, aber das Pad ist nicht erreichbar. Wird beim nächsten Verbinden übertragen."), 5, 2)
    EndIf
    $g_bGridDirty = True
EndFunc

; Licht-Modus ans Pad (Zeit in 5-s-Schritten, 5 s .. 21 min)
Func _LightModeSend()
    Local $iSteps = Round($g_iLightSecs / 5)
    If $iSteps < 1 Then $iSteps = 1
    If $iSteps > 254 Then $iSteps = 254
    Return _HidSend(0xF9, $g_iLightMode, $iSteps)
EndFunc

Func _LightSyncAll()
    For $l = 0 To 3
        For $k = 0 To 19
            If Not _KeyValid($l, $k) Then ContinueLoop
            If Not _LightSend($l, $k) Then Return False
        Next
    Next
    If Not _HidSend(0xF4) Then Return False
    If Not _LightModeSend() Then Return False
    Return _HidSend(0xF2, Int(IniRead($g_sIni, "Allgemein", "Helligkeit", "160")), 1)
EndFunc

Func _LightModeOf($sText)
    For $i = 0 To 2
        If $g_aLightText[$i] = $sText Then Return $i
    Next
    Return -1
EndFunc

; Text gut lesbar auf einer Hintergrundfarbe?
Func _TextOn($iColor)
    Local $r = BitAND(BitShift($iColor, 16), 0xFF), $g = BitAND(BitShift($iColor, 8), 0xFF), $b = BitAND($iColor, 0xFF)
    If $r * 0.299 + $g * 0.587 + $b * 0.114 > 165 Then Return 0x111827
    Return 0xFFFFFF
EndFunc

Func _LightShow($iLayer, $iKey, $idMode, $idSwatch)
    Local $a = _LightGet($iLayer, $iKey)
    ; führendes "|" ersetzt die Liste, sonst würde der Eintrag doppelt angehängt
    GUICtrlSetData($idMode, "|" & $g_aLightText[0] & "|" & $g_aLightText[1] & "|" & $g_aLightText[2], $g_aLightText[$a[0]])
    Local $iShow = $g_aPadColor[$iLayer]
    If $a[0] = 1 Then $iShow = $a[1]
    If $a[0] = 2 Then $iShow = 0x1F2937
    GUICtrlSetBkColor($idSwatch, $iShow)
EndFunc

; =============================================================================
;  Sprache
; =============================================================================
Func _LangInit()
    Local $sIni = @AppDataDir & "\MacropadTool\MacropadTool.ini"
    Local $sLang = IniRead($sIni, "Allgemein", "Sprache", "")
    If $sLang = "" Then
        ; Standard: Sprache von Windows
        Switch StringRight(@OSLang, 2)
            Case "07"
                $sLang = "de"
            Case "0A"
                $sLang = "es"
            Case "10"
                $sLang = "it"
            Case "0C"
                $sLang = "fr"
            Case Else
                $sLang = "en"
        EndSwitch
    EndIf
    If _LangIndex($sLang) < 0 Then $sLang = "en"
    $g_sLang = $sLang
    $g_oTr = ObjCreate("Scripting.Dictionary")
    If $g_sLang = "de" Then Return ; Deutsch ist der Originaltext
    ; Spalte in der Tabelle: de=0, en=1, es=2, it=3, fr=4
    Local $iPick = _LangIndex($g_sLang) ; Liste: en=0, de=1, es=2, it=3, fr=4
    If $iPick = 0 Then $iPick = 1
    Local $aT = _LangTable()
    For $i = 0 To UBound($aT) - 1
        $g_oTr.Item($aT[$i][0]) = $aT[$i][$iPick]
    Next
EndFunc

Func _LangIndex($sCode)
    For $i = 0 To 4
        If $g_aLangCodes[$i] = $sCode Then Return $i
    Next
    Return -1
EndFunc

Func _MpJoinLang()
    Local $s = ""
    For $i = 0 To 4
        $s &= "|" & $g_aLangNames[$i]
    Next
    Return $s
EndFunc

; Übersetzung eines deutschen Originaltexts
Func _T($s)
    If IsObj($g_oTr) Then
        If $g_oTr.Exists($s) Then Return $g_oTr.Item($s)
    EndIf
    Return $s
EndFunc

; angezeigten Zustand ("maximized" usw.) zurück in den internen deutschen Wert
Func _StateKey($sShown)
    Local $a[3] = ["normal", "maximiert", "minimiert"]
    For $i = 0 To 2
        If _T($a[$i]) = $sShown Then Return $a[$i]
    Next
    Return "normal"
EndFunc

Func _TrayLang()
    For $i = 0 To 4
        If @TRAY_ID = $g_aTrayLang[$i] Then _LangSwitch($g_aLangCodes[$i], $g_bSettingsOpen)
    Next
EndFunc

; Sprache speichern und das Tool neu starten (alle Texte neu aufbauen)
Func _LangSwitch($sCode, $bReopenSettings)
    If $sCode = $g_sLang Then Return
    IniWrite($g_sIni, "Allgemein", "Sprache", $sCode)
    _Log("Sprache: " & $sCode & ", Neustart")
    Local $sArgs = " /neustart" & _IIf($bReopenSettings, " /einstellungen", "")
    If @Compiled Then
        Run('"' & @AutoItExe & '"' & $sArgs, @ScriptDir)
    Else
        Run('"' & @AutoItExe & '" "' & @ScriptFullPath & '"' & $sArgs, @ScriptDir)
    EndIf
    _Quit()
EndFunc

Func _About()
    MsgBox(64, _T("Über MacropadTool"), "MacropadTool " & $g_sVersion & @CRLF & @CRLF & _
            _T("Systray-Werkzeug für das Framework Laptop 16 RGB Macropad: Programme, Fenster-Szenen und Tastenbeleuchtung.") & @CRLF & @CRLF & _
            _T("Idee und Anregungen: Roland Huber, mit seinem Video „Framework 16 with Modified Macro Pad“ und seinen Beiträgen im Framework-Forum. Danke!") & @CRLF & _
            "https://www.youtube.com/watch?v=_tV2mSwzBRE" & @CRLF & _
            "https://community.frame.work/t/custom-qmk-firmware-for-macropad/51466" & @CRLF & @CRLF & _
            _T("Lizenz: MIT. Pad-Verbindung über hidapi (libusb/hidapi)."))
EndFunc

; Übersetzungstabelle: Deutsch (Original) | English | Español | Italiano | Français
Func _LangTable()
    Local $a[138][5], $i = 0
    _LT($a, $i, "MacropadTool läuft bereits (siehe Infobereich der Taskleiste).", "MacropadTool is already running (see the taskbar notification area).", "MacropadTool ya se está ejecutando (ver el área de notificación).", "MacropadTool è già in esecuzione (vedi l'area di notifica).", "MacropadTool est déjà lancé (voir la zone de notification).")
    _LT($a, $i, "Tastenüberwachung aktiv", "Key monitoring active", "Supervisión de teclas activa", "Monitoraggio tasti attivo", "Surveillance des touches active")
    _LT($a, $i, "Einstellungen ...", "Settings ...", "Ajustes ...", "Impostazioni ...", "Paramètres ...")
    _LT($a, $i, "Alle Fenster auf Hauptbildschirm", "All windows to main screen", "Todas las ventanas a la pantalla principal", "Tutte le finestre sullo schermo principale", "Toutes les fenêtres sur l'écran principal")
    _LT($a, $i, "Einstellungen exportieren ...", "Export settings ...", "Exportar ajustes ...", "Esporta impostazioni ...", "Exporter les paramètres ...")
    _LT($a, $i, "Einstellungen importieren ...", "Import settings ...", "Importar ajustes ...", "Importa impostazioni ...", "Importer les paramètres ...")
    _LT($a, $i, "Licht", "Light", "Luz", "Luce", "Lumière")
    _LT($a, $i, "Immer an", "Always on", "Siempre encendida", "Sempre accesa", "Toujours allumée")
    _LT($a, $i, "Aus nach Zeit", "Off after time", "Apagar tras un tiempo", "Spegni dopo un tempo", "Éteindre après un délai")
    _LT($a, $i, "Dunkel-Modus (erst Ebene wählen)", "Dark mode (choose layer first)", "Modo oscuro (elegir capa primero)", "Modalità scura (prima scegli il livello)", "Mode sombre (choisir d'abord la couche)")
    _LT($a, $i, "Immer an: Licht leuchtet dauernd.", "Always on: the light stays on.", "Siempre encendida: la luz no se apaga.", "Sempre accesa: la luce resta accesa.", "Toujours allumée : la lumière reste allumée.")
    _LT($a, $i, "Aus nach Zeit: Licht geht nach der eingestellten Zeit ohne Tastendruck aus, Tasten funktionieren immer.", "Off after time: the light goes off after the set time without a key press; keys always work.", "Apagar tras un tiempo: la luz se apaga tras el tiempo indicado sin pulsar; las teclas siempre funcionan.", "Spegni dopo un tempo: la luce si spegne dopo il tempo impostato senza pressioni; i tasti funzionano sempre.", "Éteindre après un délai : la lumière s'éteint après le délai sans appui ; les touches fonctionnent toujours.")
    _LT($a, $i, "Dunkel-Modus: Ist das Pad dunkel, weckt der erste Druck nur das Licht. Ebenen-Tasten wechseln die Ebene, danach sind die Tasten aktiv.", "Dark mode: while the pad is dark, the first press only wakes the light. Layer keys switch the layer; after that the keys are active.", "Modo oscuro: con el pad apagado, la primera pulsación solo enciende la luz. Las teclas de capa cambian la capa; después las teclas están activas.", "Modalità scura: a pad spento, la prima pressione accende solo la luce. I tasti livello cambiano livello; poi i tasti sono attivi.", "Mode sombre : pad éteint, le premier appui ne fait qu'allumer. Les touches de couche changent de couche ; ensuite les touches sont actives.")
    _LT($a, $i, "nach", "after", "tras", "dopo", "après")
    _LT($a, $i, "Sekunden", "seconds", "segundos", "secondi", "secondes")
    _LT($a, $i, "Licht-Modus im Pad gespeichert.", "Light mode saved in the pad.", "Modo de luz guardado en el pad.", "Modalità luce salvata nel pad.", "Mode d'éclairage enregistré dans le pad.")
    _LT($a, $i, "Ebene 1 als Ziffernblock (Numpad)", "Layer 1 as number pad", "Capa 1 como teclado numérico", "Livello 1 come tastierino numerico", "Couche 1 en pavé numérique")
    _LT($a, $i, "Ziffernblock", "Number pad", "Teclado numérico", "Tastierino numerico", "Pavé numérique")
    _LT($a, $i, "Aktionen dieser Ebene sind aus. Umschalten im Tray-Menü.", "Actions on this layer are off. Switch in the tray menu.", "Las acciones de esta capa están desactivadas. Cambiar en el menú de bandeja.", "Le azioni di questo livello sono disattivate. Cambia nel menu tray.", "Les actions de cette couche sont désactivées. Basculer dans le menu de la barre.")
    _LT($a, $i, "Gespeichert, aber das Pad ist nicht erreichbar. Wird beim nächsten Verbinden übertragen.", "Saved, but the pad is not reachable. It will be sent on the next connection.", "Guardado, pero el pad no está disponible. Se enviará en la próxima conexión.", "Salvato, ma il pad non è raggiungibile. Verrà inviato alla prossima connessione.", "Enregistré, mais le pad est injoignable. Sera transmis à la prochaine connexion.")
    _LT($a, $i, "Musik-Modus (Sound auf dem Pad)", "Music mode (sound on the pad)", "Modo música (sonido en el pad)", "Modalità musica (suono sul pad)", "Mode musique (son sur le pad)")
    _LT($a, $i, "Pad-Licht aus bei Standby / Bildschirm aus", "Pad light off on standby / screen off", "Luz del pad apagada en reposo / pantalla apagada", "Luce del pad spenta in standby / schermo spento", "Lumière du pad éteinte en veille / écran éteint")
    _LT($a, $i, "Mit Windows starten", "Start with Windows", "Iniciar con Windows", "Avvia con Windows", "Démarrer avec Windows")
    _LT($a, $i, "Beenden", "Exit", "Salir", "Esci", "Quitter")
    _LT($a, $i, "Die Verbindung zum Pad hat beim letzten Mal einen Absturz verursacht und ist jetzt aus.", "The connection to the pad caused a crash last time and is now switched off.", "La conexión con el pad provocó un fallo la última vez y ahora está desactivada.", "La connessione al pad ha causato un arresto l'ultima volta ed è ora disattivata.", "La connexion au pad a provoqué un plantage la dernière fois et est maintenant désactivée.")
    _LT($a, $i, "Einschalten in den Einstellungen. Details: MacropadTool.log", "Switch it on in the settings. Details: MacropadTool.log", "Actívala en los ajustes. Detalles: MacropadTool.log", "Attivala nelle impostazioni. Dettagli: MacropadTool.log", "À réactiver dans les paramètres. Détails : MacropadTool.log")
    _LT($a, $i, "Diese Kombinationen sind schon von einem anderen Programm belegt:", "These combinations are already used by another program:", "Estas combinaciones ya las usa otro programa:", "Queste combinazioni sono già usate da un altro programma:", "Ces combinaisons sont déjà utilisées par un autre programme :")
    _LT($a, $i, "MacropadTool - aktiv", "MacropadTool - active", "MacropadTool - activo", "MacropadTool - attivo", "MacropadTool - actif")
    _LT($a, $i, "MacropadTool - AUS", "MacropadTool - OFF", "MacropadTool - DESACTIVADO", "MacropadTool - SPENTO", "MacropadTool - DÉSACTIVÉ")
    _LT($a, $i, "Konnte nicht starten:", "Could not start:", "No se pudo iniciar:", "Impossibile avviare:", "Impossible de démarrer :")
    _LT($a, $i, "Einstellungen exportieren", "Export settings", "Exportar ajustes", "Esporta impostazioni", "Exporter les paramètres")
    _LT($a, $i, "Einstellungen (*.ini)", "Settings (*.ini)", "Ajustes (*.ini)", "Impostazioni (*.ini)", "Paramètres (*.ini)")
    _LT($a, $i, "Exportiert nach:", "Exported to:", "Exportado a:", "Esportato in:", "Exporté vers :")
    _LT($a, $i, "Export fehlgeschlagen.", "Export failed.", "La exportación ha fallado.", "Esportazione non riuscita.", "L'export a échoué.")
    _LT($a, $i, "Bitte zuerst das Einstellungsfenster schließen.", "Please close the settings window first.", "Cierra primero la ventana de ajustes.", "Chiudi prima la finestra delle impostazioni.", "Veuillez d'abord fermer la fenêtre des paramètres.")
    _LT($a, $i, "Einstellungen importieren", "Import settings", "Importar ajustes", "Importa impostazioni", "Importer les paramètres")
    _LT($a, $i, "Das ist keine gültige Einstellungsdatei.", "This is not a valid settings file.", "No es un archivo de ajustes válido.", "Non è un file di impostazioni valido.", "Ce n'est pas un fichier de paramètres valide.")
    _LT($a, $i, "Aktuelle Einstellungen durch diese Datei ersetzen?", "Replace the current settings with this file?", "¿Reemplazar los ajustes actuales por este archivo?", "Sostituire le impostazioni attuali con questo file?", "Remplacer les paramètres actuels par ce fichier ?")
    _LT($a, $i, "Tipp: vorher exportieren, um die aktuellen Einstellungen zu sichern.", "Tip: export first to back up the current settings.", "Consejo: exporta antes para guardar los ajustes actuales.", "Suggerimento: esporta prima per salvare le impostazioni attuali.", "Astuce : exportez d'abord pour sauvegarder les paramètres actuels.")
    _LT($a, $i, "Einstellungen importiert (Sicherung: MacropadTool.ini.bak).", "Settings imported (backup: MacropadTool.ini.bak).", "Ajustes importados (copia: MacropadTool.ini.bak).", "Impostazioni importate (backup: MacropadTool.ini.bak).", "Paramètres importés (sauvegarde : MacropadTool.ini.bak).")
    _LT($a, $i, "Import fehlgeschlagen.", "Import failed.", "La importación ha fallado.", "Importazione non riuscita.", "L'import a échoué.")
    _LT($a, $i, "außerhalb!", "off-screen!", "¡fuera de pantalla!", "fuori schermo!", "hors écran !")
    _LT($a, $i, "Hauptbildschirm", "Main screen", "Pantalla principal", "Schermo principale", "Écran principal")
    _LT($a, $i, "Alle Fenster sind schon auf dem Hauptbildschirm.", "All windows are already on the main screen.", "Todas las ventanas ya están en la pantalla principal.", "Tutte le finestre sono già sullo schermo principale.", "Toutes les fenêtres sont déjà sur l'écran principal.")
    _LT($a, $i, " Fenster auf den Hauptbildschirm geholt.", " window(s) moved to the main screen.", " ventana(s) movida(s) a la pantalla principal.", " finestra/e spostata/e sullo schermo principale.", " fenêtre(s) déplacée(s) sur l'écran principal.")
    _LT($a, $i, "Oben die Ebene wählen, dann eine Taste anklicken.", "Choose the layer at the top, then click a key.", "Elige la capa arriba y luego haz clic en una tecla.", "Scegli il livello in alto, poi clicca un tasto.", "Choisissez la couche en haut, puis cliquez sur une touche.")
    _LT($a, $i, "Ebene ", "Layer ", "Capa ", "Livello ", "Couche ")
    _LT($a, $i, "Name", "Name", "Nombre", "Nome", "Nom")
    _LT($a, $i, "Aktionen (mehrere = Szene). Unterstes Fenster liegt am Ende ganz vorne.", "Actions (several = scene). The bottom window ends up in front.", "Acciones (varias = escena). La ventana de abajo queda al frente.", "Azioni (più azioni = scena). La finestra in fondo finisce davanti.", "Actions (plusieurs = scène). La fenêtre du bas finit au premier plan.")
    _LT($a, $i, "Programm|X|Y|Breite|Höhe|Zustand|Offenes nutzen", "Program|X|Y|Width|Height|State|Reuse open", "Programa|X|Y|Ancho|Alto|Estado|Usar abierta", "Programma|X|Y|Larghezza|Altezza|Stato|Usa aperta", "Programme|X|Y|Largeur|Hauteur|État|Réutiliser")
    _LT($a, $i, "Mehrfachauswahl mit Strg/Shift-Klick.", "Multi-select with Ctrl/Shift+click.", "Selección múltiple con Ctrl/Mayús+clic.", "Selezione multipla con Ctrl/Maiusc+clic.", "Sélection multiple avec Ctrl/Maj+clic.")
    _LT($a, $i, "Entf = löschen   Enter/F2/Doppelklick = bearbeiten", "Del = delete   Enter/F2/double-click = edit", "Supr = eliminar   Intro/F2/doble clic = editar", "Canc = elimina   Invio/F2/doppio clic = modifica", "Suppr = supprimer   Entrée/F2/double-clic = modifier")
    _LT($a, $i, "Strg+↑/↓ = verschieben   Einfg = neues Programm   Strg+A = alle", "Ctrl+↑/↓ = move   Ins = new program   Ctrl+A = all", "Ctrl+↑/↓ = mover   Insert = nuevo programa   Ctrl+A = todo", "Ctrl+↑/↓ = sposta   Ins = nuovo programma   Ctrl+A = tutto", "Ctrl+↑/↓ = déplacer   Inser = nouveau programme   Ctrl+A = tout")
    _LT($a, $i, "+  Aus offenen Fenstern ...", "+  From open windows ...", "+  De ventanas abiertas ...", "+  Da finestre aperte ...", "+  Depuis les fenêtres ouvertes ...")
    _LT($a, $i, "+  Programm ...", "+  Program ...", "+  Programa ...", "+  Programma ...", "+  Programme ...")
    _LT($a, $i, "Bearbeiten", "Edit", "Editar", "Modifica", "Modifier")
    _LT($a, $i, "Entfernen", "Remove", "Quitar", "Rimuovi", "Supprimer")
    _LT($a, $i, "▶  Taste jetzt ausführen", "▶  Run key now", "▶  Ejecutar tecla ahora", "▶  Esegui tasto ora", "▶  Exécuter la touche")
    _LT($a, $i, "Licht dieser Taste", "Light of this key", "Luz de esta tecla", "Luce di questo tasto", "Lumière de cette touche")
    _LT($a, $i, "So leuchtet die Taste am Pad. Klicken = Farbe wählen.", "This is how the key lights up on the pad. Click = choose color.", "Así se ilumina la tecla en el pad. Clic = elegir color.", "Così si illumina il tasto sul pad. Clic = scegli colore.", "Voici la couleur de la touche sur le pad. Clic = choisir la couleur.")
    _LT($a, $i, "Farbe ...", "Color ...", "Color ...", "Colore ...", "Couleur ...")
    _LT($a, $i, "Helligkeit", "Brightness", "Brillo", "Luminosità", "Luminosité")
    _LT($a, $i, "Alles ans Pad senden", "Send all to pad", "Enviar todo al pad", "Invia tutto al pad", "Tout envoyer au pad")
    _LT($a, $i, "Alle Farben und die Helligkeit aus diesem Tool ins Pad schreiben (z.B. nach Import oder neuem Flashen).", "Write all colors and the brightness from this tool to the pad (e.g. after an import or reflashing).", "Escribe todos los colores y el brillo en el pad (p. ej. tras importar o volver a flashear).", "Scrive tutti i colori e la luminosità nel pad (ad es. dopo un'importazione o un nuovo flash).", "Écrit toutes les couleurs et la luminosité dans le pad (par ex. après un import ou un nouveau flash).")
    _LT($a, $i, "Tastentest: Tasten nur anzeigen, nichts ausführen", "Key test: only show keys, run nothing", "Prueba de teclas: solo mostrar, no ejecutar", "Test tasti: solo mostrare, non eseguire", "Test des touches : afficher seulement, ne rien exécuter")
    _LT($a, $i, "Drück eine Macropad-Taste: sie wird hier ausgewählt und blinkt.", "Press a macropad key: it gets selected here and flashes.", "Pulsa una tecla del macropad: se selecciona aquí y parpadea.", "Premi un tasto del macropad: viene selezionato qui e lampeggia.", "Appuyez sur une touche du macropad : elle est sélectionnée ici et clignote.")
    _LT($a, $i, "Pad-Beleuchtung über das Tool steuern", "Control pad lighting from the tool", "Controlar la luz del pad desde la herramienta", "Controlla la luce del pad dallo strumento", "Piloter l'éclairage du pad depuis l'outil")
    _LT($a, $i, "Schließen", "Close", "Cerrar", "Chiudi", "Fermer")
    _LT($a, $i, "Von anderem Programm belegt: ", "Used by another program: ", "Usado por otro programa: ", "Usato da un altro programma: ", "Utilisé par un autre programme : ")
    _LT($a, $i, "Hinweis: Die Tastenüberwachung ist gerade AUS (Tray-Menü).", "Note: key monitoring is currently OFF (tray menu).", "Aviso: la supervisión de teclas está DESACTIVADA (menú de bandeja).", "Nota: il monitoraggio tasti è SPENTO (menu tray).", "Remarque : la surveillance des touches est DÉSACTIVÉE (menu de la barre).")
    _LT($a, $i, "Erkannt: ", "Detected: ", "Detectado: ", "Rilevato: ", "Détecté : ")
    _LT($a, $i, "Getestet: ", "Tested: ", "Probadas: ", "Testati: ", "Testées : ")
    _LT($a, $i, " von 79 Tasten", " of 79 keys", " de 79 teclas", " di 79 tasti", " sur 79 touches")
    _LT($a, $i, "●  Pad verbunden: die gewählte Taste blinkt am Macropad weiß.", "●  Pad connected: the selected key flashes white on the macropad.", "●  Pad conectado: la tecla elegida parpadea en blanco en el macropad.", "●  Pad collegato: il tasto scelto lampeggia in bianco sul macropad.", "●  Pad connecté : la touche choisie clignote en blanc sur le macropad.")
    _LT($a, $i, "○  Pad-Beleuchtung über das Tool ist ausgeschaltet.", "○  Pad lighting control from the tool is switched off.", "○  El control de la luz del pad está desactivado.", "○  Il controllo della luce del pad è disattivato.", "○  Le pilotage de l'éclairage du pad est désactivé.")
    _LT($a, $i, "○  Pad nicht erreichbar. Ist die neue Firmware", "○  Pad not reachable. Is the new firmware", "○  Pad no disponible. ¿Está instalado el firmware", "○  Pad non raggiungibile. Il nuovo firmware", "○  Pad injoignable. Le nouveau firmware")
    _LT($a, $i, "    (mit Farbsteuerung) geflasht?", "    (with color control) flashed?", "    nuevo (con control de color)?", "    (con controllo colori) è installato?", "    (avec gestion des couleurs) est-il flashé ?")
    _LT($a, $i, "Helligkeit gemerkt, aber das Pad ist nicht erreichbar.", "Brightness saved, but the pad is not reachable.", "Brillo guardado, pero el pad no está disponible.", "Luminosità salvata, ma il pad non è raggiungibile.", "Luminosité enregistrée, mais le pad est injoignable.")
    _LT($a, $i, "Gespeichert, aber das Pad ist nicht erreichbar. Später mit Alles ans Pad senden übertragen.", "Saved, but the pad is not reachable. Transfer later with Send all to pad.", "Guardado, pero el pad no está disponible. Transfiérelo luego con Enviar todo al pad.", "Salvato, ma il pad non è raggiungibile. Trasferisci più tardi con Invia tutto al pad.", "Enregistré, mais le pad est injoignable. Transférez plus tard avec Tout envoyer au pad.")
    _LT($a, $i, "Sende Farben und Helligkeit ans Pad ...", "Sending colors and brightness to the pad ...", "Enviando colores y brillo al pad ...", "Invio colori e luminosità al pad ...", "Envoi des couleurs et de la luminosité au pad ...")
    _LT($a, $i, "Alle Farben und die Helligkeit sind im Pad gespeichert.", "All colors and the brightness are saved in the pad.", "Todos los colores y el brillo están guardados en el pad.", "Tutti i colori e la luminosità sono salvati nel pad.", "Toutes les couleurs et la luminosité sont enregistrées dans le pad.")
    _LT($a, $i, "Pad nicht erreichbar. Ist die Firmware mit Farbsteuerung geflasht?", "Pad not reachable. Is the firmware with color control flashed?", "Pad no disponible. ¿Está instalado el firmware con control de color?", "Pad non raggiungibile. Il firmware con controllo colori è installato?", "Pad injoignable. Le firmware avec gestion des couleurs est-il flashé ?")
    _LT($a, $i, "Tastentest läuft: jede Taste auf jeder Ebene einmal drücken.", "Key test running: press every key on every layer once.", "Prueba en curso: pulsa cada tecla en cada capa una vez.", "Test in corso: premi ogni tasto su ogni livello una volta.", "Test en cours : appuyez une fois sur chaque touche de chaque couche.")
    _LT($a, $i, "Getestete Tasten bekommen ein ✓.", "Tested keys get a ✓.", "Las teclas probadas reciben un ✓.", "I tasti testati ricevono un ✓.", "Les touches testées reçoivent un ✓.")
    _LT($a, $i, "Achtung: Tastenüberwachung ist AUS (Tray-Menü), es kommt nichts an.", "Warning: key monitoring is OFF (tray menu), nothing will arrive.", "Atención: la supervisión de teclas está DESACTIVADA (menú de bandeja), no llegará nada.", "Attenzione: il monitoraggio tasti è SPENTO (menu tray), non arriva nulla.", "Attention : la surveillance des touches est DÉSACTIVÉE (menu de la barre), rien n'arrivera.")
    _LT($a, $i, "Aktionen löschen", "Delete actions", "Eliminar acciones", "Elimina azioni", "Supprimer des actions")
    _LT($a, $i, " Aktionen löschen?", " actions - delete?", " acciones - ¿eliminar?", " azioni - eliminare?", " actions - supprimer ?")
    _LT($a, $i, " Aktion(en)", " action(s)", " acción(es)", " azione/i", " action(s)")
    _LT($a, $i, "(Licht aus)", "(light off)", "(luz apagada)", "(luce spenta)", "(lumière éteinte)")
    _LT($a, $i, "Das Macropad sendet hier: ", "The macropad sends here: ", "El macropad envía aquí: ", "Il macropad invia qui: ", "Le macropad envoie ici : ")
    _LT($a, $i, "Offene Fenster", "Open windows", "Ventanas abiertas", "Finestre aperte", "Fenêtres ouvertes")
    _LT($a, $i, "Fenster wählen und auf „Übernehmen“ klicken.", "Choose a window and click Apply.", "Elige una ventana y haz clic en Aplicar.", "Scegli una finestra e clicca Applica.", "Choisissez une fenêtre et cliquez sur « Appliquer ».")
    _LT($a, $i, "Häkchen bei allen Fenstern setzen, die zu dieser Szene gehören. Tipp: Fenster vorher so anordnen, wie sie später stehen sollen.", "Tick all windows that belong to this scene. Tip: arrange the windows beforehand the way they should be later.", "Marca todas las ventanas de esta escena. Consejo: coloca antes las ventanas como deben quedar.", "Spunta tutte le finestre di questa scena. Suggerimento: disponi prima le finestre come dovranno essere.", "Cochez toutes les fenêtres de cette scène. Astuce : disposez d'abord les fenêtres comme elles devront être.")
    _LT($a, $i, "Programm|Fenstertitel|X|Y|Breite|Höhe|Zustand|Monitor", "Program|Window title|X|Y|Width|Height|State|Monitor", "Programa|Título|X|Y|Ancho|Alto|Estado|Monitor", "Programma|Titolo|X|Y|Larghezza|Altezza|Stato|Monitor", "Programme|Titre|X|Y|Largeur|Hauteur|État|Écran")
    _LT($a, $i, "Aktualisieren", "Refresh", "Actualizar", "Aggiorna", "Actualiser")
    _LT($a, $i, "Übernehmen", "Apply", "Aplicar", "Applica", "Appliquer")
    _LT($a, $i, "Abbrechen", "Cancel", "Cancelar", "Annulla", "Annuler")
    _LT($a, $i, "Bitte mindestens ein Fenster auswählen.", "Please select at least one window.", "Selecciona al menos una ventana.", "Seleziona almeno una finestra.", "Veuillez sélectionner au moins une fenêtre.")
    _LT($a, $i, "Aktion", "Action", "Acción", "Azione", "Action")
    _LT($a, $i, "Programm, Verknüpfung, Datei oder Webadresse", "Program, shortcut, file or web address", "Programa, acceso directo, archivo o dirección web", "Programma, collegamento, file o indirizzo web", "Programme, raccourci, fichier ou adresse web")
    _LT($a, $i, "Parameter", "Parameters", "Parámetros", "Parametri", "Paramètres")
    _LT($a, $i, "Arbeitsordner", "Working folder", "Carpeta de trabajo", "Cartella di lavoro", "Dossier de travail")
    _LT($a, $i, "Fenster (optional)", "Window (optional)", "Ventana (opcional)", "Finestra (opzionale)", "Fenêtre (facultatif)")
    _LT($a, $i, "Leer lassen = Fenster wird über das Programm erkannt.", "Leave empty = window is detected via the program.", "Vacío = la ventana se detecta por el programa.", "Vuoto = la finestra viene riconosciuta dal programma.", "Vide = la fenêtre est détectée via le programme.")
    _LT($a, $i, "Sonst AutoIt-Fensterbeschreibung, z.B. [CLASS:Notepad] oder ein Teil des Titels.", "Otherwise an AutoIt window description, e.g. [CLASS:Notepad] or part of the title.", "Si no, descripción de ventana AutoIt, p. ej. [CLASS:Notepad] o parte del título.", "Altrimenti una descrizione finestra AutoIt, ad es. [CLASS:Notepad] o parte del titolo.", "Sinon une description de fenêtre AutoIt, par ex. [CLASS:Notepad] ou une partie du titre.")
    _LT($a, $i, "Fensterposition (leer = nicht verschieben)", "Window position (empty = don't move)", "Posición de ventana (vacío = no mover)", "Posizione finestra (vuoto = non spostare)", "Position de la fenêtre (vide = ne pas déplacer)")
    _LT($a, $i, "Breite", "Width", "Ancho", "Larghezza", "Largeur")
    _LT($a, $i, "Höhe", "Height", "Alto", "Altezza", "Hauteur")
    _LT($a, $i, "Zustand", "State", "Estado", "Stato", "État")
    _LT($a, $i, "Aus offenen Fenstern ...", "From open windows ...", "De ventanas abiertas ...", "Da finestre aperte ...", "Depuis les fenêtres ouvertes ...")
    _LT($a, $i, "Anklicken (3 s) ...", "Click it (3 s) ...", "Hacer clic (3 s) ...", "Clicca (3 s) ...", "Cliquer (3 s) ...")
    _LT($a, $i, "Nach Klick 3 Sekunden Zeit, um das Zielfenster anzuklicken.", "After clicking you have 3 seconds to click the target window.", "Tras el clic tienes 3 segundos para hacer clic en la ventana.", "Dopo il clic hai 3 secondi per cliccare la finestra.", "Après le clic, vous avez 3 secondes pour cliquer sur la fenêtre.")
    _LT($a, $i, "Wenn schon offen: vorhandenes Fenster verwenden statt neu starten", "If already open: use the existing window instead of starting again", "Si ya está abierta: usar la ventana existente en vez de reiniciar", "Se già aperta: usa la finestra esistente invece di riavviare", "Si déjà ouvert : utiliser la fenêtre existante au lieu de relancer")
    _LT($a, $i, "Max. Wartezeit auf das Fenster (Sekunden)", "Max. wait for the window (seconds)", "Espera máx. a la ventana (segundos)", "Attesa max. per la finestra (secondi)", "Attente max. de la fenêtre (secondes)")
    _LT($a, $i, "Programm wählen", "Choose program", "Elegir programa", "Scegli programma", "Choisir un programme")
    _LT($a, $i, "Programme (*.exe;*.lnk;*.bat;*.cmd)|Alle Dateien (*.*)", "Programs (*.exe;*.lnk;*.bat;*.cmd)|All files (*.*)", "Programas (*.exe;*.lnk;*.bat;*.cmd)|Todos los archivos (*.*)", "Programmi (*.exe;*.lnk;*.bat;*.cmd)|Tutti i file (*.*)", "Programmes (*.exe;*.lnk;*.bat;*.cmd)|Tous les fichiers (*.*)")
    _LT($a, $i, "Bitte ein Programm oder ein Fenster angeben.", "Please enter a program or a window.", "Indica un programa o una ventana.", "Indica un programma o una finestra.", "Veuillez indiquer un programme ou une fenêtre.")
    _LT($a, $i, "Jetzt das Zielfenster anklicken ... ", "Click the target window now ... ", "Haz clic ahora en la ventana ... ", "Clicca ora la finestra ... ", "Cliquez maintenant sur la fenêtre ... ")
    _LT($a, $i, "Reihe ", "Row ", "Fila ", "Riga ", "Rangée ")
    _LT($a, $i, " / Taste ", " / key ", " / tecla ", " / tasto ", " / touche ")
    _LT($a, $i, "Ebene 0 (lila)", "Layer 0 (purple)", "Capa 0 (lila)", "Livello 0 (viola)", "Couche 0 (violet)")
    _LT($a, $i, "Ebene 1 (grün)", "Layer 1 (green)", "Capa 1 (verde)", "Livello 1 (verde)", "Couche 1 (vert)")
    _LT($a, $i, "Ebene 2 (blau)", "Layer 2 (blue)", "Capa 2 (azul)", "Livello 2 (blu)", "Couche 2 (bleu)")
    _LT($a, $i, "Ebene 3 (orange)", "Layer 3 (orange)", "Capa 3 (naranja)", "Livello 3 (arancione)", "Couche 3 (orange)")
    _LT($a, $i, "Ebenenfarbe", "Layer color", "Color de capa", "Colore livello", "Couleur de couche")
    _LT($a, $i, "Eigene Farbe", "Own color", "Color propio", "Colore proprio", "Couleur perso")
    _LT($a, $i, "Aus (dunkel)", "Off (dark)", "Apagada", "Spenta", "Éteinte")
    _LT($a, $i, "normal", "normal", "normal", "normale", "normal")
    _LT($a, $i, "maximiert", "maximized", "maximizada", "massimizzata", "agrandie")
    _LT($a, $i, "minimiert", "minimized", "minimizada", "ridotta", "réduite")
    _LT($a, $i, "ja", "yes", "sí", "sì", "oui")
    _LT($a, $i, "nein", "no", "no", "no", "non")
    _LT($a, $i, "Sprache", "Language", "Idioma", "Lingua", "Langue")
    _LT($a, $i, "Die Sprache wird nach einem Neustart des Tools übernommen. Jetzt neu starten?", "The language is applied after restarting the tool. Restart now?", "El idioma se aplica tras reiniciar la herramienta. ¿Reiniciar ahora?", "La lingua viene applicata dopo il riavvio dello strumento. Riavviare ora?", "La langue est appliquée après le redémarrage de l'outil. Redémarrer maintenant ?")
    _LT($a, $i, "Über MacropadTool ...", "About MacropadTool ...", "Acerca de MacropadTool ...", "Informazioni su MacropadTool ...", "À propos de MacropadTool ...")
    _LT($a, $i, "Über MacropadTool", "About MacropadTool", "Acerca de MacropadTool", "Informazioni su MacropadTool", "À propos de MacropadTool")
    _LT($a, $i, "Systray-Werkzeug für das Framework Laptop 16 RGB Macropad: Programme, Fenster-Szenen und Tastenbeleuchtung.", "Tray tool for the Framework Laptop 16 RGB Macropad: programs, window scenes and key lighting.", "Herramienta de bandeja para el Framework Laptop 16 RGB Macropad: programas, escenas de ventanas e iluminación.", "Strumento tray per il Framework Laptop 16 RGB Macropad: programmi, scene di finestre e illuminazione dei tasti.", "Outil de la barre des tâches pour le Framework Laptop 16 RGB Macropad : programmes, scènes de fenêtres et éclairage des touches.")
    _LT($a, $i, "Idee und Anregungen: Roland Huber, mit seinem Video „Framework 16 with Modified Macro Pad“ und seinen Beiträgen im Framework-Forum. Danke!", "Idea and inspiration: Roland Huber, with his video Framework 16 with Modified Macro Pad and his posts in the Framework forum. Thank you!", "Idea e inspiración: Roland Huber, con su vídeo Framework 16 with Modified Macro Pad y sus aportaciones en el foro de Framework. ¡Gracias!", "Idea e ispirazione: Roland Huber, con il suo video Framework 16 with Modified Macro Pad e i suoi contributi nel forum Framework. Grazie!", "Idée et inspiration : Roland Huber, avec sa vidéo « Framework 16 with Modified Macro Pad » et ses contributions sur le forum Framework. Merci !")
    _LT($a, $i, "Lizenz: MIT. Pad-Verbindung über hidapi (libusb/hidapi).", "License: MIT. Pad connection via hidapi (libusb/hidapi).", "Licencia: MIT. Conexión con el pad mediante hidapi (libusb/hidapi).", "Licenza: MIT. Connessione al pad tramite hidapi (libusb/hidapi).", "Licence : MIT. Connexion au pad via hidapi (libusb/hidapi)."])
    Return $a
EndFunc

Func _LT(ByRef $a, ByRef $i, $de, $en, $es, $it, $fr)
    $a[$i][0] = $de
    $a[$i][1] = $en
    $a[$i][2] = $es
    $a[$i][3] = $it
    $a[$i][4] = $fr
    $i += 1
EndFunc

; =============================================================================
;  Monitore und Fenster
; =============================================================================

Func _PrimaryMonitor()
    Local $a = DllCall("user32.dll", "handle", "MonitorFromPoint", "int64", 0, "dword", 1) ; (0,0) liegt immer auf dem Hauptbildschirm
    If @error Then Return 0
    Return $a[0]
EndFunc

Func _MonitorOfWindow($hWnd)
    Local $a = DllCall("user32.dll", "handle", "MonitorFromWindow", "hwnd", $hWnd, "dword", 0) ; 0 = kein Monitor
    If @error Then Return 0
    Return $a[0]
EndFunc

; gibt [L, T, R, B] des Arbeitsbereichs (ohne Taskleiste) zurück
Func _MonitorWorkArea($hMon)
    Local $t = DllStructCreate($tagMP_MONINFO)
    DllStructSetData($t, "cbSize", DllStructGetSize($t))
    DllCall("user32.dll", "bool", "GetMonitorInfoW", "handle", $hMon, "struct*", $t)
    Local $a[4] = [DllStructGetData($t, "wL"), DllStructGetData($t, "wT"), DllStructGetData($t, "wR"), DllStructGetData($t, "wB")]
    Return $a
EndFunc

Func _GetPlacement($hWnd)
    Local $t = DllStructCreate($tagMP_PLACEMENT)
    DllStructSetData($t, "length", DllStructGetSize($t))
    DllCall("user32.dll", "bool", "GetWindowPlacement", "hwnd", $hWnd, "struct*", $t)
    Return $t
EndFunc

; "normale" Position/Größe eines Fensters (auch wenn es gerade maximiert/minimiert ist)
; Rückgabe: [x, y, b, h, zustand]
Func _NormalRect($hWnd)
    Local $iState = WinGetState($hWnd)
    Local $sState = "normal"
    If BitAND($iState, 32) Then $sState = "maximiert"
    If BitAND($iState, 16) Then $sState = "minimiert"
    Local $a[5]
    If $sState = "normal" Then
        Local $p = WinGetPos($hWnd)
        If Not IsArray($p) Then Return 0
        $a[0] = $p[0]
        $a[1] = $p[1]
        $a[2] = $p[2]
        $a[3] = $p[3]
    Else
        ; Platzierung ist in Arbeitsbereichs-Koordinaten des Hauptbildschirms
        Local $t = _GetPlacement($hWnd)
        Local $w = _MonitorWorkArea(_PrimaryMonitor())
        $a[0] = DllStructGetData($t, "nL") + $w[0]
        $a[1] = DllStructGetData($t, "nT") + $w[1]
        $a[2] = DllStructGetData($t, "nR") - DllStructGetData($t, "nL")
        $a[3] = DllStructGetData($t, "nB") - DllStructGetData($t, "nT")
    EndIf
    $a[4] = $sState
    Return $a
EndFunc

; Liste aller offenen Programmfenster: [n][10] = hwnd, Programmpfad, Titel, x, y, b, h, Zustand, Monitor, Explorer-Ordner
Func _ListAppWindows()
    Local $aW = WinList(), $n = 0
    Local $aRes[$aW[0][0] + 1][10]
    Local $hPrim = _PrimaryMonitor()
    For $i = 1 To $aW[0][0]
        Local $h = $aW[$i][1]
        If Not _IsAppWindow($h) Then ContinueLoop
        Local $r = _NormalRect($h)
        If Not IsArray($r) Then ContinueLoop
        Local $hMon = _MonitorOfWindow($h)
        Local $sMon = "Monitor 2+"
        If $hMon = 0 Then $sMon = _T("außerhalb!")
        If $hMon = $hPrim Then $sMon = _T("Hauptbildschirm")
        $aRes[$n][0] = $h
        $aRes[$n][1] = _WinAPI_GetProcessFileName(WinGetProcess($h))
        $aRes[$n][2] = $aW[$i][0]
        $aRes[$n][3] = $r[0]
        $aRes[$n][4] = $r[1]
        $aRes[$n][5] = $r[2]
        $aRes[$n][6] = $r[3]
        $aRes[$n][7] = $r[4]
        $aRes[$n][8] = $sMon
        $aRes[$n][9] = ""
        If StringLower(StringRegExpReplace($aRes[$n][1], "^.*\\", "")) = "explorer.exe" Then $aRes[$n][9] = _ExplorerPath($h)
        $n += 1
    Next
    ReDim $aRes[$n + 1][10] ; immer mindestens 1 Zeile, Anzahl steht in UBound-1
    Return $aRes
EndFunc

; Tray: alle Fenster, die nicht auf dem Hauptbildschirm sind, dorthin holen
Func _MoveAllToPrimary()
    Local $hPrim = _PrimaryMonitor()
    Local $w = _MonitorWorkArea($hPrim)
    Local $iWorkW = $w[2] - $w[0], $iWorkH = $w[3] - $w[1]
    Local $aW = WinList(), $iMoved = 0, $iOff = 0
    For $i = 1 To $aW[0][0]
        Local $h = $aW[$i][1]
        If Not _IsAppWindow($h) Then ContinueLoop
        If _MonitorOfWindow($h) = $hPrim Then ContinueLoop
        Local $r = _NormalRect($h)
        If Not IsArray($r) Then ContinueLoop
        Local $iW = $r[2], $iH = $r[3]
        If $iW > $iWorkW - 40 Then $iW = $iWorkW - 40
        If $iH > $iWorkH - 40 Then $iH = $iWorkH - 40
        If $iW < 200 Then $iW = 200
        If $iH < 150 Then $iH = 150
        Local $iX = 20 + $iOff, $iY = 20 + $iOff ; Arbeitsbereichs-Koordinaten
        $iOff = Mod($iOff + 30, 300)
        Local $t = _GetPlacement($h)
        DllStructSetData($t, "flags", 0)
        DllStructSetData($t, "nL", $iX)
        DllStructSetData($t, "nT", $iY)
        DllStructSetData($t, "nR", $iX + $iW)
        DllStructSetData($t, "nB", $iY + $iH)
        Switch $r[4]
            Case "maximiert"
                DllStructSetData($t, "showCmd", 3) ; SW_SHOWMAXIMIZED
            Case "minimiert"
                DllStructSetData($t, "showCmd", 7) ; SW_SHOWMINNOACTIVE
            Case Else
                DllStructSetData($t, "showCmd", 4) ; SW_SHOWNOACTIVATE
        EndSwitch
        Local $a = DllCall("user32.dll", "bool", "SetWindowPlacement", "hwnd", $h, "struct*", $t)
        If Not @error Then
            If $a[0] Then $iMoved += 1
        EndIf
    Next
    If $iMoved = 0 Then
        TrayTip("MacropadTool", _T("Alle Fenster sind schon auf dem Hauptbildschirm."), 4, 1)
    Else
        TrayTip("MacropadTool", $iMoved & _T(" Fenster auf den Hauptbildschirm geholt."), 4, 1)
    EndIf
EndFunc

; =============================================================================
;  Einstellungsfenster
; =============================================================================
Func _GetScale()
    Local $a = DllCall("user32.dll", "uint", "GetDpiForSystem")
    If @error Then Return 1
    If $a[0] = 0 Then Return 1
    Return $a[0] / 96
EndFunc

Func _Px($v)
    Return Round($v * $g_fScale)
EndFunc

Func _Tint($iColor, $fWhite) ; Farbe mit Weiß mischen (0 = Original, 1 = weiß)
    Local $r = BitAND(BitShift($iColor, 16), 0xFF), $g = BitAND(BitShift($iColor, 8), 0xFF), $b = BitAND($iColor, 0xFF)
    $r = Round($r + (255 - $r) * $fWhite)
    $g = Round($g + (255 - $g) * $fWhite)
    $b = Round($b + (255 - $b) * $fWhite)
    Return BitOR(BitShift($r, -16), BitShift($g, -8), $b)
EndFunc

Func _ModernListView($idLv)
    _GUICtrlListView_SetExtendedListViewStyle($idLv, BitOR($LVS_EX_FULLROWSELECT, $LVS_EX_DOUBLEBUFFER))
    DllCall("uxtheme.dll", "int", "SetWindowTheme", "hwnd", GUICtrlGetHandle($idLv), "wstr", "Explorer", "ptr", 0)
EndFunc

Func _IdleWork()
    _ProcessQueue()
    _PowerWork()
    If $g_bMoveAll Then
        $g_bMoveAll = False
        _MoveAllToPrimary()
    EndIf
EndFunc

Func _SettingsGui()
    _Log("Einstellungen geöffnet")
    $g_bSettingsOpen = True
    TrayItemSetState($g_idTraySettings, $TRAY_DISABLE)

    Local $hGui = GUICreate("MacropadTool", _Px(1060), _Px(700))
    GUISetBkColor(0xF4F5F7)
    GUISetFont(10, 400, 0, "Segoe UI")
    If FileExists($g_sIconOn) Then GUISetIcon($g_sIconOn)

    ; ---- links: das Macropad als Raster ----
    GUICtrlCreateLabel("Macropad", _Px(24), _Px(16), _Px(300), _Px(30))
    GUICtrlSetFont(-1, 15, 600, 0, "Segoe UI Semibold")
    GUICtrlCreateLabel(_T("Oben die Ebene wählen, dann eine Taste anklicken."), _Px(24), _Px(48), _Px(330), _Px(20))
    GUICtrlSetColor(-1, 0x6B7280)

    Local Const $iGx = 24, $iGy = 80, $iCw = 80, $iCh = 64, $iGap = 8, $iTopH = 40
    Local $aTop[4], $aCell[20]
    For $c = 0 To 3
        $aTop[$c] = GUICtrlCreateLabel(_T("Ebene ") & $c, _Px($iGx + $c * ($iCw + $iGap)), _Px($iGy), _Px($iCw), _Px($iTopH), _
                BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY))
        GUICtrlSetFont(-1, 10, 600)
    Next
    For $k = 0 To 19
        Local $iRow = Int($k / 4), $iCol = Mod($k, 4)
        $aCell[$k] = GUICtrlCreateLabel("", _Px($iGx + $iCol * ($iCw + $iGap)), _Px($iGy + $iTopH + $iGap + $iRow * ($iCh + $iGap)), _
                _Px($iCw), _Px($iCh), BitOR($SS_CENTER, $SS_NOTIFY))
        GUICtrlSetFont(-1, 8.5)
    Next

    ; ---- rechts: die gewählte Taste ----
    Local $iRx = 400
    Local $idTitle = GUICtrlCreateLabel("", _Px($iRx), _Px(16), _Px(640), _Px(30))
    GUICtrlSetFont(-1, 15, 600, 0, "Segoe UI Semibold")
    Local $idSub = GUICtrlCreateLabel("", _Px($iRx), _Px(48), _Px(640), _Px(20))
    GUICtrlSetColor(-1, 0x6B7280)

    GUICtrlCreateLabel(_T("Name"), _Px($iRx), _Px(82), _Px(60), _Px(22))
    Local $idName = GUICtrlCreateInput("", _Px($iRx + 60), _Px(79), _Px(580), _Px(26))

    GUICtrlCreateLabel(_T("Aktionen (mehrere = Szene). Unterstes Fenster liegt am Ende ganz vorne."), _Px($iRx), _Px(120), _Px(640), _Px(22))
    GUICtrlSetFont(-1, 10, 600)
    Local $idAct = GUICtrlCreateListView(_T("Programm|X|Y|Breite|Höhe|Zustand|Offenes nutzen"), _Px($iRx), _Px(146), _Px(640), _Px(330), _
            BitOR($LVS_SHOWSELALWAYS, $LVS_REPORT, $LVS_NOSORTHEADER))
    _ModernListView($idAct)
    GUICtrlSetTip($idAct, _T("Mehrfachauswahl mit Strg/Shift-Klick.") & @CRLF & _
            _T("Entf = löschen   Enter/F2/Doppelklick = bearbeiten") & @CRLF & _
            _T("Strg+↑/↓ = verschieben   Einfg = neues Programm   Strg+A = alle"))
    $g_hActLv = GUICtrlGetHandle($idAct)
    $g_sActCmd = ""
    GUIRegisterMsg($WM_NOTIFY, "_WM_NOTIFY")
    _GUICtrlListView_SetColumnWidth($idAct, 0, _Px(250))
    For $c = 1 To 4
        _GUICtrlListView_SetColumnWidth($idAct, $c, _Px(58))
    Next
    _GUICtrlListView_SetColumnWidth($idAct, 5, _Px(80))
    _GUICtrlListView_SetColumnWidth($idAct, 6, _Px(76))

    Local $idFromWin = GUICtrlCreateButton(_T("+  Aus offenen Fenstern ..."), _Px($iRx), _Px(486), _Px(210), _Px(34))
    GUICtrlSetFont(-1, 10, 600)
    Local $idAdd = GUICtrlCreateButton(_T("+  Programm ..."), _Px($iRx + 218), _Px(486), _Px(130), _Px(34))
    Local $idEdit = GUICtrlCreateButton(_T("Bearbeiten"), _Px($iRx + 356), _Px(486), _Px(95), _Px(34))
    Local $idDel = GUICtrlCreateButton(_T("Entfernen"), _Px($iRx + 459), _Px(486), _Px(85), _Px(34))
    Local $idUp = GUICtrlCreateButton("▲", _Px($iRx + 552), _Px(486), _Px(40), _Px(34))
    Local $idDown = GUICtrlCreateButton("▼", _Px($iRx + 600), _Px(486), _Px(40), _Px(34))
    Local $idTest = GUICtrlCreateButton(_T("▶  Taste jetzt ausführen"), _Px($iRx), _Px(530), _Px(210), _Px(34))

    ; ---- Beleuchtung am Pad ----
    GUICtrlCreateLabel(_T("Licht dieser Taste"), _Px($iRx + 226), _Px(537), _Px(120), _Px(22))
    Local $idLightMode = GUICtrlCreateCombo("", _Px($iRx + 346), _Px(533), _Px(140), _Px(28), $CBS_DROPDOWNLIST)
    GUICtrlSetData($idLightMode, $g_aLightText[0] & "|" & $g_aLightText[1] & "|" & $g_aLightText[2])
    Local $idSwatch = GUICtrlCreateLabel("", _Px($iRx + 494), _Px(532), _Px(40), _Px(30), $SS_NOTIFY)
    GUICtrlSetTip($idSwatch, _T("So leuchtet die Taste am Pad. Klicken = Farbe wählen."))
    Local $idLightColor = GUICtrlCreateButton(_T("Farbe ..."), _Px($iRx + 542), _Px(530), _Px(98), _Px(34))
    GUICtrlCreateLabel(_T("Helligkeit"), _Px($iRx), _Px(584), _Px(80), _Px(22))
    Local $idBright = GUICtrlCreateSlider(_Px($iRx + 76), _Px(578), _Px(300), _Px(32))
    GUICtrlSetLimit($idBright, 255, 8)
    GUICtrlSetBkColor($idBright, 0xF4F5F7)
    Local $iBrightLast = Int(IniRead($g_sIni, "Allgemein", "Helligkeit", "160"))
    GUICtrlSetData($idBright, $iBrightLast)
    Local $idBrightVal = GUICtrlCreateLabel(Round($iBrightLast * 100 / 255) & " %", _Px($iRx + 380), _Px(584), _Px(50), _Px(22))
    Local $idSync = GUICtrlCreateButton(_T("Alles ans Pad senden"), _Px($iRx + 450), _Px(578), _Px(190), _Px(34))
    GUICtrlSetTip($idSync, _T("Alle Farben und die Helligkeit aus diesem Tool ins Pad schreiben (z.B. nach Import oder neuem Flashen)."))
    GUICtrlCreateLabel(_T("Licht"), _Px($iRx), _Px(624), _Px(70), _Px(22))
    Local $idLModeTxt[3] = [_T("Immer an"), _T("Aus nach Zeit"), _T("Dunkel-Modus (erst Ebene wählen)")]
    Local $idLMode = GUICtrlCreateCombo("", _Px($iRx + 76), _Px(620), _Px(300), _Px(28), $CBS_DROPDOWNLIST)
    GUICtrlSetData($idLMode, $idLModeTxt[0] & "|" & $idLModeTxt[1] & "|" & $idLModeTxt[2], $idLModeTxt[_IIf($g_iLightMode >= 0 And $g_iLightMode <= 2, $g_iLightMode, 0)])
    GUICtrlSetTip($idLMode, _T("Immer an: Licht leuchtet dauernd.") & @CRLF & _
            _T("Aus nach Zeit: Licht geht nach der eingestellten Zeit ohne Tastendruck aus, Tasten funktionieren immer.") & @CRLF & _
            _T("Dunkel-Modus: Ist das Pad dunkel, weckt der erste Druck nur das Licht. Ebenen-Tasten wechseln die Ebene, danach sind die Tasten aktiv."))
    GUICtrlCreateLabel(_T("nach"), _Px($iRx + 386), _Px(624), _Px(40), _Px(22), $SS_RIGHT)
    Local $idLSecs = GUICtrlCreateInput($g_iLightSecs, _Px($iRx + 432), _Px(620), _Px(60), _Px(28), $ES_NUMBER)
    GUICtrlCreateLabel(_T("Sekunden"), _Px($iRx + 498), _Px(624), _Px(140), _Px(22))
    If $g_iLightMode = 0 Then GUICtrlSetState($idLSecs, $GUI_DISABLE)

    ; ---- Tastentest unter dem Raster ----
    Local $idTestMode = GUICtrlCreateCheckbox(_T("Tastentest: Tasten nur anzeigen, nichts ausführen"), _Px(24), _Px(500), _Px(350), _Px(24))
    Local $idTestInfo = GUICtrlCreateLabel(_T("Drück eine Macropad-Taste: sie wird hier ausgewählt und blinkt."), _Px(24), _Px(528), _Px(350), _Px(44))
    GUICtrlSetColor(-1, 0x6B7280)

    Local $idPadState = GUICtrlCreateLabel("", _Px(24), _Px(582), _Px(350), _Px(40))
    Local $idHidOn = GUICtrlCreateCheckbox(_T("Pad-Beleuchtung über das Tool steuern"), _Px(24), _Px(624), _Px(350), _Px(24))
    If $g_bHidEnabled Then GUICtrlSetState($idHidOn, $GUI_CHECKED)

    Local $idInfo = GUICtrlCreateLabel("", _Px(24), _Px(656), _Px(680), _Px(36))
    GUICtrlCreateLabel(_T("Sprache"), _Px(716), _Px(662), _Px(80), _Px(22), $SS_RIGHT)
    Local $idLang = GUICtrlCreateCombo("", _Px(802), _Px(658), _Px(126), _Px(28), $CBS_DROPDOWNLIST)
    GUICtrlSetData($idLang, _MpJoinLang(), $g_aLangNames[_LangIndex($g_sLang)])
    GUICtrlSetColor($idInfo, 0x6B7280)
    Local $idClose = GUICtrlCreateButton(_T("Schließen"), _Px(940), _Px(654), _Px(100), _Px(34))

    Local $iLayer = 0, $iKey = 0, $iA, $iD, $iMsg
    Local $aAct[0][$A_COUNT]
    Local $aNew[$A_COUNT], $aOne[$A_COUNT]
    If $g_sFailed <> "" Then GUICtrlSetData($idInfo, _T("Von anderem Programm belegt: ") & $g_sFailed)
    If Not $g_bActive Then GUICtrlSetData($idInfo, _T("Hinweis: Die Tastenüberwachung ist gerade AUS (Tray-Menü)."))

    _GridRefresh($aTop, $aCell, $iLayer, $iKey)
    _LoadCurrent($iLayer, $iKey, $idName, $aAct, $idAct, $idTitle, $idSub)
    _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
    GUISetState(@SW_SHOW, $hGui)
    $g_iLastPressed = -1
    Local $iFlash = -1, $hFlash = 0, $iId
    Local $iPrevSent = -1, $hPrev = 0, $iPadState = -1, $bPadOk
    Local $hBrightSend = TimerInit(), $hBrightChange = 0, $bBrightDirty = False, $iB
    Local $aL, $iStart, $vC, $iErr, $iMode

    While 1
        _IdleWork()
        GUISwitch($hGui) ; Steuerelement-IDs gelten immer fürs aktuelle GUI

        ; ---- Visualisierung: gedrückte Macropad-Taste anzeigen ----
        If $g_iLastPressed >= 0 Then
            $iId = $g_iLastPressed
            $g_iLastPressed = -1
            _SaveCurrent($iLayer, $iKey, $idName, $aAct)
            $iLayer = Int($iId / 20)
            $iKey = Mod($iId, 20)
            _GridRefresh($aTop, $aCell, $iLayer, $iKey)
            _LoadCurrent($iLayer, $iKey, $idName, $aAct, $idAct, $idTitle, $idSub)
            _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
            GUICtrlSetBkColor($aCell[$iKey], 0xFFFFFF) ; kurz weiß aufblitzen
            GUICtrlSetColor($aCell[$iKey], $g_aLayerColor[$iLayer])
            $iFlash = $iKey
            $hFlash = TimerInit()
            GUICtrlSetData($idTestInfo, _T("Erkannt: ") & $g_aLayerNames[$iLayer] & ", " & _KeyPos($iKey) & " (" & _KeyCombo($iLayer, $iKey) & ")" & _
                    @CRLF & _T("Getestet: ") & _TestedCount() & _T(" von 79 Tasten"))
        EndIf
        If $iFlash >= 0 And TimerDiff($hFlash) > 350 Then
            $iFlash = -1
            _GridRefresh($aTop, $aCell, $iLayer, $iKey)
        EndIf

        If $g_bGridDirty Then
            $g_bGridDirty = False
            _GridRefresh($aTop, $aCell, $iLayer, $iKey)
            _LoadCurrent($iLayer, $iKey, $idName, $aAct, $idAct, $idTitle, $idSub)
        EndIf

        ; ---- gewählte Taste am echten Pad blinken lassen (alle 4 s auffrischen) ----
        If _HotkeyId($iLayer, $iKey) <> $iPrevSent Or TimerDiff($hPrev) > 4000 Then
            $iPrevSent = _HotkeyId($iLayer, $iKey)
            $hPrev = TimerInit()
            $bPadOk = _HidSend(0xF0, $iLayer, $iKey)
            If Int($bPadOk) <> $iPadState Then
                $iPadState = Int($bPadOk)
                If $bPadOk Then
                    GUICtrlSetData($idPadState, _T("●  Pad verbunden: die gewählte Taste blinkt am Macropad weiß."))
                    GUICtrlSetColor($idPadState, 0x15803D)
                ElseIf Not $g_bHidEnabled Then
                    GUICtrlSetData($idPadState, _T("○  Pad-Beleuchtung über das Tool ist ausgeschaltet."))
                    GUICtrlSetColor($idPadState, 0x6B7280)
                Else
                    GUICtrlSetData($idPadState, _T("○  Pad nicht erreichbar. Ist die neue Firmware") & @CRLF & _T("    (mit Farbsteuerung) geflasht?"))
                    GUICtrlSetColor($idPadState, 0xB45309)
                EndIf
            EndIf
        EndIf

        ; ---- Helligkeitsregler: live mitziehen, nach dem Loslassen speichern ----
        $iB = GUICtrlRead($idBright)
        If $iB <> $iBrightLast Then
            $iBrightLast = $iB
            GUICtrlSetData($idBrightVal, Round($iB * 100 / 255) & " %")
            If TimerDiff($hBrightSend) > 80 Then
                _HidSend(0xF2, $iB, 0)
                $hBrightSend = TimerInit()
            EndIf
            $bBrightDirty = True
            $hBrightChange = TimerInit()
        ElseIf $bBrightDirty And TimerDiff($hBrightChange) > 500 Then
            $bBrightDirty = False
            IniWrite($g_sIni, "Allgemein", "Helligkeit", $iB)
            If Not _HidSend(0xF2, $iB, 1) Then GUICtrlSetData($idInfo, _T("Helligkeit gemerkt, aber das Pad ist nicht erreichbar."))
        EndIf

        $iMsg = GUIGetMsg()
        ; Tastenbefehle aus der Aktionsliste wie Knopfdrücke behandeln
        If $iMsg = 0 And $g_sActCmd <> "" Then
            Switch $g_sActCmd
                Case "del"
                    $iMsg = $idDel
                Case "edit"
                    $iMsg = $idEdit
                Case "add"
                    $iMsg = $idAdd
                Case "up"
                    $iMsg = $idUp
                Case "down"
                    $iMsg = $idDown
                Case "all"
                    _GUICtrlListView_SetItemSelected($idAct, -1, True)
            EndSwitch
            $g_sActCmd = ""
        EndIf
        If $iMsg = 0 Then ContinueLoop

        ; Klick aufs Raster?
        For $c = 0 To 3
            If $iMsg = $aTop[$c] And $c <> $iLayer Then
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                $iLayer = $c
                If Not _KeyValid($iLayer, $iKey) Then $iKey = 0
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                _LoadCurrent($iLayer, $iKey, $idName, $aAct, $idAct, $idTitle, $idSub)
                _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
            EndIf
        Next
        For $k = 0 To 19
            If $iMsg = $aCell[$k] And $k <> $iKey And _KeyValid($iLayer, $k) Then
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                $iKey = $k
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                _LoadCurrent($iLayer, $iKey, $idName, $aAct, $idAct, $idTitle, $idSub)
                _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
            EndIf
        Next

        Switch $iMsg
            Case $GUI_EVENT_CLOSE, $idClose
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                $g_hActLv = 0
                $g_bTestMode = False
                If $bBrightDirty Then
                    IniWrite($g_sIni, "Allgemein", "Helligkeit", $iBrightLast)
                    _HidSend(0xF2, $iBrightLast, 1)
                EndIf
                _HidSend(0xF1) ; Vorschau am Pad beenden
                _HidClose()
                ExitLoop
            Case $idLang
                Local $iNewLang = -1
                For $iL = 0 To 4
                    If $g_aLangNames[$iL] = GUICtrlRead($idLang) Then $iNewLang = $iL
                Next
                If $iNewLang >= 0 And $g_aLangCodes[$iNewLang] <> $g_sLang Then
                    _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                    _LangSwitch($g_aLangCodes[$iNewLang], True)
                EndIf
            Case $idLMode, $idLSecs
                Local $iNewMode = 0
                For $iM = 0 To 2
                    If GUICtrlRead($idLMode) = $idLModeTxt[$iM] Then $iNewMode = $iM
                Next
                Local $iNewSecs = Int(GUICtrlRead($idLSecs))
                If $iNewSecs < 5 Then $iNewSecs = 5
                If $iNewSecs > 1270 Then $iNewSecs = 1270
                GUICtrlSetData($idLSecs, $iNewSecs)
                GUICtrlSetState($idLSecs, _IIf($iNewMode = 0, $GUI_DISABLE, $GUI_ENABLE))
                If $iNewMode <> $g_iLightMode Or $iNewSecs <> $g_iLightSecs Then
                    $g_iLightMode = $iNewMode
                    $g_iLightSecs = $iNewSecs
                    IniWrite($g_sIni, "Allgemein", "LichtModus", $g_iLightMode)
                    IniWrite($g_sIni, "Allgemein", "LichtZeit", $g_iLightSecs)
                    If _LightModeSend() Then
                        GUICtrlSetData($idInfo, _T("Licht-Modus im Pad gespeichert."))
                    Else
                        $g_bNumpadSync = True
                        GUICtrlSetData($idInfo, _T("Gespeichert, aber das Pad ist nicht erreichbar. Wird beim nächsten Verbinden übertragen."))
                    EndIf
                EndIf
            Case $idHidOn
                $g_bHidEnabled = (BitAND(GUICtrlRead($idHidOn), $GUI_CHECKED) = $GUI_CHECKED)
                IniWrite($g_sIni, "Allgemein", "PadVerbindung", _IIf($g_bHidEnabled, "1", "0"))
                _Log("Pad-Verbindung " & _IIf($g_bHidEnabled, "ein", "aus"))
                If Not $g_bHidEnabled Then _HidClose()
                $g_hHidRetry = 0
                $iPrevSent = -1 ; Status sofort neu prüfen
                $iPadState = -1
            Case $idLightMode
                If Not _KeyValid($iLayer, $iKey) Then ContinueLoop
                $iMode = _LightModeOf(GUICtrlRead($idLightMode))
                If $iMode < 0 Then ContinueLoop
                $aL = _LightGet($iLayer, $iKey)
                If $iMode = 1 And $aL[0] <> 1 Then $aL[1] = $g_aPadColor[$iLayer]
                _LightSet($iLayer, $iKey, $iMode, $aL[1])
                _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                If Not _LightApply($iLayer, $iKey) Then GUICtrlSetData($idInfo, "Gespeichert, aber das Pad ist nicht erreichbar. Später mit ""Alles ans Pad senden"" übertragen.")
            Case $idLightColor, $idSwatch
                If Not _KeyValid($iLayer, $iKey) Then ContinueLoop
                $aL = _LightGet($iLayer, $iKey)
                $iStart = $g_aPadColor[$iLayer]
                If $aL[0] = 1 Then $iStart = $aL[1]
                $vC = _ChooseColor(2, $iStart, 2, $hGui)
                $iErr = @error
                GUISwitch($hGui)
                If $iErr Or $vC = -1 Then ContinueLoop
                If IsString($vC) Then $vC = Dec(StringReplace($vC, "0x", ""))
                _LightSet($iLayer, $iKey, 1, $vC)
                _LightShow($iLayer, $iKey, $idLightMode, $idSwatch)
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                If Not _LightApply($iLayer, $iKey) Then GUICtrlSetData($idInfo, "Gespeichert, aber das Pad ist nicht erreichbar. Später mit ""Alles ans Pad senden"" übertragen.")
            Case $idSync
                GUICtrlSetData($idInfo, _T("Sende Farben und Helligkeit ans Pad ..."))
                If _LightSyncAll() Then
                    GUICtrlSetData($idInfo, _T("Alle Farben und die Helligkeit sind im Pad gespeichert."))
                Else
                    GUICtrlSetData($idInfo, _T("Pad nicht erreichbar. Ist die Firmware mit Farbsteuerung geflasht?"))
                EndIf
            Case $idTestMode
                $g_bTestMode = (BitAND(GUICtrlRead($idTestMode), $GUI_CHECKED) = $GUI_CHECKED)
                If $g_bTestMode Then
                    For $i = 0 To 79
                        $g_aTested[$i] = False
                    Next
                    Local $sT = _T("Tastentest läuft: jede Taste auf jeder Ebene einmal drücken.") & @CRLF & _T("Getestete Tasten bekommen ein ✓.")
                    If Not $g_bActive Then $sT = _T("Achtung: Tastenüberwachung ist AUS (Tray-Menü), es kommt nichts an.")
                    GUICtrlSetData($idTestInfo, $sT)
                Else
                    GUICtrlSetData($idTestInfo, _T("Drück eine Macropad-Taste: sie wird hier ausgewählt und blinkt."))
                EndIf
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
            Case $idName
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
            Case $idFromWin
                Local $aPick = _WindowPicker($hGui, True)
                GUISwitch($hGui)
                If IsArray($aPick) Then
                    ; Liste kommt von vorne nach hinten; Szene braucht hinten zuerst, vorne zuletzt
                    For $i = UBound($aPick) - 1 To 0 Step -1
                        Dim $aNew[$A_COUNT]
                        $aNew[$A_PARAM] = $aPick[$i][9]
                        $aNew[$A_PROG] = $aPick[$i][1]
                        $aNew[$A_X] = $aPick[$i][3]
                        $aNew[$A_Y] = $aPick[$i][4]
                        $aNew[$A_W] = $aPick[$i][5]
                        $aNew[$A_H] = $aPick[$i][6]
                        $aNew[$A_STATE] = $aPick[$i][7]
                        $aNew[$A_REUSE] = "1"
                        $aNew[$A_WAIT] = "15"
                        _MpAddRow($aAct, $aNew)
                    Next
                    _FillActions($idAct, $aAct)
                    _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                    _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                EndIf
            Case $idAdd
                Dim $aNew[$A_COUNT]
                $aNew[$A_STATE] = "normal"
                $aNew[$A_REUSE] = "1"
                $aNew[$A_WAIT] = "15"
                If _ActionDialog($hGui, $aNew) Then
                    _MpAddRow($aAct, $aNew)
                    _FillActions($idAct, $aAct)
                    _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                    _GridRefresh($aTop, $aCell, $iLayer, $iKey)
                EndIf
            Case $idEdit
                $iA = _LvSel($idAct)
                If $iA < 0 Then ContinueLoop
                For $f = 0 To $A_COUNT - 1
                    $aOne[$f] = $aAct[$iA][$f]
                Next
                If _ActionDialog($hGui, $aOne) Then
                    For $f = 0 To $A_COUNT - 1
                        $aAct[$iA][$f] = $aOne[$f]
                    Next
                    _FillActions($idAct, $aAct)
                    _GUICtrlListView_SetItemSelected($idAct, $iA, True, True)
                    GUICtrlSetState($idAct, $GUI_FOCUS)
                    _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                EndIf
            Case $idDel
                Local $aDel = _LvSelList($idAct)
                If UBound($aDel) = 0 Then ContinueLoop
                If UBound($aDel) > 1 Then
                    If MsgBox(36, _T("Aktionen löschen"), UBound($aDel) & _T(" Aktionen löschen?"), 0, $hGui) <> 6 Then ContinueLoop
                EndIf
                $iD = $aDel[0]
                For $j = UBound($aDel) - 1 To 0 Step -1 ; von hinten löschen, damit die Nummern stimmen
                    _MpDelRow($aAct, $aDel[$j])
                Next
                _FillActions($idAct, $aAct)
                If UBound($aAct) > 0 Then
                    If $iD >= UBound($aAct) Then $iD = UBound($aAct) - 1
                    _GUICtrlListView_SetItemSelected($idAct, $iD, True, True)
                EndIf
                GUICtrlSetState($idAct, $GUI_FOCUS)
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                _GridRefresh($aTop, $aCell, $iLayer, $iKey)
            Case $idUp
                _MoveAction($aAct, $idAct, -1)
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
            Case $idDown
                _MoveAction($aAct, $idAct, 1)
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
            Case $idTest
                _SaveCurrent($iLayer, $iKey, $idName, $aAct)
                _ExecuteKey($iLayer, $iKey)
                GUISwitch($hGui)
        EndSwitch
    WEnd

    GUIDelete($hGui)
    _Log("Einstellungen geschlossen")
    TrayItemSetState($g_idTraySettings, $TRAY_ENABLE)
    $g_bSettingsOpen = False
EndFunc

; Raster neu einfärben/beschriften
Func _GridRefresh(ByRef $aTop, ByRef $aCell, $iLayer, $iKey)
    For $c = 0 To 3
        If $c = $iLayer Then
            GUICtrlSetBkColor($aTop[$c], $g_aLayerColor[$c])
            GUICtrlSetColor($aTop[$c], 0xFFFFFF)
        Else
            GUICtrlSetBkColor($aTop[$c], _Tint($g_aLayerColor[$c], 0.75))
            GUICtrlSetColor($aTop[$c], 0x374151)
        EndIf
    Next
    Local $iCol = $g_aLayerColor[$iLayer]
    For $k = 0 To 19
        If Not _KeyValid($iLayer, $k) Then
            GUICtrlSetData($aCell[$k], @CRLF & "BOOT")
            GUICtrlSetBkColor($aCell[$k], 0xD1D5DB)
            GUICtrlSetColor($aCell[$k], 0xB91C1C)
            ContinueLoop
        EndIf
        If $iLayer = 1 And $g_bNumpad Then ; Ziffernblock: Taste schickt die Ziffer, keine Aktionen
            GUICtrlSetData($aCell[$k], @CRLF & $g_aNumpadText[$k] & @CRLF & _T("Ziffernblock"))
            GUICtrlSetBkColor($aCell[$k], _IIf($k = $iKey, $iCol, _Tint($iCol, 0.7)))
            GUICtrlSetColor($aCell[$k], _IIf($k = $iKey, 0xFFFFFF, 0x111827))
            ContinueLoop
        EndIf
        Local $sName = IniRead($g_sIni, _Section($iLayer, $k), "Name", "")
        Local $iCnt = Int(IniRead($g_sIni, _Section($iLayer, $k), "Anzahl", "0"))
        If $sName = "" And $iCnt > 0 Then $sName = $iCnt & _T(" Aktion(en)")
        If $sName = "" Then $sName = "-"
        Local $sMark = ""
        If $g_bTestMode And $g_aTested[_HotkeyId($iLayer, $k) - 1] Then $sMark = "✓ "
        GUICtrlSetData($aCell[$k], $sMark & _KeyCombo($iLayer, $k) & @CRLF & @CRLF & $sName)
        Local $aL = _LightGet($iLayer, $k)
        If $aL[0] = 2 Then $sName &= @CRLF & _T("(Licht aus)")
        If $k = $iKey Then
            Local $iSel = $iCol
            If $aL[0] = 1 Then $iSel = $aL[1]
            If $aL[0] = 2 Then $iSel = 0x374151
            GUICtrlSetBkColor($aCell[$k], $iSel)
            GUICtrlSetColor($aCell[$k], _TextOn($iSel))
        ElseIf $aL[0] = 1 Then
            GUICtrlSetBkColor($aCell[$k], _Tint($aL[1], _IIf($iCnt > 0, 0.45, 0.75)))
            GUICtrlSetColor($aCell[$k], 0x111827)
        ElseIf $aL[0] = 2 Then
            GUICtrlSetBkColor($aCell[$k], 0xC7CBD1)
            GUICtrlSetColor($aCell[$k], 0x374151)
        ElseIf $iCnt > 0 Then
            GUICtrlSetBkColor($aCell[$k], _Tint($iCol, 0.55))
            GUICtrlSetColor($aCell[$k], 0x111827)
        Else
            GUICtrlSetBkColor($aCell[$k], _Tint($iCol, 0.88))
            GUICtrlSetColor($aCell[$k], 0x6B7280)
        EndIf
    Next
EndFunc

; ---- Hilfsfunktionen fürs Einstellungsfenster -------------------------------
Func _TestedCount()
    Local $n = 0
    For $i = 0 To 79
        If $g_aTested[$i] Then $n += 1
    Next
    Return $n
EndFunc

Func _LvSel($idLv)
    Local $a = _GUICtrlListView_GetSelectedIndices($idLv, True)
    If Not IsArray($a) Then Return -1
    If $a[0] = 0 Then Return -1
    Return $a[1]
EndFunc

Func _ShortPath($s)
    If StringLen($s) <= 45 Then Return $s
    Return "..." & StringRight($s, 42)
EndFunc

Func _FillActions($idAct, ByRef $aAct)
    _GUICtrlListView_BeginUpdate($idAct)
    _GUICtrlListView_DeleteAllItems($idAct)
    For $i = 0 To UBound($aAct) - 1
        Local $sProg = _ShortPath($aAct[$i][$A_PROG])
        If $aAct[$i][$A_PARAM] <> "" Then $sProg &= "  " & $aAct[$i][$A_PARAM]
        Local $iIdx = _GUICtrlListView_AddItem($idAct, $sProg)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, $aAct[$i][$A_X], 1)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, $aAct[$i][$A_Y], 2)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, $aAct[$i][$A_W], 3)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, $aAct[$i][$A_H], 4)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, _T($aAct[$i][$A_STATE]), 5)
        _GUICtrlListView_AddSubItem($idAct, $iIdx, _IIf($aAct[$i][$A_REUSE] = "1", _T("ja"), _T("nein")), 6)
    Next
    _GUICtrlListView_EndUpdate($idAct)
EndFunc

Func _LoadCurrent($iLayer, $iKey, $idName, ByRef $aAct, $idAct, $idTitle, $idSub)
    $aAct = _ActionsLoad(_Section($iLayer, $iKey))
    GUICtrlSetData($idName, IniRead($g_sIni, _Section($iLayer, $iKey), "Name", ""))
    GUICtrlSetData($idTitle, $g_aLayerNames[$iLayer] & "  ·  " & _KeyPos($iKey))
    If $iLayer = 1 And $g_bNumpad Then
        GUICtrlSetData($idSub, _T("Ziffernblock") & ": " & $g_aNumpadText[$iKey] & "  (" & _T("Aktionen dieser Ebene sind aus. Umschalten im Tray-Menü.") & ")")
    Else
        GUICtrlSetData($idSub, _T("Das Macropad sendet hier: ") & _KeyCombo($iLayer, $iKey))
    EndIf
    _FillActions($idAct, $aAct)
EndFunc

Func _SaveCurrent($iLayer, $iKey, $idName, ByRef $aAct)
    If Not _KeyValid($iLayer, $iKey) Then Return
    _ActionsSave(_Section($iLayer, $iKey), GUICtrlRead($idName), $aAct)
EndFunc

Func _MpAddRow(ByRef $aAct, ByRef $aRow)
    Local $n = UBound($aAct)
    ReDim $aAct[$n + 1][$A_COUNT]
    For $f = 0 To $A_COUNT - 1
        $aAct[$n][$f] = $aRow[$f]
    Next
EndFunc

Func _MpDelRow(ByRef $aAct, $iRow)
    Local $n = UBound($aAct)
    For $i = $iRow To $n - 2
        For $f = 0 To $A_COUNT - 1
            $aAct[$i][$f] = $aAct[$i + 1][$f]
        Next
    Next
    If $n <= 1 Then
        Local $aEmpty[0][$A_COUNT]
        $aAct = $aEmpty
    Else
        ReDim $aAct[$n - 1][$A_COUNT]
    EndIf
EndFunc

; Alle markierten Aktionen gemeinsam eine Zeile nach oben (-1) oder unten (+1)
Func _MoveAction(ByRef $aAct, $idAct, $iDir)
    Local $aSel = _LvSelList($idAct), $n = UBound($aSel)
    If $n = 0 Then Return
    If $iDir < 0 And $aSel[0] = 0 Then Return
    If $iDir > 0 And $aSel[$n - 1] >= UBound($aAct) - 1 Then Return
    Local $iFrom = 0, $iTo = $n - 1, $iStep = 1
    If $iDir > 0 Then
        $iFrom = $n - 1
        $iTo = 0
        $iStep = -1
    EndIf
    Local $i, $j, $t
    For $k = $iFrom To $iTo Step $iStep
        $i = $aSel[$k]
        $j = $i + $iDir
        For $f = 0 To $A_COUNT - 1
            $t = $aAct[$i][$f]
            $aAct[$i][$f] = $aAct[$j][$f]
            $aAct[$j][$f] = $t
        Next
    Next
    _FillActions($idAct, $aAct)
    For $k = 0 To $n - 1
        _GUICtrlListView_SetItemSelected($idAct, $aSel[$k] + $iDir, True, $k = 0)
    Next
    GUICtrlSetState($idAct, $GUI_FOCUS)
EndFunc

; markierte Zeilen als aufsteigend sortiertes Array (leer, wenn keine)
Func _LvSelList($idLv)
    Local $a = _GUICtrlListView_GetSelectedIndices($idLv, True)
    Local $aRes[0]
    If Not IsArray($a) Then Return $aRes
    If $a[0] = 0 Then Return $aRes
    ReDim $aRes[$a[0]]
    For $i = 1 To $a[0]
        $aRes[$i - 1] = Int($a[$i])
    Next
    Return $aRes
EndFunc

; Tastatur und Doppelklick in der Aktionsliste
Func _WM_NOTIFY($hWnd, $iMsg, $wParam, $lParam)
    If $g_hActLv = 0 Then Return $GUI_RUNDEFMSG
    Local $tH = DllStructCreate("hwnd hWndFrom;uint_ptr IDFrom;int Code", $lParam)
    If DllStructGetData($tH, "hWndFrom") <> $g_hActLv Then Return $GUI_RUNDEFMSG
    Switch DllStructGetData($tH, "Code")
        Case -3, -4 ; NM_DBLCLK, NM_RETURN
            $g_sActCmd = "edit"
        Case -155 ; LVN_KEYDOWN: Tastencode liegt direkt hinter NMHDR (24 Byte bei 64 Bit, 12 bei 32 Bit)
            Local $tK = DllStructCreate("word VKey", $lParam + _IIf(@AutoItX64, 24, 12))
            Local $bCtrl = _IsPressed("11")
            Switch DllStructGetData($tK, "VKey")
                Case 0x2E ; Entf
                    $g_sActCmd = "del"
                Case 0x71 ; F2
                    $g_sActCmd = "edit"
                Case 0x2D ; Einfg
                    $g_sActCmd = "add"
                Case 0x26 ; Pfeil hoch
                    If $bCtrl Then $g_sActCmd = "up"
                Case 0x28 ; Pfeil runter
                    If $bCtrl Then $g_sActCmd = "down"
                Case 0x41 ; A
                    If $bCtrl Then $g_sActCmd = "all"
            EndSwitch
    EndSwitch
    Return $GUI_RUNDEFMSG
EndFunc

; ---- Liste der offenen Fenster -----------------------------------------------
; $bMulti = True: Häkchen für mehrere Fenster (Szene); False: ein Fenster wählen
; Rückgabe: Array [n][10] wie _ListAppWindows, oder 0 bei Abbruch
Func _WindowPicker($hParent, $bMulti)
    Local $hDlg = GUICreate(_T("Offene Fenster"), _Px(900), _Px(540), -1, -1, BitOR($WS_CAPTION, $WS_SYSMENU), -1, $hParent)
    GUISetBkColor(0xF4F5F7)
    GUISetFont(10, 400, 0, "Segoe UI")
    GUISetState(@SW_DISABLE, $hParent)
    GUISwitch($hDlg)

    Local $sHint = _T("Fenster wählen und auf „Übernehmen“ klicken.")
    If $bMulti Then $sHint = _T("Häkchen bei allen Fenstern setzen, die zu dieser Szene gehören. Tipp: Fenster vorher so anordnen, wie sie später stehen sollen.")
    GUICtrlCreateLabel($sHint, _Px(16), _Px(12), _Px(868), _Px(40))
    GUICtrlSetColor(-1, 0x374151)

    Local $iStyle = BitOR($LVS_SHOWSELALWAYS, $LVS_REPORT)
    If Not $bMulti Then $iStyle = BitOR($iStyle, $LVS_SINGLESEL)
    Local $idLv = GUICtrlCreateListView(_T("Programm|Fenstertitel|X|Y|Breite|Höhe|Zustand|Monitor"), _Px(16), _Px(56), _Px(868), _Px(410), $iStyle)
    _ModernListView($idLv)
    If $bMulti Then _GUICtrlListView_SetExtendedListViewStyle($idLv, BitOR($LVS_EX_FULLROWSELECT, $LVS_EX_DOUBLEBUFFER, $LVS_EX_CHECKBOXES))
    Local $aWidth[8] = [150, 300, 55, 55, 60, 60, 80, 105]
    For $c = 0 To 7
        _GUICtrlListView_SetColumnWidth($idLv, $c, _Px($aWidth[$c]))
    Next

    Local $idRefresh = GUICtrlCreateButton(_T("Aktualisieren"), _Px(16), _Px(484), _Px(120), _Px(34))
    Local $idOk = GUICtrlCreateButton(_T("Übernehmen"), _Px(668), _Px(484), _Px(110), _Px(34), $BS_DEFPUSHBUTTON)
    GUICtrlSetFont(-1, 10, 600)
    Local $idCancel = GUICtrlCreateButton(_T("Abbrechen"), _Px(786), _Px(484), _Px(98), _Px(34))

    Local $aWin = _PickerFill($idLv)
    GUISetState(@SW_SHOW, $hDlg)

    Local $vRes = 0
    While 1
        _IdleWork()
        GUISwitch($hDlg)
        Switch GUIGetMsg()
            Case $GUI_EVENT_CLOSE, $idCancel
                ExitLoop
            Case $idRefresh
                $aWin = _PickerFill($idLv)
            Case $idOk
                Local $n = UBound($aWin) - 1
                Local $aSel[$n + 1][10]
                Local $m = 0
                For $i = 0 To $n - 1
                    Local $bTake = False
                    If $bMulti Then
                        $bTake = _GUICtrlListView_GetItemChecked($idLv, $i)
                    Else
                        $bTake = _GUICtrlListView_GetItemSelected($idLv, $i)
                    EndIf
                    If Not $bTake Then ContinueLoop
                    For $f = 0 To 9
                        $aSel[$m][$f] = $aWin[$i][$f]
                    Next
                    $m += 1
                Next
                If $m = 0 Then
                    MsgBox(48, _T("Offene Fenster"), _T("Bitte mindestens ein Fenster auswählen."), 0, $hDlg)
                    ContinueLoop
                EndIf
                ReDim $aSel[$m][10]
                $vRes = $aSel
                ExitLoop
        EndSwitch
    WEnd

    GUISetState(@SW_ENABLE, $hParent)
    GUIDelete($hDlg)
    GUISwitch($hParent)
    WinActivate($hParent)
    Return $vRes
EndFunc

Func _PickerFill($idLv)
    Local $aWin = _ListAppWindows()
    _GUICtrlListView_BeginUpdate($idLv)
    _GUICtrlListView_DeleteAllItems($idLv)
    For $i = 0 To UBound($aWin) - 2
        Local $iIdx = _GUICtrlListView_AddItem($idLv, StringRegExpReplace($aWin[$i][1], "^.*\\", ""))
        _GUICtrlListView_AddSubItem($idLv, $iIdx, _IIf($aWin[$i][9] <> "", $aWin[$i][9], $aWin[$i][2]), 1)
        For $f = 3 To 8
            _GUICtrlListView_AddSubItem($idLv, $iIdx, _IIf($f = 7, _T($aWin[$i][$f]), $aWin[$i][$f]), $f - 1)
        Next
    Next
    _GUICtrlListView_EndUpdate($idLv)
    Return $aWin
EndFunc

; ---- Dialog für eine Aktion --------------------------------------------------
Func _ActionDialog($hParent, ByRef $aOne)
    Local $hDlg = GUICreate(_T("Aktion"), _Px(600), _Px(430), -1, -1, BitOR($WS_CAPTION, $WS_SYSMENU), -1, $hParent)
    GUISetBkColor(0xF4F5F7)
    GUISetFont(10, 400, 0, "Segoe UI")
    GUISetState(@SW_DISABLE, $hParent)
    GUISwitch($hDlg) ; wichtig: GUISetState mit Handle macht sonst das Elternfenster zum aktuellen GUI

    GUICtrlCreateLabel(_T("Programm, Verknüpfung, Datei oder Webadresse"), _Px(16), _Px(14), _Px(560), _Px(20))
    GUICtrlSetFont(-1, 10, 600)
    Local $idProg = GUICtrlCreateInput($aOne[$A_PROG], _Px(16), _Px(36), _Px(520), _Px(26))
    Local $idBrowse = GUICtrlCreateButton("...", _Px(542), _Px(35), _Px(42), _Px(28))

    GUICtrlCreateLabel(_T("Parameter"), _Px(16), _Px(76), _Px(130), _Px(22))
    Local $idParam = GUICtrlCreateInput($aOne[$A_PARAM], _Px(150), _Px(73), _Px(434), _Px(26))
    GUICtrlCreateLabel(_T("Arbeitsordner"), _Px(16), _Px(108), _Px(130), _Px(22))
    Local $idDir = GUICtrlCreateInput($aOne[$A_DIR], _Px(150), _Px(105), _Px(434), _Px(26))
    GUICtrlCreateLabel(_T("Fenster (optional)"), _Px(16), _Px(140), _Px(130), _Px(22))
    Local $idWin = GUICtrlCreateInput($aOne[$A_WIN], _Px(150), _Px(137), _Px(434), _Px(26))
    GUICtrlSetTip($idWin, _T("Leer lassen = Fenster wird über das Programm erkannt.") & @CRLF & _
            _T("Sonst AutoIt-Fensterbeschreibung, z.B. [CLASS:Notepad] oder ein Teil des Titels."))

    GUICtrlCreateGroup(_T("Fensterposition (leer = nicht verschieben)"), _Px(16), _Px(176), _Px(568), _Px(122))
    GUICtrlCreateLabel("X", _Px(32), _Px(205), _Px(16), _Px(22))
    Local $idX = GUICtrlCreateInput($aOne[$A_X], _Px(50), _Px(202), _Px(70), _Px(26))
    GUICtrlCreateLabel("Y", _Px(132), _Px(205), _Px(16), _Px(22))
    Local $idY = GUICtrlCreateInput($aOne[$A_Y], _Px(150), _Px(202), _Px(70), _Px(26))
    GUICtrlCreateLabel(_T("Breite"), _Px(234), _Px(205), _Px(45), _Px(22))
    Local $idW = GUICtrlCreateInput($aOne[$A_W], _Px(282), _Px(202), _Px(70), _Px(26))
    GUICtrlCreateLabel(_T("Höhe"), _Px(366), _Px(205), _Px(40), _Px(22))
    Local $idH = GUICtrlCreateInput($aOne[$A_H], _Px(408), _Px(202), _Px(70), _Px(26))
    GUICtrlCreateLabel(_T("Zustand"), _Px(32), _Px(250), _Px(60), _Px(22))
    Local $idState = GUICtrlCreateCombo("", _Px(96), _Px(246), _Px(120), _Px(26), $CBS_DROPDOWNLIST)
    GUICtrlSetData($idState, _T("normal") & "|" & _T("maximiert") & "|" & _T("minimiert"), _T($aOne[$A_STATE]))
    Local $idPick = GUICtrlCreateButton(_T("Aus offenen Fenstern ..."), _Px(232), _Px(244), _Px(180), _Px(30))
    Local $idCapture = GUICtrlCreateButton(_T("Anklicken (3 s) ..."), _Px(420), _Px(244), _Px(150), _Px(30))
    GUICtrlSetTip($idCapture, _T("Nach Klick 3 Sekunden Zeit, um das Zielfenster anzuklicken."))
    GUICtrlCreateGroup("", -99, -99, 1, 1)

    Local $idReuse = GUICtrlCreateCheckbox(_T("Wenn schon offen: vorhandenes Fenster verwenden statt neu starten"), _Px(16), _Px(310), _Px(568), _Px(24))
    If $aOne[$A_REUSE] = "1" Then GUICtrlSetState($idReuse, $GUI_CHECKED)
    GUICtrlCreateLabel(_T("Max. Wartezeit auf das Fenster (Sekunden)"), _Px(16), _Px(345), _Px(290), _Px(22))
    Local $idWait = GUICtrlCreateInput($aOne[$A_WAIT], _Px(310), _Px(342), _Px(50), _Px(26), $ES_NUMBER)

    Local $idOk = GUICtrlCreateButton("OK", _Px(384), _Px(384), _Px(95), _Px(34), $BS_DEFPUSHBUTTON)
    GUICtrlSetFont(-1, 10, 600)
    Local $idCancel = GUICtrlCreateButton(_T("Abbrechen"), _Px(489), _Px(384), _Px(95), _Px(34))
    GUISetState(@SW_SHOW, $hDlg)

    Local $bOk = False, $aCap
    While 1
        _IdleWork()
        GUISwitch($hDlg)
        Switch GUIGetMsg()
            Case $GUI_EVENT_CLOSE, $idCancel
                ExitLoop
            Case $idBrowse
                Local $s = FileOpenDialog(_T("Programm wählen"), @ProgramFilesDir, _T("Programme (*.exe;*.lnk;*.bat;*.cmd)|Alle Dateien (*.*)"), 1, "", $hDlg)
                If Not @error Then GUICtrlSetData($idProg, $s)
            Case $idPick
                Local $aPick = _WindowPicker($hDlg, False)
                GUISwitch($hDlg)
                If IsArray($aPick) Then
                    GUICtrlSetData($idProg, $aPick[0][1])
                    If $aPick[0][9] <> "" Then GUICtrlSetData($idParam, $aPick[0][9])
                    GUICtrlSetData($idX, $aPick[0][3])
                    GUICtrlSetData($idY, $aPick[0][4])
                    GUICtrlSetData($idW, $aPick[0][5])
                    GUICtrlSetData($idH, $aPick[0][6])
                    GUICtrlSetData($idState, _T($aPick[0][7]))
                EndIf
            Case $idCapture
                $aCap = _CaptureWindow($hDlg, $hParent)
                GUISwitch($hDlg)
                If IsArray($aCap) Then
                    If $aCap[0] <> "" Then GUICtrlSetData($idProg, $aCap[0])
                    GUICtrlSetData($idX, $aCap[1])
                    GUICtrlSetData($idY, $aCap[2])
                    GUICtrlSetData($idW, $aCap[3])
                    GUICtrlSetData($idH, $aCap[4])
                    GUICtrlSetData($idState, _T($aCap[5]))
                    If $aCap[6] <> "" Then GUICtrlSetData($idParam, $aCap[6])
                EndIf
            Case $idOk
                $aOne[$A_PROG] = StringStripWS(GUICtrlRead($idProg), 3)
                $aOne[$A_PARAM] = GUICtrlRead($idParam)
                $aOne[$A_DIR] = StringStripWS(GUICtrlRead($idDir), 3)
                $aOne[$A_WIN] = StringStripWS(GUICtrlRead($idWin), 3)
                $aOne[$A_X] = StringStripWS(GUICtrlRead($idX), 3)
                $aOne[$A_Y] = StringStripWS(GUICtrlRead($idY), 3)
                $aOne[$A_W] = StringStripWS(GUICtrlRead($idW), 3)
                $aOne[$A_H] = StringStripWS(GUICtrlRead($idH), 3)
                $aOne[$A_STATE] = _StateKey(GUICtrlRead($idState)) ; intern immer deutsch speichern
                $aOne[$A_REUSE] = _IIf(BitAND(GUICtrlRead($idReuse), $GUI_CHECKED), "1", "0")
                $aOne[$A_WAIT] = GUICtrlRead($idWait)
                If $aOne[$A_PROG] = "" And $aOne[$A_WIN] = "" Then
                    MsgBox(48, _T("Aktion"), _T("Bitte ein Programm oder ein Fenster angeben."), 0, $hDlg)
                    ContinueLoop
                EndIf
                $bOk = True
                ExitLoop
        EndSwitch
    WEnd

    GUISetState(@SW_ENABLE, $hParent)
    GUIDelete($hDlg)
    GUISwitch($hParent)
    WinActivate($hParent)
    Return $bOk
EndFunc

; Fenster per Klick "merken": Programm, Position, Größe, Zustand
Func _CaptureWindow($hDlg, $hParent)
    GUISetState(@SW_HIDE, $hDlg)
    GUISetState(@SW_HIDE, $hParent)
    For $i = 3 To 1 Step -1
        ToolTip(_T("Jetzt das Zielfenster anklicken ... ") & $i, Default, Default, "MacropadTool", 1)
        Sleep(1000)
    Next
    ToolTip("")
    Local $hWnd = WinGetHandle("[ACTIVE]")
    Local $aRes = 0
    If $hWnd And $hWnd <> $hDlg And $hWnd <> $hParent Then
        Local $r = _NormalRect($hWnd)
        If IsArray($r) Then
            Local $a[7] = [_WinAPI_GetProcessFileName(WinGetProcess($hWnd)), $r[0], $r[1], $r[2], $r[3], $r[4], ""]
            If _IsExplorer($a[0]) Then $a[6] = _ExplorerPath($hWnd)
            $aRes = $a
        EndIf
    EndIf
    GUISetState(@SW_SHOW, $hParent)
    GUISetState(@SW_SHOW, $hDlg)
    WinActivate($hDlg)
    Return $aRes
EndFunc
