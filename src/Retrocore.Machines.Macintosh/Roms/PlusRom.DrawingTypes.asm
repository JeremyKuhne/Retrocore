; retrocore: style=strict
;; QuickDraw's and the Font Manager's records in the Macintosh Plus's ROM
;;
;; The layouts are those of *Inside Macintosh*, Volume III (INSIDEMAC3) and, for fonts' families and widths, Volume IV
;; (INSIDEMAC4). A point and a rectangle have what is down before what is across. The 64K ROM's source uses this file
;; too.

;; A point: two words.
.enum Point
    ;; The line.
    DOWN = 0
    ;; The column.
    ACROSS = 2
.endenum

;; The bytes of a <Point>.
POINT_BYTES = 4

;; A rectangle, four words: the lines from TOP to before BOTTOM, and the columns from LEFT to before RIGHT.
.enum Rectangle
    ;; Its first line.
    ;; Also: top (INSIDEMAC3)
    TOP = 0
    ;; Its first column.
    ;; Also: left (INSIDEMAC3)
    LEFT = 2
    ;; The line after its last.
    ;; Also: bottom (INSIDEMAC3)
    BOTTOM = 4
    ;; The column after its last.
    ;; Also: right (INSIDEMAC3)
    RIGHT = 6
.endenum

;; An image, and which of a drawing's points it holds.
.enum BitMap
    ;; Its first byte.
    ;; Also: baseAddr (INSIDEMAC3)
    ADDRESS = 0
    ;; The bytes of a line, an even number: a word.
    ;; Also: rowBytes (INSIDEMAC3)
    ROW_BYTES = 4
    ;; Its rectangle. The image's first bit is the top left point.
    ;; Also: bounds (INSIDEMAC3)
    BOUNDS = 6
.endenum

;; The bytes of a <BitMap>.
;; Also: bitMapRec (INSIDEMAC3)
BIT_MAP_BYTES = 14

;; A region: any set of points. One that is a rectangle has only these 10 bytes. The data after them is, for each line
;; where the region changes, that line, the columns where it changes there, in pairs, and <REGION_END>. The last line is
;; <REGION_END> itself.
.enum Region
    ;; Its size in bytes, with this word.
    ;; Also: rgnSize (INSIDEMAC3)
    BYTES = 0
    ;; The smallest rectangle around it.
    ;; Also: rgnBBox (INSIDEMAC3)
    BOX = 2
    ;; Where it changes, if it isn't a rectangle.
    ;; Also: rgnData (INSIDEMAC3)
    DATA = 10
.endenum

;; The bytes of a <Region> that is a rectangle.
RECTANGLE_REGION_BYTES = 10

;; What ends a line of a <Region>, and the whole: more than any line and column.
REGION_END = $7FFF

;; A polygon, or lines that are kept to become a region.
.enum Polygon
    ;; Its size in bytes, with this word.
    ;; Also: polySize (INSIDEMAC3)
    BYTES = 0
    ;; The smallest rectangle around its points.
    ;; Also: polyBBox (INSIDEMAC3)
    BOX = 2
    ;; Its points.
    ;; Also: polyPoints (INSIDEMAC3)
    POINTS = 10
.endenum

;; A picture: drawing calls that are kept to be done again.
.enum Picture
    ;; Its size in bytes, with this word.
    ;; Also: picSize (INSIDEMAC3)
    BYTES = 0
    ;; The rectangle that it was drawn for.
    ;; Also: picFrame (INSIDEMAC3)
    FRAME = 2
    ;; The calls, each a byte that says which and what it needs.
    ;; Also: picData (INSIDEMAC3)
    DATA = 10
.endenum

