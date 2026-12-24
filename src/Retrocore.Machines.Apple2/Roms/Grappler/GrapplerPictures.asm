; retrocore: style=strict
;; Printing the hi-res and text screens, in bank 2
;;
;; A picture is printed in bands as high as the printer's pins reach, a column of dots at a time. Its variables borrow
;; page zero, which is saved on the stack and put back.

.dum $D0

;; The first of the bytes borrowed.
Borrowed:

;; The address of the line of the screen being read.
LineAddress:
    .res 2

;; The card's port offset, $n0.
PortOffset:
    .res 1

;; The type of printer, PRINTER_*.
PrinterType:
    .res 1

;; <PictureOptions>, less those that others rule out.
Choices:
    .res 1

;; <MoreOptions>, less those that others rule out.
MoreChoices:
    .res 1

;; Which of <WidthsLow> the picture has.
WidthCode:
    .res 1

;; The dot of the picture being read: its line.
DotLine:
    .res 1

;; Its byte across the screen, 0 to 39 or 79.
DotByte:
    .res 1

;; Its bit in that byte, 0 to 6 from the left.
DotBit:
    .res 1

;; Of a double-size picture's two dots from one, across: 0 for the first and 1 for the second.
AcrossTwice:
    .res 1

;; The same, down.
DownTwice:
    .res 1

;; Not 0 when each line of the screen prints twice: in double size, and from two memories, whose dots across a printer
;; other than an Epson or a Star puts as far apart as the usual ones.
LinesTwice:
    .res 1

;; Where the band starts: <DotLine>, or <DotByte> in a rotated picture.
BandStart:
    .res 1

;; Where the band starts in a rotated picture: <DotBit>.
BandBit:
    .res 1

;; Where the band starts: <DownTwice>, or <AcrossTwice> in a rotated picture.
BandTwice:
    .res 1

;; The lines of the screen to print, 192, or 160 above four lines of text.
PictureLines:
    .res 1

;; The dots in a column, 6 or 7.
BandHeight:
    .res 1

;; The dots of this band that are the picture's: fewer than <BandHeight> in the last.
BandDots:
    .res 1

;; The rows of dots not yet printed.
RowsLeft:
    .res 2

;; The columns of the band not yet printed.
ColumnsLeft:
    .res 2

;; The dots or characters to leave blank before each band.
Indent:
    .res 2

;; The column's dots, the top one in bit 6 (or bit 5 of 6), or in bit 0, as the printer takes them.
ColumnDots:
    .res 1

;; Y, while <PutByte> uses it.
SavedByteY:
    .res 1

;; The IIe's <Store80State> before the picture.
SavedStore80:
    .res 1

;; How many bytes are borrowed.
BORROWED_SIZE = * - Borrowed

.dend

;; The hi-res screen's lines above its four lines of text.
MIXED_LINES = 160

;; The hi-res screen's lines.
HIRES_LINES = 192

;; The first of the text screen's lines below a hi-res picture.
MIXED_TEXT_ROW = 20

;; The text screen's lines.
TEXT_ROWS = 24

;; The bytes across a screen.
SCREEN_BYTES = 40

;; The spaces before the 40-column text screen's lines.
TEXT_INDENT = 20

