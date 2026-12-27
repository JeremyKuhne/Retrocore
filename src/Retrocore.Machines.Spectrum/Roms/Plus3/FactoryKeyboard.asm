; retrocore: style=strict

;; The factory's test of the keyboard.

;; The keys that the +2A and +3 have for two keys of the older keyboard, for <TestedKeys>. The numbers go on from those
;; of `KeyCharacters`.
.enum DoubleKey
    DELETE = $28   ;; CAPS SHIFT 0
    EDIT           ;; CAPS SHIFT 1
    CAPS_LOCK      ;; CAPS SHIFT 2
    TRUE_VIDEO     ;; CAPS SHIFT 3
    INVERSE_VIDEO  ;; CAPS SHIFT 4
    LEFT           ;; CAPS SHIFT 5
    DOWN           ;; CAPS SHIFT 6
    UP             ;; CAPS SHIFT 7
    RIGHT          ;; CAPS SHIFT 8
    GRAPH          ;; CAPS SHIFT 9
    BREAK          ;; CAPS SHIFT SPACE
    PERIOD         ;; SYMBOL SHIFT M
    COMMA          ;; SYMBOL SHIFT N
    SEMICOLON      ;; SYMBOL SHIFT O
    QUOTE          ;; SYMBOL SHIFT P
    EXTEND         ;; CAPS SHIFT SYMBOL SHIFT
.endenum

;; Shows the keyboard, and has every key pressed in turn. There is no result, as it doesn't end before they were.
.proc TestKeyboard
    CALL ClearForTest
    LD A,WHITE*8
    LD [BorderColor],A
    LD A,WHITE
    OUT [UlaPort],A
    LD HL,KeyboardText
    CALL PrintTestText
    CALL WaitFifthOfSecond
    CALL TestEachKey
    RET
.endproc

;; Waits for the keys of <TestedKeys> one after the other. Each one beeps and disappears from the picture.
.proc TestEachKey
    LD HL,TestedKeys
    PUSH HL
    NextKey:
    POP HL
    LD A,[HL]
    INC A
    RET Z                               ; the end
    PUSH HL
    CALL WaitForKeys
    LD BC,$1000
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    LD A,D
    CP $FF
    JR Z,Checked                        ; one key
    CP CAPS_SHIFT_KEY
    JR Z,WithCapsShift
    CP SYMBOL_SHIFT_KEY
    JR Z,WithSymbolShift
    LD A,E                              ; the other way around
    LD E,D
    LD D,A
    CP SYMBOL_SHIFT_KEY
    JR Z,WithSymbolShift
    JR NextKey

    ; The keys that are CAPS SHIFT and another one.
    WithCapsShift:
    LD A,E
    CP $23                              ; 0
    LD E,DoubleKey::DELETE
    JR Z,Found
    CP $24                              ; 1
    LD E,DoubleKey::EDIT
    JR Z,Found
    CP $1C                              ; 2
    LD E,DoubleKey::CAPS_LOCK
    JR Z,Found
    CP $14                              ; 3
    LD E,DoubleKey::TRUE_VIDEO
    JR Z,Found
    CP $0C                              ; 4
    LD E,DoubleKey::INVERSE_VIDEO
    JR Z,Found
    CP 4                                ; 5
    LD E,DoubleKey::LEFT
    JR Z,Found
    CP 3                                ; 6
    LD E,DoubleKey::DOWN
    JR Z,Found
    CP $0B                              ; 7
    LD E,DoubleKey::UP
    JR Z,Found
    CP $13                              ; 8
    LD E,DoubleKey::RIGHT
    JR Z,Found
    CP $1B                              ; 9
    LD E,DoubleKey::GRAPH
    JR Z,Found
    CP SPACE_KEY
    LD E,DoubleKey::BREAK
    JR Z,Found
    CP SYMBOL_SHIFT_KEY
    LD E,DoubleKey::EXTEND
    JR Z,Found
    JR NextKey

    ; The keys that are SYMBOL SHIFT and another one.
    WithSymbolShift:
    LD A,E
    CP $10                              ; M
    LD E,DoubleKey::PERIOD
    Checked:
    JR Z,Found
    CP 8                                ; N
    LD E,DoubleKey::COMMA
    JR Z,Found
    CP $1A                              ; O
    LD E,DoubleKey::SEMICOLON
    JR Z,Found
    CP $22                              ; P
    LD E,DoubleKey::QUOTE
    JR Z,Found
    LD E,DoubleKey::EXTEND              ; no effect: the next one always jumps
    JP NZ,NextKey
    Found:
    LD A,E
    POP HL
    PUSH HL
    CP [HL]                             ; is it the key that is asked for?
    JP NZ,NextKey
    POP HL
    INC HL
    PUSH HL
    LD HL,$80
    LD DE,$80
    PUSH AF
    PUSH BC
    PUSH IX
    CALL BeepForTest::WithLength
    POP IX
    POP BC
    POP AF
    POP HL
    PUSH HL
    LD A,Control::PAPER
    RST $10
    LD A,RED
    RST $10
    DEC HL
    LD DE,KeyPlaces-TestedKeys
    ADD HL,DE
    LD A,[HL]
    AND $F0                             ; the line
    RRA
    RRA
    RRA
    LD B,6                              ; each line of keys takes two rows, from row 5 on, the sixth
    ADD A,B
    LD B,A
    LD A,[HL]
    AND $0F                             ; the column
    RLA
    LD C,1
    ADD A,C
    LD C,A
    LD A,Control::AT
    RST $10
    LD A,B
    DEC A
    RST $10
    LD A,C
    RST $10
    LD A,' '
    RST $10
    JP NextKey
