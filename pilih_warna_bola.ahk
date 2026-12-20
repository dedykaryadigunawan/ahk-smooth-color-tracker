#Requires AutoHotkey v2.0
#SingleInstance Force

CoordMode("Mouse", "Screen")
CoordMode("Pixel", "Screen")

try ProcessSetPriority("AboveNormal")

; ===================== VARIABEL GLOBAL =====================
global gIsFrozen := false
global gFreezeGui := "", gFreezePic := "", gHudGui := "", gBannerGui := ""
global gLoupeCtrl := "", gHudSwatch := "", gHudHex := "", gHudRgb := "", gHudAhk := ""
global gFreezeDC := 0, gFreezeBmp := 0, gFreezeOldBmp := 0, gDisplayBmp := 0
global gVirtX := 0, gVirtY := 0, gVirtW := 0, gVirtH := 0
global gLastHex := "", gLastRx := -1, gLastRy := -1
global gPendingPick := ""
global gActiveColor := ""
global gHistoryColors := []
global gHistorySlots := []

; Variabel pelacakan warna (Aim halus seperti manusia)
global gIsTracking := false
global gTimerBoosted := false
global gScanDC := 0, gScanBmp := 0, gScanOldBmp := 0, gScanBits := 0
global gBufW := 0, gBufH := 0
global gMaskBuf := "", gMatchBuf := "", gQueueBuf := "", gWorkCells := 0

; Parameter tracking (disesuaikan agar kalem & anti-overshoot)
global gTol := 22
global gScanW := 460
global gPowerPct := 42
global gSmoothPct := 68      ; Kehalusan pergerakan (EMA + damping)
global gMaxStep := 22
global gRecoilPull := 0
global gOffsetY := 0
global gShowOverlay := 1
global gMousePass := 1
global gTrackMode := "hold"  ; "toggle" | "hold"

; State target terhaluskan, prediksi kecepatan & sub-pixel carry
global gHasLastTarget := false
global gLastTargetX := 0.0, gLastTargetY := 0.0, gLastTargetR := 12, gLastTargetTick := 0
global gSmoothX := 0.0, gSmoothY := 0.0
global gVelX := 0.0, gVelY := 0.0
global gCarryX := 0.0, gCarryY := 0.0
global gLastShiftX := 0.0, gLastShiftY := 0.0
global gLastFrameSig := -1, gLastMoveTick := 0
global gLastStatusTick := 0, gLastOverlayTick := 0, gLastRecoilTick := 0

; Overlay kotak target & area scan (layered click-through penuh)
global gTargetGui := "", gScanBoxGui := ""
global gTargetState := { x: 0, y: 0, w: 0, h: 0, visible: false, affinitySet: false }
global gScanBoxState := { x: 0, y: 0, w: 0, h: 0, visible: false, affinitySet: false }

; Pengaturan tombol dinamis (disimpan ke INI)
global gConfigPath := A_ScriptDir "\pengaturan_warna.ini"
global gFreezeHotkey := "", gBoundFreezeDown := ""
global gTrackHotkey := "", gBoundTrackDown := "", gBoundTrackUp := ""

global gFreezeLabels := [
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
    "XButton1 (Mouse Samping 1)", "XButton2 (Mouse Samping 2)",
    "MButton (Scroll Tengah)", "CapsLock", "Kustom (Keyboard)"
]
global gFreezeKeys := [
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
    "XButton1", "XButton2", "MButton", "CapsLock", "__CUSTOM__"
]

global gTrackLabels := [
    "RButton (Klik Kanan)", "LButton (Klik Kiri)",
    "XButton1 (Mouse Samping 1)", "XButton2 (Mouse Samping 2)",
    "MButton (Scroll Tengah)",
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
    "CapsLock", "Kustom (Keyboard)"
]
global gTrackKeys := [
    "RButton", "LButton", "XButton1", "XButton2", "MButton",
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
    "CapsLock", "__CUSTOM__"
]

global gTrackModes := ["Toggle (On/Off)", "Hold (Tahan)"]

; Kursor crosshair bawaan Windows (IDC_CROSS = 32515)
global gCrossCursor := DllCall("User32\LoadCursor", "Ptr", 0, "Ptr", 32515, "Ptr")

; ===================== GUI UTAMA =====================
mainGui := Gui("+AlwaysOnTop", "Pemilih & Pelacak Warna (AHK v2 - Smooth)")
mainGui.MarginX := 14
mainGui.MarginY := 12
mainGui.BackColor := "111827"
mainGui.SetFont("s10 Bold", "Segoe UI")

btnPick := mainGui.Add("Button", "x14 y12 w328 h34 Default", "Pilih Warna (Freeze)  [F1]")
btnPick.OnEvent("Click", (*) => StartFreeze())

; Kotak tampilan warna utama
swatchCtrl := mainGui.Add("Text", "x14 y54 w80 h80 +Border Background1F2937")

; Detail warna terpilih
mainGui.SetFont("s8 Norm", "Segoe UI")
mainGui.Add("Text", "x104 y54 w36 h16 c9CA3AF", "HEX:")
mainGui.SetFont("s11 Bold", "Consolas")
txtHex := mainGui.Add("Text", "x142 y51 w128 h22 cFFFFFF", "#------")
mainGui.SetFont("s8 Norm", "Segoe UI")
btnCopyHex := mainGui.Add("Button", "x286 y51 w56 h22", "Salin")
btnCopyHex.OnEvent("Click", (*) => CopyColorValue("hex"))

mainGui.Add("Text", "x104 y79 w36 h16 c9CA3AF", "AHK:")
mainGui.SetFont("s10 Bold", "Consolas")
txtAhk := mainGui.Add("Text", "x142 y77 w128 h20 c38BDF8", "0x------")
mainGui.SetFont("s8 Norm", "Segoe UI")
btnCopyAhk := mainGui.Add("Button", "x286 y76 w56 h22", "Salin")
btnCopyAhk.OnEvent("Click", (*) => CopyColorValue("ahk"))

mainGui.SetFont("s9 Norm", "Consolas")
txtRgb := mainGui.Add("Text", "x104 y102 w238 h18 cE5E7EB", "RGB: -, -, -")
mainGui.SetFont("s8 Norm", "Segoe UI")
txtPos := mainGui.Add("Text", "x104 y121 w238 h16 c9CA3AF", "Posisi: X -, Y -")

; Riwayat 6 warna terakhir
mainGui.SetFont("s8 Bold", "Segoe UI")
mainGui.Add("Text", "x14 y142 w328 h16 c9CA3AF", "Riwayat Warna Terakhir (klik untuk pilih ulang):")
loop 6 {
    idx := A_Index
    xPos := 14 + (idx - 1) * 55
    slot := mainGui.Add("Text", "x" xPos " y160 w50 h24 +Border Background1F2937")
    slot.OnEvent("Click", SelectFromHistory.Bind(idx))
    gHistorySlots.Push(slot)
}

; Pengaturan Tombol Freeze
mainGui.SetFont("s8 Bold", "Segoe UI")
mainGui.Add("Text", "x14 y194 w328 h16 c9CA3AF", "Tombol Freeze (Pilih Warna):")
mainGui.SetFont("s9 Norm", "Segoe UI")
ddlFreeze := mainGui.Add("DropDownList", "x14 y212 w164", gFreezeLabels)
ddlFreeze.OnEvent("Change", OnFreezePresetChanged)
hkFreeze := mainGui.Add("Hotkey", "x184 y212 w94 h22 Disabled")
btnApplyFreeze := mainGui.Add("Button", "x284 y211 w58 h24 Disabled", "Pakai")
btnApplyFreeze.OnEvent("Click", (*) => ApplyCustomHotkey("freeze"))

; Bagian Lacak Warna (Aim Halus)
mainGui.SetFont("s10 Bold", "Segoe UI")
btnTrack := mainGui.Add("Button", "x14 y246 w328 h36", "Mulai Lacak Warna  [Klik Kanan]")
btnTrack.OnEvent("Click", (*) => ToggleTracking())

mainGui.SetFont("s8 Bold", "Segoe UI")
mainGui.Add("Text", "x14 y292 w150 h16 c9CA3AF", "Tombol Lacak:")
mainGui.SetFont("s9 Norm", "Segoe UI")
ddlTrackMode := mainGui.Add("DropDownList", "x184 y288 w158", gTrackModes)
ddlTrackMode.OnEvent("Change", OnTrackModeChanged)

ddlTrackKey := mainGui.Add("DropDownList", "x14 y316 w164", gTrackLabels)
ddlTrackKey.OnEvent("Change", OnTrackPresetChanged)
hkTrack := mainGui.Add("Hotkey", "x184 y316 w94 h22 Disabled")
btnApplyTrack := mainGui.Add("Button", "x284 y315 w58 h24 Disabled", "Pakai")
btnApplyTrack.OnEvent("Click", (*) => ApplyCustomHotkey("track"))

