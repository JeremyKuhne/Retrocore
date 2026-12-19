; COMMODORE 128 BASIC 7.0: THE GRAPHICS STATEMENTS ($61A8-$6BC8)

; PAINT, BOX, SSHAPE, GSHAPE, CIRCLE, DRAW, CHAR, LOCATE, SCALE, COLOR, SCNCLR and GRAPHIC.

;; Runs PAINT [source][,x,y][,mode]: flood-fills an area of the bitmap with a colour source, starting at the given
;; point or the pixel cursor. Mode 0 stops at pixels of the fill source, mode 1 at any pixel that is not background;
;; mode 1 with source 0 does nothing, and mode 2 or more is an illegal quantity. Seed points are kept on a stack of
;; 4-byte entries in the free memory between STREND and FRETOP (RAM bank 1), after a garbage collection to make that
;; gap as large as possible; OUT OF MEMORY is reported when it fills. The pixel cursor is left at the starting point.
;; Called through the statement dispatch table.
PAINT:
    JSR GRPCOL
    LDX #XDEST-VWORK
    JSR INCOR2
    JSR DSTPOS
    JSR OPTZER
    CPX #2
    BCC PAINT2
    JMP FCERR
PAINT2:
    TXA
    LSR
    ROR
    STA STOPNB
    BPL PNTOK1
    LDA COLSEL
    BEQ PNTERR
PNTOK1:
    JSR READPT
    BCS PNTERR
    BNE PNTOK2
PNTERR:
    RTS
PNTOK2:
    JSR GARBA2
    STA SW_ROM_RAM0
    LDA STREND
    STA INDEX1
    LDA STREND+1
    STA INDEX1+1
    SEC
    LDA FRETOP
    SBC #3
    STA TEMPST
    LDA FRETOP+1
    SBC #0
    STA TEMPST+1

;; Start of one fill pass of PAINT: moves up (decreasing y) from the current point to the boundary, then fills
;; downward pixel by pixel, using TSTVAL on the pixels left and right of each filled one to push the start of every
;; unfilled run. When the column ends it pops the next seed into XPOS/YPOS, checks the STOP key and loops; an empty
;; stack ends the fill.
PTLOOP:
    LDX #0
    STX LEFT_FLAG
    STX RIGHT_FLAG
PTDOWN:
    LDX YPOS
    BNE PTDWN2
    DEC YPOS+1
PTDWN2:
    DEC YPOS
    JSR READPT
    BCS PTBOTM
    BNE PTDOWN
PTBOTM:
    INC YPOS
    BNE PTFILL
    INC YPOS+1
PTFILL:
    JSR PLOT01
    LDX XPOS
    BNE PTFIL2
    DEC XPOS+1
PTFIL2:
    DEC XPOS
    LDA LEFT_FLAG
    JSR TSTVAL
    STA LEFT_FLAG
    CLC
    LDA XPOS
    ADC #2
    STA XPOS
    BCC PTFIL3
    INC XPOS+1
PTFIL3:
    LDA RIGHT_FLAG
    JSR TSTVAL
    STA RIGHT_FLAG
    LDX XPOS
    BNE PTFIL4
    DEC XPOS+1
PTFIL4:
    DEC XPOS
    INC YPOS
    BNE PTFIL6
    INC YPOS+1
PTFIL6:
    JSR READPT
    BCS PTMAX
    BNE PTFILL
PTMAX:
    LDX #3
    LDY #0
    LDA INDEX1+1
    CMP STREND+1
    BNE PTMAX2
    LDA INDEX1
    CMP STREND
    BEQ PTDONE
PTMAX2:
    LDA INDEX1
    BNE PAINT_POP_BYTE
    DEC INDEX1+1
PAINT_POP_BYTE:
    DEC INDEX1
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    STA XPOS,X
    DEX
    BPL PTMAX2
    JSR IS_STOP_KEY_DOWN
    JMP PTLOOP
PTDONE:
    JMP DSTPOS

;; Tests the pixel at XPOS/YPOS during PAINT and pushes it as a new seed when it begins an unfilled run. A boundary
;; pixel or an out-of-range one returns 0; a fillable pixel is pushed only when the flag is 0 (the previous pixel on
;; that side was boundary), so each run is pushed once. Ends in OUT OF MEMORY when the seed stack has reached TEMPST
;; (FRETOP-3, set up by PAINT).
;; In: A = side flag (0 = previous pixel was boundary), XPOS/YPOS = point, INDEX1 = seed stack top
;; Out: A = new side flag ($00 boundary, $80 pushed, or the nonzero flag unchanged)
TSTVAL:
    PHA
    JSR READPT
    BCS TSTGO
    BEQ TSTGO
    PLA
    BNE TSTXIT
    TAX
    TAY
    LDA INDEX1+1
    CMP TEMPST+1
    BCC PTSAVE
    BNE PTERR
    LDA INDEX1
    CMP TEMPST
    BCC PTSAVE
PTERR:
    JMP OMERR
TSTGO:
    PLA
    LDA #0
TSTXIT:
    RTS
PTSAVE:
    LDA XPOS,X
    STA SW_ROM_RAM1
    STA (INDEX1),Y
    STA SW_ROM_RAM0
    INC INDEX1
    BNE PAINT_PUSH_NEXT
    INC INDEX1+1
PAINT_PUSH_NEXT:
    INX
    CPX #4
    BNE PTSAVE
    LDA #$80
    RTS

;; Runs BOX [source],x1,y1[,x2,y2][,angle][,fill]: draws a rectangle with corners at the two points (the second
;; defaults to the pixel cursor), rotated by angle degrees about its centre, outlined or, when fill is 1, filled with
;; parallel lines. A fill value of 2 or more is an illegal quantity. Because the work is done on doubled coordinates,
;; the usable range is about -16384 to 16383 (unscaled). The pixel cursor ends at the second corner. Called through
;; the statement dispatch table.
BOX:
    JSR GRPCOL
    LDX #XCORD1-VWORK
    JSR INCOR3
    LDX #XCORD2-VWORK
    JSR INCOR2
    JSR OPTWRD
    STY BOXANG
    STA BOXANG+1
    JSR OPTZER
    CPX #2
    BCC BOX_FILL_FLAG_OK
    JMP FCERR
BOX_FILL_FLAG_OK:
    STX FILFLG
    TXA
    PHA
    JSR BOXSUB
    PLA
    BNE BOXFIL
    BEQ BOX15
