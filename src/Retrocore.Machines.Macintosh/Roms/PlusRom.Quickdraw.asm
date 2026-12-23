; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's setting up, its drawing ports and what the rest of it uses ($4082C6-$408AB5
;; and $4129FC-$4131EB)
;;
;; The Macintosh draws with QuickDraw: text, lines, shapes and images, in a <DrawingPort>, which says where the drawing
;; goes and how it is done. This has the traps for the cursor, for bits in memory, for random numbers and for ports, and
;; the routines that expand a pattern, draw one line of points, and use the ports' colors.
;;
;; A5 points to the address of the variable for the current port, the highest of <QuickDrawGlobals>, so a routine gets
;; the port by two loads. The Toolbox's calls take their parameters on the stack, the last one at 4(a7), and take them
;; off; a point is a long there, its line in the high word. *Inside Macintosh*, Volume III (INSIDEMAC3), lists them.

;; What the next seed of the random numbers is the rest of a division by: a prime.
RANDOM_RANGE = $7FFFFFFF

;; What a random number is multiplied by for the next one, 7 to the fifth.
RANDOM_FACTOR = $41A7

;; The bytes that <ExpandPattern> writes: 16 lines of 32 points.
EXPANDED_PATTERN_BYTES = 64

;; The bytes of <InitialArrow> and the patterns after it.
INITIAL_GLOBALS_BYTES = 108

;; The system error for no more memory.
;; Also: dsMemFullErr (INSIDEMAC3)
OUT_OF_MEMORY_ERROR = 25

;; A size of 1 by 1, or a scale of 1 in both directions, as a point.
ONE_BY_ONE = $00010001

;; A port's color for black.
;; Also: blackColor (INSIDEMAC3)
BLACK_COLOR = 33

;; A port's color for white.
;; Also: whiteColor (INSIDEMAC3)
WHITE_COLOR = 30

;; What <SelectMaskedRun> gives for each mode.
;; Parameters:
;;   entry = the routine's entry
.macro MaskedRun entry
    .byte MaskedRuns - entry
.endmacro

;; What <SelectRun> gives for each mode.
;; Parameters:
;;   entry = the routine's entry
.macro SolidRun entry
    .byte SolidRuns - entry
.endmacro

;; The frame of <ExpandPattern>: the pattern twice, so that eight bytes can be read from any line on.
.enum ExpandFrame
    PATTERN = -16
    LOCALS = -16
.endenum

;; Sets the cursor to the arrow and shows it: the trap for <InitCursor>.
;; In: a5 = where the address of <QuickDrawGlobals> is
.proc InitCursorTrap
    movea.l [a5],a0
    pea [QuickDrawGlobals::ARROW,a0]
    jsr [SetCursorTrap,pc]
    movea.l [InitCursorRoutine].w,a0
    jmp [a0]
.endproc

;; Sets the cursor's image: the trap for <SetCursorImage>.
;; In: 4(a7) = the cursor's address: its image and its mask, of 16 words each, and the point of it that is at the mouse
;; Out: a7 = after the address
.proc SetCursorTrap
    movea.l [4,a7],a0
    move.l [CURSOR_IMAGE_BYTES * 2,a0],-[a7]
    move.w #CURSOR_SIZE,-[a7]
    pea [a0]
    pea [CURSOR_IMAGE_BYTES,a0]
    movea.l [SetCursorRoutine].w,a0
    jsr [a0]
    move.l [a7]+,[a7]
    rts
.endproc

;; Hides the cursor: the trap for <HideCursor>.
.proc HideCursorTrap
    move.l [CursorRoutines].w,-[a7]
    rts
.endproc

;; Shows the cursor again after a <HideCursorTrap>: the trap for <ShowCursor>.
.proc ShowCursorTrap
    move.l [ShowCursorRoutine].w,-[a7]
    rts
.endproc

;; Hides the cursor if any of it is in a rectangle: the trap for <ShieldCursor>.
;; In: 4(a7) = the point of the drawing that is at the screen's top left, 8(a7) = the rectangle's address
;; Out: a7 = after the two
;; Keeps: d0-d7, a0-a6
.proc ShieldCursorTrap
    movem.l d0-d3/a0-a1,-[a7]
    movea.l [6 * 4 + 8,a7],a0
    movem.w [a0]+,d0-d3

    ; Gives the rectangle's sides from the screen's top left.
    lea [6 * 4 + 4,a7],a1
    sub.w [a1],d0
    sub.w [a1]+,d2
    sub.w [a1],d1
    sub.w [a1],d3
    move.w d1,-[a7]
    move.w d0,-[a7]
    move.w d3,-[a7]
    move.w d2,-[a7]
    movea.l [ShieldCursorRoutine].w,a0
    jsr [a0]
    movem.l [a7]+,d0-d3/a0-a1
    move.l [a7]+,[a7] ; the return address goes over the two
    move.l [a7]+,[a7]
    rts
.endproc

;; Hides the cursor until the mouse moves: the trap for <ObscureCursor>.
.proc ObscureCursorTrap
    movea.l [ObscureCursorRoutine].w,a0
    jmp [a0]
.endproc

;; Inverts a long: the BitNot trap.
;; In: 4(a7) = the long
;; Out: a7 = after the long, (a7) = the result
;; Keeps: d0-d7, a1-a6
.proc BitNot
    movea.l [a7]+,a0
    not.l [a7]
    move.l [a7]+,[a7]
    jmp [a0]
.endproc

;; Ands two longs: the BitAnd trap.
;; In: 4(a7) = one, 8(a7) = the other
;; Out: a7 = after the two, (a7) = the result
;; Keeps: d1-d7, a1-a6
.proc BitAnd
    movea.l [a7]+,a0
    move.l [a7]+,d0
    and.l [a7]+,d0
    bra BitShift::Return
.endproc

;; Takes the exclusive or of two longs: the BitXor trap.
;; In: 4(a7) = one, 8(a7) = the other
;; Out: a7 = after the two, (a7) = the result
;; Keeps: d2-d7, a1-a6
.proc BitXor
    movea.l [a7]+,a0
    move.l [a7]+,d0
    move.l [a7]+,d1
    eor.l d1,d0
    bra BitShift::Return
