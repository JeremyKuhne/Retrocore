; retrocore: style=strict
;; TOS: PRINTING A PICTURE
;;
;; The XBIOS call `Prtblk`, which prints the screen or a part of it with the printer's graphics. The picture goes out in
;; bands of four or eight lines, a column at a time: a dot becomes a pattern of the printer's dots, darker or lighter as
;; its color. The final quality prints each band twice, and a color printer each time once for each of its three
;; ribbons. Tos.asm describes the system as a whole.

;; The XBIOS call `Prtblk`: prints a picture, or with <PrintJob::LINES> 0 a text of <PrintJob::COLUMNS> characters.
;; Setting <_prt_cnt> to another value than 1 ends it, as Alt and Help do.
;; Out: d0 = 0, or -1 when something in the call makes no sense or the printer doesn't answer
.proc PrintPicture
    .enum Frame
        JOB = 8
    .endenum
    ; D6: the plane, or the printer's needle. D7: the index.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]

    ; The call's arguments, in memory of its own.
    movea.l [Frame::JOB,a6],a5
    movea.l #Job,a4
    moveq #PrintJob::SIZE,d7
    bra TestIndex
    NextByte:
    move.b [a5]+,[a4]+
    subq.w #1,d7
    TestIndex:
    tst.w d7
    bgt NextByte
    cmpi.w #1,[Job + PrintJob::PORT]
    bls HasPort
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    HasPort:
    tst.w [Job + PrintJob::PORT]
    beq SetToPrinterPort
    clr.w d0
    bra SetToPrinterPort2
    SetToPrinterPort:
    moveq #1,d0
    SetToPrinterPort2:
    move.b d0,[ToPrinterPort]
    tst.w [Job + PrintJob::LINES]

    ; A text.
    bne IsPicture
    bra CountCharacter
    NextCharacter:
    cmpi.w #1,[_prt_cnt]
    bne TextDone
    movea.l [Job],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w SendToPrinter
    addq.l #1,[Job]
    tst.w d0
    beq CountCharacter
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    CountCharacter:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::COLUMNS],d0
    subq.w #1,[Job + PrintJob::COLUMNS]
    tst.w d0
    bne NextCharacter
    TextDone:
    move.w #$FFFF,[_prt_cnt]
    clr.w d0
    bra.w Return

    ; Sees that the printer, the quality, the resolution and the first dot make sense.
    IsPicture:
    cmpi.w #PRINTER_EPSON,[Job + PrintJob::PRINTER]
    bls TestQuality
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    TestQuality:
    cmpi.w #1,[Job + PrintJob::QUALITY]
    bls TestResolution
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    TestResolution:
    cmpi.w #2,[Job + PrintJob::RESOLUTION]
    bls TestOffset
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    TestOffset:
    cmpi.w #7,[Job + PrintJob::OFFSET]
    bls TestResolution2
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return

    ; The resolution, the quality and the printer, as a byte each.
    TestResolution2:
    tst.w [Job + PrintJob::RESOLUTION]
    beq SetIsLowResolution
    clr.w d0
    bra SetIsLowResolution2
    SetIsLowResolution:
    moveq #1,d0
    SetIsLowResolution2:
    move.b d0,[IsLowResolution]
    cmpi.w #MEDIUM_RESOLUTION,[Job + PrintJob::RESOLUTION]
    beq SetIsMediumResolution
    clr.w d0
    bra SetIsMediumResolution2
    SetIsMediumResolution:
    moveq #1,d0
    SetIsMediumResolution2:
    move.b d0,[IsMediumResolution]
    cmpi.w #HIGH_RESOLUTION,[Job + PrintJob::RESOLUTION]
    beq SetIsHighResolution
    clr.w d0
    bra SetIsHighResolution2
    SetIsHighResolution:
    moveq #1,d0
    SetIsHighResolution2:
    move.b d0,[IsHighResolution]
    tst.w [Job + PrintJob::QUALITY]
    beq SetIsDraft
    clr.w d0
    bra SetIsDraft2
    SetIsDraft:
    moveq #1,d0
    SetIsDraft2:
    move.b d0,[IsDraft]
    cmpi.w #PRINTER_COLOR,[Job + PrintJob::PRINTER]
    beq SetIsColorPrinter
    clr.w d0
    bra SetIsColorPrinter2
    SetIsColorPrinter:
    moveq #1,d0
    SetIsColorPrinter2:
    move.b d0,[IsColorPrinter]
    cmpi.w #PRINTER_DAISY_WHEEL,[Job + PrintJob::PRINTER]
    beq SetIsDaisyWheel
    clr.w d0
    bra SetIsDaisyWheel2
    SetIsDaisyWheel:
    moveq #1,d0
    SetIsDaisyWheel2:
    move.b d0,[IsDaisyWheel]
    cmpi.w #PRINTER_EPSON,[Job + PrintJob::PRINTER]
    beq SetIsEpson
    clr.w d0
    bra SetIsEpson2
    SetIsEpson:
    moveq #1,d0
    SetIsEpson2:
    move.b d0,[IsEpson]

    ; A daisy wheel can't print pictures.
    tst.b [IsDaisyWheel]
    beq TestIsEpson
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return

    ; An Epson has only the draft quality.
    TestIsEpson:
    tst.b [IsEpson]
    beq SetIsDraft3
    tst.b [IsDraft]
    bne SetIsDraft3
    moveq #1,d0
    bra SetIsDraft4
    SetIsDraft3:
    move.b [IsDraft],d0
    ext.w d0
    SetIsDraft4:
    move.b d0,[IsDraft]

    ; A line of 320 columns in low resolution and of 640 in the others is the most. What is left goes with the dots to
    ; the right.
    tst.b [IsLowResolution]
    beq TestColumns
    cmpi.w #$140,[Job + PrintJob::COLUMNS]
    bls TestColumns
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::COLUMNS],d0
    add.w #$FEC0,d0
    add.w d0,[Job + PrintJob::RIGHT]
    move.w #$140,[Job + PrintJob::COLUMNS]
    bra TestMasks
    TestColumns:
    cmpi.w #$280,[Job + PrintJob::COLUMNS]
    bls TestMasks
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::COLUMNS],d0
    add.w #$FD80,d0
    add.w d0,[Job + PrintJob::RIGHT]
    move.w #$280,[Job + PrintJob::COLUMNS]

    ; The half-tones: the call's own, or the BIOS's.
    TestMasks:
    tst.l [Job + PrintJob::MASKS]
    bne ClearUsesBiosMasks
    move.l #PrinterMasks,[Job + PrintJob::MASKS]
    move.b #1,[UsesBiosMasks]
    bra TestIsHighResolution
    ClearUsesBiosMasks:
    clr.b [UsesBiosMasks]

    ; High resolution has only the first color, whose bit 0 tells whether the paper is white.
    TestIsHighResolution:
    tst.b [IsHighResolution]
    beq SetIndex
    movea.l [Job + PrintJob::COLORS],a0
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [a0],d0
    and.w #1,d0
    move.w d0,[InkBit]
    bra.w TestIsLowResolution

    ; How light each color is. A color printer mixes the colors of its three ribbons: the hue has a bit for each of the
    ; red, green and blue that is at least two more than the least of them.
    SetIndex:
    clr.w d7
    bra.w TestIndex2
    NextColor:
    movea.l [Job + PrintJob::COLORS],a0
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [a0],d0
    and.w #COLOR_BITS,d0
    move.w d0,[Color]
    addq.l #2,[Job + PrintJob::COLORS]
    cmpi.w #COLOR_BITS,[Color]
    beq.w IsWhite
    move.w [Color],d0
    and.w #7,d0
    move.w d0,[ColorBlue]
    move.w [Color],d0
    asr.w #4,d0
    and.w #7,d0
    move.w d0,[ColorGreen]
    move.w [Color],d0
    asr.w #8,d0
    and.w #7,d0
    move.w d0,[ColorRed]
    tst.b [IsColorPrinter]
    beq.w IsMonochrome
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorPeaks,a0
    move.w [ColorRed],[a0]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorPeaks,a1
    move.w [0,a0,a1.l],d0
    cmp.w [ColorGreen],d0
    bge UseColorPeaks
    move.w [ColorGreen],d0
    bra TestColorBlue
    UseColorPeaks:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorPeaks,a1
    move.w [0,a0,a1.l],d0
    TestColorBlue:
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorPeaks,a1
    move.w d0,[a1]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorPeaks,a1
    move.w [0,a0,a1.l],d0
    cmp.w [ColorBlue],d0
    bge UseColorPeaks2
    move.w [ColorBlue],d0
    bra UseColorRed
    UseColorPeaks2:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorPeaks,a1
    move.w [0,a0,a1.l],d0
    UseColorRed:
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorPeaks,a1
    move.w d0,[a1]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorPeaks,a0
    addq.w #1,[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorLevels,a0
    move.w [ColorRed],[a0]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorLevels,a1
    move.w [0,a0,a1.l],d0
    cmp.w [ColorGreen],d0
    ble UseColorLevels
    move.w [ColorGreen],d0
    bra TestColorBlue2
    UseColorLevels:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorLevels,a1
    move.w [0,a0,a1.l],d0
    TestColorBlue2:
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w d0,[a1]
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorLevels,a1
    move.w [0,a0,a1.l],d0
    cmp.w [ColorBlue],d0
    ble UseColorLevels2
    move.w [ColorBlue],d0
    bra UseLFc254c
    UseColorLevels2:
    movea.w d7,a0
    adda.l a0,a0
    movea.l #ColorLevels,a1
    move.w [0,a0,a1.l],d0
    UseLFc254c:
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w d0,[a1]
    move.w [ColorRed],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w [a1],d1
    addq.w #1,d1
    sub.w d1,d0
    bgt SetColorRed
    clr.w d0
    bra SetColorRed2
    SetColorRed:
    moveq #1,d0
    SetColorRed2:
    move.w d0,[ColorRed]
    move.w [ColorGreen],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w [a1],d1
    addq.w #1,d1
    sub.w d1,d0
    bgt SetColorGreen
    clr.w d0
    bra SetColorGreen2
    SetColorGreen:
    moveq #1,d0
    SetColorGreen2:
    move.w d0,[ColorGreen]
    move.w [ColorBlue],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w [a1],d1
    addq.w #1,d1
    sub.w d1,d0
    bgt SetColorBlue
    clr.w d0
    bra SetColorBlue2
    SetColorBlue:
    moveq #1,d0
    SetColorBlue2:
    move.w d0,[ColorBlue]
    move.w [ColorRed],d0
    asl.w #2,d0
    move.w [ColorGreen],d1
    asl.w #1,d1
    add.w d1,d0
    add.w [ColorBlue],d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorHues,a1
    move.w d0,[a1]
    bra Skip

    ; Without a color printer: 30 parts of red, 59 of green and 11 of blue.
    IsMonochrome:
    move.w [ColorRed],d0
    muls #$1E,d0
    move.w [ColorGreen],d1
    muls #$3B,d1
    add.w d1,d0
    move.w [ColorBlue],d1
    muls #$B,d1
    add.w d1,d0
    ext.l d0
    divs #$64,d0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    move.w d0,[a1]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorHues,a0
    move.w #7,[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorPeaks,a0
    move.w #8,[a0]
    Skip:
    bra StepIndex

    ; White prints nothing.
    IsWhite:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorLevels,a0
    move.w #8,[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorHues,a0
    move.w #7,[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorPeaks,a0
    move.w #8,[a0]
    StepIndex:
    addq.w #1,d7
    TestIndex2:
    cmp.w #$10,d7
    blt.w NextColor

    ; The planes, the lines of a band, and how many columns of the printer a column of the picture gets.
    TestIsLowResolution:
    tst.b [IsLowResolution]
    beq TestIsMediumResolution
    moveq #4,d0
    move.w d0,[ColumnBytes]
    move.w d0,[FullBandLines]
    move.w d0,[Planes]
    bra TestIsEpson2
    TestIsMediumResolution:
    tst.b [IsMediumResolution]
    beq SetPlanes
    moveq #2,d0
    move.w d0,[ColumnBytes]
    move.w d0,[Planes]
    move.w #4,[FullBandLines]
    bra TestIsEpson2
    SetPlanes:
    move.w #1,[Planes]
    move.w #8,[FullBandLines]
    move.w #2,[ColumnBytes]

    ; An Epson has half as many.
    TestIsEpson2:
    tst.b [IsEpson]
    beq SetColumnBytes
    move.w #2,-[a7]
    bra SetColumnBytes2
    SetColumnBytes:
    move.w #1,-[a7]

    ; The words of a line and of a band, and the first band.
    SetColumnBytes2:
    move.w [ColumnBytes],d0
    ext.l d0
    divs [a7]+,d0
    move.w d0,[ColumnBytes]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LEFT],d0
    add.w [Job + PrintJob::COLUMNS],d0
    add.w [Job + PrintJob::RIGHT],d0
    mulu [Planes],d0
    lsr.w #4,d0
    move.w d0,[LineWords]
    move.w [LineWords],d0
    muls [FullBandLines],d0
    move.w d0,[BandWords]
    move.l [Job],d0
    and.l #$FFFFFFFE,d0
    move.l d0,[BandPlace]
    move.l [Job],d0
    cmp.l [BandPlace],d0
    bne SetFirstBit
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::OFFSET],d0
    bra SetFirstBit2
    SetFirstBit:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::OFFSET],d0
    addq.w #8,d0
    SetFirstBit2:
    move.w d0,[FirstBit]
    move.b #1,[WasFullBand]
    clr.w [LinesDone]
    bra.w TestLinesDone

    ; The bands. With the BIOS's half-tones, the columns at the right in which every dot is white aren't printed. A
    ; fault: the search takes the picture to start at a word's first dot and to have a multiple of 16 columns, and for
    ; others it looks at the wrong ones.
    NextBand:
    cmpi.w #1,[_prt_cnt]
    bne.w Done
    tst.b [UsesBiosMasks]
    beq.w SetBandColumns
    move.b #1,[BandIsEmpty]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::COLUMNS],d0
    mulu [Planes],d0
    lsr.w #4,d0
    sub.w [Planes],d0
    lsl.w #1,d0
    swap d0
    clr.w d0
    swap d0
    add.l [BandPlace],d0
    move.l d0,[ColumnPlace]
    moveq #$F,d0
    .if TOS_VERSION < $104
    clr.w d1
    .endif
    move.w [Job + PrintJob::COLUMNS],d1
    and.w #$F,d1
    sub.w d1,d0
    move.w d0,[ColumnBit]
    move.w [Job + PrintJob::COLUMNS],[BandColumns]
    bra.w TestBandColumns
    NextMargin:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    swap d0
    clr.w d0
    swap d0
    divu [FullBandLines],d0
    beq SetBandLines
    move.w [FullBandLines],d0
    bra SetBandLines2
    SetBandLines:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    SetBandLines2:
    move.w d0,[BandLines]
    move.l [ColumnPlace],[DotPlace]
    clr.w d7
    bra.w TestBandLines
    NextMarginDot:
    clr.w [DotColor]
    move.w #1,[PlaneValue]
    move.l [DotPlace],[PlanePlace]
    clr.w d6
    bra TestPlanes
    NextMarginPlane:
    movea.l [PlanePlace],a0
    move.w [a0],d0
    moveq #$F,d1
    sub.w [ColumnBit],d1
    asr.w d1,d0
    and.w #1,d0
    muls [PlaneValue],d0
    add.w d0,[DotColor]
    addq.l #2,[PlanePlace]
    asl [PlaneValue]
    addq.w #1,d6
    TestPlanes:
    cmp.w [Planes],d6
    blt NextMarginPlane
    tst.b [IsHighResolution]
    beq TestColorLevels
    move.w [DotColor],d0
    move.w [InkBit],d1
    eor.w d1,d0
    bne Skip2
    clr.b [BandIsEmpty]
    bra TestBandIsEmpty
    Skip2:
    bra StepDotPlace
    TestColorLevels:
    movea.w [DotColor],a0
    adda.l a0,a0
    adda.l #ColorLevels,a0
    cmpi.w #8,[a0]
    beq StepDotPlace
    clr.b [BandIsEmpty]
    bra TestBandIsEmpty
    StepDotPlace:
    move.w [LineWords],d0
    asl.w #1,d0
    ext.l d0
    add.l d0,[DotPlace]
    addq.w #1,d7
    TestBandLines:
    cmp.w [BandLines],d7
    blt.w NextMarginDot
    TestBandIsEmpty:
    tst.b [BandIsEmpty]
    beq Skip3
    subq.w #1,[ColumnBit]
    tst.w [ColumnBit]
    bge StepBandColumns
    move.w [Planes],d0
    asl.w #1,d0
    ext.l d0
    sub.l d0,[ColumnPlace]
    move.w #$F,[ColumnBit]
    StepBandColumns:
    subq.w #1,[BandColumns]
    TestBandColumns:
    tst.w [BandColumns]
    bgt.w NextMargin

    ; The number of dots that the printer gets for the band.
    Skip3:
    bra SetIndex2
    SetBandColumns:
    move.w [Job + PrintJob::COLUMNS],[BandColumns]
    SetIndex2:
    move.w [BandColumns],d7
    muls [ColumnBytes],d7
    tst.b [IsEpson]
    beq StepIndex2
    move.w d7,d0
    ext.l d0
    divs #2,d0
    bra StepIndex3
    StepIndex2:
    clr.w d0
    StepIndex3:
    add.w d0,d7
    move.w d7,d0
    ext.l d0
    divs #$100,d0
    swap d0
    move.b d0,[GraphicsLow]
    move.w d7,d0
    ext.l d0
    divs #$100,d0
    move.b d0,[GraphicsHigh]

    ; The passes, and in each the color printer's ribbons.
    clr.w [PrintPass]
    bra.w TestIsDraft
    NextPass:
    clr.w [Ribbon]
    bra.w TestIsColorPrinter
    NextRibbon:
    tst.b [IsColorPrinter]
    beq.w TestIsEpson3
    tst.b [IsHighResolution]
    bne.w TestIsEpson3
    tst.w [Ribbon]
    bne TestRibbon
    move.l #FirstRibbon,[a7]
    bsr.w SendText
    tst.w d0
    beq Skip4
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    Skip4:
    bra TestIsEpson3
    TestRibbon:
    cmpi.w #1,[Ribbon]
    bne DoSendText
    move.l #SecondRibbon,[a7]
    bsr.w SendText
    tst.w d0
    beq Skip5
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    Skip5:
    bra TestIsEpson3
    DoSendText:
    move.l #ThirdRibbon,[a7]
    bsr.w SendText
    tst.w d0
    beq TestIsEpson3
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return

    ; Starts the printer's graphics, with the number of dots.
    TestIsEpson3:
    tst.b [IsEpson]
    beq DoSendText2
    move.l #EpsonGraphics,[a7]
    bra DoSendText3
    DoSendText2:
    move.l #AtariGraphics,[a7]
    DoSendText3:
    bsr.w SendText
    tst.w d0
    beq DoSendToPrinter
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    DoSendToPrinter:
    move.b [GraphicsLow],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq DoSendToPrinter2
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    DoSendToPrinter2:
    move.b [GraphicsHigh],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq SetOddByte
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return

    ; The band, column by column.
    SetOddByte:
    move.b #1,[OddByte]
    move.l [BandPlace],[ColumnPlace]
    move.w [FirstBit],[ColumnBit]
    clr.w [PrintColumn]
    bra.w TestColumn
    NextColumn:
    clr.w d7
    bra TestIndex3
    ClearMasks:
    movea.w d7,a0
    adda.l #DotMasks,a0
    clr.b [a0]
    addq.w #1,d7
    TestIndex3:
    cmp.w #8,d7
    blt ClearMasks
    clr.w d7
    bra TestIndex4
    ClearHues:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    move.w #7,[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotPeaks,a0
    move.w #8,[a0]
    addq.w #1,d7
    TestIndex4:
    cmp.w #4,d7
    blt ClearHues
    .if TOS_VERSION < $104
    clr.w d0
    .endif

    ; The lines that are left, when they are less than a band.
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    swap d0
    clr.w d0
    swap d0
    divu [FullBandLines],d0
    beq SetBandLines3
    move.w [FullBandLines],d0
    bra SetBandLines4
    SetBandLines3:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    SetBandLines4:
    move.w d0,[BandLines]
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    swap d0
    clr.w d0
    swap d0
    divu [FullBandLines],d0
    beq SetBandLines5
    move.w [FullBandLines],[BandLines]
    bra SetDotPlace
    SetBandLines5:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    sub.w [LinesDone],d0
    move.w d0,[BandLines]
    clr.b [WasFullBand]

    ; The column's dots: their color, and its half-tone.
    SetDotPlace:
    move.l [ColumnPlace],[DotPlace]
    clr.w d7
    bra.w TestBandLines2
    NextDot:
    clr.w [DotColor]
    move.w #1,[PlaneValue]
    move.l [DotPlace],[PlanePlace]
    clr.w d6
    bra TestPlanes2
    NextPlane:
    movea.l [PlanePlace],a0
    move.w [a0],d0
    moveq #$F,d1
    sub.w [ColumnBit],d1
    asr.w d1,d0
    and.w #1,d0
    muls [PlaneValue],d0
    add.w d0,[DotColor]
    addq.l #2,[PlanePlace]
    asl [PlaneValue]
    addq.w #1,d6
    TestPlanes2:
    cmp.w [Planes],d6
    blt NextPlane
    tst.b [IsHighResolution]
    beq UseMasks
    move.w [DotColor],d0
    move.w [InkBit],d1
    eor.w d1,d0
    bne UseDotMasks
    movea.l [Job + PrintJob::MASKS],a0
    move.b [a0],d0
    ext.w d0
    bra UseDotMasks2
    UseDotMasks:
    clr.w d0
    UseDotMasks2:
    movea.w d7,a1
    adda.l #DotMasks,a1
    move.b d0,[a1]
    bra.w StepDotPlace2
    UseMasks:
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    movea.w [DotColor],a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    movea.w [a1],a1
    adda.w a1,a1
    adda.l [Job + PrintJob::MASKS],a1
    move.b [a1],[a0]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    movea.w [DotColor],a1
    adda.l a1,a1
    adda.l #ColorLevels,a1
    movea.w [a1],a1
    adda.w a1,a1
    adda.l [Job + PrintJob::MASKS],a1
    move.b [1,a1],[1,a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    movea.w [DotColor],a1
    adda.l a1,a1
    adda.l #ColorHues,a1
    move.w [a1],[a0]
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotPeaks,a0
    movea.w [DotColor],a1
    adda.l a1,a1
    adda.l #ColorPeaks,a1
    move.w [a1],[a0]
    StepDotPlace2:
    move.w [LineWords],d0
    asl.w #1,d0
    ext.l d0
    add.l d0,[DotPlace]
    addq.w #1,d7
    TestBandLines2:
    cmp.w [BandLines],d7
    blt.w NextDot

    ; The ribbon prints the half-tone of only the colors that need it, and with it every dot's share of black, the
    ; half-tone of its peak. A yellow that isn't at its lightest gets a few dots of the second and third ribbons too,
    ; each with a part of the half-tone of its own.
    tst.b [IsColorPrinter]
    beq.w SetIndex3
    tst.b [IsHighResolution]
    bne.w SetIndex3
    clr.w d7
    bra.w TestBandLines3
    NextInk:
    clr.b [LeavesDot]
    tst.w [Ribbon]
    bne TestRibbon2
    movea.w d7,a0
    adda.l a0,a0
    movea.l #DotHues,a1
    move.w [0,a0,a1.l],d0
    ext.l d0
    divs #2,d0
    swap d0
    tst.w d0
    beq Skip6
    move.b #1,[LeavesDot]
    Skip6:
    bra.w TestLeavesDot
    TestRibbon2:
    cmpi.w #1,[Ribbon]
    bne.w TestDotHues2
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #6,[a0]
    bne TestDotHues
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotPeaks,a0
    cmpi.w #8,[a0]
    bge TestDotHues
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    andi.b #1,[a0]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    andi.b #4,[1,a0]
    bra Skip7
    TestDotHues:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #2,[a0]
    beq SetLeavesDot
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #3,[a0]
    beq SetLeavesDot
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #6,[a0]
    beq SetLeavesDot
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #7,[a0]
    bne Skip7
    SetLeavesDot:
    move.b #1,[LeavesDot]
    Skip7:
    bra TestLeavesDot
    TestDotHues2:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #6,[a0]
    bne TestDotHues3
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotPeaks,a0
    cmpi.w #8,[a0]
    bge TestDotHues3
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    andi.b #4,[a0]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    andi.b #1,[1,a0]
    bra TestLeavesDot
    TestDotHues3:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #DotHues,a0
    cmpi.w #3,[a0]
    ble TestLeavesDot
    move.b #1,[LeavesDot]
    TestLeavesDot:
    tst.b [LeavesDot]
    beq UseDotMasks3
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    clr.b [a0]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    clr.b [1,a0]
    UseDotMasks3:
    movea.l [Job + PrintJob::MASKS],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #DotPeaks,a1
    movea.w [a1],a1
    adda.w a1,a1
    move.b [0,a0,a1.w],d0
    ext.w d0
    move.w d0,-[a7]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    move.b [a0],d0
    or.w [a7]+,d0
    move.b d0,[a0]
    movea.l [Job + PrintJob::MASKS],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #DotPeaks,a1
    movea.w [a1],a1
    adda.w a1,a1
    move.b [1,a0,a1.w],d0
    ext.w d0
    move.w d0,-[a7]
    movea.w d7,a0
    adda.w a0,a0
    adda.l #DotMasks,a0
    move.b [1,a0],d0
    or.w [a7]+,d0
    move.b d0,[1,a0]
    addq.w #1,d7
    TestBandLines3:
    cmp.w [BandLines],d7
    blt.w NextInk

    ; The dots, turned by 90 degrees: the top needle has the highest bit.
    SetIndex3:
    moveq #4,d7
    bra.w TestIndex5
    NextByteOfDots:
    clr.b [PrintByte]
    move.w #$80,[NeedleValue]
    clr.w d6
    bra TestNeedle
    NextNeedle:
    movea.l #DotMasks,a0
    move.b [0,a0,d6.w],d0
    ext.w d0
    moveq #7,d1
    sub.w d7,d1
    asr.w d1,d0
    and.w #1,d0
    muls [NeedleValue],d0
    move.b [PrintByte],d1
    add.b d0,d1
    move.b d1,[PrintByte]
    move.w [NeedleValue],d0
    ext.l d0
    divs #2,d0
    move.w d0,[NeedleValue]
    addq.w #1,d6
    TestNeedle:
    cmp.w #8,d6
    blt NextNeedle
    move.b [PrintByte],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq TestOddByte
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    TestOddByte:
    tst.b [OddByte]
    beq SetOddByte2
    clr.w d0
    bra SetOddByte3
    SetOddByte2:
    moveq #1,d0
    SetOddByte3:
    move.b d0,[OddByte]
    addq.w #1,d7
    TestIndex5:
    move.w [ColumnBytes],d0
    addq.w #4,d0
    cmp.w d0,d7
    blt.w NextByteOfDots

    ; An Epson gets one more column after every second.
    tst.b [IsEpson]
    beq StepColumnBit
    tst.b [OddByte]
    beq StepColumnBit
    move.b [PrintByte],d0
    ext.w d0
    move.w d0,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq StepColumnBit
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    StepColumnBit:
    addq.w #1,[ColumnBit]
    cmpi.w #$F,[ColumnBit]
    ble StepPrintColumn
    move.w [Planes],d0
    asl.w #1,d0
    ext.l d0
    add.l d0,[ColumnPlace]
    clr.w [ColumnBit]
    StepPrintColumn:
    addq.w #1,[PrintColumn]
    TestColumn:
    move.w [PrintColumn],d0
    cmp.w [BandColumns],d0
    blt.w NextColumn

    ; The band's end, and back to the line's start.
    move.w #$D,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq StepRibbon
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    StepRibbon:
    addq.w #1,[Ribbon]
    TestIsColorPrinter:
    tst.b [IsColorPrinter]
    beq TestRibbon3
    tst.b [IsHighResolution]
    bne TestRibbon3
    moveq #3,d0
    bra TestRibbon4
    TestRibbon3:
    moveq #1,d0
    TestRibbon4:
    cmp.w [Ribbon],d0
    bgt.w NextRibbon
    move.l #SmallStep,[a7]
    bsr.w SendText
    tst.w d0
    beq DoSendToPrinter3
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return

    ; One step of the paper of a third of a dot, after every pass.
    DoSendToPrinter3:
    move.w #$A,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq StepPrintPass
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    StepPrintPass:
    addq.w #1,[PrintPass]
    TestIsDraft:
    tst.b [IsDraft]
    beq TestPrintPass
    moveq #1,d0
    bra TestPrintPass2
    TestPrintPass:
    moveq #2,d0

    ; The draft quality has only one pass, and gets the other's step here, and one more on an Epson.
    TestPrintPass2:
    cmp.w [PrintPass],d0
    bgt.w NextPass
    tst.b [IsDraft]
    beq TestWasFullBand
    clr.w d7
    bra TestIsEpson4
    RepeatDoSendText:
    move.l #SmallStep2,[a7]
    bsr.w SendText
    tst.w d0
    beq DoSendToPrinter4
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    DoSendToPrinter4:
    move.w #$A,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq StepIndex4
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    StepIndex4:
    addq.w #1,d7
    TestIsEpson4:
    tst.b [IsEpson]
    beq TestIndex6
    moveq #2,d0
    bra TestIndex7
    TestIndex6:
    moveq #1,d0
    TestIndex7:
    cmp.w d0,d7
    blt RepeatDoSendText

    ; On to the next band.
    TestWasFullBand:
    tst.b [WasFullBand]
    beq SetIndex4
    move.l #BandStep,[a7]
    bsr.w SendText
    tst.w d0
    beq DoSendToPrinter5
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    DoSendToPrinter5:
    move.w #$A,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq Skip8
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    Skip8:
    bra StepBandPlace
    SetIndex4:
    clr.w d7
    bra TestIsEpson5
    RepeatDoSendText2:
    move.l #SmallStep3,[a7]
    bsr.w SendText
    tst.w d0
    beq DoSendToPrinter6
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    DoSendToPrinter6:
    move.w #$A,[a7]
    bsr.w SendToPrinter
    tst.w d0
    beq StepIndex5
    move.w #$FFFF,[_prt_cnt]
    moveq #-1,d0
    bra.w Return
    StepIndex5:
    addq.w #1,d7
    TestIsEpson5:
    tst.b [IsEpson]
    beq TestIndex8
    move.w [BandLines],d0
    muls #6,d0
    subq.w #3,d0
    bra TestIndex9
    TestIndex8:
    move.w [BandLines],d0
    asl.w #2,d0
    subq.w #2,d0
    TestIndex9:
    cmp.w d0,d7
    blt RepeatDoSendText2
    StepBandPlace:
    move.w [BandWords],d0
    asl.w #1,d0
    ext.l d0
    add.l d0,[BandPlace]
    move.w [FullBandLines],d0
    add.w d0,[LinesDone]

    ; All bands are printed.
    TestLinesDone:
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [Job + PrintJob::LINES],d0
    cmp.w [LinesDone],d0
    bhi.w NextBand
    Done:
    move.l #NormalStep,[a7]
    bsr.w SendText
    tst.b [IsColorPrinter]
    beq SetPrtCnt
    tst.b [IsHighResolution]
    bne SetPrtCnt
    move.l #BlackRibbon,[a7]
    bsr SendText
    SetPrtCnt:
    move.w #$FFFF,[_prt_cnt]
    clr.w d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Sends a byte to the printer or to the serial port, as <ToPrinterPort> says.
;; Out: d0 = 0, or -1 when the printer didn't answer
.proc SendToPrinter
    .enum Frame
        CHARACTER = 8
    .endenum
    link a6,#-4
    tst.b [ToPrinterPort]
    beq DoSendCharacter
    move.b [Frame::CHARACTER + 1,a6],d0
    ext.w d0
    move.w d0,[a7]
    move.b [Frame::CHARACTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    jsr [PrintCharacter]
    addq.l #2,a7
    tst.w d0
    bne Skip
    moveq #-1,d0
    bra Return
    Skip:
    bra Answer
    DoSendCharacter:
    move.b [Frame::CHARACTER + 1,a6],d0
    ext.w d0
    move.w d0,[a7]
    move.b [Frame::CHARACTER + 1,a6],d0
    ext.w d0
    move.w d0,-[a7]
    jsr [SendCharacter]
    addq.l #2,a7
    Answer:
    clr.w d0
    Return:
    unlk a6
    rts
.endproc

;; Sends a text to the printer, up to <PRINTER_TEXT_END>.
;; Out: d0 = 0, or -1 when the printer didn't answer
.proc SendText
    .enum Frame
        TEXT = 8
    .endenum
    link a6,#-4
    bra TestText
    RepeatDoSendToPrinter:
    movea.l [Frame::TEXT,a6],a0
    move.b [a0],d0
    ext.w d0
    move.w d0,[a7]
    bsr SendToPrinter
    addq.l #1,[Frame::TEXT,a6]
    tst.w d0
    beq TestText
    moveq #-1,d0
    bra Return
    TestText:
    movea.l [Frame::TEXT,a6],a0
    cmpi.b #PRINTER_TEXT_END,[a0]
    bne RepeatDoSendToPrinter
    clr.w d0
    Return:
    unlk a6
    rts
.endproc
