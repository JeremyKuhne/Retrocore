; retrocore: style=strict
; APPLESOFT: APPLE II STATEMENTS AND LOW-RESOLUTION GRAPHICS ($F1D5-$F3D7)
;
; Machine calls, slot I/O, low-resolution graphics and display controls are followed by memory limits, error
; trapping, program editing, display modes and cassette array transfer, in whose space the IIc and the Apple IIgs have
; the plotting of double low resolution. ReadLowResCoordinates is also used by SCRN in AppleSoft.Expressions.asm. This
; module follows AppleSoft.Initialization.asm.

;; Low-resolution rows; a row must be below it.
LOW_RES_ROWS = 48

;; Low-resolution columns; a column must be below it, but in double low resolution.
LOW_RES_COLUMNS = 40
.if DOUBLE_LOW_RES

;; Double low-resolution columns, on the IIc and the Apple IIgs.
DOUBLE_LOW_RES_COLUMNS = 80

;; The rows of low-resolution blocks above the four text lines of the mixed graphics and text screen.
MIXED_ROWS = 40

;; The top line of the mixed screen's text.
MIXED_TEXT_TOP = 20

;; What a first coordinate must be below: it may be a double low-resolution column.
FIRST_COORDINATE_LIMIT = DOUBLE_LOW_RES_COLUMNS
.else

;; What a first coordinate must be below: it may be a column or a row.
FIRST_COORDINATE_LIMIT = LOW_RES_ROWS
.endif

;; What a second coordinate must be below. The IIc takes a column there too, the second end of an `HLIN`. `HLIN` and
;; `VLIN` check their rows after that, but `PLOT` and `SCRN(` let the IIc's rows through up to 79.
.if APPLE2C != 0
SECOND_COORDINATE_LIMIT = DOUBLE_LOW_RES_COLUMNS
.else
SECOND_COORDINATE_LIMIT = LOW_RES_ROWS
.endif

;; Text screen rows; VTAB's row less one must be below it.
TEXT_ROWS = 24

;; <InverseMask> for normal text: every bit kept.
INVERSE_MASK_NORMAL = $FF

;; <InverseMask> for inverse text: bits 6 and 7 cleared.
INVERSE_MASK_INVERSE = $3F

;; <InverseMask> for flashing text: bit 7 cleared.
INVERSE_MASK_FLASH = $7F

;; <FlashMask> for flashing text: bit 6 set on printable characters.
FLASH_MASK_FLASH = $40

; Machine calls and low-resolution graphics

.scope Statements continued

;; `CALL`: evaluates an address into <LineNumber> and jumps through it; the called code's `rts` returns to the
;; statement loop.
;; Also: CALL (UNKN)
.proc Call
    jsr EvaluateNumber
    jsr ConvertToAddress
    jmp (LineNumber)
.endproc

;; `IN#`: reads a byte and selects that slot for input through the Monitor's <SetInput>.
;; Also: INNUM (UNKN)
.proc InNumber
    jsr EvaluateByte
    txa
    jmp SetInput
.endproc

;; `PR#`: reads a byte and selects that slot for output through the Monitor's <SetOutput>.
;; Also: PRNUM (UNKN)
.proc PrNumber
    jsr EvaluateByte
    txa
    jmp SetOutput
.endproc

.endscope

;; Reads two comma-separated low-resolution coordinates, the first below <FIRST_COORDINATE_LIMIT> and the second below
;; <SECOND_COORDINATE_LIMIT>.
;; Out: LowResFirst = the first coordinate, X = the second, HorizontalLineEnd = VerticalLineEnd = the second
;; Errors: ILLEGAL QUANTITY for a coordinate of 48 or more; on the IIc for one of 80 or more; on the Apple IIgs for a
;;   first one of 80 or more or a second one of 48 or more
;; Also: PLOTFN (UNKN), PLOTFNS (ASTIL)
.proc ReadLowResCoordinates
    jsr EvaluateByte
    cpx #FIRST_COORDINATE_LIMIT
    bcs ToIllegalQuantity
    stx LowResFirst
    lda #','
    jsr CheckCharacter
    jsr EvaluateByte
    cpx #SECOND_COORDINATE_LIMIT
    bcs ToIllegalQuantity
    stx HorizontalLineEnd
    stx VerticalLineEnd
    rts