.endproc

;; Ors two longs: the BitOr trap.
;; In: 4(a7) = one, 8(a7) = the other
;; Out: a7 = after the two, (a7) = the result
;; Keeps: d1-d7, a1-a6
.proc BitOr
    movea.l [a7]+,a0
    move.l [a7]+,d0
    or.l [a7]+,d0
    bra BitShift::Return
.endproc

;; Shifts a long: the BitShift trap.
;; In: 4(a7) = how far to the left, or if negative to the right, a word, 6(a7) = the long
;; Out: a7 = after the two, (a7) = the result, with zeros shifted in
;; Keeps: d2-d7, a1-a6
.proc BitShift
    movea.l [a7]+,a0
    move.w [a7]+,d1
    bpl Left
    neg.w d1
    move.l [a7]+,d0
    lsr.l d1,d0
    bra Return
    Left:
    move.l [a7]+,d0
    lsl.l d1,d0
    Return:
    move.l d0,[a7]
    jmp [a0]
.endproc

;; Tests a bit in memory: the BitTst trap. The bits are numbered from the first byte's highest one on.
;; In: 4(a7) = the bit's number, a long, 8(a7) = the first byte's address
;; Out: a7 = after the two, (a7) = 1 if the bit is set, or 0, a byte
;; Keeps: d2-d7, a2-a6
.proc BitTst
    bsr TakeBitNumber
    movea.l [a7]+,a1
    btst d0,[0,a1,d1.l]
    sne [a7]
    neg.b [a7]
    jmp [a0]
.endproc

;; Sets a bit in memory: the BitSet trap.
;; In: 4(a7) = the bit's number, a long, 8(a7) = the first byte's address
;; Out: a7 = after the two
;; Keeps: d2-d7, a2-a6
.proc BitSet
    bsr TakeBitNumber
    movea.l [a7]+,a1
    bset d0,[0,a1,d1.l]
    jmp [a0]
.endproc

;; Clears a bit in memory: the BitClr trap.
;; In: 4(a7) = the bit's number, a long, 8(a7) = the first byte's address
;; Out: a7 = after the two
;; Keeps: d2-d7, a2-a6
.proc BitClr
    bsr TakeBitNumber
    movea.l [a7]+,a1
    bclr d0,[0,a1,d1.l]
    jmp [a0]
.endproc

;; Takes a bit's number from the stack, for <BitTst> and the two after it.
;; In: 4(a7) = the caller's own return address, 8(a7) = the bit's number, a long
;; Out: d0 = the bit in its byte, counted from the lowest, modulo 8, d1 = which byte it is in, a0 = the caller's own
;;   return address, a7 = after the bit's number
;; Keeps: d2-d7, a2-a6
.proc TakeBitNumber
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.l [a7]+,d1
    move.w d1,d0
    asr.l #3,d1
    not.w d0
    jmp [a1]
.endproc

;; Gives a random number and works out the next: the Random trap. The seed is multiplied by <RANDOM_FACTOR> and divided
;; by <RANDOM_RANGE>, and the rest is the next seed.
;; Out: (a7) = the number, a word from -32767 to 32767 that the caller has made room for
;; Also: Random (INSIDEMAC3)
;; Keeps: d3-d7, a1-a7
.proc RandomNumber
    movea.l [a5],a0
    move.w #RANDOM_FACTOR,d0
    move.w d0,d2
    mulu [QuickDrawGlobals::RANDOM_SEED + 2,a0],d0

    ; D0 is the low product and D2 the high one, with what the low one carries.
    move.l d0,d1
    clr.w d1
    swap d1
    mulu [QuickDrawGlobals::RANDOM_SEED,a0],d2
    add.l d1,d2

    ; The range is one less than 2 to the 31st, so the rest is the product's low 31 bits plus those above them, less the
    ; range if that is as much or more.
    move.l d2,d1
    add.l d1,d1
    clr.w d1
    swap d1
    andi.l #$FFFF,d0
    subi.l #RANDOM_RANGE,d0
    andi.l #$7FFF,d2
    swap d2
    add.l d1,d2
    add.l d2,d0
    bpl NextSeed
    addi.l #RANDOM_RANGE,d0
    NextSeed:
    move.l d0,[QuickDrawGlobals::RANDOM_SEED,a0]

    ; The number is the seed's low word, with 0 for -32768.
    cmpi.w #$8000,d0
    bne InRange
    clr.w d0
    InRange:
    move.w d0,[4,a7]
    rts
.endproc

;; Sets the color to draw in: the ForeColor trap.
;; In: 4(a7) = the color, a long
;; Out: a7 = after the color
;; Keeps: d1-d7, a2-a6
.proc ForeColor
    moveq #DrawingPort::FORE_COLOR,d0
    bra SetPortLong
.endproc

;; Sets the background's color: the BackColor trap. Goes on into <SetPortLong>.
;; In: 4(a7) = the color, a long
;; Out: a7 = after the color
;; Keeps: d1-d7, a2-a6
.proc BackColor
    moveq #DrawingPort::BACK_COLOR,d0
.endproc

;; Sets a long of the current port.
;; In: d0 = the field, one of <DrawingPort>, a word, 4(a7) = the long
;; Out: a7 = after the long
;; Keeps: d0-d7, a2-a6
SetPortLong:
    movea.l [a7]+,a1
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [a7]+,[0,a0,d0.w]
    jmp [a1]

;; Sets which of a device's planes the port's image is: the ColorBit trap. Goes on into <SetPortWord>.
;; In: 4(a7) = the plane, a word
;; Out: a7 = after the plane
;; Keeps: d1-d7, a2-a6
.proc ColorBit
    moveq #DrawingPort::COLOR_PLANE,d0
.endproc

