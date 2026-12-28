; retrocore: style=strict

;; Printing characters, digits and words.
;;
;; They go to the screen, or wherever DE' has the address. A line on the screen ends with a <NEWLINE> after its last
;; character, and spaces to fill it are never there.

;; Prints a digit 0 of <PrintPlace>, or what stands for it.
;; In: E = $FF for nothing, a space, or once there was another digit, the character 0
;; Out: carry = set if there was room
.proc PrintZero
    LD A,E
    RLCA                                ; carry = bit 7; A stays
    RRCA
    RET C                               ; nothing
    JR PrintCharacter::AfterCharacter
.endproc

;; Prints a digit of a number: how many times BC goes into HL.
;; In: HL = the number; BC = the place's value, negative; E = what to print for a 0, as <PrintZero> has it
;; Out: HL = what is left; E = the character 0, once a digit was printed; carry = set if there was room
.proc PrintPlace
    XOR A
    Count:
    ADD HL,BC
    INC A
    JR C,Count
    SBC HL,BC
    DEC A
    JR Z,PrintZero
    ;; Prints a digit.
    ;; In: A = the digit, 0 to 9
    ;; Out: carry = set if there was room
    PrintDigit:
    LD E,'0'
    ADD A,E
.endproc

;; Prints a character, after which a word gets a space before it.
;; In: A = the character
;; Out: carry = set if there was room; if not, zero = set if the screen is full, or if memory is and there was an
;; error already
.proc PrintCharacter
    AND A
    JR Z,Print                          ; but for a space
    AfterCharacter:
    RES NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    ;; Prints a character, for `RST $10`.
    Print:
    EXX
    LD H,A                              ; keeps it
    RLA
    RLA                                 ; carry = bit 6: a <NEWLINE>
    DEC C                               ; a column more
    JR NC,TestLineEnd
    LD C,0
    TestLineEnd:
    JP M,StartLine                      ; the line has ended already
    JR C,Store                          ; a <NEWLINE> needs no column
    JR NZ,Store                         ; there is room in the line
    LD A,NEWLINE                        ; the line is full
    LD [DE],A
    INC DE
    StartLine:
    JR C,CountLine
    LD C,SCREEN_COLUMNS
    CountLine:
    AND A
    DEC B
    JR Z,Done                           ; the screen is full: carry is clear
    Store:
    LD L,B
    CALL TestRoom::BelowStack           ; A = the character, which was in H
    LD [DE],A
    INC DE
    Done:
    EXX
    RET
.endproc

;; Prints a word, with a space before it if it starts with a letter or digit, and one after it if it ends so.
;; In: A = the token
;; Out: carry = set if there was room
.proc PrintToken
    CALL FindToken
    JR NC,NextCharacter                 ; it is a sign
    BIT NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JR NZ,NextCharacter
    XOR A
    RST $10
    RET NC
    NextCharacter:
    LD A,[BC]
    AND $3F
    CALL PrintCharacter
    RET NC
    LD A,[BC]
    INC BC
    ADD A,A
    JR NC,NextCharacter                 ; bit 7 is set in the last one
    CP <('0'<<1)
    RET C                               ; a sign
    XOR A
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JR PrintCharacter::Print
.endproc

;; Finds the text of a word.
;; In: A = the token
;; Out: BC = the text; carry = set if it starts with a letter or digit
;; Keeps: DE, HL
.proc FindToken
    PUSH HL
    LD HL,Words
    SUB [HL]                            ; the first token
    INC HL
    JR C,Found                          ; codes below it have the first word, a `?`
    INC A
    LD B,A
    Skip:
    BIT 7,[HL]
    INC HL
    JR Z,Skip
    DJNZ Skip
    Found:
    LD B,H
    LD C,L
    POP HL
    LD A,[BC]
    AND $3F
    ADD A,-'0' & $FF
    RET
.endproc
