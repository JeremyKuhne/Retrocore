; retrocore: style=strict

;; Drawing points, lines, boxes and characters on the screen.
;;
;; Places are in points: Y from the top, 0 to <LAST_Y>, and X from the left, 0 to <LAST_X>. A color has the points' in
;; its high half and the background's in its low half. One that has only the points' leaves the background as it is.

;; Finds the place of a point.
;; In: B = its Y; C = its X
;; Out: D, E = the line and the column of its place; B, C = its row and its column there, 0 to 7
;; Keeps: AF, HL
.proc FindPlace
    PUSH AF
    PUSH HL
    LD A,8
    LD L,C
    CALL Divide
    PUSH HL
    LD A,8
    LD L,B
    CALL Divide
    LD B,H
    LD D,L
    POP HL
    LD C,H
    LD E,L
    POP HL
    POP AF
    RET
.endproc

;; Finds how far one point is from another, for <Width>, <Height> and their signs.
;; In: B, C = the first point's Y and X; D, E = the second's
;; Keeps: BC, DE, HL
.proc FindDistance
    PUSH HL
    LD A,D
    SUB B
    LD L,0
    JR NC,GotHeight
    NEG
    INC L
    GotHeight:
    LD H,A
    LD [VerticalSign],HL
    LD A,E
    SUB C
    LD L,0
    JR NC,GotWidth
    NEG
    INC L
    GotWidth:
    LD H,A
    LD [HorizontalSign],HL
    POP HL
    RET
.endproc

;; Checks if a point is on the screen.
;; In: B, C = its Y and X; H, L = the largest Y and X
;; Out: carry = set if it isn't
;; Keeps: A, BC, DE, HL
.proc CheckPoint
    PUSH DE
    LD D,A
    LD A,H
    CP B
    JR C,Return
    LD A,L
    CP C
    Return:
    LD A,D
    POP DE
    RET
.endproc

;; Finds the 8 bytes of a place's pattern or colors.
;; In: D, E = the line and the column; HL = <VIDEO_PATTERNS> or <VIDEO_COLORS>
;; Out: HL = their address in video RAM
;; Keeps: AF, BC, DE
.proc FindCell
    PUSH AF
    PUSH DE
    LD A,D
    AND $F8
    ADD A,H
    LD H,A
    PUSH HL
    CALL FindName
    CALL ReadVideoByte
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    POP DE
    ADD HL,DE
    POP DE
    POP AF
    RET
.endproc

;; Finds the bytes of a point's pattern and colors.
;; In: B, C = its Y and X
;; Out: HL = the address of the colors' in video RAM; DE = that of the pattern's; B, C = the point's row and column in
;;   its place
;; Keeps: A
.proc FindPoint
    CALL FindPlace
    PUSH BC
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    LD C,B
    LD B,0
    ADD HL,BC
    POP BC
.endproc

;; Finds the bytes of a place's colors.
;; In: B = the row; D, E = the line and the column
;; Out: HL = the address in video RAM; DE = what HL was
;; Keeps: A, BC
.proc FindColorAddress
    PUSH HL
    LD HL,VIDEO_COLORS
    CALL FindCell
    LD D,0
    LD E,B
    ADD HL,DE
    POP DE
    RET
.endproc

;; Finds a place's name.
;; In: D, E = the line and the column
;; Out: HL = its address in video RAM
;; Keeps: BC, DE
.proc FindName
    LD HL,VIDEO_NAMES
    PUSH DE
    PUSH DE

    ; DE = 32 times the line.
    LD E,0
    OR A
    RR D
    RR E
    RR D
    RR E
    RR D
    RR E
    ADD HL,DE
    POP DE
    LD D,0
    ADD HL,DE
    POP DE
    RET
.endproc

; retrocore: ignore=keeps:A -- the OR A leaves it as it is
;; Finds the colors of a pattern.
;; In: HL = an address in <VIDEO_PATTERNS>
;; Out: HL = the same in <VIDEO_COLORS>
;; Keeps: A, BC, DE
.proc FindColors
    PUSH DE
    LD DE,VIDEO_PATTERNS
    OR A
    SBC HL,DE
    LD DE,VIDEO_COLORS
    ADD HL,DE
    POP DE
    RET
