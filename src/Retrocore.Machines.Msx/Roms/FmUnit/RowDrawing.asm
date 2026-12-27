; retrocore: style=strict

;; Drawing a line of a screen in memory, and moving lines on the screen.
;;
;; <PatternBuffer> holds one line of 32 places: 256 bytes of points and then 256 of colors. A point's Y is one of the
;; 8 rows there, 0 to 7.

;; Copies names of the next line of the screen, or of the one before, to a line.
;; In: HL = the first name's address in video RAM; Width = how many; carry = set for the next line, clear for the one
;;   before
;; Out: HL = the address that it read
;; Keeps: BC, DE
.proc MoveNames
    PUSH BC
    PUSH DE
    LD A,[Width]
    LD B,A
    LD DE,[TextBuffer]
    PUSH DE
    PUSH HL
    PUSH DE
    LD DE,32
    JR C,NextLine
    SBC HL,DE
    JR GotAddress
    NextLine:
    ADD HL,DE
    GotAddress:
    LD [LineAddress],HL
    POP DE
    CALL ReadVideoBlock
    POP HL
    POP DE
    CALL WriteVideoBlock
    POP DE
    POP BC
    LD HL,[LineAddress]
    RET
.endproc

;; Finds the byte of a point in <PatternBuffer>.
;; In: D = its row; C = its X
;; Out: HL = the byte's address; D = its column in the byte
;; Keeps: BC, E
.proc FindBufferByte
    PUSH BC
    LD B,D
    LD A,C
    AND 7
    LD D,A
    LD A,C
    AND %11111000
    ADD A,B
    LD C,A
    LD B,0
    LD HL,[PatternBuffer]
    ADD HL,BC
    POP BC
    RET
.endproc

;; Reads places of a line, points and colors, to memory.
;; In: HL = the first pattern's address in video RAM; DE = a buffer as <PatternBuffer>; B = how many places
;; Keeps: BC, DE
.proc ReadCells
    PUSH BC
    PUSH DE
    LD A,B
    RLCA
    RLCA
    RLCA
    LD B,A
    PUSH DE
    CALL ReadVideoBlock
    CALL FindColors
    POP DE
    INC D
    CALL ReadVideoBlock
    POP DE
    POP BC
    RET
.endproc

;; Writes places of a line, points and colors, from memory.
;; In: HL = the first pattern's address in video RAM; DE = a buffer as <PatternBuffer>; B = how many places
;; Keeps: BC, DE
.proc WriteCells
    PUSH BC
    PUSH DE
    LD A,B
    RLCA
    RLCA
    RLCA
    LD B,A
    PUSH DE
    CALL WriteVideoBlock
    CALL FindColors
    POP DE
    INC D
    CALL WriteVideoBlock
    POP DE
    POP BC
    RET
.endproc

;; Copies places in video RAM, points and colors.
;; In: HL = the first pattern's address; DE = that of the place it goes to; B = how many
;; Keeps: AF, BC, DE, HL
.proc CopyCells
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH BC
    PUSH DE
    PUSH HL
    CALL CopyCellBytes
    POP HL
    POP DE
    CALL FindColors
    EX DE,HL
    CALL FindColors
    EX DE,HL
    POP BC
    CALL CopyCellBytes
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Copies 8 bytes for each place in video RAM.
;; In: HL = the address; DE = where they go; B = how many places
;; Out: B = 0; HL, DE = the addresses after them
.proc CopyCellBytes
    PUSH BC
    PUSH DE
    LD DE,[ShapeBuffer]
    CALL ReadVideoCell
    LD A,8
    ADD A,L
    LD L,A
    JR NC,GotSource
    INC H
    GotSource:
    POP DE
    EX DE,HL
    PUSH DE
    LD DE,[ShapeBuffer]
    CALL WriteVideoCell
    LD A,8
    ADD A,L
    LD L,A
    JR NC,GotTarget
    INC H
    GotTarget:
    POP DE
    EX DE,HL
    POP BC
    DJNZ CopyCellBytes
    RET
.endproc