mainGui.SetFont("s8 Norm", "Segoe UI")
chkMousePass := mainGui.Add("CheckBox", "x14 y343 w328 h18 cE5E7EB Checked", "Teruskan klik mouse (~) ke game (bisa sambil bidik/tembak)")
chkMousePass.OnEvent("Click", OnMousePassChanged)

; Slider Pengaturan Lacak
mainGui.Add("Text", "x14 y370 w102 h18 cE5E7EB", "Toleransi Warna")
sldTol := mainGui.Add("Slider", "x118 y366 w174 h24 Range0-80 ToolTip", 22)
txtTol := mainGui.Add("Text", "x296 y370 w46 h18 Right c38BDF8", "22")
sldTol.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y398 w102 h18 cE5E7EB", "Area Scan (px)")
sldFov := mainGui.Add("Slider", "x118 y394 w174 h24 Range200-960 TickInterval120 ToolTip", 460)
txtFov := mainGui.Add("Text", "x296 y398 w46 h18 Right c38BDF8", "460")
sldFov.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y426 w102 h18 cE5E7EB", "Kekuatan Kunci")
sldPower := mainGui.Add("Slider", "x118 y422 w174 h24 Range20-110 ToolTip", 42)
txtPower := mainGui.Add("Text", "x296 y426 w46 h18 Right c38BDF8", "42%")
sldPower.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y454 w102 h18 cE5E7EB", "Kehalusan Aim")
sldSmooth := mainGui.Add("Slider", "x118 y450 w174 h24 Range0-90 ToolTip", 68)
txtSmooth := mainGui.Add("Text", "x296 y454 w46 h18 Right c38BDF8", "68%")
sldSmooth.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y482 w102 h18 cE5E7EB", "Batas Loncat")
sldMaxStep := mainGui.Add("Slider", "x118 y478 w174 h24 Range12-110 ToolTip", 22)
txtMaxStep := mainGui.Add("Text", "x296 y482 w46 h18 Right c38BDF8", "22")
sldMaxStep.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y510 w102 h18 cE5E7EB", "Anti-Recoil (px)")
sldRecoil := mainGui.Add("Slider", "x118 y506 w174 h24 Range0-15 ToolTip", 0)
txtRecoil := mainGui.Add("Text", "x296 y510 w46 h18 Right c38BDF8", "0 px")
sldRecoil.OnEvent("Change", (*) => OnSliderChanged(true))

mainGui.Add("Text", "x14 y538 w102 h18 cE5E7EB", "Offset Y (px)")
sldOffsetY := mainGui.Add("Slider", "x118 y534 w174 h24 Range-120-120 ToolTip", 0)
txtOffsetY := mainGui.Add("Text", "x296 y538 w46 h18 Right c38BDF8", "0")
sldOffsetY.OnEvent("Change", (*) => OnSliderChanged(true))

; Checkbox bawah
chkOverlay := mainGui.Add("CheckBox", "x14 y566 w176 cE5E7EB Checked", "Tampilkan kotak target")
chkOverlay.OnEvent("Click", (ctrl, *) => SaveOverlaySetting(ctrl.Value))

chkTop := mainGui.Add("CheckBox", "x206 y566 w136 cE5E7EB Checked", "Always on Top")
chkTop.OnEvent("Click", (ctrl, *) => mainGui.Opt(ctrl.Value ? "+AlwaysOnTop" : "-AlwaysOnTop"))

; Status bawah
txtStatus := mainGui.Add("Text", "x14 y592 w328 h42 c34D399", "Siap. Pilih warna target terlebih dahulu.")

; ===================== MUAT KONFIGURASI INI =====================
LoadSettings()

mainGui.OnEvent("Close", (*) => CleanupAndExit())
mainGui.Show("w356 h642")

InitOverlays()

; ===================== EVENT PESAN & HOTKEY ESC =====================
OnMessage(0x0201, OnFreezeClick)     ; WM_LBUTTONDOWN
OnMessage(0x0204, OnFreezeCancel)    ; WM_RBUTTONDOWN
OnMessage(0x0020, OnSetCursor)       ; WM_SETCURSOR
OnMessage(0x0084, OnOverlayHitTest)  ; WM_NCHITTEST

#HotIf gIsFrozen
Escape::EndFreeze(false)
#HotIf

; ===================== INISIALISASI PENGATURAN =====================
LoadSettings() {
    global gConfigPath, gFreezeKeys, gTrackKeys, gTrackMode, gMousePass
    global gTol, gScanW, gPowerPct, gSmoothPct, gMaxStep, gRecoilPull, gOffsetY, gShowOverlay
    global ddlFreeze, hkFreeze, btnApplyFreeze, ddlTrackKey, hkTrack, btnApplyTrack, ddlTrackMode
    global chkMousePass, sldTol, sldFov, sldPower, sldSmooth, sldMaxStep, sldRecoil, sldOffsetY, chkOverlay
    global txtStatus, gFreezeHotkey, gTrackHotkey

    savedFreeze := Trim(IniRead(gConfigPath, "Pengaturan", "TombolFreeze", "F1"))
    savedTrack := Trim(IniRead(gConfigPath, "Pengaturan", "TombolLacak", "RButton"))
    if (savedFreeze = "")
        savedFreeze := "F1"
    if (savedTrack = "")
        savedTrack := "RButton"
    if (StrLower(StripHotkeyMods(savedTrack)) = StrLower(StripHotkeyMods(savedFreeze)))
        savedTrack := (StrLower(StripHotkeyMods(savedFreeze)) = "rbutton") ? "F2" : "RButton"

    savedMode := Trim(IniRead(gConfigPath, "Pengaturan", "ModeLacak", "hold"))
    gTrackMode := (savedMode = "toggle") ? "toggle" : "hold"
    ddlTrackMode.Value := (gTrackMode = "hold") ? 2 : 1

    gMousePass := Integer(IniRead(gConfigPath, "Pengaturan", "TeruskanMouse", "1")) ? 1 : 0
    chkMousePass.Value := gMousePass

    gTol := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "Toleransi", "22")), 0, 80)
    gScanW := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "AreaScan", "460")), 200, 960)
    gPowerPct := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "KekuatanKunci", "42")), 20, 110)
    gSmoothPct := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "KehalusanAim", "68")), 0, 90)
    gMaxStep := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "BatasLoncat", "22")), 12, 110)
    gRecoilPull := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "AntiRecoil", "0")), 0, 15)
    gOffsetY := Clamp(Integer(IniRead(gConfigPath, "Pengaturan", "OffsetY", "0")), -120, 120)
    gShowOverlay := Integer(IniRead(gConfigPath, "Pengaturan", "TampilOverlay", "1")) ? 1 : 0

    sldTol.Value := gTol
    sldFov.Value := gScanW
    sldPower.Value := gPowerPct
    sldSmooth.Value := gSmoothPct
    sldMaxStep.Value := gMaxStep
    sldRecoil.Value := gRecoilPull
    sldOffsetY.Value := gOffsetY
    chkOverlay.Value := gShowOverlay
    OnSliderChanged(false)

    SyncHotkeyDropdown(savedFreeze, gFreezeKeys, ddlFreeze, hkFreeze, btnApplyFreeze)
    SyncHotkeyDropdown(savedTrack, gTrackKeys, ddlTrackKey, hkTrack, btnApplyTrack)

    if (!ApplyKeyBinding("freeze", savedFreeze, false)) {
        SyncHotkeyDropdown("F1", gFreezeKeys, ddlFreeze, hkFreeze, btnApplyFreeze)
        ApplyKeyBinding("freeze", "F1", false)
    }
    if (!ApplyKeyBinding("track", savedTrack, false)) {
        fallback := (StrLower(StripHotkeyMods(gFreezeHotkey)) = "f2") ? "F3" : "F2"
        SyncHotkeyDropdown(fallback, gTrackKeys, ddlTrackKey, hkTrack, btnApplyTrack)
        ApplyKeyBinding("track", fallback, false)
    }

    txtStatus.Value := "Siap. Tekan " FormatHotkeyLabel(gFreezeHotkey) " untuk pilih warna, lalu "
        . FormatHotkeyLabel(gTrackHotkey) " (" ((gTrackMode = "hold") ? "tahan" : "on/off") ") untuk melacak."
}

SyncHotkeyDropdown(keyStr, keyArr, ddlCtrl, hkCtrl, btnCtrl) {
    matched := 0
    loop keyArr.Length - 1 {
        if (StrLower(keyArr[A_Index]) = StrLower(keyStr)) {
            matched := A_Index
            break
        }
    }
    if (matched > 0) {
        ddlCtrl.Value := matched
        hkCtrl.Enabled := false
        btnCtrl.Enabled := false
    } else {
        ddlCtrl.Value := keyArr.Length
        hkCtrl.Value := keyStr
        hkCtrl.Enabled := true
        btnCtrl.Enabled := true
    }
}