BOX10:
    JSR BOXPNT
BOX15:
    JSR DRAWLN
    LDA ANGCNT
    BNE BOX10
BOX20:
    LDX #4
BOX30:
    LDA XCORD2-1,X
    STA XPOS-1,X
    DEX
    BNE BOX30
    STX FILFLG
    RTS
BOXFIL:
    LDX #0
    LDA ANGSGN
    LSR
    BCC BOXF05
    LDX #2
BOXF05:
    LDA XCORD1+16,X
    STA BXLENG
    LDA XCORD1+17,X
    STA BXLENG+1
    LDA #0
    LDX #3
BOXF10:
    STA XCOUNT,X
    DEX
    BPL BOXF10
BOXF20:
    LDX #7
BOXF25:
    LDA XPOS,X
    PHA
    DEX
    BPL BOXF25
    JSR DRAWLN
    LDX #0
BOXF28:
    PLA
    STA XPOS,X
    INX
    CPX #8
    BNE BOXF28
BOXF30:
    LDA BXLENG
    BNE BOXF40
    DEC BXLENG+1
    BMI BOX20
BOXF40:
    DEC BXLENG
    LDX #XCOUNT-VWORK
    LDY #COSVAL-VWORK
    LDA ANGSGN
    LSR
    BCC BOXF45
    LDY #SINVAL-VWORK
BOXF45:
    LDA #0
BOXF50:
    LSR
    PHA
    JSR ADDTWO
    STA VWORK,X
    TYA
    STA VWORK+1,X
    PLA
    BCC BOXF60
    ORA #$A0
BOXF60:
    INX
    INX
    LDY #SINVAL-VWORK
    LSR ANGSGN
    BCC BOXF65
    LDY #COSVAL-VWORK
BOXF65:
    ROL ANGSGN
    CPX #YCOUNT-VWORK
    BEQ BOXF50
    LDX #6
    ASL
    BEQ BOXF30
BOXF70:
    BCC BOXF80
    INC XPOS,X
    BNE BOXF80
    INC XPOS+1,X
BOXF80:
    ASL
    DEX
    DEX
    BPL BOXF70
    BMI BOXF20

;; Prepares BOX: stores the doubled centre (x1+x2, y1+y2) over XCORD1/YCORD1 and the absolute side lengths in the
;; distance slots, gets sine and cosine of BOXANG and scales the distances by them, picks the corner sign patterns
;; from BOXTAB for the angle's quadrant, puts the first corner in XPOS/YPOS and the second in XDEST/YDEST.
;; In: XCORD1/YCORD1, XCORD2/YCORD2 = corners, BOXANG = rotation angle
;; Out: XPOS/YPOS = first corner, XDEST/YDEST = second corner, ANGCNT/ANGCNT+1 = sign patterns of the remaining
;; corners, ANGSGN = quadrant 0-3
BOXSUB:
    LDY #BOXANG-VWORK
    JSR GETANG
    LDX #XCORD1-VWORK
    LDY #XCORD2-VWORK
BOXS10:
    TYA
    PHA
    JSR ABSTWO
    STA VWORK+4,X
    STA VWORK+8,X
    STA VWORK+16,X
    TYA
    STA VWORK+5,X
    STA VWORK+9,X
    STA VWORK+17,X
    PLA
    TAY
    JSR ADDTWO
    STA VWORK,X
    TYA
    STA VWORK+1,X
    LDY #YCORD2-VWORK
    INX
    INX
    CPX #YCORD1-VWORK
    BEQ BOXS10
    LDA #$90
    JSR ANGDST
    LDA ANGSGN
    AND #3
    STA ANGSGN
    TAX
    LDA BOXTAB,X
    JSR BOXPNT
    JSR DSTPOS
    LDA ANGCNT
    JSR BOXPNT
    LDX ANGSGN
    LDA BOXTAB,X
    AND #$F0
    STA ANGCNT+1
    LDA BOXTAB+4,X
    STA ANGCNT
    RTS

;; Corner sign patterns for ANGLPT, indexed by the rotation quadrant 0-3: in BOXTAB,X the high nibble gives the first
;; corner and the low nibble the second, in BOXTAB+4,X the high and low nibbles give the third and fourth, and the
;; first corner's nibble is used again to close the outline. The 22 bytes after them are never read: the text "FRED
;; B", "TERRY R", "MIKE I" with carriage returns, the initials of the BASIC 7.0 programmers (Fred Bowen signs the
;; release notes).
BOXTAB:
    .byte $BE,$E4,$41,$1B,$41,$1B,$BE,$E4
    .byte $46,$52,$45,$44,$20,$42,$0D
    .byte $54,$45,$52,$52,$59,$20,$52,$0D
    .byte $4D,$49,$4B,$45,$20,$49,$0D

;; Computes the next BOX corner: calls ANGLPT with the sign pattern in A, then halves XDEST and YDEST (arithmetic
;; shift, rounding up) to undo the doubling done by BOXSUB.
;; In: A = sign pattern
;; Out: XDEST/YDEST = corner, ANGCNT = pattern for the following corner (0 when all corners are done)
BOXPNT:
    JSR ANGLPT
    LDX #4
BOXP10:
    LDA XPOS+1,X
    ASL
    ROR XPOS+1,X
    ROR XPOS,X
    BCC BOXP20
    INC XPOS,X
    BNE BOXP20
    INC XPOS+1,X
BOXP20:
    INX
    INX
    CPX #6
    BEQ BOXP10
    RTS

;; Runs SSHAPE var$,x1,y1[,x2,y2]: copies the rectangle between the two points (the second defaults to the pixel
;; cursor) from the bitmap into a string variable, row by row, each row starting a new byte (8 pixels per byte in
;; hi-res, 4 in multicolor), followed by 4 bytes holding the column and row extents (the column extent doubled in
;; multicolor mode). A numeric variable gives TYPE MISMATCH, more than 252 data bytes STRING TOO LONG. The pixel
;; cursor ends at the second point. Called through the statement dispatch table.
SSHAPE:
    JSR ISGRAP
    JSR PTRGET
    STA SW_ROM_RAM0
    STA STRADR
    STY STRADR+1
    BIT VALTYP
    BMI HAVSTR
    JMP CHKERR

;; SSHAPE after the target variable has been checked to be a string: reads the corners, builds the shape in a 255-byte
;; string space and assigns it with COPY.
HAVSTR:
    LDX #XSIZE-VWORK
    JSR INCOR3
    LDX #XDEST-VWORK
    JSR INCOR2
    LDX #YSIZE-VWORK
    LDY #YDEST-VWORK
    LDA #2
    STA VTEMP1