;; Prints what <PictureOptions> and <MoreOptions> ask for, from <PrintPictureEntry>, and returns by way of bank 1.
;; Out: X = $Cn, Y = $n0
.proc PrintAny
    ldx #BORROWED_SIZE - 1
    Save:
    lda Borrowed,x
    pha
    dex
    bpl Save

    sty PortOffset
    lda PictureOptions
    sta Choices
    lda MoreOptions
    sta MoreChoices
    bpl MainMemory

    ; An Apple II or II Plus has one memory, and no switches to read. With Pascal's or CP/M's memory where the Monitor
    ; is, the machine is taken to be a IIe.
    bit Caller
    bpl TwoMemories
    lda ModelId
    cmp #MODEL_IIE
    beq TwoMemories
    lda MoreChoices
    and #.lobyte(~MORE_AUXILIARY)
    sta MoreChoices
    jmp MainMemory

    ; With 80STORE on, the display's page would choose the memory read instead.
    TwoMemories:
    lda Store80State
    sta SavedStore80
    sta Store80Off
    MainMemory:
    lda PrinterStatus,y
    and #STATUS_PRINTER
    lsr a
    lsr a
    lsr a
    lsr a
    sta PrinterType

    bit MoreChoices
    bvc HiRes
    ldx #0
    ldy #TEXT_ROWS
    jsr PrintTextRows
    jmp Done
    HiRes:
    jsr PrintHiRes

    Done:
    lda MoreChoices
    bpl Restore
    lda SavedStore80
    bpl Restore
    sta Store80On

    Restore:
    ldy PortOffset
    ldx #0
    Next:
    pla
    sta Borrowed,x
    inx
    cpx #BORROWED_SIZE
    bne Next

    ; Reading an instruction in the card's page selects bank 1.
    lda ExpansionRomSlot
    tax
    pha
    lda #BANK_1_RETURN - 1
    pha
    rts
.endproc

;; Prints lines of the text screen.
;; In: X = the first line, Y = the line after the last
.proc PrintTextRows
    ;; The line being printed.
    Row = DotLine

    ;; The line after the last.
    EndRow = PictureLines

    ;; The high byte of the page of text being printed.
    Page = BandStart

    ;; $80 when the IIe shows its other character set, with small letters in inverse and no flashing.
    OtherSet = BandTwice

    stx Row
    sty EndRow
    lda #0
    sta OtherSet
    bit Caller
    bpl NextRow
    lda ModelId
    cmp #MODEL_IIE
    bne NextRow
    lda AlternateCharactersState
    sta OtherSet

    NextRow:
    ; Lines of 80 columns start at the paper's edge.
    lda MoreChoices
    bmi StartRow
    lda Choices
    and #OPTION_BOTH
    bne StartRow
    ldx #TEXT_INDENT
    jsr PutSpaces

    StartRow:
    lda Choices
    and #OPTION_PAGE_2
    beq FirstPage
    lda #>$0800
    bne ReadPage
    FirstPage:
    lda #>TextPage1
    ReadPage:
    sta Page
    jsr FindRow
    ldy #0
    NextColumn:
    lda MoreChoices
    bpl Main
    jsr ReadAuxiliary
    jsr PutScreenCode
    Main:
    lda (LineAddress),y
    jsr PutScreenCode
    iny
    cpy #SCREEN_BYTES
    bne NextColumn

    ; Page 2 goes on with the line.
    lda Choices
    and #OPTION_BOTH
    beq EndOfRow
    lda Page
    cmp #>TextPage1
    bne EndOfRow
    lda #>$0800
    bne ReadPage

    EndOfRow:
    jsr PutReturn
    inc Row
    lda Row
    cmp EndRow
    bcc NextRow
    rts

    ;; Points <LineAddress> at the line: the low byte's bit 7 is the line's bit 0, the high byte's low bits are bits
    ;; 2-1, and bits 4-3 are 40 bytes each.
    FindRow:
    lda Row
    lsr a
    and #3
    ora Page
    sta LineAddress + 1
    lda Row
    and #$18
    sta LineAddress
    asl a
    asl a
    ora LineAddress
    sta LineAddress
    lda Row
    lsr a
    bcc Found
    lda LineAddress
    ora #$80
    sta LineAddress
    Found:
    rts

    ; Prints what a byte of the screen shows. Inverse and flashing characters print as the plain ones.
    PutScreenCode:
    cmp #$80
    and #$7F
    bcs Plain
    bit OtherSet
    bpl Flashing

    ; The other set has pictures from $40 to $5F, which print as spaces, or an original IIe's capitals, and then small
    ; letters.
    cmp #$60
    bcs Plain
    cmp #$40
    bcc Plain
    ldx SecondModelId
    cpx #SECOND_MODEL_ORIGINAL
    beq Plain
    lda #Ascii::SP
    bne Print

    ; The first set has flashing marks and digits from $60 to $7F.
    Flashing:
    cmp #$60
    bcc Plain
    sbc #$40
    Plain:
    cmp #Ascii::SP
    bcs Print
    adc #$40
    Print:
    jmp PutByte