;; Sets a word of the current port.
;; In: d0 = the field, one of <DrawingPort>, a word, 4(a7) = the word
;; Out: a7 = after the word
;; Keeps: d0-d7, a2-a6
SetPortWord:
    movea.l [a7]+,a1
    movea.l [a5],a0
    movea.l [a0],a0
    move.w [a7]+,[0,a0,d0.w]
    jmp [a1]

;; Gets the masks for the points of a word: the GetMaskTable trap.
;; Out: a0 = <BitsBefore>'s address, which <BitsFrom> and <BitsAt> follow
;; Keeps: d0-d7, a1-a7
.proc GetMaskTable
    lea [BitsBefore,pc],a0
    rts
.endproc

;; Gets a mask of a column of a word and all to its right.
;; In: d0 = the column, whose low 4 bits count
;; Out: d0 = the mask, a word
;; Keeps: d1-d7, a0-a7
.proc MaskFrom
    andi.w #15,d0
    add.w d0,d0
    move.w [BitsFrom,pc,d0.w],d0
    rts
.endproc

;; Gets a mask of the columns of a word to the left of one.
;; In: d0 = the column, whose low 4 bits count
;; Out: d0 = the mask, a word
;; Keeps: d1-d7, a0-a7
.proc MaskBefore
    andi.w #15,d0
    add.w d0,d0
    move.w [BitsBefore,pc,d0.w],d0
    rts
.endproc

;; Gets a mask of one column of a word. Nothing calls it.
;; In: d0 = the column, whose low 4 bits count
;; Out: d0 = the mask, a word
;; Keeps: d1-d7, a0-a7
.proc MaskAt
    andi.w #15,d0
    add.w d0,d0
    move.w [BitsAt,pc,d0.w],d0
    rts
.endproc

;; For each column of a word, a mask of those to its left.
BitsBefore:
    .dbyt $0000, $8000, $C000, $E000, $F000, $F800, $FC00, $FE00
    .dbyt $FF00, $FF80, $FFC0, $FFE0, $FFF0, $FFF8, $FFFC, $FFFE

;; For each column of a word, a mask of it and all to its right.
BitsFrom:
    .dbyt $FFFF, $7FFF, $3FFF, $1FFF, $0FFF, $07FF, $03FF, $01FF
    .dbyt $00FF, $007F, $003F, $001F, $000F, $0007, $0003, $0001

;; For each column of a word, a mask of it alone.
BitsAt:
    .dbyt $8000, $4000, $2000, $1000, $0800, $0400, $0200, $0100
    .dbyt $0080, $0040, $0020, $0010, $0008, $0004, $0002, $0001

;; Expands a pattern to 16 lines of 32 points, turned so that a line's low 4 bits tell which of them is for it.
;;
;; With <DrawingPort::PATTERN_STRETCH> at 2 or -2, each line and column of the pattern makes two.
;; In: d2 = the left edge of the image to draw in, in the drawing's columns, a word, d7 = -1 to invert the pattern or 0,
;; a byte, a0 = the pattern, a1 = where to write the lines, <EXPANDED_PATTERN_BYTES> bytes, a5 = where the address of
;; <QuickDrawGlobals> is
;; Out: a1 = after the first 32 bytes for a pattern that isn't stretched, or after all
;; Keeps: d3-d7, a2-a6
.proc ExpandPattern
    link a6,#ExpandFrame::LOCALS
    move.l a4,-[a7]
    movea.l [a5],a4

    ; Starts from another line of the pattern if the patterns' origin isn't at a multiple of 8 lines.
    moveq #7,d0
    and.w [QuickDrawGlobals::PATTERN_ORIGIN,a4],d0
    beq OriginDone
    move.l [a0],[ExpandFrame::PATTERN,a6]
    move.l [a0]+,[ExpandFrame::PATTERN + 8,a6]
    move.l [a0],[ExpandFrame::PATTERN + 4,a6]
    move.l [a0],[ExpandFrame::PATTERN + 12,a6]
    lea [ExpandFrame::PATTERN,a6],a0
    adda.w d0,a0

    ; How far to turn each line to the left.
    OriginDone:
    add.w [QuickDrawGlobals::PATTERN_ORIGIN + Point::ACROSS,a4],d2
    moveq #7,d1
    and.w d1,d2

    ; D1 counts the pattern's 8 lines.
    movea.l [a4],a4
    move.w [DrawingPort::PATTERN_STRETCH,a4],d0
    cmpi.w #2,d0
    beq Double
    cmpi.w #-2,d0
    beq Sparse

    ; The line four times, for its own place and for the one 8 lines on.
    NextLine:
    move.b [a0]+,d0
    eor.b d7,d0
    rol.b d2,d0
    move.b d0,[a1]+
    move.b d0,[a1]+
    move.w [-2,a1],[a1]+
    move.l [-4,a1],[8 * 4 - 4,a1]
    dbf d1,NextLine
    bra Done

    ; Each point twice across, and each line twice.
    Double:
    clr.w d0
    NextDoubleLine:
    move.b [a0]+,d0
    eor.b d7,d0
    rol.b d2,d0
    move.b d0,-[a7]
    lsr.b #4,d0
    move.b [DoubledBits,pc,d0.w],[a1]+
    moveq #$F,d0
    and.b [a7]+,d0
    move.b [DoubledBits,pc,d0.w],[a1]+
    move.w [-2,a1],[a1]+
    move.l [-4,a1],[a1]+
    dbf d1,NextDoubleLine
    bra Done

    ; Each point and a white one, and a white line after each line.
    Sparse:
    clr.w d0
    NextSparseLine:
    move.b [a0]+,d0
    eor.b d7,d0
    rol.b d2,d0
    move.b d0,-[a7]
    lsr.b #4,d0
    move.b [SparseBits,pc,d0.w],[a1]+
    moveq #$F,d0
    and.b [a7]+,d0
    move.b [SparseBits,pc,d0.w],[a1]+
    move.w [-2,a1],[a1]+
    clr.l [a1]+
    dbf d1,NextSparseLine
    Done:
    movea.l [a7]+,a4
    unlk a6
    rts
.endproc

