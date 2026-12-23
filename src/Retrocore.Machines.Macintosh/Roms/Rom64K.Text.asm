; retrocore: style=strict
;; Macintosh 64K ROM: QuickDraw's text ($405C06-$40670F)
;;
;; Text is drawn a run at a time, from the pen on, and moves the pen after itself. The Font Manager gives the font and
;; says what is left to do for the style and the size. A font's letters are side by side in one image: plain text goes
;; from there onto the screen, and any other is made in memory first, where it is smeared, leant, underlined, shadowed
;; and enlarged as a whole.
;;
;; A program's calls go through the port's own routines if it has any (<DrawingPort::ROUTINES>). *Inside Macintosh*,
;; Volume I (INSIDEMAC1), lists the calls and the <FontRecord>.

;; The points that <DrawTextRun>'s buffer has to the left of the text, and that the text has to its right for what leans
;; out or is smeared.
TEXT_MARGIN = 32

;; The parameters of <StdText> and <DrawTextRun>, from A6.
.enum TextCall
    ;; What to divide the enlarged text by, a point.
    DENOMINATORS = 8
    ;; What to enlarge the text by, a point.
    NUMERATORS = 12
    ;; The text's address.
    TEXT = 16
    ;; How many characters there are: a word.
    COUNT = 20
.endenum

;; The parameters of <StdTxMeas>, from A6.
.enum MeasureCall
    ;; Where to write a <FontInfo>.
    INFO = 8
    ;; Where the denominators are.
    DENOMINATORS = 12
    ;; Where the numerators are.
    NUMERATORS = 16
    ;; The text's address.
    TEXT = 20
    ;; How many characters there are: a word.
    COUNT = 24
    ;; The result, the width: a word.
    WIDTH = 26
    ;; The extra width of the text's spaces, a fixed-point number.
    SPACES = -20
    ;; The <FontRequest>.
    REQUEST = -16
    LOCALS = -20
.endenum

;; The frame and the parameters of <TextWidth>, from A6.
.enum WidthCall
    ;; What the text has to be enlarged by, a point.
    NUMERATORS = -12
    ;; What to divide that by, a point.
    DENOMINATORS = -16
    ;; A <FontInfo>.
    INFO = -8
    LOCALS = -16
    ;; How many characters there are: a word.
    COUNT = 8
    ;; The first one's place in the text: a word.
    FIRST = 10
    ;; The text's address.
    TEXT = 12
    ;; The result, the width: a word.
    WIDTH = 16
.endenum

;; The frame and the parameter of <GetFontInfo>, from A6.
.enum FontInfoCall
    ;; What the font has to be enlarged by, a point.
    NUMERATORS = -4
    ;; What to divide that by, a point.
    DENOMINATORS = -8
    LOCALS = -8
    ;; Where to write the <FontInfo>.
    INFO = 8
.endenum

;; The frame of <DrawTextRun>, from A6. Its buffer is an image of the text in memory, on the stack.
.enum TextFrame
    ;; Where the registers are.
    STACK = -4
    ;; The rectangle around the text, before it is enlarged.
    BOX = -12
    ;; The same after it.
    ENLARGED_BOX = -20
    ;; The part of the enlarged one that can be seen.
    SEEN = -28
    ;; The address after the buffer's lines.
    BUFFER_END = -32
    ;; The image that the letters go to: the buffer, or the screen.
    IMAGE = -36
    ;; How many longs the buffer has: a word.
    BUFFER_LONGS = -38
    ;; The bytes in a line of <TextFrame::IMAGE>: a word.
    ROW_BYTES = -40
    ;; The column of its first point: a word.
    IMAGE_LEFT = -42
    ;; The image of the shadow.
    SHADOW_IMAGE = -46
    ;; The address after it.
    SHADOW_END = -50
    ;; The font's lines: a word.
    LINES = -52
    ;; The buffer, or the shadow, as a <BitMap>.
    BUFFER_BITS = -66
    ;; A copy of the port's <BitMap>.
    PORT_BITS = -80
    ;; The rectangle of the port's image as a <Region>.
    PORT_BOX = -90
    ;; Its address, which serves as a handle to it.
    PORT_BOX_ADDRESS = -94
    ;; The font's image.
    FONT_IMAGE = -98
    ;; The bytes in a line of it: a word.
    FONT_ROW_BYTES = -100
    ;; Not 0 to draw on the screen at once: a byte.
    DIRECT = -102
    ;; Where the pen was.
    PEN = -106
    ;; The letter's line in the font's image.
    FONT_LINE = -114
    ;; The letter's line in <TextFrame::IMAGE>.
    IMAGE_LINE = -118
    ;; Not 0 if the text is enlarged: a byte.
    ENLARGED = -120
    ;; A rectangle from the pen, as large as the denominators.
    UNIT = -128
    ;; A rectangle from the pen, as large as the numerators.
    ENLARGED_UNIT = -136
    ;; The rectangle of the shadow, before it is enlarged.
    SHADOW_BOX = -144
    ;; The same after it.
    ENLARGED_SHADOW_BOX = -152
    ;; A space's width, a fixed-point number.
    SPACE_WIDTH = -156
    ;; The column in the port where the next letter goes, a fixed-point number.
    COLUMN = -160
    ;; A <FontInfo> that <StdTxMeas> writes, and nothing reads.
    INFO = -168
    ;; The table of the letters' offsets and widths, two bytes each.
    WIDTHS = -172
    LOCALS = -172
.endenum

;; Of <FontRecord::TYPE>, set for a font whose characters are all as wide as <FontRecord::WIDEST>.
FIXED_WIDTH_BIT = 13

;; Where <StdTxMeas> keeps the extra width of a space for <DrawTextRun>, a fixed-point number in the font's points:
;; before QuickDraw enlarges the text by what the font doesn't have.
EXTRA_WIDTH = QuickDrawGlobals::TEXT_WIDTH

;; In the table of a font's offsets and widths, a character that it doesn't have.
NO_CHARACTER = $FFFF