OnSliderChanged(saveToIni := true) {
    global sldTol, sldFov, sldPower, sldSmooth, sldMaxStep, sldRecoil, sldOffsetY
    global txtTol, txtFov, txtPower, txtSmooth, txtMaxStep, txtRecoil, txtOffsetY
    global gTol, gScanW, gPowerPct, gSmoothPct, gMaxStep, gRecoilPull, gOffsetY, gConfigPath

    gTol := sldTol.Value
    gScanW := sldFov.Value
    gPowerPct := sldPower.Value
    gSmoothPct := sldSmooth.Value
    gMaxStep := sldMaxStep.Value
    gRecoilPull := sldRecoil.Value
    gOffsetY := sldOffsetY.Value

    txtTol.Value := gTol
    txtFov.Value := gScanW
    txtPower.Value := gPowerPct "%"
    txtSmooth.Value := gSmoothPct "%"
    txtMaxStep.Value := gMaxStep
    txtRecoil.Value := gRecoilPull " px"
    txtOffsetY.Value := gOffsetY

    if (saveToIni) {
        try {
            IniWrite(gTol, gConfigPath, "Pengaturan", "Toleransi")
            IniWrite(gScanW, gConfigPath, "Pengaturan", "AreaScan")
            IniWrite(gPowerPct, gConfigPath, "Pengaturan", "KekuatanKunci")
            IniWrite(gSmoothPct, gConfigPath, "Pengaturan", "KehalusanAim")
            IniWrite(gMaxStep, gConfigPath, "Pengaturan", "BatasLoncat")
            IniWrite(gRecoilPull, gConfigPath, "Pengaturan", "AntiRecoil")
            IniWrite(gOffsetY, gConfigPath, "Pengaturan", "OffsetY")
        }
    }
}

SaveOverlaySetting(val) {
    global gShowOverlay, gConfigPath
    gShowOverlay := val ? 1 : 0
    if (!gShowOverlay)
        HideOverlays()
    try IniWrite(gShowOverlay, gConfigPath, "Pengaturan", "TampilOverlay")
}

OnMousePassChanged(ctrl, *) {
    global gMousePass, gConfigPath, gTrackHotkey
    gMousePass := ctrl.Value ? 1 : 0
    try IniWrite(gMousePass, gConfigPath, "Pengaturan", "TeruskanMouse")
    if (gTrackHotkey != "")
        ApplyKeyBinding("track", gTrackHotkey, false)
}

OnTrackModeChanged(ctrl, *) {
    global gTrackMode, gConfigPath, gIsTracking, txtStatus
    gTrackMode := (ctrl.Value = 2) ? "hold" : "toggle"
    if (gIsTracking)
        StopTracking()
    try IniWrite(gTrackMode, gConfigPath, "Pengaturan", "ModeLacak")
    txtStatus.Value := "Mode lacak: " ((gTrackMode = "hold") ? "Tahan tombol untuk melacak." : "Tekan tombol untuk On/Off.")
}

; ===================== FUNGSI HOTKEY DINAMIS =====================
IsNotFrozenOrEditing(*) {
    global gIsFrozen, mainGui, hkFreeze, hkTrack
    if (gIsFrozen)
        return false
    try {
        if (IsObject(mainGui) && WinActive("ahk_id " mainGui.Hwnd)
            && (mainGui.FocusedCtrl = hkFreeze || mainGui.FocusedCtrl = hkTrack))
            return false
    }
    return true
}

FreezeHotkeyCallback(*) => StartFreeze()

TrackHotkeyCallback(*) {
    global gTrackMode, mainGui, gTrackHotkey
    try {
        baseKey := StripHotkeyMods(gTrackHotkey)
        if ((baseKey = "LButton" || baseKey = "RButton") && WinActive("ahk_id " mainGui.Hwnd))
            return
    }
    if (gTrackMode = "hold")
        StartTracking()
    else
        ToggleTracking()
}

TrackHotkeyUpCallback(*) {
    global gTrackMode
    if (gTrackMode = "hold")
        StopTracking()
}

OnFreezePresetChanged(ctrl, *) {
    global gFreezeKeys, hkFreeze, btnApplyFreeze, txtStatus
    if (ctrl.Value = gFreezeKeys.Length) {
        hkFreeze.Enabled := true
        btnApplyFreeze.Enabled := true
        hkFreeze.Focus()
        txtStatus.Value := "Tekan kombinasi tombol Freeze lalu klik Pakai."
    } else {
        hkFreeze.Enabled := false
        btnApplyFreeze.Enabled := false
        ApplyKeyBinding("freeze", gFreezeKeys[ctrl.Value], true)
    }
}

OnTrackPresetChanged(ctrl, *) {
    global gTrackKeys, hkTrack, btnApplyTrack, txtStatus
    if (ctrl.Value = gTrackKeys.Length) {
        hkTrack.Enabled := true
        btnApplyTrack.Enabled := true
        hkTrack.Focus()
        txtStatus.Value := "Tekan kombinasi tombol Lacak lalu klik Pakai."
    } else {
        hkTrack.Enabled := false
        btnApplyTrack.Enabled := false
        ApplyKeyBinding("track", gTrackKeys[ctrl.Value], true)
    }
}

ApplyCustomHotkey(kind) {
    global hkFreeze, hkTrack, txtStatus
    rawKey := Trim((kind = "freeze") ? hkFreeze.Value : hkTrack.Value)
    if (rawKey = "") {
        txtStatus.Value := "Kotak tombol kosong. Tekan tombol dulu."
        return
    }
    ApplyKeyBinding(kind, rawKey, true)
}

NeedsPassthrough(keyName) {
    global gMousePass
    if (keyName = "RButton" || keyName = "LButton")
        return true
    if (gMousePass && (keyName = "MButton" || keyName = "XButton1" || keyName = "XButton2"))
        return true
    return false
}

BuildBindString(rawKey, isTrack := false) {
    if (isTrack && NeedsPassthrough(rawKey))
        return "~*" rawKey
    return rawKey
}

ApplyKeyBinding(kind, newKey, saveToIni := true) {
    global gFreezeHotkey, gBoundFreezeDown
    global gTrackHotkey, gBoundTrackDown, gBoundTrackUp
    global gConfigPath, btnPick, txtStatus, gIsTracking

    newKey := Trim(newKey)
    if (newKey = "")
        return false

    otherKey := (kind = "freeze") ? gTrackHotkey : gFreezeHotkey
    if (otherKey != "" && StrLower(StripHotkeyMods(newKey)) = StrLower(StripHotkeyMods(otherKey))) {
        txtStatus.Value := "Tombol " FormatHotkeyLabel(newKey) " sudah dipakai fungsi lain!"
        return false
    }

    if (kind = "track" && gIsTracking)
        StopTracking()

    oldDown := (kind = "freeze") ? gBoundFreezeDown : gBoundTrackDown
    oldUp := (kind = "freeze") ? "" : gBoundTrackUp
    newDown := BuildBindString(newKey, kind = "track")
    newUp := (kind = "track") ? (newDown " up") : ""
    cbDown := (kind = "freeze") ? FreezeHotkeyCallback : TrackHotkeyCallback

    HotIf(IsNotFrozenOrEditing)
    if (oldDown != "")
        try Hotkey(oldDown, "Off")
    if (oldUp != "")
        try Hotkey(oldUp, "Off")

    try {
        Hotkey(newDown, cbDown, "On")
        if (newUp != "")
            Hotkey(newUp, TrackHotkeyUpCallback, "On")
    } catch as err {
        try Hotkey(newDown, "Off")
        if (oldDown != "")
            try Hotkey(oldDown, cbDown, "On")
        if (oldUp != "")
            try Hotkey(oldUp, TrackHotkeyUpCallback, "On")
        HotIf()
        txtStatus.Value := "Tombol tidak valid: " newKey "`n" err.Message
        return false
    }
    HotIf()

    if (kind = "freeze") {
        gFreezeHotkey := newKey
        gBoundFreezeDown := newDown
        btnPick.Text := "Pilih Warna (Freeze)  [" FormatHotkeyLabel(newKey) "]"
        if (saveToIni) {
            try IniWrite(newKey, gConfigPath, "Pengaturan", "TombolFreeze")
            txtStatus.Value := "Tombol Freeze disimpan: " FormatHotkeyLabel(newKey)
        }
    } else {
        gTrackHotkey := newKey
        gBoundTrackDown := newDown
        gBoundTrackUp := newUp
        UpdateTrackButtonLabel()
        if (saveToIni) {
            try IniWrite(newKey, gConfigPath, "Pengaturan", "TombolLacak")
            extra := NeedsPassthrough(newKey) ? " (passthrough aktif)" : ""
            txtStatus.Value := "Tombol Lacak disimpan: " FormatHotkeyLabel(newKey) extra
        }
    }
    return true
}