;; For each four points, the byte with each of them twice.
DoubledBits:
    .byte $00, $03, $0C, $0F, $30, $33, $3C, $3F, $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF

;; For each four points, the byte with each of them after a white one.
SparseBits:
    .byte $00, $01, $04, $05, $10, $11, $14, $15, $40, $41, $44, $45, $50, $51, $54, $55

;; Changes a pattern's mode for the port's colors: the image is one of a device's planes, and has only that plane's bit
;; of the two colors. A set bit is black. Does nothing without a port, for an odd address of one, or if
;; <DrawingPort::COLOR_PLANE> is negative.
;; In: 4(a7) = the pattern's address, 8(a7) = the mode, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: (a7) = the pattern to draw with instead, 4(a7) = the mode for it
;; Keeps: d0-d7, a0-a7
.proc ColorPattern
    movem.l d0-d3/a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l a0,d0
    beq Done
    btst #0,d0
    bne Done
    move.w [DrawingPort::COLOR_PLANE,a0],d2
    bmi Done
    move.w [5 * 4 + 8,a7],d3
    moveq #3,d0
    and.w d3,d0
    beq Copy
    cmpi.w #Mode::XOR,d0
    beq Done
    bgt Whiten

    ; Black points: with a white color they whiten instead.
    move.l [DrawingPort::FORE_COLOR,a0],d1
    TestColor:
    btst d2,d1
    bne Done
    eori.w #Mode::OR ^ Mode::CLEAR,d3
    bra SetMode

    ; White points: with a black background they blacken instead.
    Whiten:
    move.l [DrawingPort::BACK_COLOR,a0],d1
    not.l d1
    bra TestColor
    Copy:
    move.l [DrawingPort::FORE_COLOR,a0],d0
    move.l [DrawingPort::BACK_COLOR,a0],d1
    btst d2,d0
    beq WhiteOnto
    btst d2,d1
    beq Done

    ; Both colors black: draws black.
    moveq #Mode::PATTERN,d3
    Solid:
    movea.l [a5],a0
    lea [QuickDrawGlobals::BLACK,a0],a0
    move.l a0,[5 * 4 + 4,a7]
    bra SetMode
    WhiteOnto:
    btst d2,d1
    bne Invert

    ; Both colors white: draws black inverted.
    moveq #Mode::PATTERN + Mode::NOT,d3
    bra Solid

    ; White on black: inverts the drawing.
    Invert:
    eori.w #Mode::NOT,d3
    SetMode:
    move.w d3,[5 * 4 + 8,a7]
    Done:
    movem.l [a7]+,d0-d3/a0
    rts
.endproc

;; Gets a point of the current port's image: the GetPixel trap. It doesn't look if the point is in the image.
;; In: 4(a7) = the point's line, a word, 6(a7) = its column, a word
;; Out: a7 = after the two, (a7) = 1 if it is black, or 0, a byte
;; Keeps: d3-d7, a2-a6
.proc GetPixel
    jsr [HideCursorTrap,pc]
    move.l [a7]+,d2
    movea.l [a5],a1
    movea.l [a1],a1
    move.w [a7]+,d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a1],d0
    move.w [a7]+,d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a1],d1
    mulu [DrawingPort::BITS + BitMap::ROW_BYTES,a1],d0

    ; Its line's first byte and then its own.
    movea.l [DrawingPort::BITS,a1],a1
    adda.l d0,a1
    move.w d1,d0
    not.w d0
    lsr.w #3,d1
    btst d0,[0,a1,d1.w]
    sne [a7]
    neg.b [a7]
    move.l d2,-[a7]
    jmp [ShowCursorTrap,pc]
.endproc

;; Writes bytes that a string has in hexadecimal: the StuffHex trap.
;; In: 4(a7) = the string's address, whose odd last digit is left out, 8(a7) = where to write
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc StuffHex
    movea.l [4,a7],a0
    movea.l [8,a7],a1
    move.l [a7],[8,a7]
    addq.w #8,a7
    move.b [a0]+,d2
    andi.w #$FE,d2
    beq Done
    NextByte:
    bsr HexDigit
    move.b d0,d1
    bsr HexDigit
    lsl.b #4,d1
    add.b d0,d1
    move.b d1,[a1]+
    subq.w #2,d2
    bne NextByte
    Done:
    rts
.endproc

;; Gets a hexadecimal digit's value. It doesn't look if the character is a digit.
;; In: a0 = the digit's address
;; Out: d0 = its value, a byte, a0 = after it
;; Keeps: d1-d7, a1-a7
.proc HexDigit
    move.b [a0]+,d0
    cmpi.b #'9',d0
    ble IsDigit
    addi.b #9,d0
    IsDigit:
    andi.b #$F,d0
    rts
.endproc

;; Inverts some points of a line.
;; In: d3 = the first point's column, a word, d4 = the column after the last, a word that is more, a0 = the first byte
;;   of the line, at column 0
;; Out: a0 = the word of the column after the last
;; Keeps: d2, d7, a1-a7
.proc InvertColumns
    move.l a0,d1
    lea [BitsBefore,pc],a0

    ; D5 is a mask of the points in the first word, and D6 of those in the last, which can be none.
    moveq #15,d0
    move.w d3,d5
    and.w d0,d5
    add.w d5,d5
    move.w [0,a0,d5.w],d5
    not.w d5
    move.w d4,d6
    and.w d0,d6
    add.w d6,d6
    move.w [0,a0,d6.w],d6
    movea.l d1,a0
    asr.w #4,d3
    adda.w d3,a0
    adda.w d3,a0
    asr.w #4,d4
    sub.w d3,d4
    bgt MoreWords

    ; All in one word.
    and.w d5,d6
    eor.w d6,[a0]
    rts
    MoreWords:
    eor.w d5,[a0]+
    bra CountWords
    NextLong:
    not.l [a0]+
    CountWords:
    subq.w #2,d4
    bgt NextLong
    blt LastWord
    not.w [a0]+
    LastWord:
    eor.w d6,[a0]
    rts
.endproc

