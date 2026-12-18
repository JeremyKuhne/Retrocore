; retrocore: style=strict
;; How a program ends under ProDOS: its QUIT call
;;
;; QUIT leaves the program for ProDOS's quit code, which in ProDOS 2.4.3 is Bitsy Bye, its menu of the volumes' files,
;; from which another program can be run.

.include <environment.inc>

.section CODE

;; Quits to ProDOS's quit code. It never returns.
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
