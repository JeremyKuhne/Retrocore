; retrocore: style=strict
; APPLESOFT: CASSETTE, INTERPRETER AND DISPLAY HELPERS ($F775-$F7FF)
;
; Shape loading and array transfer use each model's cassette support: the enhanced IIe calls the AppleSoft cassette
; code in its internal slot 5 ROM, and the II Plus and IIe have their own copies here. The enhanced IIe's space
; instead holds its uppercase tokenizing and 80-column PRINT helpers. The IIc and the Apple IIgs have no cassette port:
; their space holds double low-resolution graphics. The array lookup and HTAB, with those two's column helper between
; them, finish the ROM. InterpreterEnd follows the image, at the Monitor's $F800. This module follows
; AppleSoft.HighResolution.asm.
;
; The builds' code shares only a few instructions at the same addresses, so each build's is written whole.

.if DOUBLE_LOW_RES
; The IIc and the Apple IIgs: double low-resolution lines and points, in the space of the enhanced IIe's tokenizing
; helpers

;; Checks a low-resolution column against the width of the mode the switches are in: <DOUBLE_LOW_RES_COLUMNS>, or
;; <LOW_RES_COLUMNS> outside double low resolution.
;; In: Y = the column
;; Keeps: X, Y
;; Errors: ILLEGAL QUANTITY for a column past the mode's last
.proc CheckLowResColumn
    jsr TestDoubleLowRes
    bcs CheckDouble
    cpy #LOW_RES_COLUMNS
    bcs Statements::ReadShapeNumber::Reject

    ;; Checks the column against double low resolution's width.
    CheckDouble:
    cpy #DOUBLE_LOW_RES_COLUMNS
    bcs Statements::ReadShapeNumber::Reject
    rts
.endproc

;; Checks a vertical line's bottom row, which <ReadLowResCoordinates> lets through up to 79 as the first coordinate, or
;; on the IIc as either, and falls into <DrawLowResColumn>.
;; In: A = the top row, Y = the column, VerticalLineEnd = the bottom row
;; Errors: ILLEGAL QUANTITY for a bottom row of 48 or more
.proc DrawVerticalLine
    pha
    lda VerticalLineEnd
    cmp #LOW_RES_ROWS
    pla
    bcs Statements::ReadShapeNumber::Reject
    ; Falls into DrawLowResColumn.
.endproc

;; Draws a vertical line in low or double low resolution, a block at a time.
;; In: A = the top row, Y = the column, VerticalLineEnd = the bottom row, PlotColor = the color in both nibbles
;; Out: A = the row after the last, carry = set
;; Keeps: X, Y
;; Entry:
;;   Done = returns; <DrawHorizontalLine> branches here
.proc DrawLowResColumn
    pha
    jsr PlotLowRes
    pla
    cmp VerticalLineEnd
    inc a                           ; keeps the carry of the comparison
    bcc DrawLowResColumn

    ;; Returns.
    Done:
    rts
.endproc

;; Draws a horizontal line in low or double low resolution, a block at a time.
;; In: X = the row, LowResFirst = the leftmost column, HorizontalLineEnd = the rightmost, PlotColor = the color in both
;;   nibbles
;; Out: Y = HorizontalLineEnd, carry = set
.proc DrawHorizontalLine
    txa
    ldy LowResFirst
    jsr PlotLowRes

    ;; Plots the next column, until the rightmost.
    NextColumn:
    cpy HorizontalLineEnd
    bcs DrawLowResColumn::Done
    iny
    jsr PlotLowRes::SameRow
    bra NextColumn
.endproc