;; A drawing port: where drawing goes, and how it is done.
.enum DrawingPort
    ;; What the port's device tells the Font Manager: a word.
    ;; Also: device (INSIDEMAC3)
    DEVICE = 0
    ;; Its image, a <BitMap>.
    ;; Also: portBits (INSIDEMAC3)
    BITS = 2
    ;; The part of the image that is drawn in.
    ;; Also: portRect (INSIDEMAC3)
    RECTANGLE = 16
    ;; A handle to the region of it that can be seen, which the Window Manager keeps.
    ;; Also: visRgn (INSIDEMAC3)
    VISIBLE = 24
    ;; A handle to the region that the program wants its drawing kept in.
    ;; Also: clipRgn (INSIDEMAC3)
    CLIP = 28
    ;; The pattern that erasing draws.
    ;; Also: bkPat (INSIDEMAC3)
    BACK_PATTERN = 32
    ;; The pattern of the last filling.
    ;; Also: fillPat (INSIDEMAC3)
    FILL_PATTERN = 40
    ;; Where the pen is.
    ;; Also: pnLoc (INSIDEMAC3)
    PEN = 48
    ;; Its height and its width.
    ;; Also: pnSize (INSIDEMAC3)
    PEN_SIZE = 52
    ;; How it changes the image, one of <Mode>'s for patterns: a word.
    ;; Also: pnMode (INSIDEMAC3)
    PEN_MODE = 56
    ;; Its pattern.
    ;; Also: pnPat (INSIDEMAC3)
    PEN_PATTERN = 58
    ;; It draws while this isn't negative: a word.
    ;; Also: pnVis (INSIDEMAC3)
    PEN_VISIBLE = 66
    ;; The font's number: a word.
    ;; Also: txFont (INSIDEMAC3)
    FONT = 68
    ;; The text's style, <TextStyle>'s bits: a byte.
    ;; Also: txFace (INSIDEMAC3)
    STYLE = 70
    ;; How text changes the image: a word.
    ;; Also: txMode (INSIDEMAC3)
    TEXT_MODE = 72
    ;; The text's size in points, or 0 for the usual one: a word.
    ;; Also: txSize (INSIDEMAC3)
    TEXT_SIZE = 74
    ;; What each space is wider, a fixed-point number.
    ;; Also: spExtra (INSIDEMAC3)
    SPACE_EXTRA = 76
    ;; The color of what is drawn: a bit for each of a device's planes.
    ;; Also: fgColor (INSIDEMAC3)
    FORE_COLOR = 80
    ;; The color that is under it.
    ;; Also: bkColor (INSIDEMAC3)
    BACK_COLOR = 84
    ;; Which plane the image is, the number of the colors' bit, or negative to leave colors alone: a word.
    ;; Also: colrBit (INSIDEMAC3)
    COLOR_PLANE = 88
    ;; 2 to draw each of a pattern's points as four, or -2 for one black point in four, which a printer's driver sets: a
    ;; word.
    ;; Also: patStretch (INSIDEMAC3)
    PATTERN_STRETCH = 90
    ;; A handle to a <PictureSave> while a picture is kept, or 0.
    ;; Also: picSave (INSIDEMAC3)
    PICTURE = 92
    ;; Not 0 while the lines and frames that are drawn go to a new region.
    ;; Also: rgnSave (INSIDEMAC3)
    REGION = 96
    ;; Not 0 while the lines that are drawn go to a new polygon.
    ;; Also: polySave (INSIDEMAC3)
    POLYGON = 100
    ;; The program's own <DrawingRoutines>, or 0 for QuickDraw's.
    ;; Also: grafProcs (INSIDEMAC3)
    ROUTINES = 104
.endenum

;; The bytes of a <DrawingPort>.
DRAWING_PORT_BYTES = 108

;; The routines that all drawing ends at: a table of addresses, which a program can have for its own port. <SetStdProcs>
;; writes QuickDraw's.
.enum DrawingRoutines
    ;; Draws text.
    ;; Also: textProc (INSIDEMAC3)
    TEXT = 0
    ;; Draws a line.
    ;; Also: lineProc (INSIDEMAC3)
    LINE = 4
    ;; Draws a rectangle.
    ;; Also: rectProc (INSIDEMAC3)
    RECTANGLE = 8
    ;; Draws a rectangle with round corners.
    ;; Also: rRectProc (INSIDEMAC3)
    ROUND_RECTANGLE = 12
    ;; Draws an oval.
    ;; Also: ovalProc (INSIDEMAC3)
    OVAL = 16
    ;; Draws an arc or a wedge.
    ;; Also: arcProc (INSIDEMAC3)
    ARC = 20
    ;; Draws a polygon.
    ;; Also: polyProc (INSIDEMAC3)
    POLYGON = 24
    ;; Draws a region.
    ;; Also: rgnProc (INSIDEMAC3)
    REGION = 28
    ;; Copies an image.
    ;; Also: bitsProc (INSIDEMAC3)
    IMAGE = 32
    ;; Takes a picture's comment.
    ;; Also: commentProc (INSIDEMAC3)
    COMMENT = 36
    ;; Measures text.
    ;; Also: txMeasProc (INSIDEMAC3)
    MEASURE = 40
    ;; Gets a picture's data.
    ;; Also: getPicProc (INSIDEMAC3)
    GET_PICTURE = 44
    ;; Keeps a picture's data.
    ;; Also: putPicProc (INSIDEMAC3)
    PUT_PICTURE = 48
