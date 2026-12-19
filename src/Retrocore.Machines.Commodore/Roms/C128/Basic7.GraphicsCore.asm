; COMMODORE 128 BASIC 7.0: THE GRAPHICS ROUTINES ($9A74-$A07D)

; What the graphics statements share: angles, plotting, lines, bit map addresses, RDOT, the coordinate reader and
; scaling, and setting up and clearing the bit map.

;; Loads a 2-byte angle in degrees from VWORK and computes its sine and cosine magnitudes with GTANG1. Used by CIRCLE,
;; MOVSPR and the angle forms of the graphics statements.
;; In: Y = offset in VWORK of the angle (low byte first)
;; Out: SINVAL, COSVAL = magnitudes of sine and cosine as fractions of 65536 ($FFFF stands for 1), ANGSGN = quadrant
;; 0-3 (only the low two bits matter for large angles)
GETANG:
    JSR SETTWO

;; Entry to GETANG with the angle already in registers. It divides the angle by 90 to get the quadrant and remainder
;; r, then stores sin(r) and sin(90-r) into SINVAL and COSVAL, swapped in the odd quadrants; the signs are applied
;; later by ANGMLT from ANGSGN.
;; In: A = angle low byte, Y = angle high byte (degrees, 0-33023: the loop treats the high byte as signed, so larger
;; angles come out wrong)
;; On exit: SINVAL, COSVAL, ANGSGN as for GETANG.
GTANG1:
    LDX #0
GETAN1:
    INX
    SEC
    SBC #90
    BCS GETAN1
    DEY
    BPL GETAN1
    STX ANGSGN
    PHA
    ADC #90
    JSR GETAN2
    PLA
    CLC
    EOR #$FF
    ADC #1
    DEC ANGSGN

;; Looks up the sine of an angle of 0 to 90 degrees: the ANGVAL entry for the tens digit plus the units digit times
;; the matching INCVAL step (linear interpolation). Stores the result in SINVAL when ANGSGN is odd, else in COSVAL.
;; In: A = angle 0-90, ANGSGN
GETAN2:
    LDX #$FF
GETAN3:
    INX
    SEC
    SBC #10
    BCS GETAN3
    ADC #10
    STA VTEMP1
    TXA
    ASL
    TAX
    LDA ANGVAL+1,X
    LDY ANGVAL,X
GETAN4:
    CLC
    DEC VTEMP1
    BMI GETAN5
    ADC INCVAL+1,X
    PHA
    TYA
    ADC INCVAL,X
    TAY
    PLA
    BCC GETAN4
GETAN5:
    PHA
    LDX #0
    LDA ANGSGN
    LSR
    BCS GETAN6
    LDX #2
GETAN6:
    PLA
    STA SINVAL,X
    TYA
    STA SINVAL+1,X
    RTS

;; Multiplies a signed 2-byte integer by the sine or cosine of the angle set up by GETANG, giving the result its sign
;; from the quadrant in ANGSGN. A trig value of $FF00 or more is treated as exactly 1 and the integer is returned
;; unchanged.
;; In: carry = clear for sine, set for cosine, X = offset in VWORK of the integer, SINVAL, COSVAL, ANGSGN
;; Out: Y/A = signed product (Y high), VWORK+X = absolute value of the integer unless the factor was 1
;; Keeps: X
ANGMLT:
    LDY #SINVAL-VWORK
    BCC ANGM10
    LDY #COSVAL-VWORK
ANGM10:
    LDA ANGSGN
    ADC #2
    LSR
    LSR
    PHP
    JSR SETTWO
    CPY #$FF
    BCC ANGM20
    TXA
    TAY
    JSR SETTWO
    BCS ANGM30
ANGM20:
    JSR TWOBYT
ANGM30:
    PLP
    BCS ANGD20
    JMP INVERT

;; Multiplies the four distances XDIST1, YDIST1, XDIST2, YDIST2 in place by the sine or cosine of the current angle,
;; choosing for each one from the next high bit of A (0 = sine, 1 = cosine). Used by CIRCLE to rotate its radii.
;; In: A = selector bits 7-4 for the four distances, SINVAL, COSVAL, ANGSGN
ANGDST:
    STA ANGCNT
    LDX #XDIST1-VWORK
ANGD10:
    ASL ANGCNT
    JSR ANGMLT
    STA VWORK,X
    TYA
    STA VWORK+1,X
    INX
    INX
    CPX #DISEND-VWORK
    BCC ANGD10
ANGD20:
    RTS

