; retrocore: style=strict

;; The drawing programs of the screens.

;; Draws text.
;; In: A = the color; HL = the text; B = its characters; C = how far apart they are; D, E = the first's Y and X
;; Out: B = 0; HL = the address after the text
;; Keeps: A, DE
.proc DrawText
    PUSH DE
    NextCharacter:
    PUSH AF
    PUSH BC
    PUSH DE
    LD B,D
    LD C,E
    LD E,[HL]
    PUSH HL
    CALL DrawCharacter
    POP HL
    INC HL
    POP DE
    POP BC
    LD A,C
    ADD A,E
    LD E,A
    POP AF
    DJNZ NextCharacter
    POP DE
    RET
.endproc

;; Draws text down the screen.
;; In: A = the color; HL = the text; B = its characters; C = how far apart they are; D, E = the first's Y and X
;; Out: B = 0; HL = the address after the text
;; Keeps: A, DE
.proc DrawTextDown
    PUSH DE
    NextCharacter:
    PUSH AF
    PUSH BC
    PUSH DE
    LD B,D
    LD C,E
    LD E,[HL]
    PUSH HL
    CALL DrawCharacter
    POP HL
    INC HL
    POP DE
    POP BC
    LD A,C
    ADD A,D
    LD D,A
    POP AF
    DJNZ NextCharacter
    POP DE
    RET
.endproc

;; Runs one operation of a drawing program.
;; In: DE = its address
;; Out: DE = the address of the next; A = its <Drawing>, zero = set at the end
.proc RunDrawingStep
    LD A,[DE]
    OR A
    RET Z
    CP Drawing::COUNT
    RET NC
    INC DE
    DEC A
    RLCA
    LD B,0
    LD C,A
    LD HL,DrawingRoutines
    ADD HL,BC
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    POP DE

    ; The color.
    LD A,[DE]
    INC DE
    JP [HL]
.endproc

;; The routines of the <Drawing> operations from <Drawing::LINE> on. Each has the color in A and the address after it in
;; DE.
DrawingRoutines:
    .word RunLine, RunUpright, RunFrame, RunColor
    .word RunWideText, RunText, ShowSettings::DoNothing, RunTextDown
    .word RunLines, RunUprights, RunBlackKeys, RunLinesUp
    .word RunClear

;; Does <Drawing::LINE>.
.proc RunLine
    EX DE,HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    PUSH HL
    CALL DrawLineRight
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::UPRIGHT>.
.proc RunUpright
    EX DE,HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD D,[HL]
    PUSH HL
    CALL DrawUpright
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::FRAME>.
.proc RunFrame
    EX DE,HL
    CALL ReadPoints
    PUSH HL
    CALL DrawFrame
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::COLOR>.
.proc RunColor
    EX DE,HL
    CALL ReadPoints
    PUSH HL
    OR A
    CALL ColorBox
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::WIDE_TEXT>.
.proc RunWideText
    LD C,8
    JR RunText::Draw
.endproc

;; Does <Drawing::TEXT>.
.proc RunText
    LD C,6
    Draw:
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL DrawText
    EX DE,HL
    JP RunClear::Return
.endproc

;; Does <Drawing::TEXT_DOWN>.
.proc RunTextDown
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL DrawTextDown
    EX DE,HL
    JP RunClear::Return
.endproc

;; Does <Drawing::LINES>.
.proc RunLines
    EX DE,HL
    CALL ReadPoints
    INC HL
    PUSH HL
    LD H,[HL]                           ; how far apart
    NextLine:
    PUSH DE
    PUSH BC
    CALL DrawLineRight
    POP BC
    LD L,A
    LD A,B
    ADD A,H
    LD B,A
    LD A,L
    POP DE
    DEC D
    JR NZ,NextLine
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::UPRIGHTS>.
.proc RunUprights
    EX DE,HL
    CALL ReadPoints

    ; The bottom comes before the count here, so exchange them.
    PUSH AF
    LD A,E
    LD E,D
    LD D,A
    POP AF
    INC HL
    PUSH HL
    LD H,[HL]
    NextLine:
    PUSH DE
    PUSH BC
    CALL DrawUpright
    POP BC
    LD L,A
    LD A,C
    ADD A,H
    LD C,A
    LD A,L
    POP DE
    DEC E
    JR NZ,NextLine
    POP DE
    JP RunClear::SkipByte
