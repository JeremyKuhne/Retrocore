; retrocore: style=strict
;; The portable macros' routines on the TRS-80: Level II's screen and keyboard, or TRSDOS 6's
;;
;; `rc/z80.inc` includes it inside <Rc> on a TRS-80 target in `level2` or `trsdos`. Under Level II, and under LDOS on
;; the Model III, whose ROM is there, the routines call the ROM's documented calls; under TRSDOS 6 on the Model 4 and
;; 4P, whose ROM is gone, they call the DOS's SVCs. A line is edited as Level II's line input edits one: the left arrow
;; rubs out, and BREAK gives an empty line. The Model I shows no lowercase letters, and its ROM shows them as capitals;
;; the Model III, 4 and 4P show them.

.if .defined(RC_ENV_TRSDOS)
;; 1 when the routines call TRSDOS 6's SVCs, 0 when they call the ROM.
USES_SVCS = TRSDOS6
.else
USES_SVCS = 0
.endif

;; The control code that puts the cursor at the top left of the screen.
HOME = $1C

;; The control code that blanks the screen from the cursor to its end.
CLEAR_TO_END = $1F

;; Writes a character at the cursor; the Return moves to the start of the next line, scrolling at the bottom.
;; In: A = the character, in ASCII
;; Keeps: A, BC, DE, HL, IX, IY
.proc PutChar
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    .if USES_SVCS
    LD C,A
    Svc DISPLAY_SVC
    .else
    CALL DisplayCharacter
    .endif
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for ENTER
;; Keeps: BC, DE, HL, IX, IY
.proc GetKey
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    .if USES_SVCS
    Svc KEY_SVC
    .else
    CALL KeyboardWait
    .endif
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Reads a line through the ROM's or the DOS's line editor straight into the program's buffer, then ends it with its
;; 0. The editor shows the Return that ends the line.
;; Out: A = the line's characters, without the 0
;; Keeps: BC, DE, HL, IX, IY
.proc GetLine
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    PUSH IY
    LD HL,[LineBuffer]
    LD A,[LineRoom]
    LD B,A
    .if USES_SVCS
    LD C,0
    Svc KEY_IN_SVC
    .else
    CALL KeyboardLine
    .endif
    LD A,B
    JR NC,Read

    ; BREAK leaves an empty line.
    XOR A

    Read:
    CALL EndLine
    POP IY
    POP IX
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Clears the screen and puts the cursor at its top left.
;; Keeps: BC, DE, HL, IX, IY
.proc Clear
    LD A,HOME
    CALL PutChar
    LD A,CLEAR_TO_END
    JP PutChar
.endproc

.if .defined(RC_ENV_LEVEL2)
;; Goes back to Level II's READY prompt. It never returns.
.proc Exit
    JP BasicReady
.endproc
.elseif USES_SVCS
;; Goes back to the DOS's prompt, with no return code. It never returns.
.proc Exit
    LD HL,0
    Svc EXIT_SVC
.endproc
.else
;; Goes back to LDOS's prompt. It never returns.
.proc Exit
    JP DosExit
.endproc
.endif
