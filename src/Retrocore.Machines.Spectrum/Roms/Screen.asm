; retrocore: style=strict

;; The screen as a whole: its colors, clearing it, scrolling it, and the address of a line.

;; Makes the permanent colors the temporary ones: the upper part's, or for the lower part the border's, with no `OVER`
;; or `INVERSE`.
;; Keeps: BC, DE
;; Also: TEMPS (SPECROM)
.proc SetTemporaryColors
    XOR A
    LD HL,[PermanentColors]
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JR Z,Store
    LD H,A                              ; a mask of 0: all of the color counts
    LD L,[IY+BorderColor-ErrorNumber]
    ;; Also: TEMPS_1 (SPECROM)
    Store:
    LD [TemporaryColors],HL
    LD HL,PrintFlags
    JR NZ,Merge                         ; the lower part's flags are all 0
    LD A,[HL]
    RRCA                                ; each permanent flag comes to the place of its temporary one
    ;; Also: TEMPS_2 (SPECROM)
    Merge:
    XOR [HL]
    AND %01010101                       ; the temporary ones
    XOR [HL]
    LD [HL],A
    RET
.endproc

;; Clears the screen, for `CLS` too.
;; Also: CLS (SPECROM)
.proc ClearScreen
    CALL ClearAll
.endproc

;; Clears the lower part of the screen, brings it back to two lines, and makes it the place to print.
;; Also: CLS_LOWER (SPECROM)
.proc ClearLowerScreen
    LD HL,ScreenFlags
    RES 5,[HL]
    SET 0,[HL]
    CALL SetTemporaryColors
    LD B,[IY+LowerLines-ErrorNumber]
    CALL ClearLines
    LD HL,Colors+22*COLUMNS             ; the end of the upper part, as it is with two lines
    LD A,[PermanentColors]              ; lines that were the lower part's get the upper part's color
    DEC B
    JR Count
    ;; Also: CLS_1 (SPECROM)
    NextLine:
    LD C,COLUMNS
    ;; Also: CLS_2 (SPECROM)
    NextSquare:
    DEC HL
    LD [HL],A
    DEC C
    JR NZ,NextSquare
    ;; Also: CLS_3 (SPECROM)
    Count:
    DJNZ NextLine
    LD [IY+LowerLines-ErrorNumber],2
.endproc

;; Makes the keyboard's channel the current one, with the ROM's routines, and puts its place at the start of the lower
;; part's second line.
;; Also: CL_CHAN (SPECROM)
.proc ResetLowerChannel
    LD A,LOWER_STREAM
    CALL OpenChannel
    LD HL,[CurrentChannel]
    LD DE,PrintCharacter
    AND A                               ; carry = clear, for the first of two turns
    ;; Also: CL_CHAN_A (SPECROM)
    NextRoutine:
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,ReadKey
    CCF
    JR C,NextRoutine
    LD BC,(LINE_0-1)<<8|COLUMN_0
    JR SetPlace
.endproc

;; Clears the whole screen, and starts printing and plotting from the start.
;; Also: CL_ALL (SPECROM)
.proc ClearAll
    LD HL,0
    LD [PlotPosition],HL
    RES SCREEN_USED,[IY+MoreFlags-ErrorNumber]
    CALL ResetLowerChannel
    LD A,UPPER_STREAM
    CALL OpenChannel
    CALL SetTemporaryColors
    LD B,LINE_0
    CALL ClearLines
    LD HL,[CurrentChannel]
    LD DE,PrintCharacter
    LD [HL],E
    INC HL
    LD [HL],D
    LD [IY+ScrollCount-ErrorNumber],1   ; so the first scroll asks
    LD BC,LINE_0<<8|COLUMN_0
.endproc

;; Sets the place where printing goes on, in the current channel.
;; In: B = 24 less the line; C = 33 less the column
;; Out: HL = the place's address
;; Also: CL_SET (SPECROM)
.proc SetPlace
    LD HL,PrinterBuffer
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR NZ,AddColumn
    LD A,B
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JR Z,GetAddress
    ADD A,[IY+LowerLines-ErrorNumber]   ; its lines count from its own top
    SUB LINE_0
    ;; Also: CL_SET_1 (SPECROM)
    GetAddress:
    PUSH BC
    LD B,A
    CALL GetLineAddress
    POP BC
    ;; Also: CL_SET_2 (SPECROM)
    AddColumn:
    LD A,COLUMN_0
    SUB C
    LD E,A
    LD D,0
    ADD HL,DE
    JP StorePlace
.endproc

