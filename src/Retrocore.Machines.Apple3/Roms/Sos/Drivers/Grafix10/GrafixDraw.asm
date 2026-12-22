; ---------------------------------------------------------------------------------------------------------------------
; Blocks of dots
; ---------------------------------------------------------------------------------------------------------------------

;; Drawblock (4): draws a block of dots from memory, its top-left corner at the pen, inside the viewport.
;;
;; The pen does not move. The block's shape is used where it arrived: <BM_ROWBYTES> is ARGS+3.
;; In: ARGS = the block's address (low, high, X-byte), then, 16 bits each, the bytes in each row, the dots to skip at
;;   the start of each row, the rows to skip, the width and the height
;; Uses: A, X, Y, SOURCE, DIFF..BMY+1
DRAWBLOCK:
    lda a:ARGS
    sta SOURCE
    lda a:ARGS+1
    sta SOURCE+1
    lda a:ARGS+2
    sta SXPAGE+SOURCE+1

;; Draws a block of dots with its top-left corner at the pen, clipped to the viewport.
;;
;; The block is <BM_WIDTH> dots by <BM_HEIGHT> rows from <SOURCE>, <BM_ROWBYTES> bytes to a row, starting <BM_SKIPY>
;; rows and <BM_SKIPX> dots in. The dots of a byte run from bit 0. A 1 bit is drawn in the pen color and a 0 bit in the
;; fill color, except that mode 1 draws nothing for a 0 bit.
;;
;; Later releases put these right:
;;
;; - A block that reaches the viewport's right edge loses the column there, and one that reaches the bottom edge the
;;   row.
;; - A block wholly below the viewport is not left out: its rows count down past 0.
;; - When a color comes from the color operator table, <SCRNCOLOR> overwrites <LASTBIT>, so the row ends in the wrong
;;   place.
;; - Once Character Set was used in graphics mode 3, a character has every row but its first drawn twice, in the same
;;   place (<SET_FONT>).
;; - A character left out for being wholly outside the viewport leaves bit 0 of <CHARFLAGS> set. The next character then
;;   counts as a block, and a block drawn next as a character.
;;
;; As in later releases, a character of the system's set that the left edge cuts shows its first dots, not its last.
;; In: SOURCE = the first row, with its X-byte, BM_ROWBYTES..BM_HEIGHT+1 = the block's shape, CHARFLAGS = bit 0 set for
;;   a character
;; Uses: A, X, Y, SOURCE, BM_SKIPY, BM_SKIPX, BM_WIDTH, BM_HEIGHT, DIFF..BMY+1
DRAW_BITMAP:
    ldx #$03
@L010:
    lda a:PENX,x
    sta BMX,x
    dex
    bpl @L010
    sec                                 ; clip the left edge
    lda a:VPLEFT
    sbc BMX
    sta DIFF
    lda a:VPLEFT+1
    sbc BMX+1
    sta DIFF+1
    bmi @L030
    sec
    lda a:BM_WIDTH
    sbc DIFF
    sta a:BM_WIDTH
    lda a:BM_WIDTH+1
    sbc DIFF+1
    sta a:BM_WIDTH+1
    bmi @L040
    lda a:VPLEFT
    sta BMX
    lda a:VPLEFT+1
    sta BMX+1
    lda #$01                            ; a character of the system's set starts from its first dot
    bit CHARFLAGS
    beq @L020
    bpl @L030
@L020:
    clc
    lda a:BM_SKIPX
    adc DIFF
    sta a:BM_SKIPX
    lda a:BM_SKIPX+1
    adc DIFF+1
    sta a:BM_SKIPX+1
@L030:
    clc                                 ; the right edge
    lda BMX
    adc a:BM_WIDTH
    sta DIFF
    lda BMX+1
    adc a:BM_WIDTH+1
    sta DIFF+1
    sec
    lda DIFF
    sbc a:VPRIGHT
    sta DIFF
    lda DIFF+1
    sbc a:VPRIGHT+1
    sta DIFF+1
    bmi @L050
    sec
    lda a:BM_WIDTH
    sbc DIFF
    sta a:BM_WIDTH
    lda a:BM_WIDTH+1
    sbc DIFF+1
    sta a:BM_WIDTH+1
    bpl @L050
@L040:
    rts
