; retrocore: style=strict
;; Prints the firmware's messages, and has two small tables of characters.

;; Prints a message of the table at <MessagePointer>.
;;
;; A message is one of three kinds, by its first byte. From $20 up, it is text without bit 7, which is printed with it
;; set, up to a last character from $A0 up, or to a 0. A first byte of 0 is skipped, and the bytes after it are printed
;; as they are, up to a 0. A first byte below $20 starts such a message too, and is a count for the byte after it. In
;; every kind, a byte from 1 to $1F is a count: it prints the character after it that many times.
;; In: A = the message's number
;; Entry:
;;   Message16 = takes a number of 16 bits. The registers have 16 bits before it and 8 after it.
.proc PrintMessage
    rep #%00110000
    .a16
    .i16
    and #$00FF

    Message16:
    ldy MessageAddress
    phy
    ldy MessageAddress + 2
    phy
    asl a
    tay
    lda l:MessagePointer
    sta MessageAddress
    lda l:MessagePointer + 1
    sta MessageAddress + 1
    lda [MessageAddress],y
    sta MessageAddress

    ; The V flag, set, says that the bytes are printed as they are.
    sep #%01110000
    .a8
    .i8
    lda [MessageAddress]
    beq Next
    cmp #FIRST_TEXT
    bcc Repeat
    clv

    ;; Prints the next character.
    Character:
    lda [MessageAddress]
    beq Done
    cmp #FIRST_TEXT
    bcc Repeat
    bvs Print
    bmi Last
    ora #%10000000

    ;; Prints A.
    Print:
    php
    jsr CallCharacterOut
    plp

    ;; Goes to the next byte.
    Next:
    inc MessageAddress
    bne Character
    inc MessageAddress + 1
    bra Character

    ;; Prints the last character.
    Last:
    jsr CallCharacterOut

    ;; Gets the memory back that the pointer used.
    Done:
    rep #%00110000
    .a16
    .i16
    pla
    sta MessageAddress + 2
    pla
    sta MessageAddress
    sep #%00110000
    .a8
    .i8
    rts

    ;; Prints the character after the count in A.
    Repeat:
    tay
    inc MessageAddress
    bne RepeatCharacter
    inc MessageAddress + 1

    ;; Prints it once.
    RepeatCharacter:
    lda [MessageAddress]
    phy
    bvs PrintRepeated
    ora #%10000000

    ;; Prints A.
    PrintRepeated:
    php
    jsr CallCharacterOut
    plp
    ply
    dey
    bne RepeatCharacter
    bra Next
.endproc

;; The names of the registers that the "=" command sets: A, X, Y, S, D, P, B, K, M, Q, L, m, x, e and F, then T and a
;; carriage return. ROM 03 has d before F, and V before T.
CommandCharacters:
.if ROM_VERSION = 3
    .byte "AXYSDPBKMQLmxedFVT", KEY_RETURN
.else
    .byte "AXYSDPBKMQLmxeFT", KEY_RETURN
.endif
CommandCharactersEnd:

;; The characters of <CommandCharacters>.
COMMAND_CHARACTERS = CommandCharactersEnd - CommandCharacters

.if ROM_VERSION = 3
    ; Unused.
    .res 3, $00
.else
;; The letters for the arrow keys in <ArrowKeys>, in its order: J, K, M and I.
ArrowLetters:
    .byte "JKMI"

    ; Unused.
    .byte $00
.endif
