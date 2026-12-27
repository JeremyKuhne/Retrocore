; retrocore: style=strict

;; BASIC's variables, from $5C00 to $5CB5, in the order of their addresses. After each one with flags are the numbers
;; of its bits.

;; Two <KeySlot>s, for the keys that are down.
;; Also: KSTATE (SPECROM)
KeySlots = $5C00

;; The last key's character.
;; Also: LAST_K (SPECROM)
LastKey = $5C08

;; The interrupts until a key repeats, 35 to start with.
;; Also: REPDEL (SPECROM)
RepeatDelay = $5C09

;; The interrupts between repeats, 5 to start with.
;; Also: REPPER (SPECROM)
RepeatInterval = $5C0A

;; The arguments in the DEF FN of the function that is being calculated, or 0.
;; Also: DEFADD (SPECROM)
FunctionArguments = $5C0B

;; The second byte of a color typed into a line.
;; Also: K_DATA (SPECROM)
ColorItem = $5C0D

;; A control character while its operands are printed, and the first operand.
;; Also: TVDATA (SPECROM)
ControlCode = $5C0E

;; The channels of the 19 streams from -3 on, as the distance from <ChannelsStart> and 1, or 0 for a closed one.
;; Also: STRMS (SPECROM)
Streams = $5C10

;; The font's address, less the 256 bytes for the characters below a space.
;; Also: CHARS (SPECROM)
FontBase = $5C36

;; How long an error in the editor sounds.
;; Also: RASP (SPECROM)
RaspLength = $5C38

;; How long a key's click is.
;; Also: PIP (SPECROM)
KeyClickLength = $5C39

;; The last error, an <ErrorCode>. IY always has this address, and most of the variables are reached through it.
;; Also: ERR_NR (SPECROM)
ErrorNumber = $5C3A
;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
;; Also: FLAGS (SPECROM)
Flags = $5C3B
;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0
;; Bit 1 of <Flags>. What is printed goes to the printer.
TO_PRINTER = 1
;; Bit 2 of <Flags>. Characters are printed as in L mode, not K.
PRINT_L_MODE = 2
;; Bit 3 of <Flags>. Keys are read as in L mode, not K.
KEY_L_MODE = 3
;; Bit 4 of <Flags>. 128 BASIC or +3 BASIC is at work, not 48 BASIC: what the other ROMs add is used.
IN_128_BASIC = 4
;; Bit 5 of <Flags>. A key has been pressed.
NEW_KEY = 5
;; Bit 6 of <Flags>. The last value is a number, not a string.
IS_NUMBER = 6
;; Bit 7 of <Flags>. The program runs. While it is clear, the syntax is checked.
RUNNING = 7

;; Flags of the screen, from <LOWER_SCREEN> to <CLEAR_LOWER>.
;; Also: TV_FLAG (SPECROM)
ScreenFlags = $5C3C
;; Bit 0 of <ScreenFlags>. The lower screen is in use.
LOWER_SCREEN = 0
;; Bit 3 of <ScreenFlags>. The cursor's mode may have changed: the line has to be printed again.
MODE_CHANGED = 3
;; Bit 4 of <ScreenFlags>. An automatic list is being printed.
AUTOMATIC_LIST = 4
;; Bit 5 of <ScreenFlags>. The next key clears the lower screen.
CLEAR_LOWER = 5

;; Where the stack has the address that an error returns to.
;; Also: ERR_SP (SPECROM)
ErrorStack = $5C3D

;; Where the stack has the address that an automatic list returns to.
;; Also: LIST_SP (SPECROM)
ListStack = $5C3F

;; The cursor's mode: 0 for K, L or C, 1 for E, 2 for G.
;; Also: MODE (SPECROM)
KeyboardMode = $5C41
;; Bit 0 of <KeyboardMode>. E mode.
EXTENDED_MODE = 0

;; The line that a jump goes to.
;; Also: NEWPPC (SPECROM)
NewLineNumber = $5C42

;; The statement that a jump goes to in it, or $FF for no jump.
;; Also: NSPPC (SPECROM)
NewStatement = $5C44
;; Bit 7 of <NewStatement>. There is no jump.
NO_JUMP = 7

