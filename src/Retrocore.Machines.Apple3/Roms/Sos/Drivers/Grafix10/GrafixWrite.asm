; ---------------------------------------------------------------------------------------------------------------------
; Writing
; ---------------------------------------------------------------------------------------------------------------------

;; D_WRITE: draws the buffer's characters and carries out its control codes.
;;
;; A control code's bytes may be split across writes: <PENDING> keeps the code until they have all arrived. Unlike later
;; releases, it does not check that SOS has set aside the graphics memory (GRSIZE).
;; In: BUFFER = the buffer, through extended addressing, REQCNT = the number of bytes
;; Uses: A, X, Y, BUFFER, WRITTEN
;; Errors: XNOTOPEN
;; See: <WRITE_BYTE>
GR_WRITE:
    bit a:OPENFLG
    bmi @L010
    jmp NOTOPEN
@L010:
    jsr LOAD_ZPAGE
    lda #$00
    sta WRITTEN
    sta WRITTEN+1
@L020:
    lda WRITTEN+1
    cmp REQCNT+1
    bcc @L030
    lda WRITTEN
    cmp REQCNT
    bcc @L030
    jmp SAVE_ZPAGE
@L030:
    ldy #$00
    lda (BUFFER),y
    inc BUFFER
    bne @L040
    inc BUFFER+1                        ; past $FFFF: on to the next bank pair
    bne @L040
    ldx #$80
    stx BUFFER+1
    inc SXPAGE+BUFFER+1
@L040:
    inc WRITTEN
    bne @L050
    inc WRITTEN+1
@L050:
    jsr WRITE_BYTE
    jmp @L020

;; Takes one byte written to the driver: a byte of a pending control code, a control code, or a character to draw.
;; In: A = the byte
;; Uses: A, X, Y, PENDING, ARGINDEX, ARGS
;; See: <ARGCOUNTS>, <DISPATCH_CODE>, <DRAW_CHAR>
WRITE_BYTE:
    ldx a:PENDING
    beq @L020
    ldy a:ARGINDEX
    sta a:ARGS-1,y
    iny                                 ; all of the code's bytes?
    tya
    cmp ARGCOUNTS,x
    bcs @L010
    sty a:ARGINDEX
    rts
@L010:
    lda a:PENDING
    ldy #$00
    sty a:PENDING
    sty a:ARGINDEX
    jmp DISPATCH_CODE
@L020:
    cmp #$20
    bcc @L030
    jmp DRAW_CHAR
@L030:
    tax
    lda ARGCOUNTS,x
    beq @L040
    stx a:PENDING                       ; a code with bytes to come
    cmp #$01
    beq @L010
    lda #$01
    sta a:ARGINDEX
@L040:
    rts

;; For each control character, the number of bytes it takes, itself included: 0 = ignored, 1 = carried out at once.
ARGCOUNTS:
    .byte 0                                 ; 0: ignored
    .byte 1                                 ; 1: Reset Viewport
    .byte 9                                 ; 2: Set Viewport, 8 bytes
    .byte 6                                 ; 3: Character Set, 5 bytes
    .byte 14                                ; 4: Drawblock, 13 bytes
    .byte 0                                 ; 5: ignored
    .byte 0                                 ; 6: ignored
    .byte 0                                 ; 7: ignored
    .byte 0                                 ; 8: ignored
    .byte 0                                 ; 9: ignored
    .byte 1                                 ; 10: Pen Line Feed
    .byte 0                                 ; 11: ignored
    .byte 0                                 ; 12: ignored
    .byte 1                                 ; 13: Pen Return
    .byte 1                                 ; 14: Turn Screen Off
    .byte 1                                 ; 15: Turn Screen On
    .byte 2                                 ; 16: Graphics Mode, 1 byte
    .byte 1                                 ; 17: Reset Color Operator Table
    .byte 6                                 ; 18: Set Color Operator Table, 5 bytes
    .byte 2                                 ; 19: Pen Color, 1 byte
    .byte 2                                 ; 20: Fill Color, 1 byte
    .byte 2                                 ; 21: Transfer Mode, 1 byte
    .byte 0                                 ; 22: ignored
    .byte 0                                 ; 23: ignored
    .byte 5                                 ; 24: Draw Line, 4 bytes
    .byte 5                                 ; 25: Plot Point, 4 bytes
    .byte 5                                 ; 26: Move Pen, 4 bytes
    .byte 0                                 ; 27: ignored
    .byte 1                                 ; 28: Clear Viewport
    .byte 0                                 ; 29: ignored
    .byte 0                                 ; 30: ignored
    .byte 0                                 ; 31: ignored

