; retrocore: style=strict
;; Echo: the SDK's portable macros on the TMS 9900
;;
;; It clears the screen, asks for a name and greets it, asks for a key and shows it, then ends as its environment ends
;; a program. It uses <rc.inc>'s macros alone for its console, as the samples for the other CPUs do.

.include <rc.inc>

;; The bytes the name's buffer takes, its ending 0 included.
NAME_SIZE = 12

.section CODE

;; Greets the user by name, shows a key, then ends.
.proc Main
    lwpi Scratchpad
    rc_cls
    li   R1, NamePrompt
    bl   @Say
    rc_getline Name, NAME_SIZE

    ; The greeting, then the name.
    li   R1, Greeting
    bl   @Say
    li   R1, Name
    bl   @Say
    li   R0, '!' * $100
    rc_putchar
    li   R0, RC_NEWLINE * $100
    rc_putchar

    ; A key, shown on a line of its own.
    li   R1, KeyPrompt
    bl   @Say
    rc_getkey
    rc_putchar
    li   R0, RC_NEWLINE * $100
    rc_putchar
    li   R1, Farewell
    bl   @Say
    rc_exit
.endproc

;; Writes a text.
;; In: R1 = the text, ending in a 0
.proc Say
    NextCharacter:
    movb *R1+, R0
    jeq  Said
    rc_putchar
    jmp  NextCharacter

    Said:
    b    *R11
.endproc

.section RODATA

;; Asks for a name, on the line the user types it on.
NamePrompt:
    .byte "Name? ", 0

;; Starts the greeting.
Greeting:
    .byte "Hello, ", 0

;; Asks for a key.
KeyPrompt:
    .byte "Key?", RC_NEWLINE, 0

;; The last line.
Farewell:
    .byte "Bye.", RC_NEWLINE, 0

.section BSS

;; The name the user typed, ending in a 0.
Name:
    .res NAME_SIZE