.endproc

;; Reads a character's points to <ShapeBuffer>.
;; In: A = the character
;; Keeps: BC, DE, HL
.proc ReadCharacter
    PUSH BC
    PUSH DE
    PUSH HL
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,VIDEO_FONT
    ADD HL,DE
    LD DE,[ShapeBuffer]
    CALL ReadVideoCell
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Changes the colors of rows of points in memory to those of <DrawingColor>. If that has both halves, both change.
;; In: HL = the first; A = how far apart they are; B = how many; carry = set for the background's color, clear for the
;;   points'
;; Keeps: BC, DE, HL
.proc ColorBytes
    PUSH BC
    PUSH DE
    PUSH HL
    LD E,A
    LD D,%1111                          ; the bits that stay
    JR NC,GotMask
    LD D,%11110000
    GotMask:
    LD A,[DrawingColor]
    LD C,A
    AND D
    JR Z,NextByte
    LD D,0
    NextByte:
    LD A,[HL]
    AND D
    OR C
    LD [HL],A
    PUSH DE
    LD D,0
    ADD HL,DE
    POP DE
    DJNZ NextByte
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Sets points in a row that is in memory.
;; In: HL = the first byte; A = how far apart the bytes are; B = how many there are; C = the first point in the first
;;   byte, 0 to 7; E = the last point in the last
;; Keeps: HL
.proc DrawInBytes
    PUSH HL
    PUSH DE
    LD D,E                              ; the last point
    LD E,A
    DEC B                               ; one byte
    JR Z,OneByte
    LD A,C                              ; zero = set if the whole first byte is drawn
    OR C
    LD A,$FF
    JR Z,StoreFirst
    PUSH BC
    LD B,C
    NextShift:
    SRL A
    DJNZ NextShift
    POP BC
    OR [HL]
    StoreFirst:
    LD [HL],A
    PUSH DE
    LD D,0
    ADD HL,DE
    POP DE
    DEC B
    JR Z,LastByte
    LD A,$FF
    NextByte:
    LD [HL],A
    PUSH DE
    LD D,0
    ADD HL,DE
    POP DE
    DJNZ NextByte
    LastByte:
    XOR A
    LD B,D
    INC B
    NextPoint:
    SCF
    RRA
    DJNZ NextPoint
    JR StoreLast
    OneByte:
    LD A,C
    OR A
    LD A,$FF
    JR Z,GotStart
    LD B,C
    NextShiftOfOne:
    SRL A
    DJNZ NextShiftOfOne
    GotStart:
    LD C,A
    XOR A
    LD B,D
    INC B
    NextPointOfOne:
    SCF
    RRA
    DJNZ NextPointOfOne
    AND C
    StoreLast:
    OR [HL]
    LD [HL],A
    POP DE
    POP HL
    RET
.endproc

;; Reads two points of a drawing program.
;; In: HL = its address
;; Out: C, B = the first's X and Y; E, D = the second's; HL = the address of the last byte read
;; Keeps: AF
.proc ReadPoints
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

;; Draws a line to the right.
;; In: A = the color; B = its Y; C = the first X; E = the last
;; Keeps: AF, HL
.proc DrawLineRight
    PUSH AF
    PUSH HL
    LD [DrawingColor],A
    LD HL,LAST_Y<<8|LAST_X
    CALL CheckPoint
    JP C,Return
    PUSH BC
    LD C,E
    CALL CheckPoint
    POP BC
    JP C,Return

    ; Find the first byte, and how many the line has.
    LD A,E
    SUB C
    CALL FindPoint
    PUSH DE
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
    LD B,D
    LD DE,[PatternBuffer]               ; the row of points in <PatternBuffer>
    CALL ReadVideoLine
    LD A,1                              ; one byte after the other
    OR A
    EX DE,HL
    CALL ColorBytes
    EX DE,HL
    CALL WriteVideoLine

    ; Set the points.
    POP DE
    POP BC
    POP HL
    PUSH HL
    PUSH DE
    LD B,D
    LD DE,[PatternBuffer]
    CALL ReadVideoLine
    POP DE
    LD HL,[PatternBuffer]
    LD A,1
    CALL DrawInBytes
    POP HL
    LD B,D
    LD DE,[PatternBuffer]
    CALL WriteVideoLine
    Return:
    POP HL
    POP AF
    RET