; ---------------------------------------------------------------------------------------------------------------------
; Characters
; ---------------------------------------------------------------------------------------------------------------------

;; Draws a character at the pen, its top-left corner at the pen, and moves the pen right by the cell's width.
;;
;; Characters 128-255 are drawn as the character set's 0-127. Every character has eight bytes in the set, whatever the
;; cell's size.
;; In: A = the character, 32-255
;; Uses: A, X, Y, SOURCE, BM_ROWBYTES..BM_HEIGHT+1, PENX
;; See: <DRAW_BITMAP>
DRAW_CHAR:
    ldx #$00
    stx SOURCE+1                        ; eight bytes to a character
    and #$7F
    asl a
    rol SOURCE+1
    asl a
    rol SOURCE+1
    asl a
    rol SOURCE+1
    clc
    adc a:FONT
    sta SOURCE
    lda SOURCE+1
    adc a:FONT+1
    sta SOURCE+1
    lda a:FONT+2
    sta SXPAGE+SOURCE+1
    lda a:CHARROW
    sta a:BM_ROWBYTES
    stx a:BM_ROWBYTES+1
    stx a:BM_SKIPX
    stx a:BM_SKIPX+1
    stx a:BM_SKIPY
    stx a:BM_SKIPY+1
    lda a:CHARWIDTH
    sta a:BM_WIDTH
    stx a:BM_WIDTH+1
    lda a:CHARHEIGHT
    sta a:BM_HEIGHT
    stx a:BM_HEIGHT+1
    inc CHARFLAGS                       ; a character, not a block
    jsr DRAW_BITMAP                     ; then move the pen past it
    clc
    lda a:PENX
    adc a:CHARWIDTH
    sta a:PENX
    lda a:PENX+1
    adc #$00
    sta a:PENX+1
    rts

; ---------------------------------------------------------------------------------------------------------------------
; The control codes
; ---------------------------------------------------------------------------------------------------------------------

;; Carries out a control code whose bytes have all arrived.
;; In: A = the code, 0-31, ARGS = its bytes
;; See: <CODE_TABLE>
DISPATCH_CODE:
    asl a
    tay
    lda CODE_TABLE+1,y
    pha
    lda CODE_TABLE,y
    pha
    rts

;; The routine for each control code, less 1, for RTS.
CODE_TABLE:
    .word IGNORE_CODE-1                     ; 0: ignored
    .word RESET_VIEWPORT-1                  ; 1: Reset Viewport
    .word SET_VIEWPORT-1                    ; 2: Set Viewport
    .word SET_FONT-1                        ; 3: Character Set
    .word DRAWBLOCK-1                       ; 4: Drawblock
    .word IGNORE_CODE-1                     ; 5: ignored
    .word IGNORE_CODE-1                     ; 6: ignored
    .word IGNORE_CODE-1                     ; 7: ignored
    .word IGNORE_CODE-1                     ; 8: ignored
    .word IGNORE_CODE-1                     ; 9: ignored
    .word PEN_LINEFEED-1                    ; 10: Pen Line Feed
    .word IGNORE_CODE-1                     ; 11: ignored
    .word IGNORE_CODE-1                     ; 12: ignored
    .word PEN_RETURN-1                      ; 13: Pen Return
    .word SCREEN_OFF-1                      ; 14: Turn Screen Off
    .word SCREEN_ON-1                       ; 15: Turn Screen On
    .word SET_GMODE-1                       ; 16: Graphics Mode
    .word RESET_COLORS-1                    ; 17: Reset Color Operator Table
    .word SET_COLORS-1                      ; 18: Set Color Operator Table
    .word SET_PENCOLOR-1                    ; 19: Pen Color
    .word SET_FILLCOLOR-1                   ; 20: Fill Color
    .word SET_XFER-1                        ; 21: Transfer Mode
    .word IGNORE_CODE-1                     ; 22: ignored
    .word IGNORE_CODE-1                     ; 23: ignored
    .word DRAW_LINE-1                       ; 24: Draw Line
    .word PLOT_POINT-1                      ; 25: Plot Point
    .word MOVE_PEN-1                        ; 26: Move Pen
    .word IGNORE_CODE-1                     ; 27: ignored
    .word CLEAR_VIEWPORT-1                  ; 28: Clear Viewport
    .word IGNORE_CODE-1                     ; 29: ignored
    .word IGNORE_CODE-1                     ; 30: ignored
    .word IGNORE_CODE-1                     ; 31: ignored

