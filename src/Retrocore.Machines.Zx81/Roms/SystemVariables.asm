; retrocore: style=strict

;; BASIC's variables, from $4000 to $407C, in the order of their addresses. After each one with flags are the numbers
;; of its bits.

;; The last error, an <ErrorCode>. IY always has this address, and most of the variables are reached through it.
;; Also: ERR_NR (ZX81ROM)
ErrorNumber = $4000
;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
;; Also: FLAGS (ZX81ROM)
Flags = $4001
;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0
;; Bit 1 of <Flags>. Characters go to the printer.
TO_PRINTER = 1
;; Bit 2 of <Flags>. A key gives its letter, not its keyword.
LETTER_MODE = 2
;; Bit 6 of <Flags>. The last expression or variable is a number, not a string.
IS_NUMBER = 6
;; Bit 7 of <Flags>. The program runs. Otherwise a line's syntax is checked.
RUNNING = 7

;; Where the stack has the address that an error returns to.
;; Also: ERR_SP (ZX81ROM)
ErrorStack = $4002

;; The byte after BASIC's memory. The machine's stack starts below it.
;; Also: RAMTOP (ZX81ROM)
MemoryEnd = $4004

;; The cursor's mode: 0 for K or L, 1 for F, 4 for G.
;; Also: MODE (ZX81ROM)
CursorMode = $4006

;; The line that runs.
;; Also: PPC (ZX81ROM)
LineNumber = $4007

;; The first byte that SAVE writes, 0 for a program of this ROM.
;; Also: VERSN (ZX81ROM)
Version = $4009

;; The number of the line with the cursor `>`.
;; Also: E_PPC (ZX81ROM)
EditedLine = $400A

;; The screen's text: a <NEWLINE>, and 24 lines that end with one. The program is before it, and the variables after.
;; Also: D_FILE (ZX81ROM)
DisplayFile = $400C

;; Where the next character goes in it.
;; Also: DF_CC (ZX81ROM)
PrintAddress = $400E

;; The variables.
;; Also: VARS (ZX81ROM)
VariablesStart = $4010

;; The variable that is being assigned to.
;; Also: DEST (ZX81ROM)
AssignedVariable = $4012

;; The line that is being typed, and the workspace.
;; Also: E_LINE (ZX81ROM)
EditLine = $4014

;; The character that BASIC is at.
;; Also: CH_ADD (ZX81ROM)
TextPointer = $4016

;; The character with the error, for the S.
;; Also: X_PTR (ZX81ROM)
ErrorPosition = $4018

;; The calculator's stack.
;; Also: STKBOT (ZX81ROM)
CalculatorStack = $401A

;; The end of the calculator's stack, and the memory that isn't used.
;; Also: STKEND (ZX81ROM)
CalculatorTop = $401C

;; The calculator's count, or the operation for <CalcOp::DO_B>.
;; Also: BREG (ZX81ROM)
LoopCounter = $401E

;; The calculator's memory, <CalculatorCells> but for FOR and NEXT.
;; Also: MEM (ZX81ROM)
CalculatorMemory = $401F

;; Not used.
;; Also: SPARE1 (ZX81ROM)
Unused1 = $4021

;; The lines at the bottom of the screen that are the editor's.
;; Also: DF_SZ (ZX81ROM)
LowerLines = $4022

;; The first line of the listing.
;; Also: S_TOP (ZX81ROM)
TopLine = $4023

;; The keys as <ReadKeyboard> gave them last, $FFFF for none.
;; Also: LAST_K (ZX81ROM)
LastKey = $4025

;; A bit set for each picture that is still to come before another key counts.
;; Also: DB_ST (ZX81ROM)
Debounce = $4027

;; The lines of a border: 55 with 50 pictures a second, 31 with 60.
;; Also: MARGIN (ZX81ROM)
MarginLines = $4028

;; The next line of the program.
;; Also: NXTLIN (ZX81ROM)
NextProgramLine = $4029

;; The line that CONT goes to.
;; Also: OLDPPC (ZX81ROM)
ContinueLine = $402B

;; Flags of an assignment, from <WHOLE_STRING> to <INPUT_NUMERIC>.
;; Also: FLAGX (ZX81ROM)
AssignmentFlags = $402D
;; Bit 0 of <AssignmentFlags>. The whole string is assigned to, so that it can get another length.
WHOLE_STRING = 0
;; Bit 1 of <AssignmentFlags>. The variable isn't there yet.
NEW_VARIABLE = 1
;; Bit 5 of <AssignmentFlags>. INPUT waits for an answer.
INPUT_MODE = 5
;; Bit 6 of <AssignmentFlags>. It is to be a number. This is the place of <IS_NUMBER>.
INPUT_NUMERIC = 6

;; The length of the string that is assigned to, or the name of a new variable.
;; Also: STRLEN (ZX81ROM)
StringLength = $402E

;; The next item in a statement's syntax. During INPUT, the place for PRINT.
;; Also: T_ADDR (ZX81ROM)
SyntaxPointer = $4030

;; The seed of RND.
;; Also: SEED (ZX81ROM)
RandomSeed = $4032

;; Counts the pictures down, in bits 14 to 0. Bit 15 is clear only during a PAUSE.
;; Also: FRAMES (ZX81ROM)
FrameCounter = $4034

;; The place of the last PLOT: its x and its y.
;; Also: COORDS (ZX81ROM)
PlotPosition = $4036

;; The low byte of the next character's address in <PrinterBuffer>, or with <BUFFER_EMPTY>, that of the start.
;; Also: PR_CC (ZX81ROM)
PrinterColumn = $4038
;; Bit 7 of <PrinterColumn>. The line is empty.
BUFFER_EMPTY = 7

;; The column for the next character, from <COLUMN_0> down.
;; Also: S_POSN (ZX81ROM)
PrintColumn = $4039

;; The line for the next character, from <TEXT_LINES> down.
PrintLine = $403A
;; Bit 7 of <PrintLine>. Set while the screen is cleared.
NOT_AT_BOTTOM = 7

;; Flags of the picture, from <KEY_PRESSED> to <SLOW_NOW>.
;; Also: CDFLAG (ZX81ROM)
DisplayFlags = $403B
;; Bit 0 of <DisplayFlags>. There is a new key in <LastKey>.
KEY_PRESSED = 0
;; Bit 6 of <DisplayFlags>. The program has asked for SLOW, or not for FAST.
SLOW_WANTED = 6
;; Bit 7 of <DisplayFlags>. The picture is made while the program runs.
SLOW_NOW = 7

;; A line for the printer, of 32 characters and a <NEWLINE>.
;; Also: PRBUFF (ZX81ROM)
PrinterBuffer = $403C

;; The calculator's own memory, six numbers.
;; Also: MEMBOT (ZX81ROM)
CalculatorCells = $405D
;; Ten digits for <PrintNumber>, after a <ZERO_DIGIT>, in the last numbers of <CalculatorCells>.
DigitBuffer = CalculatorCells + 14

;; Not used, but the Timex Sinclair 1500's ROM puts <ProgramStart> here.
;; Also: SPARE2 (ZX81ROM)
Unused2 = $407B

;; The program, and the first byte after the variables.
;; Also: PROG (ZX81ROM)
ProgramStart = $407D