.endproc

;; Draws a line down.
;; In: A = the color; C = its X; B = the first Y; D = the last
;; Keeps: AF, HL
.proc DrawUpright
    PUSH AF
    PUSH HL
    LD [DrawingColor],A
    LD [DrawingX],BC
    LD HL,LAST_Y<<8|LAST_X
    CALL CheckPoint
    JR C,Return
    PUSH BC
    LD B,D
    CALL CheckPoint
    POP BC
    JR C,Return
    LD A,D
    SUB B
    INC A
    CALL FindPoint
    PUSH DE
    PUSH BC
    LD B,A                              ; the rows
    LD A,[DrawingY]
    LD C,A

    ; Change the colors, whose address is in HL. The pattern's is on the stack.
    LD DE,[PatternBuffer]
    PUSH HL
    CALL ReadVideoColumn
    LD A,1
    OR A
    EX DE,HL
    CALL ColorBytes
    EX DE,HL
    POP HL
    CALL WriteVideoColumn
    POP DE
    POP HL
    LD D,B
    LD B,E
    INC B
    XOR A
    SCF
    NextPoint:
    RRA
    DJNZ NextPoint
    LD B,D
    LD DE,[PatternBuffer]
    PUSH AF
    LD A,[DrawingY]
    LD C,A
    CALL ReadVideoColumn
    POP AF
    PUSH DE
    PUSH BC
    LD C,A
    NextRow:
    LD A,[DE]
    OR C
    LD [DE],A
    INC DE
    DJNZ NextRow
    POP BC
    POP DE
    CALL WriteVideoColumn
    Return:
    POP HL
    POP AF
    RET
.endproc

;; Draws a frame.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
.proc DrawFrame
    PUSH DE
    PUSH BC
    CALL DrawLineRight
    POP BC
    POP DE
    PUSH BC
    PUSH DE
    LD C,E
    CALL DrawUpright
    POP DE
    POP BC
    PUSH BC
    PUSH DE
    CALL DrawUpright
    POP DE
    POP BC
    LD B,D
    JP DrawLineRight
.endproc

;; Changes the background's color in a box, whose sides are at the edges of the places.
;; In: A = the color; B, C = one corner's Y and X; D, E = the opposite corner's; carry = set to clear the points too
;; Out: carry = set if it isn't on the screen
.proc ColorBox
    LD [DrawingColor],A
    PUSH AF
    LD [DrawingX],BC
    LD HL,LAST_Y<<8|LAST_X
    CALL CheckPoint
    JR C,OffScreen
    PUSH BC
    LD B,D
    LD C,E
    CALL CheckPoint
    POP BC
    JR C,OffScreen

    ; Find the top left corner.
    CALL FindDistance
    LD A,[VerticalSign]
    OR A
    JR NZ,UseBottom
    LD A,[HorizontalSign]
    OR A
    JR Z,GotCorner
    UseRight:
    LD C,E
    JR GotCorner
    UseBottom:
    LD B,D
    LD A,[HorizontalSign]
    OR A
    JR NZ,UseRight
    GotCorner:
    CALL FindPoint

    ; C = the rows of points, and B = the columns of places.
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
    PUSH DE
    PUSH BC
    CALL ColorColumns
    POP BC
    POP HL
    POP AF
    JR NC,Done
    CALL ClearColumns
    Done:
    OR A
    RET
    ;; The word on the stack is the color's, so this takes it off.
    OffScreen:
    POP DE
    RET
.endproc

