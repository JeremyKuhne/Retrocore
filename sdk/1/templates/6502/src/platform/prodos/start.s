; retrocore: style=strict
;; Where ProDOS starts the program
;;
;; ProDOS loads a system file at $2000 and starts it at its first byte. The build's linker configuration puts the
;; `STARTUP` section there, ahead of the console's code, so the program's first byte goes on to its entry.

.section STARTUP

;; The system file's first byte, where ProDOS starts it: on to <Main>.
Start:
    jmp Main
