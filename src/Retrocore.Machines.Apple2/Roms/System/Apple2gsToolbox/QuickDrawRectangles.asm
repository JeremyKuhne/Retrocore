; retrocore: style=strict
;; The arithmetic of rectangles and points, which needs no port but for the pixel and the coordinates, and random
;; numbers ($1AD9-$1E7C). A rectangle has its top, left, bottom and right, a word each, and a point has its line and
;; column.

;; SetRect: writes four coordinates to a rectangle.
;; Out: A = 0, carry = clear
.proc SetRect
    ;; The line below the rectangle.
    NewBottom = $07

    ;; The column right of the rectangle.
    NewRight = $09

    ;; The top.
    NewTop = $0B

    ;; The left edge.
    NewLeft = $0D

    ;; The address of the rectangle.
    Rectangle = $0F

    tsc
    phd
    tcd
    lda NewTop
    sta [Rectangle]
    ldy #2
    lda NewLeft
    sta [Rectangle],y
    iny
    iny
    lda NewBottom
    sta [Rectangle],y
    iny
    iny
    lda NewRight
    sta [Rectangle],y
    jmp Return12::PullPage
.endproc

;; OffsetRect: moves a rectangle.
;; Out: A = 0, carry = clear
.proc OffsetRect
    ;; The distance down.
    Down = $07

    ;; The distance across.
    Across = $09

    ;; The address of the rectangle.
    Rectangle = $0B

    tsc
    phd
    tcd
    ldy #6
.if ROM_VERSION = 0

    ; Nothing uses X.
    ldx #2
.endif

    ;; Moves a corner.
    NextCorner:
    lda [Rectangle],y
    clc
    adc Across
    sta [Rectangle],y
    dey
    dey
    lda [Rectangle],y
    clc
    adc Down
    sta [Rectangle],y
    dey
    dey
    bpl NextCorner
    jmp Return8::PullPage
.endproc

;; InsetRect: moves the sides of a rectangle inward.
;; Out: A = 0, carry = clear
.proc InsetRect
    ;; The distance down and up.
    Down = $07

    ;; The distance to the right and to the left.
    Across = $09

    ;; The address of the rectangle.
    Rectangle = $0B

    tsc
    phd
    tcd
    lda [Rectangle]
    clc
    adc Down
    sta [Rectangle]
    ldy #2
    lda [Rectangle],y
    clc
    adc Across
    sta [Rectangle],y
    iny
    iny
    lda [Rectangle],y
    sec
    sbc Down
    sta [Rectangle],y
    iny
    iny
    lda [Rectangle],y
    sec
    sbc Across
    sta [Rectangle],y
    jmp Return8::PullPage
.endproc

;; SectRect: finds the rectangle that two rectangles share, and whether there is one. Without one the result is all
;; zero.
;; Out: A = 0, carry = clear
.proc SectRect
    ;; The address of the result.
    Result = $07

    ;; The address of the second rectangle.
    Second = $0B

    ;; The address of the first rectangle.
    First = $0F

    ;; The caller's result.
    Shared = $13

    tsc
    phd
    tcd
    ldy #2

    ;; The left edge, then the top.
    NextStart:
    lda [First],y
    cmp [Second],y
    bpl HaveStart
    lda [Second],y

    ;; Has it.
    HaveStart:
    sta [Result],y
    dey
    dey
    bpl NextStart
    ldy #6

    ;; The right edge, then the bottom.
    NextEnd:
    lda [First],y
    cmp [Second],y
    bmi HaveEnd
    lda [Second],y

    ;; Has it.
    HaveEnd:
    sta [Result],y
    dey
    dey
    cpy #3
    bpl NextEnd
    ldy #4
    lda [Result]
    cmp [Result],y
    bpl Empty
    dey
    dey
    lda [Result],y
    ldy #6
    cmp [Result],y
    bpl Empty
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta Shared
    jmp Return12::PullPage

    ;; There is no such rectangle.
    Empty:
    lda #0
    ldy #6

    ;; Clears a word.
    NextWord:
    sta [Result],y
    dey
    dey
    bpl NextWord
    bra SetResult
.endproc