@L050:
    sec                                 ; the top edge
    lda BMY
    sbc a:VPTOP
    sta DIFF
    lda BMY+1
    sbc a:VPTOP+1
    sta DIFF+1
    bmi @L060
    sec
    lda a:BM_HEIGHT
    sbc DIFF
    sta a:BM_HEIGHT
    lda a:BM_HEIGHT+1
    sbc DIFF+1
    sta a:BM_HEIGHT+1
    bmi @L040
    lda a:VPTOP
    sta BMY
    lda a:VPTOP+1
    sta BMY+1
    clc
    lda a:BM_SKIPY
    adc DIFF
    sta a:BM_SKIPY
    lda a:BM_SKIPY+1
    adc DIFF+1
    sta a:BM_SKIPY+1
@L060:
    sec                                 ; the bottom edge
    lda BMY
    sbc a:BM_HEIGHT
    sta a:BM_HEIGHT
    lda BMY+1
    sbc a:BM_HEIGHT+1
    sta a:BM_HEIGHT+1
    sec
    lda a:VPBOTTOM
    sbc a:BM_HEIGHT
    sta DIFF
    lda a:VPBOTTOM+1
    sbc a:BM_HEIGHT+1
    sta DIFF+1
    bmi @L070
    clc
    lda a:BM_HEIGHT
    adc DIFF
    sta a:BM_HEIGHT
    lda a:BM_HEIGHT+1
    adc DIFF+1
    sta a:BM_HEIGHT+1
    bmi @L040
@L070:
    lda a:PENCOLOR                      ; keep the pen color and the current dot
    pha
    lda ROW
    pha
    lda ROW+1
    pha
    ldy #$04
@L080:
    lda a:PAGE,y
    pha
    dey
    bpl @L080
    clc                                 ; the visible bytes and bits of each source row
    lda a:BM_SKIPX
    adc a:BM_WIDTH
    sta a:BM_WIDTH
    lda a:BM_SKIPX+1
    adc a:BM_WIDTH+1
    sta a:BM_WIDTH+1
    lda a:BM_SKIPX
    and #$07
    sta FIRSTBIT
    lda a:BM_WIDTH
    and #$07
    sta LASTBIT
    lda a:BM_SKIPX+1
    sta DIFF
    lda a:BM_SKIPX
    ror DIFF
    ror a
    ror DIFF
    ror a
    ror DIFF
    ror a
    sta FIRSTBYTE
    lda a:BM_WIDTH+1
    sta DIFF
    lda a:BM_WIDTH
    ror DIFF
    ror a
    ror DIFF
    ror a
    ror DIFF
    ror a
    sta LASTBYTE
@L090:
    lda a:BM_SKIPY                      ; skip the rows above the viewport
    bne @L100
    lda a:BM_SKIPY+1
    beq @L110
@L100:
    clc
    lda SOURCE
    adc a:BM_ROWBYTES
    sta SOURCE
    lda SOURCE+1
    adc a:BM_ROWBYTES+1
    sta SOURCE+1
    lda a:BM_SKIPY
    sec
    sbc #$01
    sta a:BM_SKIPY
    lda a:BM_SKIPY+1
    sbc #$00
    sta a:BM_SKIPY+1
    jmp @L090
@L110:
    lda BMY                             ; each row
    cmp a:BM_HEIGHT
    bne @L130
    lda CHARFLAGS                       ; the last is done
    and #$C0
    sta CHARFLAGS
    ldy #$00
@L120:
    pla
    sta a:PAGE,y
    iny
    cpy #$05
    bne @L120
    pla
    sta ROW+1
    pla
    sta ROW
    pla
    sta a:PENCOLOR
    rts
@L130:
    ldy #BMX-POINTS
    jsr SET_ROW
    tya
    jsr SET_COLUMN
    ldy FIRSTBYTE
    sty BYTEINDEX
    lda (SOURCE),y
    ldx #$00
@L140:
    cpx FIRSTBIT
    beq @L150
    lsr a
    inx
    bne @L140
@L150:
    sta SRCBITS
@L160:
    stx BITINDEX
    cpx LASTBIT
    bne @L170
    lda BYTEINDEX
    cmp LASTBYTE
    beq @L200
@L170:
    lda a:PENCOLOR
    pha
    ldy COLUMN
    lsr SRCBITS                         ; a 1 bit in the pen color, a 0 bit in the fill color
    bcs @L180
    lda a:FILLCOLOR
    ldx SCREENTYPE
    cpx #$01
    beq @L190                           ; but in mode 1 it is not drawn
    sta a:PENCOLOR
@L180:
    jsr PLOT_PIXEL