.endproc

;; Jumps on to <IllegalQuantityError>; the low-resolution and cursor argument checks branch here, and
;; <RejectHighResArgument> jumps here for the high-resolution ones.
;; Also: PLOTF1 (UNKN)
.proc ToIllegalQuantity
    jmp IllegalQuantityError
.endproc

.scope Statements continued

;; Reads a low-resolution line's two endpoints, ordering them, then `AT` and its coordinate.
;; Out: LowResFirst = the lower endpoint, HorizontalLineEnd = VerticalLineEnd = the higher, X = the `AT` coordinate
;; Errors: ILLEGAL QUANTITY for a coordinate of 48 or more; on the IIc for one of 80 or more; on the Apple IIgs for a
;;   first endpoint or an `AT` coordinate of 80 or more or a second endpoint of 48 or more
;; Entry:
;;   Order = orders two endpoints already read, X and <LowResFirst>; the Apple IIgs's Monitor jumps here
;; Also: LINFNS (UNKN)
.proc ReadLowResLine
    jsr ReadLowResCoordinates

    ;; Orders the two endpoints.
    Order:
    cpx LowResFirst
    bcs ReadAt
    lda LowResFirst
    sta HorizontalLineEnd
    sta VerticalLineEnd
    stx LowResFirst

    ;; Requires the `AT` token and reads the line's row or column, below <FIRST_COORDINATE_LIMIT>, into X.
    ;; Also: LINFN1 (UNKN)
    ReadAt:
    lda #<TOKEN_AT
    jsr CheckCharacter
    jsr EvaluateByte
    cpx #FIRST_COORDINATE_LIMIT
    bcs ToIllegalQuantity
    rts
.endproc

.if DOUBLE_LOW_RES
;; `PLOT`: reads the coordinates, checks the column against the mode's width, and plots through <PlotLowRes>.
;; Errors: ILLEGAL QUANTITY for a column past the mode's last or a row not below <SECOND_COORDINATE_LIMIT>: the IIc
;;   takes rows 48 to 79, which the screen does not have
;; Also: PLOT (UNKN)
.proc Plot
    jsr ReadLowResCoordinates
    ldy LowResFirst
    jsr CheckLowResColumn
    txa
    jmp PlotLowRes
.endproc

    ; An unused byte, 0 but in the IIc's first ROM.
.if APPLE2C = 1
    .byte $0D
.else
    .byte $00
.endif

;; `HLIN`: reads the line, on the Apple IIgs through its Monitor's `LowRes::ReadHorizontalLine`, checks its right end
;; against the mode's width and its row, and draws it through <DrawHorizontalLine>.
;; Errors: ILLEGAL QUANTITY for an endpoint past the mode's last column or a row of 48 or more
;; Also: HLIN (UNKN)
.proc HLin
    .if APPLE2GS
    jsr LowRes::ReadHorizontalLine
    .else
    jsr ReadLowResLine
    .endif
    ldy HorizontalLineEnd
    jsr CheckLowResColumn
    cpx #LOW_RES_ROWS
    bcs ToIllegalQuantity
    jmp DrawHorizontalLine
.endproc

;; `VLIN`: reads the line, checks the `AT` column against the mode's width, and draws it through <DrawVerticalLine>,
;; which checks its bottom row.
;; Errors: ILLEGAL QUANTITY for a row of 48 or more or a column past the mode's last
;; Also: VLIN (UNKN)
.proc VLin
    jsr ReadLowResLine
    txa
    tay
    jsr CheckLowResColumn
    lda LowResFirst
    jmp DrawVerticalLine
.endproc

    .byte $00                       ; unused
.else
;; `PLOT`: reads the coordinates, checks that the column is below <LOW_RES_COLUMNS>, and plots through the Monitor's
;; <LowRes::Plot>.
;; Errors: ILLEGAL QUANTITY for a column of 40 or more or a row of 48 or more
;; Also: PLOT (UNKN)
.proc Plot
    jsr ReadLowResCoordinates
    txa
    ldy LowResFirst
    cpy #LOW_RES_COLUMNS
    bcs ToIllegalQuantity
    jmp LowRes::Plot