;; Changes the background's color in columns of places.
;; In: HL = the first point's row in video RAM; B = the columns; C = the rows of points
.proc ColorColumns
    PUSH BC
    PUSH HL
    LD B,C
    LD A,[DrawingY]
    LD C,A
    LD DE,[PatternBuffer]
    CALL ReadVideoColumn
    LD A,1
    SCF
    EX DE,HL
    CALL ColorBytes
    EX DE,HL
    CALL WriteVideoColumn
    POP HL
    POP BC
    LD A,L
    ADD A,8
    LD L,A
    DJNZ ColorColumns
    RET
.endproc

;; Clears the points in columns of places.
;; In: HL = the first point's row in video RAM; B = the columns; C = the rows of points
.proc ClearColumns
    PUSH BC
    PUSH HL
    LD B,C
    LD A,[DrawingY]
    LD C,A
    LD DE,[PatternBuffer]
    CALL ReadVideoColumn
    PUSH BC
    PUSH DE
    XOR A
    NextRow:
    LD [DE],A
    INC DE
    DJNZ NextRow
    POP DE
    POP BC
    CALL WriteVideoColumn
    POP HL
    POP BC
    LD A,L
    ADD A,8
    LD L,A
    DJNZ ClearColumns
    RET
.endproc

;; Draws a filled box.
;; In: A = the color; B, C = its top and left side; D, E = its bottom and right side
.proc FillBox
    PUSH AF
    LD A,E
    SUB C
    JR C,NoWidth
    INC A
    LD E,A
    POP AF
    NextColumn:
    PUSH DE
    PUSH BC
    CALL DrawUpright
    POP BC
    POP DE
    INC C
    DEC E
    JR NZ,NextColumn
    RET
    NoWidth:
    POP AF
    RET
.endproc

;; Draws a character's points over what is there.
;; In: A = the color of the points; B, C = the top's Y and the left side's X; E = the character
;; Out: carry = set and nothing drawn from Y $B8 or X $F8 on
.proc DrawCharacter
    LD [DrawingColor],A
    LD HL,(LAST_Y-8)<<8|LAST_X-8
    CALL CheckPoint
    RET C
    PUSH BC
    LD A,E
    CALL ReadCharacter

    ; Read the colors of the four places that it can touch: in <TextBuffer> the left two, the upper first, and then
    ; the right two.
    CALL FindPlace
    PUSH BC
    PUSH DE
    LD HL,VIDEO_COLORS
    CALL FindCell
    PUSH HL
    PUSH BC
    LD DE,[TextBuffer]
    CALL ReadVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell
    DEC H
    LD BC,8
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell

    ; Change them, for one column of places if the character fits in it.
    POP BC
    LD HL,[TextBuffer]
    LD D,0
    LD E,B
    ADD HL,DE
    LD A,C
    OR C
    JR Z,GotColumns
    LD C,1                              ; two columns
    GotColumns:
    INC C
    NextColumn:
    LD B,8
    LD A,1
    OR A
    CALL ColorBytes
    DEC C
    JR Z,WriteColors
    PUSH BC
    LD BC,$10
    ADD HL,BC
    POP BC
    JR NextColumn
    WriteColors:
    POP HL
    LD DE,[TextBuffer]
    CALL WriteVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell
    DEC H
    LD BC,8
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell

    ; Read the points of the four places.
    POP DE
    POP BC
    LD HL,VIDEO_PATTERNS
    CALL FindCell
    PUSH HL
    PUSH BC
    LD DE,[TextBuffer]
    CALL ReadVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell
    DEC H
    LD BC,8
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL ReadVideoCell

    ; Set those of the character, shifted right by its column.
    POP BC
    LD HL,[TextBuffer]
    LD D,0
    LD E,B
    ADD HL,DE
    EX DE,HL
    LD HL,[ShapeBuffer]
    LD B,8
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
    LD BC,$10                           ; the place to the right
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
    POP HL
    LD DE,[TextBuffer]
    CALL WriteVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell
    DEC H
    LD BC,8
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell
    INC H
    EX DE,HL
    LD BC,8
    ADD HL,BC
    EX DE,HL
    CALL WriteVideoCell
    OR A
    POP BC
    LD A,[DrawingColor]
    RET
.endproc
