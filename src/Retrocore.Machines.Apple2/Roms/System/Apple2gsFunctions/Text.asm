; retrocore: style=strict
;; The text screen's functions, $B255-$B362: clearing, scrolling and the window in 40 columns, the ones for 80 columns
;; that have more to do than the 80-column firmware's routines, and the ones that are the same in both.
;;
;; The Monitor's routines pass Y to the firmware as the function's number, so the ones that take a value put it in page
;; zero: a line in <TextBase>, and a column in <ScrollBase>.

;; Clears the window and homes the cursor in 40 columns (function 5).
.proc HomeWindow
    lda WindowTop
    sta CV
    stz CursorColumn
    ; Falls into ClearWindowRest.
.endproc

;; Clears from the cursor to the end of the window in 40 columns (function $0A).
;; Out: TextBase/TextBaseHigh = the cursor's line
.proc ClearWindowRest
    ldy CursorColumn
    lda CV

    ;; Clears a line from column Y.
    NextLine:
    pha
    jsr LineBaseRow
    jsr ClearLineRest::Column
    ldy #0
    pla
    inc a
    cmp WindowBottom
    bcc NextLine
    bcs ScrollWindow::CursorLine
.endproc

;; Scrolls the window up a line in 40 columns, and clears its bottom line (function 6).
;; Out: TextBase/TextBaseHigh = the cursor's line
;; Entry:
;;   CursorLine = sets <TextBase>/<TextBaseHigh> for the cursor's line
;;   Row = sets them for line A
.proc ScrollWindow
    lda WindowTop
    pha
    jsr LineBaseRow

    ;; Copies the line below to this one.
    NextLine:
    lda TextBase
    sta ScrollBase
    lda TextBaseHigh
    sta ScrollBaseHigh
    ldy WindowWidth
    dey
    pla
    inc a
    cmp WindowBottom
    bcs ClearBottom
    pha
    jsr LineBaseRow

    ;; Copies a character.
    CopyCharacter:
    lda (TextBase),y
    sta (ScrollBase),y
    dey
    bpl CopyCharacter
    bmi NextLine

    ;; Clears the last line.
    ClearBottom:
    ldy #0
    jsr ClearLineRest::Column

    ;; Sets <TextBase>/<TextBaseHigh> for the cursor's line.
    CursorLine:
    lda CV

    ;; Sets <TextBase>/<TextBaseHigh> for line A.
    ;; In: A = the line
    Row:
    jmp LineBaseRow
.endproc

;; The lines of the screen.
SCREEN_LINES = 24

;; Sets the window's width for 40 columns and its bottom to the screen's, and moves the cursor to the last line
;; (function $0C).
.proc SetWindow40
    lda #LAST_COLUMN + 1
    sta WindowWidth
    lda #SCREEN_LINES
    sta WindowBottom
    dec a
    sta CV
    bne ScrollWindow::Row
.endproc

;; Clears from a column to the end of the line in 40 columns (function 8).
;; In: ScrollBase = the column
.proc ClearLineFromColumn
    ldy ScrollBase
    bra ClearLineRest::Column
.endproc

;; Clears from a column to the end of the line in 80 columns (function 8).
;; In: ScrollBase = the column
.proc ClearLineFromColumn80
    ldy ScrollBase
    jmp ClearLineFrom80
.endproc

;; Clears the window and homes the cursor in 80 columns (function 5).
.proc HomeWindow80
    jsr HomeAndClear80
    lda EightyColumns::CursorColumn
    sta CursorColumn
    sta EightyColumns::LastCursorColumn
    jmp LineBase
.endproc

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 80 columns (function $0E).
;;
;; It is <FinishHook>, but the screen's hook leaves the 80-column firmware first, and the keyboard's becomes the
;; firmware's input while the output goes to slot 3.
;; In: X = the hook's address, <OutputHook> or <InputHook>
.proc FinishHook80
    ldy SlotPointer,x
    beq FinishHook::Done
    cpy #<KeyboardIn
    beq CheckOutput
    jsr QuitFirmware
    ; Falls into FinishHook.
.endproc

;; Finishes a hook that <Apple2gsMonitor:SetHook> stored, in 40 columns (function $0E): one with a low byte, the
;; screen's or the keyboard's, gets the Monitor's page as its high byte.
;; In: X = the hook's address, <OutputHook> or <InputHook>
;; Out: A = the hook's high byte
;; Entry:
;;   Done = only gets the high byte
.proc FinishHook
    ldy SlotPointer,x
    beq Done

    ;; The Monitor's page.
    MonitorPage:
    .assert >ScreenOut = >KeyboardIn, "The screen and the keyboard are in the same page."
    lda #>KeyboardIn
    sta LOC1,x

    ;; Gets the high byte.
    Done:
    lda LOC1,x
    rts