;; Draws one line of a shape: the points from one column to before another, no more than a rectangle allows.
;; In: d1 = the first column, d2 = the column after the last, d6 = the pattern's line, a word twice, for a routine of
;; <SelectMaskedRun>'s, a0 = <BitsBefore>, a1 = the image's line, at column 0, a2 = the line of the mask there, for a
;; routine of <SelectMaskedRun>'s, a3 = the rectangle, a4 = the routine that <SelectMaskedRun> or <SelectRun> gave
;; Keeps: d4-d7, a3-a7
.proc DrawRun
    cmp.w [Rectangle::LEFT,a3],d1
    bge LeftDone
    move.w [Rectangle::LEFT,a3],d1
    LeftDone:
    cmp.w [Rectangle::RIGHT,a3],d2
    ble RightDone
    move.w [Rectangle::RIGHT,a3],d2
    RightDone:
    cmp.w d2,d1
    bge Done

    ; D1 is a mask of the points in the first word, D3 of those in the last, and D2 how many words are between the two,
    ; plus 1. The routine starts with D2's flags.
    moveq #15,d3
    move.w d1,d0
    and.w d3,d1
    add.w d1,d1
    move.w [BitsFrom - BitsBefore,a0,d1.w],d1
    and.w d2,d3
    add.w d3,d3
    move.w [0,a0,d3.w],d3
    asr.w #4,d2
    asr.w #4,d0
    sub.w d0,d2
    add.w d0,d0
    adda.w d0,a1
    adda.w d0,a2
    tst.w d2
    jmp [a4]
    Done:
    rts
.endproc

;; Draws a line of a pattern over the image, where a mask allows it, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, d6 = the pattern, a
;;   word, a1 = the image, a2 = the mask, zero and negative = d2's
;; Keeps: d3-d7, a0, a3-a7
.proc CopyMaskedRun
    LastWord:
    and.w d3,d1
    NextWord:
    move.w d6,d0
    and.w [a2]+,d1
    and.w d1,d0
    not.w d1
    and.w [a1],d1
    or.w d0,d1
    move.w d1,[a1]+
    moveq #-1,d1
    subq.w #1,d2
    Start:
    bgt NextWord
    beq LastWord
    rts
.endproc

;; Blackens a line of the image where a pattern is black and a mask allows it, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, d6 = the pattern, a
;;   word, a1 = the image, a2 = the mask, zero and negative = d2's
;; Keeps: d0, d3-d7, a0, a3-a7
.proc OrMaskedRun
    LastWord:
    and.w d3,d1
    NextWord:
    and.w d6,d1
    and.w [a2]+,d1
    or.w d1,[a1]+
    moveq #-1,d1
    subq.w #1,d2
    Start:
    bgt NextWord
    beq LastWord
    rts
.endproc

;; Inverts a line of the image where a pattern is black and a mask allows it, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, d6 = the pattern, a
;;   word, a1 = the image, a2 = the mask, zero and negative = d2's
;; Keeps: d0, d3-d7, a0, a3-a7
.proc XorMaskedRun
    LastWord:
    and.w d3,d1
    NextWord:
    and.w d6,d1
    and.w [a2]+,d1
    eor.w d1,[a1]+
    moveq #-1,d1
    subq.w #1,d2
    Start:
    bgt NextWord
    beq LastWord
    rts
.endproc

;; Whitens a line of the image where a pattern is black and a mask allows it, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, d6 = the pattern, a
;;   word, a1 = the image, a2 = the mask, zero and negative = d2's
;; Keeps: d0, d3-d7, a0, a3-a7
.proc ClearMaskedRun
    LastWord:
    and.w d3,d1
    NextWord:
    and.w d6,d1
    and.w [a2]+,d1
    not.w d1
    and.w d1,[a1]+
    moveq #-1,d1
    subq.w #1,d2
    Start:
    bgt NextWord
    beq LastWord
    rts
.endproc

;; Gets the routine that draws a line of a pattern through a mask, for <DrawRun>.
;; In: d2 = the mode, whose low 2 bits count, a word
;; Out: a4 = the routine
;; Keeps: d0-d1, d3-d7, a0-a3, a5-a7
.proc SelectMaskedRun
    andi.w #3,d2
    lea [MaskedRuns,pc],a4
    move.b [0,a4,d2.w],d2
    suba.w d2,a4
    rts
.endproc

;; How far <SelectMaskedRun>'s routines are before here, by the mode.
MaskedRuns:
    MaskedRun CopyMaskedRun::Start
    MaskedRun OrMaskedRun::Start
    MaskedRun XorMaskedRun::Start
    MaskedRun ClearMaskedRun::Start

;; Blackens a line of the image, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, a1 = the image,
;;   zero = d2's
;; Keeps: d0, d4-d7, a0, a2-a7
.proc BlackenRun
    beq OneWord
    or.w d1,[a1]+
    subq.w #2,d2
    blt LastWord
    moveq #-1,d1
    NextWord:
    move.w d1,[a1]+
    dbf d2,NextWord
    OneWord:
    and.w d1,d3
    LastWord:
    or.w d3,[a1]+
    rts
.endproc

;; Inverts a line of the image, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, a1 = the image,
;;   zero = d2's
;; Keeps: d0, d4-d7, a0, a2-a7
.proc InvertRun
    beq OneWord
    eor.w d1,[a1]+
    subq.w #2,d2
    blt LastWord
    NextWord:
    not.w [a1]+
    dbf d2,NextWord
    bra LastWord
    OneWord:
    and.w d1,d3
    LastWord:
    eor.w d3,[a1]+
    rts
.endproc

;; Whitens a line of the image, for <DrawRun>.
;; In: d1 = the first word's mask, d2 = how many words after the first, d3 = the last word's mask, a1 = the image,
;;   zero = d2's
;; Keeps: d0, d4-d7, a0, a2-a7
.proc WhitenRun
    beq OneWord
    not.w d1
    and.w d1,[a1]+
    subq.w #2,d2
    blt LastWord
    NextWord:
    clr.w [a1]+
    dbf d2,NextWord
    bra LastWord
    OneWord:
    and.w d1,d3
    LastWord:
    not.w d3
    and.w d3,[a1]+
    rts