.endproc

;; `HLIN`: reads the line, checks that its right end is below <LOW_RES_COLUMNS>, and draws it through the Monitor's
;; <LowRes::HorizontalLine>.
;; Errors: ILLEGAL QUANTITY for an endpoint of 40 or more or a row of 48 or more
;; Also: HLIN (UNKN)
.proc HLin
    jsr ReadLowResLine
    txa
    ldy HorizontalLineEnd
    cpy #LOW_RES_COLUMNS
    bcs ToIllegalQuantity
    ldy LowResFirst
    jmp LowRes::HorizontalLine
.endproc

;; `VLIN`: reads the line, checks that the `AT` column is below <LOW_RES_COLUMNS>, and draws it through the Monitor's
;; <LowRes::VerticalLine>.
;; Errors: ILLEGAL QUANTITY for a row of 48 or more or a column of 40 or more
;; Also: VLIN (UNKN)
.proc VLin
    jsr ReadLowResLine
    txa
    tay
    cpy #LOW_RES_COLUMNS
    bcs ToIllegalQuantity
    lda LowResFirst
    jmp LowRes::VerticalLine
.endproc
.endif

;; `COLOR=`: reads a byte and passes it to the Monitor's <LowRes::SetColor>.
;; Also: COLSTM (UNKN)
.proc Color
    jsr EvaluateByte
    txa
    jmp LowRes::SetColor
.endproc

;; `VTAB`: reads a row from 1 to 24 and moves the cursor there through the Monitor's <VerticalTabTo>.
;; Errors: ILLEGAL QUANTITY for a row of 0 or more than 24
;; Also: VTAB (UNKN)
.proc VTab
    jsr EvaluateByte
    dex
    txa
    cmp #TEXT_ROWS
    bcs ToIllegalQuantity
    jmp VerticalTabTo
.endproc

;; `SPEED=`: reads a byte and stores its negation, its two's complement, in <OutputDelay>.
;; Also: SPEED (UNKN)
.proc Speed
    jsr EvaluateByte
    txa
    eor #$FF
    tax
    inx
    stx OutputDelay
    rts
.endproc

;; `TRACE`: sets carry and skips <Statements::NoTrace>'s `clc`, so its `ror` sets bit 7 of <TraceMode>.
;; Also: TRACE (UNKN)
.proc Trace
    sec
    .byte $90                       ; BCC: skips NoTrace's CLC, since carry is set
    ; Falls into NoTrace, past its clc.
.endproc

;; `NOTRACE`: clears carry and rotates it into bit 7 of <TraceMode>, turning tracing off.
;; Also: NOTRAC (UNKN)
.proc NoTrace
    clc
    ror TraceMode
    rts
.endproc

;; `NORMAL`: sets <InverseMask> to <INVERSE_MASK_NORMAL> and clears <FlashMask> through <Statements::SetInverseMask>.
;; The cold start calls it too.
;; Also: NRMSTM (UNKN)
.proc Normal
    lda #INVERSE_MASK_NORMAL
    bne SetInverseMask
.endproc

;; `INVERSE`: loads <INVERSE_MASK_INVERSE> and falls into <Statements::SetInverseMask>.
;; Also: INVERS (UNKN)
.proc Inverse
    lda #INVERSE_MASK_INVERSE
    ; Falls into SetInverseMask.
.endproc

;; Clears X, for no flashing, and falls into <Statements::SetTextMasks>.
;; In: A = the inverse mask
;; Also: INVER1 (UNKN)
.proc SetInverseMask
    ldx #0
    ; Falls into SetTextMasks.
.endproc

;; Stores the masks output applies to text.
;; In: A = the inverse mask, for <InverseMask>; X = the flash mask, for <FlashMask>
;; Also: INVER2 (UNKN)
.proc SetTextMasks
    sta InverseMask
    stx FlashMask
    rts
.endproc