UpdateTrackButtonLabel() {
    global btnTrack, gIsTracking, gTrackHotkey
    lbl := FormatHotkeyLabel(gTrackHotkey)
    btnTrack.Text := gIsTracking
        ? "Hentikan Lacak Warna  [" lbl "]"
        : "Mulai Lacak Warna  [" lbl "]"
}

FormatHotkeyLabel(hk) {
    if (hk = "RButton")
        return "Klik Kanan"
    if (hk = "LButton")
        return "Klik Kiri"
    if (hk = "MButton" || hk = "XButton1" || hk = "XButton2" || hk = "CapsLock")
        return hk
    if RegExMatch(hk, "^([!^+#]+)(.+)$", &m) {
        mods := StrReplace(m[1], "^", "Ctrl+")
        mods := StrReplace(mods, "!", "Alt+")
        mods := StrReplace(mods, "+", "Shift+")
        mods := StrReplace(mods, "#", "Win+")
        tail := (StrLen(m[2]) = 1) ? StrUpper(m[2]) : m[2]
        return mods tail
    }
    return (StrLen(hk) = 1) ? StrUpper(hk) : hk
}

StripHotkeyMods(hk) {
    return RegExReplace(hk, "^[~*$!^+#]+", "")
}

; ===================== OVERLAY LAYERED CLICK-THROUGH PENUH =====================
InitOverlays() {
    global gTargetGui, gScanBoxGui
    prevDHW := DetectHiddenWindows(true)
    try {
        ; 0x08080020 = WS_EX_NOACTIVATE | WS_EX_LAYERED | WS_EX_TRANSPARENT
        gTargetGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08080020")
        gTargetGui.BackColor := "FFFFFF"
        WinSetTransparent(225, "ahk_id " gTargetGui.Hwnd)

        gScanBoxGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08080020")
        gScanBoxGui.BackColor := "64748B"
        WinSetTransparent(140, "ahk_id " gScanBoxGui.Hwnd)
    } finally {
        DetectHiddenWindows(prevDHW)
    }
}

OnOverlayHitTest(wParam, lParam, msg, hwnd) {
    global gTargetGui, gScanBoxGui
    if ((IsObject(gTargetGui) && hwnd = gTargetGui.Hwnd) || (IsObject(gScanBoxGui) && hwnd = gScanBoxGui.Hwnd))
        return -1 ; HTTRANSPARENT
}

UpdateFrameOverlay(guiObj, state, x, y, w, h, thickness) {
    if (!IsObject(guiObj))
        return
    if (w < thickness * 2 + 2)
        w := thickness * 2 + 2
    if (h < thickness * 2 + 2)
        h := thickness * 2 + 2

    if (state.visible && x = state.x && y = state.y && w = state.w && h = state.h)
        return

    sizeChanged := (!state.visible || w != state.w || h != state.h)
    if (sizeChanged) {
        rgnOut := DllCall("Gdi32\CreateRectRgn", "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr")
        rgnIn := DllCall("Gdi32\CreateRectRgn", "Int", thickness, "Int", thickness, "Int", w - thickness, "Int", h - thickness, "Ptr")
        DllCall("Gdi32\CombineRgn", "Ptr", rgnOut, "Ptr", rgnOut, "Ptr", rgnIn, "Int", 4)
        DllCall("Gdi32\DeleteObject", "Ptr", rgnIn)
        DllCall("User32\SetWindowRgn", "Ptr", guiObj.Hwnd, "Ptr", rgnOut, "Int", state.visible)
        state.w := w
        state.h := h
    }

    if (!state.visible) {
        if (!state.affinitySet) {
            try DllCall("User32\SetWindowDisplayAffinity", "Ptr", guiObj.Hwnd, "UInt", 0x11)
            state.affinitySet := true
        }
        DllCall("User32\SetWindowPos", "Ptr", guiObj.Hwnd, "Ptr", -1, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x0050)
        state.visible := true
    } else {
        DllCall("User32\SetWindowPos", "Ptr", guiObj.Hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x0014)
    }

    state.x := x
    state.y := y
}

HideOverlays() {
    global gTargetGui, gTargetState, gScanBoxGui, gScanBoxState
    if (gTargetState.visible && IsObject(gTargetGui)) {
        gTargetGui.Hide()
        gTargetState.visible := false
    }
    if (gScanBoxState.visible && IsObject(gScanBoxGui)) {
        gScanBoxGui.Hide()
        gScanBoxState.visible := false
    }
}

; ===================== PELACAK WARNA HALUS (HUMAN-LIKE) =====================
ToggleTracking() {
    global gIsTracking
    if (gIsTracking)
        StopTracking()
    else
        StartTracking()
}

StartTracking() {
    global gIsTracking, gTimerBoosted, gActiveColor, gIsFrozen, gFreezeHotkey, txtStatus
    global gHasLastTarget, gVelX, gVelY, gCarryX, gCarryY, gLastShiftX, gLastShiftY
    global gLastFrameSig, gLastMoveTick, gLastStatusTick, gLastOverlayTick
    if (gIsFrozen || gIsTracking)
        return
    if (!IsObject(gActiveColor)) {
        txtStatus.Value := "Belum ada warna! Tekan " FormatHotkeyLabel(gFreezeHotkey) " lalu klik target dulu."
        return
    }
    gIsTracking := true
    gHasLastTarget := false
    gVelX := 0.0, gVelY := 0.0
    gCarryX := 0.0, gCarryY := 0.0
    gLastShiftX := 0.0, gLastShiftY := 0.0
    gLastFrameSig := -1
    gLastMoveTick := 0
    gLastStatusTick := 0
    gLastOverlayTick := 0
    if (!gTimerBoosted) {
        try DllCall("Winmm\timeBeginPeriod", "UInt", 1)
        gTimerBoosted := true
    }
    UpdateTrackButtonLabel()
    txtStatus.Value := "Melacak warna " gActiveColor.hex " (mode halus)..."
    SetTimer(TrackTick, 6)
}

StopTracking() {
    global gIsTracking, gTimerBoosted, gHasLastTarget, gVelX, gVelY, gCarryX, gCarryY
    global gLastShiftX, gLastShiftY, txtStatus
    if (!gIsTracking)
        return
    gIsTracking := false
    SetTimer(TrackTick, 0)
    if (gTimerBoosted) {
        try DllCall("Winmm\timeEndPeriod", "UInt", 1)
        gTimerBoosted := false
    }
    gHasLastTarget := false
    gVelX := 0.0, gVelY := 0.0
    gCarryX := 0.0, gCarryY := 0.0
    gLastShiftX := 0.0, gLastShiftY := 0.0
    HideOverlays()
    UpdateTrackButtonLabel()
    txtStatus.Value := "Pelacakan berhenti."
}