@L190:
    jsr PIXEL_RIGHT
    pla
    sta a:PENCOLOR
    ldx BITINDEX
    inx
    cpx #$08
    bne @L160
    ldx #$00
    inc BYTEINDEX
    ldy BYTEINDEX
    lda (SOURCE),y
    sta SRCBITS
    jmp @L160
@L200:
    lda #$01                            ; a character, and Character Set was used in graphics mode 3?
    bit CHARFLAGS
    beq @L210
    bvc @L210
    lda CHARFLAGS
    eor #$02                            ; draw every row but the first again
    sta CHARFLAGS
    and #$02
    bne @L210
    jmp @L110
@L210:
    clc                                 ; the next row
    lda SOURCE
    adc a:BM_ROWBYTES
    sta SOURCE
    lda SOURCE+1
    adc a:BM_ROWBYTES+1
    sta SOURCE+1
    dec BMY
    jmp @L110

; ---------------------------------------------------------------------------------------------------------------------
; Clipping
; ---------------------------------------------------------------------------------------------------------------------

;; Clips a line to the viewport.
;; In: LINE_START = the start's X and Y, LINE_END = the end's
;; Out: carry = set when no part of the line is inside the viewport; clear with LINE_START and LINE_END moved to the
;;   ends of the part inside
;; Uses: A, X, Y, POINTS..LINE_END+4
;; See: <OUTCODE>, <FIND_EDGE>
CLIP_LINE:
    ldy #LINE_START-POINTS
    jsr OUTCODE
    sta LINE_START+4
    ldy #LINE_END-POINTS
    jsr OUTCODE
    sta LINE_END+4
@L010:
    lda LINE_END+4                      ; both inside?
    ora LINE_START+4
    and #$0F
    bne @L020
    clc
    rts
@L020:
    lda LINE_START+4                    ; both beyond one edge?
    and LINE_END+4
    and #$0F
    beq @L040
    sec
@L030:
    rts
@L040:
    lda LINE_START+4                    ; move the start in
    and #$0F
    beq @L050
    ldx #SEG_A-POINTS
    ldy #LINE_START-POINTS
    jsr COPY_POINT
    ldx #SEG_B-POINTS
    ldy #LINE_END-POINTS
    jsr COPY_POINT
    jsr FIND_EDGE
    bcs @L030
    ldx #LINE_START-POINTS
    ldy #MIDPOINT-POINTS
    jsr COPY_POINT
    beq @L010
@L050:
    lda LINE_END+4                      ; move the end in
    and #$0F
    beq @L010
    ldx #SEG_A-POINTS
    ldy #LINE_END-POINTS
    jsr COPY_POINT
    ldx #SEG_B-POINTS
    ldy #LINE_START-POINTS
    jsr COPY_POINT
    jsr FIND_EDGE
    bcs @L030
    ldx #LINE_END-POINTS
    ldy #MIDPOINT-POINTS
    jmp COPY_POINT

;; Finds where a segment from a point outside the viewport enters it, by halving the segment.
;;
;; It returns, carry clear, as soon as both ends are beyond the same edge, leaving MIDPOINT outside, so that
;; <CLIP_LINE> rejects the line.
;; In: SEG_A = the end outside, SEG_B = the other end, each with its <OUTCODE>
;; Out: carry = set when the segment never enters, MIDPOINT = the point on the edge when carry is clear
;; Uses: A, X, Y, SEG_A, SEG_B, MIDPOINT, ROUNDX, ROUNDY, INSIDE
FIND_EDGE:
    lda SEG_A+4
    eor SEG_B+4
    and SEG_A+4
    asl a
    asl a
    asl a
    asl a
    sta INSIDE
    and SEG_B+4
    beq @L020
    lda SEG_B+4
    and #$0F
    bne @L010
    ldx #MIDPOINT-POINTS
    ldy #SEG_B-POINTS
    clc
    jmp COPY_POINT
@L010:
    sec
    rts
@L020:
    sta ROUNDX
    sta ROUNDY
@L030:
    rol ROUNDX                          ; MIDPOINT = (SEG_A + SEG_B) / 2, X then Y
    lda SEG_A
    adc SEG_B
    sta MIDPOINT
    lda SEG_A+1
    adc SEG_B+1
    bvs @L040
    cmp #$80
@L040:
    ror a
    sta MIDPOINT+1
    ror MIDPOINT
    ror ROUNDX
    rol ROUNDY
    lda SEG_A+2
    adc SEG_B+2
    sta MIDPOINT+2
    lda SEG_A+3
    adc SEG_B+3
    bvs @L050
    cmp #$80
