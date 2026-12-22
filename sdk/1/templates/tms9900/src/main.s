; retrocore: style=strict
;; Hello, world: the program every target builds
;;
;; It writes a greeting through its machine's console, then ends as its environment ends a program. The console is in
;; the machine family's folder of `src/platform/`, such as `src/platform/ti99/`, and the ending in the environment's,
;; such as `src/platform/bare/`. The build assembles those folders before this file, so it uses only what they give
;; every target: the console's `Workspace`, `Start`, `Write` and `NewLine`, and `Exit`.

.section CODE

;; Writes the greeting on a line of its own, then ends.
.proc Main
    lwpi Console::Workspace
    bl   @Console::Start
    bl   @Console::NewLine
    li   R1, Greeting
    NextCharacter:
    movb *R1+, R0
    jeq  Written
    bl   @Console::Write
    jmp  NextCharacter
    Written:
    bl   @Console::NewLine
    b    @Exit
.endproc

.section RODATA

;; The greeting, in ASCII, ending in 0.
Greeting:
    .byte "HELLO, WORLD!", 0
