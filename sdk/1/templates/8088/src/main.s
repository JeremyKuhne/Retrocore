; retrocore: style=strict
;; Hello, world: the program every target builds
;;
;; It writes a greeting through its environment's console, then ends as its environment ends a program. Both are in the
;; environment's folder of `src/platform/`, such as `src/platform/msdos/`. The build assembles that folder before this
;; file, so it uses only what each gives: the console's `Start`, `Write` and `NewLine`, and `Exit`.

.section CODE

;; Writes the greeting on a line of its own, then ends.
.proc Main
    call Console::Start
    call Console::NewLine
    mov  si,Greeting

    NextCharacter:
    lodsb
    or   al,al
    jz   Written
    call Console::Write
    jmps NextCharacter

    Written:
    call Console::NewLine
    jmp  Exit
.endproc

.section RODATA

;; The greeting, in ASCII, ending in 0.
Greeting:
    .byte "Hello, world!", 0
