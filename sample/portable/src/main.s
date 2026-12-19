; retrocore: style=strict
;; Echo: the SDK's portable macros on every machine they serve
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
    ldx #NamePrompt - Texts
    jsr Say
    rc_getline Name, NAME_SIZE

    ; The greeting, then the name.
    ldx #Greeting - Texts
    jsr Say
    ldy #0

    NextCharacter:
    lda Name,y
    beq Greeted
    rc_putchar
    iny
    bne NextCharacter

    Greeted:
    lda #'!'
    rc_putchar
    lda #RC_NEWLINE
    rc_putchar

    ; A key, shown on a line of its own.
    ldx #KeyPrompt - Texts
    jsr Say
    rc_getkey
    rc_putchar
    lda #RC_NEWLINE
    rc_putchar
    ldx #Farewell - Texts
    jsr Say
    rc_exit
.endproc

;; Writes one of <Texts>.
;; In: X = where in <Texts> it starts
.proc Say
    NextCharacter:
    lda Texts,x
    beq Said
    rc_putchar
    inx
    bne NextCharacter

    Said:
    rts
.endproc

.section RODATA

;; What the program writes, each ending in a 0.
Texts:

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