@L050:
    ror a
    sta MIDPOINT+3
    ror MIDPOINT+2
    ror ROUNDY
    ldy #MIDPOINT-POINTS
    jsr OUTCODE
    sta MIDPOINT+4
    and SEG_A+4
    and #$0F
    beq @L070
    ldx #SEG_A-POINTS
    jsr COPY_POINT
    lda SEG_A+4
    and SEG_B+4
    and #$0F
    beq @L030
@L060:
    clc
    rts
@L070:
    lda MIDPOINT+4
    and INSIDE
    bne @L060
    ldx #SEG_B-POINTS
    jsr COPY_POINT
    beq @L030

;; Classifies a point against the viewport.
;; In: Y = the point's offset from <POINTS>
;; Out: A = bit 0: left of the viewport, 1: right of it, 2: below it, 3: above it, 4: on the left edge, 5: on the
;;   right edge, 6: on the bottom edge, 7: on the top edge
;; Uses: X
OUTCODE:
    lda #$00
    ldx POINTS+1,y
    bmi @L060
    cpx a:VPLEFT+1
    bcc @L060
    bne @L020
    ldx POINTS,y
    cpx a:VPLEFT
    bcc @L060
    beq @L050
@L010:
    ldx POINTS+1,y
@L020:
    cpx a:VPRIGHT+1
    bcc @L070
    bne @L030
    ldx POINTS,y
    cpx a:VPRIGHT
    bcc @L070
    beq @L040
@L030:
    ora #$02
    bne @L070
@L040:
    ora #$20
    bne @L070
@L050:
    ora #$10
    bne @L010
@L060:
    ora #$01
@L070:
    ldx POINTS+3,y
    bmi @L120
    bne @L090
    ldx POINTS+2,y
    cpx a:VPBOTTOM
    bcc @L120
    beq @L110
@L080:
    cpx a:VPTOP
    beq @L100
    bcc @L130
@L090:
    ora #$08
    rts
@L100:
    ora #$80
    rts
@L110:
    ora #$40
    bne @L080
@L120:
    ora #$04
@L130:
    rts

;; Copies a five-byte point.
;; In: X = the destination's offset from <POINTS>, Y = the source's
;; Out: zero = set
;; Uses: A, X, Y, COPYCOUNT
COPY_POINT:
    lda #$05
    sta COPYCOUNT
@L010:
    lda a:POINTS,y
    sta POINTS,x
    inx
    iny
    dec COPYCOUNT
    bne @L010
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Screen addresses
; ---------------------------------------------------------------------------------------------------------------------

;; Points <ROW> at a point's screen row, in the mode's first page.
;; In: Y = the point's offset from <POINTS>; its Y is 0-191, counting up from the bottom
;; Uses: A, X
;; Keeps: Y
SET_ROW:
    tya
    tax
    lda #191                            ; the row from the top
    sec
    sbc POINTS+2,x
    pha
    lsr a
    lsr a
    lsr a
    tax
    pla                                 ; the row within its group of eight
    asl a
    asl a
    and #$1C
    ora PAGE
    ora ROWHI,x
    sta ROW+1
    lda ROWLO,x
    sta ROW
    rts

;; Finds the byte and bits of a point's X on the current row, and in mode 2 moves <ROW> to the page the dot is in.
;;
;; For an X of 507-511, the division loses a carry and gives the dot 255 to the left, 252-256. Later releases don't.
;; In: A = the point's offset from <POINTS>, ROW = its row in the first page
;; Out: COLUMN/MASK/MASK2/PHASE = the dot (MASK2 and PHASE for mode 3)
;; Uses: A, X, Y
SET_COLUMN:
    tax
    lda SCREENTYPE
    lsr a                               ; carry = modes 2 and 3, negative = modes 1 and 3
    ror a
    php
    sec                                 ; divide X by 7: A = the remainder - 7, Y = the quotient
    lda POINTS,x
    ldy POINTS+1,x
    beq @L030
    dey
    beq @L010
    ldy #$48
    adc #$01
    bcc @L020
@L010:
    ldy #$23
    adc #$04
@L020:
    iny
@L030:
    sbc #$07
    bcs @L020
    tax
    tya
    ldy a:BITMASKS-$F9,x                ; the dot's bit
    sty MASK
    plp
    bcc @L040
    bpl @L050
    asl a                               ; mode 3: two bytes to each seven dots
    ldy a:PIXEL140_B-$F9,x
    sty MASK2
    ldy a:PIXEL140_A-$F9,x
    sty MASK
    stx PHASE
    cpx #$FD
    adc #$00