.endproc

;; Does <Drawing::BLACK_KEYS>.
.proc RunBlackKeys
    EX DE,HL
    LD B,5
    NextKey:
    LD C,[HL]
    INC HL
    PUSH BC
    LD B,4
    NextOctave:
    PUSH BC
    LD A,4
    ADD A,C
    LD E,A
    LD B,$A0
    LD D,$B2
    LD A,$10
    CALL FillBox
    POP BC
    LD A,7*8                            ; the seven white keys of an octave
    ADD A,C
    LD C,A
    DJNZ NextOctave
    POP BC
    DJNZ NextKey
    EX DE,HL
    JR RunClear::Return
.endproc

;; Does <Drawing::LINES_UP>.
.proc RunLinesUp
    EX DE,HL
    CALL ReadPoints
    INC HL
    PUSH HL
    LD H,[HL]
    NextLine:
    PUSH DE
    PUSH BC
    CALL DrawLineRight
    POP BC
    POP DE
    LD L,A
    LD A,B
    SUB H
    LD B,A
    LD A,L
    DEC D
    JR NZ,NextLine
    POP DE
    JR RunClear::SkipByte
.endproc

;; Does <Drawing::CLEAR>.
.proc RunClear
    EX DE,HL
    CALL ReadPoints
    PUSH HL
    SCF
    CALL ColorBox
    POP DE
    ;; Goes on after the last byte read.
    SkipByte:
    INC DE
    Return:
    LD A,[DE]
    OR A
    RET
.endproc

;; Runs a drawing program.
;; In: DE = its address
.proc RunDrawing
    CALL RunDrawingStep
    JR NZ,RunDrawing
    RET
.endproc

;; Changes the color of the keys of the picture's keyboard that are left of a key.
;; In: A = the key, B = the color
.proc ColorLowKeys
    DEC A
    CALL CountWhiteKeys
    AND A
    JR Z,Return
    PUSH BC
    LD B,$A0
    LD C,$10
    LD D,$BE
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,$10                           ; 8 points for each key
    LD E,A
    POP AF                              ; the color
    OR A
    CALL ColorBox
    Return:
    RET
.endproc

;; Counts the white keys left of a key.
;; In: A = the key less 1
;; Out: A = the white keys
;; Keeps: BC
.proc CountWhiteKeys
    PUSH BC
    LD C,29
    CP HIGHEST_KEY                      ; past the highest key, all are
    JR NC,Return
    LD C,0
    SUB $1E                             ; the lowest key, a C
    JR C,Return
    PUSH AF
    AND $0F
    LD HL,WhiteKeys
    RST AddToPointer
    LD C,[HL]
    POP AF
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    LD H,7
    CALL MultiplyByte
    LD A,L
    ADD A,C
    LD C,A
    Return:
    LD A,C
    POP BC
    RET
.endproc

;; How many of an octave's white keys are left of each key from the C sharp on, which has the second place. The codes
;; without a key have 0.
WhiteKeys:
    .byte $00, $01, $01, $02, $00, $02, $03, $04
    .byte $00, $04, $05, $05, $00, $06, $06, $07

;; Colors the keys of the music keyboard white, and those that choose the chord, if they do, in another color.
.proc DrawKeyboard
    LD DE,KeyboardLayout
    CALL RunDrawingStep
    LD A,[Settings+Setting::CHORD_KEYS]
    OR A
    RET Z
    LD DE,ChordKeysLayout
    JP RunDrawingStep
.endproc