;; `FLASH`: sets <InverseMask> to <INVERSE_MASK_FLASH> and <FlashMask> to <FLASH_MASK_FLASH> through
;; <Statements::SetTextMasks>.
;; Also: FLASH (UNKN)
.proc Flash
    lda #INVERSE_MASK_FLASH
    ldx #FLASH_MASK_FLASH
    bne SetTextMasks
.endproc

; Memory limits, error trapping and editing

;; `HIMEM:`: evaluates an address and, unless it is below <ArraysEnd>, sets <MemoryTop> and <StringsBottom> to it. It
;; does not move strings already above the new top.
;; Errors: OUT OF MEMORY for an address below <ArraysEnd>
;; Entry:
;;   ToOutOfMemory = jumps on to <ReportOutOfMemory>; <Statements::LoMem> branches here
;; Also: HIMEM (UNKN)
.proc HiMem
    jsr EvaluateNumber
    jsr ConvertToAddress
    lda LineNumber
    cmp ArraysEnd
    lda LineNumber+1
    sbc ArraysEnd+1
    bcs SetMemoryTop

    ;; Jumps on to <ReportOutOfMemory>.
    ;; Also: HIMEM1 (UNKN)
    ToOutOfMemory:
    jmp ReportOutOfMemory

    ;; Stores <LineNumber> in <MemoryTop> and <StringsBottom>.
    ;; Also: HIMEM2 (UNKN)
    SetMemoryTop:
    lda LineNumber
    sta MemoryTop
    sta StringsBottom
    lda LineNumber+1
    sta MemoryTop+1
    sta StringsBottom+1
    rts
.endproc

;; `LOMEM:`: evaluates an address and, if it is below <MemoryTop> and not below <VariablesStart>, sets
;; <VariablesStart> to it and clears the variables.
;; Errors: OUT OF MEMORY for an address at or above <MemoryTop> or below <VariablesStart>
;; Also: LOMEM (UNKN)
.proc LoMem
    jsr EvaluateNumber
    jsr ConvertToAddress
    lda LineNumber
    cmp MemoryTop
    lda LineNumber+1
    sbc MemoryTop+1
    bcs HiMem::ToOutOfMemory
    lda LineNumber
    cmp VariablesStart
    lda LineNumber+1
    sbc VariablesStart+1
    bcc HiMem::ToOutOfMemory
    lda LineNumber
    sta VariablesStart
    lda LineNumber+1
    sta VariablesStart+1
    jmp ClearVariables
.endproc

;; `ONERR GOTO`: requires `GOTO`, saves <TextPointer> in <OnErrorText> and <CurrentLine> in <OnErrorLine>, sets bit 7
;; of <OnErrorActive>, then skips the rest of the line.
;; Also: ONERR (UNKN)
.proc OnErr
    lda #<TOKEN_GOTO
    jsr CheckCharacter
    lda TextPointer
    sta OnErrorText
    lda TextPointer+1
    sta OnErrorText+1
    sec
    ror OnErrorActive
    lda CurrentLine
    sta OnErrorLine
    lda CurrentLine+1
    sta OnErrorLine+1
    jsr FindLineEnd
    jmp AdvanceTextPointer
.endproc

.endscope

;; Gives a trapped error to the `ONERR` handler.
;;
;; It saves the error code, <StatementStack>, <CurrentLine> and <StoppedText> for `RESUME`, restores the handler's
;; position and line, and runs its `GOTO`.
;; In: X = the error code
;; Also: HANDLE (UNKN), HANDLERR (ASTIL)
.proc TrapError
    stx ErrorCode
    ldx StatementStack
    stx ErrorStack
    lda CurrentLine
    sta ErrorLine
    lda CurrentLine+1
    sta ErrorLine+1
    lda StoppedText
    sta ErrorText
    lda StoppedText+1
    sta ErrorText+1
    lda OnErrorText
    sta TextPointer
    lda OnErrorText+1
    sta TextPointer+1
    lda OnErrorLine
    sta CurrentLine
    lda OnErrorLine+1
    sta CurrentLine+1
    jsr GetCurrentCharacter
    jsr Statements::GoTo
    jmp NextStatementSavingStack