;; A control character the driver ignores.
IGNORE_CODE:
    rts

;; Graphics Mode (16): changes the graphics mode.
;; In: ARGS = the mode; bits 0-2 count
;; See: <APPLY_STATE>
SET_GMODE:
    lda a:ARGS
    sta a:GMODE
    jmp APPLY_STATE

;; Transfer Mode (21): changes the transfer mode.
;;
;; It stores the whole byte, so it also clears the driver's own bits of <XFERMODE>: a color operator table that was
;; changed goes out of use, and <DRAW_BITMAP> takes any character set for the system's.
;; In: ARGS = the mode: 0-3 store, OR, XOR, BIC (see <TRANSFER>)
SET_XFER:
    lda a:ARGS
    sta a:XFERMODE
    jmp APPLY_STATE

;; Turn Screen Off (14): gives the screen to the graphics driver with the video off; the picture stays.
;; Uses: A, X, Y
SCREEN_OFF:
    lda a:GMODE
    and #$07
    ora #$40
    sta SCRNMODE
    jmp APPLY_STATE

;; Turn Screen On (15): gives the screen to the graphics driver and shows the graphics mode.
;; Uses: A, X, Y
SCREEN_ON:
    lda a:GMODE
    and #$07
    ora #$C0
    sta SCRNMODE
    jmp APPLY_STATE

;; Pen Line Feed (10): moves the pen down by the character cell's height.
;;
;; It takes the byte after <CHARHEIGHT> as the height's high byte, but that is the color operator table's first: the
;; results of pen color 0 over screen colors 0 and 1. When either is not 0, the pen goes far off the screen.
;; Uses: A
PEN_LINEFEED:
    sec
    lda a:PENY
    sbc a:CHARHEIGHT
    sta a:PENY
    lda a:PENY+1
    sbc a:CHARHEIGHT+1                  ; the color table's first byte: 0 unless changed
    sta a:PENY+1
    rts

;; Pen Return (13): moves the pen to the viewport's left edge.
;; Uses: A
PEN_RETURN:
    lda a:VPLEFT
    sta a:PENX
    lda a:VPLEFT+1
    sta a:PENX+1
    rts

;; Character Set (3): changes the character set.
;;
;; A set that is not the system's sets bit 6 of <XFERMODE>, and any set sets bit 5 in 140-dot mode. Going back to the
;; system's doesn't clear bit 6. A reset and Transfer Mode clear both, and Restore Status Table brings back the table's.
;; In: ARGS = the address (low, high, X-byte), the cell's width, its height
SET_FONT:
    ldx #$04
@L010:
    lda a:ARGS,x
    sta a:FONT,x
    dex
    bpl @L010
    lda a:FONT+1                        ; a set in $0C00-$0CFF, X-byte under $80?
    eor #$0C
    bne @L020
    bit a:FONT+2
    bpl @L030
@L020:
    lda #$40                            ; another set
@L030:
    ldx SCREENTYPE
    cpx #$03
    bne @L040
    ora #$20                            ; in mode 3
@L040:
    ora a:XFERMODE
    sta a:XFERMODE
    jmp APPLY_STATE

;; Reset Viewport (1): makes the viewport the whole screen. The pen does not move.
;; Uses: A, X
RESET_VIEWPORT:
    ldx SCREENTYPE
    lda #$00
    sta a:VPLEFT
    sta a:VPLEFT+1
    sta a:VPBOTTOM
    sta a:VPBOTTOM+1
    lda XLIMIT_LO,x
    sta a:VPRIGHT
    lda XLIMIT_HI,x
    sta a:VPRIGHT+1
    lda #<191
    sta a:VPTOP
    lda #>191
    sta a:VPTOP+1
    rts

;; Set Viewport (2): changes the viewport.
;; In: ARGS = the left, right, bottom and top edges, 16 bits each
SET_VIEWPORT:
    ldx #$08
@L010:
    lda a:ARGS-1,x
    sta a:VPLEFT-1,x
    dex
    bne @L010
    jmp APPLY_STATE