;; Clears <PatternBuffer>.
;; In: A = the color
;; Keeps: AF, BC, HL
.proc ClearRowBuffer
    PUSH HL
    PUSH BC
    PUSH AF
    LD HL,[PatternBuffer]
    XOR A
    LD B,A
    CALL FillBytes
    POP AF
    CALL FillBytes
    POP BC
    POP HL
    RET
.endproc

;; Fills memory.
;; In: HL = the address; B = how many bytes, 0 for 256; A = the byte
;; Out: B = 0; HL = the address after them
;; Keeps: A, DE
.proc FillBytes
    LD [HL],A
    INC HL
    DJNZ FillBytes
    RET
.endproc

;; Draws a line to the right in <PatternBuffer>.
;; In: A = the color; B = its row; C = the first X; E = the last
;; Keeps: AF, HL
.proc DrawRowLine
    PUSH AF
    PUSH HL
    LD [DrawingColor],A
    LD HL,7<<8|LAST_X
    CALL CheckPoint
    JP C,Return
    PUSH BC
    LD C,E
    CALL CheckPoint
    POP BC
    JP C,Return
    LD D,B
    CALL FindBufferByte

    ; Find the last point in its byte, and how many bytes the line has.
    LD A,E
    SUB C
    LD C,D
    PUSH BC
    ADD A,C
    LD D,A
    AND 7
    LD E,A
    SRL D
    SRL D
    SRL D
    INC D

    ; Change the colors.
    PUSH DE
    PUSH HL
    LD B,D
    INC H
    LD A,8
    OR A
    CALL ColorBytes

    ; Set the points.
    POP HL
    POP DE
    POP BC
    LD B,D
    LD A,8
    CALL DrawInBytes
    Return:
    POP HL
    POP AF
    RET
.endproc

;; Draws filled boxes in <PatternBuffer>.
;; In: A = the color; B, C = the first's top and left side; D, E = their height and width less 1; H = how many;
;;   L = how far apart they are
.proc DrawRowBoxes
    PUSH HL
    PUSH BC
    POP HL
    ADD HL,DE
    EX DE,HL
    POP HL
    NextBox:
    PUSH BC
    PUSH DE
    CALL FillRowBox
    POP DE
    POP BC
    PUSH AF
    LD A,C
    ADD A,L
    LD C,A
    LD A,E
    ADD A,L
    LD E,A
    POP AF
    DEC H
    JR NZ,NextBox
    RET
.endproc

;; Changes the background's color in a box in <PatternBuffer>, whose sides are at the edges of the places.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
;; Out: carry = set if it isn't in the buffer
.proc ColorRowBox
    LD [DrawingColor],A
    LD HL,7<<8|LAST_X
    CALL CheckPoint
    RET C
    PUSH BC
    LD B,D
    LD C,E
    CALL CheckPoint
    POP BC
    RET C
    CALL FindDistance
    LD D,B
    CALL FindBufferByte
    INC H                               ; the colors

    ; C = the rows, and B = the places.
    PUSH BC
    LD A,[Height]
    LD C,A
    INC C
    LD A,[Width]
    ADD A,7
    AND $F8
    RRCA
    RRCA
    RRCA
    LD B,A
    POP DE
    LD DE,8
    NextPlace:
    PUSH BC
    LD B,C
    LD A,1
    SCF
    CALL ColorBytes
    POP BC
    ADD HL,DE
    DJNZ NextPlace
    OR A
    RET
.endproc

;; Draws a filled box in <PatternBuffer>.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
.proc FillRowBox
    PUSH AF
    LD A,D
    SUB B
    JR C,NoHeight
    INC A
    LD D,A
    POP AF
    NextRow:
    PUSH DE
    PUSH BC
    CALL DrawRowLine
    POP BC
    POP DE
    INC B
    DEC D
    JR NZ,NextRow
    RET
    NoHeight:
    POP AF
    RET
.endproc

