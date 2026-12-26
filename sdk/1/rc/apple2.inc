; retrocore: style=strict
;; The portable macros' routines on the Apple II: the Monitor's screen and keyboard
;;
;; `rc/6502.inc` includes it inside <Rc> on an Apple II target. The routines use the Monitor's own, so they serve a
;; bare Apple II, and one running DOS 3.3 or a ProDOS system program, whose output goes through the Monitor's hooks.
;; The Apple II and II Plus show no lowercase letters, so they show them as capitals; the IIe's, the IIc and the IIc
;; Plus show them.

;; The bit the screen and the keyboard give each character.
HIGH_BIT = $80

;; What a letter loses to become a capital.
CASE_BIT = $20

;; Whether the machine is an Apple IIc or IIc Plus.
IS_IIC = .defined(RC_MODEL_APPLE2_IIC) || .defined(RC_MODEL_APPLE2_IIC_PLUS)

;; Writes a character on the screen, through the Monitor's output hook.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, X, Y
.proc PutChar
    pha
    stx SavedX
    sty SavedY
    .if .not (.defined(RC_MODEL_APPLE2_IIE) || .defined(RC_MODEL_APPLE2_IIE_ENHANCED) || IS_IIC)

    ; A lowercase letter shows as its capital.
    cmp #'a'
    bcc Shown
    cmp #'z' + 1
    bcs Shown
    and #$FF - CASE_BIT
    .endif

    Shown:
    ora #HIGH_BIT
    jsr CharacterOut
    ldx SavedX
    ldy SavedY
    pla
    rts
.endproc

;; Waits for a key, through the Monitor's input hook, with the cursor showing.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.proc GetKey
    stx SavedX
    sty SavedY
    jsr ReadKey
    and #$FF - HIGH_BIT
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Reads a line through the Monitor's line editor, with no prompt, then copies it to the line buffer. The editor shows
;; <PromptCharacter> when it starts the line again: after Control-X, a backspace at its start, or a 256th character.
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.proc GetLine
    stx SavedX
    sty SavedY
    jsr StartLine
    jsr GetLineNoPrompt
    stx LineLength

    ; The Monitor's buffer, without its Return, goes to the program's.
    ldy #0

    NextCharacter:
    cpy LineLength
    beq Copied
    lda InputBuffer,y
    and #$FF - HIGH_BIT
    jsr Keep
    iny
    bne NextCharacter

    Copied:
    jsr EndLine
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Clears the screen's window and puts the cursor at its top left.
;; Keeps: X, Y
.proc Clear
    stx SavedX
    sty SavedY
    jsr Home
    ldx SavedX
    ldy SavedY
    rts
.endproc

.section BSS

;; The characters the Monitor read into its buffer.
LineLength:
    .res 1

.section CODE

.if .defined(RC_ENV_DOS33)
;; Goes back to BASIC through DOS's warm start, with DOS still connected. It never returns.
.proc Exit
    jmp DosWarmStartJump
.endproc
.elseif .defined(RC_ENV_PRODOS)
;; Quits to ProDOS's quit code, which in ProDOS 2.4.3 is Bitsy Bye. It never returns.
.proc Exit
    MliCall QUIT_CALL, QuitParameters
.endproc

.section RODATA

;; QUIT's parameter list: its count, then the quit type and the rest, all 0.
QuitParameters:
    .byte QUIT_COUNT, 0
    .word 0
    .byte 0
    .word 0

.section CODE
.else
;; Waits for good, as a bare program has no system to go back to; the Reset key, or the debugger, leaves it. It never
;; returns.
.proc Exit
    jmp Exit
.endproc
.endif
