; retrocore: style=strict
;; What each type of printer needs to print a picture, in bank 2
;;
;; Each routine here has a part for each type. The Epson's commands are in the MX-80's manual, the C.Itoh's and the
;; Apple Dot Matrix Printer's in those of the 8510 and the ImageWriter. No manual was found for the Anadex and the
;; Okidatas, so theirs are what the original card sends.

;; The dots in a column, by <PrinterType>.
BandHeights:
    .byte 7, 7, 7, 6, 7, 7, 7, 7

;; The place in <HalfPaperLow>, <HalfPaperHigh> and <SpaceDots>, after the types', for an Epson or a Star printing two
;; memories' dots at twice the density.
DOUBLE_DENSITY = 7

;; Half the dots that fit across 8 inches of paper, by <PrinterType> or <DOUBLE_DENSITY>: low bytes.
HalfPaperLow:
    .byte .lobyte(240), .lobyte(320), .lobyte(240), .lobyte(300), .lobyte(288), .lobyte(320), .lobyte(576)
    .byte .lobyte(480)

;; Half the dots that fit across 8 inches of paper, by <PrinterType> or <DOUBLE_DENSITY>: high bytes.
HalfPaperHigh:
    .byte .hibyte(240), .hibyte(320), .hibyte(240), .hibyte(300), .hibyte(288), .hibyte(320), .hibyte(576)
    .byte .hibyte(480)

;; Half of <WidthsLow>, by <WidthCode>: low bytes.
HalfWidthLow:
    .byte .lobyte(96), .lobyte(140), .lobyte(192), .lobyte(280)

;; Half of <WidthsHigh>, by <WidthCode>: high bytes.
HalfWidthHigh:
    .byte .hibyte(96), .hibyte(140), .hibyte(192), .hibyte(280)

;; The dots in a space, by <PrinterType> or <DOUBLE_DENSITY>.
SpaceDots:
    .byte 6, 8, 6, 7, 7, 8, 14, 12

;; Bit 7 is set for the printers that go to the picture's left edge by spaces, not blank columns, by <PrinterType>.
IndentBySpaces:
    .byte $80, $80, 0, 0, 0, $80, $80

;; Finds <Indent>: the left margin, 20 characters above text, or what puts the picture in the middle of the paper.
.proc FindIndent
    lda #0
    sta Indent + 1
    ldx PrinterType
    lda MoreChoices
    bpl TypesDots
    txa
    and #.lobyte(~PRINTER_STAR)
    bne TypesDots
    ldx #DOUBLE_DENSITY
    TypesDots:

    ; Two pages with text below are too wide to start there.
    lda Choices
    bmi AtMargin
    and #OPTION_MIXED | OPTION_BOTH
    cmp #OPTION_MIXED
    beq AboveText

    ; The middle. A picture wider than the paper starts at its edge.
    ldy WidthCode
    sec
    lda HalfPaperLow,x
    sbc HalfWidthLow,y
    sta Indent
    lda HalfPaperHigh,x
    sbc HalfWidthHigh,y
    sta Indent + 1
    bcs Fits
    lda #0
    sta Indent
    sta Indent + 1
    Fits:
    ldy PrinterType
    lda IndentBySpaces,y
    bpl Done

    ; Divide by a space's dots.
    ldy #0
    NextSpace:
    sec
    lda Indent
    sbc SpaceDots,x
    sta Indent
    lda Indent + 1
    sbc #0
    sta Indent + 1
    bcc Divided
    iny
    bne NextSpace
    Divided:
    sty Indent
    lda #0
    sta Indent + 1
    Done:
    rts

    AboveText:
    lda #TEXT_INDENT
    bne Characters
    AtMargin:
    ldy ExpansionRomSlot
    lda LeftMargin,y
    Characters:
    pha
    ldy PrinterType
    lda IndentBySpaces,y
    asl a
    pla
    bcs StoreSpaces

    ; Multiply by a space's dots.
    tay
    beq StoreSpaces
    lda #0
    NextCharacter:
    clc
    adc SpaceDots,x
    bcc SameHigh
    inc Indent + 1
    SameHigh:
    dey
    bne NextCharacter
    StoreSpaces:
    sta Indent
    rts