@L040:
    sta COLUMN
    rts
@L050:
    lsr a                               ; mode 2: even bytes in the first page, odd in the second
    sta COLUMN
    bcc @L060
    jsr OTHER_PAGE
@L060:
    rts

;; Moves <ROW> one screen row up or down.
;; In: negative = set to move up, clear to move down
;; Uses: A
;; Keeps: X, Y
;; See: <ROW_DOWN>
ROW_STEP:
    bpl ROW_DOWN
    clc                                 ; up
    lda ROW+1
    bit LINE_BITS
    bne @L050
    asl ROW
    bcs @L030
    bit GROUP_BITS
    beq @L010
    adc #$1F
    sec
    bcs @L040
@L010:
    adc #$23
    pha
    lda ROW
    adc #$B0
    bcs @L020
    adc #$F0
@L020:
    sta ROW
    pla
    bcs @L040
@L030:
    adc #$1F
@L040:
    ror ROW
@L050:
    adc #$FC
ROW_STEP_6:
    sta ROW+1
    rts

; retrocore: ignore=keeps:X,keeps:Y -- the ROR takes back bit 0 of ROW, which the ASL cleared, so the last BCC is taken
;; Moves <ROW> one screen row down.
;; Uses: A
;; Keeps: X, Y
ROW_DOWN:
    clc                                 ; the next row of the group
    lda ROW+1
    adc #$04
    bit LINE_BITS
    bne ROW_STEP_6
    asl ROW
    bcc @L020
    adc #$E0
    clc
    bit THIRD_BIT
    beq @L030
    lda ROW
    adc #$50
    eor #$F0
    beq @L010
    eor #$F0
@L010:
    sta ROW
    lda ROW+1
    and #$E0
    bcc @L030
@L020:
    adc #$E0
@L030:
    ror ROW
    bcc ROW_STEP_6                      ; always

;; Moves the current dot one left or right.
;; In: overflow = set to move left, clear to move right, Y = COLUMN
;; Out: Y = COLUMN
;; Uses: A, X, MASK, MASK2, PHASE, ROW
COLUMN_STEP:
    bvs PIXEL_LEFT
    jmp PIXEL_RIGHT

;; Moves the current dot one left; at the left edge of the screen it stays.
;; In: Y = COLUMN
;; Out: Y = COLUMN, COLUMN/MASK/MASK2/PHASE = the new dot, ROW = its row, in the other page when mode 2 changes page
;; Uses: A, X
PIXEL_LEFT:
    ldx SCREENTYPE
    cpx #$02
    beq PIXEL_LEFT_5
    bcs PIXEL_LEFT_6
    lsr MASK
    bcc PIXEL_LEFT_4
    dey
    bpl PIXEL_LEFT_3
PIXEL_LEFT_1:
    rol MASK
    sec
    iny
    sty COLUMN
    rts
PIXEL_LEFT_2:
    ldy #$27
PIXEL_LEFT_3:
    lda #$40
    sta MASK
    sty COLUMN
PIXEL_LEFT_4:
    rts
PIXEL_LEFT_5:
    lsr MASK
    bcc PIXEL_LEFT_4
    jsr OTHER_PAGE_1
    lda #$40
    sta MASK
    bcc PIXEL_LEFT_4
    dey
    sty COLUMN
    bpl PIXEL_LEFT_4
    jsr OTHER_PAGE_1                    ; the left edge of the screen: stay
    sec
    bcs PIXEL_LEFT_1
PIXEL_LEFT_6:
    ldx PHASE
    dex
    cpx #$F9
    bcs @L020
    ldx #$FF
    dey
    bpl @L010
    ldy #$00
    ldx #$F9
@L010:
    sty COLUMN
@L020:
    stx PHASE
    lda a:PIXEL140_A-$F9,x
    sta MASK
    bpl @L030
    dey                                 ; its first-page byte is the next one
    sty COLUMN
@L030:
    lda a:PIXEL140_B-$F9,x
    sta MASK2
    rts

;; Moves the current dot one right; at the right edge of the screen it stays.
;; In: Y = COLUMN
;; Out: Y = COLUMN, COLUMN/MASK/MASK2/PHASE = the new dot, ROW = its row, in the other page when mode 2 changes page
;; Uses: A, X
PIXEL_RIGHT:
    ldx SCREENTYPE
    cpx #$02
    beq @L030
    bcs @L040
    asl MASK
    bpl @L020
    iny
    cpy #$28
    bcc @L010
    jmp PIXEL_LEFT_2