;; UnionRect: finds the smallest rectangle around two rectangles.
;; Out: A = 0, carry = clear
.proc UnionRect
    ;; The address of the result.
    Result = $07

    ;; The address of the second rectangle.
    Second = $0B

    ;; The address of the first rectangle.
    First = $0F

    tsc
    phd
    tcd
    ldy #2

    ;; The left edge, then the top.
    NextStart:
    lda [First],y
    cmp [Second],y
    bmi HaveStart
    lda [Second],y

    ;; Has it.
    HaveStart:
    sta [Result],y
    dey
    dey
    bpl NextStart
    ldy #6

    ;; The right edge, then the bottom.
    NextEnd:
    lda [First],y
    cmp [Second],y
    bpl HaveEnd
    lda [Second],y

    ;; Has it.
    HaveEnd:
    sta [Result],y
    dey
    dey
    cpy #3
    bpl NextEnd
    jmp Return12::PullPage
.endproc

;; PtInRect: whether a point is in a rectangle.
;; Out: A = 0, carry = clear
.proc PtInRect
    ;; The address of the rectangle.
    Rectangle = $07

    ;; The address of the point.
    Point = $0B

    ;; The caller's result.
    Inside = $0F

    tsc
    phd
    tcd
    lda [Point]
    cmp [Rectangle]
    bmi Outside
    ldy #4
    cmp [Rectangle],y
    bpl Outside
    dey
    dey
    lda [Point],y
    cmp [Rectangle],y
    bmi Outside
    ldy #6
    cmp [Rectangle],y
    bpl Outside
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta Inside
    jmp Return8::PullPage

    ;; It is not.
    Outside:
    lda #0
    bra SetResult
.endproc

;; Pt2Rect: makes a rectangle from its top left and its bottom right corner.
;; Out: A = 0, carry = clear
.proc Pt2Rect
    ;; The address of the rectangle.
    Rectangle = $07

    ;; The address of the second point.
    Second = $0B

    ;; The address of the first point.
    First = $0F

    tsc
    phd
    tcd
    lda [First]
    sta [Rectangle]
    ldy #2
    lda [First],y
    sta [Rectangle],y
    lda [Second],y
    ldy #6
    sta [Rectangle],y
    lda [Second]
    dey
    dey
    sta [Rectangle],y
    jmp Return12::PullPage
.endproc

;; EqualRect: whether two rectangles are the same.
;; Out: A = 0, carry = clear
.proc EqualRect
    ;; The address of the second rectangle.
    Second = $07

    ;; The address of the first rectangle.
    First = $0B

    ;; The caller's result.
    Same = $0F

    tsc
    phd
    tcd
    ldy #6

    ;; Compares a word.
    NextWord:
    lda [Second],y
    cmp [First],y
    bne Differ
    dey
    dey
    bpl NextWord
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta Same
    jmp Return8::PullPage

    ;; They are not.
    Differ:
    lda #0
    bra SetResult
.endproc

;; NotEmptyRect: whether a rectangle has a height and a width above 0.
;; Out: A = 0, carry = clear
.proc NotEmptyRect
    ;; The address of the rectangle.
    Rectangle = $07

    ;; The caller's result.
    HasInside = $0B

    tsc
    phd
    tcd
    ldy #0

    ;; Compares the top with the bottom, and then the left with the right.
    NextSide:
    lda [Rectangle],y
    iny
    iny
    iny
    iny
    cmp [Rectangle],y
    bpl Empty
    dey
    dey
    cpy #4
    bcc NextSide
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta HasInside
    jmp Return4::PullPage

    ;; It has none.
    Empty:
    lda #0
    bra SetResult
.endproc

;; Random: gives a random number from -32767 to 32767. The seed becomes 16807 times itself, modulo 2147483647, or
;; almost.
;;
;; A bug of Apple's: the carry out of the last addition to the seed's low word is lost, so the seed is 65536 too low
;; then.
;; Out: A = 0, carry = clear
.proc Random
    ;; The seed, <RandomSeed>, on this direct page.
    Seed = $00

    ;; The product of the seed's high word, and the high part of the low word's, on the stack.
    HighProduct = $01

.if ROM_VERSION = 0
    StartCursorCall 0
.else
    jsr StartCall
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
.endif
    PushRoom
    lda Seed

    ; The seed's low word and then its high word, times 16807.
    pha
    pea 16807
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    PushRoom
    lda Seed + 2
    pha
    pea 16807
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    lda HighProduct,s
    clc
    adc 7,s
    sta HighProduct,s
    lda HighProduct + 2,s
    adc #0
    sta HighProduct + 2,s

    ; X is the bits of the product above bit 30.
    lda HighProduct,s
    clc
    adc HighProduct,s
    lda HighProduct + 2,s
    adc HighProduct + 2,s
    tax
    lda 5,s
    sec
    sbc #$FFFF
    sta Seed
    lda #0
    sbc #$7FFF
    sta Seed + 2
    lda HighProduct,s
    and #$7FFF
    clc
    adc Seed + 2
    sta Seed + 2
    txa
    clc
    adc Seed
    sta Seed
    lda Seed + 2
    bpl Good

    ; It is negative: adds the modulus.
    lda Seed
    clc
    adc #$FFFF
    sta Seed
    lda Seed + 2
    adc #$7FFF
    sta Seed + 2

    ;; The seed is less than the modulus.
    Good:
    lda Seed
    cmp #$8000
    bne SetResult
    lda #0

    ;; The number is the seed's low word, and 0 for $8000.
    SetResult:
    plx
    plx
    plx
    plx
    sta 9,s
    jmp ReturnBusy0::PullPage