;; Reset Color Operator Table (17): goes back to the default table, in which the pen's color replaces any screen
;; color.
;; Uses: A, X, Y
RESET_COLORS:
    lda #$FF                            ; pen color 15
    sec
    ldx #$7F
@L010:
    ldy #$08
@L020:
    sta a:COLORTABLE,x
    dex
    dey
    bne @L020
    sbc #$11                            ; the next pen color down
    bcs @L010
    sty a:COLORS_LOW
    sty a:COLORS_HIGH
    lda a:XFERMODE
    and #$7F
    sta a:XFERMODE
    lda DRAWFLAGS
    and #$80
    sta DRAWFLAGS
    rts

;; Set Color Operator Table (18): sets the result for each pair of a pen color and a screen color in two masks.
;;
;; The masks have their low byte first; later releases take the high byte first.
;; In: ARGS = the pen colors, a 16-bit mask (bit 15 for color 15), ARGS+2 = the screen colors, ARGS+4 = the result color
;; Uses: A, X, Y, ARGS
SET_COLORS:
    lda a:XFERMODE
    ora #$80
    sta a:XFERMODE
    lda DRAWFLAGS
    ora #$40
    sta DRAWFLAGS
    lda a:ARGS
    ora a:COLORS_LOW
    sta a:COLORS_LOW
    lda a:ARGS+1
    ora a:COLORS_HIGH
    sta a:COLORS_HIGH
    lda a:ARGS+4
    and #$0F
    sta a:ARGS+4
    asl a
    asl a
    asl a
    asl a
    ora a:ARGS+4
    sta a:ARGS+4
    clv                                 ; overflow clear: the BVCs below always branch
    ldx #$0F
    lda a:ARGS+1                        ; pen colors 15-8, then 7-0
@L010:
    asl a
    bcc @L070
    pha
    ldy #$0F
    lda a:ARGS+3                        ; screen colors 15-8, then 7-0
@L020:
    asl a
    bcc @L050
    pha
    sty a:ARGS+1
    txa
    pha
    asl a
    asl a
    asl a
    lsr a:ARGS+1                        ; even screen colors in the high nibble
    ora a:ARGS+1
    tax
    lda a:COLORTABLE,x
    eor a:ARGS+4
    bcs @L030
    and #$0F
    bcc @L040
@L030:
    and #$F0
@L040:
    eor a:ARGS+4
    sta a:COLORTABLE,x
    pla
    tax
    pla
@L050:
    dey
    bmi @L060
    cpy #$07
    bne @L020
    lda a:ARGS+2
    bvc @L020
@L060:
    pla
@L070:
    dex
    bmi @L080
    cpx #$07
    bne @L010
    lda a:ARGS
    bvc @L010
@L080:
    rts

;; Pen Color (19): changes the pen color.
;; In: ARGS = the color; bits 0-3 count
;; Uses: A
SET_PENCOLOR:
    lda a:ARGS
    and #$0F
    sta a:PENCOLOR
    rts

;; Fill Color (20): changes the fill color.
;; In: ARGS = the color; bits 0-3 count
;; Uses: A
SET_FILLCOLOR:
    lda a:ARGS
    and #$0F
    sta a:FILLCOLOR
    rts

;; Move Pen (26): moves the pen without drawing.
;; In: ARGS = X, then Y, 16 bits each
;; Uses: A, X, Y, PENX, PENY, ROW..PHASE, DIFF..LINE_END+4
MOVE_PEN:
    ldx #$03
@L010:
    lda a:ARGS,x
    sta a:PENX,x
    sta LINE_END,x
    sta LINE_START,x
    dex
    bpl @L010

;; Makes a point the current dot, when it is inside the viewport.
;; In: LINE_START/LINE_END = the point
;; Uses: A, X, Y, ROW, COLUMN..PHASE, DIFF..LINE_END+4
SET_DOT:
    jsr CLIP_LINE
    bcs @L010
    ldy #LINE_END-POINTS
    jsr SET_ROW
    tya
    jmp SET_COLUMN
@L010:
    rts

;; Plot Point (25): draws a dot, when it is inside the viewport. The pen does not move; in later releases it does.
;; In: ARGS = X, then Y, 16 bits each
;; Uses: A, X, Y, ROW, COLUMN..PHASE, DIFF..LINE_END+4
PLOT_POINT:
    ldx #$03