;; Reads the color of a block in low or double low resolution.
;;
;; An even column of double low resolution is in auxiliary memory, where a color is rotated right one bit. The rotation
;; back is a shift, which loses bit 3 of the nibble, so an odd color there reads as the even color below it: Apple's
;; `cmp` puts that bit in the carry, but the `asl` after it does not take it in.
;; In: A = the row, Y = the column
;; Out: A = the color
.proc ReadLowResColor
    pha
    jsr SelectLowResColumn
    pla
    php
    jsr LowRes::ReadColor
    plp
    bcc Done
    sta Page2Off
    cmp #$08                        ; carry = bit 3 of the nibble, which the asl drops
    asl a
    and #$0F

    ;; Returns.
    Done:
    rts
.endproc

;; Finds the byte column of a low-resolution column, and in double low resolution the memory it is in: for an even
;; column, reads <Page2On>, which with 80STORE on puts the screen's auxiliary memory at its addresses.
;; In: Y = the column
;; Out: Y = the byte's column in the text line, carry = set when the byte is in auxiliary memory, which the caller then
;;   switches out with <Page2Off>
;; Keeps: X
.proc SelectLowResColumn
    jsr TestDoubleLowRes
    bcc Done
    tya
    eor #1
    lsr a                           ; carry = set for an even column
    tay
    bcc Done
    lda Page2On

    ;; Returns.
    Done:
    rts
.endproc

;; Returns X less the output column: <TerminalPosition>, subtracted with carry set, or, with 80 columns
;; (<Columns80State>), <EightyColumns::CursorColumn>, subtracted with the caller's carry.
;; In: X = the target column
;; Out: A = X less the column; carry = set where there is no borrow
;; Entry:
;;   SetPosition = stores A in <TerminalPosition>, then returns X less it; <Statements::HTab> calls it
;;   Done = returns; <Statements::HTab> branches here
;; Also: TRMSET (UNKN)
.proc DistanceToColumn
    txa
    bit Columns80State
    bmi UseFirmwareColumn
    .byte $2C                       ; BIT absolute skips SetPosition's STA

    ;; Stores A in <TerminalPosition>, then returns X less it.
    ;; Also: TRMSE1 (UNKN)
    SetPosition:
    sta TerminalPosition
    sec
    txa
    sbc TerminalPosition

    ;; Returns.
    ;; Also: TRMSE2 (UNKN)
    Done:
    rts
.endproc

.scope Statements continued

;; Finds the array named in the text, with <SubscriptMode> nonzero for the existing-array lookup. Nothing in the ROM
;; calls it, since `STORE` and `RECALL` go to <AmpersandJump>; it keeps the address it has in the other models.
;; Out: SourceStart = the array's header
;; Also: GETARY (UNKN), GETARYPT (ASTIL)
.proc FindCassetteArray
    lda #$40                        ; nonzero: an existing array, with no subscripts
    sta SubscriptMode
    jsr FindVariable
    stz SubscriptMode
    rts
.endproc

.endscope

;; Subtracts <EightyColumns::CursorColumn> with the caller's carry; <DistanceToColumn> branches here with 80 columns.
;; In: A = the target column
;; Out: A = A less the column; carry = set where there is no borrow
;; Also: TRMSE3 (UNKN)
.proc UseFirmwareColumn
    sbc EightyColumns::CursorColumn
    rts
.endproc

.elseif ENHNCD
; The enhanced IIe: cassette through the internal slot 5 ROM, and the tokenizer's, lister's and PRINT's helpers

.scope Statements continued

;; `SHLOAD`: sets carry, which selects the shape-table load, and skips <Statements::CallAppleSoftCassette>'s `clc`.
;; Also: SHLOAD (ASTIL)
.proc ShLoad
    sec
    .byte $90                       ; BCC: skips CallAppleSoftCassette's CLC, since carry is set
    ; Falls into CallAppleSoftCassette, past its clc.
.endproc