.endproc

;; Prints the hi-res picture, and the lines of text below it if <OPTION_MIXED> asks for them.
.proc PrintHiRes
    lda PrinterType
    cmp #PRINTER_NONE
    beq Done
    jsr ChooseShape
    jsr FindIndent
    jsr PutStart

    ; The first band starts at the screen's top, or, rotated, at its left edge.
    lda #0
    sta BandStart
    sta BandBit
    sta BandTwice
    NextBand:
    jsr FindBandDots
    jsr PutBandStart
    jsr PrintBand
    jsr PutBandEnd

    ; The next band starts where the last column's dots ended.
    lda Choices
    and #OPTION_ROTATED
    bne Rotated
    lda DotLine
    sta BandStart
    lda DownTwice
    sta BandTwice
    jmp CheckRows
    Rotated:
    lda DotByte
    sta BandStart
    lda DotBit
    sta BandBit
    lda AcrossTwice
    sta BandTwice
    CheckRows:
    lda RowsLeft
    ora RowsLeft + 1
    bne NextBand
    jsr PutFinish

    lda Choices
    and #OPTION_MIXED
    beq Done

    ; The window is one page's, also below two pictures.
    lda Choices
    and #.lobyte(~OPTION_BOTH)
    sta Choices
    ldx #MIXED_TEXT_ROW
    ldy #TEXT_ROWS
    jmp PrintTextRows
    Done:
    rts
.endproc

;; Settles which of the picture's options count when it has some that the guide says do not go together, and its size.
.proc ChooseShape
    lda #HIRES_LINES
    sta PictureLines

    ; An Epson or a Star prints each dot twice by taking twice the density, which two memories take already, and which
    ; `*` replaces with its own.
    lda MoreChoices
    and #MORE_AUXILIARY | MORE_DENSITY
    beq UsualDensity
    lda PrinterType
    and #.lobyte(~PRINTER_STAR)
    bne UsualDensity
    lda Choices
    and #.lobyte(~OPTION_EMPHASIZED)
    sta Choices
    UsualDensity:

    ; Two memories, or two pages, cannot be rotated or double size. Two memories are the whole screen, of one page.
    lda MoreChoices
    bpl OneMemory
    lda Choices
    and #.lobyte(~(OPTION_BOTH | OPTION_MIXED))
    sta Choices
    jmp SideBySide

    ; With the text below, the picture is neither turned, nor double size, nor at the margin.
    OneMemory:
    lda Choices
    and #OPTION_MIXED
    beq NotMixed
    lda #MIXED_LINES
    sta PictureLines
    lda Choices
    and #.lobyte(~(OPTION_DOUBLE | OPTION_ROTATED | OPTION_LEFT))
    sta Choices
    NotMixed:
    lda Choices
    and #OPTION_BOTH
    beq OneScreen
    SideBySide:
    lda Choices
    and #.lobyte(~(OPTION_DOUBLE | OPTION_ROTATED))
    sta Choices
    ldx #WIDTH_560
    bne StoreWidth

    OneScreen:
    ldx #WIDTH_280
    lda Choices
    and #OPTION_ROTATED
    beq Upright
    ldx #WIDTH_192
    Upright:
    lda Choices
    and #OPTION_DOUBLE
    beq StoreWidth
    inx
    inx
    StoreWidth:
    stx WidthCode

    ; Two memories are as wide as double size, but for the types that print them at twice the density: 0 and 2.
    lda Choices
    and #OPTION_DOUBLE
    sta LinesTwice
    lda MoreChoices
    bpl CountRows
    lda PrinterType
    and #.lobyte(~(PRINTER_EPSON | PRINTER_STAR))
    sta LinesTwice
    CountRows:

    ; The rows of dots: the screen's lines, or its 280 dots across when rotated, or twice as many.
    lda PictureLines
    ldx #0
    pha
    lda Choices
    and #OPTION_ROTATED
    beq StoreRows
    pla
    ldx #.hibyte(280)
    lda #.lobyte(280)
    pha
    StoreRows:
    pla
    sta RowsLeft
    stx RowsLeft + 1
    lda LinesTwice
    beq StoreHeight
    asl RowsLeft
    rol RowsLeft + 1

    StoreHeight:
    ldx PrinterType
    lda BandHeights,x
    sta BandHeight
    rts
