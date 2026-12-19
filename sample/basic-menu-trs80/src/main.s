; retrocore: style=strict
;; Stars: a routine for a BASIC program to call through USR
;;
;; The tape's M, menu.bas in Level II BASIC, puts the program's first address in USR's vector and calls it, where the
;; `STARTUP` section puts a jump on to <Stars>. It writes a row of stars through <rc.inc> and returns to BASIC.

.include <rc.inc>

;; How many stars the row has.
STAR_COUNT = 5

.section STARTUP

;; The program's first byte, which MENU's USR calls: on to <Stars>.
Start:
    jp Stars

.section CODE

;; Writes a row of stars and returns to the BASIC program that called it.
.proc Stars
    ld b,STAR_COUNT

    ; One star a time, until the row is written.
    NextStar:
    push bc
    ld a,'*'
    rc_putchar
    pop bc
    djnz NextStar
    ret
.endproc
