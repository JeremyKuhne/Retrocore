; retrocore: style=strict

;; The macros of the drawing programs and of the lines of the settings.
;;
;; A color has the points' in its high half and the background's in its low half. With 0 in the half that the operation
;; isn't for, that half stays as it is; otherwise both change.

; The operations of <RunDrawing>, on the whole screen.

;; A line to the right.
;; Parameters: color = the color, x = the left end, y = its height, right = the right end
.macro ScreenLine color, x, y, right
    .byte Drawing::LINE, color, x, y, right
.endmacro

;; A line down.
;; Parameters: color = the color, x = its place, y = the top, bottom = the bottom
.macro ScreenUpright color, x, y, bottom
    .byte Drawing::UPRIGHT, color, x, y, bottom
.endmacro

;; The color of a box. Its points stay.
;; Parameters: color = the color, x = the left side, y = the top, right = the right side, bottom = the bottom
.macro ScreenColor color, x, y, right, bottom
    .byte Drawing::COLOR, color, x, y, right, bottom
.endmacro

;; A clear box of a color.
;; Parameters: color = the color, x = the left side, y = the top, right = the right side, bottom = the bottom
.macro ScreenClear color, x, y, right, bottom
    .byte Drawing::CLEAR, color, x, y, right, bottom
.endmacro

;; Text, 6 points for each character.
;; Parameters: color = the color, x = the left end, y = the top, text = the text
.macro ScreenSmallText color, x, y, text
    .byte Drawing::TEXT, color, x, y, .strlen(text), text
.endmacro

;; Lines to the right, each below the last.
;; Parameters: color = the color, x = the left end, y = the first's height, right = the right end, count = how many,
;;   step = how far apart
.macro ScreenLines color, x, y, right, count, step
    .byte Drawing::LINES, color, x, y, right, count, step
.endmacro

;; Lines to the right, each above the last.
;; Parameters: color = the color, x = the left end, y = the first's height, right = the right end, count = how many,
;;   step = how far apart
.macro ScreenLinesUp color, x, y, right, count, step
    .byte Drawing::LINES_UP, color, x, y, right, count, step
.endmacro

;; Lines down, each right of the last.
;; Parameters: color = the color, x = the first's place, y = the top, bottom = the bottom, count = how many, step =
;;   how far apart
.macro ScreenUprights color, x, y, bottom, count, step
    .byte Drawing::UPRIGHTS, color, x, y, bottom, count, step
.endmacro

;; The black keys of four octaves. The program draws them with color $10 whatever the first byte is.
;; Parameters: color = a color, first = the place of the first octave's first key, second = its second, third = its
;;   third, fourth = its fourth, fifth = its fifth
.macro ScreenBlackKeys color, first, second, third, fourth, fifth
    .byte Drawing::BLACK_KEYS, color, first, second, third, fourth, fifth
.endmacro

;; The end of the program.
.macro ScreenEnd
    .byte Drawing::END
.endmacro

; The operations of <DrawRow>, in a line of 8 rows of points.

;; Filled boxes, each right of the last.
;; Parameters: color = the color, x = the first's left side, y = the top, width = their width less 1, height = their
;;   height less 1, count = how many, step = how far apart
.macro RowBoxes color, x, y, width, height, count, step
    .byte RowDrawing::BOXES, color, x, y, width, height, count, step
.endmacro

;; The background's color of a box.
;; Parameters: color = the color, x = the left side, y = the top, right = the right side, bottom = the bottom
.macro RowColor color, x, y, right, bottom
    .byte RowDrawing::COLOR, color, x, y, right, bottom
.endmacro

;; A filled box.
;; Parameters: color = the color, x = the left side, y = the top, right = the right side, bottom = the bottom
.macro RowFill color, x, y, right, bottom
    .byte RowDrawing::FILL, color, x, y, right, bottom
.endmacro

;; Text.
;; Parameters: color = the color, x = the left end, text = the text
.macro RowText color, x, text
    .byte RowDrawing::TEXT, color, x, .strlen(text), text
.endmacro

;; Text that is dimmed when the line is.
;; Parameters: color = the color, x = the left end, text = the text
.macro RowDimText color, x, text
    .byte RowDrawing::DIM_TEXT, color, x, .strlen(text), text
.endmacro

;; Goes on with another program.
;; Parameters: program = the program
.macro RowLink program
    .byte RowDrawing::LINK
    .word program
.endmacro

;; The end of the program.
.macro RowEnd
    .byte RowDrawing::END
.endmacro

; The lines of the settings.

;; A line of a screen with a setting, a <Row>.
;; Parameters: text = the program of its text, kind = its <ValueKind>, setting = the setting, an offset in <Setting>,
;;   largest = the largest value, flags = the flags, such as <ROW_WRAPS>
.macro SettingRow text, kind, setting, largest, flags
    .word text
    .byte kind, setting, largest, flags
.endmacro

;; A line without a setting, which separates two groups.
.macro DividerRow
    .word DividerText
    .byte ValueKind::NONE, $FF, 0, 0
.endmacro