.endproc

; What <WidthCode> chooses: how many dots the picture has across the paper. Double size adds 2.

;; Rotated: the screen's 192 lines.
WIDTH_192 = 0

;; The screen's 280 dots.
WIDTH_280 = 1

;; Rotated and double size.
WIDTH_384 = 2

;; Double size, two pages, or two memories.
WIDTH_560 = 3

;; The widths' low bytes.
WidthsLow:
    .byte .lobyte(192), .lobyte(280), .lobyte(384), .lobyte(560)

;; The widths' high bytes.
WidthsHigh:
    .byte .hibyte(192), .hibyte(280), .hibyte(384), .hibyte(560)

;; Takes the next band's dots off <RowsLeft>.
.proc FindBandDots
    lda BandHeight
    ldx RowsLeft + 1
    bne StoreDots
    cmp RowsLeft
    bcc StoreDots
    lda RowsLeft
    StoreDots:
    sta BandDots
    sec
    lda RowsLeft
    sbc BandDots
    sta RowsLeft
    bcs Done
    dec RowsLeft + 1
    Done:
    rts
.endproc

;; Prints a band's columns.
.proc PrintBand
    ldx WidthCode
    lda WidthsLow,x
    sta ColumnsLeft
    lda WidthsHigh,x
    sta ColumnsLeft + 1

    ; Rotated, the first column is the screen's last line.
    lda #0
    sta DotByte
    sta DotBit
    sta AcrossTwice
    sta DownTwice
    lda #HIRES_LINES - 1
    sta DotLine

    NextColumn:
    lda Choices
    and #OPTION_ROTATED
    beq Upright
    lda BandStart
    sta DotByte
    lda BandBit
    sta DotBit
    lda BandTwice
    sta AcrossTwice
    ldx BandHeight
    NextRotated:
    jsr ReadDot
    jsr AddDot
    jsr MoveAcross
    dex
    bne NextRotated
    jsr PutColumn
    jsr MoveUp
    jmp CountColumns

    Upright:
    lda BandStart
    sta DotLine
    lda BandTwice
    sta DownTwice
    ldx BandHeight
    NextUpright:
    jsr ReadDot
    jsr AddDot
    jsr MoveDown
    dex
    bne NextUpright
    jsr PutColumn
    jsr MoveAcross

    CountColumns:
    lda ColumnsLeft
    bne CountLow
    dec ColumnsLeft + 1
    CountLow:
    dec ColumnsLeft
    lda ColumnsLeft
    ora ColumnsLeft + 1
    bne NextColumn
    rts
.endproc

;; Moves to the next dot across, which in double size is first the same one again.
;; Keeps: X
.proc MoveAcross
    lda Choices
    and #OPTION_DOUBLE
    beq Move
    lda AcrossTwice
    eor #1
    sta AcrossTwice
    bne Done
    Move:
    inc DotBit
    lda DotBit
    cmp #7
    bne Done
    lda #0
    sta DotBit
    inc DotByte
    Done:
    rts
.endproc

;; Moves to the next dot down, which is first the same one again when <LinesTwice> says so.
;; Keeps: X
.proc MoveDown
    lda LinesTwice
    beq Move
    lda DownTwice
    eor #1
    sta DownTwice
    bne Done
    Move:
    inc DotLine
    Done:
    rts
.endproc

;; Moves to the next dot up, which is first the same one again when <LinesTwice> says so.
;; Keeps: X
.proc MoveUp
    lda LinesTwice
    beq Move
    lda DownTwice
    eor #1
    sta DownTwice
    bne Done
    Move:
    dec DotLine
    Done:
    rts
.endproc