.endenum

;; What to do with a shape.
.enum Verb
    ;; Draws around its inside with the pen.
    ;; Also: frame (INSIDEMAC3)
    FRAME = 0
    ;; Fills it with the pen's pattern and mode.
    ;; Also: paint (INSIDEMAC3)
    PAINT = 1
    ;; Fills it with the background's pattern.
    ;; Also: erase (INSIDEMAC3)
    ERASE = 2
    ;; Inverts it.
    ;; Also: invert (INSIDEMAC3)
    INVERT = 3
    ;; Fills it with the port's pattern for filling.
    ;; Also: fill (INSIDEMAC3)
    FILL = 4
.endenum

;; How drawing changes an image. The numbers from 0 are for images and text, and those with <Mode::PATTERN> are for
;; patterns; the ones with <Mode::NOT> invert what is drawn first.
.enum Mode
    ;; Replaces what is there.
    COPY = 0
    ;; Blackens where the drawing is black.
    OR = 1
    ;; Inverts where the drawing is black.
    XOR = 2
    ;; Whitens where the drawing is black.
    CLEAR = 3
    ;; Inverts the drawing.
    NOT = 4
    ;; The drawing is a pattern.
    PATTERN = 8
.endenum

;; The bits of a text's style.
.enum TextStyle
    ;; Bold.
    ;; Also: boldBit (INSIDEMAC3)
    BOLD = 0
    ;; Leaning.
    ;; Also: italicBit (INSIDEMAC3)
    ITALIC = 1
    ;; Underlined.
    ;; Also: ulineBit (INSIDEMAC3)
    UNDERLINE = 2
    ;; Only the outline of the letters.
    ;; Also: outlineBit (INSIDEMAC3)
    OUTLINE = 3
    ;; The outline, with a shadow.
    ;; Also: shadowBit (INSIDEMAC3)
    SHADOW = 4
    ;; Closer together.
    ;; Also: condenseBit (INSIDEMAC3)
    CONDENSE = 5
    ;; Farther apart.
    ;; Also: extendBit (INSIDEMAC3)
    EXTEND = 6
.endenum

;; What QuickDraw asks <FMSwapFont> for.
.enum FontRequest
    ;; The font's number: a word.
    ;; Also: fmInFamily (INSIDEMAC3)
    FAMILY = 0
    ;; The size in points, or 0 for the usual one: a word.
    ;; Also: fmInSize (INSIDEMAC3)
    SIZE = 2
    ;; The style, <TextStyle>'s bits: a byte.
    ;; Also: fmInFace (INSIDEMAC3)
    STYLE = 4
    ;; Not 0 if the letters' images are needed, and not only their widths: a byte.
    ;; Also: fmInNeedBits (INSIDEMAC3)
    DRAWING = 5
    ;; <DrawingPort::DEVICE>.
    ;; Also: fmInDevice (INSIDEMAC3)
    DEVICE = 6
    ;; What to enlarge the text by, down and across.
    ;; Also: fmInNumer (INSIDEMAC3)
    NUMERATORS = 8
    ;; What to divide that by.
    ;; Also: fmInDenom (INSIDEMAC3)
    DENOMINATORS = 12
.endenum

;; The bytes of a <FontRequest>.
FONT_REQUEST_BYTES = 16