.endproc

;; SetRandSeed: sets the seed of <Random>.
;; Out: A = 0, carry = clear
.proc SetRandSeed
    ;; The seed.
    NewSeed = $09

    StartQuickDrawCall 4
    ldx #QUICKDRAW_PAGE_1
    lda NewSeed,s
    sta <RandomSeed,x
    lda NewSeed + 2,s
    sta <RandomSeed + 2,x
    jmp ReturnBusy4::PullPage
.endproc

;; AddPt: adds the first point to the second.
;; Out: A = 0, carry = clear
.proc AddPt
    ;; The address of the second point, the result.
    Second = $07

    ;; The address of the first point.
    First = $0B

    tsc
    phd
    tcd
    ldy #2

    ;; Adds a word.
    NextWord:
    lda [First],y
    clc
    adc [Second],y
    sta [Second],y
    dey
    dey
    bpl NextWord
    jmp Return8::PullPage
.endproc

;; SubPt: subtracts the first point from the second.
;; Out: A = 0, carry = clear
.proc SubPt
    ;; The address of the second point, the result.
    Second = $07

    ;; The address of the first point.
    First = $0B

    tsc
    phd
    tcd
    ldy #2

    ;; Subtracts a word.
    NextWord:
    lda [Second],y
    sec
    sbc [First],y
    sta [Second],y
    dey
    dey
    bpl NextWord
    jmp Return8::PullPage
.endproc

;; SetPt: writes two coordinates to a point.
;; Out: A = 0, carry = clear
.proc SetPt
    ;; The line.
    NewLine = $07

    ;; The column.
    NewColumn = $09

    ;; The address of the point.
    Point = $0B

    tsc
    phd
    tcd
    lda NewLine
    sta [Point]
    ldy #2
    lda NewColumn
    sta [Point],y
    jmp Return8::PullPage
.endproc

;; EqualPt: whether two points are the same.
;; Out: A = 0, carry = clear
.proc EqualPt
    ;; The address of the second point.
    Second = $07

    ;; The address of the first point.
    First = $0B

    ;; The caller's result.
    Same = $0F

    tsc
    phd
    tcd
    ldy #2

    ;; Compares a word.
    NextWord:
    lda [Second],y
    cmp [First],y
    bne Differ
    dey
    dey
    bpl NextWord
    lda #$FFFF

    ;; Sets the result.
    SetResult:
    sta Same
    jmp Return8::PullPage

    ;; They are not.
    Differ:
    lda #0
    bra SetResult
.endproc

;; LocalToGlobal: gives a point of the current port the coordinates of its image, whose top left corner is 0, 0.
;; Out: A = 0, carry = clear
.proc LocalToGlobal
    ;; The address of the point.
    Point = $09

    StartQuickDrawCall 4
    lda Point,s
    tax
    lda Point + 1,s
    phb
    pha
    plb
    plb
    lda a:0,x
    sec
    ldy #PORT_BOUNDS
    sbc [Port],y
    sta a:0,x
    lda a:2,x
    sec
    iny
    iny
    sbc [Port],y
    sta a:2,x
    plb
    jmp ReturnBusy4::PullPage
.endproc

;; GlobalToLocal: gives a point of the image the coordinates of the current port.
;; Out: A = 0, carry = clear
.proc GlobalToLocal
    ;; The address of the point.
    Point = $09

    StartQuickDrawCall 4
    lda Point,s
    tax
    lda Point + 1,s
    phb
    pha
    plb
    plb
    lda a:0,x
    clc
    ldy #PORT_BOUNDS
    adc [Port],y
    sta a:0,x
    lda a:2,x
    clc
    iny
    iny
    adc [Port],y
    sta a:2,x
    plb
    jmp ReturnBusy4::PullPage
.endproc

