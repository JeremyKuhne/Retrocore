; retrocore: style=strict

;; BASIC's variables, from $4000 to $4027, in the order of their addresses. After each one with flags are the numbers
;; of its bits.

;; The last error, an <ErrorCode>. IY always has this address, and many of the variables are reached through it.
ErrorNumber = $4000
;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
Flags = $4001
;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0
;; Bit 2 of <Flags>. The cursor is a K: a letter's key gives its keyword.
KEYWORD_MODE = 2
;; Bit 3 of <Flags>. The program goes on at <LineNumber>, and not with the next line.
GO_TO = 3
;; Bit 5 of <Flags>. The last variable or function that was read is a function. Nothing tests it.
WITH_BRACKETS = 5
;; Bit 6 of <Flags>. The last expression or variable is a number, not a string.
IS_NUMBER = 6
;; Bit 7 of <Flags>. The program runs. Otherwise a line's syntax is checked.
RUNNING = 7

;; The line that runs, or -2 for a command. GO TO puts the next one here.
LineNumber = $4002

;; The cursor's address in the edited line.
;; Also: P_PTR (ZX80MAN)
Cursor = $4004

;; The number of the line with the cursor `>`.
EditedLine = $4006

;; The variables. The program is before them.
;; Also: VARS (ZX80MAN)
VariablesStart = $4008

;; The line that is being typed, and the workspace.
;; Also: E_LINE (ZX80MAN)
EditLine = $400A

;; The screen's text: a <NEWLINE>, and up to 24 lines that end with one.
;; Also: D_FILE (ZX80MAN)
DisplayFile = $400C

;; Where the lines of <LowerLines> start in it. While a program runs, where the next character goes.
;; Also: DF_EA (ZX80MAN)
LowerLinesStart = $400E

;; The end of the screen's text, and the memory that isn't used.
;; Also: DF_END (ZX80MAN)
DisplayEnd = $4010

;; The lines at the bottom of the screen that are the editor's.
LowerLines = $4012

;; The first line of the listing.
TopLine = $4013

;; The character with the error, for the S, or 0.
;; Also: X_PTR (ZX80MAN)
ErrorPosition = $4015

;; The line that CONTINUE goes to.
ContinueLine = $4017

;; Flags of the syntax check and of INPUT, from <INPUT_MODE> to <KEYWORD_PLACE>.
InputFlags = $4019
;; Bit 5 of <InputFlags>. INPUT waits for an answer.
INPUT_MODE = 5
;; Bit 6 of <InputFlags>. It is to be a number. This is the place of <IS_NUMBER>.
INPUT_NUMERIC = 6
;; Bit 7 of <InputFlags>. The syntax check is where a statement starts.
KEYWORD_PLACE = 7

;; The next item in a statement's syntax.
SyntaxPointer = $401A

;; The seed of RND.
RandomSeed = $401C

;; Counts the pictures up.
FrameCounter = $401E

;; The name, in the text, of the variable that is being assigned to.
AssignedVariable = $4020

;; The value of the last expression.
Value = $4022

;; While BASIC waits for a key, a bit set for each picture that is still to come before another key counts.
Debounce = Value

;; While BASIC waits for a key, the lines of dots in the upper border, <MARGIN_50> or <MARGIN_60>.
MarginLines = Value + 1

;; The column for the next character, from <COLUMN_0> down.
PrintColumn = $4024

;; The lines of the screen that are left with this one: 23 in the first.
PrintLine = $4025

;; The character that BASIC is at.
TextPointer = $4026

;; While BASIC waits for a key, the keys that were down at the last picture, as <ShowPictures> returns them.
LastKey = TextPointer

;; The program, and the first byte after these variables.
ProgramStart = $4028
