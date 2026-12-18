; retrocore: style=strict
;; The portable macros' routines on the Apple-1: its display and keyboard, through the PIA
;;
;; `rc/6502.inc` includes it inside <Rc> on an Apple-1 target. The display shows capitals alone, so a lowercase letter
;; shows as its capital, and the keyboard gives capitals. A line is edited as the Woz Monitor edits one: `_` rubs out
;; the last character, and Escape starts the line again. The display has no way to clear itself from a program, so
;; <Clear> moves the old text off it, leaving the cursor at its bottom left.

;; The bit the display and the keyboard give each character.
HIGH_BIT = $80

;; What a letter loses to become a capital.
CASE_BIT = $20

;; The key that rubs out the last character, as the Woz Monitor takes it.
RUB_OUT = '_'

;; The key that starts the line again: ASCII's escape.
ESCAPE = $1B

;; The lines the display shows, which <Clear> writes Returns for.
DISPLAY_LINES = 24

;; Writes a character on the display, through the Woz Monitor's.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, X, Y
.proc PutChar
    pha

    ; A lowercase letter shows as its capital.
    cmp #'a'
    bcc Shown
    cmp #'z' + 1
    bcs Shown
    and #$FF - CASE_BIT

    Shown:
    ora #HIGH_BIT
    jsr CharacterOut
    pla
    rts
.endproc

;; Waits for a key.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.proc GetKey
    Waiting:
    lda KeyboardControl
    bpl Waiting
    lda Keyboard
    and #$FF - HIGH_BIT
    rts
.endproc

;; Reads a line, showing each key, into the line buffer. A key past its room is not taken.
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.proc GetLine
    stx SavedX
    sty SavedY

    Again:
    jsr StartLine

    NextKey:
    jsr GetKey
    cmp #RC_NEWLINE
    beq Ended
    cmp #ESCAPE
    beq Cancelled
    cmp #RUB_OUT
    beq RubOut

    ; A character is shown and kept while the line has room.
    ldx LineCount
    cpx LineRoom
    bcs NextKey
    jsr PutChar
    jsr Keep
    jmp NextKey

    RubOut:
    ldx LineCount
    beq NextKey
    dec LineCount
    jsr PutChar
    jmp NextKey

    Cancelled:
    lda #RC_NEWLINE
    jsr PutChar
    jmp Again

    Ended:
    jsr PutChar
    jsr EndLine
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Moves the old text off the display with a Return for each of its lines.
;; Keeps: X, Y
.proc Clear
    stx SavedX
    ldx #DISPLAY_LINES
    lda #RC_NEWLINE

    NextLine:
    jsr PutChar
    dex
    bne NextLine
    ldx SavedX
    rts
.endproc

.if .defined(RC_ENV_WOZMON)
;; Goes back to the Woz Monitor's command line. It never returns.
.proc Exit
    jmp MonitorCommandLine
.endproc
.else
;; Waits for good, as a bare program has no system to go back to; the Reset key, or the debugger, leaves it. It never
;; returns.
.proc Exit
    jmp Exit
.endproc
.endif