.endproc

.scope Statements continued

;; `RESUME`: restores <CurrentLine>, <TextPointer> and the stack pointer saved at the error, then goes on to
;; <NextStatementSavingStack>. Apple's Technical Information Library gives RESUME as $F317, the dispatch table's
;; value, one less than this address, so it is not cited here.
;; Also: RESUME (UNKN)
.proc Resume
    lda ErrorLine
    sta CurrentLine
    lda ErrorLine+1
    sta CurrentLine+1
    lda ErrorText
    sta TextPointer
    lda ErrorText+1
    sta TextPointer+1
    ldx ErrorStack
    txs
    jmp NextStatementSavingStack
.endproc

;; Jumps on to <SyntaxError>; <Statements::Del> branches here when its argument does not start with a digit.
;; Also: RESUM1 (UNKN)
.proc ToSyntaxError
    jmp SyntaxError
.endproc

;; `DEL`: finds the first line and the line after the second number, moves the rest of the program down over them,
;; sets <VariablesStart> and relinks the program through <ClearAndRelink>.
;; In: carry = clear for a digit, as <GetNextCharacter> leaves it
;; Also: DEL (UNKN)
.proc Del
    bcs Statements::ToSyntaxError
    ldx ProgramEnd
    stx VariablesStart
    ldx ProgramEnd+1
    stx VariablesStart+1
    jsr ReadLineNumber
    jsr FindLine
    lda SourceStart
    sta Pointer2
    lda SourceStart+1
    sta Pointer2+1
    lda #','
    jsr CheckCharacter
    jsr ReadLineNumber
    inc LineNumber
    bne FindEnd
    inc LineNumber+1

    ;; Finds the first line at or after the upper bound plus one, and returns if it is before the first line's position.
    ;; Also: DEL1 (UNKN)
    FindEnd:
    jsr FindLine
    lda SourceStart
    cmp Pointer2
    lda SourceStart+1
    sbc Pointer2+1
    bcs Move
    rts

    ;; Starts the move with Y = 0.
    ;; Also: DEL11 (UNKN)
    Move:
    ldy #0

    ;; Copies a byte from <SourceStart> to <Pointer2> and advances <SourceStart>.
    ;; Also: DEL111 (UNKN)
    MoveByte:
    lda (SourceStart),y
    sta (Pointer2),y
    inc SourceStart
    bne StepDestination
    inc SourceStart+1

    ;; Advances <Pointer2>.
    ;; Also: DEL112 (UNKN)
    StepDestination:
    inc Pointer2
    bne TestEnd
    inc Pointer2+1

    ;; Loops while <SourceStart> has not passed <VariablesStart>.
    ;; Also: DEL113 (UNKN)
    TestEnd:
    lda VariablesStart
    cmp SourceStart
    lda VariablesStart+1
    sbc SourceStart+1
    bcs MoveByte
    ldx Pointer2+1
    ldy Pointer2
    bne SetVariablesStart
    dex

    ;; Sets <VariablesStart> to <Pointer2> less one and relinks the program.
    ;; Also: DEL114 (UNKN)
    SetVariablesStart:
    dey
    stx VariablesStart+1
    sty VariablesStart
    jmp ClearAndRelink
.endproc

; Display modes, then cassette arrays or the plotting of double low resolution

;; `GR`: reads <HiResOff> and <MixedOn>, then the Monitor's <SetGraphics> shows and clears the low-resolution screen; on
;; the IIc and the Apple IIgs `ShowLowRes` does, for either width.
;; Also: GR (UNKN)
.proc Gr
    lda HiResOff
    lda MixedOn
    .if DOUBLE_LOW_RES
    jmp ShowLowRes
    .else
    jmp SetGraphics
    .endif
.endproc

;; `TEXT`: reads <Page2Off>, then the Monitor's <SetText> selects full-screen text.
;; Also: TEXT (UNKN)
.proc Text
    lda Page2Off
    jmp SetText
.endproc

