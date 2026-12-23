; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE PICTURES
;;
;; The pictures as lists of drawing commands for <DrawPicture>: one with 16 colors for the low resolution, 320 by 200
;; dots, and one for the monochrome monitor's 640 by 400. Both have a menu bar, and a box with a message, a disk drive,
;; a disk and an OK box.
;;
;; A color is a number. In the monochrome pictures 0 is white and 1 is black. In the others 0 is gray, 1 black and 2
;; white, and 3 and those from 4 on change all the time (<CycleColors>). A place is a column and a line, and a size is
;; lines and then columns. BootRom.asm describes the program as a whole.

;; What a drawing command's word is, for <DrawCommands>: four times the command's number.
.enum Draw
    ;; <EndPicture>.
    END = $00
    ;; <HorizontalLine>.
    HORIZONTAL_LINE = $04
    ;; <VerticalLine>.
    VERTICAL_LINE = $08
    ;; <Box>.
    BOX = $0C
    ;; <PatternedBox>.
    PATTERNED_BOX = $10
    ;; <Bitmap>.
    BITMAP = $14
    ;; <MixedBitmap>.
    MIXED_BITMAP = $18
    ;; A part of a bitmap, which no picture has (<DrawBitmapPart>).
    BITMAP_PART = $1C
    ;; <CopyArea>.
    COPY_AREA = $20
    ;; <DottedBox>.
    DOTTED_BOX = $24
    ;; <DottedShape>.
    DOTTED_SHAPE = $28
    ;; <Part>.
    PART = $2C
    ;; <EndPart>.
    END_PART = $30
    ;; <FillShape>.
    FILL_SHAPE = $34
    ;; <Text>.
    TEXT = $38
.endenum

;; The end of a picture.
.macro EndPicture
    .dbyt Draw::END
.endmacro

;; The end of a <Part>.
.macro EndPart
    .dbyt Draw::END_PART
.endmacro

;; A line to the right.
;; Parameters:
;;   column = the first dot's column
;;   line = the line
;;   columns = the number of dots
;;   color = the color
.macro HorizontalLine column, line, columns, color
    .dbyt Draw::HORIZONTAL_LINE, column, line, columns, color
.endmacro

;; A line down.
;; Parameters:
;;   column = the column
;;   line = the first dot's line
;;   lines = the number of dots
;;   color = the color
.macro VerticalLine column, line, lines, color
    .dbyt Draw::VERTICAL_LINE, column, line, lines, color
.endmacro

;; A box of one color.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the color
.macro Box column, line, lines, columns, color
    .dbyt Draw::BOX, column, line, lines, columns, color
.endmacro

;; A box of two colors, as a pattern says.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the color of the pattern's ones
;;   background = the color of the pattern's zeros
;;   mask = the bits of a line's distance in the pattern, two bytes for each line
;;   pattern = the pattern's address
.macro PatternedBox column, line, lines, columns, color, background, mask, pattern
    .dbyt Draw::PATTERNED_BOX, column, line, lines, columns, color, background, mask
    Long pattern
.endmacro

;; A bitmap in two colors.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the color of the ones
;;   background = the color of the zeros
;;   bytes = the bytes of a line of the bitmap
;;   bitmap = the bitmap's address
.macro Bitmap column, line, lines, columns, color, background, bytes, bitmap
    .dbyt Draw::BITMAP, column, line, lines, columns, color, background, bytes
    Long bitmap
.endmacro

;; A bitmap that is mixed with what is there. For each plane, one of four operations (<Raster>) is taken, after the
;; plane's bits of two colors.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the first color
;;   background = the second color
;;   bytes = the bytes of a line of the bitmap
;;   bitmap = the bitmap's address
;;   neither = the operation where both colors' bits are 0
;;   second = the operation where only the second color's bit is 1
;;   first = the operation where only the first color's bit is 1
;;   both = the operation where both colors' bits are 1
.macro MixedBitmap column, line, lines, columns, color, background, bytes, bitmap, neither, second, first, both
    .dbyt Draw::MIXED_BITMAP, column, line, lines, columns, color, background, bytes
    Long bitmap
    .byte neither, second, first, both
.endmacro

;; An area of the screen that is copied to another place on it.
;; Parameters:
;;   fromColumn = the area's first column
;;   fromLine = the area's first line
;;   column = the copy's first column
;;   line = the copy's first line
;;   lines = the height
;;   columns = the width
.macro CopyArea fromColumn, fromLine, column, line, lines, columns
    .dbyt Draw::COPY_AREA, fromColumn, fromLine, column, line, lines, columns