EnsureScanBuffer(w, h) {
    global gScanDC, gScanBmp, gScanOldBmp, gScanBits, gBufW, gBufH
    if (gScanDC && gBufW = w && gBufH = h)
        return true

    FreeScanBuffer()
    hdcScreen := DllCall("User32\GetDC", "Ptr", 0, "Ptr")
    if (!hdcScreen)
        return false

    gScanDC := DllCall("Gdi32\CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0)
    NumPut("Int", w, bi, 4)
    NumPut("Int", -h, bi, 8)
    NumPut("UShort", 1, bi, 12)
    NumPut("UShort", 32, bi, 14)
    NumPut("UInt", 0, bi, 16)

    pBits := 0
    gScanBmp := DllCall("Gdi32\CreateDIBSection", "Ptr", hdcScreen, "Ptr", bi, "UInt", 0, "Ptr*", &pBits, "Ptr", 0, "UInt", 0, "Ptr")
    DllCall("User32\ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    if (!gScanDC || !gScanBmp || !pBits) {
        FreeScanBuffer()
        return false
    }

    gScanOldBmp := DllCall("Gdi32\SelectObject", "Ptr", gScanDC, "Ptr", gScanBmp, "Ptr")
    gScanBits := pBits
    gBufW := w
    gBufH := h
    return true
}

EnsureWorkBuffers(totalCells) {
    global gMaskBuf, gMatchBuf, gQueueBuf, gWorkCells
    if (gWorkCells < totalCells) {
        gMaskBuf := Buffer(totalCells, 0)
        gMatchBuf := Buffer(totalCells * 4, 0)
        gQueueBuf := Buffer(totalCells * 4, 0)
        gWorkCells := totalCells
    }
    DllCall("Kernel32\RtlZeroMemory", "Ptr", gMaskBuf.Ptr, "UPtr", totalCells)
}

FreeScanBuffer() {
    global gScanDC, gScanBmp, gScanOldBmp, gScanBits, gBufW, gBufH
    if (gScanDC) {
        if (gScanOldBmp) {
            DllCall("Gdi32\SelectObject", "Ptr", gScanDC, "Ptr", gScanOldBmp, "Ptr")
            gScanOldBmp := 0
        }
        if (gScanBmp) {
            DllCall("Gdi32\DeleteObject", "Ptr", gScanBmp)
            gScanBmp := 0
        }
        DllCall("Gdi32\DeleteDC", "Ptr", gScanDC)
        gScanDC := 0
    }
    gScanBits := 0
    gBufW := 0
    gBufH := 0
}

ComputeFrameSig(scanW, scanH, scanLeft, scanTop) {
    global gScanBits, gHasLastTarget, gLastTargetX, gLastTargetY
    h := 2166136261
    r := 0
    while (r < 5) {
        y := ((r * 2 + 1) * scanH) // 10
        rowOff := y * scanW * 4
        c := 0
        while (c < 5) {
            x := ((c * 2 + 1) * scanW) // 10
            px := NumGet(gScanBits, rowOff + x * 4, "UInt") & 0xFFFFFF
            h := ((h ^ px) * 16777619) & 0xFFFFFFFF
            c += 1
        }
        r += 1
    }
    if (gHasLastTarget) {
        tx := Clamp(Round(gLastTargetX) - scanLeft, 0, scanW - 1)
        ty := Clamp(Round(gLastTargetY) - scanTop, 0, scanH - 1)
        pxT := NumGet(gScanBits, (ty * scanW + tx) * 4, "UInt") & 0xFFFFFF
        h := ((h ^ pxT) * 16777619) & 0xFFFFFFFF
    }
    return h
}

TrackTick() {
    global gIsTracking, gIsFrozen, gActiveColor, gTrackMode, gTrackHotkey
    global mainGui, gScanDC, gScanBits, gMaskBuf, gMatchBuf, gQueueBuf
    global gTol, gScanW, gPowerPct, gSmoothPct, gMaxStep, gRecoilPull, gOffsetY, gShowOverlay
    global gHasLastTarget, gLastTargetX, gLastTargetY, gLastTargetR, gLastTargetTick
    global gSmoothX, gSmoothY, gVelX, gVelY, gCarryX, gCarryY
    global gLastShiftX, gLastShiftY, gLastFrameSig, gLastMoveTick
    global gLastStatusTick, gLastOverlayTick, gLastRecoilTick
    global gTargetGui, gTargetState, gScanBoxGui, gScanBoxState, txtStatus

    if (!gIsTracking || gIsFrozen || !IsObject(gActiveColor))
        return

    nowTick := A_TickCount

    if (gTrackMode = "hold") {
        baseKey := StripHotkeyMods(gTrackHotkey)
        if (!GetKeyState(baseKey, "P")) {
            StopTracking()
            return
        }
    }

    if (WinActive("ahk_id " mainGui.Hwnd)) {
        HideOverlays()
        return
    }

    tStart := nowTick
    aimX := A_ScreenWidth // 2
    aimY := Clamp((A_ScreenHeight // 2) + gOffsetY, 0, A_ScreenHeight - 1)
    scanW := Min(gScanW, A_ScreenWidth)
    scanH := Min(Round(gScanW * 0.78), A_ScreenHeight)
    scanLeft := Clamp(aimX - (scanW // 2), 0, A_ScreenWidth - scanW)
    scanTop := Clamp(aimY - (scanH // 2), 0, A_ScreenHeight - scanH)

    if (gShowOverlay)
        UpdateFrameOverlay(gScanBoxGui, gScanBoxState, scanLeft, scanTop, scanW, scanH, 1)

    if (!EnsureScanBuffer(scanW, scanH))
        return

    hdcScreen := DllCall("User32\GetDC", "Ptr", 0, "Ptr")
    if (!hdcScreen)
        return
    DllCall("Gdi32\BitBlt", "Ptr", gScanDC, "Int", 0, "Int", 0, "Int", scanW, "Int", scanH, "Ptr", hdcScreen, "Int", scanLeft, "Int", scanTop, "UInt", 0x00CC0020)
    DllCall("User32\ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    if (!gIsTracking)
        return

    ; Anti dobel-frame: cegah kirim mouse_event 2x pada frame browser 60 Hz yang sama
    frameSig := ComputeFrameSig(scanW, scanH, scanLeft, scanTop)
    if (frameSig = gLastFrameSig && (nowTick - gLastMoveTick < 22))
        return
    gLastFrameSig := frameSig

    ; Estimasi posisi target lama setelah dikompensasi gerak kamera + momentum target ringan
    useSticky := (gHasLastTarget && (nowTick - gLastTargetTick <= 120))
    prevShiftX := gLastShiftX
    prevShiftY := gLastShiftY
    expX := gLastTargetX - prevShiftX + gVelX * 0.25
    expY := gLastTargetY - prevShiftY + gVelY * 0.25
    gLastShiftX := 0.0
    gLastShiftY := 0.0

    ; Step rapat supaya target jauh & kecil tidak mudah melompat di sela grid
    step := (scanW > 620) ? 5 : ((scanW > 380) ? 4 : 3)
    cols := (scanW - 1) // step + 1
    rows := (scanH - 1) // step + 1
    totalCells := cols * rows
    EnsureWorkBuffers(totalCells)

    tR := gActiveColor.r, tG := gActiveColor.g, tB := gActiveColor.b, tol := gTol
    rMin := Max(0, tR - tol), rMax := Min(255, tR + tol)
    gMin := Max(0, tG - tol), gMax := Min(255, tG + tol)
    bMin := Max(0, tB - tol), bMax := Min(255, tB + tol)

    ; 1) Tahap 1: Coarse scan
    matchCount := 0
    ly := 0
    ry := 0
    while (ly < scanH) {
        rowOff := ly * scanW * 4
        rowIdx := ry * cols
        lx := 0
        rx := 0
        while (lx < scanW) {
            px := NumGet(gScanBits, rowOff + lx * 4, "UInt")
            r := (px >> 16) & 0xFF
            if (r >= rMin && r <= rMax) {
                g := (px >> 8) & 0xFF
                if (g >= gMin && g <= gMax) {
                    b := px & 0xFF
                    if (b >= bMin && b <= bMax) {
                        idx := rowIdx + rx
                        NumPut("UChar", 1, gMaskBuf, idx)
                        NumPut("UInt", idx, gMatchBuf, matchCount * 4)
                        matchCount += 1
                        if (matchCount >= 3500) {
                            if (gTargetState.visible) {
                                gTargetGui.Hide()
                                gTargetState.visible := false
                            }
                            if (nowTick - gLastStatusTick >= 150) {
                                gLastStatusTick := nowTick
                                txtStatus.Value := "Terlalu banyak area cocok (>3500). Perkecil Toleransi Warna."
                            }
                            return
                        }
                    }
                }
            }
            lx += step
            rx += 1
        }
        ly += step
        ry += 1
    }

    ; 2) Pengelompokan 8-arah: pisahkan target global vs target yang sedang terkunci
    blobCount := 0
    foundGlobal := false
    gArea := 0, gDistSq := 1e18, gCx := 0, gCy := 0
    gMinX := 0, gMaxX := 0, gMinY := 0, gMaxY := 0

    foundLocked := false
    lArea := 0, lGateDistSq := 1e18, lCx := 0, lCy := 0
    lMinX := 0, lMaxX := 0, lMinY := 0, lMaxY := 0

    aimGridX := (aimX - scanLeft) / step
    aimGridY := (aimY - scanTop) / step
    lockGate := Max(95, gLastTargetR * 2.8 + 52)
    lockGateSq := lockGate * lockGate

    if (matchCount > 0) {
        mi := 0
        while (mi < matchCount) {
            startIdx := NumGet(gMatchBuf, mi * 4, "UInt")
            mi += 1
            if (NumGet(gMaskBuf, startIdx, "UChar") = 0)
                continue

            NumPut("UChar", 0, gMaskBuf, startIdx)
            qHead := 0
            qTail := 1
            NumPut("UInt", startIdx, gQueueBuf, 0)

            area := 0, sumX := 0, sumY := 0
            minX := cols, maxX := -1, minY := rows, maxY := -1

            while (qHead < qTail) {
                cur := NumGet(gQueueBuf, qHead * 4, "UInt")
                qHead += 1
                cy := cur // cols
                cx := cur - cy * cols

                area += 1
                sumX += cx
                sumY += cy
                if (cx < minX)
                    minX := cx
                if (cx > maxX)
                    maxX := cx
                if (cy < minY)
                    minY := cy
                if (cy > maxY)
                    maxY := cy

                nyStart := (cy > 0) ? cy - 1 : 0
                nyEnd := (cy + 1 < rows) ? cy + 1 : rows - 1
                nxStart := (cx > 0) ? cx - 1 : 0
                nxEnd := (cx + 1 < cols) ? cx + 1 : cols - 1

                ny := nyStart
                while (ny <= nyEnd) {
                    nRowIdx := ny * cols
                    nx := nxStart
                    while (nx <= nxEnd) {
                        nIdx := nRowIdx + nx
                        if (NumGet(gMaskBuf, nIdx, "UChar") = 1) {
                            NumPut("UChar", 0, gMaskBuf, nIdx)
                            NumPut("UInt", nIdx, gQueueBuf, qTail * 4)
                            qTail += 1
                        }
                        nx += 1
                    }
                    ny += 1
                }
            }

            bCx := sumX / area
            bCy := sumY / area
            candX := scanLeft + bCx * step
            candY := scanTop + bCy * step

            if (area = 1 && Abs(candX - aimX) <= 16 && Abs(candY - aimY) <= 16)
                continue

            if (area >= 4) {
                bboxW := maxX - minX + 1
                bboxH := maxY - minY + 1
                fillRatio := area / (bboxW * bboxH)
                aspect := (bboxW >= bboxH) ? (bboxW / bboxH) : (bboxH / bboxW)
                if (fillRatio < 0.20 || aspect > 4.2)
                    continue
            }

            blobCount += 1
            dxG := bCx - aimGridX
            dyG := bCy - aimGridY
            distSq := dxG * dxG + dyG * dyG

            if (!foundGlobal || area > gArea || (area = gArea && distSq < gDistSq)) {
                foundGlobal := true
                gArea := area, gDistSq := distSq
                gCx := bCx, gCy := bCy
                gMinX := minX, gMaxX := maxX, gMinY := minY, gMaxY := maxY
            }

            if (useSticky) {
                dxL := candX - expX
                dyL := candY - expY
                dLSq := dxL * dxL + dyL * dyL
                if (dLSq <= lockGateSq && (!foundLocked || dLSq < lGateDistSq)) {
                    foundLocked := true
                    lArea := area, lGateDistSq := dLSq
                    lCx := bCx, lCy := bCy
                    lMinX := minX, lMaxX := maxX, lMinY := minY, lMaxY := maxY
                }
            }
        }
    }

    ; 3) Putuskan target akhir dengan pemulihan mikro & masa tunggu halus
    useMicroRecover := false
    chosenCx := 0, chosenCy := 0, chosenArea := 0
    bestMinX := 0, bestMaxX := 0, bestMinY := 0, bestMaxY := 0
    rawX := 0.0, rawY := 0.0, boxL := 0, boxT := 0, boxW := 0, boxH := 0

    if (useSticky && foundLocked) {
        if (foundGlobal && gArea > lArea * 2.1) {
            chosenCx := gCx, chosenCy := gCy, chosenArea := gArea
            bestMinX := gMinX, bestMaxX := gMaxX, bestMinY := gMinY, bestMaxY := gMaxY
        } else {
            chosenCx := lCx, chosenCy := lCy, chosenArea := lArea
            bestMinX := lMinX, bestMaxX := lMaxX, bestMinY := lMinY, bestMaxY := lMaxY
        }
    } else if (useSticky && !foundLocked) {
        expLocalX := Clamp(Round(expX - scanLeft), 0, scanW - 1)
        expLocalY := Clamp(Round(expY - scanTop), 0, scanH - 1)
        rec := TryLocalMicroRecover(expLocalX, expLocalY, scanW, scanH, rMin, rMax, gMin, gMax, bMin, bMax)
        if (rec.ok) {
            useMicroRecover := true
            chosenCx := rec.x / step
            chosenCy := rec.y / step
            chosenArea := Max(1, rec.cnt)
            rawX := scanLeft + rec.x
            rawY := scanTop + rec.y
            boxL := Round(rawX) - 10
            boxT := Round(rawY) - 14
            boxW := 20
            boxH := 28
        } else {
            ; Redam momentum cepat saat 1-2 frame sempat putus agar tidak tersentak
            gVelX *= 0.65
            gVelY *= 0.65
            if (nowTick - gLastStatusTick >= 150) {
                gLastStatusTick := nowTick
                txtStatus.Value := "Menahan kunci halus (" gActiveColor.hex ")..."
            }
            return
        }
    } else if (foundGlobal) {
        chosenCx := gCx, chosenCy := gCy, chosenArea := gArea
        bestMinX := gMinX, bestMaxX := gMaxX, bestMinY := gMinY, bestMaxY := gMaxY
    } else {
        gHasLastTarget := false
        gVelX := 0.0, gVelY := 0.0
        gCarryX := 0.0, gCarryY := 0.0
        if (gTargetState.visible) {
            gTargetGui.Hide()
            gTargetState.visible := false
        }
        if (nowTick - gLastStatusTick >= 150) {
            gLastStatusTick := nowTick
            txtStatus.Value := "Mencari " gActiveColor.hex " ... (belum terlihat di area scan)"
        }
        return
    }

    ; 4) Pusat target sub-piksel stabil (centroid dari coarse blob)
    if (!useMicroRecover) {
        rawX := scanLeft + chosenCx * step
        rawY := scanTop + chosenCy * step
        coarseW := (bestMaxX - bestMinX + 1) * step
        coarseH := (bestMaxY - bestMinY + 1) * step
        gLastTargetR := Max(5, Round(Max(coarseW, coarseH) * 0.5))
        boxL := scanLeft + (bestMinX * step) - 4
        boxT := scanTop + (bestMinY * step) - 4
        boxW := Max(16, coarseW + 8)
        boxH := Max(16, coarseH + 8)
    } else {
        gLastTargetR := Max(5, gLastTargetR)
    }

    ; Update kecepatan (dikompensasi pergeseran kamera) & smoothing EMA
    if (useSticky) {
        instVx := rawX - (gLastTargetX - prevShiftX)
        instVy := rawY - (gLastTargetY - prevShiftY)
        if (Abs(instVx) < 40 && Abs(instVy) < 40) {
            gVelX := gVelX * 0.72 + instVx * 0.28
            gVelY := gVelY * 0.72 + instVy * 0.28
        } else {
            gVelX := 0.0, gVelY := 0.0
        }
        ; Alpha adaptif: halus saat perubahan kecil (jauh/kecil), lebih cepat saat lari lebar
        distDelta := Sqrt((rawX - gSmoothX) ** 2 + (rawY - gSmoothY) ** 2)
        baseAlpha := 1.0 - (gSmoothPct / 100.0) * 0.72
        adaptAlpha := Clamp(baseAlpha + (distDelta / 75.0) * 0.25, 0.22, 0.88)
        gSmoothX := gSmoothX + (rawX - gSmoothX) * adaptAlpha
        gSmoothY := gSmoothY + (rawY - gSmoothY) * adaptAlpha
    } else {
        gSmoothX := rawX
        gSmoothY := rawY
        gVelX := 0.0, gVelY := 0.0
        gCarryX := 0.0, gCarryY := 0.0
    }

    gHasLastTarget := true
    gLastTargetX := rawX
    gLastTargetY := rawY
    gLastTargetTick := nowTick

    if (gShowOverlay && (nowTick - gLastOverlayTick >= 28)) {
        gLastOverlayTick := nowTick
        UpdateFrameOverlay(gTargetGui, gTargetState, boxL, boxT, boxW, boxH, 2)
    }

    ; 5) Prediksi kecepatan kecil + kurva gerakan halus + sub-pixel accumulator
    leadFactor := Clamp((gSmoothPct / 100.0) * 0.18, 0.0, 0.18)
    aimTargetX := gSmoothX + gVelX * leadFactor
    aimTargetY := gSmoothY + gVelY * leadFactor

    errX := aimTargetX - aimX
    errY := aimTargetY - aimY
    errDist := Sqrt(errX * errX + errY * errY)
    firingNow := GetKeyState("LButton", "P")

    ; Deadzone kecil agar target jauh tetap menempel tanpa bergetar di 1 px
    if (errDist <= (firingNow ? 0.9 : 1.3)) {
        gCarryX *= 0.5
        gCarryY *= 0.5
        return
    }

    resRatio := 1080.0 / Max(480, A_ScreenHeight)
    countsPerPxBase := 0.34 * resRatio
    baseGain := (gPowerPct / 100.0) * countsPerPxBase

    ; Soft-ease di dekat target (< 28 px) supaya terasa halus seperti tangan manusia
    nearEase := Clamp(errDist / 28.0, 0.42, 1.0)
    gainX := baseGain * nearEase
    gainY := firingNow ? Min(gainX * 1.14, 0.85 * countsPerPxBase) : gainX

    ; Akumulasi pecahan sub-piksel -> gerak mengalir lembut walau error kecil
    wantX := errX * gainX + gCarryX
    wantY := errY * gainY + gCarryY

    ; Batasi langkah maksimal agar tidak pernah menyentak kasar
    wantX := Clamp(wantX, -gMaxStep, gMaxStep)
    wantY := Clamp(wantY, -gMaxStep, gMaxStep)

    ; Anti-overshoot: jangan pernah melewati jarak ke target dalam 1 frame
    maxCountX := Abs(errX) * countsPerPxBase * 0.98
    maxCountY := Abs(errY) * countsPerPxBase * 0.98
    if (Abs(wantX) > maxCountX && maxCountX >= 1.0)
        wantX := (wantX > 0) ? maxCountX : -maxCountX
    if (Abs(wantY) > maxCountY && maxCountY >= 1.0)
        wantY := (wantY > 0) ? maxCountY : -maxCountY

    moveX := Round(wantX)
    moveY := Round(wantY)
    gCarryX := Clamp(wantX - moveX, -0.95, 0.95)
    gCarryY := Clamp(wantY - moveY, -0.95, 0.95)

    if (firingNow && gRecoilPull > 0 && (nowTick - gLastRecoilTick >= 90)) {
        if (Abs(errX) <= 35 && Abs(errY) <= 55) {
            moveY += Round(gRecoilPull * countsPerPxBase)
            gLastRecoilTick := nowTick
        }
    }

    if (gIsTracking && (moveX != 0 || moveY != 0)) {
        DllCall("User32\mouse_event", "UInt", 0x0001, "Int", moveX, "Int", moveY, "UInt", 0, "UPtr", 0)
        gLastMoveTick := nowTick
        gLastShiftX := moveX / countsPerPxBase
        gLastShiftY := moveY / countsPerPxBase
    }

    if (nowTick - gLastStatusTick >= 150) {
        gLastStatusTick := nowTick
        elapsed := A_TickCount - tStart
        modeInfo := useMicroRecover ? "MIKRO" : ((blobCount > 1) ? ("TERBESAR / " blobCount) : "TUNGGAL")
        recoilTag := firingNow ? " | TEMBAK" : ""
        txtStatus.Value := "Lacak " gActiveColor.hex " | " modeInfo " | " elapsed " ms" recoilTag "`nTarget: X " Round(gSmoothX) ", Y " Round(gSmoothY)
    }
}

TryLocalMicroRecover(expLocalX, expLocalY, scanW, scanH, rMin, rMax, gMin, gMax, bMin, bMax) {
    global gScanBits
    x1 := Max(0, expLocalX - 38), x2 := Min(scanW - 1, expLocalX + 38)
    y1 := Max(0, expLocalY - 38), y2 := Min(scanH - 1, expLocalY + 38)
    sumX := 0, sumY := 0, cnt := 0
    y := y1
    while (y <= y2) {
        rowOff := y * scanW * 4
        x := x1
        while (x <= x2) {
            px := NumGet(gScanBits, rowOff + x * 4, "UInt")
            r := (px >> 16) & 0xFF
            if (r >= rMin && r <= rMax) {
                g := (px >> 8) & 0xFF
                if (g >= gMin && g <= gMax) {
                    b := px & 0xFF
                    if (b >= bMin && b <= bMax) {
                        sumX += x
                        sumY += y
                        cnt += 1
                    }
                }
            }
            x += 2
        }
        y += 2
    }
    if (cnt >= 2)
        return { ok: true, x: sumX / cnt, y: sumY / cnt, cnt: cnt }
    return { ok: false }
}

; ===================== MODE FREEZE SCREENSHOT =====================
StartFreeze() {
    global
    if (gIsFrozen)
        return
    if (gIsTracking)
        StopTracking()

    mainGui.Hide()
    Sleep(90)

    gVirtX := SysGet(76)
    gVirtY := SysGet(77)
    gVirtW := SysGet(78)
    gVirtH := SysGet(79)

    hdcScreen := DllCall("User32\GetDC", "Ptr", 0, "Ptr")
    gFreezeDC := DllCall("Gdi32\CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    gFreezeBmp := DllCall("Gdi32\CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", gVirtW, "Int", gVirtH, "Ptr")
    gFreezeOldBmp := DllCall("Gdi32\SelectObject", "Ptr", gFreezeDC, "Ptr", gFreezeBmp, "Ptr")
    DllCall("Gdi32\BitBlt", "Ptr", gFreezeDC, "Int", 0, "Int", 0, "Int", gVirtW, "Int", gVirtH, "Ptr", hdcScreen, "Int", gVirtX, "Int", gVirtY, "UInt", 0x00CC0020)

    hdcDisp := DllCall("Gdi32\CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    gDisplayBmp := DllCall("Gdi32\CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", gVirtW, "Int", gVirtH, "Ptr")
    oldDisp := DllCall("Gdi32\SelectObject", "Ptr", hdcDisp, "Ptr", gDisplayBmp, "Ptr")
    DllCall("Gdi32\BitBlt", "Ptr", hdcDisp, "Int", 0, "Int", 0, "Int", gVirtW, "Int", gVirtH, "Ptr", gFreezeDC, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
    DllCall("Gdi32\SelectObject", "Ptr", hdcDisp, "Ptr", oldDisp, "Ptr")
    DllCall("Gdi32\DeleteDC", "Ptr", hdcDisp)
    DllCall("User32\ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    gFreezeGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale")
    gFreezeGui.MarginX := 0
    gFreezeGui.MarginY := 0
    gFreezePic := gFreezeGui.Add("Picture", "x0 y0 w" gVirtW " h" gVirtH " +0xE")
    SendMessage(0x0172, 0, gDisplayBmp, gFreezePic.Hwnd)
    gFreezeGui.Show("x" gVirtX " y" gVirtY " w" gVirtW " h" gVirtH)

    gBannerGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x20 +Border")
    gBannerGui.BackColor := "0F172A"
    gBannerGui.SetFont("s10 Bold", "Segoe UI")
    gBannerGui.Add("Text", "x14 y8 w464 Center c00F0FF", "MODE FREEZE — Klik warna target | Klik Kanan / Esc: Batal")
    bx := (A_ScreenWidth - 492) // 2
    gBannerGui.Show("x" bx " y16 w492 h34 NoActivate")

    gHudGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x20 +Border")
    gHudGui.BackColor := "111827"
    gLoupeCtrl := gHudGui.Add("Text", "x6 y6 w108 h108 +Border Background000000")
    gHudSwatch := gHudGui.Add("Text", "x122 y6 w26 h26 +Border Background000000")
    gHudGui.SetFont("s10 Bold", "Consolas")
    gHudHex := gHudGui.Add("Text", "x154 y10 w80 h20 cFFFFFF", "#000000")
    gHudGui.SetFont("s9 Norm", "Consolas")
    gHudRgb := gHudGui.Add("Text", "x122 y38 w112 h46 cCBD5E1", "R: 0`nG: 0`nB: 0")
    gHudGui.SetFont("s8 Bold", "Consolas")
    gHudAhk := gHudGui.Add("Text", "x122 y88 w112 h18 c38BDF8", "0x000000")
    gHudGui.SetFont("s8 Norm", "Segoe UI")
    gHudGui.Add("Text", "x6 y119 w228 h18 Center c94A3B8", "Zoom 12× — Klik kiri untuk memilih")

    gLastHex := ""
    gLastRx := -1
    gLastRy := -1
    gIsFrozen := true
    gHudGui.Show("x-1000 y-1000 w240 h142 NoActivate")
    UpdatePreview()
    SetTimer(UpdatePreview, 25)
}

UpdatePreview() {
    global gIsFrozen, gVirtX, gVirtY, gVirtW, gVirtH, gFreezeDC
    global gHudGui, gLoupeCtrl, gHudSwatch, gHudHex, gHudRgb, gHudAhk
    global gLastHex, gLastRx, gLastRy

    if (!gIsFrozen || !IsObject(gHudGui))
        return

    MouseGetPos(&mx, &my)
    rx := Clamp(mx - gVirtX, 0, gVirtW - 1)
    ry := Clamp(my - gVirtY, 0, gVirtH - 1)

    px := mx + 22
    py := my + 22
    if (px + 240 > gVirtX + gVirtW)
        px := mx - 240 - 18
    if (py + 142 > gVirtY + gVirtH)
        py := my - 142 - 18

    if (rx != gLastRx || ry != gLastRy) {
        gHudGui.Move(px, py)
        gLastRx := rx
        gLastRy := ry
    }

    bgr := DllCall("Gdi32\GetPixel", "Ptr", gFreezeDC, "Int", rx, "Int", ry, "UInt")
    if (bgr != 0xFFFFFFFF) {
        r := bgr & 0xFF
        g := (bgr >> 8) & 0xFF
        b := (bgr >> 16) & 0xFF
        hexColor := Format("#{:02X}{:02X}{:02X}", r, g, b)

        if (hexColor != gLastHex) {
            gLastHex := hexColor
            bareHex := SubStr(hexColor, 2)
            gHudSwatch.Opt("+Background" bareHex)
            gHudSwatch.Redraw()
            gHudHex.Value := hexColor
            gHudRgb.Value := "R: " r "`nG: " g "`nB: " b
            gHudAhk.Value := "0x" bareHex
        }

        hdcDst := DllCall("User32\GetDC", "Ptr", gLoupeCtrl.Hwnd, "Ptr")
        if (hdcDst) {
            if (rx < 4 || ry < 4 || rx > gVirtW - 5 || ry > gVirtH - 5)
                DllCall("Gdi32\PatBlt", "Ptr", hdcDst, "Int", 0, "Int", 0, "Int", 108, "Int", 108, "UInt", 0x00000042)
            DllCall("Gdi32\SetStretchBltMode", "Ptr", hdcDst, "Int", 3)
            DllCall("Gdi32\StretchBlt", "Ptr", hdcDst, "Int", 0, "Int", 0, "Int", 108, "Int", 108, "Ptr", gFreezeDC, "Int", rx - 4, "Int", ry - 4, "Int", 9, "Int", 9, "UInt", 0x00CC0020)

            rc := Buffer(16, 0)
            NumPut("Int", 48, "Int", 48, "Int", 60, "Int", 60, rc)
            lum := r * 0.299 + g * 0.587 + b * 0.114
            brushCol := (lum > 140) ? 0x000000 : 0xFFFFFF
            hBrush := DllCall("Gdi32\CreateSolidBrush", "UInt", brushCol, "Ptr")
            DllCall("User32\FrameRect", "Ptr", hdcDst, "Ptr", rc, "Ptr", hBrush)
            DllCall("Gdi32\DeleteObject", "Ptr", hBrush)
            DllCall("User32\ReleaseDC", "Ptr", gLoupeCtrl.Hwnd, "Ptr", hdcDst)
        }
    }
}

OnSetCursor(wParam, lParam, msg, hwnd) {
    global gIsFrozen, gFreezeGui, gFreezePic, gCrossCursor
    if (gIsFrozen && IsObject(gFreezeGui) && (hwnd = gFreezeGui.Hwnd || (IsObject(gFreezePic) && hwnd = gFreezePic.Hwnd))) {
        DllCall("User32\SetCursor", "Ptr", gCrossCursor)
        return true
    }
}

OnFreezeClick(wParam, lParam, msg, hwnd) {
    global gIsFrozen, gFreezeGui, gFreezePic, gFreezeDC, gVirtX, gVirtY, gVirtW, gVirtH, gPendingPick
    if (!gIsFrozen || !IsObject(gFreezeGui))
        return
    if (hwnd != gFreezeGui.Hwnd && (!IsObject(gFreezePic) || hwnd != gFreezePic.Hwnd))
        return

    MouseGetPos(&mx, &my)
    rx := Clamp(mx - gVirtX, 0, gVirtW - 1)
    ry := Clamp(my - gVirtY, 0, gVirtH - 1)
    bgr := DllCall("Gdi32\GetPixel", "Ptr", gFreezeDC, "Int", rx, "Int", ry, "UInt")
    if (bgr = 0xFFFFFFFF)
        return 0

    r := bgr & 0xFF
    g := (bgr >> 8) & 0xFF
    b := (bgr >> 16) & 0xFF
    gPendingPick := {
        r: r, g: g, b: b, x: mx, y: my,
        hex: Format("#{:02X}{:02X}{:02X}", r, g, b),
        ahk: Format("0x{:02X}{:02X}{:02X}", r, g, b)
    }
    SetTimer(FinishPick, -1)
    return 0
}

OnFreezeCancel(wParam, lParam, msg, hwnd) {
    global gIsFrozen, gFreezeGui, gFreezePic
    if (!gIsFrozen || !IsObject(gFreezeGui))
        return
    if (hwnd != gFreezeGui.Hwnd && (!IsObject(gFreezePic) || hwnd != gFreezePic.Hwnd))
        return

    SetTimer(FinishCancel, -1)
    return 0
}

FinishPick() {
    KeyWait("LButton", "T0.5")
    EndFreeze(true)
}

FinishCancel() {
    KeyWait("RButton", "T0.5")
    EndFreeze(false)
}

EndFreeze(picked := false) {
    global gIsFrozen, gFreezeGui, gFreezePic, gHudGui, gBannerGui
    global gFreezeDC, gFreezeBmp, gFreezeOldBmp, gDisplayBmp, gPendingPick, txtStatus

    if (!gIsFrozen)
        return
    gIsFrozen := false
    SetTimer(UpdatePreview, 0)

    if (IsObject(gHudGui)) {
        gHudGui.Destroy()
        gHudGui := ""
    }
    if (IsObject(gBannerGui)) {
        gBannerGui.Destroy()
        gBannerGui := ""
    }
    if (IsObject(gFreezeGui)) {
        gFreezeGui.Destroy()
        gFreezeGui := ""
        gFreezePic := ""
    }

    if (gDisplayBmp) {
        DllCall("Gdi32\DeleteObject", "Ptr", gDisplayBmp)
        gDisplayBmp := 0
    }
    if (gFreezeDC) {
        if (gFreezeOldBmp) {
            DllCall("Gdi32\SelectObject", "Ptr", gFreezeDC, "Ptr", gFreezeOldBmp, "Ptr")
            gFreezeOldBmp := 0
        }
        if (gFreezeBmp) {
            DllCall("Gdi32\DeleteObject", "Ptr", gFreezeBmp)
            gFreezeBmp := 0
        }
        DllCall("Gdi32\DeleteDC", "Ptr", gFreezeDC)
        gFreezeDC := 0
    }

    mainGui.Show()
    if (picked && IsObject(gPendingPick)) {
        ApplySelectedColor(gPendingPick, true)
        gPendingPick := ""
    } else {
        txtStatus.Value := "Pemilihan warna dibatalkan."
    }
}

; ===================== UPDATE TAMPILAN & RIWAYAT =====================
ApplySelectedColor(colObj, addToHistory := true) {
    global gActiveColor, gHistoryColors, gHistorySlots
    global swatchCtrl, txtHex, txtAhk, txtRgb, txtPos, txtStatus, gTrackHotkey, gTrackMode

    gActiveColor := colObj
    bareHex := SubStr(colObj.hex, 2)

    swatchCtrl.Opt("+Background" bareHex)
    swatchCtrl.Redraw()

    txtHex.Value := colObj.hex
    txtAhk.Value := colObj.ahk
    txtRgb.Value := "RGB: " colObj.r ", " colObj.g ", " colObj.b
    txtPos.Value := "Posisi: X " colObj.x ", Y " colObj.y
    aksi := (gTrackMode = "hold") ? "tahan " : "tekan "
    txtStatus.Value := "Aktif: " colObj.hex " — klik kiri canvas game dulu (Pointer Lock),`nlalu " aksi FormatHotkeyLabel(gTrackHotkey) " untuk melacak."

    if (addToHistory) {
        for i, item in gHistoryColors {
            if (item.hex = colObj.hex) {
                gHistoryColors.RemoveAt(i)
                break
            }
        }
        gHistoryColors.InsertAt(1, colObj)
        if (gHistoryColors.Length > 6)
            gHistoryColors.Pop()

        loop 6 {
            slot := gHistorySlots[A_Index]
            if (A_Index <= gHistoryColors.Length)
                slot.Opt("+Background" SubStr(gHistoryColors[A_Index].hex, 2))
            else
                slot.Opt("+Background1F2937")
            slot.Redraw()
        }
    }
}

SelectFromHistory(idx, *) {
    global gHistoryColors
    if (idx <= gHistoryColors.Length)
        ApplySelectedColor(gHistoryColors[idx], false)
}

CopyColorValue(kind) {
    global gActiveColor, txtStatus
    if (!IsObject(gActiveColor)) {
        txtStatus.Value := "Belum ada warna yang dipilih."
        return
    }
    val := (kind = "hex") ? gActiveColor.hex : gActiveColor.ahk
    A_Clipboard := val
    txtStatus.Value := "Disalin ke clipboard: " val
}

Clamp(val, minV, maxV) {
    return val < minV ? minV : (val > maxV ? maxV : val)
}

CleanupAndExit() {
    global gIsFrozen, gIsTracking, gTargetGui, gScanBoxGui
    if (gIsTracking)
        StopTracking()
    if (gIsFrozen)
        EndFreeze(false)
    FreeScanBuffer()
    if (IsObject(gTargetGui))
        gTargetGui.Destroy()
    if (IsObject(gScanBoxGui))
        gScanBoxGui.Destroy()
    ExitApp()
}