.if .not DOUBLE_LOW_RES
;; `STORE`: finds the array, writes its three-byte header (the length less one, from <LineNumber>, and the byte after
;; it) to cassette, then its data, both through the Monitor's <WriteCassette>. The enhanced IIe sets the data's range
;; through its `Statements::CallAppleSoftCassette`, the others through `Statements::SetArrayBlock`.
;; Also: STORE (UNKN)
.proc Store
    jsr FindCassetteArray
    ldy #ArrayHeader::LENGTH+1
    lda (SourceStart),y
    tax
    dey
    lda (SourceStart),y
    sbc #1
    bcs WriteLength
    dex

    ;; Stores the length less one in <LineNumber> and writes the header.
    ;; Also: STORE1 (UNKN)
    WriteLength:
    sta LineNumber
    stx LineNumber+1
    jsr WriteCassette
    .if ENHNCD
    jsr CallAppleSoftCassette
    .else
    jsr SetArrayBlock
    .endif
    jmp WriteCassette
.endproc

;; `RECALL`: finds the array and reads the stored length less one, which `STORE` wrote, from cassette, then reads
;; the data, unless that value is larger than the array's length. A stored array one byte longer than the array is
;; accepted, and its last byte is written past the array.
;; Errors: OUT OF MEMORY for a stored array two or more bytes longer than the array
;; Also: RECALL (UNKN)
.proc Recall
    jsr FindCassetteArray
    jsr ReadCassette
    ldy #ArrayHeader::LENGTH
    lda (SourceStart),y
    cmp LineNumber
    iny
    lda (SourceStart),y
    sbc LineNumber+1
    bcs ReadData
    jmp ReportOutOfMemory

    ;; Sets the cassette range to the array's data and reads it.
    ;; Also: RECAL1 (UNKN)
    ReadData:
    .if ENHNCD
    jsr CallAppleSoftCassette
    .else
    jsr SetArrayBlock
    .endif
    jmp ReadCassette
.endproc
.endif

.endscope
.if DOUBLE_LOW_RES

;; Plots one block in low or double low resolution, in the current color.
;; In: A = the row (0-47, though the IIc's <Statements::Plot> passes up to 79), Y = the column, PlotColor = the color in
;;   both nibbles
;; Out: carry = clear, LowResBase/LowResBaseHigh = the base address of the row's text line, PlotMask = the row's nibble
;;   of a byte
;; Keeps: X, Y
;; Entry:
;;   SameRow = plots a block in the row the last <PlotLowRes> set up, at another column
.proc PlotLowRes
    ; The Monitor's LowRes::Plot up to its SameRow: the text line's address and the nibble of its bytes.
    lsr a
    php
    jsr LowRes::RowAddress
    plp
    lda #$0F
    bcc SetMask
    adc #$F0 - $0F - 1              ; carry is set

    ;; Stores the nibble mask for the row's half of each byte.
    SetMask:
    sta PlotMask

    ;; Plots a block in the row the last <PlotLowRes> set up, at another column. In auxiliary memory the color goes in
    ;; rotated right one bit, as double low resolution shows it.
    SameRow:
    phy
    jsr SelectLowResColumn
    bcc PlotByte
    phx
    lda PlotColor
    tax
    lsr a                           ; carry = bit 0, the same as bit 4
    txa
    ror a
    sec                             ; for the test after LowRes::PlotSameRow, which keeps it
    sta PlotColor

    ;; Plots the block, and puts main memory and the color back after one in auxiliary memory.
    PlotByte:
    jsr LowRes::PlotSameRow
    bcc Done
    lda Page2Off
    stx PlotColor
    plx
    clc

    ;; Returns with the column as it came.
    Done:
    ply
    rts
.endproc

;; Tests for double low resolution: double high resolution on (annunciator 3 off, on the Apple IIgs), 80STORE on and
;; 80 columns on.
;; Out: carry = set in double low resolution
;; Keeps: X, Y
.proc TestDoubleLowRes
    .if APPLE2GS
    jsr LowRes::ReadAnnunciator3
    .else
    lda DoubleHighResState
    .endif
    eor #$80
    and Store80State
    and Columns80State
    asl a
    rts
.endproc
.endif