;; Draws text from the pen on, and moves the pen after it: the StdText trap. If a picture is kept, the text and what has
;; changed since the last text go in it.
;; In: 4(a7) = what to divide the enlarged text by, a point, 8(a7) = what to enlarge it by, a point, 12(a7) = the text's
;; address, 16(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc StdText
    link a6,#-4
    movem.l d5-d7/a3-a4,-[a7]
    move.w [TextCall::COUNT,a6],d6
    ble.w Done
    jsr [KeepPort,pc]
    ble.w Draw

    ; A picture is kept: what is different from the last text goes in it first.
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w [DrawingPort::FONT,a3],d7
    cmp.w [PictureState::FONT,a4],d7
    beq FontDone
    move.b #PictureCode::FONT,-[a7]
    jsr [KeepStackByte,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureState::FONT,a4]
    FontDone:
    move.b [DrawingPort::STYLE,a3],d7
    cmp.b [PictureState::STYLE,a4],d7
    beq StyleDone
    move.b #PictureCode::STYLE,-[a7]
    jsr [KeepStackByte,pc]
    move.b d7,-[a7]
    jsr [KeepStackByte,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.b d7,[PictureState::STYLE,a4]
    StyleDone:
    move.w [DrawingPort::TEXT_MODE,a3],d7
    cmp.w [PictureState::TEXT_MODE,a4],d7
    beq ModeDone
    move.b #PictureCode::TEXT_MODE,-[a7]
    jsr [KeepStackByte,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureState::TEXT_MODE,a4]
    ModeDone:
    move.w [DrawingPort::TEXT_SIZE,a3],d7
    cmp.w [PictureState::TEXT_SIZE,a4],d7
    beq SizeDone
    move.b #PictureCode::TEXT_SIZE,-[a7]
    jsr [KeepStackByte,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureState::TEXT_SIZE,a4]
    SizeDone:
    move.l [DrawingPort::SPACE_EXTRA,a3],d7
    cmp.l [PictureState::SPACE_EXTRA,a4],d7
    beq SpaceDone
    move.b #PictureCode::SPACE_EXTRA,-[a7]
    jsr [KeepStackByte,pc]
    move.l d7,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureState::SPACE_EXTRA,a4]
    SpaceDone:
    move.l [TextCall::NUMERATORS,a6],d7
    move.l [TextCall::DENOMINATORS,a6],d5
    cmp.l [PictureState::NUMERATORS,a4],d7
    bne KeepScale
    cmp.l [PictureState::DENOMINATORS,a4],d5
    beq KeepPlace
    KeepScale:
    move.b #PictureCode::TEXT_SCALE,-[a7]
    jsr [KeepStackByte,pc]
    move.l d7,-[a7]
    jsr [KeepLong,pc]
    move.l d5,-[a7]
    jsr [KeepLong,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureState::NUMERATORS,a4]
    move.l d5,[PictureState::DENOMINATORS,a4]

    ; Then where it starts: how far from the last text's start, if that goes in bytes.
    KeepPlace:
    move.l [DrawingPort::PEN,a3],d5
    sub.l [PictureState::TEXT_PEN,a4],d5
    move.l d5,d0
    andi.l #$FF00FF00,d0
    beq IsNear
    move.b #PictureCode::TEXT,-[a7]
    jsr [KeepStackByte,pc]
    move.l [DrawingPort::PEN,a3],-[a7]
    jsr [KeepLong,pc]
    bra KeepCharacters
    IsNear:
    move.l d5,d0
    andi.l #$00FF0000,d0
    bne MovesDown
    move.b #PictureCode::TEXT_ACROSS,-[a7]
    jsr [KeepStackByte,pc]
    bra KeepDistance
    MovesDown:
    tst.b d5
    bne MovesBoth
    move.b #PictureCode::TEXT_DOWN,-[a7]
    jsr [KeepStackByte,pc]
    bra KeepDown
    MovesBoth:
    move.b #PictureCode::TEXT_MOVED,-[a7]
    jsr [KeepStackByte,pc]
    move.b d5,-[a7]
    jsr [KeepStackByte,pc]
    KeepDown:
    swap d5
    KeepDistance:
    move.b d5,-[a7]
    jsr [KeepStackByte,pc]
    KeepCharacters:
    move.b d6,-[a7]
    jsr [KeepStackByte,pc]
    move.l [TextCall::TEXT,a6],-[a7]
    move.w d6,-[a7]
    jsr [KeepData,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l [DrawingPort::PEN,a3],[PictureState::TEXT_PEN,a4]
    Draw:
    move.w d6,-[a7]
    move.l [TextCall::TEXT,a6],-[a7]
    move.l [TextCall::NUMERATORS,a6],-[a7]
    move.l [TextCall::DENOMINATORS,a6],-[a7]
    jsr [DrawTextRun,pc]
    Done:
    movem.l [a7]+,d5-d7/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #3 * 4 + 2,a7
    jmp [a0]
.endproc

;; Has the port's own routine, or <StdText>, draw text that isn't enlarged.
;; In: 4(a7) = the text's address, 8(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc CallTextRoutine
    movea.l [a7]+,a0
    move.l #ONE_BY_ONE,-[a7]
    move.l [a7],-[a7]
    move.l a0,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdText,pc],a0
    beq Call
    movea.l d0,a0
    movea.l [a0],a0
    Call:
    jmp [a0]
.endproc

;; Sets the text's font: the TextFont trap.
;; In: 4(a7) = the font's number, a word
;; Out: a7 = after the number
;; Keeps: d1-d7, a2-a6
.proc TextFont
    moveq #DrawingPort::FONT,d0
    jmp [SetPortWord,pc]
.endproc

;; Sets the text's style: the TextFace trap.
;; In: 5(a7) = the style, <TextStyle>'s bits, a byte
;; Out: a7 = after the word that has it
;; Keeps: d0-d7, a1-a6
.proc TextFace
    movea.l [a5],a0
    movea.l [a0],a0
    move.b [5,a7],[DrawingPort::STYLE,a0]
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Sets how text changes the image: the TextMode trap.
;; In: 4(a7) = the mode, a word
;; Out: a7 = after the mode
;; Keeps: d1-d7, a2-a6
.proc TextMode
    moveq #DrawingPort::TEXT_MODE,d0
    jmp [SetPortWord,pc]
.endproc

;; Sets the text's size: the TextSize trap.
;; In: 4(a7) = the size in points, or 0 for the usual one, a word
;; Out: a7 = after the size
;; Keeps: d1-d7, a2-a6
.proc TextSize
    moveq #DrawingPort::TEXT_SIZE,d0
    jmp [SetPortWord,pc]
.endproc

;; Sets what each space is wider: the SpaceExtra trap.
;; In: 4(a7) = how many points, a fixed-point number
;; Out: a7 = after the number
;; Keeps: d0-d7, a1-a6
.proc SpaceExtra
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [4,a7],[DrawingPort::SPACE_EXTRA,a0]
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws a character: the DrawChar trap.
;; In: 4(a7) = the character, a word
;; Out: a7 = after the character
;; Keeps: d3-d7, a2-a6
.proc DrawChar
    move.w #1,-[a7]
    pea [7,a7]
    jsr [CallTextRoutine,pc]
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Draws a string: the DrawString trap.
;; In: 4(a7) = the string's address: its length, a byte, and its characters
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc DrawString
    movea.l [4,a7],a0
    clr.w d0
    move.b [a0]+,d0
    move.w d0,-[a7]
    move.l a0,-[a7]
    jsr [CallTextRoutine,pc]
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws some of a text: the DrawText trap.
;; In: 4(a7) = how many characters, a word, 6(a7) = the first one's place in the text, a word, 8(a7) = the text's
;;   address
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc DrawText
    movea.l [8,a7],a0
    adda.w [6,a7],a0
    move.w [4,a7],d0
    move.w d0,-[a7]
    move.l a0,-[a7]
    jsr [CallTextRoutine,pc]
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
.endproc

;; Gets a character's width: the CharWidth trap.
;; In: 5(a7) = the character, a byte
;; Out: a7 = after the word that has it, (a7) = the width, a word that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc CharWidth
    ; The text starts at the result here, and its first character is the parameter's low byte, 7 bytes on.
    clr.w -[a7]
    move.l a7,-[a7]
    move.w #7,-[a7]
    move.w #1,-[a7]
    jsr [TextWidth,pc]
    move.w [a7]+,[4 + 2,a7]
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Gets a string's width: the StringWidth trap. Goes on into <TextWidth>.
;; In: 4(a7) = the string's address: its length, a byte, and its characters
;; Out: a7 = after the address, (a7) = the width, a word
;; Keeps: d3-d7, a2-a6
.proc StringWidth
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    clr.w d0
    move.b [a0]+,d0
    move.l a0,-[a7]
    clr.w -[a7]
    move.w d0,-[a7]
    move.l a1,-[a7]
    jmp [TextWidth,pc]
.endproc

;; Gets the width of some of a text: the TextWidth trap.
;; In: 4(a7) = how many characters, a word, 6(a7) = the first one's place in the text, a word, 8(a7) = the text's
;;   address
;; Out: a7 = after the three, (a7) = the width, a word
;; Keeps: d3-d7, a2-a6
TextWidth:
    link a6,#WidthCall::LOCALS
    clr.w [WidthCall::WIDTH,a6]

    ; Room for the result, and then the parameters of the port's own routine or <StdTxMeas>.
    clr.w -[a7]
    move.w [WidthCall::COUNT,a6],-[a7]
    ble Done
    movea.l [WidthCall::TEXT,a6],a0
    adda.w [WidthCall::FIRST,a6],a0
    move.l a0,-[a7]
    move.l #ONE_BY_ONE,[WidthCall::NUMERATORS,a6]
    move.l #ONE_BY_ONE,[WidthCall::DENOMINATORS,a6]
    pea [WidthCall::NUMERATORS,a6]
    pea [WidthCall::DENOMINATORS,a6]
    pea [WidthCall::INFO,a6]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    bne HasRoutines
    jsr [StdTxMeas,pc]
    bra Enlarge
HasRoutines:
    movea.l d0,a0
    movea.l [DrawingRoutines::MEASURE,a0],a0
    jsr [a0]
Enlarge:
    ; Enlarges the width by what the font doesn't have.
    move.w [a7]+,d1
    mulu [WidthCall::NUMERATORS + Point::ACROSS,a6],d1
    divu [WidthCall::DENOMINATORS + Point::ACROSS,a6],d1
SetWidth:
    move.w d1,[WidthCall::WIDTH,a6]
Done:
    ; With nothing to measure, the word for the measuring's result and the count stay on the stack until here.
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]

