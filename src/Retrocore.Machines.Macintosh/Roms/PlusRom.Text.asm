; retrocore: style=strict
;; Macintosh Plus and SE ROMs: QuickDraw's text ($408AB6-$409667 and $4131EC-$413DD7)
;;
;; Text is drawn a run at a time, from the pen on, and moves the pen after itself. The Font Manager gives the font and
;; says what is left to do for the style and the size. A font's letters are side by side in one image: plain text goes
;; from there onto the screen, and any other is made in memory first, where it is smeared, leant, underlined, shadowed
;; and enlarged as a whole.
;;
;; A program's calls go through the port's own routines if it has any (<DrawingPort::ROUTINES>). *Inside Macintosh*,
;; Volume III (INSIDEMAC3), lists the calls and the <FontRecord>.

;; The most characters that <StdText> draws at once, as a picture has their number in a byte.
LONGEST_RUN = 255

;; The memory that <DrawTextRun> leaves between the stack and the heap.
TEXT_STACK_LEFT = $0400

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

;; The frame of <StdTxMeas> and <MeasureText>, from A6.
.enum FontCall
    ;; A <FontRequest>.
    REQUEST = -16
    LOCALS = -16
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
.endenum

;; The parameters of <MeasureText>, from A6.
.enum PlacesCall
    ;; Where to write the places.
    PLACES = 8
    ;; The text's address.
    TEXT = 12
    ;; How many characters there are: a word.
    COUNT = 16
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
    FONT_LINE = -110
    ;; The letter's line in <TextFrame::IMAGE>.
    IMAGE_LINE = -114
    ;; Not 0 if the text is enlarged: a byte.
    ENLARGED = -116
    ;; A rectangle from the pen, as large as the denominators.
    UNIT = -124
    ;; A rectangle from the pen, as large as the numerators.
    ENLARGED_UNIT = -132
    ;; The rectangle of the shadow, before it is enlarged.
    SHADOW_BOX = -140
    ;; The same after it.
    ENLARGED_SHADOW_BOX = -148
    ;; A space's width, a fixed-point number.
    SPACE_WIDTH = -152
    ;; The column in <TextFrame::IMAGE> where the next letter goes, a fixed-point number.
    COLUMN = -156
    ;; A <FontInfo>, which isn't used.
    INFO = -164
    ;; The table of the letters' heights: for each, its first line and how many lines it has, two bytes.
    HEIGHTS = -168
    ;; The table of the letters' offsets and widths, two bytes each.
    WIDTHS = -172
    ;; The table of the columns where the letters start in the font's image, words.
    COLUMNS = -176
    ;; How many lines of a letter to draw: a byte.
    LETTER_LINES = -177
    ;; The first line of a letter to draw: a byte.
    LETTER_TOP = -178
    ;; Not 0 to get those two from <TextFrame::HEIGHTS>: a byte.
    USES_HEIGHTS = -180
    ;; The font's last character, from its first one: a word.
    LAST = -182
    ;; The font's first character: a word.
    FIRST = -184
    ;; A5, which the drawing changes.
    A5 = -188
    ;; The numerators as they were given.
    GIVEN_NUMERATORS = -192
    ;; The denominators as they were given.
    GIVEN_DENOMINATORS = -196
    LOCALS = -196
.endenum