SSHAPE_SIZE_LOOP:
    JSR ABSTWO
    TAX
    TYA
    PHA
    LDY VTEMP1
    JSR DSTMOV
    BCC SSHAPE_SAVE_SIZE
    LDA XSIZE,Y
    STA XPOS,Y
    LDA XSIZE+1,Y
    STA XPOS+1,Y
SSHAPE_SAVE_SIZE:
    TXA
    STA XSIZE,Y
    STA SAVSIZ,Y
    PLA
    STA XSIZE+1,Y
    STA SAVSIZ+1,Y
    LDX #XSIZE-VWORK
    LDY #XDEST-VWORK
    DEC VTEMP1
    DEC VTEMP1
    BEQ SSHAPE_SIZE_LOOP
    LDY #$FF
    STY STRPTR
    LDA XPOS
    STA XSAVE
    LDA XPOS+1
    STA XSAVE+1
    TYA
    JSR STRSPA
    STA SW_ROM_RAM0
SSHAPE_ROW_LOOP:
    JSR GETPOS
    LDA (GRAPNT),Y
    BCC SSHAPE_HAVE_BYTE
    LDA XPOS
    BIT _GRAPHM
    BPL SSHAPE_BIT_OFFSET
    SEC
    ROL
SSHAPE_BIT_OFFSET:
    AND #7
    TAX
    LDA #0
SSHAPE_HAVE_BYTE:
    BIT _GRAPHM
    BPL SSHAPE_SAVE_BITIDX
    DEX
SSHAPE_SAVE_BITIDX:
    STX BITIDX
SSHAPE_ALIGN_BITS:
    ASL
    DEX
    BPL SSHAPE_ALIGN_BITS
    ROR
    STA VTEMP1
    LDA #8
    BIT _GRAPHM
    BPL SSHAPE_NEXT_COLUMN
    LSR
SSHAPE_NEXT_COLUMN:
    CLC
    ADC XPOS
    STA XPOS
    BCC SSHAPE_READ_NEXT
    INC XPOS+1
SSHAPE_READ_NEXT:
    JSR GETPOS
    LDA #0
    BCS SSHAPE_KEEP_NEXT
    LDA (GRAPNT),Y
SSHAPE_KEEP_NEXT:
    STA VTEMP2
    LDX BITIDX
SSHAPE_RIGHT_JUSTIFY:
    LSR
    INX
    CPX #8
    BNE SSHAPE_RIGHT_JUSTIFY
    ORA VTEMP1
    INC STRPTR
    LDY STRPTR
    CPY #252
    BCC SSHAPE_STORE_BYTE
    JMP ERRLEN
SSHAPE_STORE_BYTE:
    STA SW_ROM_RAM1
    STA (DSCTMP+1),Y
    STA SW_ROM_RAM0
    LDX BITIDX
    LDA XSIZE
    SEC
    BIT _GRAPHM
    BPL SSHAPE_SUBTRACT_8
    SBC #4
    .byte $2C
SSHAPE_SUBTRACT_8:
    SBC #8
    STA XSIZE
    LDA VTEMP2
    BCS SSHAPE_ALIGN_BITS
    DEC XSIZE+1
    BPL SSHAPE_ALIGN_BITS
    LDX YSIZE
    BNE SSHAPE_NEXT_ROW
    DEC YSIZE+1
    BPL SSHAPE_NEXT_ROW
    BIT _GRAPHM
    BPL SSHAPE_APPEND_SIZE
    ASL SAVSIZ
    ROL SAVSIZ+1
SSHAPE_APPEND_SIZE:
    LDX #0
SSHAPE_SIZE_BYTE:
    LDA SAVSIZ,X
    INY
    STA SW_ROM_RAM1
    STA (DSCTMP+1),Y
    STA SW_ROM_RAM0
    INX
    CPX #4
    BNE SSHAPE_SIZE_BYTE
    INY
    STY SAVSIZ
    LDA DSCTMP+1
    STA SAVSIZ+1
    LDA DSCTMP+2
    STA SAVSIZ+2
    LDA #<SAVSIZ
    STA FACMO
    LDA #>SAVSIZ
    STA FACMO+1
    LDA STRADR
    STA FORPNT
    LDA STRADR+1
    STA FORPNT+1
    JSR COPY
    JMP DSTPOS
SSHAPE_NEXT_ROW:
    DEC YSIZE
    INC YPOS
    BNE SSHAPE_RESET_COLUMN
    INC YPOS+1
SSHAPE_RESET_COLUMN:
    LDA XSAVE
    STA XPOS
    LDA XSAVE+1
    STA XPOS+1
    LDA SAVSIZ
    STA XSIZE
    LDA SAVSIZ+1
    STA XSIZE+1
    JMP SSHAPE_ROW_LOOP

;; Runs GSHAPE string$[,x,y][,mode]: draws a shape saved by SSHAPE with its top left corner at the point (default the
;; pixel cursor). Mode 0 replaces the screen pixels, 1 replaces them with the inverted shape, 2 ORs, 3 ANDs and 4 XORs
;; with them; mode 5 or more is an illegal quantity. A string shorter than 5 bytes is silently ignored. The size comes
;; from the last 4 bytes of the string. Called through the statement dispatch table.
GSHAPE:
    JSR ISGRAP
    JSR FRMSTR
    STA SW_ROM_RAM0
    STA STRSZ
    STX INDEX2
    STY INDEX2+1
    LDX #XDEST-VWORK
    JSR INCOR2
    JSR OPTZER
    CPX #5
    BCC GSHAPE_MODE_OK
    JMP FCERR
GSHAPE_MODE_OK:
    STX GETTYP
    LDX #3
    LDY STRSZ
    CPY #5
    BCS GSHAPE_GET_SIZE
    RTS
GSHAPE_GET_SIZE:
    DEY
    LDA #INDEX2
    JSR INDSUB_RAM1
    STA SW_ROM_RAM0
    STA XSIZE,X
    DEX
    BPL GSHAPE_GET_SIZE
    STX STRPTR
    JSR DSTPOS
    LDA XSIZE
    STA XSAVE
    LDA XSIZE+1
    STA XSAVE+1