.endproc

;; Goes to the part for the printer's type, of a table of addresses less 1 that follows the call.
;; Parameters:
;;   Table = the table, by <PrinterType>
.macro GoByType Table
    ldx PrinterType
    lda Table + 7,x
    pha
    lda Table,x
    pha
    rts
.endmacro

;; A table for <GoByType>.
;; Parameters:
;;   Epson = the part for <PRINTER_EPSON>
;;   CItoh = the part for <PRINTER_CITOH>
;;   Star = the part for <PRINTER_STAR>
;;   Anadex = the part for <PRINTER_ANADEX>
;;   Okidata = the part for <PRINTER_OKIDATA>
;;   Apple = the part for <PRINTER_APPLE>
;;   Okidata84 = the part for <PRINTER_OKIDATA_84>
.macro TypeTable Epson, CItoh, Star, Anadex, Okidata, Apple, Okidata84
    .lobytes Epson - 1, CItoh - 1, Star - 1, Anadex - 1, Okidata - 1, Apple - 1, Okidata84 - 1
    .hibytes Epson - 1, CItoh - 1, Star - 1, Anadex - 1, Okidata - 1, Apple - 1, Okidata84 - 1
.endmacro

;; Sends one of <Strings>.
;; In: X = its offset there
;; Keeps: Y
.proc PutString
    lda Strings,x
    beq Done
    jsr PutByte
    inx
    bne PutString
    Done:
    rts
.endproc

;; What the printers are sent, each ending in a 0.
Strings:

;; Epson: line spacing of 7/72 inch.
EpsonSpacing:
    .byte Ascii::ESC, "A", 7, 0

;; Epson: line spacing of 1/6 inch.
EpsonFinish:
    .byte Ascii::ESC, "2", 0

;; C.Itoh: bold.
CItohBold:
    .byte Ascii::ESC, "!", 0

;; C.Itoh: line spacing of 14/144 inch.
CItohSpacing:
    .byte Ascii::ESC, "T14", 0

;; C.Itoh: line spacing of 1/6 inch.
CItohFinish:
    .byte Ascii::ESC, "A", 0

;; C.Itoh: no longer bold.
CItohPlain:
    .byte Ascii::ESC, $22, 0

;; Anadex: graphics.
AnadexStart:
    .byte $1C, 0

;; Anadex: text.
AnadexFinish:
    .byte $1D, 0

;; Okidata: 12 characters to the inch, whose dots are 72 to the inch, and graphics.
OkidataStart:
    .byte $1C, OKIDATA_GRAPHICS, 0

;; Okidata: a line feed and return in graphics.
OkidataReturn:
    .byte OKIDATA_GRAPHICS, $0E, 0

;; Okidata: text.
OkidataText:
    .byte OKIDATA_GRAPHICS, $02, 0

;; Okidata: 10 characters and 6 lines to the inch.
OkidataFinish:
    .byte $1E
    ; Falls into Okidata84Finish.

;; Okidata 84: 6 lines to the inch.
Okidata84Finish:
    .byte Ascii::ESC, "6", 0

;; Okidata 84: line spacing of 14/144 inch.
Okidata84Spacing:
    .byte Ascii::ESC, "%9", 14, 0

;; C.Itoh: <WidthsLow> in digits, five bytes each.
WidthDigits:
    .byte "0192", 0, "0280", 0, "0384", 0, "0560", 0

.assert * - Strings <= 256, "A string's offset must fit in a byte."

;; Okidata: starts graphics, and in graphics starts a command, or is a column of dots when it comes twice.
OKIDATA_GRAPHICS = $03

;; Sends what comes before a picture.
.proc PutStart
    GoByType Parts

    Epson:
    ldx #EpsonSpacing - Strings
    jmp PutString

    CItoh:
    lda Choices
    and #OPTION_EMPHASIZED
    beq NotBold
    ldx #CItohBold - Strings
    jsr PutString
    NotBold:
    ldx #CItohSpacing - Strings
    jmp PutString

    Anadex:
    ldx #AnadexStart - Strings
    jmp PutString

    Okidata:
    ldx #OkidataStart - Strings
    jmp PutString

    Okidata84:
    ldx #Okidata84Spacing - Strings
    jmp PutString

    Parts:
    TypeTable Epson, CItoh, Epson, Anadex, Okidata, CItoh, Okidata84