.endmacro

;; A box drawn over what is there, with dots only where a pattern has ones.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the color
;;   mask = the bits of a line's distance in the pattern, two bytes for each line
;;   pattern = the pattern's address
.macro DottedBox column, line, lines, columns, color, mask, pattern
    .dbyt Draw::DOTTED_BOX, column, line, lines, columns, color, mask
    Long pattern
.endmacro

;; A shape drawn over what is there, with dots only where a pattern has ones too.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   lines = the height
;;   columns = the width
;;   color = the color
;;   bytes = the bytes of a line of the shape
;;   mask = the bits of a line's distance in the pattern, two bytes for each line
;;   pattern = the pattern's address
;;   shape = the shape's address
.macro DottedShape column, line, lines, columns, color, bytes, mask, pattern, shape
    .dbyt Draw::DOTTED_SHAPE, column, line, lines, columns, color, bytes, mask
    Long pattern
    Long shape
.endmacro

;; Another list of commands, which ends with an <EndPart>.
;; Parameters:
;;   commands = the list's address
.macro Part commands
    .dbyt Draw::PART
    Long commands
.endmacro

;; A shape's outline, filled and drawn in memory that starts empty.
;; Parameters:
;;   bytes = the bytes of a line there
;;   outline = the address of the outline's pieces
;;   memory = the address of the shape
.macro FillShape bytes, outline, memory
    .dbyt Draw::FILL_SHAPE, bytes
    Long outline
    Long memory
.endmacro

;; A text.
;; Parameters:
;;   column = the first column
;;   line = the first line
;;   background = the background's color
;;   color = the letters' color
;;   text = the text's address
.macro Text column, line, background, color, text
    .dbyt Draw::TEXT, column, line, background, color
    Long text
.endmacro

;; Makes the shapes of the drive, the disk and the drive's shadow, which the pictures use.
MaskShapes:
    FillShape 6, DiskOutline, DiskMask
    FillShape 8, DriveOutline, DriveMask
    FillShape 8, DriveShadowOutline, DriveShadow
    EndPicture

;; The monochrome screen without a message: the menu bar over a gray of dots.
MonochromeBackground:
    PatternedBox 0, 0, 400, 640, 1, 0, 2, Dots
    Box 0, 0, 21, 640, 1
    Box 0, 0, 19, 640, 0
    Text 24, 3, 0, 1, MenuText
    EndPicture

;; The monochrome message for when there is no drive.
MonochromeConnect:
    Part MonochromeBox
    Part MonochromePaper
    Text 225, 123, 0, 1, ConnectText1
    Text 225, 141, 0, 1, ConnectText2
    Part MonochromeRest
    EndPicture

;; The monochrome message for a disk that can't be read or has no program to start.
MonochromeInsert:
    Part MonochromeBox
    Part MonochromePaper
    Text 233, 123, 0, 1, InsertText1
    Text 231, 141, 0, 1, InsertText2
    Part MonochromeRest
    EndPicture

;; The monochrome box, with the shadows in it.
MonochromeBox:
    Box 120, 95, 232, 400, 1
    Box 122, 97, 228, 396, 0
    Box 123, 98, 226, 394, 1
    Box 124, 99, 224, 392, 0
    Box 237, 179, 92, 240, 1
    Box 186, 118, 92, 240, 1
    Box 336, 282, 35, 52, 1
    MixedBitmap 145, 180, 62, 64, 1, 0, 8, DriveShadow, Raster::PAINT, Raster::PAINT, Raster::PAINT, Raster::PAINT
    MixedBitmap 199, 227, 36, 48, 1, 0, 6, DiskMask, Raster::PAINT, Raster::PAINT, Raster::PAINT, Raster::PAINT
    EndPart

;; The paper that the first two lines of the monochrome message are on.
MonochromePaper:
    Box 193, 111, 92, 240, 1
    Box 194, 112, 90, 238, 0
    EndPart

