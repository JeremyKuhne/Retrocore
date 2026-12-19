; retrocore: style=strict
;; Stars: a routine for a BASIC program to call through <EXEC>
;;
;; MENU, menu.bas in Color BASIC, loads the program with <CLOADM> or <LOADM> and calls it with <EXEC>, which jumps
;; to the entry the file gives, the program's first byte, where the `STARTUP` section goes on to <Stars>. It writes a
;; row of stars through <rc.inc> and returns to BASIC.

.include <rc.inc>

;; How many stars the row has.
STAR_COUNT = 5

.section STARTUP

;; The program's first byte, which <EXEC> jumps to: on to <Stars>.
Start:
    jmp Stars

.section CODE

;; Writes a row of stars and returns to the BASIC program that called it.
.proc Stars
    ldb #STAR_COUNT

    ; One star a time, until the row is written.
    NextStar:
    lda #'*'
    rc_putchar
    decb
    bne NextStar
    rts
.endproc