;; The RDOT(n) function: n = 0 returns the pixel cursor's x coordinate (XPOS), 1 its y coordinate (YPOS), 2 the color
;; source of the pixel there (0-1 in hires, 0-3 in multicolor, 0 if the cursor is off the screen). Any other n is an
;; illegal quantity error.
;; In: FAC1 = n
;; Out: FAC1 = result
RDOT:
    JSR CONINT
    CPX #2
    BCC RDOT_POSITION
    BEQ RDOT_COLOR
    JMP FCERR
RDOT_COLOR:
    JSR READPT
    TAY
    BCC RDOT_FLOAT_COLOR
    LDY #0
RDOT_FLOAT_COLOR:
    JMP SNGFLT
RDOT_POSITION:
    TXA
    ASL
    TAX
    LDA XPOS,X
    TAY
    LDA XPOS+1,X
    JMP GIVAYF

;; Draws a line from XPOS/YPOS to XDEST/YDEST with the Bresenham method, plotting every point with GPLOT in the color
;; source COLSEL. Called by DRAW, BOX and CIRCLE, and through the jump table entry JDRAWLN.
;; In: XPOS, YPOS, XDEST, YDEST, COLSEL
;; Out: XPOS/YPOS = XDEST/YDEST (the last point plotted)
DRAWLN:
    LDX #YPOS-VWORK
    LDY #YDEST-VWORK
DRW01:
    LDA #0
    STA XYSGN,X
    STA XYSGN+1,X
    JSR ABSTWO
    BPL DRW02
    DEC XYSGN,X
    DEC XYSGN+1,X
    BNE DRW04
DRW02:
    CMP #0
    BNE DRW03
    CPY #0
    BEQ DRW04
DRW03:
    INC XYSGN,X
DRW04:
    STA XYABS,X
    ASL
    STA FCT,X
    TYA
    STA XYABS+1,X
    ROL
    STA FCT+1,X
    DEX
    DEX
    LDY #XDEST-VWORK
    CPX #XPOS-VWORK
    BEQ DRW01
    LDX #YABS-VWORK
    LDY #XABS-VWORK
    JSR SUBTWO
    LDA #0
    ROL
    ROL
    STA LESSER
    EOR #2
    STA GREATR
    CLC
    LDA #FCT-VWORK
    ADC LESSER
    TAY
    PHA
    EOR #2
    TAX
    JSR SUBTWO
    STA VWORK,X
    TYA
    STA VWORK+1,X
    PLA
    TAY
    CLC
    LDA #XYABS-VWORK
    ADC GREATR
    TAX
    JSR SUBTWO
    STA ERRVAL
    STY ERRVAL+1

;; Main loop of DRAWLN: plot the current point, count down the steps along the major axis, step the minor axis when
;; the error term is not negative, and step the major axis.
DLOOP:
    JSR GPLOT
    LDY GREATR
    SEC
    LDA XYABS,Y
    SBC #1
    STA XYABS,Y
    BCS DRW05
    LDA XYABS+1,Y
    SBC #0
    STA XYABS+1,Y
    BCS DRW05
    RTS
DRW05:
    LDX LESSER
    LDA ERRVAL+1
    BMI DRW06
    JSR DRWINC
    LDX GREATR
DRW06:
    CLC
    LDA ERRVAL
    ADC FCT,X
    STA ERRVAL
    LDA ERRVAL+1
    ADC FCT+1,X
    STA ERRVAL+1
    LDX GREATR
    JSR DRWINC
    BEQ DLOOP

;; Adds the step direction (0, 1 or -1, from XYSGN) to the x or y coordinate of the pixel cursor.
;; In: X = 0 for XPOS, 2 for YPOS
;; Out: Y = 0, zero = set
DRWINC:
    LDY #2
    CLC
DRWIN1:
    LDA XYPOS,X
    ADC XYSGN,X
    STA XYPOS,X
    INX
    DEY
    BNE DRWIN1
    RTS

;; Plots the point at XPOS/YPOS in the color source COLSEL. When WIDTH or FILFLG is nonzero the point to its right is
;; plotted too, for double-width lines; XPOS is left unchanged. Also reached through the jump table entry JGPLOT.
;; In: XPOS, YPOS, COLSEL, WIDTH, FILFLG
GPLOT:
    LDA FILFLG
    ORA WIDTH
    BEQ PLOT01
    INC XPOS
    BNE GPLOT_PLOT_RIGHT
    INC XPOS+1
GPLOT_PLOT_RIGHT:
    JSR PLOT01
    LDX XPOS
    BNE GPLOT_UNDO_XPOS_LOW
    DEC XPOS+1
GPLOT_UNDO_XPOS_LOW:
    DEC XPOS

