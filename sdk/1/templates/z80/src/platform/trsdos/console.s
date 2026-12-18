; retrocore: style=strict
;; The TRS-80's console under a DOS: the ROM's screen output on the Model III, the DOS's on the Model 4
;;
;; It takes the place of the family's console.s. Under LDOS on the Model III the ROM is there, so it writes through the
;; ROM's call, as the family's console does; under TRSDOS 6 on the Model 4 the ROM is gone, so it writes through the
;; DOS's display SVC. The greeting is in capitals, as the family's is.

.include <machine.inc>
.include <environment.inc>

;; The console the program writes to.
.scope Console

.section CODE

;; Readies the console. The DOS's screen is ready once it has started the program.
.proc Start
    RET
.endproc

;; Writes a character at the cursor.
;; In: A = the character, in ASCII
;; Keeps: BC, DE, HL
.proc Write
    PUSH BC
    PUSH DE
    PUSH HL
    .if .defined(RC_MODEL_TRS80_MODEL4)
    LD C,A
    Svc DISPLAY_SVC
    .else
    CALL DisplayCharacter
    .endif
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Ends the line: the cursor goes to the start of the next, scrolling at the bottom.
;; Keeps: BC, DE, HL
.proc NewLine
    LD A,RETURN
    JR Write
.endproc

.endscope