;; Calls the internal slot 5 ROM's AppleSoft cassette code, with the slot ROMs switched out around it; carry selects
;; the shape-table load (set) or setting the cassette range to an array's data (clear).
;;
;; The `OUT OF MEMORY` branch is reached only if the ROM returns with carry set. Where a shape table does not fit, the
;; ROM returns with a byte of the start still on the stack, so its return goes astray before the carry test: AppleSoft
;; reports no error, and the slot ROMs stay switched out.
;; Also: CALLC5 (UNKN)
.proc CallAppleSoftCassette
    clc
    sta InternalCxRomOn
    jsr AppleSoftCassette
    sta InternalCxRomOff
    bcs ToOutOfMemory
    rts

    ;; Jumps on to <ReportOutOfMemory>.
    ;; Also: CALLC1 (UNKN)
    ToOutOfMemory:
    jmp ReportOutOfMemory
.endproc

.endscope

.include "AppleSoft.InputHelpers.asm"

;; Returns X less the output column: <TerminalPosition>, subtracted with carry set, or, with 80 columns
;; (<Columns80State>), <EightyColumns::CursorColumn>, subtracted with the caller's carry.
;; In: X = the target column
;; Out: A = X less the column; carry = set where there is no borrow
;; Entry:
;;   SetPosition = stores A in <TerminalPosition>, then returns X less it; <Statements::HTab> calls it
;;   Done = returns; <Statements::HTab> branches here
;; Also: TRMSET (UNKN)
.proc DistanceToColumn
    txa
    bit Columns80State
    bmi UseFirmwareColumn
    .byte $2C                       ; BIT absolute skips SetPosition's STA

    ;; Stores A in <TerminalPosition>, then returns X less it.
    ;; Also: TRMSE1 (UNKN)
    SetPosition:
    sta TerminalPosition
    sec
    txa
    sbc TerminalPosition

    ;; Returns.
    ;; Also: TRMSE2 (UNKN)
    Done:
    rts

    ;; Subtracts <EightyColumns::CursorColumn> with the caller's carry.
    ;; Also: TRMSE3 (UNKN)
    UseFirmwareColumn:
    sbc EightyColumns::CursorColumn
    rts
.endproc

    .byte $00, $00, $00, $00        ; unused

.else
; The II Plus and IIe: their own cassette shape loading and array range

.scope Statements continued

;; `SHLOAD`: reads a shape table's length from cassette into <LineNumber>, puts the table just below <MemoryTop>,
;; lowering it and <StringsBottom>, and reads the table there, pointing <ShapeTable> at it. Its fit is checked on the
;; high bytes only.
;; Errors: OUT OF MEMORY where the table's first page is not above <ArraysEnd>'s
;; Also: SHLOAD (ASTIL)
.proc ShLoad
    lda #0
    sta Address1High
    sta Address2High
    ldy #LineNumber
    sty Address1
    iny
    sty Address2
    jsr ReadCassette
    clc
    lda MemoryTop
    tax
    dex
    stx Address2
    sbc LineNumber
    pha
    lda MemoryTop+1
    tay
    inx
    bne StoreEnd
    dey

    ;; Stores the table's last address high byte in <Address2High> and checks that its first page is above
    ;; <ArraysEnd>'s.
    ;; Also: SHLOD1 (UNKN)
    StoreEnd:
    sty Address2High
    sbc LineNumber+1
    cmp ArraysEnd+1
    bcc ToOutOfMemory
    bne SetShapeTable

    ;; Jumps on to <ReportOutOfMemory>.
    ;; Also: SHLOD2 (UNKN)
    ToOutOfMemory:
    jmp ReportOutOfMemory

    ;; Lowers <MemoryTop> and <StringsBottom> to the table's start, points <ShapeTable> and A1 there, and reads the
    ;; table, entering the Monitor's <ReadCassette> past its edge search and delay count with a shorter delay: in the II
    ;; Plus's and the original IIe's Monitor, at its `jsr` of the header wait.
    ;; Also: SHLOD3 (UNKN)
    SetShapeTable:
    sta MemoryTop+1
    sta StringsBottom+1
    sta Address1High
    sta ShapeTable+1
    pla
    sta ShapeTable
    sta MemoryTop
    sta StringsBottom
    sta Address1
    jsr Cassette::ReadBit
    lda #3                          ; the header tone's length for Cassette::WriteHeader
    jmp ReadCassette+5              ; ReadCassette at its jsr Cassette::WriteHeader