;; Gets a text's width and its font's measures: the StdTxMeas trap. The width is that before the text is enlarged by
;; what the font doesn't have. Without a font, it and the measures are 0.
;; In: 4(a7) = where to write a <FontInfo>, 8(a7) = where the denominators are, 12(a7) = where the numerators are,
;;   16(a7) = the text's address, 20(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the five, (a7) = the width, a word; the numerators and the denominators are what is left to
;;   do, or without a font as they were
;; Keeps: d3-d7, a2-a6
.proc StdTxMeas
    link a6,#MeasureCall::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    clr.w [MeasureCall::WIDTH,a6]
    movea.l [a5],a4
    movea.l [a4],a3
    move.l [DrawingPort::SPACE_EXTRA,a3],[EXTRA_WIDTH,a4]
    lea [MeasureCall::REQUEST,a6],a1
    move.w [DrawingPort::FONT,a3],[a1]+
    move.w [DrawingPort::TEXT_SIZE,a3],[a1]+
    move.b [DrawingPort::STYLE,a3],[a1]+
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    spl [a1]+ ; the letters' images are needed when the pen draws
    move.w [a3],[a1]+
    movea.l [MeasureCall::NUMERATORS,a6],a0
    move.l [a0],[a1]+
    movea.l [MeasureCall::DENOMINATORS,a6],a0
    move.l [a0],[a1]+
    clr.l -[a7]
    pea [MeasureCall::REQUEST,a6]
    jsr [SwapFontJump,pc]
    move.l [a7],[QuickDrawGlobals::FONT_ANSWER,a4]
    movea.l [a7]+,a4
    movea.l [MeasureCall::INFO,a6],a0
    clr.l [a0]
    clr.l [FontInfo::WIDEST,a0]
    tst.l [FontAnswer::FONT,a4]
    beq.w Done
    move.b [FontAnswer::ASCENT,a4],[FontInfo::ASCENT + 1,a0]
    move.b [FontAnswer::DESCENT,a4],[FontInfo::DESCENT + 1,a0]
    move.b [FontAnswer::WIDEST,a4],[FontInfo::WIDEST + 1,a0]
    move.b [FontAnswer::LEADING,a4],d0
    ext.w d0
    move.w d0,[FontInfo::LEADING,a0]
    movea.l [MeasureCall::NUMERATORS,a6],a0
    move.l [FontAnswer::NUMERATORS,a4],[a0]
    movea.l [MeasureCall::DENOMINATORS,a6],a0
    move.l [FontAnswer::DENOMINATORS,a4],[a0]

    ; What a space is wider before the text is enlarged. D5 becomes that in the font's points: times what was asked for,
    ; and divided by what is left to enlarge.
    move.l [DrawingPort::SPACE_EXTRA,a3],d5
    beq MeasureText
    clr.l -[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w [MeasureCall::REQUEST + FontRequest::NUMERATORS + Point::ACROSS,a6],-[a7]
    move.w [MeasureCall::REQUEST + FontRequest::DENOMINATORS + Point::ACROSS,a6],-[a7]
    jsr [FixRatioRoutine,pc]
    clr.l -[a7]
    move.w [FontAnswer::DENOMINATORS + Point::ACROSS,a4],-[a7]
    move.w [FontAnswer::NUMERATORS + Point::ACROSS,a4],-[a7]
    jsr [FixRatioRoutine,pc]
    jsr [FixMulRoutine,pc]
    move.l d5,-[a7]
    jsr [FixMulRoutine,pc]
    move.l [a7]+,d5
    movea.l [a5],a0
    move.l d5,[EXTRA_WIDTH,a0]
    MeasureText:
    move.w [MeasureCall::COUNT,a6],d2
    ble Done
    movea.l [FontAnswer::FONT,a4],a2
    movea.l [a2],a2
    move.b [FontAnswer::EXTRA,a4],d1
    ext.w d1
    tst.l d5
    bne ByCharacter
    move.w [a2],d0
    andi.w #1 << FIXED_WIDTH_BIT,d0
    beq ByCharacter
    add.w [FontRecord::WIDEST,a2],d1
    muls d2,d1
    bra.w SetWidth

    ; Adds the characters' widths up. A1 is the table of the offsets and widths less <FontRecord::WIDTHS>.
    ByCharacter:
    clr.l [MeasureCall::SPACES,a6]
    movea.l [MeasureCall::TEXT,a6],a0
    muls d2,d1
    movea.l a2,a1
    adda.w [FontRecord::WIDTHS,a2],a1
    adda.w [FontRecord::WIDTHS,a2],a1
    move.w [FontRecord::FIRST,a2],d3
    move.w [FontRecord::LAST,a2],d4
    clr.w d0
    bra CountCharacter
    NextCharacter:
    move.b [a0]+,d0
    cmpi.b #' ',d0
    bne CheckLast
    add.l d5,[MeasureCall::SPACES,a6]
    CheckLast:
    cmp.w d4,d0
    ble CheckFirst
    NotInFont:
    move.w d4,d0 ; the character after the last stands for it
    addq.w #1,d0
    CheckFirst:
    sub.w d3,d0
    blt NotInFont
    add.w d0,d0
    move.w [FontRecord::WIDTHS,a1,d0.w],d0
    cmpi.w #NO_CHARACTER,d0
    beq NotInFont
    andi.w #$FF,d0
    add.w d0,d1
    CountCharacter:
    dbf d2,NextCharacter
    add.w [MeasureCall::SPACES,a6],d1 ; without the fraction
    SetWidth:
    move.w d1,[MeasureCall::WIDTH,a6]
    Done:
    movem.l [a7]+,d3-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #4 * 4 + 2,a7
    jmp [a0]
.endproc

;; Goes to the Font Manager's <FMSwapFont>.
.proc SwapFontJump
    jmp [FMSwapFont,pc]
.endproc

;; Gets the measures of the current port's font: the GetFontInfo trap.
;; In: 4(a7) = where to write a <FontInfo>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the address
;; Keeps: d3-d7, a2-a6
.proc GetFontInfo
    link a6,#FontInfoCall::LOCALS
    move.l #ONE_BY_ONE,[FontInfoCall::NUMERATORS,a6]
    move.l #ONE_BY_ONE,[FontInfoCall::DENOMINATORS,a6]

    ; Measures no text at all, for the measures of the font.
    clr.l -[a7] ; the result, and no characters
    clr.l -[a7] ; no text
    pea [FontInfoCall::NUMERATORS,a6]
    pea [FontInfoCall::DENOMINATORS,a6]
    move.l [FontInfoCall::INFO,a6],-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    lea [StdTxMeas,pc],a0
    beq Measure
    movea.l d0,a0
    movea.l [DrawingRoutines::MEASURE,a0],a0
    Measure:
    jsr [a0]
    tst.w [a7]+
    movea.l [a5],a0
    movea.l [QuickDrawGlobals::FONT_ANSWER,a0],a0

    ; What the style makes the letters wider, and higher at the top and the bottom.
    movea.l [FontInfoCall::INFO,a6],a1
    move.b [FontAnswer::EXTRA,a0],d0
    ext.w d0
    add.w d0,[FontInfo::WIDEST,a1]
    clr.w d0
    move.b [FontAnswer::SHADOW,a0],d0
    beq Enlarge
    addq.w #1,[a1]
    add.w d0,[FontInfo::DESCENT,a1]
    Enlarge:
    move.l [FontInfoCall::NUMERATORS,a6],d0
    cmp.l [FontInfoCall::DENOMINATORS,a6],d0
    beq Done

    ; The letters' lines above and under the one they stand on, the widest letter, and the lines between.
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS,a6],d0
    divu [FontInfoCall::DENOMINATORS,a6],d0
    move.w d0,[a1]+
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS,a6],d0
    divu [FontInfoCall::DENOMINATORS,a6],d0
    move.w d0,[a1]+
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS + Point::ACROSS,a6],d0
    divu [FontInfoCall::DENOMINATORS + Point::ACROSS,a6],d0
    move.w d0,[a1]+
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS,a6],d0
    divu [FontInfoCall::DENOMINATORS,a6],d0
    move.w d0,[a1]+
    Done:
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Draws text from the pen on, and moves the pen after it.
;; In: 4(a7) = what to divide the enlarged text by, a point, 8(a7) = what to enlarge it by, a point, 12(a7) = the text's
;; address, 16(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the four
;; Keeps: d0-d7, a1-a6
.proc DrawTextRun
    link a6,#TextFrame::LOCALS
    movem.l d0-d7/a1-a4,-[a7]
    move.l a7,[TextFrame::STACK,a6]
    movea.l [a5],a4
    movea.l [a4],a3
    clr.w -[a7]

    ; Has the text measured, which also gets the font.
    move.w [TextCall::COUNT,a6],-[a7]
    ble.w Done
    move.l [TextCall::TEXT,a6],-[a7]
    pea [TextCall::NUMERATORS,a6]
    pea [TextCall::DENOMINATORS,a6]
    pea [TextFrame::INFO,a6]
    jsr [StdTxMeas,pc]
    move.w [a7]+,d1
    movea.l [QuickDrawGlobals::FONT_ANSWER,a4],a4
    tst.l [2,a4]
    beq.w Done
    move.w d1,[TextFrame::BOX + Rectangle::RIGHT,a6]
    move.l [DrawingPort::PEN,a3],[TextFrame::PEN,a6]
    mulu [TextCall::NUMERATORS + Point::ACROSS,a6],d1
    divu [TextCall::DENOMINATORS + Point::ACROSS,a6],d1

    ; The pen goes after the text.
    add.w d1,[DrawingPort::PEN + Point::ACROSS,a3]
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt.w Done

    ; The rectangle around the text, with <TEXT_MARGIN> more at its right.
    movea.l [FontAnswer::FONT,a4],a2
    movea.l [a2],a2
    move.w [TextFrame::PEN,a6],d0
    sub.w [FontRecord::ASCENT,a2],d0
    move.w d0,[TextFrame::BOX,a6]
    add.w [FontRecord::HEIGHT,a2],d0
    move.w d0,[TextFrame::BOX + Rectangle::BOTTOM,a6]
    move.w [TextFrame::PEN + Point::ACROSS,a6],d0
    move.w d0,[TextFrame::BOX + Rectangle::LEFT,a6]
    addi.w #TEXT_MARGIN,d0
    add.w d0,[TextFrame::BOX + Rectangle::RIGHT,a6]
    move.l [TextFrame::BOX,a6],[TextFrame::ENLARGED_BOX,a6]
    move.l [TextFrame::BOX + Rectangle::BOTTOM,a6],[TextFrame::ENLARGED_BOX + Rectangle::BOTTOM,a6]

    ; It can go on the screen at once if black is a set bit of the port's plane, and white a clear one.
    move.l [DrawingPort::BACK_COLOR,a3],d0
    not.l d0
    and.l [DrawingPort::FORE_COLOR,a3],d0
    move.w [DrawingPort::COLOR_PLANE,a3],d1
    btst d1,d0
    sne [TextFrame::DIRECT,a6]
    move.l [TextCall::NUMERATORS,a6],d0
    cmp.l [TextCall::DENOMINATORS,a6],d0

    ; To enlarge the text, finds where the rectangle goes when the denominators, from the pen on, go to the numerators
    ; there.
    sne [TextFrame::ENLARGED,a6]
    beq FindSeen
    clr.b [TextFrame::DIRECT,a6]
    move.l [TextFrame::PEN,a6],d0
    move.l d0,[TextFrame::ENLARGED_UNIT,a6]
    add.w [TextCall::NUMERATORS + Point::ACROSS,a6],d0
    move.w d0,[TextFrame::ENLARGED_UNIT + Rectangle::RIGHT,a6]
    swap d0
    add.w [TextCall::NUMERATORS,a6],d0
    move.w d0,[TextFrame::ENLARGED_UNIT + Rectangle::BOTTOM,a6]
    move.l [TextFrame::PEN,a6],d0
    move.l d0,[TextFrame::UNIT,a6]
    add.w [TextCall::DENOMINATORS + Point::ACROSS,a6],d0
    move.w d0,[TextFrame::UNIT + Rectangle::RIGHT,a6]
    swap d0
    add.w [TextCall::DENOMINATORS,a6],d0
    move.w d0,[TextFrame::UNIT + Rectangle::BOTTOM,a6]
    pea [TextFrame::ENLARGED_BOX,a6]
    pea [TextFrame::UNIT,a6]
    pea [TextFrame::ENLARGED_UNIT,a6]
    jsr [MapRect,pc]

    ; What can be seen: the rectangle in the image, the visible region's and the clipping region's.
    FindSeen:
    pea [TextFrame::ENLARGED_BOX,a6]
    pea [DrawingPort::BITS + BitMap::BOUNDS,a3]
    movea.l [DrawingPort::CLIP,a3],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    movea.l [DrawingPort::VISIBLE,a3],a0
    movea.l [a0],a0
    pea [Region::BOX,a0]
    move.w #4,-[a7]
    pea [TextFrame::SEEN,a6]
    jsr [IntersectRectangles,pc]
    beq.w Done

    ; Text that only blackens can go on the screen at once: in <Mode::OR>, plain, not enlarged, black on white, with a
    ; clipping region that is a rectangle, and where what is seen of the visible region is one.
    lea [FontRecord::IMAGE,a2],a0
    move.l a0,[TextFrame::FONT_IMAGE,a6]
    move.w [FontRecord::ROW_WORDS,a2],d1
    add.w d1,d1
    move.w d1,[TextFrame::FONT_ROW_BYTES,a6]
    move.w [FontRecord::HEIGHT,a2],[TextFrame::LINES,a6]
    tst.b [TextFrame::DIRECT,a6]
    beq.w UseBuffer
    tst.w [FontAnswer::BOLD,a4] ; bold or leaning
    bne.w UseBuffer
    tst.w [FontAnswer::UNDERLINE,a4] ; underlined, outlined or shadowed
    bne.w UseBuffer
    cmpi.w #Mode::OR,[DrawingPort::TEXT_MODE,a3]
    bne UseBuffer
    movea.l [DrawingPort::CLIP,a3],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    bne UseBuffer
    movea.l [DrawingPort::VISIBLE,a3],a0
    movea.l [a0],a0
    cmpi.w #RECTANGLE_REGION_BYTES,[a0]
    beq DrawAtOnce
    clr.b -[a7]
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    pea [TextFrame::SEEN,a6]
    jsr [TrimRectangle,pc]
    tst.b [a7]+
    beq UseBuffer

    ; Only the lines that can be seen.
    DrawAtOnce:
    move.w [TextFrame::SEEN,a6],d0
    sub.w [TextFrame::BOX,a6],d0
    ble CutLines
    mulu d1,d0
    add.l d0,[TextFrame::FONT_IMAGE,a6]
    CutLines:
    move.w [TextFrame::SEEN + Rectangle::BOTTOM,a6],d0
    sub.w [TextFrame::SEEN,a6],d0
    ble.w Done

    ; The image is the port's, from the line the text starts on.
    move.w d0,[TextFrame::LINES,a6]
    move.w [TextFrame::SEEN,a6],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a3],d0
    mulu [DrawingPort::BITS + BitMap::ROW_BYTES,a3],d0
    add.l [DrawingPort::BITS,a3],d0
    move.l d0,[TextFrame::IMAGE,a6]
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a3],[TextFrame::ROW_BYTES,a6]
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],[TextFrame::IMAGE_LEFT,a6]
    pea [TextFrame::SEEN,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    jsr [ShieldCursorTrap,pc]
    bra FindTables

    ; The buffer starts <TEXT_MARGIN> points and up to 15 to the left of the text, at a word of the port's image, and
    ; its lines are whole longs.
    UseBuffer:
    clr.b [TextFrame::DIRECT,a6]
    move.w [TextFrame::BOX + Rectangle::LEFT,a6],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    andi.w #$FFF0,d0
    subi.w #TEXT_MARGIN,d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    move.w d0,[TextFrame::IMAGE_LEFT,a6]
    move.w [TextFrame::BOX + Rectangle::RIGHT,a6],d1
    sub.w d0,d1
    lsr.w #5,d1
    addq.w #2,d1
    move.w [TextFrame::LINES,a6],d3
    mulu d1,d3
    move.w d3,[TextFrame::BUFFER_LONGS,a6]
    lsl.w #2,d1
    move.w d1,[TextFrame::ROW_BYTES,a6]
    subq.w #1,d3
    clr.l -[a7]
    move.l a7,[TextFrame::BUFFER_END,a6]
    NextLong:
    clr.l -[a7]
    dbf d3,NextLong
    move.l a7,[TextFrame::IMAGE,a6]
    clr.l -[a7] ; the image is read by longs, which can start before it

    ; The font's tables follow its image: A1 is where the letters start in it.
    FindTables:
    lea [FontRecord::IMAGE,a2],a1
    move.w [FontRecord::HEIGHT,a2],d0
    mulu [TextFrame::FONT_ROW_BYTES,a6],d0
    adda.l d0,a1
    move.w [FontRecord::WIDTHS,a2],d0
    add.w d0,d0
    lea [FontRecord::WIDTHS,a2,d0.w],a0
    move.l a0,[TextFrame::WIDTHS,a6]

    ; D5 becomes a space's width, with its extra width.
    move.w #' ',d0
    cmp.w [FontRecord::LAST,a2],d0
    ble CheckSpace
    NoSpace:
    move.w [FontRecord::LAST,a2],d0
    addq.w #1,d0
    CheckSpace:
    sub.w [FontRecord::FIRST,a2],d0
    blt NoSpace
    add.w d0,d0
    movea.l [TextFrame::WIDTHS,a6],a0
    move.w [0,a0,d0.w],d5
    cmpi.w #NO_CHARACTER,d5
    beq NoSpace
    andi.w #$FF,d5
    add.b [FontAnswer::EXTRA,a4],d5
    swap d5
    clr.w d5
    movea.l [a5],a0
    add.l [EXTRA_WIDTH,a0],d5
    move.l d5,[TextFrame::SPACE_WIDTH,a6]

    ; The first letter's column, with a half to round it.
    move.w [TextFrame::PEN + Point::ACROSS,a6],d0
    add.w [FontRecord::KERN,a2],d0
    move.w d0,[TextFrame::COLUMN,a6]
    move.w #$8000,[TextFrame::COLUMN + 2,a6]
    subq.w #1,[TextFrame::LINES,a6] ; to count them
    NextCharacter:
    movea.l [TextCall::TEXT,a6],a0
    move.b [a0]+,d0
    move.l a0,[TextCall::TEXT,a6]
    cmpi.b #' ',d0
    bne NotSpace
    move.l [TextFrame::SPACE_WIDTH,a6],d1
    add.l d1,[TextFrame::COLUMN,a6]
    bra.w CountCharacter
    NotSpace:
    andi.w #$FF,d0
    cmp.w [FontRecord::LAST,a2],d0
    ble CheckFirst
    NotInFont:
    move.w [FontRecord::LAST,a2],d0 ; the character after the last stands for it
    addq.w #1,d0
    CheckFirst:
    sub.w [FontRecord::FIRST,a2],d0
    blt NotInFont
    add.w d0,d0
    movea.l [TextFrame::WIDTHS,a6],a0
    move.w [0,a0,d0.w],d5
    cmpi.w #NO_CHARACTER,d5
    beq NotInFont
    move.w [0,a1,d0.w],d1 ; where it starts in the font's image, and where the next one does
    move.w [2,a1,d0.w],d2
    sub.w d1,d2
    ble.w AddWidth
    move.w d5,d3

    ; The letter's columns in the image, D3 to before D2, and D1 is its first column in the font's image. On the screen,
    ; leaves out what can't be seen.
    lsr.w #8,d3
    add.w [TextFrame::COLUMN,a6],d3
    add.w d3,d2
    tst.b [TextFrame::DIRECT,a6]
    beq Clipped
    cmp.w [TextFrame::SEEN + Rectangle::LEFT,a6],d2
    ble.w AddWidth
    cmp.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d3
    bge.w Outside
    cmp.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d2
    ble CheckLeft
    move.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d2
    CheckLeft:
    cmp.w [TextFrame::SEEN + Rectangle::LEFT,a6],d3
    bge Clipped
    move.w [TextFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w d3,d0
    add.w d0,d1
    add.w d0,d3
    Clipped:
    sub.w [TextFrame::IMAGE_LEFT,a6],d3
    sub.w [TextFrame::IMAGE_LEFT,a6],d2
    movem.l d5/a1-a5,-[a7]

    ; D5 is how far to turn the font's longs to the right, and A4 is the first of them, which can be the word before the
    ; letter's.
    move.w d3,d5
    sub.w d1,d5
    andi.w #15,d5
    movea.l [TextFrame::FONT_IMAGE,a6],a4
    add.w d5,d1
    asr.w #4,d1
    add.w d1,d1
    subq.w #2,d1
    adda.w d1,a4

    ; A5 is the image's word, D3 a mask of the letter's points in the first one and D4 of those in the last, and D6 how
    ; many words further that is.
    movea.l [TextFrame::IMAGE,a6],a5
    move.w d3,d1
    move.w d1,d0
    asr.w #4,d1
    adda.w d1,a5
    adda.w d1,a5
    jsr [MaskFrom,pc]
    move.w d0,d3
    move.w d2,d6
    move.w d6,d0
    jsr [MaskBefore,pc]
    move.w d0,d4
    movea.w [TextFrame::FONT_ROW_BYTES,a6],a2
    movea.w [TextFrame::ROW_BYTES,a6],a3

    ; D7 counts the lines.
    move.w [TextFrame::LINES,a6],d7
    asr.w #4,d6
    sub.w d1,d6
    beq OneWord
    subq.w #1,d6
    beq TwoWords
    addq.w #1,d7
    bra NextLine
    NextWord:
    move.l [a4],d0
    addq.w #2,a4
    lsr.l d5,d0
    and.w d1,d0
    or.w d0,[a5]+
    moveq #-1,d1
    dbf d2,NextWord
    move.l [a4],d0
    lsr.l d5,d0
    and.w d4,d0
    or.w d0,[a5]
    movea.l [TextFrame::FONT_LINE,a6],a4
    adda.w a2,a4
    movea.l [TextFrame::IMAGE_LINE,a6],a5
    adda.w a3,a5
    NextLine:
    move.l a4,[TextFrame::FONT_LINE,a6]
    move.l a5,[TextFrame::IMAGE_LINE,a6]
    move.w d3,d1
    move.w d6,d2
    dbf d7,NextWord
    bra.w LetterDone
    TwoWords:
    subq.w #2,a3
    NextTwoWords:
    move.l [a4],d0
    lsr.l d5,d0
    and.w d3,d0
    or.w d0,[a5]+
    move.l [2,a4],d0
    lsr.l d5,d0
    and.w d4,d0
    or.w d0,[a5]
    adda.w a2,a4
    adda.w a3,a5
    dbf d7,NextTwoWords
    bra.w LetterDone
    OneWord:
    and.w d4,d3
    NextOneWord:
    move.l [a4],d0
    lsr.l d5,d0
    and.w d3,d0
    or.w d0,[a5]
    adda.w a2,a4
    adda.w a3,a5
    dbf d7,NextOneWord
    LetterDone:
    movem.l [a7]+,d5/a1-a5
    AddWidth:
    andi.w #$FF,d5
    add.b [FontAnswer::EXTRA,a4],d5
    add.w d5,[TextFrame::COLUMN,a6]
    CountCharacter:
    subq.w #1,[TextCall::COUNT,a6]
    bgt.w NextCharacter
    move.w [TextFrame::COLUMN,a6],d7 ; the column after the letters, without the kerning
    sub.w [FontRecord::KERN,a2],d7
    tst.b [TextFrame::DIRECT,a6]
    beq Smear
    jsr [ShowCursorTrap,pc]
    bra.w Done
    Outside:
    clr.w [TextCall::COUNT,a6] ; nothing more can be seen
    bra AddWidth

    ; Bold: blackens the point to the right of each black one, as often as the font says.
    Smear:
    clr.w d2
    move.b [FontAnswer::BOLD,a4],d2
    bra CountSmear
    NextSmear:
    movea.l [TextFrame::IMAGE,a6],a0
    move.w [TextFrame::BUFFER_LONGS,a6],d1
    sub.w d0,d0 ; X = 0, which ROXR turns in
    NextSmearLong:
    move.l [a0],d0
    roxr.l #1,d0
    or.l d0,[a0]+
    dbf d1,NextSmearLong
    CountSmear:
    dbf d2,NextSmear

    ; Leaning: moves each line to the right by D4 sixteenths of a point, from the last but one up. The last line stays.
    ; This does one line more than there are, above the image.
    clr.w d2
    move.b [FontAnswer::ITALIC,a4],d2
    beq Underline
    movea.l [TextFrame::BUFFER_END,a6],a1
    move.w [TextFrame::ROW_BYTES,a6],d3
    suba.w d3,a1
    lsr.w #1,d3
    subq.w #1,d3
    move.w [TextFrame::LINES,a6],d6
    clr.w d4
    NextLeaning:
    add.w d2,d4
    move.w d4,d0
    lsr.w #4,d0
    moveq #$0F,d5
    and.w d0,d5
    lsr.w #4,d0
    movea.l a1,a0
    subq.w #4,a0
    suba.w d0,a0
    suba.w d0,a0
    move.w d3,d1
    NextLeaningWord:
    move.l [a0],d0
    subq.w #2,a0
    lsr.l d5,d0
    move.w d0,-[a1]
    dbf d1,NextLeaningWord
    dbf d6,NextLeaning

    ; Underlined: a line under the letters, in the second line under the one they stand on. It leaves a gap where a
    ; letter goes through. With less than two lines there, there is none.
    Underline:
    tst.b [FontAnswer::UNDERLINE,a4]
    beq.w CopyToPort
    movea.l [TextFrame::IMAGE,a6],a0
    move.w [TextFrame::ROW_BYTES,a6],d1
    move.w [FontRecord::ASCENT,a2],d0
    move.w [FontRecord::DESCENT,a2],d2
    mulu d1,d0
    adda.l d0,a0
    movea.l a0,a1
    movea.l a0,a2
    adda.w d1,a1
    cmpi.w #2,d2
    blt CopyToPort
    beq MakeGaps
    adda.w d1,a2
    adda.w d1,a2

    ; Collects the lines around it on the stack, each point with its neighbors, and draws the line where they are white.
    MakeGaps:
    suba.w d1,a7
    move.l a3,-[a7]
    lea [4,a7],a3
    lsr.w #2,d1
    subq.w #1,d1
    move.w d1,d2
    sub.w d0,d0
    NextGapLong:
    move.l [a0]+,d0
    or.l [a1]+,d0
    or.l [a2]+,d0
    move.l d0,[a3]
    roxr.l #1,d0
    or.l d0,[a3]+
    dbf d1,NextGapLong
    movea.l a1,a0
    sub.w d0,d0
    NextLineLong:
    move.l -[a3],d0
    roxl.l #1,d0
    or.l [a3],d0
    not.l d0
    or.l d0,-[a1]
    dbf d2,NextLineLong

    ; Clears what is right of the last letter.
    movea.l [a7]+,a3
    move.w [TextFrame::ROW_BYTES,a6],d0
    lsl.w #3,d0
    add.w [TextFrame::IMAGE_LEFT,a6],d0
    sub.w d7,d0
    subq.w #1,d0
    lsr.w #4,d0
    bra CountClear
    ClearWord:
    clr.w -[a0]
    CountClear:
    dbf d0,ClearWord
    move.w d7,d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    jsr [MaskBefore,pc]
    and.w d0,-[a0]

    ; Draws the buffer on the port, by <StretchBits>. The third region is the image's rectangle.
    CopyToPort:
    move.w #RECTANGLE_REGION_BYTES,[TextFrame::PORT_BOX,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],[TextFrame::PORT_BOX + Region::BOX,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::BOTTOM,a3],[TextFrame::PORT_BOX + Region::BOX + 4,a6]
    lea [TextFrame::PORT_BOX,a6],a0
    move.l a0,[TextFrame::PORT_BOX_ADDRESS,a6]
    lea [TextFrame::BUFFER_BITS,a6],a0
    move.l [TextFrame::IMAGE,a6],[a0]+
    move.w [TextFrame::ROW_BYTES,a6],[a0]+
    move.w [TextFrame::BOX,a6],[a0]+
    move.w [TextFrame::IMAGE_LEFT,a6],[a0]+
    move.l [TextFrame::BOX + Rectangle::BOTTOM,a6],[a0]+
    lea [DrawingPort::BITS,a3],a2
    lea [TextFrame::PORT_BITS,a6],a0
    move.l [a2]+,[a0]+
    move.w [a2]+,[a0]+
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    clr.w d3
    move.b [FontAnswer::SHADOW,a4],d3
    beq.w DrawLetters

    ; Outlined or shadowed: a copy of the buffer, with four lines under it, is smeared to the right and down, once more
    ; than the shadow is wide, and drawn from one point up and left. The letters then turn to white in it.
    move.w [TextFrame::ROW_BYTES,a6],d0
    subq.w #1,d0
    clr.l -[a7]
    move.l a7,[TextFrame::SHADOW_END,a6]
    NextShadowLong:
    clr.l -[a7]
    dbf d0,NextShadowLong
    move.w [TextFrame::BUFFER_LONGS,a6],d0
    subq.w #1,d0
    movea.l [TextFrame::BUFFER_END,a6],a0
    NextCopiedLong:
    move.l -[a0],-[a7]
    dbf d0,NextCopiedLong
    move.l a7,[TextFrame::SHADOW_IMAGE,a6]
    clr.l -[a7]
    andi.w #3,d3
    move.w d3,d2
    NextSmearRight:
    movea.l [TextFrame::SHADOW_IMAGE,a6],a0
    move.w [TextFrame::BUFFER_LONGS,a6],d1
    sub.w d0,d0
    NextRightLong:
    move.l [a0],d0
    roxr.l #1,d0
    or.l d0,[a0]+
    dbf d1,NextRightLong
    dbf d2,NextSmearRight
    movea.l [TextFrame::SHADOW_IMAGE,a6],a2
    NextSmearDown:
    movea.l [TextFrame::SHADOW_END,a6],a1
    movea.l a1,a0
    suba.w [TextFrame::BUFFER_BITS + BitMap::ROW_BYTES,a6],a0
    NextDownLong:
    move.l -[a0],d0
    or.l d0,-[a1]
    cmpa.l a2,a0
    bgt NextDownLong
    dbf d3,NextSmearDown
    move.l a2,[TextFrame::BUFFER_BITS,a6]
    addq.w #4,[TextFrame::BUFFER_BITS + BitMap::BOUNDS + Rectangle::BOTTOM,a6]
    move.l [TextFrame::BOX,a6],[TextFrame::SHADOW_BOX,a6]
    move.l [TextFrame::BOX + Rectangle::BOTTOM,a6],[TextFrame::SHADOW_BOX + Rectangle::BOTTOM,a6]
    addq.w #4,[TextFrame::SHADOW_BOX + Rectangle::BOTTOM,a6]
    move.l [TextFrame::SHADOW_BOX,a6],[TextFrame::ENLARGED_SHADOW_BOX,a6]
    move.l [TextFrame::SHADOW_BOX + Rectangle::BOTTOM,a6],[TextFrame::ENLARGED_SHADOW_BOX + Rectangle::BOTTOM,a6]
    subq.w #1,[TextFrame::ENLARGED_SHADOW_BOX,a6]
    subq.w #1,[TextFrame::ENLARGED_SHADOW_BOX + Rectangle::LEFT,a6]
    subq.w #1,[TextFrame::ENLARGED_SHADOW_BOX + Rectangle::BOTTOM,a6]
    subq.w #1,[TextFrame::ENLARGED_SHADOW_BOX + Rectangle::RIGHT,a6]
    tst.b [TextFrame::ENLARGED,a6]
    beq DrawShadow
    pea [TextFrame::ENLARGED_SHADOW_BOX,a6]
    pea [TextFrame::UNIT,a6]
    pea [TextFrame::ENLARGED_UNIT,a6]
    jsr [MapRect,pc]
    DrawShadow:
    pea [TextFrame::BUFFER_BITS,a6]
    pea [TextFrame::PORT_BITS,a6]
    pea [TextFrame::SHADOW_BOX,a6]
    pea [TextFrame::ENLARGED_SHADOW_BOX,a6]
    moveq #3,d0
    and.w [DrawingPort::TEXT_MODE,a3],d0
    move.w d0,-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    pea [TextFrame::PORT_BOX_ADDRESS,a6]
    jsr [StretchBits,pc]
    move.l [TextFrame::IMAGE,a6],[TextFrame::BUFFER_BITS,a6]
    subq.w #4,[TextFrame::BUFFER_BITS + BitMap::BOUNDS + Rectangle::BOTTOM,a6]
    DrawLetters:
    pea [TextFrame::BUFFER_BITS,a6]
    pea [TextFrame::PORT_BITS,a6]
    pea [TextFrame::BOX,a6]
    pea [TextFrame::ENLARGED_BOX,a6]
    move.w [DrawingPort::TEXT_MODE,a3],d0
    tst.b [FontAnswer::SHADOW,a4]
    beq HasMode
    neg.w d0 ; <Mode::OR> becomes <Mode::CLEAR>
    HasMode:
    andi.w #3,d0
    move.w d0,-[a7]
    move.l [DrawingPort::CLIP,a3],-[a7]
    move.l [DrawingPort::VISIBLE,a3],-[a7]
    pea [TextFrame::PORT_BOX_ADDRESS,a6]
    jsr [StretchBits,pc]
    Done:
    movea.l [TextFrame::STACK,a6],a7
    movem.l [a7]+,d0-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #3 * 4 + 2,a7
    jmp [a0]
.endproc