@L010:
    lda a:ARGS,x
    sta LINE_END,x
    sta LINE_START,x
    dex
    bpl @L010
    jsr CLIP_LINE
    bcs @L020
    ldy #LINE_START-POINTS
    jmp PLOT_AT
@L020:
    rts

;; Draw Line (24): draws a line from the pen to a point, the part inside the viewport, and moves the pen there.
;; In: ARGS = X, then Y, 16 bits each
;; Uses: A, X, Y, PENX, PENY, ROW, COLUMN..PHASE, DIFF..LINE_END+4
;; See: <CLIP_LINE>, <TRACE_LINE>
DRAW_LINE:
    ldx #$03
@L010:
    lda a:PENX,x
    sta LINE_START,x
    lda a:ARGS,x
    sta a:PENX,x
    sta LINE_END,x
    dex
    bpl @L010
    jsr CLIP_LINE
    bcs @L020
    ldy #LINE_START-POINTS
    jsr PLOT_AT
    jmp TRACE_LINE
@L020:
    rts

; ---------------------------------------------------------------------------------------------------------------------
; Clearing the viewport
; ---------------------------------------------------------------------------------------------------------------------

;; Clear Viewport (28): fills the viewport with the fill color, through the transfer mode. The pen does not move.
;;
;; It draws every dot. In mode 1 it writes the background nibble of each color byte, and clears the dots. When the
;; viewport's width is a multiple of 256 dots, each row is cleared 256 dots too far, as far as the screen goes.
;; Uses: A, X, Y, NIBBLE, DOTS, ROWS, BMX, BMY, CLRWIDTH
CLEAR_VIEWPORT:
    lda a:PENCOLOR                      ; draw in the fill color
    pha
    lda a:FILLCOLOR
    sta a:PENCOLOR
    lda a:VPTOP
    sta BMY
    sec
    sbc a:VPBOTTOM
    sta ROWS
    inc ROWS
    lda ROW
    pha
    lda ROW+1
    pha
    ldy #$04
@L010:
    lda a:PAGE,y
    pha
    dey
    bpl @L010
    lda a:VPLEFT
    ldy a:VPLEFT+1
    sta BMX
    sty BMX+1
    sec
    lda a:VPRIGHT
    sbc a:VPLEFT
    sta a:CLRWIDTH                      ; the dots across, for DOTS
    lda a:VPRIGHT+1
    sbc a:VPLEFT+1
    sta CLRWIDTH+1
    inc a:CLRWIDTH
    bne @L020
    inc CLRWIDTH+1
@L020:
    ldy #BMX-POINTS                     ; each row
    jsr SET_ROW
    tya
    jsr SET_COLUMN
    ldy COLUMN
    lda a:CLRWIDTH
    sta DOTS
    lda CLRWIDTH+1
    sta DOTS+1
    ldx SCREENTYPE
    cpx #$01
    beq @L060
@L030:
    jsr PLOT_PIXEL
    jsr PIXEL_RIGHT
    dec DOTS
    bne @L030
    dec DOTS+1
    bpl @L030
@L040:
    dec BMY
    dec ROWS
    bne @L020
    ldy #$00
@L050:
    pla
    sta a:PAGE,y
    iny
    cpy #$05
    bne @L050
    pla
    sta ROW+1
    pla
    sta ROW
    pla
    sta a:PENCOLOR
    rts
@L060:
    jsr OTHER_PAGE                      ; mode 1: the color byte
    lda #$01                            ; the background nibble
    sta NIBBLE
    jsr OPERATE
    bit DRAWFLAGS
    bpl @L070
    eor #$0F
@L070:
    bit OPERATION                       ; store, OR, XOR or BIC
    bmi @L090
    bvs @L080
    eor (ROW),y
    and #$0F
    eor (ROW),y
    bvc @L110
@L080:
    ora (ROW),y
    bvs @L110
@L090:
    bvs @L100
    eor (ROW),y
    bvc @L110
@L100:
    eor #$F0
    and (ROW),y
@L110:
    sta (ROW),y
    jsr OTHER_PAGE
@L120:
    lda MASK                            ; then clear its dots
    eor #$7F
    and (ROW),y
    and #$7F
    sta (ROW),y
    jsr PIXEL_RIGHT
    dec DOTS
    bne @L130
    dec DOTS+1
    bpl @L130
    jmp @L040
@L130:
    lda MASK                            ; on to the next color byte?
    lsr a
    bcc @L120
    jmp @L060