;; What <FMSwapFont> gives: the font, and what QuickDraw has to do to it.
.enum FontAnswer
    ;; A handle to the <FontRecord>.
    ;; Also: fmOutFontH (INSIDEMAC3)
    FONT = 2
    ;; How often to smear the letters to the right: a byte.
    ;; Also: fmOutBold (INSIDEMAC3)
    BOLD = 6
    ;; How much to lean the letters, in sixteenths of a point for each line: a byte.
    ;; Also: fmOutItalic (INSIDEMAC3)
    ITALIC = 7
    ;; How far under the text its line should be, a byte that QuickDraw doesn't use.
    ;; Also: fmOutUlOffset (INSIDEMAC3)
    UNDERLINE_OFFSET = 8
    ;; How wide the gap around a letter that goes below the line should be, a byte that QuickDraw doesn't use.
    ;; Also: fmOutUlShadow (INSIDEMAC3)
    UNDERLINE_SHADOW = 9
    ;; Not 0 to underline: a byte.
    ;; Also: fmOutUlThick (INSIDEMAC3)
    UNDERLINE = 10
    ;; How wide the shadow is, 1 for an outline alone, or 0 for neither: a byte.
    ;; Also: fmOutShadow (INSIDEMAC3)
    SHADOW = 11
    ;; What the style makes each letter wider, a signed byte.
    ;; Also: fmOutExtra (INSIDEMAC3)
    EXTRA = 12
    ;; How far the font goes over the line that it is on: a byte.
    ;; Also: fmOutAscent (INSIDEMAC3)
    ASCENT = 13
    ;; How far it goes under it: a byte.
    ;; Also: fmOutDescent (INSIDEMAC3)
    DESCENT = 14
    ;; The widest letter's width: a byte.
    ;; Also: fmOutWidMax (INSIDEMAC3)
    WIDEST = 15
    ;; The space from one line of text to the next, a signed byte.
    ;; Also: fmOutLeading (INSIDEMAC3)
    LEADING = 16
    ;; For <FMSwapFont>, what of the style the font doesn't have, so that QuickDraw has to make it: a byte.
    STYLE_LEFT = 17
    ;; What QuickDraw still has to enlarge the letters by.
    ;; Also: fmOutNumer (INSIDEMAC3)
    NUMERATORS = 18
    ;; What to divide that by.
    ;; Also: fmOutDenom (INSIDEMAC3)
    DENOMINATORS = 22
.endenum

;; A font: the letters' images side by side in one image, and where each one is.
.enum FontRecord
    ;; What it has: a word. Bit 0 is for the table of the letters' heights and bit 1 for the one of their exact widths.
    ;; Also: fFontType (INSIDEMAC4)
    TYPE = 0
    ;; Its first character: a word.
    ;; Also: fFirstChar (INSIDEMAC4)
    FIRST = 2
    ;; Its last character: a word.
    ;; Also: fLastChar (INSIDEMAC4)
    LAST = 4
    ;; The widest letter's width: a word.
    ;; Also: fWidMax (INSIDEMAC4)
    WIDEST = 6
    ;; How far a letter can start to the left of the pen, a negative word or 0.
    ;; Also: fKernMax (INSIDEMAC4)
    KERN = 8
    ;; The descent, negated.
    ;; Also: fNDescent (INSIDEMAC4)
    DESCENT_NEGATIVE = 10
    ;; The width of the rectangle around all letters: a word.
    ;; Also: fFRectWidth (INSIDEMAC4)
    BOX_WIDTH = 12
    ;; The lines of the image: a word.
    ;; Also: fFRectHeight (INSIDEMAC4)
    HEIGHT = 14
    ;; How far the table of the letters' offsets and widths is from here, in words: a word.
    ;; Also: fOWTLoc (INSIDEMAC4)
    WIDTHS = 16
    ;; How far the font goes over the line that it is on: a word.
    ;; Also: fAscent (INSIDEMAC4)
    ASCENT = 18
    ;; How far it goes under it: a word.
    ;; Also: fDescent (INSIDEMAC4)
    DESCENT = 20
    ;; The space from one line of text to the next: a word.
    ;; Also: fLeading (INSIDEMAC4)
    LEADING = 22
    ;; The words of a line of the image: a word.
    ;; Also: fRowWords (INSIDEMAC4)
    ROW_WORDS = 24
    ;; The image, and after it, for each character, the word with the column that it starts at.
    IMAGE = 26