;; The rest of the monochrome message: a cable, the second paper with its text, the drive, the disk and the OK box.
MonochromeRest:
    Box 243, 173, 40, 6, 1
    Box 249, 167, 92, 240, 1
    Box 250, 168, 90, 238, 0
    Text 279, 178, 2, 1, ClickText1
    Text 279, 196, 2, 1, ClickText2
    Text 279, 214, 2, 1, ClickText3
    Text 279, 232, 2, 1, ClickText4
    MixedBitmap 148, 151, 74, 64, 1, 0, 8, DriveMask, Raster::ERASE, Raster::PAINT, Raster::ERASE, Raster::PAINT
    MixedBitmap 148, 151, 74, 64, 1, 0, 8, Drive, Raster::KEEP, Raster::ERASE, Raster::PAINT, Raster::KEEP
    MixedBitmap 205, 213, 36, 48, 1, 0, 6, DiskMask, Raster::ERASE, Raster::PAINT, Raster::ERASE, Raster::PAINT
    MixedBitmap 206, 214, 34, 48, 1, 0, 6, Disk, Raster::KEEP, Raster::ERASE, Raster::PAINT, Raster::KEEP
    Box 344, 275, 34, 51, 0
    Box 345, 276, 32, 49, 1
    Box 346, 277, 30, 47, 0
    Box 351, 282, 20, 37, 1
    Box 352, 283, 18, 35, 0
    VerticalLine 349, 281, 22, 1
    VerticalLine 348, 280, 24, 1
    VerticalLine 347, 279, 26, 1
    VerticalLine 346, 278, 28, 1
    HorizontalLine 350, 303, 39, 1
    HorizontalLine 349, 304, 41, 1
    HorizontalLine 348, 305, 43, 1
    HorizontalLine 347, 306, 45, 1
    Bitmap 362, 286, 12, 16, 1, 0, 2, TallOk
    EndPart

;; The monochrome OK box.
MonochromeOkUp:
    Box 351, 282, 20, 37, 1
    Box 352, 283, 18, 35, 0
    Bitmap 362, 286, 12, 16, 1, 0, 2, TallOk
    EndPicture

;; The monochrome OK box, pressed.
MonochromeOkDown:
    Box 351, 282, 20, 37, 1
    Bitmap 362, 286, 12, 16, 0, 1, 2, TallOk
    EndPicture

;; "OK" for the monochrome OK box, 16 by 12 dots.
TallOk:
    .byte %01111000, %01100110
    .byte %11111100, %01100110
    .byte %11001100, %01101100
    .byte %11001100, %01101100
    .byte %11001100, %01111000
    .byte %11001100, %01111000
    .byte %11001100, %01101100
    .byte %11001100, %01101100
    .byte %11001100, %01100110
    .byte %11001100, %01100110
    .byte %11111100, %01100011
    .byte %01111000, %01100011

;; The color screen without a message: rows of Atari's sign, each sign in another color, under the menu bar. The first
;; row is drawn. The second, and then every other one, is the row above moved half a sign to the left, and the rest are
;; the row two above moved a whole one. A sign in the next color, or half of it, fills each at its end.
ColorBackground:
    Bitmap 0, 0, 23, 40, 4, 3, 6, AtariSign
    Bitmap 40, 0, 23, 40, 5, 3, 6, AtariSign
    Bitmap 80, 0, 23, 40, 6, 3, 6, AtariSign
    Bitmap 120, 0, 23, 40, 7, 3, 6, AtariSign
    Bitmap 160, 0, 23, 40, 8, 3, 6, AtariSign
    Bitmap 200, 0, 23, 40, 9, 3, 6, AtariSign
    Bitmap 240, 0, 23, 40, 10, 3, 6, AtariSign
    Bitmap 280, 0, 23, 40, 11, 3, 6, AtariSign
    CopyArea 20, 0, 0, 23, 23, 300
    Bitmap 300, 23, 23, 20, 12, 3, 6, AtariSign
    CopyArea 40, 0, 0, 46, 23, 280
    Bitmap 280, 46, 23, 40, 12, 3, 6, AtariSign
    CopyArea 20, 46, 0, 69, 23, 300
    Bitmap 300, 69, 23, 20, 13, 3, 6, AtariSign
    CopyArea 40, 46, 0, 92, 23, 280
    Bitmap 280, 92, 23, 40, 13, 3, 6, AtariSign
    CopyArea 20, 92, 0, 115, 23, 300
    Bitmap 300, 115, 23, 20, 14, 3, 6, AtariSign
    CopyArea 40, 92, 0, 138, 23, 280
    Bitmap 280, 138, 23, 40, 14, 3, 6, AtariSign
    CopyArea 20, 138, 0, 161, 23, 300
    Bitmap 300, 161, 23, 20, 15, 3, 6, AtariSign
    CopyArea 40, 138, 0, 184, 16, 280
    Bitmap 280, 184, 16, 40, 15, 3, 6, AtariSign
    Box 0, 0, 15, 320, 1
    Box 0, 0, 13, 320, 2
    Text 24, 3, 2, 1, MenuText
    EndPicture