;; The line that runs.
;; Also: PPC (SPECROM)
LineNumber = $5C45

;; The statement that runs in it.
;; Also: SUBPPC (SPECROM)
StatementNumber = $5C47

;; The border's color as the paper, and with it the colors of the lower screen.
;; Also: BORDCR (SPECROM)
BorderColor = $5C48

;; The number of the line with the cursor `>`.
;; Also: E_PPC (SPECROM)
EditedLine = $5C49

;; The variables.
;; Also: VARS (SPECROM)
VariablesStart = $5C4B

;; The variable that is being assigned to.
;; Also: DEST (SPECROM)
AssignedVariable = $5C4D

;; The channels.
;; Also: CHANS (SPECROM)
ChannelsStart = $5C4F

;; The channel in use.
;; Also: CURCHL (SPECROM)
CurrentChannel = $5C51

;; The program.
;; Also: PROG (SPECROM)
ProgramStart = $5C53

;; The next line of the program.
;; Also: NXTLIN (SPECROM)
NextLine = $5C55

;; The end of the last DATA that was read.
;; Also: DATADD (SPECROM)
DataPointer = $5C57

;; The line that is being typed.
;; Also: E_LINE (SPECROM)
EditLine = $5C59

;; The cursor.
;; Also: K_CUR (SPECROM)
Cursor = $5C5B

;; The character that BASIC is at.
;; Also: CH_ADD (SPECROM)
TextPointer = $5C5D

;; The character with the error, for the `?`.
;; Also: X_PTR (SPECROM)
ErrorPosition = $5C5F

;; The workspace.
;; Also: WORKSP (SPECROM)
WorkspaceStart = $5C61

;; The calculator's stack.
;; Also: STKBOT (SPECROM)
CalculatorStack = $5C63

;; The end of the calculator's stack, and the memory that isn't used.
;; Also: STKEND (SPECROM)
CalculatorTop = $5C65

;; The calculator's count, or the operation for <CalcOp::DO_B>.
;; Also: BREG (SPECROM)
LoopCounter = $5C67

;; The calculator's memory, <CalculatorCells> but for FOR and NEXT.
;; Also: MEM (SPECROM)
CalculatorMemory = $5C68

;; More flags, from <SCREEN_USED> to <USING_K_CHANNEL>.
;; Also: FLAGS2 (SPECROM)
MoreFlags = $5C6A
;; Bit 0 of <MoreFlags>. The upper screen has something on it.
SCREEN_USED = 0
;; Bit 1 of <MoreFlags>. The printer's buffer has something in it.
PRINTER_USED = 1
;; Bit 2 of <MoreFlags>. The list is in a string in quotes.
IN_QUOTES = 2
;; Bit 3 of <MoreFlags>. Caps lock is on.
CAPS_LOCK = 3
;; Bit 4 of <MoreFlags>. The keyboard's channel is in use.
USING_K_CHANNEL = 4

;; The lines of the lower screen.
;; Also: DF_SZ (SPECROM)
LowerLines = $5C6B

;; The first line of an automatic list.
;; Also: S_TOP (SPECROM)
TopLine = $5C6C

;; The line that CONTINUE goes to.
;; Also: OLDPPC (SPECROM)
ContinueLine = $5C6E

;; The statement that it goes to.
;; Also: OSPCC (SPECROM)
ContinueStatement = $5C70

;; Flags of LET and INPUT, from <WHOLE_STRING> to <INPUT_LINE>.
;; Also: FLAGX (SPECROM)
AssignmentFlags = $5C71
;; Bit 0 of <AssignmentFlags>. A whole string is assigned to, and not a part.
WHOLE_STRING = 0
;; Bit 1 of <AssignmentFlags>. The variable has to be made.
NEW_VARIABLE = 1
;; Bit 5 of <AssignmentFlags>. The editor works for INPUT.
INPUT_MODE = 5
;; Bit 6 of <AssignmentFlags>. INPUT wants a number.
INPUT_NUMERIC = 6
;; Bit 7 of <AssignmentFlags>. INPUT LINE is at work.
INPUT_LINE = 7