@L010:
    lda #$01
    sta MASK
    sty COLUMN
@L020:
    rts
@L030:
    asl MASK
    bpl @L020
    jsr OTHER_PAGE
    lda #$01
    sta MASK
    bcs @L020
    iny
    sty COLUMN
    cpy #$28
    bcc @L020
    jsr OTHER_PAGE_1                    ; the right edge of the screen: stay
    jmp PIXEL_LEFT_2
@L040:
    ldx PHASE
    cpx #$FC
    bne @L050
    iny
@L050:
    inx
    bne @L060
    ldx #$F9
    iny
    cpy #$28
    bcc @L060
    ldx #$FF
    ldy #$27
@L060:
    sty COLUMN
    stx PHASE
    lda a:PIXEL140_B-$F9,x
    sta MASK2
    lda a:PIXEL140_A-$F9,x
    sta MASK
    rts

;; Moves <ROW> to the same row of the mode's other page, 8K away.
;; Entry: OTHER_PAGE_1 = with carry set already
;; Out: carry = set when that is the second page
;; Uses: A
;; Keeps: X, Y
OTHER_PAGE:
    sec
OTHER_PAGE_1:
    lda PAGE
    adc #$1F
    eor ROW+1
    eor PAGE
    cmp ROW+1
    sta ROW+1
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Lines
; ---------------------------------------------------------------------------------------------------------------------

;; Draws a line's dots after its first, which must be the current dot.
;;
;; It steps along the longer direction one dot at a time, stepping the other when the error term runs out. The line
;; must fit the screen, so its rows fit in a byte.
;; In: LINE_START/LINE_END = the clipped line
;; Uses: A, X, Y, LINE_DIR, LINE_DX, LINE_DY, STEPS, LINE_ERR
TRACE_LINE:
    sec
    lda LINE_END
    sbc LINE_START
    pha
    lda LINE_END+1
    sbc LINE_START+1
    sta LINE_DIR
    bcs @L010
    pla
    eor #$FF
    adc #$01
    pha
    lda #$00
    sbc LINE_DIR
@L010:
    sta LINE_DX+1
    pla
    sta LINE_DX
    sec
    lda LINE_END+2
    sbc LINE_START+2
    bcs @L020
    eor #$FF
    adc #$01
@L020:
    sta LINE_DY
    ror LINE_DIR
    ldy COLUMN
    ldx LINE_DX+1
    bne @L030
    cmp LINE_DX
    bcs @L070
@L030:
    stx STEPS+1
    txa
    lsr a
    sta LINE_ERR+1
    lda LINE_DX
    bne @L040
    dec STEPS+1
@L040:
    sta STEPS
    ror a
    sta LINE_ERR
@L050:
    lda LINE_ERR                        ; mostly across
    sec
    sbc LINE_DY
    sta LINE_ERR
    bcs @L060
    dec LINE_ERR+1
    bpl @L060
    adc LINE_DX
    sta LINE_ERR
    lda LINE_ERR+1
    adc LINE_DX+1
    sta LINE_ERR+1
    lda LINE_DIR
    jsr ROW_STEP
@L060:
    bit LINE_DIR
    jsr COLUMN_STEP
    jsr PLOT_PIXEL
    dec STEPS
    bne @L050
    dec STEPS+1
    bpl @L050
    rts
@L070:
    sta STEPS                           ; mostly up or down
    tax
    beq @L100
    lsr a
    sta LINE_ERR+1
@L080:
    lda LINE_ERR+1
    sec
    sbc LINE_DX
    sta LINE_ERR+1
    bcs @L090
    adc LINE_DY
    sta LINE_ERR+1
    bit LINE_DIR
    jsr COLUMN_STEP
@L090:
    lda LINE_DIR
    jsr ROW_STEP
    jsr PLOT_PIXEL
    dec STEPS
    bne @L080
@L100:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Drawing dots
; ---------------------------------------------------------------------------------------------------------------------

;; Draws the dot at a point.
;; In: Y = the point's offset from <POINTS>
;; Out: Y = COLUMN
;; Uses: A, X
PLOT_AT:
    jsr SET_ROW
    tya
    jsr SET_COLUMN
    ldy COLUMN