;; Scrolls the whole screen up a line.
;; Also: CL_SC_ALL (SPECROM)
.proc ScrollScreen
    LD B,LINE_0-1
.endproc

;; Scrolls the last lines of the screen up a line, and clears the last one.
;;
;; The screen has three parts of eight lines. Within one, the same row of each line follows the one before by 32 bytes,
;; so a copy moves up to eight lines at once. The first line of a part goes to the last of the part before on its own.
;; In: B = the lines that move, up to the last
;; Also: CL_SCROLL (SPECROM)
.proc ScrollLines
    CALL GetLineAddress
    LD C,8                              ; rows
    ;; Also: CL_SCR_1 (SPECROM)
    NextRow:
    PUSH BC
    PUSH HL
    LD A,B
    AND 7
    LD A,B
    JR NZ,WithinPart                    ; it isn't a part's first line
    ;; Also: CL_SCR_2 (SPECROM)
    NextPart:
    EX DE,HL
    LD HL,-(PART_SIZE-(PART_SIZE/8-COLUMNS)) & $FFFF ; to the last line of the part before
    ADD HL,DE
    EX DE,HL
    LD BC,COLUMNS
    DEC A
    LDIR
    ;; Also: CL_SCR_3 (SPECROM)
    WithinPart:
    EX DE,HL
    LD HL,-COLUMNS & $FFFF
    ADD HL,DE
    EX DE,HL
    LD B,A
    AND 7
    RRCA
    RRCA
    RRCA
    LD C,A                              ; 32 times the lines in this part that move
    LD A,B
    LD B,0
    LDIR
    LD B,>(PART_SIZE-PART_SIZE/8)       ; on to the next part
    ADD HL,BC
    AND $F8
    JR NZ,NextPart                      ; more parts follow
    POP HL
    INC H
    POP BC
    DEC C
    JR NZ,NextRow
    CALL GetLineColors
    LD HL,-COLUMNS & $FFFF
    ADD HL,DE
    EX DE,HL
    LDIR                                ; the colors, too
    LD B,1
.endproc

;; Clears the last lines of the screen, dots and colors.
;; In: B = the lines
;; Out: C = 33, for a line's start
;; Keeps: B
;; Also: CL_LINE (SPECROM)
.proc ClearLines
    PUSH BC
    CALL GetLineAddress
    LD C,8                              ; rows
    ;; Also: CL_LINE_1 (SPECROM)
    NextRow:
    PUSH BC
    PUSH HL
    LD A,B
    ;; Also: CL_LINE_2 (SPECROM)
    NextPart:
    AND 7
    RRCA
    RRCA
    RRCA
    LD C,A                              ; 32 times the lines in this part, or 0 for all eight
    LD A,B
    LD B,0
    DEC C                               ; one less, as each byte clears the next; 0 comes to 255
    LD D,H
    LD E,L
    LD [HL],0
    INC DE
    LDIR
    LD DE,PART_SIZE-PART_SIZE/8+1
    ADD HL,DE
    DEC A
    AND $F8
    LD B,A
    JR NZ,NextPart
    POP HL
    INC H
    POP BC
    DEC C
    JR NZ,NextRow
    CALL GetLineColors
    LD H,D
    LD L,E
    INC DE
    LD A,[PermanentColors]              ; the upper part's
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JR Z,FillColors
    LD A,[BorderColor]
    ;; Also: CL_LINE_3 (SPECROM)
    FillColors:
    LD [HL],A
    DEC BC
    LDIR
    POP BC
    LD C,COLUMN_0
    RET
.endproc

;; Gets the address of a line's colors, and the length of the colors from there on.
;; In: HL = the line's first row, and 256 for each of 8 rows more; C = 0; B = the lines
;; Out: DE = the colors' address; BC = 32 for each line
;; Also: CL_ATTR (SPECROM)
.proc GetLineColors
    LD A,H
    RRCA
    RRCA
    RRCA
    DEC A                               ; the third of the screen, 0 to 2, as 8 rows more brought a carry
    OR >Colors&$F0
    LD H,A
    EX DE,HL
    LD H,C
    LD L,B
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD B,H
    LD C,L
    RET
.endproc

;; Gets the address of a line's first row.
;; In: B = 24 less the line
;; Out: HL = the address; D = the line
;; Keeps: BC, E
;; Also: CL_ADDR (SPECROM)
.proc GetLineAddress
    LD A,LINE_0
    SUB B
    LD D,A
    RRCA
    RRCA
    RRCA
    AND $E0                             ; the line within its part, times 32
    LD L,A
    LD A,D
    AND $18                             ; the part, times 8
    OR >Screen
    LD H,A
    RET
.endproc