;; Draws text from the pen on, and moves the pen after it: the StdText trap. If a picture is kept, the text and what has
;; changed since the last text go in it.
;; In: 4(a7) = what to divide the enlarged text by, a point, 8(a7) = what to enlarge it by, a point, 12(a7) = the text's
;; address, 16(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc StdText
    link a6,#-4
    movem.l d5-d7/a3-a4,-[a7]
    NextRun:
    move.w [TextCall::COUNT,a6],d6
    ble.w Done
    cmpi.w #LONGEST_RUN,d6
    ble LengthDone
    move.w #LONGEST_RUN,d6
    LengthDone:
    jsr [KeepPort,pc]
    ble.w Draw

    ; A picture is kept: what is different from the last text goes in it first.
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w [DrawingPort::FONT,a3],d7
    cmp.w [PictureSave::FONT,a4],d7
    beq FontDone
    moveq #PictureCode::FONT,d0
    jsr [KeepByte,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureSave::FONT,a4]
    FontDone:
    move.b [DrawingPort::STYLE,a3],d7
    cmp.b [PictureSave::STYLE,a4],d7
    beq StyleDone
    moveq #PictureCode::STYLE,d0
    jsr [KeepByte,pc]
    move.b d7,d0
    jsr [KeepByte,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.b d7,[PictureSave::STYLE,a4]
    StyleDone:
    move.w [DrawingPort::TEXT_MODE,a3],d7
    cmp.w [PictureSave::TEXT_MODE,a4],d7
    beq ModeDone
    moveq #PictureCode::TEXT_MODE,d0
    jsr [KeepByte,pc]
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureSave::TEXT_MODE,a4]
    ModeDone:
    move.w [DrawingPort::TEXT_SIZE,a3],d7
    cmp.w [PictureSave::TEXT_SIZE,a4],d7
    beq SizeDone
    moveq #PictureCode::TEXT_SIZE,d0
    bsr KeepOne
    move.w d7,-[a7]
    jsr [KeepWord,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.w d7,[PictureSave::TEXT_SIZE,a4]
    SizeDone:
    move.l [DrawingPort::SPACE_EXTRA,a3],d7
    cmp.l [PictureSave::SPACE_EXTRA,a4],d7
    beq SpaceDone
    moveq #PictureCode::SPACE_EXTRA,d0
    bsr KeepOne
    move.l d7,-[a7]
    bsr KeepFour
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureSave::SPACE_EXTRA,a4]
    SpaceDone:
    move.l [TextCall::NUMERATORS,a6],d7
    move.l [TextCall::DENOMINATORS,a6],d5
    cmp.l [PictureSave::NUMERATORS,a4],d7
    bne KeepScale
    cmp.l [PictureSave::DENOMINATORS,a4],d5
    beq KeepPlace
    KeepScale:
    moveq #PictureCode::TEXT_SCALE,d0
    bsr KeepOne
    move.l d7,-[a7]
    bsr KeepFour
    move.l d5,-[a7]
    bsr KeepFour
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l d7,[PictureSave::NUMERATORS,a4]
    move.l d5,[PictureSave::DENOMINATORS,a4]

    ; Then where it starts: how far from the last text's start, if that goes in bytes.
    KeepPlace:
    move.l [DrawingPort::PEN,a3],d5
    sub.l [PictureSave::TEXT_PEN,a4],d5
    move.l d5,d0
    andi.l #$FF00FF00,d0
    beq IsNear
    moveq #PictureCode::TEXT,d0
    bsr KeepOne
    move.l [DrawingPort::PEN,a3],-[a7]
    bsr KeepFour
    bra KeepCharacters
    KeepOne:
    jmp [KeepByte,pc]
    KeepFour:
    jmp [KeepLong,pc]
    IsNear:
    move.l d5,d0
    andi.l #$00FF0000,d0
    bne MovesDown
    moveq #PictureCode::TEXT_ACROSS,d0
    bsr KeepOne
    bra KeepDistance
    MovesDown:
    tst.b d5
    bne MovesBoth
    moveq #PictureCode::TEXT_DOWN,d0
    bsr KeepOne
    bra KeepDown
    MovesBoth:
    moveq #PictureCode::TEXT_MOVED,d0
    bsr KeepOne
    move.b d5,d0
    bsr KeepOne
    KeepDown:
    swap d5
    KeepDistance:
    move.b d5,d0
    bsr KeepOne
    KeepCharacters:
    move.b d6,d0
    bsr KeepOne
    move.l [TextCall::TEXT,a6],-[a7]
    move.w d6,-[a7]
    jsr [KeepData,pc]
    movea.l [DrawingPort::PICTURE,a3],a4
    movea.l [a4],a4
    move.l [DrawingPort::PEN,a3],[PictureSave::TEXT_PEN,a4]
    Draw:
    move.w d6,-[a7]
    move.l [TextCall::TEXT,a6],-[a7]
    move.l [TextCall::NUMERATORS,a6],-[a7]
    move.l [TextCall::DENOMINATORS,a6],-[a7]
    jsr [DrawTextRun,pc]
    sub.w d6,[TextCall::COUNT,a6]
    ble Done
    movea.l [TextCall::TEXT,a6],a0
    adda.w d6,a0
    move.l a0,[TextCall::TEXT,a6]
    bra.w NextRun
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
    movea.l [StdTextVector].w,a0
    beq Call
    movea.l d0,a0
    movea.l [a0],a0
    Call:
    jmp [a0]
.endproc

;; Sets the text's style: the TextFace trap.
;; In: 5(a7) = the style, <TextStyle>'s bits, a byte
;; Out: a7 = after the word that has it
;; Keeps: d0-d7, a1-a6
.proc TextFace
    movea.l [a5],a0
    movea.l [a0],a0
    move.b [5,a7],[DrawingPort::STYLE,a0]
    bra CharWidth::Return
.endproc

;; Draws a character: the DrawChar trap.
;; In: 4(a7) = the character, a word
;; Out: a7 = after the character
;; Keeps: d3-d7, a2-a6
.proc DrawChar
    move.w #1,-[a7]
    pea [2 + 4 + 1,a7]
    jsr [CallTextRoutine,pc]
    bra CharWidth::Return
.endproc

;; Gets a character's width: the CharWidth trap.
;; In: 4(a7) = the character, a word
;; Out: a7 = after the character, (a7) = its width, a word
;; Keeps: d3-d7, a2-a6
.proc CharWidth
    clr.w -[a7]
    move.l a7,-[a7]

    ; The text starts at the result here, and its first character is the parameter's low byte, 7 bytes on.
    move.l #1 << 16 | 7,-[a7]
    jsr [TextWidth,pc]
    move.w [a7]+,[4 + 2,a7]
    Return:
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Sets the text's font: the TextFont trap.
;; In: 4(a7) = the font's number, a word
;; Out: a7 = after the number
;; Keeps: d1-d7, a2-a6
.proc TextFont
    moveq #DrawingPort::FONT,d0
    bra TextSize::Set
.endproc

;; Sets how text changes the image: the TextMode trap.
;; In: 4(a7) = the mode, a word
;; Out: a7 = after the mode
;; Keeps: d1-d7, a2-a6
.proc TextMode
    moveq #DrawingPort::TEXT_MODE,d0
    bra TextSize::Set
.endproc

;; Sets the text's size: the TextSize trap.
;; In: 4(a7) = the size in points, or 0 for the usual one, a word
;; Out: a7 = after the size
;; Keeps: d1-d7, a2-a6
.proc TextSize
    moveq #DrawingPort::TEXT_SIZE,d0
    Set:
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
    bra DrawText::Return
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
    bra DrawText::Return
.endproc

;; Draws some of a text: the DrawText trap.
;; In: 4(a7) = how many characters, a word, 6(a7) = the first one's place in the text, a word, 8(a7) = the text's
;;   address
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc DrawText
    movea.l [8,a7],a0
    adda.w [6,a7],a0
    move.w [4,a7],-[a7]
    move.l a0,-[a7]
    jsr [CallTextRoutine,pc]
    move.l [a7]+,[a7]
    Return:
    move.l [a7]+,[a7]
    rts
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
    move.l #ONE_BY_ONE,d0
    move.l d0,[WidthCall::NUMERATORS,a6]
    move.l d0,[WidthCall::DENOMINATORS,a6]
    pea [WidthCall::NUMERATORS,a6]
    pea [WidthCall::DENOMINATORS,a6]
    pea [WidthCall::INFO,a6]
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    movea.l [StdTxMeasVector].w,a0
    beq Measure
    movea.l d0,a0
    movea.l [DrawingRoutines::MEASURE,a0],a0
Measure:
    jsr [a0]
    move.w [a7]+,d1

    ; Enlarges the width by what the font doesn't have.
    move.w [WidthCall::NUMERATORS + Point::ACROSS,a6],d0
    move.w [WidthCall::DENOMINATORS + Point::ACROSS,a6],d2
    cmp.w d2,d0
    beq SetWidth
    mulu d0,d1
    divu d2,d1
SetWidth:
    move.w d1,[WidthCall::WIDTH,a6]
Done:
    ; With nothing to measure, the word for the measuring's result and the count stay on the stack until here.
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]