;; Draws the current dot in the pen color, through the transfer mode and, but for mode 1, the color operator table.
;; In: Y = COLUMN
;; Out: Y = COLUMN
;; Uses: A, X
PLOT_PIXEL:
    ldx SCREENTYPE
    cpx #$01
    beq PLOT_COLOR280
    cpx #$03
    beq PLOT_140
    jsr OPERATE
    beq @L010
    lda #$7F
@L010:
    jmp TRANSFER

;; Mode 1: writes the pen color to the foreground nibble of the dot's color byte, through the transfer mode, and sets
;; the dot's bit.
;;
;; It doesn't use the color operator table, so in mode 1 only <CLEAR_VIEWPORT> does.
;; In: Y = COLUMN
;; Uses: A, NIBBLE
;; Keeps: Y
PLOT_COLOR280:
    jsr OTHER_PAGE                      ; the color byte
    lda #$00                            ; the foreground nibble, though nothing looks
    sta NIBBLE
    lda a:PENCOLOR
    asl a
    asl a
    asl a
    asl a
    bit DRAWFLAGS
    bpl @L010
    eor #$F0
@L010:
    bit OPERATION
    bmi @L030
    bvs @L020
    eor (ROW),y
    and #$F0
    eor (ROW),y
    bvc @L050
@L020:
    ora (ROW),y
    bvs @L050
@L030:
    bvs @L040
    eor (ROW),y
    bvc @L050
@L040:
    eor #$0F
    and (ROW),y
@L050:
    sta (ROW),y
    jsr OTHER_PAGE
    lda (ROW),y                         ; the dot's bit
    ora MASK
    and #$7F
    sta (ROW),y
    rts

;; Mode 3: writes the dot's four color bits into its two bytes.
;; In: Y = COLUMN
;; Out: Y = COLUMN
;; Uses: A, X, PAGEA_BITS
PLOT_140:
    jsr OPERATE
    jsr SPLIT_140
    bit MASK
    pha
    php
    bpl @L010
    iny
@L010:
    lda PAGEA_BITS
    jsr TRANSFER
    plp
    bpl @L020
    dey
@L020:
    jsr OTHER_PAGE                      ; the second page
    ldx MASK
    stx PAGEA_BITS
    lda MASK2
    sta MASK
    pla
    jsr TRANSFER
    lda PAGEA_BITS
    sta MASK
    jmp OTHER_PAGE

;; Writes bits of a byte of <ROW> through the transfer mode.
;;
;; BIC goes wrong here: it inverts the color once too often, so it ANDs the screen with the color instead of clearing
;; the color's bits. Mode 1's color bytes, which don't come here, get it right (<PLOT_COLOR280>).
;; In: A = the bits; only <MASK>'s count, Y = the byte
;; Uses: A
;; Keeps: X, Y
TRANSFER:
    bit DRAWFLAGS
    bpl @L010
    eor #$7F
@L010:
    bit OPERATION
    bpl @L020
    bvc @L030
    and MASK                            ; AND with the color, for it is inverted twice
    eor #$7F
    and (ROW),y
    jmp @L040
@L020:
    bvs @L050
    eor (ROW),y
@L030:
    and MASK
    eor (ROW),y
@L040:
    and #$7F
    sta (ROW),y
    rts
@L050:
    and MASK
    ora (ROW),y
    jmp @L040

; ---------------------------------------------------------------------------------------------------------------------
; Reading dots
; ---------------------------------------------------------------------------------------------------------------------

;; Reads the color of the current dot.
;; In: Y = COLUMN
;; Out: Y = COLUMN, A = the color: 0 or 15 in the black and white modes, the foreground or background nibble in mode 1
;; Uses: X
READ_PIXEL:
    lda SCREENTYPE
    tax
    cmp #$03
    beq READ_140
    lda (ROW),y
    and MASK
    pha
    txa
    lsr a
    pla
    bcs @L020
    beq @L010
    lda #$0F
@L010:
    rts
@L020:
    tax
    jsr OTHER_PAGE
    lda (ROW),y
    pha
    jsr OTHER_PAGE
    pla
    cpx #$00
    beq @L030
    lsr a
    lsr a
    lsr a
    lsr a
    rts
@L030:
    and #$0F
    rts

;; Mode 3: reads the current dot's four color bits from its two bytes.
;; In: Y = COLUMN
;; Out: A = the color, Y = COLUMN
;; Uses: X, PAGEA_BITS
READ_140:
    bit MASK
    php
    bpl @L010
    iny
@L010:
    lda (ROW),y
    and #$7F
    and MASK
    sta PAGEA_BITS
    jsr OTHER_PAGE
    plp
    bpl @L020
    dey
