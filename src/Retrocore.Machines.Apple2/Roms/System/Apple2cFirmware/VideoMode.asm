; retrocore: style=strict
;; The IIc video firmware's modes, $CDBE-$CEB0: 40 and 80 columns, with what is on the screen converted between them,
;; the hooks to the firmware, and the end of it.

;; Control-R, and escape 8: 80 columns. `PR#3` starts the firmware with it.
;; Also: SET80 (IICREF84)
.proc SetEightyColumns
    sec
    ; Falls into SetFortyColumns past its clc, which this bcc takes as its operand.
    .byte OPCODE_BCC
.endproc

;; Control-Q, and escape 4: 40 columns, with the firmware still on. Pascal keeps its 80 columns.
;; Also: SET40 (IICREF84)
.proc SetFortyColumns
    clc
    bit EightyColumns::Mode
    bpl ResetWindow::Done
    php
    jsr ConnectVideoIfOff
    plp
    bra ChangeColumns
.endproc

;; Goes from 80 columns to 40, for a reset and for the Monitor. In 40 columns it does nothing.
;; Also: CHK80 (IICREF84)
.proc LeaveEightyColumns
    bit Columns80State
    bpl ResetWindow::Done
    ; Falls into UseFortyColumns.
.endproc

;; Shows 40 columns, with the left 40 of an 80-column screen.
;; Also: WIN40 (IICREF84)
.proc UseFortyColumns
    clc
    ; Falls into UseEightyColumns past its sec, which this bcs takes as its operand.
    .byte OPCODE_BCS
.endproc

;; Shows 80 columns, with a 40-column screen in the left half.
;; Also: WIN80 (IICREF84)
.proc UseEightyColumns
    sec
    ; Falls into ChangeColumns.
.endproc

;; Changes the screen to 40 or 80 columns and converts what the window shows, then sets the text window to the whole
;; screen, or while it shows graphics to its last four lines.
;;
;; The cursor stays where it is on the screen, but in 40 columns no further than the last one.
;; In: carry = set for 80 columns, clear for 40
;; Also: WIN0 (IICREF84)
.proc ChangeColumns
    stz WindowTop
    bit TextState
    bmi Convert
    lda #MIXED_TEXT_TOP
    sta WindowTop

    ;; Also: WIN1 (IICREF84)
    Convert:
    bit Columns80State
    php
    bcs ToEighty
    bpl SetCursor
    jsr ConvertToForty
    bra SetCursor

    ;; Also: WIN2 (IICREF84)
    ToEighty:
    bmi SetCursor
    jsr ConvertToEighty

    ;; Also: WIN3 (IICREF84)
    SetCursor:
    jsr GetCursorColumn
    tya
    clc
    adc WindowLeft
    plp
    bcs StoreColumn
    cmp #COLUMNS_40
    bcc StoreColumn
    lda #COLUMNS_40 - 1

    ;; Also: WIN4 (IICREF84)
    StoreColumn:
    jsr CursorPosition::SetToA
    lda CV
    jsr BaseAddress
    ; Falls into ResetWindow.
.endproc

;; Sets the text window to the screen's whole width, 40 or 80 columns, and to its bottom; the top stays.
;; Keeps: X, Y
;; Entry:
;;   Done = the return, which <SetFortyColumns> and <LeaveEightyColumns> share
;; Also: WNDREST (IICREF84)
.proc ResetWindow
    stz WindowLeft
    lda #SCREEN_LINES
    sta WindowBottom
    lda #COLUMNS_40
    bit Columns80State
    bpl StoreWidth
    asl a

    ;; Also: WIN5 (IICREF84)
    StoreWidth:
    sta WindowWidth

    ;; Also: SETX (IICREF84)
    Done:
    rts
.endproc

;; Connects the video firmware (<ConnectVideo>) if it is off, and otherwise only sets its mode (<StartBasicMode>).
;; Also: HOOKITUP (IICREF84)
.proc ConnectVideoIfOff
    bit EightyColumns::FirmwareOff
    bpl StartBasicMode
    ; Falls into ConnectVideo.
.endproc

;; Turns the video firmware on: the Monitor in the language card's RAM too (<CopyMonitorToRam>), the hooks, and the
;; mode.
;; Also: HOOKUP (IICREF84)
.proc ConnectVideo
    jsr CopyMonitorToRam
    ; Falls into SetVideoHooks.
