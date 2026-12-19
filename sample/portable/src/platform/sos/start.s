; retrocore: style=strict
;; Where SOS starts the program
;;
;; SOS starts SOS.INTERP at its first byte. The made linker configuration puts the `STARTUP` section there, ahead of
;; CODE, where <rc.inc>'s routines and the program are, so the program's first byte goes on to its start.

.section STARTUP

;; The interpreter's first byte, where SOS starts it: on to <Main>.
Start:
    jmp Main