;; Draws a character's points in <PatternBuffer>.
;; In: A = the color; B = the character; C = the left side's X
;; Keeps: AF, BC
.proc DrawRowCharacter
    PUSH AF
    PUSH BC
    LD [DrawingColor],A
    LD A,B
    CALL ReadCharacter
    LD D,0
    CALL FindBufferByte
    PUSH DE
    PUSH HL
    INC H                               ; the colors
    LD A,D
    OR D
    JR NZ,TwoPlaces
    LD B,8
    JR GotCount
    TwoPlaces:
    LD B,2*8
    GotCount:
    LD A,1
    OR A
    CALL ColorBytes
    POP HL
    POP DE
    LD C,D
    LD B,8
    LD DE,[ShapeBuffer]
    EX DE,HL
    NextRow:
    PUSH HL
    PUSH BC
    PUSH DE
    LD D,[HL]
    LD E,0
    LD A,C
    OR A
    JR Z,Shifted
    NextShift:
    SRL D
    RR E
    DEC C
    JR NZ,NextShift
    Shifted:
    POP HL
    LD A,[HL]
    OR D
    LD [HL],A
    PUSH HL
    LD BC,8
    ADD HL,BC
    LD A,[HL]
    OR E
    LD [HL],A
    POP DE
    POP BC
    POP HL
    INC HL
    INC DE
    DJNZ NextRow
    POP BC
    POP AF
    RET
.endproc

;; Draws text in <PatternBuffer>.
;; In: A = the color; HL = the text; B = its characters; D = the first's X; C = how far apart they are
;; Out: B = 0; HL = the address after the text
;; Keeps: AF, C
.proc DrawRowText
    PUSH AF
    PUSH BC
    PUSH DE
    LD B,[HL]
    LD C,D
    PUSH HL
    CALL DrawRowCharacter
    POP HL
    INC HL
    POP DE
    POP BC
    LD A,C
    ADD A,D
    LD D,A
    POP AF
    DJNZ DrawRowText
    RET
.endproc

;; Runs one operation of a line's drawing program.
;; In: DE = its address
;; Out: DE = the address of the next; A = its <RowDrawing>, zero = set at the end and for a link
.proc RunRowStep
    LD A,[DE]
    OR A
    RET Z
    CP RowDrawing::COUNT
    JR NC,SkipRowByte
    INC DE
    PUSH DE
    DEC A
    RLCA
    LD B,0
    LD C,A
    LD HL,RowDrawingRoutines
    ADD HL,BC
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

;; The routines of the <RowDrawing> operations from <RowDrawing::LINE> on. Each has the color in A and the address after
;; it in DE.
RowDrawingRoutines:
    .word RunRowLine, SkipRowByte, RunRowBoxes, RunRowColor
    .word RunRowFill, RunRowText, RunRowDimText

;; Does <RowDrawing::LINE>.
.proc RunRowLine
    EX DE,HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    PUSH HL
    CALL DrawRowLine
    POP DE
    JP SkipRowByte
.endproc

;; Does <RowDrawing::BOXES>.
.proc RunRowBoxes
    EX DE,HL
    CALL ReadPoints

    ; DE = the count and the step, and then they go to HL and the sizes to DE.
    PUSH DE
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    EX [SP],HL
    EX DE,HL
    CALL DrawRowBoxes
    POP DE
    JR SkipRowByte
.endproc

;; Does <RowDrawing::COLOR>.
.proc RunRowColor
    EX DE,HL
    CALL ReadPoints
    PUSH HL
    CALL ColorRowBox
    POP DE
    JR SkipRowByte
.endproc

;; Does <RowDrawing::FILL>.
.proc RunRowFill
    EX DE,HL
    CALL ReadPoints
    PUSH HL
    CALL FillRowBox
    POP DE
    JR SkipRowByte
.endproc

;; Does <RowDrawing::DIM_TEXT>.
.proc RunRowDimText
    PUSH HL
    LD HL,Dimmed
    BIT 0,[HL]
    JR Z,GotColor
    LD A,$40                            ; blue
    GotColor:
    POP HL
.endproc

;; Does <RowDrawing::TEXT>.
.proc RunRowText
    LD C,6
    EX DE,HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL DrawRowText
    EX DE,HL
    JR SkipRowByte::CheckNext
.endproc

;; Goes on after the last byte read. It is also the routine of <RowDrawing::NOTHING>.
.proc SkipRowByte
    INC DE
    CheckNext:
    LD A,[DE]
    OR A
    RET Z
    CP RowDrawing::LINK
    RET
.endproc