;; GSHAPE loop entry that fetches the next shape byte from the string into NEWBYT (8 bits to use).
GSA:
    LDA #8
    STA BITCNT
    INC STRPTR
    LDY STRPTR
    LDA #INDEX2
    JSR INDSUB_RAM1
    STA SW_ROM_RAM0
    STA NEWBYT

;; GSHAPE per-pixel loop: reads the screen pixel, takes the next 1 (hi-res) or 2 (multicolor) bits of NEWBYT, combines
;; them as the mode asks and plots the result as the colour source; at the end of a row it moves to the next row and
;; fetches a fresh byte, and it returns when all rows are done.
GSB:
    JSR READPT
    STA OLDBYT
    ASL NEWBYT
    ROL
    DEC BITCNT
    BIT _GRAPHM
    BPL GSHAPE_COMBINE
    ASL NEWBYT
    ROL
    DEC BITCNT
GSHAPE_COMBINE:
    LDX GETTYP
    CPX #3
    BCC GSHAPE_LOW_MODES
    BEQ GSHAPE_AND
    EOR OLDBYT
    BCS GSHAPE_PLOT
GSHAPE_AND:
    AND OLDBYT
    BCS GSHAPE_PLOT
GSHAPE_LOW_MODES:
    CPX #1
    BCC GSHAPE_PLOT
    BEQ GSHAPE_INVERT
    ORA OLDBYT
    .byte $2C
GSHAPE_INVERT:
    EOR #$FF
GSHAPE_PLOT:
    AND #3
    BIT _GRAPHM
    BMI *+4
    AND #1
    STA COLSEL
    JSR PLOT01
    INC XPOS
    BNE GSHAPE_COUNT_COLUMN
    INC XPOS+1
GSHAPE_COUNT_COLUMN:
    SEC
    LDA XSAVE
    BIT _GRAPHM
    BPL GSHAPE_SUBTRACT_1
    SBC #2
    .byte $2C
GSHAPE_SUBTRACT_1:
    SBC #1
    STA XSAVE
    LDA XSAVE+1
    SBC #0
    STA XSAVE+1
    BCS GSHAPE_NEXT_BIT
    LDX #1
GSHAPE_NEW_ROW:
    LDA XSIZE,X
    STA XSAVE,X
    LDA XDEST,X
    STA XPOS,X
    DEX
    BPL GSHAPE_NEW_ROW
    INC YPOS
    BNE GSHAPE_COUNT_ROW
    INC YPOS+1
GSHAPE_COUNT_ROW:
    SEC
    LDA YSIZE
    SBC #1
    STA YSIZE
    LDA YSIZE+1
    SBC #0
    STA YSIZE+1
    BCS GSHAPE_NEXT_BYTE
    RTS
GSHAPE_NEXT_BIT:
    LDA BITCNT
    BEQ GSHAPE_NEXT_BYTE
    JMP GSB
GSHAPE_NEXT_BYTE:
    JMP GSA

;; Runs CIRCLE [source],[x,y],xr[,yr][,start][,end][,angle][,inc]: draws an ellipse or arc around the centre (default
;; the pixel cursor) as a series of lines, one every inc degrees (default 2; 0 is an illegal quantity), from start to
;; end degrees (360 is added to end when it is not larger than start, so equal or omitted angles give a full circle),
;; rotated by angle. An omitted yr equals xr, doubled in multicolor mode (kept for compatibility with older Commodore
;; BASICs). When SCALE is on the radii are scaled after the default is filled in. In REVISION = 2 the radii were
;; scaled first, so a default yr was the x radius already scaled for the x axis. Called through the statement dispatch
;; table.
CIRCLE:
    JSR GRPCOL
    LDX #XCIRCL-VWORK
    JSR INCOR2
    JSR OPTWRD
    STY XRADUS
    STA XRADUS+1
    JSR OPTWRD
    STY YRADUS
.if REVISION = 2
    STA YRADUS+1
    PHP
    LDX #XRADUS-VWORK
    JSR SCALXY
    PLP
    BCS CIRCLE_Y_GIVEN
    LDA XRADUS
    STA YRADUS
    LDA XRADUS+1
    BIT _GRAPHM
    BPL CIRCLE_Y_GIVEN
    ASL YRADUS
    ROL

;; REVISION = 2 only: CIRCLE stores the high byte of the y radius here, whether given or copied from the (already
;; scaled) x radius.
CIRCLE_Y_GIVEN:
    STA YRADUS+1
.else
    BCS CIRCLE_STORE_YRADIUS
    LDA XRADUS
    STA YRADUS
    LDA XRADUS+1
    BIT _GRAPHM
    BPL CIRCLE_STORE_YRADIUS
    ASL YRADUS
    ROL
CIRCLE_STORE_YRADIUS:
    STA YRADUS+1
    LDX #XRADUS-VWORK
    JSR SCALXY
    .byte $EA,$EA,$EA,$EA,$EA
.endif
    JSR OPTWRD
    STY ANGBEG
    STA ANGBEG+1
    JSR OPTWRD
    STY ANGEND
    STA ANGEND+1
    JSR OPTWRD
    STA Z_P_TEMP_1
    TYA
    LDY Z_P_TEMP_1
    JSR GTANG1
    LDX #ANGEND-VWORK
    LDY #ANGBEG-VWORK
    JSR SUBTWO
    BCC CIRC10
    LDA #104
    LDY #1
    JSR ADDTW2
    STA VWORK,X
    TYA
    STA VWORK+1,X
CIRC10:
    LDX #3
CIRC20:
    LDA XRADUS,X
    STA XDIST2,X
    DEX
    BPL CIRC20
    LDA #$90
    JSR ANGDST
    LDX #7
CIRC30:
    LDA XDIST1,X
    STA XRCOS,X
    DEX
    BPL CIRC30
    JSR CIRSUB
    JSR DSTPOS
    LDX #2
    JSR OPTBYT
    TXA
    BNE CIRCLE_INC_OK
    JMP FCERR
CIRCLE_INC_OK:
    STX CIRCLE_SEGMENT
    CLC
CIRC45:
    LDA CIRCLE_SEGMENT
    ADC ANGBEG
    STA ANGBEG
    BCC CIRC50
    INC ANGBEG+1
CIRC50:
    LDX #ANGEND-VWORK
    LDY #ANGBEG-VWORK
    JSR SUBTWO
    BCS CIREND
    JSR CIRSUB
    JSR DRAWLN
    BCC CIRC45
CIREND:
    LDY #ANGEND-VWORK
    JSR CIRS10
    JMP DRAWLN