;; The length of a string that is being assigned to, or the letter of a number's new variable.
;; Also: STRLEN (SPECROM)
StringLength = $5C72

;; The next byte of the statement's syntax, or the tape's statement.
;; Also: T_ADDR (SPECROM)
SyntaxPointer = $5C74

;; The seed of RND.
;; Also: SEED (SPECROM)
RandomSeed = $5C76

;; The frames since the start, in three bytes.
;; Also: FRAMES (SPECROM)
FrameCounter = $5C78

;; The first of the user's characters.
;; Also: UDG (SPECROM)
UserGraphics = $5C7B

;; The last dot plotted: its x and its y.
;; Also: COORDS (SPECROM)
PlotPosition = $5C7D

;; The printer's column, 33 for the first.
;; Also: P_POSN (SPECROM)
PrinterColumn = $5C7F

;; Where the printer's next character goes in <PrinterBuffer>.
;; Also: PR_CC (SPECROM)
PrinterAddress = $5C80

;; The column and the line where the typed line ends on the screen.
;; Also: ECHO_E (SPECROM)
EditColumn = $5C82

;; Where the upper screen's next character goes.
;; Also: DF_CC (SPECROM)
PrintAddress = $5C84

;; Where the lower screen's next character goes.
;; Also: DFCCL (SPECROM)
LowerPrintAddress = $5C86

;; The column and the line of the upper screen, <COLUMN_0> and <LINE_0> for the first.
;; Also: S_POSN (SPECROM)
PrintColumn = $5C88

;; The column and the line of the lower screen.
;; Also: SPOSNL (SPECROM)
LowerPrintColumn = $5C8A

;; The lines until the screen asks `scroll?`, and 1.
;; Also: SCR_CT (SPECROM)
ScrollCount = $5C8C

;; The colors that statements set.
;; Also: ATTR_P (SPECROM)
PermanentColors = $5C8D

;; The bits of the colors that stay as they are on the screen, for 8.
;; Also: MASK_P (SPECROM)
PermanentMask = $5C8E

;; The colors in use now.
;; Also: ATTR_T (SPECROM)
TemporaryColors = $5C8F

;; The bits that stay as they are now.
;; Also: MASK_T (SPECROM)
TemporaryMask = $5C90

;; INVERSE, OVER and the color 9, from <OVER_TEMPORARY> to <PAPER9_PERMANENT>.
;; Also: P_FLAG (SPECROM)
PrintFlags = $5C91
;; Bit 0 of <PrintFlags>. OVER, now.
OVER_TEMPORARY = 0
;; Bit 1 of <PrintFlags>. OVER.
OVER_PERMANENT = 1
;; Bit 2 of <PrintFlags>. INVERSE, now.
INVERSE_TEMPORARY = 2
;; Bit 3 of <PrintFlags>. INVERSE.
INVERSE_PERMANENT = 3
;; Bit 4 of <PrintFlags>. INK 9, now.
INK9_TEMPORARY = 4
;; Bit 5 of <PrintFlags>. INK 9.
INK9_PERMANENT = 5
;; Bit 6 of <PrintFlags>. PAPER 9, now.
PAPER9_TEMPORARY = 6
;; Bit 7 of <PrintFlags>. PAPER 9.
PAPER9_PERMANENT = 7

;; The six numbers of the calculator's memory.
;; Also: MEMBOT (SPECROM)
CalculatorCells = $5C92

;; The digits of a number that is printed, one to a byte. It is a part of <CalculatorCells>.
DigitBuffer = $5CA1

;; How many digits there are. It is a part of <CalculatorCells>.
DigitCount = $5CAB

;; How many of the digits are before the point. It is a part of <CalculatorCells>.
PointPlace = $5CAC

;; Where a non-maskable interrupt was meant to go.
;; Also: NMIADD (SPECROM)
NmiRoutine = $5CB0

;; The last byte that BASIC uses.
;; Also: RAMTOP (SPECROM)
LastRamByte = $5CB2

;; The last byte of RAM.
;; Also: P_RAMT (SPECROM)
LastPhysicalByte = $5CB4

;; The channels, at the start.
ChannelData = $5CB6
