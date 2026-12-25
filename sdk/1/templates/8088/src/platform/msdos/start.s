; retrocore: style=strict
;; Where DOS starts the program
;;
;; DOS starts a .COM program at its first byte, $0100. The made linker configuration puts the `STARTUP` section there,
;; ahead of the console in CODE, so the program's first byte goes on to its start.

.section STARTUP

;; The program's first byte, where DOS starts it: on to <Main>.
Start:
    jmp  Main