.endproc

;; Sets the input and output hooks to port 3's entries, <Port3::InputEntry> and <Port3::OutputEntry>, then the mode.
;; Also: SETHOOKS (IICREF84)
.proc SetVideoHooks
    lda #<Port3::InputEntry
    sta InputHook
    lda #<Port3::OutputEntry
    sta OutputHook
    lda #>Port3::InputEntry
    sta InputHookHigh
    sta OutputHookHigh
    ; Falls into StartBasicMode.
.endproc

;; Sets the mode for `BASIC`: normal control characters, no MouseText, and the cursor that is the character in inverse.
;; <MODE_NO_ESCAPES> stays as it is.
;; Also: VIDMODE (IICREF84)
.proc StartBasicMode
    stz EightyColumns::CursorCharacter
    lda #MODE_NO_ESCAPES
    and EightyColumns::Mode
    ora #MODE_BASIC | MODE_MOUSETEXT_OFF
    ; Falls into StartMode.
.endproc

;; Sets the video firmware's mode, turns it on, and turns the alternate character set on.
;; In: A = the mode, for <EightyColumns::Mode>
;; Keeps: A, X, Y
;; Entry:
;;   Done = the return, which <QuitVideo> shares
;; Also: PVMODE (IICREF84)
.proc StartMode
    sta EightyColumns::Mode
    stz EightyColumns::FirmwareOff
    sta AlternateCharactersOn

    ;; Also: QX (IICREF84)
    Done:
    rts
.endproc

;; Control-U, and escape Control-Q: goes to 40 columns and turns the video firmware off. Pascal's stays on.
;; Also: QUIT (IICREF84)
.proc QuitVideo
    bit EightyColumns::Mode
    bpl StartMode::Done
    jsr UseFortyColumns
    ; Falls into ResetHooks.
.endproc

;; Sets the hooks to the Monitor's own keyboard and screen.
;; Also: ZZQUIT (IICREF84)
.proc ResetHooks
    jsr SetKeyboard
    jmp SetScreen
.endproc

;; Converts the window's lines from 80 columns to 40, from the bottom line up, and shows 40 columns. The right half of
;; each line is lost.
;;
;; Column by column from the right, the character that an 80-column line has in auxiliary or main memory moves to the
;; same column of main memory.
;; Also: SCRN84 (IICREF84)
.proc ConvertToForty
    ldx #SCREEN_LINES - 1
    sta Store80On

    ;; Also: SCR1 (IICREF84)
    NextLine:
    txa
    jsr BaseAddress
    ldy #COLUMNS_40 - 1

    ;; Also: SCR2 (IICREF84)
    NextColumn:
    phy
    tya
    lsr a
    bcs Move
    bit Page2On

    ;; Also: SCR3 (IICREF84)
    Move:
    tay
    lda (TextBase),y
    bit Page2Off
    ply
    sta (TextBase),y
    dey
    bpl NextColumn
    dex
    bmi Show
    cpx WindowTop
    bcs NextLine

    ;; Also: SCR4 (IICREF84)
    Show:
    sta Store80Off
    sta Columns80Off
    rts
.endproc

;; Converts the window's lines from 40 columns to 80, from the bottom line up, clears their right halves and shows 80
;; columns. 80STORE stays on.
;; Also: SCRN48 (IICREF84)
.proc ConvertToEighty
    ldx #SCREEN_LINES - 1

    ;; Also: SCR5 (IICREF84)
    NextLine:
    txa
    jsr BaseAddress
    ldy #0
    sta Store80On

    ;; Also: SCR6 (IICREF84)
    NextColumn:
    lda (TextBase),y

    ;; Also: SCR8 (IICREF84)
    MoveColumn:
    phy
    pha
    tya
    lsr a
    bcs Move
    sta Page2On

    ;; Also: SCR7 (IICREF84)
    Move:
    tay
    pla
    sta (TextBase),y
    sta Page2Off
    ply
    iny
    cpy #COLUMNS_40
    bcc NextColumn
    jsr ClearRightHalf
    dex
    bmi Show
    cpx WindowTop
    bcs NextLine

    ;; Also: SCR9 (IICREF84)
    Show:
    sta Columns80On
    rts
.endproc