.endproc

;; The keys in the order in which <TestEachKey> wants them: their numbers, or those of <DoubleKey>.
TestedKeys:
    .byte $2B,$2C,$24,$1C,$14,$0C,$04,$03,$0B,$13,$1B,$23,$32
    .byte $28,$31,$25,$1D,$15,$0D,$05,$02,$0A,$12,$1A,$22
    .byte $37,$29,$26,$1E,$16,$0E,$06,$01,$09,$11,$19,$21
    .byte $27,$2A,$1F,$17,$0F,$07,$00,$08,$10,$33
    .byte $27,$18,$35,$36,$2D,$30,$20,$2F,$2E,$34,$18
    .byte $FF

;; Where each of the <TestedKeys> is in <KeyboardText>: the line in the high half, and half the column in the low one.
KeyPlaces:
    .byte $00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0A,$0B,$0D
    .byte $10,$11,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C
    .byte $20,$21,$23,$24,$25,$26,$27,$28,$29,$2A,$2B,$2D
    .byte $30,$31,$33,$34,$35,$36,$37,$38,$39,$3A
    .byte $3D,$40,$41,$42,$43,$44,$47,$4A,$4B,$4C,$4D

;; Has SYMBOL SHIFT and A held down through 512 readings, about an eighth of a second (the screen says 1 sec), and notes
;; the result.
.proc TestSymbolShiftA
    CALL ClearForTest
    LD A,CYAN
    OUT [UlaPort],A
    LD BC,YELLOW<<8
    CALL SetInkAndPaper
    LD HL,SymbolShiftAText
    CALL PrintTestText
    Wait:
    CALL ReadSymbolShiftA
    JR NZ,Wait
    LD BC,$0200
    Hold:
    PUSH BC
    CALL ReadSymbolShiftA
    POP BC
    JR NZ,Released
    DEC BC
    LD A,B
    OR C
    JR NZ,Hold
    SCF
    JP NoteResult
    Released:
    OR A
    JP NoteResult
.endproc

;; Waits for keys, and compares them with SYMBOL SHIFT and A.
;; Out: zero = set if they are down
.proc ReadSymbolShiftA
    CALL WaitForKeys
    LD A,D
    CP SYMBOL_SHIFT_KEY
    JR Z,SymbolShift
    LD A,E
    LD E,D
    LD D,A
    CP SYMBOL_SHIFT_KEY
    RET NZ
    SymbolShift:
    LD A,E
    CP A_KEY
    RET
.endproc