.endproc

;; The keyboard's hook, for <FinishHook80>: the 80-column firmware's input when the output goes to slot 3.
.proc CheckOutput
    lda OutputHookHigh
    cmp #>Slot3Entry
    bne FinishHook::MonitorPage
    jmp SetFirmwareInput
.endproc

;; Shows the cursor in 40 columns (function $0B): the character under it flashes.
;; Out: A = the character that was there
.proc FlashCursor
    ldy CursorColumn
    lda (TextBase),y
    pha
    and #%00111111
    ora #%01000000
    sta (TextBase),y
    pla
    rts
.endproc

;; Gets the address of a line in text page one, without the window (function 2).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
.proc ScreenLineAddress
    tay
    lda TextBase
    jmp RowBase
.endproc

;; Makes a key read in escape mode a command (function 1): a letter becomes a capital, and an arrow key the letter that
;; moves the same way, I, J, K or M.
;; In: A = the key
;; Out: A = the letter
;; Keeps: X
.proc EscapeKey
    jsr Upshift
    phx
    ldx #ARROW_KEYS - 1

    ;; Compares it with an arrow key.
    NextKey:
    cmp ArrowKeys,x
    bne Below
    lda l:FIRMWARE_BANK + ArrowLetters,x

    ;; Goes on.
    Below:
    dex
    bpl NextKey
    plx
    rts
.endproc
.if ROM_VERSION = 3

;; The letters for the arrow keys in <ArrowKeys>, in its order: J, K, M and I.
ArrowLetters:
    .byte "JKMI"
.endif

;; Gets the character under the cursor, with bit 7 set (function $0D).
;; Out: A = the character
.proc ReadUnderCursor
    jsr ReadAtCursor
    ora #$80
    rts
.endproc

;; Clears from the cursor to the end of the line in 40 columns (function 7).
;;
;; The blanks are inverse only when the alternate character set is on and <InverseMask> says so.
;; Entry:
;;   Column = clears from column Y
.proc ClearLineRest
    ldy CursorColumn

    ;; Clears from column Y.
    ;; In: Y = the column
    Column:
    lda #' '
    bit AlternateCharactersState
    bpl Store
    bit InverseMask
    bmi Store
    lda #' ' & $7F

    ;; Stores the blanks.
    Store:
    jmp StoreBlanks40
.endproc

;; Sets <TextBase>/<TextBaseHigh> for a line, with the window's left edge (function 4).
;; In: TextBase = the line, A = the caller's Y
;; Out: TextBase/TextBaseHigh = the address, Y = the caller's Y
.proc SetTextLine
    tay
    lda TextBase
    jmp LineBaseRow
.endproc

;; Waits for a key (function 3), with the cursor on the screen.
;; In: A = the character under the cursor
;; Out: A = the key
.proc WaitForKeyOnScreen
    bit Columns80State
    bpl Wait40
    jmp InputKey

    ;; In 40 columns: the character back, then the cursor.
    Wait40:
    ldy CursorColumn
    sta (TextBase),y
    jsr ShowCursor

    ;; Looks for a key.
    Look:
    jsr WaitWithCursor
    bpl Look
    rts
.endproc

;; Sets the window as <SetWindow40> does, while the 80-column firmware is on (function $0C): with the width doubled when
;; 80 columns are on.
.proc SetWindow80
    jsr SetWindow40
    bit Columns80State
    bpl CopyLine
    asl WindowWidth

    ;; The firmware's cursor line.
    CopyLine:
    lda CV
    sta EightyColumns::CursorLine
    rts
.endproc

;; What <ResetTextState> puts in <ShadowRegister>: the bit that stops the copy of Super Hi-Res. ROM 01 clears the
;; others.
RESET_SHADOW = %00001000

;; Resets the text screen's state (function 9): the 80-column firmware off, annunciators 0 and 1 off and 2 and 3 on,
;; and the shadow register. ROM 00 leaves annunciators 0 and 1 and the shadow register as they are.
.proc ResetTextState
    lda #MODE_INACTIVE
    sta EightyColumns::Mode
.if ROM_VERSION != 0
    lda Annunciator0Off
    lda Annunciator1Off
.endif
    lda Annunciator2On
    lda Annunciator3On
.if ROM_VERSION = 3
    jsr ShadowTextPage2
    lda #RESET_SHADOW
    tsb ShadowRegister
.elseif ROM_VERSION = 1
    lda #RESET_SHADOW
    sta ShadowRegister
.endif
    rts
.endproc
