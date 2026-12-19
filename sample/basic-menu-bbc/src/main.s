; retrocore: style=strict
;; Stars: a routine for a BASIC program to call
;;
;; MENU, menu.bas in BBC BASIC, loads the program with *LOAD and calls its first byte, where the `STARTUP` section goes
;; on to <Stars>. It writes a row of stars through <rc.inc> and returns to BASIC.

.include <rc.inc>

;; How many stars the row has.
STAR_COUNT = 5

.section STARTUP

;; The program's first byte, which MENU calls: on to <Stars>.
Start:
    jmp Stars

.section CODE

;; Writes a row of stars and returns to the BASIC program that called it.
.proc Stars
    ldx #STAR_COUNT

    ; One star a time, until the row is written.
    NextStar:
    lda #'*'
    rc_putchar
    dex
    bne NextStar
    rts
.endproc