;; Computes the point of the CIRCLE ellipse at arc angle ANGBEG: the radius-times-rotation products in XRCOS are
;; multiplied by the arc angle's sine and cosine, and the result is added to the centre. Also reached through the
;; JCIRSUB jump vector.
;; In: ANGBEG = arc angle in degrees, XRCOS = 8 bytes of radius times rotation sine/cosine, XCENTR/YCENTR = centre
;; Out: XDEST/YDEST = point
CIRSUB:
    LDY #ANGBEG-VWORK

;; CIRSUB for an angle held elsewhere in the graphics work area; CIRCLE uses it with ANGEND for the closing point of
;; an arc.
;; In: Y = offset of the angle from VWORK
CIRS10:
    JSR GETANG
    LDX #7
CIRSUB_COPY_DIST:
    LDA XRCOS,X
    STA XDIST1,X
    DEX
    BPL CIRSUB_COPY_DIST
    LDA #$50
    JSR ANGDST
    LDA #$10

;; Forms a point from the centre and four distances: XDEST = XCENTR +/- XDIST1 +/- YDIST1 and YDEST = YCENTR +/-
;; XDIST2 +/- YDIST2. The four signs are the high bits of A, taken from bit 7 down (a 1 subtracts); the bits of
;; ANGCNT+1 are shifted into ANGCNT behind them.
;; In: A = sign bits in bits 7-4, ANGCNT+1 = further pattern bits, XCENTR/YCENTR, XDIST1, YDIST1, XDIST2, YDIST2
;; Out: XDEST/YDEST = point, ANGCNT = A shifted left 4 with the top of ANGCNT+1 shifted in
ANGLPT:
    STA ANGCNT
    LDY #XCENTR-VWORK
    LDX #XDIST1-VWORK
ANGLPT_AXIS_LOOP:
    ASL ANGCNT+1
    ROL ANGCNT
    JSR DOTWO
    INX
    INX
    ASL ANGCNT+1
    ROL ANGCNT
    JSR DOTWO2
    PHA
    TYA
    PHA
    LDY #YCENTR-VWORK
    INX
    INX
    CPX #XDIST2-VWORK
    BEQ ANGLPT_AXIS_LOOP
    LDX #3
ANGLPT_STORE_DEST:
    PLA
    STA XDEST,X
    DEX
    BPL ANGLPT_STORE_DEST
    RTS

;; Runs DRAW [source][,x,y][TO x,y]...: each point after a comma is plotted and becomes the pixel cursor, each point
;; after TO is joined to the previous one by a line. With no points at all it plots the pixel cursor. Returns at
;; anything other than a comma or TO, leaving the caller to report a syntax error if the statement does not end there.
;; Called through the statement dispatch table.
DRAW:
    JSR ISGRAP
    LDX #1
    STX COLSEL
    JSR CHRGOT
    CMP #TOTK
    BEQ DRAW_NEXT
    JSR INCOLR
    JSR CHRGOT
    BNE DRAW_NEXT
    JMP GPLOT
DRAW_NEXT:
    JSR CHRGOT
    CMP #','
    BEQ DRAW_POINT
    CMP #TOTK
    BEQ DRAW_POINT
    RTS
DRAW_POINT:
    PHA
    JSR CHRGET
    LDX #XDEST-VWORK
    JSR INCORD
    PLA
    BPL DRAW_PLOT_ONLY
    JSR DRAWLN
    JMP DRAW_NEXT
DRAW_PLOT_ONLY:
    JSR DSTPOS
    JSR GPLOT
    JMP DRAW_NEXT

;; Runs CHAR [source],column,row[,string$][,reverse]: on the text screen (when _GRAPHM is 0, so GRAPHIC 5 after a
;; bitmap mode still draws on the bitmap) it moves the cursor within the window and prints the string, bracketed by
;; RVS ON/OFF when reverse is odd; on a bitmap it draws the characters from the character ROM. The text limits come
;; from SCRORG; on the bitmap the checks accept column 40 and row 25, one more than the screen has, and row 25 would
;; read past the 25-entry line tables (seems to be an oversight). In REVISION = 2 the cursor was set through the
;; Kernal PLOT and the RVS codes printed without the I/O block in context, which wrote to RAM at $D600/$D601 (release
;; note 4). Called through the statement dispatch table.
CHAR:
    JSR INCOLR
    LDX #LLEN+1
    LDY #NLINES+1
    LDA _GRAPHM
    BNE CHAR_SET_LIMITS
    JSR _SCREEN_ORG
    INX
    INY
CHAR_SET_LIMITS:
    STX COLCNT
    STY ROWCNT
    JSR COMBYT
    CPX COLCNT
    BCS CHARER
    STX COLCNT
    JSR COMBYT
    CPX ROWCNT
    BCC CHAR10
CHARER:
    JMP FCERR
CHAR10:
    STX ROWCNT
    JSR CHRGOT
    BNE CHAR_GET_STRING
    LDA #0
    BEQ CHAR_HAVE_STRING
CHAR_GET_STRING:
    JSR CHKCOM
    JSR FRMSTR
CHAR_HAVE_STRING:
    STA SW_ROM_RAM0
    STA NUMCNT
    TYA
    PHA
    TXA
    PHA
    JSR OPTZER
    TXA
    ROR
    ROR XYSGN
    PLA
    STA INDEX
    PLA
    STA INDEX+1
    LDA _GRAPHM
    BNE CHAR20
    LDX ROWCNT
    LDY COLCNT
    CLC
.if REVISION = 2
    JSR K_JPLOT
.else
    JSR CHAR_PATCH
.endif
    LDY #0
    BIT XYSGN
    BPL CHAR_TEXT_LOOP
    LDA #18
.if REVISION = 2
    JSR _PRINT
.else
    JSR K_PRINT
.endif
CHAR_TEXT_LOOP:
    CPY NUMCNT
    BEQ CHAR_TEXT_DONE
    JSR INDIN1_RAM1
    JSR PUT_IO_IN_MAP
    JSR _PRINT
    INY
    BNE CHAR_TEXT_LOOP
CHAR_TEXT_DONE:
    BIT XYSGN
    BPL CHAR_TEXT_EXIT
    LDA #146
.if REVISION = 2
    JSR _PRINT
.else
    JSR K_PRINT
.endif
CHAR_TEXT_EXIT:
    RTS