;; The color message for when there is no drive. <HiddenText> is covered again at once.
ColorConnect:
    Part ColorBox
    Part ColorPaper
    Text 87, 64, 2, 1, ConnectText1
    Text 87, 74, 2, 1, ConnectText2
    Bitmap 135, 85, 16, 96, 1, 2, 12, HiddenText
    Part ColorRest
    EndPicture

;; The color message for a disk that can't be read or has no program to start.
ColorInsert:
    Part ColorBox
    Part ColorPaper
    Text 91, 64, 2, 1, InsertText1
    Text 89, 74, 2, 1, InsertText2
    Bitmap 135, 85, 16, 96, 1, 2, 12, HiddenText
    Part ColorRest
    EndPicture

;; The color box: the background shows through its dots. It has the shadows in it.
ColorBox:
    DottedBox 14, 56, 104, 292, 0, 2, Dots
    Box 10, 53, 110, 4, 1
    Box 306, 53, 110, 4, 1
    Box 11, 52, 4, 298, 1
    Box 11, 160, 4, 298, 1
    Box 11, 54, 108, 3, 0
    Box 306, 54, 108, 3, 0
    Box 12, 53, 3, 296, 0
    Box 12, 160, 3, 296, 0
    VerticalLine 12, 54, 108, 2
    VerticalLine 307, 54, 108, 2
    HorizontalLine 12, 54, 296, 2
    HorizontalLine 12, 161, 296, 2
    DottedBox 99, 88, 44, 200, 1, 2, Dots
    DottedBox 69, 62, 44, 200, 1, 2, Dots
    DottedBox 179, 142, 17, 34, 1, 2, Dots
    DottedShape 18, 76, 62, 64, 1, 8, 2, Dots, DriveShadow
    DottedShape 72, 122, 36, 48, 1, 6, 2, Dots, DiskMask
    EndPart

;; The paper that the first two lines of the color message are on.
ColorPaper:
    Box 71, 60, 44, 200, 1
    Box 72, 61, 42, 198, 2
    EndPart

;; The rest of the color message: a cable, the second paper with its text, the drive, the disk and the OK box.
ColorRest:
    Box 101, 87, 17, 3, 1
    Box 103, 84, 44, 200, 1
    Box 104, 85, 42, 198, 2
    Text 113, 87, 2, 1, ClickText1
    Text 113, 97, 2, 1, ClickText2
    Text 113, 107, 2, 1, ClickText3
    Text 119, 117, 2, 1, ClickText4
    MixedBitmap 21, 47, 74, 64, 1, 0, 8, DriveMask, Raster::ERASE, Raster::PAINT, Raster::ERASE, Raster::PAINT
    MixedBitmap 21, 47, 74, 64, 1, 0, 8, Drive, Raster::KEEP, Raster::ERASE, Raster::PAINT, Raster::KEEP
    MixedBitmap 77, 107, 36, 48, 1, 0, 6, DiskMask, Raster::ERASE, Raster::PAINT, Raster::ERASE, Raster::PAINT
    MixedBitmap 78, 108, 34, 48, 1, 0, 6, Disk, Raster::KEEP, Raster::ERASE, Raster::PAINT, Raster::KEEP
    Box 185, 134, 19, 36, 2
    Box 188, 137, 13, 30, 1
    Box 189, 138, 11, 28, 2
    VerticalLine 185, 134, 19, 0
    VerticalLine 186, 135, 17, 0
    VerticalLine 187, 136, 15, 0
    HorizontalLine 185, 152, 36, 1
    HorizontalLine 186, 151, 34, 1
    HorizontalLine 187, 150, 32, 1
    Bitmap 195, 140, 7, 16, 1, 2, 2, SmallOk
    EndPart

;; The color OK box.
ColorOkUp:
    Box 188, 137, 13, 30, 1
    Box 189, 138, 11, 28, 2
    Bitmap 195, 140, 7, 16, 1, 2, 2, SmallOk
    EndPicture

;; The color OK box, pressed.
ColorOkDown:
    Box 188, 137, 13, 30, 0
    Box 189, 138, 11, 28, 1
    Bitmap 195, 140, 7, 16, 2, 1, 2, SmallOk
    EndPicture

;; "OK" for the color OK box, 16 by 7 dots.
SmallOk:
    .byte %00111100, %01100110
    .byte %01100110, %01101100
    .byte %01100110, %01111000
    .byte %01100110, %01110000
    .byte %01100110, %01111000
    .byte %01100110, %01101100
    .byte %00111100, %01100110