;; Gets a text's width and its font's measures: the StdTxMeas trap. The width is that before the text is enlarged by
;; what the font doesn't have.
;; In: 4(a7) = where to write a <FontInfo>, 8(a7) = where the denominators are, 12(a7) = where the numerators are,
;;   16(a7) = the text's address, 20(a7) = how many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the five, (a7) = the width, a word; the numerators and the denominators are what is left to do
;; Keeps: d3-d7, a2-a6
.proc StdTxMeas
    link a6,#FontCall::LOCALS
    move.l a4,-[a7]
    movea.l [a5],a4
    movea.l [a4],a0
    lea [FontCall::REQUEST,a6],a1
    move.w [DrawingPort::FONT,a0],[a1]+
    move.w [DrawingPort::TEXT_SIZE,a0],[a1]+
    move.b [DrawingPort::STYLE,a0],[a1]+
    st [a1]+ ; the letters' images are needed
    move.w [a0],[a1]+
    movea.l [MeasureCall::NUMERATORS,a6],a0
    move.l [a0],[a1]+
    movea.l [MeasureCall::DENOMINATORS,a6],a0
    move.l [a0],[a1]+
    clr.l -[a7]
    pea [FontCall::REQUEST,a6]
    movea.l [SwapFontRoutine].w,a0
    jsr [a0]
    movea.l [a7]+,a1
    move.l a1,[QuickDrawGlobals::FONT_ANSWER,a4]
    movea.l [MeasureCall::INFO,a6],a0
    clr.l [a0]
    clr.l [FontInfo::WIDEST,a0]
    move.b [FontAnswer::ASCENT,a1],[1,a0]
    move.b [FontAnswer::DESCENT,a1],[3,a0]
    move.b [FontAnswer::WIDEST,a1],[5,a0]
    move.b [FontAnswer::LEADING,a1],d0
    ext.w d0
    move.w d0,[FontInfo::LEADING,a0]
    movea.l [MeasureCall::NUMERATORS,a6],a0
    move.l [FontAnswer::NUMERATORS,a1],[a0]
    movea.l [MeasureCall::DENOMINATORS,a6],a0
    move.l [FontAnswer::DENOMINATORS,a1],[a0]

    ; Adds the characters' widths up.
    movea.l [MeasureCall::TEXT,a6],a0
    movea.l [WidthPtr].w,a1
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    move.w [MeasureCall::COUNT,a6],d2
    bra CountCharacter
    NextCharacter:
    clr.w d0
    move.b [a0]+,d0
    lsl.w #2,d0
    add.l [0,a1,d0.w],d1
    CountCharacter:
    dbf d2,NextCharacter
    move.l d1,[QuickDrawGlobals::TEXT_WIDTH,a4]

    ; The result is without the fraction.
    swap d1
    move.w d1,[MeasureCall::WIDTH,a6]
    movea.l [a7]+,a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #4 * 4 + 2,a7
    jmp [a0]