.endproc

;; Gets the routine that changes a line in one way, for <DrawRun>.
;; In: d2 = 0 to blacken it, 1 to invert it or 2 to whiten it, a word
;; Out: a4 = the routine
;; Keeps: d0-d1, d3-d7, a0-a3, a5-a7
.proc SelectRun
    andi.w #3,d2
    lea [SolidRuns,pc],a4
    move.b [0,a4,d2.w],d2
    suba.w d2,a4
    rts
.endproc

;; How far <SelectRun>'s routines are before here, and a 0 for a number that isn't used.
SolidRuns:
    SolidRun BlackenRun
    SolidRun InvertRun
    SolidRun WhitenRun
    .byte 0

;; Makes a block, or stops the system if there is no memory for it.
;; In: 4(a7) = how many bytes, a word
;; Out: a7 = after the word, (a7) = a handle to it, in place of a long the caller put before the word
;; Keeps: d3-d7, a2-a6
.proc NewBlock
    moveq #0,d0
    movea.l [a7]+,a1
    move.w [a7]+,d0
    Trap NewHandle
    bne NoMemory
    move.l a0,[a7]
    jmp [a1]
    NoMemory:
    moveq #OUT_OF_MEMORY_ERROR,d0
    Trap SysError
    Trap Debugger
.endproc

;; Changes a block's size, or stops the system if there is no memory for it.
;; In: 4(a7) = how many bytes, a word, 6(a7) = a handle to it
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc SetBlockSize
    moveq #0,d0
    movea.l [a7]+,a1
    move.w [a7]+,d0
    movea.l [a7]+,a0
    Trap SetHandleSize
    bne NewBlock::NoMemory
    jmp [a1]
.endproc

;; Sets up QuickDraw's variables: the InitGraf trap.
;; In: 4(a7) = the address of the highest of <QuickDrawGlobals>, the current port, a5 = where to write that
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc InitGraf
    link a6,#0
    move.l a4,-[a7]
    movea.l [8,a6],a4
    move.l a4,[a5]

    ; Clears them all.
    clr.b [NoQuickDraw].w
    lea [QUICK_DRAW_START,a4],a0
    lea [QUICK_DRAW_START + QUICK_DRAW_BYTES,a4],a1
    NextWord:
    clr.w [a0]+
    cmpa.l a1,a0
    bne NextWord

    ; The region of all points, its address and the handle to it.
    lea [QuickDrawGlobals::WIDE_REGION_DATA,a4],a4
    move.l a4,d0
    move.w #RECTANGLE_REGION_BYTES,[a4]+
    move.l #-REGION_END << 16 | (-REGION_END & $FFFF),[a4]+
    move.l #REGION_END << 16 | REGION_END,[a4]+
    move.l a4,d1
    move.l d0,[a4]+
    move.l d1,[a4]+

    ; The random numbers' seed, and the screen.
    moveq #1,d0
    move.l d0,[a4]+
    move.l a4,-[a7]
    Trap GetScreenBits
    adda.w #BIT_MAP_BYTES,a4

    ; The arrow and the patterns.
    moveq #INITIAL_GLOBALS_BYTES / 4 - 1,d0
    lea [InitialArrow,pc],a0
    NextLong:
    move.l [a0]+,[a4]+
    dbf d0,NextLong
    movea.l [a7]+,a4
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; The arrow, a cursor, and the patterns, as <QuickDrawGlobals> has them from <QuickDrawGlobals::ARROW> on.
InitialArrow:
    ; The arrow's image.
    .dbyt %0000000000000000
    .dbyt %0100000000000000
    .dbyt %0110000000000000
    .dbyt %0111000000000000
    .dbyt %0111100000000000
    .dbyt %0111110000000000
    .dbyt %0111111000000000
    .dbyt %0111111100000000
    .dbyt %0111111110000000
    .dbyt %0111110000000000
    .dbyt %0110110000000000
    .dbyt %0100011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000
    .dbyt %0000000000000000

    ; Its mask.
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111111110000000
    .dbyt %1111111111000000
    .dbyt %1111111111100000
    .dbyt %1111111000000000
    .dbyt %1110111100000000
    .dbyt %1100111100000000
    .dbyt %1000011110000000
    .dbyt %0000011110000000
    .dbyt %0000001110000000

    ; The point of it that is at the mouse.
    .dbyt 1, 1

    ; The dark gray pattern, the light gray one, the gray one, the black one and the white one.
    .byte $77, $DD, $77, $DD, $77, $DD, $77, $DD
    .byte $88, $22, $88, $22, $88, $22, $88, $22
    .byte $AA, $55, $AA, $55, $AA, $55, $AA, $55
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; Makes a port's two regions, and sets the port up as <InitPort> does: the OpenPort trap. Goes on into <InitPort>.
;; In: 4(a7) = the port's address
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc OpenPort
    clr.l -[a7]
    jsr [NewRgn,pc]
    clr.l -[a7]
    jsr [NewRgn,pc]
    movea.l [2 * 4 + 4,a7],a0
    move.l [a7]+,[DrawingPort::CLIP,a0]
    move.l [a7]+,[DrawingPort::VISIBLE,a0]
.endproc