.endenum

;; A font family: which fonts it has, and their exact widths.
.enum FontFamily
    ;; What it wants: a word.
    ;; Also: fondFlags (INSIDEMAC4)
    FLAGS = 0
    ;; Its number: a word.
    ;; Also: fondFamID (INSIDEMAC4)
    FAMILY = 2
    ;; Its first character: a word.
    ;; Also: fondFirst (INSIDEMAC4)
    FIRST = 4
    ;; Its last character: a word.
    ;; Also: fondLast (INSIDEMAC4)
    LAST = 6
    ;; The most that it goes over the line at a size of 1, a fixed-point word with 12 bits of fraction, as the next
    ;; three.
    ;; Also: fondAscent (INSIDEMAC4)
    ASCENT = 8
    ;; The most that it goes under the line, negative.
    ;; Also: fondDescent (INSIDEMAC4)
    DESCENT = 10
    ;; The space from one line of text to the next.
    ;; Also: fondLeading (INSIDEMAC4)
    LEADING = 12
    ;; The widest letter's width.
    ;; Also: fondWidMax (INSIDEMAC4)
    WIDEST = 14
    ;; How far the table of widths is from the start, or 0: a long.
    ;; Also: fondWTabOff (INSIDEMAC4)
    WIDTHS = 16
    ;; How far the table that maps styles is from the start: a long.
    ;; Also: fondStylOff (INSIDEMAC4)
    STYLES = 24
    ;; What each style makes letters wider at a size of 1: nine words, from plain text's on.
    ;; Also: fondProperty (INSIDEMAC4)
    EXTRAS = 28
    ;; How many fonts there are, less 1, and for each its size, its style and its resource's number: words.
    ;; Also: fondAssoc (INSIDEMAC4)
    FONTS = 52
.endenum

;; A font of a <FontFamily>.
.enum FamilyFont
    ;; Its size: a word.
    SIZE = 0
    ;; Its style, <TextStyle>'s bits: a word.
    STYLE = 2
    ;; Its resource's number: a word.
    RESOURCE = 4
.endenum

;; The bytes of a <FamilyFont>.
FAMILY_FONT_BYTES = 6

;; What a device's driver says of it for its fonts: the font characterization table.
.enum FontDevice
    ;; How many points there are to an inch, down: a word.
    DOTS_DOWN = 0
    ;; The same across: a word.
    DOTS_ACROSS = 2
    ;; For each bit of <TextStyle>, three bytes: which byte of <FontAnswer>, from <FontAnswer::BOLD> on, the style adds
    ;; to, how much, and how much wider it makes each letter.
    STYLES = 4
    ;; What underlining sets <FontAnswer::UNDERLINE_OFFSET> to, and the two bytes after it: three bytes.
    UNDERLINE = 25
.endenum

;; The bytes of a <FontDevice>.
FONT_DEVICE_BYTES = 28