;; CHAR on a bitmap: draws each character with CHRDSP, handles codes 14 and 142 by switching between the lower/upper
;; and upper/graphic sets, wraps after column 39, and stops rather than wrap onto row 24. It also loads FOREGROUND
;; with a colour chosen from the source and restores it at the end, but nothing in the drawing path reads FOREGROUND
;; (DOCOLR uses FG_BG/FG_MC1), so this seems to have no effect. After a set-switch code the wrap test compares the
;; string offset rather than the column, so a long string can wrap early (possible bug).
CHAR20:
    JSR ISGRAP
    LDA UPPER_GRAPHIC
    STA CHARACTER_ROM
    LDA FOREGROUND
    TAX
    PHA
    LDA COLSEL
    PHA
    BIT _GRAPHM
    BPL CHAR25
    PLA
    BEQ CHAR27
    LSR
    BEQ CHAR27
    LDX MULTICOLOR_1
    BCC CHAR27
    LDX MULTICOLOR_2
    BCS CHAR27
CHAR25:
    LDX FOREGROUND
    PLA
    BNE CHAR27
    JSR PUT_IO_IN_MAP
    LDX VIC_BACKGROUND
CHAR27:
    STX FOREGROUND
    LDX ROWCNT
    LDY #0
    STY STRCNT
CHAR30:
    LDY STRCNT
    INC STRCNT
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    DEC NUMCNT
    BMI CHAR50
    CMP #14
    BNE CHAR_TEST_UPPER
    LDA UPPER_LOWER
    BNE CHAR_SET_ROM
CHAR_TEST_UPPER:
    CMP #142
    BNE CHAR_DRAW_ONE
    LDA UPPER_GRAPHIC
CHAR_SET_ROM:
    STA CHARACTER_ROM
    BNE CHAR_TEST_WRAP
CHAR_DRAW_ONE:
    LDY COLCNT
    JSR CHRDSP
    INC COLCNT
CHAR_TEST_WRAP:
    CPY #LLEN-1
    BCC CHAR30
    LDY #0
    STY COLCNT
    INX
    CPX #24
    BCC CHAR30
CHAR50:
    PLA
    STA FOREGROUND
    RTS

;; Draws one character cell on the bitmap from the character ROM: sets the cell's colour with DOCOLR, then copies the
;; 8 glyph bytes, inverted when XYSGN bit 7 is set; in multicolor mode only every other bit is used and the bit pairs
;; are chosen from the colour source. The bitmap address is the text line address times 8. The code is used as
;; PETSCII: bit 6 is dropped and bit 7 becomes bit 6 of the glyph number. Also called by SPRDEF.
;; In: A = character code, X = row 0-24, Y = column 0-39, CHARACTER_ROM = high byte of the character set, XYSGN bit 7
;; = reverse, COLSEL = colour source
;; Keeps: A, X, Y
CHRDSP:
    PHA
    JSR DOCOLR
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
    STA SW_ROM_RAM0
    LDA #0
    STA Z_P_TEMP_1
    PLA
    PHA
    ASL
    ROL Z_P_TEMP_1
    ASL
    ASL
    ROL Z_P_TEMP_1
    STA INDEX2
    LDA Z_P_TEMP_1
    ADC CHARACTER_ROM
    STA INDEX2+1
    TYA
    PHA
    LDY #7
MOVCHR:
    LDA XYSGN
    ASL
    LDA (INDEX2),Y
    BCC MOVCH0
    EOR #$FF
MOVCH0:
    BIT _GRAPHM
    BPL DOCHR0
    AND #$AA
    STA Z_P_TEMP_1
    LDA COLSEL
    BNE MOVCH1
    LDA Z_P_TEMP_1
    BCS MOVRVS
    LSR
    EOR Z_P_TEMP_1
    EOR #$AA
    BNE DOCHR0
MOVRVS:
    ORA #$55
    BNE DOCHR0
MOVCH1:
    CMP #2
    BNE MOVCH2
    LDA Z_P_TEMP_1
    BCS DOCHR0
MOVCH2:
    BCC MOVCH3
    LDA Z_P_TEMP_1
    LSR
    EOR Z_P_TEMP_1
    BCC DOCHR0
MOVCH3:
    LDA Z_P_TEMP_1
    LSR
DOCHR0:
    STA (GRAPNT),Y
    DEY
    BPL MOVCHR
    PLA
    TAY
    PLA
    RTS

;; Runs LOCATE x,y: moves the pixel cursor to the point without plotting. Called through the statement dispatch table.
LOCATE:
    JSR ISGRAP
    LDX #XDEST-VWORK
    JSR INCORD
    JMP DSTPOS

;; Runs SCALE n[,xmax,ymax]: turns coordinate scaling off (0) or on (1); 2 or more is an illegal quantity. Without
;; limits the factors are set for a 0-1023 range on both axes (x halved in multicolor mode). With limits the factors
;; are INT(320*65535/xmax) and INT(200*65535/ymax); each limit must be below 32768 and give a factor of 1-65535, so in
;; practice xmax >= 320 and ymax >= 200. The explicit x factor is not halved in multicolor mode, unlike the default
;; (possible oversight). Called through the statement dispatch table.
SCALE:
    JSR GETBYT
    CPX #2
    BCC SCALE_FLAG_OK
    JMP FCERR
SCALE_FLAG_OK:
    STX SCALEM
    JSR CHRGOT
    BNE SCALE_GET_MAX
    LDX #0
    LDA #LLEN+LLEN
    LDY #NLINES+NLINES
    BIT _GRAPHM
    BPL SCALE_SET_DEFAULT
    LSR
SCALE_SET_DEFAULT:
    STX SCALE_X
    STA SCALE_X+1
    STX SCALE_Y
    STY SCALE_Y+1
    RTS
SCALE_GET_MAX:
    JSR GET_LT_32768
    LDA #<N20971200
    LDY #>N20971200
    JSR ROMUPK
    JSR FDIVT
    JSR GETADR
    CMP #0
    BNE SCALE_X_OK
    CPY #0
    BEQ BAD_BAD_VALUE
SCALE_X_OK:
    PHA
    TYA
    PHA
    JSR GET_LT_32768
    LDA #<N13107000
    LDY #>N13107000
    JSR ROMUPK
    JSR FDIVT
    JSR GETADR
    CMP #0
    BNE SCALE_Y_OK
    CPY #0
    BEQ BAD_BAD_VALUE
SCALE_Y_OK:
    STY SCALE_Y
    STA SCALE_Y+1
    PLA
    STA SCALE_X
    PLA
    STA SCALE_X+1
    RTS