;; Plots one point at XPOS/YPOS, ignoring the line width. Points off the screen are skipped. It first sets the color
;; of the 8x8 cell with DOCOLR, then sets or clears the pixel's bit (hires) or bit pair (multicolor, pair value =
;; COLSEL, using COLVAL). On entry: XPOS, YPOS, COLSEL, _GRAPHM bit 7 = multicolor.
PLOT01:
    JSR DIVPOS
    BCS PLOTGO
    JSR DOCOLR
    JSR GETPS1
    STA BITMSK
    LDA (GRAPNT),Y
    ORA BITMSK
    BIT _GRAPHM
    BPL PLOT30
    PHA
    LDX COLSEL
    LDA BITMSK
    AND COLVAL,X
    STA BITMSK
    PLA
PLOT10:
    EOR BITMSK
PLOT20:
    STA (GRAPNT),Y
PLOTGO:
    RTS
PLOT30:
    LDX COLSEL
    BNE PLOT20
    BEQ PLOT10

;; Reads the pixel at XPOS/YPOS and compares it with a color source, for PAINT and RDOT. With STOPNB bit 7 clear the
;; test is against COLSEL; with it set the test is whether the pixel differs from the background.
;; In: XPOS, YPOS, COLSEL, STOPNB
;; Out: carry = set if the point is off the screen, otherwise clear with A = pixel value (0-1 hires, 0-3 multicolor)
;; and zero = set when it matches COLSEL (STOPNB clear) or when it is not background (STOPNB set)
READPT:
    JSR GETPOS
    BCS READGO
    STA BITMSK
    LDA (GRAPNT),Y
    AND BITMSK
READLP:
    ROL
    DEX
    BPL READLP
    ROL
    BIT STOPNB
    BMI READL1
    AND #3
    CMP COLSEL
    CLC
    RTS
READL1:
    CLC
    AND #3
    BEQ READL3
    LDX #0
    RTS
READL3:
    LDX #$FF
READGO:
    RTS

;; Gives the 8x8 cell at a row and column the color of the current color source: background (hires only) and
;; foreground go into the low and high nybble of the video matrix at $1C00, multicolor 1 into its low nybble from
;; FG_MC1, and multicolor 2 into color RAM at $D800 from MULTICOLOR_2. For the color RAM write it selects bank 15 in
;; the MMU (left that way) and clears bit 0 of the 8502 port around the store with interrupts off. With source 0 in
;; multicolor mode nothing is written.
;; In: X = row, Y = column, COLSEL, FG_BG, FG_MC1, MULTICOLOR_2, _GRAPHM
;; Out: GRAPNT = start of the row in the video matrix (or in color RAM for source 3)
;; Keeps: X, Y
DOCOLR:
    LDA _LDTB2,X
    STA GRAPNT
    LDA GRAPHIC_LDTB1,X
    STA GRAPNT+1
    LDA COLSEL
    BNE DOCOLR_NOT_BACKGROUND
    LDA FG_BG
    BIT _GRAPHM
    BPL DOCOLR_SET_LOW_NYBBLE
    RTS
DOCOLR_NOT_BACKGROUND:
    CMP #2
    BNE DOCOLR_FOREGROUND
    LDA FG_MC1
DOCOLR_SET_LOW_NYBBLE:
    AND #$0F
    STA Z_P_TEMP_1
    LDA (GRAPNT),Y
    AND #$F0
    ORA Z_P_TEMP_1
    STA (GRAPNT),Y
    RTS
DOCOLR_FOREGROUND:
    BCS DOCOLR_MULTICOLOR_2
    LDA FG_BG
    AND #$F0
    STA Z_P_TEMP_1
    LDA (GRAPNT),Y
    AND #$0F
    ORA Z_P_TEMP_1
    STA (GRAPNT),Y
    RTS
DOCOLR_MULTICOLOR_2:
    LDA GRAPNT+1
    AND #3
    ORA #>COLOR_RAM_HI
    STA GRAPNT+1
    LDA #0
    STA MMU_CONFIG_REG
    SEI
    LDA _6510_DATA_REG
    PHA
    AND #%11111110
    STA _6510_DATA_REG
    LDA MULTICOLOR_2
    STA (GRAPNT),Y
    PLA
    STA _6510_DATA_REG
    CLI
    RTS