;; Sets a port up to draw on the whole screen, and makes it the current one: the InitPort trap.
;; In: 4(a7) = the port's address, with handles to regions in <DrawingPort::VISIBLE> and <DrawingPort::CLIP>
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
InitPort:
    movea.l [a5],a0
    movea.l [4,a7],a1
    move.l a1,[a0]

    ; Fills the port in order: the device, the image, the rectangle.
    clr.w [a1]+
    lea [QuickDrawGlobals::SCREEN,a0],a0
    move.l [a0]+,[a1]+
    move.w [a0]+,[a1]+
    move.l [a0],[a1]+
    move.l [4,a0],[a1]+
    move.l [a0],[a1]+
    move.l [4,a0],[a1]+

    ; The visible region is the screen, and the clipping region has all points.
    move.l [a1]+,-[a7]
    move.l a0,-[a7]
    jsr [RectRgn,pc]
    movea.l [4,a7],a1
    movea.l [a5],a0
    move.l [QuickDrawGlobals::WIDE_REGION,a0],-[a7]
    move.l [DrawingPort::CLIP,a1],-[a7]
    jsr [CopyRgn,pc]

    ; The background is white, and filling is with black. The pen is a black point at the top left.
    movea.l [4,a7],a1
    lea [DrawingPort::BACK_PATTERN,a1],a1
    clr.l [a1]+
    clr.l [a1]+
    moveq #-1,d0
    move.l d0,[a1]+
    move.l d0,[a1]+
    clr.l [a1]+
    move.l #ONE_BY_ONE,[a1]+
    move.w #Mode::PATTERN + Mode::COPY,[a1]+
    move.l d0,[a1]+
    move.l d0,[a1]+

    ; The pen can be seen. Text is plain, in the system's font and its usual size, and blackens.
    clr.w [a1]+
    clr.l [a1]+
    move.w #Mode::OR,[a1]+
    clr.w [a1]+
    clr.l [a1]+

    ; Black on white, on plane 0. Nothing is kept, and the drawing is by QuickDraw's own routines.
    move.l #BLACK_COLOR,[a1]+
    move.l #WHITE_COLOR,[a1]+
    clr.l [a1]+
    clr.l [a1]+
    clr.l [a1]+
    clr.l [a1]+
    clr.l [a1]+
    move.l [a7]+,[a7]
    rts

;; Frees a port's two regions: the ClosePort trap.
;; In: 4(a7) = the port's address
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc ClosePort
    movea.l [4,a7],a0
    movea.l [DrawingPort::CLIP,a0],a0
    Trap DisposHandle
    movea.l [4,a7],a0
    movea.l [DrawingPort::VISIBLE,a0],a0
    Trap DisposHandle
    move.l [a7]+,[a7]
    rts
.endproc

;; Writes the addresses of QuickDraw's own drawing routines: the SetStdProcs trap.
;; In: 4(a7) = where to write them, as <DrawingRoutines>
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc SetStdProcs
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l [StdTextVector].w,[a1]+
    move.l [StdLineVector].w,[a1]+
    move.l [StdRectVector].w,[a1]+
    move.l [StdRRectVector].w,[a1]+
    move.l [StdOvalVector].w,[a1]+
    move.l [StdArcVector].w,[a1]+
    move.l [StdPolyVector].w,[a1]+
    move.l [StdRgnVector].w,[a1]+
    move.l [StdBitsVector].w,[a1]+
    move.l [StdCommentVector].w,[a1]+
    move.l [StdTxMeasVector].w,[a1]+
    move.l [StdGetPicVector].w,[a1]+
    move.l [StdPutPicVector].w,[a1]+
    jmp [a0]
.endproc

;; Turns a point of the current port to one of the screen: the LocalToGlobal trap.
;; In: 4(a7) = the point's address
;; Out: a7 = after the address
;; Keeps: d0-d7, a0-a6
.proc LocalToGlobal
    movem.l d0-d2/a0-a1,-[a7]
    moveq #1,d2
    bra GlobalToLocal::Convert
.endproc

;; Turns a point of the screen to one of the current port: the GlobalToLocal trap.
;; In: 4(a7) = the point's address
;; Out: a7 = after the address
;; Keeps: d0-d7, a0-a6
.proc GlobalToLocal
    movem.l d0-d2/a0-a1,-[a7]
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    Convert:
    movea.l [a5],a0
    movea.l [a0],a0
    movea.l [5 * 4 + 4,a7],a1
    move.w [DrawingPort::BITS + BitMap::BOUNDS,a0],d0
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a0],d1
    bsr AddToPoint
    movem.l [a7]+,d0-d2/a0-a1
    bra SubPt::Return
.endproc

;; Adds to a point, or subtracts from it.
;; In: d0 = how far down, a word, d1 = how far across, a word, d2 = 0 to add them or 1 to subtract them, a word,
;;   a1 = the point's address
;; Out: a1 = after the point
;; Keeps: d2-d7, a0, a2-a7
.proc AddToPoint
    tst.w d2
    beq Add
    neg.w d0
    neg.w d1
    Add:
    add.w d0,[a1]+
    add.w d1,[a1]+
    rts
.endproc

;; Adds a point to another: the AddPt trap.
;; In: 4(a7) = the address of the one that changes, 8(a7) = the other point
;; Out: a7 = after the two
;; Keeps: d0-d7, a0-a6
.proc AddPt
    movem.l d0-d2/a1,-[a7]
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    bra SubPt::Change
.endproc

;; Subtracts a point from another: the SubPt trap.
;; In: 4(a7) = the address of the one that changes, 8(a7) = the other point
;; Out: a7 = after the two
;; Keeps: d0-d7, a0-a6
.proc SubPt
    movem.l d0-d2/a1,-[a7]
    moveq #1,d2
    Change:
    movea.l [4 * 4 + 4,a7],a1
    move.w [4 * 4 + 8 + Point::DOWN,a7],d0
    move.w [4 * 4 + 8 + Point::ACROSS,a7],d1
    bsr AddToPoint
    movem.l [a7]+,d0-d2/a1
    move.l [a7]+,[a7]
    Return:
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets the current port: the SetPort trap.
;; In: 4(a7) = the port's address
;; Out: a7 = after the address
;; Keeps: d0-d7, a1-a6
.proc SetPort
    movea.l [a5],a0
    move.l [4,a7],[a0]
    bra SubPt::Return
.endproc

;; Gets the current port: the GetPort trap.
;; In: 4(a7) = where to write its address
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc GetPort
    movea.l [a5],a0
    movea.l [4,a7],a1
    move.l [a0],[a1]
    bra SubPt::Return
.endproc