.endproc

;; Sends what comes before a band's columns: the spaces or blank columns, and how many columns there are.
.proc PutBandStart
    ; The count, which for an Epson or a Star <PutEpsonCount> doubles when each dot prints twice.
    ldx WidthCode
    lda WidthsLow,x
    sta ColumnsLeft
    lda WidthsHigh,x
    sta ColumnsLeft + 1
    ldx PrinterType
    lda IndentBySpaces,x
    bpl Go
    ldx Indent
    jsr PutSpaces
    Go:
    GoByType Parts

    ; The Star's blank columns are part of its count.
    Star:
    clc
    lda ColumnsLeft
    adc Indent
    sta ColumnsLeft
    lda ColumnsLeft + 1
    adc Indent + 1
    sta ColumnsLeft + 1
    jsr PutEpsonCount

    ; Columns without dots.
    Blank:
    lda Indent
    sta ColumnsLeft
    lda Indent + 1
    sta ColumnsLeft + 1
    NextBlank:
    lda ColumnsLeft
    ora ColumnsLeft + 1
    beq Done
    lda ColumnsLeft
    bne Low
    dec ColumnsLeft + 1
    Low:
    dec ColumnsLeft
    lda #0
    sta ColumnDots
    jsr PutDots
    jmp NextBlank
    Done:
    rts

    ; ESC S or ESC G and four digits.
    CItoh:
    lda #'S'
    bne PutLetter
    AppleMatrix:
    lda #'G'
    PutLetter:
    pha
    lda #Ascii::ESC
    jsr PutByte
    pla
    jsr PutByte
    lda WidthCode
    asl a
    asl a
    adc WidthCode
    adc #WidthDigits - Strings
    tax
    jmp PutString

    ; ESC % 2 and the count, seven bits to a byte.
    Okidata84:
    lda #Ascii::ESC
    jsr PutByte
    lda #'%'
    jsr PutByte
    lda #'2'
    jsr PutByte
    lda ColumnsLeft
    asl a
    lda ColumnsLeft + 1
    rol a
    jsr PutByte
    lda ColumnsLeft
    and #$7F
    jmp PutByte

    Parts:
    TypeTable PutEpsonCount, CItoh, Star, Blank, Blank, AppleMatrix, Okidata84
.endproc

;; Sends an Epson's command for <ColumnsLeft> columns of dots: at twice the density for twice as many, when each prints
;; twice, and for two memories' dots in the width of one.
.proc PutEpsonCount
    lda #Ascii::ESC
    jsr PutByte
    lda Choices
    and #OPTION_EMPHASIZED
    beq OnceEach
    asl ColumnsLeft
    rol ColumnsLeft + 1
    OnceEach:
    lda MoreChoices
    and #MORE_DENSITY
    beq UsualDensity
    pha
    lda #'*'
    jsr PutByte
    pla
    jmp PutCount

    UsualDensity:
    lda MoreChoices
    bmi DoubleDensity
    lda Choices
    and #OPTION_EMPHASIZED
    bne DoubleDensity
    lda #'K'
    bne PutCount
    DoubleDensity:
    lda #'L'
    PutCount:
    jsr PutByte
    lda ColumnsLeft
    jsr PutByte
    lda ColumnsLeft + 1
    jmp PutByte
.endproc

;; Adds the dot below the last to <ColumnDots>: from bit 0 up, or from bit 7 down for the printers whose top dot is
;; bit 0, for <PutColumn> to move into place.
;; In: carry = set for a dot
;; Keeps: X, Y
.proc AddDot
    php
    lda PrinterType
    cmp #PRINTER_CITOH
    beq TopLow
    cmp #PRINTER_OKIDATA
    beq TopLow
    cmp #PRINTER_APPLE
    beq TopLow
    plp
    rol ColumnDots
    rts
    TopLow:
    plp
    ror ColumnDots
    rts
