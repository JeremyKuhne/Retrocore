; retrocore: style=strict
;; Line input, $FD3D-$FDA2, and from $FD4D on the IIc: reading a line into the input buffer with its editing keys, and
;; printing a Return or an address.

; Line input.

;; The position in <InputBuffer> from which each character typed rings the bell: 248, eight before the buffer's end.
INPUT_WARNING = $F8

;; The mask the original IIe's <GetLine> applies where the Apple II's apply <UPPERCASE_MASK>: every bit, so
;; lowercase stays.
KEEP_CASE_MASK = $FF

;; The parts of <GetLine> that handle a character once it is in the buffer: echoing it, its editing keys,
;; and cancelling the line.
.scope LineInput
.if ENHANCED

;; Control-U in 80 columns: has the internal firmware get the character under the cursor, stores it in the
;; line, then echoes it.
;;
;; At $FD3D.
;; In: X = the position in <InputBuffer>
;; Also: PICKFIX (IIETRM85)
.proc PickUnderCursor
    .assert * = $FD3D, "LineInput::PickUnderCursor must stay at $FD3D."
    ldy #FIRMWARE_CHARACTER_UNDER_CURSOR
    jsr CallFirmware
    ldy CursorColumn
    sta InputBuffer,x
    ; Falls into Echo.
.endproc
.endif

;; Echoes a character typed into the line, other than Return, then performs the backspace key and Control-X, and
;; rings the bell near the buffer's end.
;;
;; At $FD3D; on the Enhanced IIe, $FD47, after `PickUnderCursor`; on the IIc, $FD4D. The Apple II's Monitors echo in
;; normal video, whatever <InverseMask> holds, and restore it; the original IIe keeps the save and restore but echoes
;; with <InverseMask> as it is; the Enhanced IIe echoes the character it is given, in A, and leaves <InverseMask> alone,
;; and the IIc does so through its firmware (`EchoCharacter`). The 256th character cancels the line.
;; In: X = the character's position in <InputBuffer>, A = the character
;; Also: NOTCR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Echo
    .if ENHANCED
    .assert * = $FD47, "LineInput::Echo must stay at $FD47."
    jsr CharacterOut

    ; In place of the older builds' InverseMask save and restore.
    nop
    nop
    nop
    .elseif MONITOR = MONITOR_IIC
    .assert * = $FD4D, "LineInput::Echo is at $FD4D in the IIc's Monitor."
    jsr EchoCharacter
    .else
    .assert * = $FD3D, "LineInput::Echo must stay at $FD3D."
    lda InverseMask
    pha
    lda #TEXT_NORMAL
    .if MONITOR = MONITOR_IIE
    nop
    nop
    .else
    sta InverseMask
    .endif
    lda InputBuffer,x
    jsr CharacterOut
    pla
    sta InverseMask
    .endif

    ; The editing keys.
    .if MONITOR != MONITOR_IIC
    lda InputBuffer,x
    .endif
    cmp #KEY_BACKSPACE
    beq GetLine::TakeBack
    cmp #KEY_CONTROL_X
    beq Cancel

    ; The bell from INPUT_WARNING on.
    cpx #INPUT_WARNING
    bcc Next
    jsr Beep

    ;; Goes on with the next position; past the buffer's end, falls into <Cancel>.
    ;; Also: NOTCR1 (A2RM79, IIETRM85, IICREF84)
    Next:
    inx
    bne GetLine::NextCharacter
    ; Falls into Cancel.
.endproc