;; High bytes of the start addresses of the 25 rows of the graphics video matrix at $1C00, 40 bytes per row. The low
;; bytes come from the screen editor's _LDTB2, which are the same because both matrices start on a page boundary.
GRAPHIC_LDTB1:
    .byte >GRAPHIC_LDTB1_ROW_0,>GRAPHIC_LDTB1_ROW_1,>GRAPHIC_LDTB1_ROW_2,>GRAPHIC_LDTB1_ROW_3,>GRAPHIC_LDTB1_ROW_4,>GRAPHIC_LDTB1_ROW_5,>GRAPHIC_LDTB1_ROW_6,>GRAPHIC_LDTB1_ROW_7,>GRAPHIC_LDTB1_ROW_8,>GRAPHIC_LDTB1_ROW_9,>GRAPHIC_LDTB1_ROW_10
    .byte >GRAPHIC_LDTB1_ROW_11,>GRAPHIC_LDTB1_ROW_12,>GRAPHIC_LDTB1_ROW_13,>GRAPHIC_LDTB1_ROW_14,>GRAPHIC_LDTB1_ROW_15,>GRAPHIC_LDTB1_ROW_16,>GRAPHIC_LDTB1_ROW_17,>GRAPHIC_LDTB1_ROW_18,>GRAPHIC_LDTB1_ROW_19
    .byte >GRAPHIC_LDTB1_ROW_20,>GRAPHIC_LDTB1_ROW_21,>GRAPHIC_LDTB1_ROW_22,>GRAPHIC_LDTB1_ROW_23,>GRAPHIC_LDTB1_ROW_24

;; Converts XPOS/YPOS into a bit-map address and bit mask with DIVPOS and GETPS1.
;; In: XPOS, YPOS, _GRAPHM
;; Out: carry = set if off the screen, otherwise clear with GRAPNT = address of the cell's top byte in the bit map at
;; $2000, Y = line within the cell (0-7), A = mask of the pixel's bit (hires) or bit pair (multicolor), X = index of
;; the pixel's last bit (0-7)
GETPOS:
    JSR DIVPOS
    BCS GRPRTS

;; Entry to GETPOS for a row and column already found by DIVPOS: computes the bit-map address as 8 times the matching
;; text screen address, then the line in the cell and the bit mask.
;; In: X = row, Y = column, XPOS, YPOS, _GRAPHM
;; On exit: As for GETPOS.
GETPS1:
    TYA
    CLC
    ADC _LDTB2,X
    STA GRAPNT
    LDA _LDTB1,X
    ADC #0
    ASL GRAPNT
    ROL
    ASL GRAPNT
    ROL
    ASL GRAPNT
    ROL
    STA GRAPNT+1
    LDA YPOS
    AND #7
    TAY
    LDA XPOS
    BIT _GRAPHM
    PHP
    BPL GRPOS3
    ASL
GRPOS3:
    AND #7
    TAX
    LDA RBITS,X
    PLP
    BPL GRPRTS
    INX
    ORA RBITS,X
GRPRTS:
    RTS

;; Masks for the eight pixels of a bit-map byte, leftmost ($80) first. Also used by SPRDEF and PLAY.
RBITS:
    .byte $80,$40,$20,$10,$08,$04,$02,$01

;; Converts XPOS/YPOS into a cell row and column: column = x / 8 in hires (x / 4 in multicolor), row = y / 8. On
;; entry: XPOS, YPOS, _GRAPHM bit 7 = multicolor.
;; Out: carry = set if the point is off the screen, otherwise clear with X = row (0-24), Y = column (0-39)
DIVPOS:
    LDA XPOS+1
    LSR
    BNE DIVPOS_OUT_OF_RANGE
    LDA XPOS
    ROR
    LSR
    BIT _GRAPHM
    BMI DIVPOS_CHECK_COLUMN
    LSR
DIVPOS_CHECK_COLUMN:
    TAY
    CPY #LLEN
    BCS DIVPOS_OUT_OF_RANGE
    LDA YPOS+1
    BNE DIVPOS_OUT_OF_RANGE
    LDA YPOS
    LSR
    LSR
    LSR
    TAX
    CMP #NLINES
    RTS
DIVPOS_OUT_OF_RANGE:
    SEC
    RTS

;; Applies the SCALE factors to a coordinate pair when scaling is on: the x value is multiplied by SCALE_X and the y
;; value by SCALE_Y, both fractions of 65536.
;; In: X = offset in VWORK of the x,y pair, SCALEM
;; Out: VWORK+X..+3 = scaled pair, X = advanced by 4 if scaling is on, unchanged if off
SCALXY:
    LDA SCALEM
    BEQ SCLRTS
    LDA SCALE_X
    LDY SCALE_X+1
    JSR DOSCAL
    LDA SCALE_Y
    LDY SCALE_Y+1

;; Multiplies one 2-byte coordinate in VWORK by a scale fraction with TWOBYT and stores it back.
;; In: Y/A = fraction (Y high), X = offset in VWORK
;; Out: X = X + 2
DOSCAL:
    JSR TWOBYT
    STA VWORK,X
    TYA
    INX
    STA VWORK,X
    INX
SCLRTS:
    RTS