.endproc

;; Sends the column of dots that <AddDot> made.
;; Keeps: Y
.proc PutColumn
    lda PrinterType
    cmp #PRINTER_CITOH
    beq TopLow
    cmp #PRINTER_OKIDATA
    beq TopLow
    cmp #PRINTER_APPLE
    bne PutDots
    TopLow:
    lsr ColumnDots
    ; Falls into PutDots.
.endproc

;; Sends <ColumnDots>, as many times as the printer needs it.
;; Keeps: Y
.proc PutDots
    lda ColumnDots
    ldx PrinterType
    cpx #PRINTER_ANADEX
    beq Anadex
    and #$7F
    cpx #PRINTER_OKIDATA
    beq Okidata
    cpx #PRINTER_EPSON
    beq Epson
    cpx #PRINTER_STAR
    bne PutOnce

    Epson:
    pha
    lda Choices
    and #OPTION_EMPHASIZED
    beq Once
    pla
    jsr PutByte
    jmp PutByte
    Once:
    pla
    PutOnce:
    jmp PutByte

    ; Six dots, as a printing character.
    Anadex:
    and #$3F
    ora #$40
    jmp PutByte

    ; The byte that starts a command is itself sent twice.
    Okidata:
    cmp #OKIDATA_GRAPHICS
    bne PutOnce
    jsr PutByte
    jmp PutByte
.endproc

;; Sends what comes after a band's columns: a line feed as high as its dots, and a return.
.proc PutBandEnd
    GoByType Parts

    ; The last band's line feed is as high as what is left of the picture, so that the next picture joins it.
    Epson:
    lda BandDots
    cmp #7
    beq Return
    lda #Ascii::ESC
    jsr PutByte
    lda #'A'
    jsr PutByte
    lda BandDots
    jsr PutByte
    Return:
    jmp PutReturn

    ; ESC T and two digits, in 1/144 inch.
    CItoh:
    lda BandDots
    cmp #7
    beq Return
    lda #Ascii::ESC
    jsr PutByte
    lda #'T'
    jsr PutByte
    ldx #'0'
    lda BandDots
    asl a
    cmp #10
    bcc Tens
    inx
    sbc #10
    Tens:
    pha
    txa
    jsr PutByte
    pla
    ora #'0'
    jsr PutByte
    jmp PutReturn

    ; A digit is the line feed.
    Anadex:
    lda BandDots
    ora #'0'
    jmp PutByte

    Okidata:
    lda BandDots
    cmp #7
    bne OkidataLast
    ldx #OkidataReturn - Strings
    jmp PutString
    OkidataLast:
    ldx #OkidataText - Strings
    jsr PutString

    Okidata84:
    lda BandDots
    cmp #7
    beq Return
    lda #Ascii::ESC
    jsr PutByte
    lda #'%'
    jsr PutByte
    lda #'9'
    jsr PutByte
    lda BandDots
    asl a
    jsr PutByte
    jmp PutReturn

    Parts:
    TypeTable Epson, CItoh, Epson, Anadex, Okidata, CItoh, Okidata84
.endproc

;; Sends what comes after a picture, which leaves the printer as it was for text.
.proc PutFinish
    GoByType Parts

    Epson:
    ldx #EpsonFinish - Strings
    jmp PutString

    CItoh:
    lda Choices
    and #OPTION_EMPHASIZED
    beq NotBold
    ldx #CItohPlain - Strings
    jsr PutString
    NotBold:
    ldx #CItohFinish - Strings
    jmp PutString

    Anadex:
    ldx #AnadexFinish - Strings
    jmp PutString

    ; A short last band has left graphics already.
    Okidata:
    lda BandDots
    cmp #7
    bne InText
    ldx #OkidataText - Strings
    jsr PutString
    InText:
    ldx #OkidataFinish - Strings
    jmp PutString

    Okidata84:
    ldx #Okidata84Finish - Strings
    jmp PutString

    Parts:
    TypeTable Epson, CItoh, Epson, Anadex, Okidata, CItoh, Okidata84
.endproc
