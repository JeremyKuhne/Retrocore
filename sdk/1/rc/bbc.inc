; retrocore: style=strict
;; The portable macros' routines on the BBC Micro: the MOS's character output and input
;;
;; `rc/6502.inc` includes it inside <Rc> on a BBC Micro target. MODE 7, the screen the machine starts in, shows
;; lowercase letters. A line is read through <OSWORD> 0, the MOS's line editor, which BASIC's `INPUT` uses: Delete rubs
;; out, and Escape gives an empty line.

;; <OSWORD>'s call that reads a line.
READ_LINE = 0

;; OSBYTE's call that acknowledges Escape.
ACKNOWLEDGE_ESCAPE = $7E

;; The VDU code that clears the screen and homes the cursor.
CLEAR_TEXT = 12

;; The lowest character a line takes.
FIRST_PRINTABLE = ' '

;; The highest character a line takes.
LAST_PRINTABLE = '~'

;; Escape's character, which OSRDCH gives with the carry set.
ESCAPE = $1B

;; <OSWORD> 0's parameter block.
.struct ReadLineBlock
    ;; Where the line goes, its Return after it.
    BUFFER .word
    ;; The most characters the line takes, its Return left out.
    MAXIMUM_LENGTH .byte
    ;; The lowest character it takes.
    LOWEST .byte
    ;; The highest character it takes.
    HIGHEST .byte
.endstruct

.section BSS

;; The block <GetLine> gives <OSWORD> 0.
LineBlock:
    .res .sizeof(ReadLineBlock)

.section CODE

;; Writes a character on the screen, through the MOS's.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, X, Y
.proc PutChar
    jsr OSASCI
    rts
.endproc

;; Waits for a key, without showing it. Escape gives its character, once acknowledged.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.proc GetKey
    jsr OSRDCH
    bcc Read
    jsr AcknowledgeEscape
    lda #ESCAPE

    Read:
    rts
.endproc

;; Reads a line through the MOS's line editor straight into the program's buffer, then ends it with its 0.
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.proc GetLine
    stx SavedX
    sty SavedY

    ; The block names the buffer whose address <rc_getline> wrote into <LineStore>.
    lda LineStore::Store + 1
    sta LineBlock + ReadLineBlock::BUFFER
    lda LineStore::Store + 2
    sta LineBlock + ReadLineBlock::BUFFER + 1
    lda LineRoom
    sta LineBlock + ReadLineBlock::MAXIMUM_LENGTH
    lda #FIRST_PRINTABLE
    sta LineBlock + ReadLineBlock::LOWEST
    lda #LAST_PRINTABLE
    sta LineBlock + ReadLineBlock::HIGHEST
    ldx #<LineBlock
    ldy #>LineBlock
    lda #READ_LINE
    jsr OSWORD
    bcc Read

    ; Escape leaves an empty line. The MOS's editor starts no new line for it, so this one does.
    jsr AcknowledgeEscape
    jsr OSNEWL
    ldy #0

    Read:
    sty LineCount
    jsr EndLine
    ldx SavedX
    ldy SavedY
    rts
.endproc

;; Clears the screen and homes the cursor.
;; Keeps: X, Y
.proc Clear
    pha
    lda #CLEAR_TEXT
    jsr OSWRCH
    pla
    rts
.endproc

;; Acknowledges Escape, so the MOS takes keys again.
;; Keeps: X, Y
.proc AcknowledgeEscape
    txa
    pha
    tya
    pha
    lda #ACKNOWLEDGE_ESCAPE
    jsr OSBYTE
    pla
    tay
    pla
    tax
    rts
.endproc

.if .defined(RC_ENV_DFS)
;; Returns to the `*RUN` that started the program, so BASIC shows its prompt. It never returns to the program.
.proc Exit
    rts
.endproc
.else
;; Waits for good, as a bare program has no system to go back to; BREAK, or the debugger, leaves it. It never returns.
.proc Exit
    jmp Exit
.endproc
.endif