;; Draws a line of a screen in <PatternBuffer>.
;; In: DE = its drawing program; RowPointer = its <Row>, which says if it is dimmed
.proc DrawRow
    XOR A
    LD [Dimmed],A
    CALL CheckDimmed
    JR NC,NextStep
    LD A,1
    LD [Dimmed],A
    NextStep:
    CALL RunRowStep
    JR NZ,NextStep
    CP RowDrawing::LINK
    JR NZ,Done

    ; Go on with the linked program.
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    JR NextStep
    Done:
    LD HL,Dimmed
    LD [HL],0
    RET
.endproc

;; Checks if a line of the settings has no effect now, so that it is dimmed.
;; In: RowPointer = the <Row>
;; Out: carry = set if it is dimmed
.proc CheckDimmed
    PUSH IX
    LD IX,[RowPointer]
    BIT ROW_DUAL_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckDual
    BIT ROW_SECOND_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckSecond
    BIT ROW_OWN_CLOCK_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckOwnClock
    BIT ROW_SINGLE_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckSingle
    BIT ROW_THIRD_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckThird
    BIT ROW_FOURTH_BIT,[IX+Row::FLAGS]
    CALL NZ,CheckFourth
    OR A
    Return:
    POP IX
    RET
.endproc

;; Checks <ROW_DUAL>. This and the next five go to <DimRow>, which doesn't return to <CheckDimmed>, if the line is
;; dimmed.
.proc CheckDual
    LD A,[Settings+Setting::PLAY_MODE]
    CP 2
    JR NZ,DimRow
    RET
.endproc

;; Checks <ROW_SECOND>.
.proc CheckSecond
    LD A,[Settings+Setting::PLAY_MODE]
    AND A
    JR NZ,Return
    LD A,[Settings+Setting::POLY_MIDI+1]
    CP NO_CHANNEL
    JR Z,DimRow
    Return:
    RET
.endproc

;; Checks <ROW_OWN_CLOCK>.
.proc CheckOwnClock
    LD A,[Settings+Setting::CLOCK]
    CP 1
    JR Z,DimRow
    RET
.endproc

;; Checks <ROW_SINGLE>.
.proc CheckSingle
    LD A,[Settings+Setting::PLAY_MODE]
    AND A
    JR NZ,DimRow
    RET
.endproc

;; Checks <ROW_THIRD>.
.proc CheckThird
    LD A,[Settings+Setting::POLY_MIDI+2]
    CP NO_CHANNEL
    JR Z,DimRow
    RET
.endproc

;; Checks <ROW_FOURTH>.
.proc CheckFourth
    LD A,[Settings+Setting::POLY_MIDI+3]
    CP NO_CHANNEL
    JR Z,DimRow
    RET
.endproc

;; Ends <CheckDimmed> for a line that is dimmed.
.proc DimRow
    SCF
    POP IX                              ; drops the return address of the check
    JR CheckDimmed::Return
.endproc

;; Moves on to the line that a scroll brings on the screen.
;; In: carry = set for the one before the first shown, clear for the one after the last
;; Out: carry = set if there is none; otherwise DE = the line's drawing program and RowPointer = its <Row>
.proc StepRows
    JR C,Before

    ; The next line: both ends go on by 1. They start at -1 for an empty screen.
    LD A,[LastShown]
    CALL CheckNextRow
    RET C
    LD [LastShown],A
    LD B,A
    LD A,[FirstShown]
    CALL CheckNextRow
    LD [FirstShown],A
    LD A,B
    JR GotRow
    Before:
    LD A,[FirstShown]
    SUB 1
    RET C
    LD [FirstShown],A
    LD HL,LastShown
    DEC [HL]
    GotRow:
    CALL FindRow
    PUSH IX
    LD IX,[RowPointer]
    LD E,[IX+Row::TEXT]
    LD D,[IX+Row::TEXT+1]
    POP IX
    OR A
    RET
.endproc

;; Checks if there is a line after one.
;; In: A = the line
;; Out: A = the next line; carry = set if there is none
;; Keeps: BC, DE, HL
.proc CheckNextRow
    INC A
    PUSH BC
    LD B,A
    LD A,[LastRow]
    CP B
    LD A,B
    POP BC
    RET
.endproc