;; Sets what the current port's device tells the Font Manager: the GrafDevice trap.
;; In: 4(a7) = the number, a word
;; Out: a7 = after the number
;; Keeps: d1-d7, a2-a6
.proc GrafDevice
    moveq #DrawingPort::DEVICE,d0
    jmp [SetPortWord,pc]
.endproc

;; Sets the current port's image: the SetPBits trap.
;; In: 4(a7) = the address of its <BitMap>
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc SetPBits
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::BITS,a0],a0
    movea.l [4,a7],a1
    move.l [a1]+,[a0]+
    move.w [a1]+,[a0]+
    CopyLongs:
    move.l [a1]+,[a0]+
    move.l [a1]+,[a0]+
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets the background's pattern: the BackPat trap.
;; In: 4(a7) = the pattern's address
;; Out: a7 = after the address
;; Keeps: d0-d7, a2-a6
.proc BackPat
    movea.l [a5],a0
    movea.l [a0],a0
    lea [DrawingPort::BACK_PATTERN,a0],a0
    movea.l [4,a7],a1
    bra SetPBits::CopyLongs
.endproc

;; Sets the size of the current port's rectangle: the PortSize trap.
;; In: 4(a7) = its height, a word, 6(a7) = its width, a word
;; Out: a7 = after the two
;; Keeps: d1-d7, a1-a6
.proc PortSize
    movea.l [a5],a0
    movea.l [a0],a0
    move.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a0],d0
    add.w [6,a7],d0
    move.w d0,[DrawingPort::RECTANGLE + Rectangle::RIGHT,a0]
    move.w [DrawingPort::RECTANGLE,a0],d0
    add.w [4,a7],d0
    move.w d0,[DrawingPort::RECTANGLE + Rectangle::BOTTOM,a0]
    move.l [a7]+,[a7]
    rts
.endproc

;; Moves the current port's rectangle to another part of the image, by changing the image's coordinates: the MovePortTo
;; trap.
;; In: 4(a7) = how far under the image's top the rectangle goes, a word, 6(a7) = how far from the image's left, a word
;; Out: a7 = after the two
;; Keeps: d2-d7, a1-a6
.proc MovePortTo
    movea.l [a5],a0
    movea.l [a0],a0
    move.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a0],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a0],d0
    sub.w [6,a7],d0
    move.w [DrawingPort::RECTANGLE,a0],d1
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a0],d1
    sub.w [4,a7],d1

    ; Takes the two off, and goes on into <MoveImageBounds>.
    move.l [a7]+,[a7]
.endproc

;; Moves the coordinates of a port's image.
;; In: d0 = how far across, a word, d1 = how far down, a word, a0 = the port
;; Out: a0 = after the image's rectangle
;; Keeps: d0-d7, a1-a7
MoveImageBounds:
    lea [DrawingPort::BITS + BitMap::BOUNDS,a0],a0

;; Moves a rectangle.
;; In: d0 = how far across, a word, d1 = how far down, a word, a0 = the rectangle
;; Out: a0 = after the rectangle
;; Keeps: d0-d7, a1-a7
MoveRectangle:
    add.w d1,[a0]+
    add.w d0,[a0]+
    add.w d1,[a0]+
    add.w d0,[a0]+
    rts

;; Changes the current port's coordinates so that its rectangle has a given top left: the SetOrigin trap. Its image and
;; visible region move with it, and its clipping region stays.
;; In: 4(a7) = the top line, a word, 6(a7) = the left column, a word
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc SetOrigin
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [4,a7],d0
    cmp.l [DrawingPort::RECTANGLE,a0],d0
    beq Done
    move.w [6,a7],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a0],d0
    move.w [4,a7],d1
    sub.w [DrawingPort::RECTANGLE,a0],d1
    move.l [DrawingPort::VISIBLE,a0],-[a7]
    move.w d0,-[a7]
    move.w d1,-[a7]
    bsr MoveImageBounds

    ; A0 is at the port's rectangle now.
    lea [a0],a0
    bsr MoveRectangle
    jsr [OfsetRgn,pc]
    Done:
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets the current port's clipping region to a rectangle: the ClipRect trap.
;; In: 4(a7) = the rectangle's address
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc ClipRect
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::CLIP,a0],-[a7]
    move.l [4 + 4,a7],-[a7]
    jsr [RectRgn,pc]
    bra SetOrigin::Done
.endproc

;; Sets the current port's clipping region to a copy of a region: the SetClip trap.
;; In: 4(a7) = a handle to the region
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc SetClip
    movea.l [a7]+,a0
    movea.l [a5],a1
    movea.l [a1],a1
    move.l [DrawingPort::CLIP,a1],-[a7]
    bra GetClip::Copy
.endproc

;; Copies the current port's clipping region: the GetClip trap.
;; In: 4(a7) = a handle to the region that becomes the copy
;; Out: a7 = after the handle
;; Keeps: d3-d7, a2-a6
.proc GetClip
    movea.l [a7]+,a0
    move.l [a7]+,d0
    movea.l [a5],a1
    movea.l [a1],a1
    move.l [DrawingPort::CLIP,a1],-[a7]
    move.l d0,-[a7]
    Copy:
    move.l a0,-[a7]
    jmp [CopyRgn,pc]
.endproc

;; Writes a point: the SetPt trap.
;; In: 4(a7) = its line, a word, 6(a7) = its column, a word, 8(a7) = where to write it
;; Out: a7 = after the three
;; Keeps: d1-d7, a2-a6
.proc SetPt
    movea.l [a7]+,a0
    move.l [a7]+,d0
    movea.l [a7]+,a1
    move.l d0,[a1]
    jmp [a0]
.endproc

;; Compares two points: the EqualPt trap.
;; In: 4(a7) = one, 8(a7) = the other
;; Out: a7 = after the two, (a7) = 1 if they are the same, or 0, a byte
;; Keeps: d1-d7, a1-a6
.proc EqualPt
    movea.l [a7]+,a0
    move.l [a7]+,d0
    cmp.l [a7]+,d0
    seq [a7]
    neg.b [a7]
    jmp [a0]
.endproc