;; GetPixel: gives the color of a point of the port's image. It does not check that the point is in the image.
;; Out: A = 0, carry = clear
.proc GetPixel
    ;; The line.
    PixelLine = $09

    ;; The column.
    PixelColumn = $0B

    ;; The color.
    Result = $0D

    StartQuickDrawCall 4
    jsl CopyPortHeadVector
    PushRoom
    lda PixelLine + 4,s
    sec
    sbc BoundsTop
    pha
    lda PortRowBytes
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher

    ; The bytes from the line's start.
    lda PixelColumn + 4,s
    sec
    sbc BoundsLeft
    lsr a
    bit PortScb - 1
    bpl HaveBytes
    lsr a

    ;; Adds the offset of the line.
    HaveBytes:
    clc
    adc 1,s
    tay
    pla
    pla
    lda PixelColumn,s
    sec
    sbc BoundsLeft
    bit PortScb - 1
    bmi Wide
    and #1
    eor #1
    asl a
    bra FindPixel

    ;; A pixel has two bits, and the first is in bits 6 and 7.
    Wide:
    and #3
    eor #3

    ;; X is the pairs of bits to the right of the pixel in its byte.
    FindPixel:
    tax
    lda [PortImage],y

    ;; Shifts the pixel to the right by two bits.
    NextPair:
    cpx #0
    beq HavePixel
    lsr a
    lsr a
    dex
    bra NextPair

    ;; Keeps the pixel's bits.
    HavePixel:
    bit PortScb - 1
    bpl Narrow
    and #3
    bra SetResult

    ;; A pixel has four bits.
    Narrow:
    and #15

    ;; Sets the result.
    SetResult:
    sta Result,s
    jmp ReturnBusy4::PullPage
.endproc

;; ScalePt: scales a point by the sizes of two rectangles: its line by their heights and its column by their widths.
;; Out: A = 0, carry = clear
.proc ScalePt
    ;; Not 0 for the column.
    SecondNumber = $03

    ;; How many of the numbers were negative.
    Negative = $05

    ;; The address of the rectangle that gives the new size.
    TargetRectangle = $0D

    ;; The address of the rectangle that gives the old size.
    SourceRectangle = $11

    ;; The address of the point.
    Point = $15

    pea 0
    pea 0
    phd
    tsc
    tcd

    ;; Scales the line, and then the column.
    NextNumber:
    lda #0

    ; Room for the results of the two calls.
    pha
    pha
    pha
    pha
    pha
    pha
    ldy #4
    lda [TargetRectangle],y
    sec
    sbc [TargetRectangle]
    bpl HaveTarget
    eor #$FFFF
    inc a
    inc Negative

    ;; The size of the target's rectangle.
    HaveTarget:
    pha
    lda [Point]
    bpl HavePoint
    eor #$FFFF
    inc a
    inc Negative

    ;; The number of the point.
    HavePoint:
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    ldy #4
    lda [SourceRectangle],y
    sec
    sbc [SourceRectangle]
    bpl HaveSource
    eor #$FFFF
    inc a
    inc Negative

    ;; The size of the source's rectangle.
    HaveSource:
    pea 0
    pha
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher

    ; The low word of the quotient. The rest and the high word are not used.
    pla
    plx
    plx
    plx
    lsr Negative
    bcc SetNumber
    eor #$FFFF
    inc a

    ;; Sets the number of the point.
    SetNumber:
    sta [Point]
    lda SecondNumber
    bne Done
    dec SecondNumber

    ; The three addresses go to the next word.
    lda Point
    ldx Point + 2
    inc a
    bne PointLow
    inx

    ;; Adds the second byte.
    PointLow:
    inc a
    bne KeepPoint
    inx

    ;; Keeps the address of the point's column.
    KeepPoint:
    sta Point
    stx Point + 2
    lda SourceRectangle
    ldx SourceRectangle + 2
    inc a
    bne SourceLow
    inx

    ;; Adds the second byte.
    SourceLow:
    inc a
    bne KeepSource
    inx

    ;; Keeps the address of the source's left edge.
    KeepSource:
    sta SourceRectangle
    stx SourceRectangle + 2
    lda TargetRectangle
    ldx TargetRectangle + 2
    inc a
    bne TargetLow
    inx

    ;; Adds the second byte.
    TargetLow:
    inc a
    bne KeepTarget
    inx

    ;; Keeps the address of the target's left edge.
    KeepTarget:
    sta TargetRectangle
    stx TargetRectangle + 2
    stz Negative
    jmp NextNumber

    ;; Removes the two words.
    Done:
    pld
    pla
    pla
    jmp Return12
.endproc