@L020:
    lda (ROW),y
    and MASK2
    tax
    jsr OTHER_PAGE
    txa
    and #$7F
    ldx PHASE
    inx
    bne @L030
    lsr a
    lsr a
    lsr a
    rts
@L030:
    inx
    bne @L040
    rol PAGEA_BITS
    rol PAGEA_BITS
    rol a
    rts
@L040:
    inx
    bne @L050
    lda PAGEA_BITS
    lsr a
    lsr a
    rts
@L050:
    inx
    bne @L060
    rol a
    rol a
    rol PAGEA_BITS
    rol a
    rol PAGEA_BITS
    lda PAGEA_BITS
    rts
@L060:
    inx
    bne @L070
    lsr a
    rts
@L070:
    inx
    bne @L080
    asl PAGEA_BITS
    asl PAGEA_BITS
    rol a
    asl PAGEA_BITS
    rol a
    asl PAGEA_BITS
    rol a
    rts
@L080:
    lda PAGEA_BITS
    rts

;; Mode 3: spreads a color over the current dot's bits of its two bytes.
;; In: A = the color, 0-15
;; Out: PAGEA_BITS = the bits for the first page's byte, A = those for the second's
;; Uses: X
;; Keeps: Y
SPLIT_140:
    ldx PHASE
    inx
    bne @L010
    stx PAGEA_BITS
    asl a
    asl a
    asl a
    rts
@L010:
    inx
    bne @L020
    lsr a
    tax
    lda #$00
    ror a
    ror a
    sta PAGEA_BITS
    txa
    rts
@L020:
    inx
    bne @L030
    asl a
    asl a
    sta PAGEA_BITS
    txa
    rts
@L030:
    inx
    bne @L040
    stx PAGEA_BITS
    lsr a
    ror PAGEA_BITS
    lsr a
    ror PAGEA_BITS
    lsr PAGEA_BITS
    tax
    lda PAGEA_BITS
    stx PAGEA_BITS
    rts
@L040:
    inx
    bne @L050
    asl a
    stx PAGEA_BITS
    rts
@L050:
    inx
    bne @L060
    stx PAGEA_BITS
    lsr a
    ror PAGEA_BITS
    lsr a
    ror PAGEA_BITS
    lsr a
    ror PAGEA_BITS
    lsr PAGEA_BITS
    rts
@L060:
    sta PAGEA_BITS
    lda #$00
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The color operator table
; ---------------------------------------------------------------------------------------------------------------------

;; Gives the color to draw: the pen color, or the color operator table's for it over the screen's color.
;;
;; It looks in the table only for a pen color whose row has changed, but looks it up in the wrong half: for color 1 it
;; checks whether color 9's row has changed, and for 9, color 1's (<COLORS_LOW>).
;; In: Y = COLUMN, DRAWFLAGS = bit 6 set when the table has changed; in mode 1, ROW = the color page and NIBBLE = bit 0
;;   set for the background nibble
;; Out: A = the color, zero = set for color 0, Y = COLUMN
;; Uses: X, SCRNCOLOR, NIBBLE, PAGEA_BITS
OPERATE:
    bit DRAWFLAGS
    bvs @L020                           ; the table has changed
@L010:
    lda a:PENCOLOR
    rts
@L020:
    lda a:PENCOLOR
    cmp #$08
    bcs @L030
    tax
    lda a:COLORS_HIGH                   ; colors 8-15: see COLORS_LOW
    bvs @L040
@L030:
    and #$07
    tax
    lda a:COLORS_LOW                    ; colors 0-7
@L040:
    and BITMASKS,x
    beq @L010
    lda SCREENTYPE                      ; the screen color
    cmp #$01
    beq @L050
    cmp #$03
    beq @L070
    lda (ROW),y
    and MASK
    beq @L080
    lda #$0F
    bne @L080
@L050:
    lda (ROW),y
    lsr NIBBLE
    bcs @L060
    lsr a                               ; never reached: nothing asks for the foreground
    lsr a
    lsr a
    lsr a
    bvs @L080
@L060:
    and #$0F
    bvs @L080
@L070:
    jsr READ_140
@L080:
    sta SCRNCOLOR
    lda a:PENCOLOR
    asl a
    asl a
    asl a
    lsr SCRNCOLOR
    ora SCRNCOLOR
    tax
    lda a:COLORTABLE,x
    bcs @L090
    lsr a
    lsr a
    lsr a
    lsr a
    rts
@L090:
    and #$0F
    rts