;; Cancels the input line: prints a backslash and starts again on a new line.
;;
;; At $FD62.
;; Also: CANCEL (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc Cancel
    .assert * = $FD62, "LineInput::Cancel must stay at $FD62."
    lda #'\'
    .if MONITOR = MONITOR_IIC
    jsr EchoCharacter
    .else
    jsr CharacterOut
    .endif
    ; Falls into GetLineAfterReturn.
.endproc

.endscope

;; Prints a Return, then reads a line as <GetLine> does.
;;
;; At $FD67.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc GetLineAfterReturn
    .assert * = $FD67, "GetLineAfterReturn must stay at $FD67."
    jsr PrintReturn
    ; Falls into GetLine.
.endproc

;; Reads a line into <InputBuffer> after printing the prompt character in <PromptCharacter>.
;;
;; At $FD6A. Backspace deletes a character, Control-X cancels the line, and the right arrow (Control-U) takes
;; the character under the cursor; on the Enhanced IIe, in 80 columns, the internal firmware gets it
;; (`LineInput::PickUnderCursor`), and on the IIc, with its video firmware on, the input hook's routine does
;; (`CheckControlU`). The Apple II's Monitors store lowercase letters as capitals; the IIe's and the IIc's keep them.
;; Out: X = the line's length, InputBuffer,X = the Return that ends it
;; Entry:
;;   NoPrompt = reads a line without printing the prompt
;;   TakeBack = takes back a character; at the line's start, starts the line again
;;   NextCharacter = reads the next character; Control-U takes the one under the cursor
;; Also: GETLN (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc GetLine
    .assert * = $FD6A, "GetLine must stay at $FD6A."
    lda PromptCharacter
    jsr CharacterOut

    ;; Reads a line without printing the prompt.
    ;; Out: X = the line's length, InputBuffer,X = the Return that ends it
    ;; Also: GETLN1 (A2RM79, IIETRM85, IICREF84)
    NoPrompt:
    .assert * = $FD6F, "GetLine::NoPrompt must stay at $FD6F."
    ldx #1

    ;; Takes back a character; at the line's start, starts the line again. <LineInput::Echo> enters here.
    ;; Also: BCKSPC (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    TakeBack:
    txa
    beq GetLineAfterReturn
    dex

    ;; Reads the next character; Control-U takes the one under the cursor.
    ;; Also: NXTCHAR (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    NextCharacter:
    .if MONITOR = MONITOR_IIC
    jsr ReadKeyWithEscapes
    .else
    jsr ReadCharacter
    .endif
    cmp #KEY_RIGHT_ARROW
    .if MONITOR = MONITOR_IIC
    bne Store
    jsr ReadUnderCursor
    nop
    nop
    nop
    nop
    nop
    .elseif ENHANCED
    bne Store
    lda (TextBase),y
    bit Columns80State
    bmi LineInput::PickUnderCursor
    nop
    .else
    bne Uppercase
    lda (TextBase),y

    ;; On the Apple II's Monitors, makes a lowercase letter a capital: everything from the character before "a" up
    ;; has bit 5 cleared. The original IIe's mask keeps it.
    ;; Also: CAPTST (A2RM78, A2RM79, IIEROM82)
    Uppercase:
    cmp #'a' - 1
    bcc Store
    .if MONITOR = MONITOR_IIE
    and #KEEP_CASE_MASK
    .else
    and #UPPERCASE_MASK
    .endif
    .endif

    ;; Stores the character in the line, and echoes it unless it is a Return.
    ;; Also: ADDINP (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    Store:
    sta InputBuffer,x
    cmp #KEY_RETURN
    bne LineInput::Echo
    ; Falls into ClearAndPrintReturn.
.endproc

;; Clears the rest of the line, then prints a Return.
;;
;; At $FD8B.
;; Also: CROUT1 (A2RM79, IIETRM85, IICREF84)
.proc ClearAndPrintReturn
    .assert * = $FD8B, "ClearAndPrintReturn must stay at $FD8B."
    jsr ClearToEndOfLine
    ; Falls into PrintReturn.
.endproc

;; Prints a Return.
;;
;; At $FD8E.
;; Also: CROUT (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
.proc PrintReturn
    .assert * = $FD8E, "PrintReturn must stay at $FD8E."
    lda #KEY_RETURN
    bne CharacterOut
.endproc

;; Prints a Return, then <Address1>/<Address1High> as "AAAA-".
;;
;; At $FD92.
;; Out: Y = 0, when the output hook keeps Y as the screen's does
;; Entry:
;;   YX = prints a Return, then Y and X as "YYXX-"
;; Also: PRA1 (A2RM78, A2RM79, IIEROM82, IICREF84)
.proc PrintAddress
    .assert * = $FD92, "PrintAddress must stay at $FD92."
    ldy Address1High
    ldx Address1

    ;; Prints a Return, then Y and X as "YYXX-".
    ;; In: Y = the high byte, X = the low byte
    ;; Out: Y = 0, when the output hook keeps Y as the screen's does
    ;; Also: PRYX2 (A2RM78, A2RM79, IIEROM82, IIETRM85, IICREF84)
    YX:
    .assert * = $FD96, "PrintAddress::YX must stay at $FD96."
    jsr PrintReturn
    jsr PrintYX

    ; Y = 0 for the caller, then the dash.
    ldy #0
    lda #'-'
    jmp CharacterOut
.endproc