;; The characters' widths in the font in use, and what they were worked out for.
.enum WidthTable
    ;; The 256 widths, fixed-point numbers.
    ;; Also: widTabData (INSIDEMAC4)
    WIDTHS = 0
    ;; A handle to the <FontRecord>.
    ;; Also: widTabFont (INSIDEMAC4)
    FONT = 1024
    ;; <DrawingPort::SPACE_EXTRA>.
    ;; Also: widthSExtra (INSIDEMAC4)
    SPACE_EXTRA = 1028
    ;; What the style makes each letter wider, a fixed-point number.
    ;; Also: widthStyle (INSIDEMAC4)
    STYLE_EXTRA = 1032
    ;; <FontRequest::FAMILY>.
    ;; Also: widthFID (INSIDEMAC4)
    FAMILY = 1036
    ;; <FontRequest::SIZE>.
    ;; Also: widthFSize (INSIDEMAC4)
    SIZE = 1038
    ;; <FontRequest::STYLE>, and <FontRequest::DRAWING> after it.
    ;; Also: widthFace (INSIDEMAC4)
    STYLE = 1040
    ;; <FontRequest::DEVICE>.
    ;; Also: widthDevice (INSIDEMAC4)
    DEVICE = 1042
    ;; <FontRequest::NUMERATORS>.
    ;; Also: inNumer (INSIDEMAC4)
    NUMERATORS = 1044
    ;; <FontRequest::DENOMINATORS>.
    ;; Also: inDenom (INSIDEMAC4)
    DENOMINATORS = 1048
    ;; The number of the family that was found: a word.
    ;; Also: widthAFID (INSIDEMAC4)
    FAMILY_FOUND = 1052
    ;; A handle to the <FontFamily>, or 0.
    ;; Also: widthFHand (INSIDEMAC4)
    FAMILY_HANDLE = 1054
    ;; Not 0 if the widths are fractional, the family's or the font's: a byte.
    ;; Also: widthUsedFam (INSIDEMAC4)
    FAMILY_WIDTHS = 1058
    ;; What the font that was found doesn't have of the style: a byte.
    ;; Also: widthAFace (INSIDEMAC4)
    STYLE_FOUND = 1059
    ;; What to enlarge the letters by, down, a fixed-point word with 8 bits of fraction.
    ;; Also: widthVOutput (INSIDEMAC4)
    DOWN_SCALE = 1060
    ;; The same across.
    ;; Also: widthHOutput (INSIDEMAC4)
    ACROSS_SCALE = 1062
    ;; What is still missing of the scale down, from 1 to 2, while <FScaleDisable> isn't 0, a fixed-point word with 8
    ;; bits of fraction.
    ;; Also: widthVFactor (INSIDEMAC4)
    DOWN_FACTOR = 1064
    ;; The same across, which the widths are enlarged by.
    ;; Also: widthHFactor (INSIDEMAC4)
    ACROSS_FACTOR = 1066
    ;; The size of the font that was found, a word. Without a family, it has the font's number times 128 in it too.
    ;; Also: widthASize (INSIDEMAC4)
    SIZE_FOUND = 1068
    ;; The table's size in bytes: a word.
    ;; Also: widTabSize (INSIDEMAC4)
    BYTES = 1070
.endenum

;; QuickDraw's variables, which the program has in its own memory, as offsets from the current port, the highest one. A5
;; points to the address of that one. <InitGraf> sets them up.
.enum QuickDrawGlobals
    ;; The white pattern.
    ;; Also: white (INSIDEMAC3)
    WHITE = -8
    ;; The black pattern.
    ;; Also: black (INSIDEMAC3)
    BLACK = -16
    ;; The gray pattern.
    ;; Also: gray (INSIDEMAC3)
    GRAY = -24
    ;; The light gray pattern.
    ;; Also: ltGray (INSIDEMAC3)
    LIGHT_GRAY = -32
    ;; The dark gray pattern.
    ;; Also: dkGray (INSIDEMAC3)
    DARK_GRAY = -40
    ;; The arrow, a cursor.
    ;; Also: arrow (INSIDEMAC3)
    ARROW = -108
    ;; The screen, a <BitMap>.
    ;; Also: screenBits (INSIDEMAC3)
    SCREEN = -122
    ;; What the next random number is worked out from.
    ;; Also: randSeed (INSIDEMAC3)
    RANDOM_SEED = -126
    ;; A handle to a region of all points, for calls that take one more region than there is.
    WIDE_REGION = -130
    ;; What that handle points to: the address of <QuickDrawGlobals::WIDE_REGION_DATA>.
    WIDE_REGION_ADDRESS = -134
    ;; That region itself.
    WIDE_REGION_DATA = -144
    ;; A handle to the edges of the lines and shapes that go to a region between <OpenRgn> and <CloseRgn>.
    EDGES = -148
    ;; How many bytes of <QuickDrawGlobals::EDGES> are used: a word.
    EDGE_BYTES = -150
    ;; How many bytes it has: a word.
    EDGE_ROOM = -152
    ;; A handle to the picture that is being drawn.
    PLAYED_PICTURE = -156
    ;; A handle to the polygon that is open.
    POLYGON = -162
    ;; How many bytes it has: a word.
    POLYGON_ROOM = -164
    ;; What is added to a point to find its place in a pattern.
    PATTERN_ORIGIN = -168
    ;; The width of the last measured text, or for the 64 KB ROM the extra width of a space: a fixed-point number.
    TEXT_WIDTH = -172
    ;; The address of the last <FontAnswer>.
    FONT_ANSWER = -176
    ;; How far in that picture the drawing is.
    PLAYED_BYTES = -180
