; retrocore: style=strict
;; Echo: the SDK's portable macros on every Z80 machine they serve
;;
;; It clears the screen, asks for a name and greets it, asks for a key and shows it, then ends as its environment ends
;; a program. It uses <rc.inc>'s macros alone, so the same source builds for every target in retrocore.json.

.include <rc.inc>

;; The bytes the name's buffer takes, its ending 0 included.
NAME_SIZE = 12

.section CODE

;; Greets the user by name, shows a key, then ends.
.proc Main
    rc_cls
    LD HL,NamePrompt
    CALL Say
    rc_getline Name, NAME_SIZE

    ; The greeting, then the name.
    LD HL,Greeting
    CALL Say
    LD HL,Name
    CALL Say
    LD A,'!'
    rc_putchar
    LD A,RC_NEWLINE
    rc_putchar

    ; A key, shown on a line of its own.
    LD HL,KeyPrompt
    CALL Say
    rc_getkey
    rc_putchar
    LD A,RC_NEWLINE
    rc_putchar
    LD HL,Farewell
    CALL Say
    rc_exit
.endproc

;; Writes a text.
;; In: HL = the text, ending in a 0
.proc Say
    NextCharacter:
    LD A,[HL]
    OR A
    RET Z
    rc_putchar
    INC HL
    JR NextCharacter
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