;; Adds or subtracts a VWORK word to or from Y/A.
;; In: carry = clear to add, set to subtract, Y/A = first value (Y high), X = offset in VWORK of the second
;; Out: Y/A = result
DOTWO2:
    BCC ADDTW2
    BCS SUBTW2

;; Adds two VWORK words with ADDTWO when carry is clear, or subtracts them with SUBTWO when carry is set.
;; In: carry, Y = offset of the first value, X = offset of the second
;; Out: Y/A = result
DOTWO:
    BCS SUBTWO

;; Adds the VWORK word at offset Y to the one at offset X.
;; In: Y, X = offsets in VWORK
;; Out: Y/A = sum (Y high)
;; Keeps: X
ADDTWO:
    JSR SETTWO

;; Adds the VWORK word at offset X to Y/A.
;; In: Y/A = value (Y high), X = offset in VWORK
;; Out: Y/A = sum
;; Keeps: X
ADDTW2:
    CLC
    ADC VWORK,X
    PHA
    TYA
    ADC VWORK+1,X
    TAY
    PLA
    RTS

;; Subtracts the VWORK word at offset X from the one at offset Y.
;; In: Y, X = offsets in VWORK
;; Out: Y/A = difference (Y high), carry = set if no borrow, negative = sign of the result
;; Keeps: X
SUBTWO:
    JSR SETTWO

;; Subtracts the VWORK word at offset X from Y/A.
;; In: Y/A = value (Y high), X = offset in VWORK
;; On exit: As for SUBTWO.
;; Keeps: X
SUBTW2:
    SEC
    SBC VWORK,X
    STA TEMPF1
    TYA
    SBC VWORK+1,X
    TAY
    PHP
    LDA TEMPF1
    PLP
    RTS

;; Loads the VWORK word at offset Y.
;; In: Y = offset in VWORK
;; Out: Y/A = the word (Y high)
;; Keeps: X
SETTWO:
    LDA VWORK,Y
    PHA
    LDA VWORK+1,Y
    TAY
    PLA
    RTS

;; Absolute difference of two VWORK words (word at Y minus word at X).
;; In: Y, X = offsets in VWORK
;; Out: Y/A = absolute value, negative = set if the difference was negative, carry = set if no borrow
;; Keeps: X
ABSTWO:
    JSR SUBTWO

;; Makes Y/A positive when the negative flag is set on entry.
;; In: Y/A = value, negative = its sign
;; Out: Y/A = absolute value, flags as on entry
;; Keeps: X
ABSTW2:
    BPL ABSRTS