;; Skips a comma and evaluates a numeric expression for SCALE, giving ILLEGAL QUANTITY when it is negative or 32768 or
;; more.
;; Out: FAC1 = value
GET_LT_32768:
    JSR CHKCOM
    JSR FRMNUM
    LDA FACSGN
    BMI BAD_BAD_VALUE
    LDA FACEXP
    CMP #$90
    BCS BAD_BAD_VALUE
    RTS

;; Illegal quantity exit for SCALE.
BAD_BAD_VALUE:
    JMP FCERR

;; The constant 320*65535 = 20971200 in packed floating point, divided by xmax to get the SCALE x factor.
N20971200:
    .byte $99,$1F,$FF,$60,$00

;; The constant 200*65535 = 13107000 in packed floating point, divided by ymax to get the SCALE y factor.
N13107000:
    .byte $98,$47,$FF,$38,$00

;; Runs COLOR n,v[,lum]: sets colour v (1-16) for source n: 0 VIC background, 1 bitmap foreground, 2 multicolor 1, 3
;; multicolor 2, 4 VIC border, 5 text colour of the active text screen (translated through _8563_ADJUST into the low
;; nibble when the 80-column screen is active, keeping its attribute bits), 6 the 8563 background (register 26). The
;; VDC is accessed directly without waiting for its ready bit. A third argument is read and ignored, for compatibility
;; with Plus/4 programs. Out-of-range values are illegal quantities. Called through the statement dispatch table.
COLOR:
    JSR GETBYT
    CPX #7
    BCS SCLERR
    STX Z_P_TEMP_1
    JSR COMBYT
    DEX
    CPX #16
    BCS SCLERR
    JSR PUT_IO_IN_MAP
    TXA
    LDX Z_P_TEMP_1
    CPX #1
    BEQ COLOR_FOREGROUND
    BCS COLOR_ABOVE_1
    STA VIC_BACKGROUND
    BNE COLOR_DONE
COLOR_FOREGROUND:
    STA FOREGROUND
    BEQ COLOR_DONE
COLOR_ABOVE_1:
    CPX #3
    BEQ COLOR_MULTI_2
    BCS COLOR_ABOVE_3
    STA MULTICOLOR_1
    BNE COLOR_DONE
COLOR_MULTI_2:
    STA MULTICOLOR_2
    BEQ COLOR_DONE
COLOR_ABOVE_3:
    CPX #5
    BEQ COLOR_TEXT
    BCS COLOR_VDC_BACKGROUND
    STA VIC_BORDER
    BNE COLOR_DONE
COLOR_TEXT:
    BIT _MODE
    BPL COLOR_STORE_TEXT
    TAX
    LDA _TEXT_COLOR
    AND #$F0
    ORA _8563_ADJUST,X
COLOR_STORE_TEXT:
    STA _TEXT_COLOR
    JMP COLOR_DONE
COLOR_VDC_BACKGROUND:
    TAX
    LDA #26
    STA _8563_ADDR
    LDA _8563_DATA
    AND #$F0
    ORA _8563_ADJUST,X
    STA _8563_DATA
COLOR_DONE:
    JSR SET_PACKED_COLOR
    JMP OPTBYT

;; Illegal quantity exit for COLOR.
SCLERR:
    JMP FCERR

;; Translation from VIC colour numbers 0-15 to the 8563's RGBI colour numbers, used for COLOR 5 on the 80-column
;; screen and COLOR 6.
_8563_ADJUST:
    .byte $0,$F,$8,$7,$B,$4,$2,$D
    .byte $A,$C,$9,$6,$1,$5,$3,$E

;; Recomputes the packed colour bytes used to colour bitmap cells: FG_BG = foreground in the high nibble with the VIC
;; background in the low nibble, FG_MC1 = foreground with multicolor 1. Called by COLOR and by BASIC initialisation.
;; Leaves the I/O block in context. On exit: FG_BG, FG_MC1 updated.
SET_PACKED_COLOR:
    LDA FOREGROUND
    ASL
    ASL
    ASL
    ASL
    STA Z_P_TEMP_1
    JSR PUT_IO_IN_MAP
    LDA VIC_BACKGROUND
    AND #$0F
    ORA Z_P_TEMP_1
    STA FG_BG
    LDA MULTICOLOR_1
    ORA Z_P_TEMP_1
    STA FG_MC1
    RTS

;; Runs SCNCLR [n]: clears the screen of GRAPHIC mode n (0-5). Without an argument it clears what is in use: the
;; 80-column screen when it is active, and the 40-column text screen or bitmap of the current mode. Called through the
;; statement dispatch table.
;; In: zero = set when no argument follows
SCNCLR:
    BNE SCNCLR_GET_ARG
    JSR UNPACK_GRAPHM
    CMP #5
    BCC SCNCLR_DEFAULT_MODE
    SBC #5
    BEQ CLEAR_80
    PHA
    JSR CLEAR_80
    PLA
SCNCLR_DEFAULT_MODE:
    TAX
    JMP SCNCLR_2
SCNCLR_GET_ARG:
    JSR GETBYT

;; Clears the screen of GRAPHIC mode X; entry used by GRAPHIC when its clear flag is set. Mode 5 clears the 80-column
;; screen, above 5 is an illegal quantity.
;; In: X = mode 0-5
SCNCLR_1:
    CPX #5
    BEQ CLEAR_80
    BCC SCNCLR_2
    JMP FCERR

;; Clears for GRAPHIC mode 0-4: mode 0 clears the 40-column text screen; bitmap modes require an allocated graphics
;; area, clear the 40-column text screen and put its cursor on the split line in split modes, fill the second colour
;; RAM bank with multicolor 2 in modes 2 and 3 (the split multicolor mode 4 skips it: the test is bit 1 of the mode),
;; clear the bitmap with CLEAR_GRAPHICS and home the pixel cursor.
;; In: X = mode 0-4
SCNCLR_2:
    TXA
    BEQ CLEAR_40
    JSR ISGRAP
    TXA
    PHA
    AND #1
    BNE SCNCLR_TEST_MULTI
    JSR CLEAR_40
    LDA _MODE
    PHA
    BPL SCNCLR_SPLIT_CURSOR
    JSR _SWAPPER
SCNCLR_SPLIT_CURSOR:
    LDA _SPLIT
    SEC
    SBC #$30
    LSR
    LSR
    LSR
    TAX
    LDY #0
    CLC
    JSR K_JPLOT
    PLA
    BPL SCNCLR_TEST_MULTI
    JSR _SWAPPER