;; Reads a dot of the screen: white prints, unless the picture is inverse. Past the screen's edge nothing prints.
;; Out: carry = set to print it
;; Keeps: X
.proc ReadDot
    ;; The bits that change between <HiResPage1> and <HiResPage2>, in an address's high byte.
    PAGE_CHANGE = >HiResPage1 ^ >HiResPage2

    lda DotLine
    cmp PictureLines
    bcs Nothing

    ; The low byte: the line's bits 7-6 go to bits 6-5 and 4-3, and its bit 3 to bit 7.
    and #$C0
    sta LineAddress
    lsr a
    lsr a
    ora LineAddress
    sta LineAddress
    lda DotLine
    and #$08
    cmp #$08
    ror LineAddress

    ; The high byte: bits 2-0 go to bits 4-2, and bits 5-4 to bits 1-0.
    lda DotLine
    and #$30
    lsr a
    lsr a
    lsr a
    lsr a
    sta LineAddress + 1
    lda DotLine
    and #$07
    asl a
    asl a
    ora LineAddress + 1
    ora #>HiResPage1
    sta LineAddress + 1

    ldy DotByte
    lda MoreChoices
    bpl OneMemory

    ; Each byte of the auxiliary memory comes before the main memory's.
    jsr ChoosePage
    tya
    lsr a
    tay
    bcs ReadMain
    jsr ReadAuxiliary
    jmp TestDot

    OneMemory:
    lda Choices
    and #OPTION_BOTH
    beq OnePage

    ; The second page is 40 bytes on.
    cpy #SCREEN_BYTES
    bcc ReadMain
    tya
    sbc #SCREEN_BYTES
    tay
    lda LineAddress + 1
    eor #PAGE_CHANGE
    sta LineAddress + 1
    bne ReadMain

    OnePage:
    cpy #SCREEN_BYTES
    bcs Nothing
    jsr ChoosePage
    ReadMain:
    lda (LineAddress),y
    TestDot:
    ldy DotBit
    and DotMasks,y
    beq Compare
    lda #OPTION_INVERSE
    Compare:
    eor Choices
    and #OPTION_INVERSE
    beq Nothing
    sec
    rts
    Nothing:
    clc
    rts

    ; Moves the address to page 2 if the options ask for it.
    ChoosePage:
    lda Choices
    and #OPTION_PAGE_2
    beq Chosen
    lda LineAddress + 1
    eor #PAGE_CHANGE
    sta LineAddress + 1
    Chosen:
    rts
.endproc

;; Hi-res page 1.
HiResPage1 = $2000

;; Hi-res page 2.
HiResPage2 = $4000

;; Each of a hi-res byte's seven dots, from the left. Bit 7 chooses its colors, and is no dot.
DotMasks:
    .byte $01, $02, $04, $08, $10, $20, $40

;; Reads a byte of the auxiliary memory, with interrupts off meanwhile.
;; In: <LineAddress>, Y = the byte in the line
;; Out: A = the byte
;; Keeps: X, Y
.proc ReadAuxiliary
    php
    sei
    sta AuxReadOn
    lda (LineAddress),y
    sta AuxReadOff
    plp
    rts
.endproc

;; Sends spaces.
;; In: X = how many, or 0
;; Keeps: Y
.proc PutSpaces
    cpx #0
    beq Done
    lda #Ascii::SP
    Next:
    jsr PutByte
    dex
    bne Next
    Done:
    rts
.endproc

;; Sends a carriage return and a line feed.
;; Keeps: X, Y
.proc PutReturn
    lda #Ascii::CR
    jsr PutByte
    lda #Ascii::LF
    ; Falls into PutByte.
.endproc

;; Sends a byte when the printer can take one, as `SendByte` does in bank 1.
;; In: A = the byte
;; Keeps: A, X, Y
.proc PutByte
    sty SavedByteY
    ldy PortOffset
    pha
    Wait:
    lda PrinterStatus,y
    and #STATUS_LINES
    cmp #STATUS_READY
    bne Wait
    pla
    sta PrinterData,y
    ldy SavedByteY
    rts
.endproc
