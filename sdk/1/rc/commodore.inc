; retrocore: style=strict
;; The portable macros' routines on the PET, the 64 and the VIC-20: the Kernal's screen editor
;;
;; `rc/6502.inc` includes it inside <Rc> on a Commodore target. Most of these machines start in their character set of
;; capitals and graphics, where ASCII's capitals are PETSCII's: a lowercase letter shows as its capital there, and a
;; key gives a capital. The business PET starts in the set of lowercase and capitals, where PETSCII gives a lowercase
;; letter the code of ASCII's capital and a capital that code with bit 7 set, so each letter's case is swapped both
;; ways. A line is read through the screen editor, as BASIC's `INPUT` reads one, from where the cursor was.

;; The bit that tells a letter's case in ASCII: set for lowercase.
ASCII_CASE_BIT = $20

;; The bit PETSCII's lowercase and capitals set gives its capitals.
PETSCII_CAPITAL_BIT = $80

;; Whether the machine starts in the set of lowercase and capitals.
LOWERCASE_SET = .defined(RC_MODEL_PET4032_BUSINESS)

.if .defined(RC_MACHINE_PET)
;; The Kernal's call that gives the next key typed, or 0.
NextKeyTyped = GetCharacter
.else
;; The Kernal's call that gives the next key typed, or 0.
NextKeyTyped = KernalGetInput
.endif

;; Writes a character on the screen, through the Kernal's.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, X, Y
.proc PutChar
    pha
    stx SavedX
    sty SavedY
    jsr ToPetscii
    jsr KernalCharacterOut
    ldx SavedX
    ldy SavedY
    pla
    rts
.endproc

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.proc GetKey
    stx SavedX
    sty SavedY

    Waiting:
    jsr NextKeyTyped
    beq Waiting
    jsr ToAscii
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Reads a line through the screen editor into the line buffer.
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.proc GetLine
    stx SavedX
    sty SavedY
    jsr StartLine

    NextCharacter:
    jsr KernalCharacterIn
    cmp #RC_NEWLINE
    beq Ended
    jsr ToAscii
    jsr Keep
    jmp NextCharacter

    Ended:
    ; The screen editor leaves the cursor at the line's end, so the Return the user typed is written.
    jsr KernalCharacterOut
    jsr EndLine
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Clears the screen and homes the cursor, through the Kernal's.
;; Keeps: X, Y
.proc Clear
    pha
    lda #CLEAR_SCREEN
    jsr PutChar
    pla
    rts
.endproc

;; Gives an ASCII character in the machine's starting character set.
;; In: A = the character, in ASCII
;; Out: A = the character, in PETSCII
;; Keeps: X, Y
.proc ToPetscii
    cmp #'a'
    bcc NotLowercase
    cmp #'z' + 1
    bcs Converted

    ; A lowercase letter is PETSCII's capital's code, which shows a lowercase letter in the lowercase set.
    and #$FF - ASCII_CASE_BIT
    rts

    NotLowercase:
    .if LOWERCASE_SET
    cmp #'A'
    bcc Converted
    cmp #'Z' + 1
    bcs Converted

    ; A capital gets PETSCII's capital bit.
    ora #PETSCII_CAPITAL_BIT
    .endif

    Converted:
    rts
.endproc

;; Gives a key's PETSCII character in ASCII.
;; In: A = the character, in PETSCII
;; Out: A = the character, in ASCII
;; Keeps: X, Y
.proc ToAscii
    .if LOWERCASE_SET
    cmp #'A'
    bcc Converted
    cmp #'Z' + 1
    bcs NotLowercase

    ; PETSCII's code for a lowercase letter is ASCII's capital's.
    ora #ASCII_CASE_BIT
    rts

    NotLowercase:
    cmp #'A' | PETSCII_CAPITAL_BIT
    bcc Converted
    cmp #('Z' | PETSCII_CAPITAL_BIT) + 1
    bcs Converted

    ; A capital loses PETSCII's capital bit.
    and #$FF - PETSCII_CAPITAL_BIT
    .endif

    Converted:
    rts
.endproc

.if .defined(RC_ENV_BASIC)
;; Returns to the `SYS` that started the program, so BASIC shows `READY.`. It never returns to the program.
.proc Exit
    rts
.endproc
.else
;; Waits for good, as a bare program has no system to go back to; the debugger leaves it. It never returns.
.proc Exit
    jmp Exit
.endproc
.endif