.endproc

;; Gets the column of each character of a text and of its end: the MeasureText trap.
;; In: 4(a7) = where to write them, words, one more than there are characters, 8(a7) = the text's address, 12(a7) = how
;; many characters, a word, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the three
;; Keeps: d3-d7, a2-a6
.proc MeasureText
    link a6,#FontCall::LOCALS
    .if SE_ROM

    ; Does the port measure text in the usual way?
    movem.l d3-d6/a2-a4,-[a7]
    movea.l [PlacesCall::TEXT,a6],a2
    movea.l [PlacesCall::PLACES,a6],a3
    move.w [PlacesCall::COUNT,a6],d3
    moveq #0,d4
    movea.l [a5],a4
    movea.l [a4],a0
    move.l [DrawingPort::ROUTINES,a0],d0
    beq FromFont
    movea.l d0,a1
    move.l [DrawingRoutines::MEASURE,a1],d0
    cmp.l [StdTxMeasVector].w,d0
    beq FromFont

    ; The port has a measuring routine of its own: measures the text up to each character with it. D4 is how many
    ; characters, D6 the width before, and D5 what to add since a width didn't fit a word.
    moveq #0,d6
    moveq #0,d5
    subq.w #2,a7
    NextLength:
    move.l a2,-[a7]
    clr.w -[a7]
    move.w d4,-[a7]
    jsr [TextWidth,pc]
    move.w [a7],d0
    cmp.w d6,d0
    bge NotSmaller
    add.w d6,d5
    NotSmaller:
    add.w d5,d0
    move.w d0,[a3]+
    move.w [a7],d6
    addq.w #1,d4
    cmp.w d3,d4
    ble NextLength
    addq.w #2,a7
    bra Done
    FromFont:
    .else
    movem.l d3-d4/a2,-[a7]
    movea.l [a5],a0
    movea.l [a0],a0
    .endif
    lea [FontCall::REQUEST,a6],a1
    move.w [DrawingPort::FONT,a0],[a1]+
    move.w [DrawingPort::TEXT_SIZE,a0],[a1]+
    move.b [DrawingPort::STYLE,a0],[a1]+
    st [a1]+ ; the letters' images are needed
    move.w [a0],[a1]+
    move.l #ONE_BY_ONE,[a1]+
    move.l #ONE_BY_ONE,[a1]+
    clr.l -[a7]
    pea [FontCall::REQUEST,a6]
    movea.l [SwapFontRoutine].w,a0
    jsr [a0]
    .if SE_ROM
    movea.l [WidthPtr].w,a1
    NextCharacter:
    swap d4
    move.w d4,[a3]+
    swap d4
    clr.w d0
    move.b [a2]+,d0
    lsl.w #2,d0
    add.l [0,a1,d0.w],d4
    dbf d3,NextCharacter
    .endif
    movea.l [a7]+,a0
    move.w [FontAnswer::NUMERATORS + Point::ACROSS,a0],d3
    move.w [FontAnswer::DENOMINATORS + Point::ACROSS,a0],d4
    .if SE_ROM = 0
    movea.l [PlacesCall::TEXT,a6],a0
    movea.l [WidthPtr].w,a1
    movea.l [PlacesCall::PLACES,a6],a2
    clr.l d1
    move.w [PlacesCall::COUNT,a6],d2
    NextCharacter:
    swap d1
    move.w d1,[a2]+
    swap d1
    clr.w d0
    move.b [a0]+,d0
    lsl.w #2,d0
    add.l [0,a1,d0.w],d1
    dbf d2,NextCharacter
    .endif

    ; Enlarges each across by what the font doesn't have.
    cmp.w d3,d4
    beq Done
    movea.l [PlacesCall::PLACES,a6],a2
    move.w [PlacesCall::COUNT,a6],d2
    NextPlace:
    move.w [a2],d0
    mulu d3,d0
    divu d4,d0
    move.w d0,[a2]+
    dbf d2,NextPlace
    Done:
    .if SE_ROM
    movem.l [a7]+,d3-d6/a2-a4
    .else
    movem.l [a7]+,d3-d4/a2
    .endif
    unlk a6
    movea.l [a7]+,a0
    adda.w #2 * 4 + 2,a7
    jmp [a0]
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
    movea.l [StdTxMeasVector].w,a0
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
    bsr EnlargeDown
    bsr EnlargeDown

    ; The widest letter is enlarged across, and the other three down.
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS + Point::ACROSS,a6],d0
    move.w [FontInfoCall::DENOMINATORS + Point::ACROSS,a6],d1
    lsr.w #1,d1
    ext.l d1
    add.l d1,d0
    divu [FontInfoCall::DENOMINATORS + Point::ACROSS,a6],d0
    move.w d0,[a1]+
    bsr EnlargeDown
    Done:
    unlk a6
    move.l [a7]+,[a7]
    rts