.endenum

;; The bytes of <QuickDrawGlobals>.
QUICK_DRAW_BYTES = 206

;; Where the lowest of <QuickDrawGlobals> is, from the current port. The first 22 bytes have no use that the ROM shows.
QUICK_DRAW_START = -202
;; What <GetFontInfo> gives: four words.
.enum FontInfo
    ;; How far the font goes over the line that it is on.
    ;; Also: ascent (INSIDEMAC3)
    ASCENT = 0
    ;; How far it goes under it.
    ;; Also: descent (INSIDEMAC3)
    DESCENT = 2
    ;; The widest letter's width.
    ;; Also: widMax (INSIDEMAC3)
    WIDEST = 4
    ;; The space from one line of text to the next.
    ;; Also: leading (INSIDEMAC3)
    LEADING = 6
.endenum

;; A picture that is being kept, and what its data has set so far, so that only what changes goes in it.
.enum PictureSave
    ;; A handle to the <Picture>.
    PICTURE = 0
    ;; How many bytes the picture's block has: a long.
    ROOM = 4
    ;; How many of them are used, a long, or 0 once there was no memory for the picture.
    USED = 8
    ;; A handle to a copy of the last clipping region.
    CLIP = 12
    ;; The background's pattern.
    BACK_PATTERN = 16
    ;; The text's font: a word.
    FONT = 24
    ;; The text's style: a byte.
    STYLE = 26
    ;; The text's mode: a word.
    TEXT_MODE = 28
    ;; The text's size: a word.
    TEXT_SIZE = 30
    ;; What each space is wider.
    SPACE_EXTRA = 32
    ;; What text is enlarged by, a point.
    NUMERATORS = 36
    ;; What that is divided by, a point.
    DENOMINATORS = 40
    ;; Where the last text started, a point.
    TEXT_PEN = 44
    ;; Where the last line ended, a point.
    LINE_PEN = 48
    ;; The pen's size.
    PEN_SIZE = 52
    ;; The pen's mode: a word.
    PEN_MODE = 56
    ;; The pen's pattern.
    PEN_PATTERN = 58
    ;; The pattern of the last filling.
    FILL_PATTERN = 66
    ;; The rectangle of the last shape.
    RECTANGLE = 74
    ;; The last size of a round rectangle's corners, a point.
    OVAL_SIZE = 82
    ;; The top left of the port's rectangle.
    ORIGIN = 86
    ;; The color that is drawn.
    FORE_COLOR = 90
    ;; The background's color.
    BACK_COLOR = 94
.endenum

;; The bytes of a <PictureSave>.
PICTURE_SAVE_BYTES = 98