;; Negates the 2-byte value in Y/A (two's complement), keeping the processor status.
;; In: Y/A = value (Y high)
;; Out: Y/A = negated value
;; Keeps: X
INVERT:
    PHP
    CLC
    EOR #$FF
    ADC #1
    PHA
    TYA
    EOR #$FF
    ADC #0
    TAY
    PLA
    PLP
ABSRTS:
    RTS

;; Multiplies a signed 2-byte integer in VWORK by an unsigned 2-byte fraction of 65536, rounding the result. Used for
;; scaling and for the trig products.
;; In: Y/A = fraction (Y high), X = offset in VWORK of the integer
;; Out: Y/A = signed product, VWORK+X = absolute value of the integer
;; Keeps: X
TWOBYT:
    STY VTEMP1
    STA VTEMP2
    LDA VWORK,X
    LDY VWORK+1,X
    PHP
    JSR ABSTW2
    STA VWORK,X
    TYA
    STA VWORK+1,X
    LDA #0
    STA VTEMP3
    LDY #16
TWOBY1:
    LSR VTEMP1
    ROR VTEMP2
    BCC TWOBY2
    CLC
    ADC VWORK,X
    PHA
    LDA VTEMP3
    ADC VWORK+1,X
    STA VTEMP3
    PLA
TWOBY2:
    LSR VTEMP3
    ROR
    DEY
    BNE TWOBY1
    ADC #0
    LDY VTEMP3
    BCC TWORTS
    INY
TWORTS:
    PLP
    JMP ABSTW2

;; Moves the destination point XDEST/YDEST to the pixel cursor XPOS/YPOS.
DSTPOS:
    LDY #0
    JSR DSTMOV
    LDY #2

;; Copies one coordinate of XDEST/YDEST to XPOS/YPOS.
;; In: Y = 0 for x, 2 for y
DSTMOV:
    LDA XDEST,Y
    STA XPOS,Y
    LDA XDEST+1,Y
    STA XPOS+1,Y
    RTS

;; Reads an optional 2-byte parameter. At the end of the statement, or when the comma is followed by another comma, it
;; returns 0 and flags the default; otherwise it skips the comma (syntax error if there is none) and evaluates the
;; value. On entry: TXTPTR at the comma or the end of the statement.
;; Out: carry = set if a value was given, Y = low byte, A = high byte (both 0 for the default)
OPTWRD:
    JSR CHRGOT
    BEQ OPTWRD_DEFAULT
    JSR CHKCOM
    CMP #','
    BEQ OPTWRD_DEFAULT
    JSR GETWRD
    SEC
    RTS
OPTWRD_DEFAULT:
    LDA #0
    TAY
OPTW99:
    CLC
    RTS

;; OPTBYT with a default of 0. On exit: As for OPTBYT.
OPTZER:
    LDX #0

;; Reads an optional 1-byte parameter, keeping the default in X when the statement ends here or the comma is followed
;; by another comma; otherwise it skips the comma (syntax error if there is none) and evaluates a byte.
;; In: X = default, TXTPTR at the comma or the end of the statement
;; Out: X = value, carry = set if a value was given
OPTBYT:
    JSR CHRGOT
    BEQ OPTW99
    JSR CHKCOM
    CMP #','
    BEQ OPTW99
    JSR GETBYT
    SEC
    RTS

;; Checks that the graphics area is allocated (ISGRAP), then reads the color source with INCOLR.
;; Out: COLSEL
GRPCOL:
    JSR ISGRAP

;; Reads the optional color source parameter of a graphics statement into COLSEL: default 1 (foreground), 0-3 in
;; multicolor mode, 0-1 in hires mode, illegal quantity error otherwise. The comma before it must already have been
;; skipped. On entry: TXTPTR at the parameter, _GRAPHM.
;; Out: COLSEL, X = the same value
INCOLR:
    LDX #1
    JSR CHRGOT
INCOL1:
    BEQ INCOL2
    CMP #','
    BEQ INCOL2
    JSR GETBYT
    CPX #4
    BCS ILLVAL
    CPX #2
    BIT _GRAPHM
    BMI INCOL2
    BCS ILLVAL
INCOL2:
    STX COLSEL
    RTS

;; Illegal quantity error exit for INCOLR.
ILLVAL:
    JMP FCERR

;; Reads an optional coordinate pair. When the statement ends or the comma is followed by another comma, the current
;; pixel cursor is copied in as the default; otherwise it skips the comma and reads the pair with INCORD.
;; In: X = offset in VWORK for the pair, TXTPTR at the comma or the end of the statement
;; Out: VWORK+X..+3 = x,y pair
INCOR2:
    JSR CHRGOT
    BEQ INCR2A
    JSR CHKCOM
    CMP #','
    BNE INCORD
INCR2A:
    LDY #0
INCR2C:
    LDA XPOS,Y
    STA VWORK,X
    INX
    INY
    CPY #4
    BNE INCR2C
    RTS

;; Skips a required comma and reads a coordinate pair with INCORD.
;; In: X = offset in VWORK for the pair
INCOR3:
    JSR CHKCOM

;; Reads a coordinate pair for a graphics statement and turns it into an absolute, scaled position. It accepts x,y
;; with either value made relative to the pixel cursor by a leading + or -, or distance;angle, a point at that
;; distance from the cursor in the direction of the angle (0 degrees is up, angles go clockwise). Any other separator
;; is a syntax error.
;; In: X = offset in VWORK for the pair, TXTPTR at the first value
;; Out: VWORK+X..+3 = x,y pair, carry = clear
INCORD:
    STX VTEMP4
    JSR CORDSB
    JSR CHRGOT
    CMP #','
    BEQ DOCORD
    CMP #';'
    BEQ DOCRD1
    JMP SNERR

;; The distance;angle form of INCORD: x = XPOS + distance * sin(angle), y = YPOS - distance * cos(angle), with the
;; distance scaled separately for each axis.
DOCRD1:
    JSR CHRGET
    JSR GETWRD
    STA Z_P_TEMP_1
    TYA
    LDY Z_P_TEMP_1
    JSR GTANG1
    LDX VTEMP4
    LDA VWORK,X
    STA VWORK+2,X
    LDA VWORK+1,X
    STA VWORK+3,X
    JSR SCALXY
    LDA #$0E
    STA VTEMP5
    CLC
    LDX VTEMP4
DOANG1:
    JSR ANGMLT
    STA VWORK,X
    TYA
    STA VWORK+1,X
    LDY #XPOS-VWORK
    LSR VTEMP5
    BCC DOANG2
    LDY #YPOS-VWORK
DOANG2:
    JSR DOTWO
    STA VWORK,X
    TYA
    STA VWORK+1,X
    INX
    INX
    LSR VTEMP5
    BNE DOANG1
    CLC
    RTS

;; The x,y form of INCORD: reads y, scales both values, then adds XPOS or YPOS to each value that was marked relative.
DOCORD:
    JSR CHRGET
    INC VTEMP4
    INC VTEMP4
    JSR CORDSB
    LDX VTEMP4
    DEX
    DEX
    JSR SCALXY
    LDY #YPOS-VWORK
    LDX VTEMP4
    INX
    INX
DOCOR1:
    DEX
    DEX
    LSR VTEMP5
    BCC DOCOR2
    JSR ADDTWO
    STA VWORK,X
    TYA
    STA VWORK+1,X
DOCOR2:
    LDY #XPOS-VWORK
    CPX VTEMP4
    BEQ DOCOR1
    CLC
    RTS

;; Reads one coordinate value, noting in the next low bit of VTEMP5 whether it starts with a plus or minus sign
;; (relative), and stores it at VWORK+VTEMP4. In -04 the value is read through CORDSB_PATCH, which accepts -32768 to
;; 65535; -02 used GETWRD, which rejects negative values, so negative relative coordinates gave an illegal quantity
;; error (release note 15).
;; In: VTEMP4 = offset in VWORK, TXTPTR at the value
;; Out: VWORK+VTEMP4 = value, X = VTEMP4, VTEMP5 = shifted left with the relative flag in bit 0
CORDSB:
    JSR CHRGOT
    CMP #PLUSTK
    BEQ CRDSB1
    CMP #MINUTK
    BEQ CRDSB1
    CLC
CRDSB1:
    ROL VTEMP5
.if REVISION = 2
    JSR GETWRD
.else
    JSR CORDSB_PATCH
.endif
    LDX VTEMP4
    STA VWORK+1,X
    TYA
    STA VWORK,X
    RTS

;; For each color source 0-3, the bits PLOT01 clears in a multicolor byte after setting both bits of a pixel pair,
;; leaving the pair equal to the source. Also used by SPRDEF.
COLVAL:
    .byte $FF,$AA,$55,$00

;; Sines of 0, 10, ..., 90 degrees as fractions of 65536, stored high byte first; 90 degrees is $FFFF.
ANGVAL:
    .byte $00,$00
    .byte $2C,$71
    .byte $57,$8D
    .byte $80,$00
    .byte $A4,$8F
    .byte $C4,$19
    .byte $DD,$B2
    .byte $F0,$90
    .byte $FC,$1C
    .byte $FF,$FF

;; Sine increase per degree within each 10-degree step of ANGVAL, as fractions of 65536, high byte first.
INCVAL:
    .byte $04,$72
    .byte $04,$50
    .byte $04,$0B
    .byte $03,$A8
    .byte $03,$28
    .byte $02,$90
    .byte $01,$E3
    .byte $01,$28
    .byte $00,$63

;; Allocates the graphics area for GRAPHIC 1-4 and SPRDEF, if it is not allocated already: moves the BASIC program
;; from $1C00 up by $2400 bytes to $4000, freeing the video matrix at $1C00 and the bit map at $2000. It raises
;; TXTTAB, TEXT_TOP and DATPTR, then falls into SETH30. Out of memory error if the moved program would pass MAX_MEM_0.
;; The low-byte part of that test compares Y, which nothing sets to the program's end, so the test is not exact when
;; the high bytes are equal.
;; In: MVDFLG
;; Out: MVDFLG = $FF
SETHIR:
    LDA MVDFLG
    BEQ SETHIR_CHECK_ROOM
    RTS
SETHIR_CHECK_ROOM:
    LDA TEXT_TOP+1
    CLC
    ADC #$24
    BCS SETHIR_NO_ROOM
    STA GRBTOP+1
    CMP MAX_MEM_0+1
    BCC SETHIR_MOVE_TEXT
    BNE SETHIR_NO_ROOM
    CPY MAX_MEM_0
    BCC SETHIR_MOVE_TEXT
SETHIR_NO_ROOM:
    JMP OMERR
SETHIR_MOVE_TEXT:
    DEC MVDFLG
    LDA TEXT_TOP
    STA INDEX1
    LDA GRBTOP+1
    STA INDEX1+1
    LDX TEXT_TOP
    STX INDEX2
    LDA TEXT_TOP+1
    STA INDEX2+1
    SEC
    SBC #$1C
    TAY
    TXA
    EOR #$FF
    STA GRBPNT
    TYA
    EOR #$FF
    STA GRBPNT+1
    LDY #0
SETHIR_MOVE_LOOP:
    INC GRBPNT
    BNE SETHIR_DEC_POINTERS
    INC GRBPNT+1
    BEQ SETHIR_RAISE_POINTERS
SETHIR_DEC_POINTERS:
    LDA INDEX1
    BNE SETHIR_DEC_DEST_LOW
    DEC INDEX1+1
SETHIR_DEC_DEST_LOW:
    DEC INDEX1
    LDA INDEX2
    BNE SETHIR_DEC_SOURCE_LOW
    DEC INDEX2+1
SETHIR_DEC_SOURCE_LOW:
    DEC INDEX2
    JSR INDIN2
    STA (INDEX1),Y
    JMP SETHIR_MOVE_LOOP
SETHIR_RAISE_POINTERS:
    CLC
    LDA TEXT_TOP+1
    ADC #$24
    STA TEXT_TOP+1
    LDA TXTTAB+1
    ADC #$24
    STA TXTTAB+1
    LDA DATPTR+1
    ADC #$24
    STA DATPTR+1

;; Common tail of SETHIR and CLRHIR: relinks the program and, when a program is running, moves TXTPTR, OLDTXT, ERRTXT
;; and the text pointers in the FOR, DO and GOSUB entries of the run-time stack by $2400 up or down to follow the
;; moved text.
;; In: MVDFLG = $FF after allocation, 0 after release
SETH30:
    JSR LNKPRG
    JSR FIXLNK
    BIT RUNMOD
    BPL SETH45
    LDX #$24
    BIT MVDFLG
    BMI SETH30_ADJUST_TXTPTRS
    LDX #$DC
SETH30_ADJUST_TXTPTRS:
    TXA
    CLC
    ADC TXTPTR+1
    STA TXTPTR+1
    TXA
    CLC
    ADC OLDTXT+1
    STA OLDTXT+1
    TXA
    CLC
    ADC ERRTXT+1
    STA ERRTXT+1
    JSR MOVTOS
SETH40:
    LDA FNDPNT
    CMP #<STKBOT
    BNE SETH50
    LDA FNDPNT+1
    CMP #>STKBOT
    BNE SETH50
SETH45:
    RTS
SETH50:
    LDY #0
    LDA (FNDPNT),Y
    CMP #FORTK
    BNE SETH60
    LDY #16
    JSR ADDOFF
    LDA #18
    BNE SETH70
SETH60:
    LDY #4
    JSR ADDOFF
    LDA #5
SETH70:
    CLC
    ADC FNDPNT
    STA FNDPNT
    BCC SETH40
    INC FNDPNT+1
    BNE SETH40

;; Releases the graphics area (GRAPHIC CLR) if it is allocated: moves the program from $4000 back down to $1C00 a page
;; at a time, lowers TXTTAB, TEXT_TOP and DATPTR by $2400, and goes to SETH30 to fix the remaining pointers.
;; In: MVDFLG
;; Out: MVDFLG = 0
CLRHIR:
    LDA MVDFLG
    BNE CLRHIR_MOVE_TEXT
    RTS
CLRHIR_MOVE_TEXT:
    LDY #0
    STY MVDFLG
    STY INDEX1
    STY INDEX2
    LDA #$1C
    STA INDEX1+1
    LDA #$40
    STA INDEX2+1
CLRHIR_MOVE_LOOP:
    JSR INDIN2
    STA (INDEX1),Y
    INY
    BNE CLRHIR_MOVE_LOOP
    INC INDEX1+1
    INC INDEX2+1
    LDA TEXT_TOP+1
    CMP INDEX2+1
    BCS CLRHIR_MOVE_LOOP
    SEC
    LDA TXTTAB+1
    SBC #$24
    STA TXTTAB+1
    LDA TEXT_TOP+1
    SBC #$24
    STA TEXT_TOP+1
    LDA DATPTR+1
    SBC #$24
    STA DATPTR+1
    JMP SETH30

;; Moves one text pointer in a run-time stack entry by $2400: adds $24 to its high byte when the graphics area has
;; just been allocated, subtracts it after release. The choice is made with BIT MVDFLG, which also ANDs in the pointer
;; byte, so it relies on that byte never being 0.
;; In: FNDPNT = stack entry, Y = offset of the pointer's high byte, MVDFLG
ADDOFF:
    LDA (FNDPNT),Y
    BIT MVDFLG
    BNE ADDOFF_ADD
    SEC
    SBC #$24
    STA (FNDPNT),Y
    RTS
ADDOFF_ADD:
    CLC
    ADC #$24
    STA (FNDPNT),Y
    RTS

;; Gives a NO GRAPHICS AREA error unless the graphics area is allocated.
;; In: MVDFLG
ISGRAP:
    LDA MVDFLG
    BEQ ISGRER
    RTS

;; NO GRAPHICS AREA error exit.
ISGRER:
    LDX #ERRNG
    JMP ERROR