.endproc

;; Enlarges a measure of the font by what the font doesn't have, down, to the nearest number.
;; In: a1 = the measure, a word, a6 = <GetFontInfo>'s frame
;; Out: a1 = after the measure
;; Keeps: d2-d7, a0, a2-a7
.proc EnlargeDown
    move.w [a1],d0
    mulu [FontInfoCall::NUMERATORS,a6],d0
    move.w [FontInfoCall::DENOMINATORS,a6],d1
    lsr.w #1,d1
    ext.l d1
    add.l d1,d0
    divu [FontInfoCall::DENOMINATORS,a6],d0
    move.w d0,[a1]+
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
    move.l a5,[TextFrame::A5,a6]
    movea.l [a5],a4
    movea.l [a4],a3
    move.l [TextCall::NUMERATORS,a6],[TextFrame::GIVEN_NUMERATORS,a6]
    move.l [TextCall::DENOMINATORS,a6],[TextFrame::GIVEN_DENOMINATORS,a6]
    clr.w -[a7]

    ; Has the text measured, which also gets the font.
    move.w [TextCall::COUNT,a6],-[a7]
    ble.w Done
    move.l [TextCall::TEXT,a6],-[a7]
    pea [TextCall::NUMERATORS,a6]
    pea [TextCall::DENOMINATORS,a6]
    pea [TextFrame::INFO,a6]
    movea.l [StdTxMeasVector].w,a0
    jsr [a0]
    move.w [a7]+,d1
    movea.l [QuickDrawGlobals::FONT_ANSWER,a4],a4
    movea.l [FontAnswer::FONT,a4],a2
    movea.l [a2],a2

    ; All of a letter's lines are drawn, unless the font has the table of their heights.
    move.w [FontRecord::HEIGHT,a2],[TextFrame::LETTER_TOP,a6]
    btst #0,[1,a2]
    sne [TextFrame::USES_HEIGHTS,a6]

    ; The rectangle around the text. In the modes <Mode::OR>, <Mode::XOR> and <Mode::CLEAR> it has room at the right for
    ; the style.
    move.l [DrawingPort::PEN,a3],d2
    move.l d2,[TextFrame::PEN,a6]
    move.w d2,[TextFrame::BOX + Rectangle::LEFT,a6]
    add.w d1,d2
    moveq #7,d0
    and.w [DrawingPort::TEXT_MODE,a3],d0
    beq MarginDone
    cmpi.w #Mode::CLEAR,d0
    bgt MarginDone
    addi.w #TEXT_MARGIN,d2
    MarginDone:
    move.w d2,[TextFrame::BOX + Rectangle::RIGHT,a6]
    swap d2
    sub.w [FontRecord::ASCENT,a2],d2
    move.w d2,[TextFrame::BOX,a6]
    add.w [FontRecord::HEIGHT,a2],d2
    move.w d2,[TextFrame::BOX + Rectangle::BOTTOM,a6]
    move.l [TextFrame::BOX,a6],[TextFrame::ENLARGED_BOX,a6]
    move.l [TextFrame::BOX + Rectangle::BOTTOM,a6],[TextFrame::ENLARGED_BOX + Rectangle::BOTTOM,a6]

    ; To enlarge the text, finds where the rectangle goes when the denominators, from the pen on, go to the numerators.
    move.l [TextCall::NUMERATORS,a6],d0
    cmp.l [TextCall::DENOMINATORS,a6],d0
    sne [TextFrame::ENLARGED,a6]
    beq MovePen
    mulu d0,d1
    divu [TextCall::DENOMINATORS + Point::ACROSS,a6],d1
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

    ; The pen goes after the text.
    MovePen:
    add.w d1,[DrawingPort::PEN + Point::ACROSS,a3]
    tst.w [DrawingPort::PEN_VISIBLE,a3]
    blt.w Done

    ; What can be seen: the rectangle in the image, the visible region's and the clipping region's.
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

    ; Text that only blackens can go on the screen at once: plain, not enlarged, black on white, with a clipping region
    ; that is a rectangle, and where what is seen of the visible region is one.
    lea [FontRecord::IMAGE,a2],a0
    move.l a0,[TextFrame::FONT_IMAGE,a6]
    move.w [FontRecord::ROW_WORDS,a2],d1
    add.w d1,d1
    move.w d1,[TextFrame::FONT_ROW_BYTES,a6]
    move.w [FontRecord::HEIGHT,a2],[TextFrame::LINES,a6]
    tst.w [FontAnswer::BOLD,a4] ; bold or leaning
    bne.w UseBuffer
    cmpi.w #Mode::OR,[DrawingPort::TEXT_MODE,a3]
    bne.w UseBuffer
    tst.w [FontAnswer::UNDERLINE,a4] ; underlined, outlined or shadowed
    bne.w UseBuffer
    tst.b [TextFrame::ENLARGED,a6]
    bne.w UseBuffer
    move.w [DrawingPort::COLOR_PLANE,a3],d1
    bmi ColorsDone
    move.l [DrawingPort::BACK_COLOR,a3],d0
    not.l d0
    and.l [DrawingPort::FORE_COLOR,a3],d0
    btst d1,d0 ; black must be a set bit of the port's plane, and white a clear one
    beq.w UseBuffer
    ColorsDone:
    movea.l [DrawingPort::CLIP,a3],a0
    movea.l [a0],a0
    moveq #RECTANGLE_REGION_BYTES,d0
    cmp.w [a0],d0
    bne UseBuffer
    movea.l [DrawingPort::VISIBLE,a3],a1
    movea.l [a1],a0
    cmp.w [a0],d0
    beq DrawAtOnce
    move.l a1,-[a7]
    pea [TextFrame::SEEN,a6]
    jsr [TrimRectangle,pc]
    blt.w Done
    bgt UseBuffer
    DrawAtOnce:
    st [TextFrame::DIRECT,a6]

    ; Only the lines that can be seen.
    move.w [TextFrame::SEEN,a6],d0
    move.w [TextFrame::SEEN + Rectangle::BOTTOM,a6],d1
    sub.w [TextFrame::BOX,a6],d0
    bne CutLines
    cmp.w [TextFrame::BOX + Rectangle::BOTTOM,a6],d1
    beq LinesDone
    CutLines:
    clr.b [TextFrame::USES_HEIGHTS,a6]
    move.b d0,[TextFrame::LETTER_TOP,a6]
    sub.w [TextFrame::SEEN,a6],d1
    move.b d1,[TextFrame::LETTER_LINES,a6]

    ; The image is the port's, from the line the text starts on.
    LinesDone:
    move.w [TextFrame::BOX,a6],d0
    sub.w [DrawingPort::BITS + BitMap::BOUNDS,a3],d0
    muls [DrawingPort::BITS + BitMap::ROW_BYTES,a3],d0
    add.l [DrawingPort::BITS,a3],d0
    move.l d0,[TextFrame::IMAGE,a6]
    move.w [DrawingPort::BITS + BitMap::ROW_BYTES,a3],[TextFrame::ROW_BYTES,a6]
    move.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],[TextFrame::IMAGE_LEFT,a6]
    pea [TextFrame::SEEN,a6]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    jsr [ShieldCursorTrap,pc]
    bra.w FindTables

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

    ; D2 is what it needs, in longs: one image, or two and four lines more with a shadow.
    move.l d3,d2
    tst.b [FontAnswer::SHADOW,a4]
    beq.w ShadowDone
    add.l d2,d2
    ext.l d1
    add.l d1,d2
    ShadowDone:
    lsl.l #2,d2
    addi.l #TEXT_STACK_LEFT,d2
    move.l a7,d0
    sub.l [HeapEnd].w,d0
    cmp.l d0,d2
    ble MakeBuffer

    ; Not enough memory: draws the first half and the second one by themselves, and nothing if this is one letter.
    move.l [TextFrame::PEN,a6],[DrawingPort::PEN,a3]
    move.w [TextCall::COUNT,a6],d7
    lsr.w #1,d7
    beq.w Done
    move.w d7,-[a7]
    move.l [TextCall::TEXT,a6],-[a7]
    move.l [TextFrame::GIVEN_NUMERATORS,a6],-[a7]
    move.l [TextFrame::GIVEN_DENOMINATORS,a6],-[a7]
    jsr [DrawTextRun,pc]
    move.w [TextCall::COUNT,a6],d0
    sub.w d7,d0
    move.w d0,-[a7]
    movea.l [TextCall::TEXT,a6],a0
    adda.w d7,a0
    move.l a0,-[a7]
    move.l [TextFrame::GIVEN_NUMERATORS,a6],-[a7]
    move.l [TextFrame::GIVEN_DENOMINATORS,a6],-[a7]
    jsr [DrawTextRun,pc]
    bra.w Done
    MakeBuffer:
    subq.w #1,d3
    clr.l -[a7]
    move.l a7,[TextFrame::BUFFER_END,a6]
    NextLong:
    clr.l -[a7]
    dbf d3,NextLong
    move.l a7,[TextFrame::IMAGE,a6]
    clr.l -[a7] ; the image is read by longs, which can start before it

    ; The font's tables follow its image.
    FindTables:
    lea [FontRecord::IMAGE,a2],a0
    move.w [FontRecord::HEIGHT,a2],d0
    mulu [TextFrame::FONT_ROW_BYTES,a6],d0
    adda.l d0,a0
    move.l a0,[TextFrame::COLUMNS,a6]
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.w [FontRecord::WIDTHS,a2],d0
    add.l d0,d0
    lea [FontRecord::WIDTHS,a2,d0.l],a1
    move.l a1,[TextFrame::WIDTHS,a6]
    move.w [FontRecord::LAST,a2],d0
    move.w [FontRecord::FIRST,a2],d1
    move.w d1,[TextFrame::FIRST,a6]
    sub.w d1,d0
    move.w d0,[TextFrame::LAST,a6]
    addq.w #3,d0
    add.w d0,d0
    btst #1,[FontRecord::TYPE + 1,a2]
    beq WidthsDone
    add.w d0,d0
    WidthsDone:
    lea [0,a1,d0.w],a0
    move.l a0,[TextFrame::HEIGHTS,a6]
    movea.l [WidthPtr].w,a0
    move.l [' ' * 4,a0],[TextFrame::SPACE_WIDTH,a6]

    ; The first letter's column in the image, with a half to round it, and where the part that can be seen is.
    move.w [TextFrame::IMAGE_LEFT,a6],d1
    move.w [TextFrame::PEN + Point::ACROSS,a6],d0
    add.w [FontRecord::KERN,a2],d0
    sub.w d1,d0
    move.w d0,[TextFrame::COLUMN,a6]
    move.w #$8000,[TextFrame::COLUMN + 2,a6]
    sub.w d1,[TextFrame::SEEN + Rectangle::LEFT,a6]
    sub.w d1,[TextFrame::SEEN + Rectangle::RIGHT,a6]
    movea.l [TextCall::TEXT,a6],a1
    bra NextCharacter
    Space:
    move.l [TextFrame::SPACE_WIDTH,a6],d1
    add.l d1,[TextFrame::COLUMN,a6]
    CountCharacter:
    subq.w #1,[TextCall::COUNT,a6]
    ble.w LettersDone
    NextCharacter:
    clr.w d0
    move.b [a1]+,d0
    cmpi.b #' ',d0
    beq Space

    ; D4 is its width. A character that the font doesn't have shows the one after the last.
    movea.l [WidthPtr].w,a0
    move.w d0,d4
    lsl.w #2,d4
    move.l [0,a0,d4.w],d4
    sub.w [TextFrame::FIRST,a6],d0
    cmp.w [TextFrame::LAST,a6],d0
    bls InFont
    NotInFont:
    move.w [TextFrame::LAST,a6],d0
    addq.w #1,d0
    add.w d0,d0
    movea.l [TextFrame::WIDTHS,a6],a0
    move.w [0,a0,d0.w],d3
    bpl HasLetter

    ; A font that doesn't have that one either: goes on without counting the character, a mistake.
    bra NextCharacter
    InFont:
    add.w d0,d0
    movea.l [TextFrame::WIDTHS,a6],a0
    move.w [0,a0,d0.w],d3
    bmi NotInFont

    ; The letter's columns in the image, D3 to before D2, and D1 is its first column in the font's image.
    HasLetter:
    lsr.w #8,d3
    add.w [TextFrame::COLUMN,a6],d3
    add.l d4,[TextFrame::COLUMN,a6]
    movea.l [TextFrame::COLUMNS,a6],a0
    move.w [0,a0,d0.w],d1
    move.w [2,a0,d0.w],d2
    sub.w d1,d2
    ble CountCharacter
    add.w d3,d2
    tst.b [TextFrame::USES_HEIGHTS,a6]
    beq HeightsDone
    movea.l [TextFrame::HEIGHTS,a6],a0
    move.w [0,a0,d0.w],[TextFrame::LETTER_TOP,a6]

    ; On the screen, leaves out what can't be seen.
    HeightsDone:
    tst.b [TextFrame::DIRECT,a6]
    beq Clipped
    cmp.w [TextFrame::SEEN + Rectangle::LEFT,a6],d3
    bge CheckRight
    cmp.w [TextFrame::SEEN + Rectangle::LEFT,a6],d2
    ble.w CountCharacter
    move.w [TextFrame::SEEN + Rectangle::LEFT,a6],d0
    sub.w d3,d0
    add.w d0,d1
    add.w d0,d3
    cmp.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d2
    ble Clipped
    bra CutRight
    CheckRight:
    cmp.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d2
    ble Clipped
    cmp.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d3
    bge.w LettersDone
    CutRight:
    move.w [TextFrame::SEEN + Rectangle::RIGHT,a6],d2

    ; D5 is how far to turn the font's longs to the right, and A4 is the first of them, which can be the word before the
    ; letter's.
    Clipped:
    move.w d3,d5
    sub.w d1,d5
    moveq #$0F,d0
    and.w d0,d5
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
    asr.w #4,d1
    adda.w d1,a5
    adda.w d1,a5
    lea [BitsBefore,pc],a0
    and.w d0,d3
    add.w d3,d3
    move.w [0,a0,d3.w],d3
    not.w d3
    move.w d2,d6
    and.w d0,d2
    add.w d2,d2
    move.w [0,a0,d2.w],d4
    movea.w [TextFrame::FONT_ROW_BYTES,a6],a2
    movea.w [TextFrame::ROW_BYTES,a6],a3

    ; D7 counts the lines.
    move.w #$00FF,d7
    add.b [TextFrame::LETTER_LINES,a6],d7
    bmi.w CountCharacter
    clr.w d0
    move.b [TextFrame::LETTER_TOP,a6],d0
    move.w a2,d2
    mulu d0,d2
    adda.l d2,a4
    move.w a3,d2
    mulu d0,d2
    adda.l d2,a5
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
    subq.w #1,[TextCall::COUNT,a6]
    bgt.w NextCharacter
    bra.w LettersDone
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
    subq.w #1,[TextCall::COUNT,a6]
    bgt.w NextCharacter
    bra.w LettersDone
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
    subq.w #1,[TextCall::COUNT,a6]
    bgt.w NextCharacter
    LettersDone:
    movea.l [TextFrame::A5,a6],a5
    tst.b [TextFrame::DIRECT,a6]
    beq Style
    jsr [ShowCursorTrap,pc]
    bra.w Done

    ; The letters are in the buffer. D7 is the column after them.
    Style:
    movea.l [a5],a0
    movea.l [a0],a3
    movea.l [QuickDrawGlobals::FONT_ANSWER,a0],a4
    movea.l [FontAnswer::FONT,a4],a2
    movea.l [a2],a2
    move.w [TextFrame::COLUMN,a6],d7
    sub.w [FontRecord::KERN,a2],d7

    ; Bold: blackens the point to the right of each black one, as often as the font says.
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
    bra CountLeaning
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
    CountLeaning:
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
    sub.w d7,d0
    subq.w #1,d0
    lsr.w #4,d0
    bra CountClear
    ClearWord:
    clr.w -[a0]
    CountClear:
    dbf d0,ClearWord
    add.w [TextFrame::IMAGE_LEFT,a6],d7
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
    lea [TextFrame::ENLARGED_SHADOW_BOX,a6],a0
    subq.w #1,[a0]+
    subq.w #1,[a0]+
    subq.w #1,[a0]+
    subq.w #1,[a0]+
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
    moveq #7,d0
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
    move.w [DrawingPort::TEXT_MODE,a3],-[a7]
    tst.b [FontAnswer::SHADOW,a4]
    beq HasMode
    move.w #Mode::XOR,[a7]
    HasMode:
    andi.w #7,[a7]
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