SCNCLR_TEST_MULTI:
    PLA
    AND #2
    BEQ SCNCLR_BITMAP
    JSR CLEAR_HIGH_COLOR
SCNCLR_BITMAP:
    JSR CLEAR_GRAPHICS
    LDA #0
    LDX #3
SCNCLR_HOME_LOOP:
    STA XPOS,X
    DEX
    BPL SCNCLR_HOME_LOOP
    RTS

;; Clears the 80-column text screen by printing CLR (code 147), swapping the screen editor to it and back when the
;; 40-column screen is active.
CLEAR_80:
    LDA _MODE
    PHA
    BMI CLEAR_80_PRINT
    JSR _SWAPPER
CLEAR_80_PRINT:
    LDA #$93
    JSR K_BSOUT
    PLA
    BMI CLEAR_80_EXIT
    JSR _SWAPPER
CLEAR_80_EXIT:
    RTS

;; Clears the 40-column text screen by printing CLR (code 147), swapping the screen editor to it and back when the
;; 80-column screen is active.
CLEAR_40:
    LDA _MODE
    PHA
    BPL CLEAR_40_PRINT
    JSR _SWAPPER
CLEAR_40_PRINT:
    LDA #$93
    JSR K_BSOUT
    PLA
    BPL CLEAR_40_EXIT
    JSR _SWAPPER
CLEAR_40_EXIT:
    RTS

;; Fills whole pages with one byte, starting at page Y. X = 0 fills 256 pages.
;; In: A = fill byte, Y = high byte of the first page, X = number of pages
;; Out: X = 0, Y = 0, GRAPNT = address after the last page
;; Keeps: A
SCREEN_FILL:
    STY GRAPNT+1
    LDY #0
    STY GRAPNT
SCREEN_FILL_LOOP:
    STA (GRAPNT),Y
    DEY
    BNE SCREEN_FILL_LOOP
    INC GRAPNT+1
    DEX
    BNE SCREEN_FILL_LOOP
    RTS

;; Fills the 1K of colour RAM at $D800 with multicolor 2, with bit 0 of the processor port cleared so that the other
;; colour RAM bank is the one written (the bank DOCOLR also uses for multicolor 2). Runs with interrupts disabled and
;; restores the port.
CLEAR_HIGH_COLOR:
    JSR PUT_IO_IN_MAP
    SEI
    LDA _6510_DATA_REG
    PHA
    AND #%11111110
    STA _6510_DATA_REG
    LDA MULTICOLOR_2
    LDY #>COLOR_RAM_HI
    LDX #4
    JSR SCREEN_FILL
    PLA
    STA _6510_DATA_REG
    CLI
    RTS

;; Clears the 8K bitmap at $2000, fills the video matrix at $1C00 with FG_BG (hi-res) or FG_MC1 (multicolor), then
;; rewrites the eight sprite pointers at the end of the matrix to point at the sprite data at $0E00. Also called by
;; SPRDEF.
CLEAR_GRAPHICS:
    LDA #0
    LDY #>GRAPHIC_BASE
    LDX #32
    JSR SCREEN_FILL
    LDA FG_BG
    BIT _GRAPHM
    BPL CLEAR_GRAPHICS_MATRIX
    LDA FG_MC1
CLEAR_GRAPHICS_MATRIX:
    JSR PUT_IO_IN_MAP
    LDY #>COLOR_RAM_LO
    LDX #4
    JSR SCREEN_FILL
    LDX #SPRITE_BASE/64+7
    LDY #7
CLEAR_GRAPHICS_SPRITE_PTRS:
    TXA
    STA COLOR_RAM_LO+$3F8,Y
    DEX
    DEY
    BPL CLEAR_GRAPHICS_SPRITE_PTRS
    RTS

;; Runs GRAPHIC n[,clear][,split] and GRAPHIC CLR. GRAPHIC CLR releases the bitmap memory (moving the program back
;; down) and sets _GRAPHM to 0 (text). For n = 0-4 it sets the mode from MODES, allocating the 9K graphics area when
;; needed, and switches the display to the 40-column screen for modes 0, 2 and 4; n = 5 switches to the 80-column
;; screen, turning a split mode into full graphics when it switches from 40 columns. The split line (0-25, default 20;
;; the listing's header says 19) is stored as a raster value, a clear flag of 1 clears the screen through SCNCLR_1,
;; and scaling is always turned off. Called through the statement dispatch table.
;; In: A = character after the GRAPHIC token
GRAPHIC:
    CMP #CLRTK
    BNE GRAPHIC_GET_MODE
    JSR CLRHIR
    JSR CHRGET
    LDA #0
    STA _GRAPHM
    RTS
GRAPHIC_GET_MODE:
    JSR GETBYT
    TXA
    PHA
    CPX #5
    BEQ GRAPHIC_TO_80
    BCS GRAPER
    LDA MODES,X
    STA _GRAPHM
    BEQ GRAPHIC_TO_40
    JSR SETHIR
    BIT _GRAPHM
    BVC GRAPHIC_GET_CLEAR
GRAPHIC_TO_40:
    BIT _MODE
    BPL GRAPHIC_GET_CLEAR
GRAPHIC_SWAP:
    JSR _SWAPPER
GRAPHIC_GET_CLEAR:
    JSR OPTZER
    CPX #2
    BCS GRAPER
    TXA
    PHA
    LDX #20
    JSR OPTBYT
    CPX #26
    BCS GRAPER
    TXA
    ASL
    ASL
    ASL
    ADC #$30
    STA _SPLIT
    PLA
    TAY
    PLA
    TAX
    TYA
    BEQ GRAPHIC_SCALE_OFF
    JSR SCNCLR_1
GRAPHIC_SCALE_OFF:
    LDA #0
    STA SCALEM
    RTS
GRAPHIC_TO_80:
    BIT _MODE
    BMI GRAPHIC_GET_CLEAR
    LDA _GRAPHM
    AND #%10111111
    STA _GRAPHM
    JMP GRAPHIC_SWAP

;; Illegal quantity exit for GRAPHIC.
GRAPER:
    JMP FCERR

;; _GRAPHM values for GRAPHIC modes 0-4: bit 5 = bitmap, bit 6 = split screen, bit 7 = multicolor.
MODES:
    .byte 0,$20,$60,$A0,$E0