.endproc

;; Points the Monitor's cassette range at an array's data: A1 at its first element, from the header at <SourceStart>,
;; and A2 at its last byte, <SourceStart> plus the length less one in <LineNumber>.
;; Also: SETA2 (UNKN)
.proc SetArrayBlock
    clc
    lda SourceStart
    adc LineNumber
    sta Address2
    lda SourceStart+1
    adc LineNumber+1
    sta Address2High
    ldy #ArrayHeader::DIMENSIONS
    lda (SourceStart),y
    jsr Variables::ElementsStart::FromCount
    lda DestinationEnd
    sta Address1
    lda DestinationEnd+1
    sta Address1High
    rts
.endproc

.endscope

.endif

.if .not DOUBLE_LOW_RES
; Array lookup

.scope Statements continued

;; Finds the array named in the text, with <SubscriptMode> nonzero for the existing-array lookup, and points the
;; cassette range at its length through <SetCassetteLengthRange>.
;; Out: SourceStart = the array's header
;; Also: GETARY (UNKN), GETARYPT (ASTIL)
.proc FindCassetteArray
    lda #$40                        ; nonzero: an existing array, with no subscripts
    sta SubscriptMode
    jsr FindVariable
    lda #0
    sta SubscriptMode
    jmp SetCassetteLengthRange
.endproc

.endscope
.endif

; Horizontal tab

.scope Statements continued

.if ENHNCD
;; `HTAB`: reads a one-based column and sets <TerminalPosition>, printing a return for each line width it passes;
;; the width is the wider of 40 and <WindowWidth>.
;; Also: HTAB (UNKN)
.proc HTab
    jsr EvaluateByte
    dex

    ;; Starts a line: picks the width, the wider of 40 and <WindowWidth>.
    ;; Also: HTAB1 (UNKN)
    NextLine:
    lda #LINE_LENGTH
    cmp WindowWidth
    bcs CompareWidth
    lda WindowWidth

    ;; Sets <TerminalPosition> to the column if it fits; otherwise subtracts the width and prints a return.
    ;; Also: HTAB12 (UNKN)
    CompareWidth:
    jsr DistanceToColumn::SetPosition
    stx TerminalPosition
    bcc DistanceToColumn::Done
    tax
    jsr PrintNewline
    .if DOUBLE_LOW_RES
    bra NextLine
    .else
    bne NextLine
    .endif
.endproc
.else
;; `HTAB`: reads a one-based column and sets <TerminalPosition>, printing a return for each 40 columns it passes.
;; Also: HTAB (UNKN)
.proc HTab
    jsr EvaluateByte
    dex
    txa

    ;; Starts a line: subtracts 40 and prints a return while the column is 40 or more.
    ;; Also: HTAB11 (UNKN)
    NextLine:
    cmp #LINE_LENGTH
    bcc SetColumn
    sbc #LINE_LENGTH
    pha
    jsr PrintNewline
    pla
    jmp NextLine

    ;; Stores the column in <TerminalPosition>.
    ;; Also: HTAB13 (UNKN)
    SetColumn:
    sta TerminalPosition
    rts
.endproc

    ; The ROM's last three bytes, unused; the last differs on the II Plus.
    .byte $CB, $D2
.if APLPLS
    .byte $D7
.else
    .byte $78
.endif
.endif

.endscope

;; The address after the AppleSoft image, $F800, where the Monitor's ROM begins. Its 100 reserved bytes are
;; Microsoft's temporary-stack block; here they cover the Monitor's code from $F800 to $F863, not BASIC's workspace.
;; Also: LASTWR (M6502)
InterpreterEnd:
    .res 100