;; The codes that start each part of a picture's data. A shape's code is one of these plus its <Verb>, and with
;; <PictureCode::SAME> added, the shape has the last one's rectangle.
.enum PictureCode
    ;; Nothing.
    NOTHING = 0
    ;; The clipping region.
    CLIP = 1
    ;; The background's pattern.
    BACK_PATTERN = 2
    ;; The text's font.
    FONT = 3
    ;; The text's style.
    STYLE = 4
    ;; The text's mode.
    TEXT_MODE = 5
    ;; What each space is wider.
    SPACE_EXTRA = 6
    ;; The pen's size.
    PEN_SIZE = 7
    ;; The pen's mode.
    PEN_MODE = 8
    ;; The pen's pattern.
    PEN_PATTERN = 9
    ;; The pattern to fill with.
    FILL_PATTERN = 10
    ;; The size of a round rectangle's corners.
    OVAL_SIZE = 11
    ;; How far the port's origin moves, two words, across and down.
    ORIGIN = 12
    ;; The text's size.
    TEXT_SIZE = 13
    ;; The color that is drawn.
    FORE_COLOR = 14
    ;; The background's color.
    BACK_COLOR = 15
    ;; What to enlarge text by, and what to divide that by.
    TEXT_SCALE = 16
    ;; The version of the picture's data: a byte of 1.
    VERSION = 17
    ;; A line: where it starts and where it ends. The next three leave out what they can.
    LINE = 32
    ;; A line from where the last one ended.
    LINE_ON = 33
    ;; A line's start, and two bytes: how far it goes across and down.
    SHORT_LINE = 34
    ;; Those two bytes for a line from where the last one ended.
    SHORT_LINE_ON = 35
    ;; Text: where it starts, its length, a byte, and its characters. The next three have a byte or two in place of the
    ;; first.
    TEXT = 40
    ;; How far across from the last text's start.
    TEXT_ACROSS = 41
    ;; How far down from there.
    TEXT_DOWN = 42
    ;; How far across and how far down from there.
    TEXT_MOVED = 43
    ;; A rectangle.
    RECTANGLE = 48
    ;; A rectangle with round corners.
    ROUND_RECTANGLE = 64
    ;; An oval.
    OVAL = 80
    ;; An arc or a wedge: its angles come last.
    ARC = 96
    ;; A polygon.
    POLYGON = 112
    ;; A region.
    REGION = 128
    ;; An image, and with 1 added one that only a region of is drawn.
    IMAGE = 144
    ;; The same with its lines packed.
    PACKED_IMAGE = 152
    ;; A comment's kind.
    COMMENT = 160
    ;; A comment's kind, its size and its data.
    LONG_COMMENT = 161
    ;; The end.
    END = 255
    ;; For a shape: the last rectangle again.
    SAME = 8
.endenum

;; The parameters of the routines that draw a shape by a <Verb>, from A6.
.enum ShapeCall
    ;; The shape's rectangle, or a handle to the polygon or region.
    RECTANGLE = 8
    ;; The <Verb>, a byte.
    VERB = 12
.endenum

;; A walk through a <Region>'s lines, which makes a mask of the line's points that are in it.
.enum RegionMask
    ;; The region.
    REGION = 0
    ;; The rest of its data.
    NEXT = 4
    ;; The mask's address. It has a bit for each point, from <RegionMask::ORIGIN> on.
    MASK = 8
    ;; How many longs that has, less 1: a word.
    LONGS = 12
    ;; The first line that the mask is for: a word.
    LINE = 14
    ;; The first line that it isn't for any more: a word.
    NEXT_LINE = 16
    ;; The first column to have in it: a word.
    LEFT = 18
    ;; The column after the last: a word.
    RIGHT = 20
    ;; The mask's first column: a word.
    ORIGIN = 22
.endenum

;; The bytes of a <RegionMask>.
REGION_MASK_BYTES = 24

;; A walk down the lines of an oval, or of the round corners of a rectangle, which finds the oval's sides in each line.
;; It counts in half points: the square of half the height is the square of how far a line is from the middle and that
;; of how far the side is, times the height, by the width.
.enum OvalWalk
    ;; The oval's first line: a word.
    TOP = 0
    ;; The line after its last: a word.
    BOTTOM = 2
    ;; How far the next line is from the middle, in half points, negative above it: a word.
    FROM_MIDDLE = 4
    ;; The square of half the height less that of <OvalWalk::FROM_MIDDLE>: a long.
    LIMIT = 6
    ;; The square of how far the sides are from the middle, in half points, times the height, by the width: a
    ;; fixed-point number of 8 bytes, half of them for the fraction, as the next two.
    SQUARE = 10
    ;; What that grows by when the sides go half a point further.
    STEP = 18
    ;; What <OvalWalk::STEP> grows by then.
    STEP_STEP = 26
    ;; The first column, a fixed-point number.
    LEFT = 34
    ;; The column after the last, a fixed-point number.
    RIGHT = 38
    ;; Half a point, a fixed-point number.
    HALF = 42
.endenum

;; The bytes of an <OvalWalk>.
OVAL_WALK_BYTES = 46
