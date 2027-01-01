; rom: $0000-$1FFF sha256=14ad84f4243efcd41587ff46ab932d11087043e8d455a1ed2a227b9657828dfa
; rom: $0000-$1FFF sha256=eadcbff4479cd88013286ef3111312333112fcd8895c23138bc2d1ca495269f8
; data: $0017-$0017
; data: $0025-$0027
; data: $0065-$0065
; data: $007E-$01FB
; data: $02F5-$02F5
; data: $03A7-$03A7
; data: $0562-$0575
; data: $0889-$0889
; data: $0AF0-$0AF1
; data: $0C29-$0CB9
; data: $0CDB-$0CDB
; data: $0CDD-$0CDD
; data: $0D16-$0D1C
; data: $0D4C-$0D4C
; data: $0D9B-$0D9B
; data: $0DA3-$0DA4
; data: $0DB1-$0DB2
; data: $0DCA-$0DCB
; data: $0DCD-$0DD2
; data: $0DEC-$0DEE
; data: $0E41-$0E46
; data: $0E59-$0E59
; data: $0E5B-$0E66
; data: $0E69-$0E69
; data: $0EAE-$0EAE
; data: $0EE8-$0EE8
; data: $0F22-$0F22
; data: $0F6A-$0F7B
; data: $0F96-$0F97
; data: $10D1-$10D2
; data: $110F-$111B
; data: $1232-$1232
; data: $1363-$1364
; data: $14E1-$14E4
; data: $14EC-$14F2
; data: $150D-$1512
; data: $1526-$1527
; data: $154A-$154B
; data: $1552-$1556
; data: $155B-$1588
; data: $15C8-$15C8
; data: $15DC-$15E5
; data: $15EA-$15EB
; data: $15F0-$15F0
; data: $15F6-$160D
; data: $1619-$161C
; data: $1651-$1653
; data: $1881-$1881
; data: $1915-$199C
; data: $1A83-$1A8F
; data: $1A96-$1A9E
; data: $1B52-$1B53
; data: $1BA3-$1BA3
; data: $1C38-$1C44
; data: $1C47-$1C4C
; data: $1C4E-$1C59
; data: $1C5C-$1C8E
; data: $1C9A-$1C9A
; data: $1CA5-$1CA7
; data: $1CAA-$1CAE
; data: $1CB0-$1CB3
; data: $1CBB-$1CCF
; data: $1CD2-$1D16
; data: $1D19-$1D33
; data: $1D35-$1D3C
; data: $1D3F-$1D48
; data: $1D4A-$1D6C
; data: $1D6F-$1D74
; data: $1D7C-$1D88
; data: $1D8A-$1DC2
; data: $1DC5-$1DD2
; data: $1DD5-$1DD9
; data: $1DDC-$1DE1
; data: $1DE3-$1DEA
; data: $1DEE-$1DFD
; data: $1DFF-$1FFF
; equate: FastPort
; equate: KeyboardPort
; equate: PrinterPort
; equate: TapePort
;; The names of the ZX81's ROM, versions 2 and 3, $0000-$1FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Bit 0 of <DisplayFlags>. There is a new key in <LastKey>.
KEY_PRESSED = 0

;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0

;; Bit 0 of <AssignmentFlags>. The whole string is assigned to, so that it can get another length.
WHOLE_STRING = 0

;; Bit 2 of <Flags>. A key gives its letter, not its keyword.
LETTER_MODE = 2

;; Bit 5 of <AssignmentFlags>. INPUT waits for an answer.
INPUT_MODE = 5

;; Bit 6 of <AssignmentFlags>. It is to be a number. This is the place of <IS_NUMBER>.
INPUT_NUMERIC = 6

;; Bit 6 of <Flags>. The last expression or variable is a number, not a string.
IS_NUMBER = 6

;; Bit 7 of <PrinterColumn>. The line is empty.
BUFFER_EMPTY = 7

;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; Bit 7 of <Flags>. The program runs. Otherwise a line's syntax is checked.
RUNNING = 7

;; Bit 7 of <DisplayFlags>. The picture is made while the program runs.
SLOW_NOW = 7

;; The lines, and the first one as <PrintLine> counts them, down to 1 for the last.
TEXT_LINES = 24

;; The first column, as <PrintColumn> counts them: down to 2 for the last, and 1 when the line is full.
COLUMN_0 = 33

;; The keys but for SHIFT.
KEYS = 39

;; An operator's operands are numbers. It has the place of <IS_NUMBER>.
NUMERIC_OPERANDS = 64

;; Ends a line of the screen's text or of the program. It is also the Z80's `HALT`, for the picture.
NEWLINE = 118

;; The five bytes of a number follow, which don't show.
NUMBER_FOLLOWS = 126

;; The cursor in the edited line.
CURSOR_CODE = 127

;; Marks the last character of a word, or of a program's name.
LAST_CHARACTER = 128

;; An operator's result is a number.
NUMERIC_RESULT = 128

;; The byte after the variables.
VARIABLES_END = 128

;; The digit 0 while a number is printed; bits 7 and 4 are set in each.
ZERO_DIGIT = 144

;; A variable's kind in its first byte: 011 for a number whose name has one letter, 101 for one with more, 111 for the
;; variable of a FOR, 010 for a string, 100 for an array of numbers and 110 for one of characters. The other bits are
;; the first letter's.
VARIABLE_KIND = 224

.scope CalcOp

JUMP_TRUE = 0

SUBTRACT = 3

ADD = 15

NEGATE = 24

JUMP = 47

LOOP = 49

END = 52

DO_B = 55

.endscope

.scope Key

UP = 112

KL_MODE = 120

.endscope

.scope SyntaxClass

NONE = 0

.endscope

.scope Token

RND = 64

QUOTES = 192

LPRINT = 225

LIST = 240

.endscope


;; Starts the computer when it is switched on.
;; See: <NewStatement>
;; Also: START (ZX81ROM)
Start = $00

;; Reports an error, whose code follows the `RST $08`. It doesn't return.
;;
;; <ErrorPosition> becomes the place that BASIC is at, where the editor shows an S if the line has the error.
;; Also: ERROR_1 (ZX81ROM)
Restart08 = $08

;; Prints a character on the screen or the printer.
;; In: A = the character
;; See: <PrintCharacter>
;; Also: PRINT_A (ZX81ROM)
Restart10 = $10

;; Gets BASIC's current character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: GET_CHAR (ZX81ROM)
Restart18 = $18

.scope Restart18

;; Also: TEST_SP (ZX81ROM)
Test = $1C

.endscope


;; Goes to BASIC's next character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: NEXT_CHAR (ZX81ROM)
Restart20 = $20

;; Runs the calculator's program that follows the `RST $28`, up to its <CalcOp::END>.
;; Also: FP_CALC (ZX81ROM)
Restart28 = $28

;; The calculator's operation that ends its program: goes on with the machine code after it.
;; Also: END_CALC (ZX81ROM)
EndCalculation = $2B

;; Makes room at the end of the workspace.
;; In: BC = the count of bytes
;; Out: DE = the first of them; HL = the last
;; Also: BC_SPACES (ZX81ROM)
Restart30 = $30

;; The interrupt, at the end of each line of the picture's dots.
;;
;; The Z80 runs the copy of <DisplayFile> from $C000 as the ULA shows it, a <NEWLINE> being a `HALT`, and bit 6 of its
;; refresh address, once it is 0, interrupts. C counts the 8 lines of a character and B the lines of text.
;; In: B = the lines of text left; C = the lines of dots left in this one; HL = the line's text; A = the
;; refresh address that a line starts with; the return address = the text after the <NEWLINE>
;; Also: INTERRUPT (ZX81ROM)
Interrupt = $38

.scope Interrupt

;; Also: WAIT_INT (ZX81ROM)
Show = $41

;; Also: SCAN_LINE (ZX81ROM)
SameText = $45

.endscope


;; Goes to the next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: CH_ADD_1 (ZX81ROM)
AdvanceText = $49

.scope AdvanceText

;; Also: CURSOR_SO (ZX81ROM)
SkipCursor = $4C

;; Makes HL the place that BASIC is at.
;; Also: TEMP_PTR (ZX81ROM)
SetPointer = $4D

.endscope


;; Goes on with an error, with the address of its code on the stack.
;; Also: ERROR_2 (ZX81ROM)
ReportError = $56

;; Reports an error, by going to what <ErrorStack> points to, with an empty calculator's stack.
;; In: L = the error's code
;; Also: ERROR_3 (ZX81ROM)
ReportErrorInL = $58

;; The ULA's interrupt, once a line of the border: counts the lines in AF', and after the last makes the picture's next
;; part.
;; Also: NMI (ZX81ROM)
Nmi = $66

.scope Nmi

;; Also: NMI_RET (ZX81ROM)
Return = $6D

;; Also: NMI_CONT (ZX81ROM)
Lines = $6F

.endscope


;; The characters of the keys, by their number from <DecodeKey> less 1.
PlainKeys = $7E

;; The characters of the keys with SHIFT.
ShiftedKeys = $A5

;; The functions, after the key FUNCTION.
FunctionKeys = $CC

;; The graphics of the keys with SHIFT that have a word on them, from the fifth on. The other keys give their characters
;; inverse.
GraphicKeys = $F3

;; The ZX Printer.
PrinterPort = $FB

;; When written, stops the NMIs.
FastPort = $FD

;; When read, the keyboard's half rows, which the address's high byte chooses, in bits 4 to 0; bit 6 is 0 for a 60 Hz
;; television, and bit 7 is the tape's signal. That also starts the picture's vertical pulse, unless there are NMIs.
;; When written, starts the NMIs.
KeyboardPort = $FE

;; Any port, when written, ends the vertical pulse, which is also what goes to the tape.
TapePort = $FF

;; The words of the tokens: those from <Token::QUOTES> on, and then those from <Token::RND> on. <FindToken> looks for
;; them after the first byte.
Words = $0111

;; Goes to the next byte that <SaveStatement> or <LoadStatement> has to do, or, after the last one, ends the statement.
;; In: HL = the byte's address
;; Out: HL = the next one's
AdvanceOnTape = $01FC

;; Goes back to SLOW, if that is wanted and the machine can do it.
;;
;; A ZX80 with this ROM can't: it has no NMIs. The routine counts them for a moment to find out.
;; Also: SLOW_FAST (ZX81ROM)
RestoreSpeed = $0207

.scope RestoreSpeed

;; Also: LOOP_11 (ZX81ROM)
Wait = $0216

;; Also: NO_SLOW (ZX81ROM)
OnlyFast = $0226

.endscope


;; Makes pictures, and reads the keyboard before each. In SLOW, it goes on with the program as soon as the first border
;; starts.
;;
;; In FAST it returns when a key is pressed; in SLOW that only sets <KEY_PRESSED>. In both it returns when
;; <FrameCounter> has counted down for PAUSE.
;; Also: DISPLAY_1 (ZX81ROM)
ShowPictures = $0229

.scope ShowPictures

;; The high bit of <FrameCounter> isn't part of the count: it is set but for a PAUSE.
;; Also: DISPLAY_P (ZX81ROM)
CountFrame = $022D

;; Also: ANOTHER (ZX81ROM)
Counting = $0237

;; Also: OVER_NC (ZX81ROM)
StoreCount = $0239

;; Also: DISPLAY_2 (ZX81ROM)
ReadKeys = $023E

;; Also: NO_KEY (ZX81ROM)
SetDebounce = $0264

;; Also: LOOP_B (ZX81ROM)
Wait = $026A

.endscope


;; Makes a border, and goes on where it was called from when it is over.
;; In: HL = the address, in the copy from $C000, of a <NEWLINE>
;; Also: DISPLAY_3 (ZX81ROM)
MakeBorder = $0292

.scope MakeBorder

;; Also: DISPLAY_4 (ZX81ROM)
WithoutProgram = $02A9

.endscope


;; Runs lines of the picture's text. The `RET` of <Interrupt> ends them.
;; In: A = the refresh address at the start, which says when the first line ends; HL = the text; B = its lines; C = the
;; lines of dots of the first one
;; Also: DISPLAY_5 (ZX81ROM)
RunText = $02B5

;; Reads the keyboard, which also starts the picture's vertical pulse, and whether the television has 50 or 60 pictures
;; a second.
;; Out: L = the half rows with a key down, 0 for one; H = the keys' places in them, 0 for one, from bit 1 on, with SHIFT
;; in bit 0; <MarginLines> = the lines of a border
;; Also: KEYBOARD (ZX81ROM)
ReadKeyboard = $02BB

.scope ReadKeyboard

;; Also: EACH_LINE (ZX81ROM)
NextRow = $02C5

.endscope


;; Stops a picture that is made in SLOW, for what needs the time. <RestoreSpeed> goes back.
;; Keeps: B, C, DE, HL
;; Also: SET_FAST (ZX81ROM)
SetFast = $02E7

;; Reports a SAVE without a name.
;; Also: REPORT_F (ZX81ROM)
NoName = $02F4

;; The statement SAVE: writes the program and its variables, with the screen and BASIC's variables.
;; Errors: No name, BREAK
;; Also: SAVE (ZX81ROM)
SaveStatement = $02F6

.scope SaveStatement

;; Also: HEADER (ZX81ROM)
NextWait = $02FF

;; Also: DELAY_1 (ZX81ROM)
Delay = $0304

;; Also: OUT_NAME (ZX81ROM)
NextCharacter = $030B

;; Also: OUT_PROG (ZX81ROM)
NextByte = $0316

.endscope


;; Writes a byte to the tape, from bit 7 on.
;; In: HL = its address
;; Keeps: D, HL
;; Also: OUT_BYTE (ZX81ROM)
SaveByte = $031E

.scope SaveByte

;; Also: EACH_BIT (ZX81ROM)
NextBit = $0320

;; Also: PULSES (ZX81ROM)
NextPulse = $0329

;; Also: DELAY_2 (ZX81ROM)
WaitHigh = $032D

;; Also: BREAK_2 (ZX81ROM)
CheckBreak = $0332

;; Also: DELAY_3 (ZX81ROM)
WaitLow = $0336

;; Also: DELAY_4 (ZX81ROM)
WaitAfterBit = $033B

.endscope


;; The statement LOAD: reads the next program from the tape, or the one with a name.
;;
;; When a program has begun, the memory of the old one is gone, so BREAK or a tape that ends early starts BASIC anew.
;; Also: LOAD (ZX81ROM)
LoadStatement = $0340

.scope LoadStatement

;; Also: NEXT_PROG (ZX81ROM)
NextProgram = $0347

;; Reads a byte from the tape.
;; Out: C = the byte
;; Also: IN_BYTE (ZX81ROM)
LoadByte = $034C

;; Also: NEXT_BIT (ZX81ROM)
NextBit = $034E

;; Also: BREAK_3 (ZX81ROM)
WaitForPulse = $0350

;; Also: RESTART (ZX81ROM)
Restart = $0361

;; Also: IN_NAME (ZX81ROM)
NextCharacter = $0366

;; Also: MATCHING (ZX81ROM)
Matches = $0371

;; Also: IN_PROG (ZX81ROM)
NextByte = $037B

;; Also: GET_BIT (ZX81ROM)
CountPulses = $0385

;; Also: TRAILER (ZX81ROM)
High = $0388

;; Also: COUNTER (ZX81ROM)
NextReading = $038A

;; Also: BIT_DONE (ZX81ROM)
HaveBit = $039C

;; Also: BREAK_4 (ZX81ROM)
Break = $03A2

.endscope


;; Reports BREAK, with the code for one during a tape or the printer.
;; Also: REPORT_D (ZX81ROM)
ReportBreak = $03A6

;; Evaluates a program's name after SAVE or LOAD. While a line is checked it returns to the caller of its caller.
;; Out: DE = the name, whose last character has bit 7 set; HL = its last character; carry = set for no name
;; Also: NAME (ZX81ROM)
GetName = $03A8

;; The statement NEW: clears the memory up to <MemoryEnd>, and starts BASIC again.
;; Also: NEW (ZX81ROM)
NewStatement = $03C3

.scope NewStatement

;; Looks for the end of RAM.
;; In: BC = the last address to try
;; Also: RAM_CHECK (ZX81ROM)
TestRam = $03CB

;; Also: RAM_FILL (ZX81ROM)
Fill = $03CF

;; Also: RAM_READ (ZX81ROM)
NextByte = $03D5

;; Also: SET_TOP (ZX81ROM)
SetTop = $03E2

;; Starts BASIC with no program.
;; Also: INITIAL_ (ZX81ROM)
StartBasic = $03E5

;; Also: LINE (ZX81ROM)
NextLine = $0408

.endscope


;; Starts an empty line.
;; Also: N_L_ONLY (ZX81ROM)
NewLine = $0413

.scope NewLine

;; Shows the program from <TopLine> on, so that <EditedLine> is in it.
;; Also: UPPER (ZX81ROM)
ListProgram = $0419

;; Also: ADDR_TOP (ZX81ROM)
FindTop = $042D

;; Also: LIST_TOP (ZX81ROM)
List = $0433

.endscope


;; The key down: goes to the next line of the program.
;; Also: DOWN_KEY (ZX81ROM)
DownKey = $0454

.scope DownKey

;; Sets a variable to the program's line after its own.
;; In: HL = the variable
;; Also: INC_LINE (ZX81ROM)
NextLine = $0457

;; Sets a variable with a line's number, and shows the program again.
;; In: HL = the variable's second byte; DE = the number
;; Also: KEY_INPUT (ZX81ROM)
SetLine = $0464

.endscope


;; Starts an empty line for INPUT, or after EDIT.
;; Also: EDIT_INP (ZX81ROM)
EditInput = $046F

.scope EditInput

;; Takes the numbers out of the line, shows it, and waits for a key.
;; Also: LOWER (ZX81ROM)
Lower = $0472

;; Also: EACH_CHAR (ZX81ROM)
NextCharacter = $0475

;; Also: END_LINE (ZX81ROM)
TestEnd = $0482

;; Also: EDIT_LINE (ZX81ROM)
Check = $0487

;; Also: EDIT_ROOM (ZX81ROM)
Show = $048A

;; Also: FREE_LINE (ZX81ROM)
FindStart = $04B1

;; Shows the line and gets the next key.
;; Also: DISPLAY_6 (ZX81ROM)
WaitForKey = $04C1

;; Also: SLOW_DISP (ZX81ROM)
Wait = $04CF

;; Also: MODE_SORT (ZX81ROM)
TestMode = $04DF

;; Also: FUNC_BASE (ZX81ROM)
Function = $04F2

;; Also: FETCH_1 (ZX81ROM)
Graphics = $04F7

;; Also: TABLE_ADD (ZX81ROM)
GetFromTable = $0505

;; Also: FETCH_2 (ZX81ROM)
Normal = $0508

;; Also: FETCH_3 (ZX81ROM)
Get = $0515

;; Also: TEST_CURS (ZX81ROM)
TestKey = $0516

;; Also: ENTER (ZX81ROM)
Enter = $051B

;; Also: BACK_NEXT (ZX81ROM)
Back = $0523

;; Also: ADD_CHAR (ZX81ROM)
Insert = $0526

;; Also: K_L_KEY (ZX81ROM)
EndGraphics = $052B

;; Also: KEY_SORT (ZX81ROM)
GoToKeyRoutine = $052D

.endscope


;; Finds whether a key without SHIFT gives a keyword or a letter, by the text before the cursor: K or L mode.
;; Out: HL = the cursor's address; Flags = <LETTER_MODE>
;; Also: CURSOR (ZX81ROM)
SetLetterMode = $0537

.scope SetLetterMode

;; Also: K_MODE (ZX81ROM)
KeywordMode = $0540

;; Also: TEST_CHAR (ZX81ROM)
NextCharacter = $0544

;; Also: L_MODE (ZX81ROM)
LetterMode = $0556

.endscope


;; Takes a byte out of the line.
;; In: HL = the byte
;; Also: CLEAR_ONE (ZX81ROM)
DeleteOne = $055C

;; The routines for the keys from <Key::UP> on, which give no character.
EditKeyRoutines = $0562

;; The key left: exchanges the cursor and the character before it.
;; Also: LEFT_KEY (ZX81ROM)
LeftKey = $0576

;; The key right: exchanges the cursor and the character after it.
;; Also: RIGHT_KEY (ZX81ROM)
RightKey = $057F

.scope RightKey

;; Also: GET_CODE (ZX81ROM)
Store = $0588

;; Also: ENDED_1 (ZX81ROM)
Back = $0589

.endscope


;; The key RUBOUT: takes out the character before the cursor.
;; Also: RUBOUT (ZX81ROM)
RuboutKey = $058B

;; Finds the character before the cursor, or ends the key's routine if the cursor is the line's first character.
;; In: HL = the cursor's address
;; Out: HL = the character's address
;; Also: LEFT_EDGE (ZX81ROM)
FindCharacterBefore = $0593

.scope FindCharacterBefore

;; Also: ENDED_2 (ZX81ROM)
Back = $059D

.endscope


;; The key up: goes to the line before in the program.
;; Also: UP_KEY (ZX81ROM)
UpKey = $059F

;; The keys that change the cursor's mode: GRAPHICS sets 4, FUNCTION 1 and the code <Key::KL_MODE> 0.
;; Also: FUNCTION (ZX81ROM)
ModeKey = $05AF

;; Goes on with the line before, for <LineBefore::GetLineNumber>.
LineBefore = $05B7

.scope LineBefore

;; Gets a line's number.
;; In: HL = the line; DE = the line before
;; Out: DE = the number, or that of the line before if HL is past the last line
;; Also: LINE_NO (ZX81ROM)
GetLineNumber = $05BB

.endscope


;; The key EDIT: copies the program's current line to the edited one, or empties the line during INPUT.
;; Also: EDIT_KEY (ZX81ROM)
EditKey = $05C4

;; The key NEWLINE: checks the line. Then it goes to the program, runs as a command or is the answer to INPUT.
;; Also: N_L_KEY (ZX81ROM)
NewLineKey = $060C

.scope NewLineKey

;; Also: STK_UPPER (ZX81ROM)
NotInput = $0626

;; Also: NOW_SCAN (ZX81ROM)
Check = $0629

;; Also: N_L_INP (ZX81ROM)
Answer = $064E

;; Also: TEST_NULL (ZX81ROM)
TestEmpty = $0661

;; Also: N_L_NULL (ZX81ROM)
TestZero = $0664

;; Runs the program from the line at HL on, after the statement at DE.
;; Also: NEXT_LINE (ZX81ROM)
RunLine = $066C

;; Also: STOP_LINE (ZX81ROM)
Stop = $06AE

;; Also: CONTINUE (ZX81ROM)
SetContinue = $06CA

;; Also: REPORT (ZX81ROM)
Report = $06D1

.endscope


;; Puts the edited line into the program, in place of one with the same number. A line with nothing but a number only
;; takes the old one out.
;; In: BC = the number; TextPointer = the text after it
;; Errors: Out of memory
;; Also: N_L_LINE (ZX81ROM)
StoreLine = $06E0

.scope StoreLine

;; Also: COPY_OVER (ZX81ROM)
Insert = $0705

.endscope


;; The statement LLIST: lists the program on the printer.
;; Also: LLIST (ZX81ROM)
LlistStatement = $072C

.scope LlistStatement

;; The statement LIST: lists the program, from a line or from the start.
;; Also: LIST (ZX81ROM)
ListStatement = $0730

;; Lists the program from the line at HL. When the screen is full, the error Out of screen ends it.
;; Also: LIST_PROG (ZX81ROM)
List = $073E

;; Also: UNTIL_END (ZX81ROM)
NextLine = $0740

.endscope


;; Lists a line. At the program's end it returns to what called the routine that called this one.
;; In: HL = the line; E = 1 if the lines before it were before the current one
;; Out: HL = the next line; E = 0 if the line is after the current one, 1 if it is before it
;; Also: OUT_LINE (ZX81ROM)
ListLine = $0745

.scope ListLine

;; Also: TEST_END (ZX81ROM)
HaveMarker = $0755

;; Lists a line's text at HL, for the edited line too.
;; Also: COPY_LINE (ZX81ROM)
Text = $0766

;; Also: MORE_LINE (ZX81ROM)
NextCharacter = $076D

;; Also: TEST_NUM (ZX81ROM)
AfterError = $077C

;; Also: NOT_TOKEN (ZX81ROM)
Print = $079A

;; Prints the cursor: K or L, or F or G in those modes.
;; Also: OUT_CURS (ZX81ROM)
Cursor = $079D

;; Also: FLAGS_2 (ZX81ROM)
AddMode = $07AA

.endscope


;; Goes past a number's hidden form.
;; In: HL = the byte after the character; A = the character
;; Out: HL = the one after the number, if A was <NUMBER_FOLLOWS>; zero = set if it was
;; Keeps: A, BC, DE
;; Also: NUMBER (ZX81ROM)
SkipNumber = $07B4

;; Finds a key's number and character.
;; In: BC = the keys as <ReadKeyboard> gives them
;; Out: carry = clear if more than one key is down; E = the key's number, from 1 on, with <KEYS> more for SHIFT; D = 0;
;; HL = its character's address
;; Also: DECODE (ZX81ROM)
DecodeKey = $07BD

.scope DecodeKey

;; Also: KEY_LINE (ZX81ROM)
NextBit = $07C7

.endscope


;; Prints the character for a digit that is a 0 at a number's start, if there is to be one.
;; In: E = the character, or $FF for none
;; Also: LEAD_SP (ZX81ROM)
PrintLeadingSpace = $07DC

;; Prints a digit of a number, or for a 0 at its start what E says.
;; In: HL = the number; BC = the digit's place: -1000, -100 or -10; E = a space, `0` or $FF
;; Out: HL = what is left; E = `0` once a digit is printed
;; Also: OUT_DIGIT (ZX81ROM)
PrintPlace = $07E1

.scope PrintPlace

;; Also: DIGIT_INC (ZX81ROM)
Subtract = $07E2

.endscope


;; Prints a digit, or a letter from 10 on.
;; In: A = its value
;; Also: OUT_CODE (ZX81ROM)
PrintDigit = $07EB

.scope PrintDigit

;; Also: OUT_CH (ZX81ROM)
Print = $07EE

.endscope


;; Prints a character that is no space, for <Restart10>.
;; In: A = the character
;; Keeps: BC, DE, HL
;; Also: PRINT_CH (ZX81ROM)
PrintCharacter = $07F1

.scope PrintCharacter

;; Prints a space, or any character, and leaves <NO_LEADING_SPACE> as it is.
;; Also: PRINT_SP (ZX81ROM)
Space = $07F5

;; Also: LPRINT_A (ZX81ROM)
ToPrinter = $0802

;; Also: PRINT_EXX (ZX81ROM)
Done = $0805

.endscope


;; Puts a character into the screen's text.
;;
;; With little RAM the screen's lines end after their last character, so the text may have to grow.
;; In: A = the character
;; Errors: Out of screen, Out of memory
;; Also: ENTER_CH (ZX81ROM)
PrintOnScreen = $0808

.scope PrintOnScreen

;; Also: TEST_N_L (ZX81ROM)
TestNewLine = $0812

;; Also: TEST_LOW (ZX81ROM)
TestLine = $082C

;; Also: REPORT_5 (ZX81ROM)
OutOfScreen = $0835

;; Also: EXPAND_1 (ZX81ROM)
Grow = $083A

;; Also: WRITE_CH (ZX81ROM)
Store = $083E

;; Also: WRITE_N_L (ZX81ROM)
NextLine = $0847

.endscope


;; Puts a character into <PrinterBuffer>, and prints that if it is full or the character is a <NEWLINE>.
;; In: A = the character
;; Also: LPRINT_CH (ZX81ROM)
PrintOnPrinter = $0851

;; The statement COPY: prints the screen.
;; Errors: BREAK
;; Also: COPY (ZX81ROM)
CopyScreen = $0869

;; Prints <PrinterBuffer>, and empties it.
;; Errors: BREAK
;; Also: COPY_BUFF (ZX81ROM)
PrintBuffer = $0871

.scope PrintBuffer

;; Prints D lines of text from HL on.
;; Also: COPY_D (ZX81ROM)
PrintLines = $0876

;; Also: COPY_LOOP (ZX81ROM)
NextLine = $087A

;; Also: COPY_TIME (ZX81ROM)
NextRow = $087D

;; Also: COPY_BRK (ZX81ROM)
WaitForPaper = $0880

;; Also: REPORT_D2 (ZX81ROM)
Break = $0888

;; Also: COPY_CONT (ZX81ROM)
TestPrinter = $088A

;; Also: COPY_NEXT (ZX81ROM)
NextCharacter = $089C

;; Also: COPY_BITS (ZX81ROM)
NextDot = $08B5

;; Also: COPY_WAIT (ZX81ROM)
WaitForDot = $08BA

;; Also: COPY_N_L (ZX81ROM)
WaitForEnd = $08C7

;; Also: COPY_END (ZX81ROM)
Done = $08DE

.endscope


;; Empties <PrinterBuffer>.
;; Also: CLEAR_PRB (ZX81ROM)
ClearPrinterBuffer = $08E2

.scope ClearPrinterBuffer

;; Also: PRB_BYTES (ZX81ROM)
NextByte = $08E9

.endscope


;; Sets the place for PRINT, from a line and a column.
;; In: B = the line; C = the column
;; Errors: Out of screen, Integer out of range, Out of memory
;; Also: PRINT_AT (ZX81ROM)
SetPosition = $08F5

.scope SetPosition

;; Does it for the line TEXT_LINES-1-A.
;; Also: TEST_VAL (ZX81ROM)
SetLine = $08FA

;; Also: WRONG_VAL (ZX81ROM)
TestColumn = $0905

;; Sets the place from a line and a column that count down, for the printer or the screen.
;; In: B = the line; C = the column
;; Also: SET_FIELD (ZX81ROM)
SetPlace = $090B

.endscope


;; Sets the place on the screen, and puts spaces into the line up to it, if it ends before.
;; In: B = the line, from 24 down; C = the column, from 33 down
;; Out: HL = PrintAddress = the place
;; Errors: Out of memory
;; Also: LOC_ADDR (ZX81ROM)
SetScreenPosition = $0918

.scope SetScreenPosition

;; Also: LOOK_BACK (ZX81ROM)
NextBack = $0927

;; Also: EXPAND_2 (ZX81ROM)
NextSpace = $0940

.endscope


;; Prints a word of BASIC. A space goes before an operator or a statement that starts with a letter, and after a word
;; that ends with a letter, a digit or a dollar sign, but for RND, INKEY$ and PI.
;; In: A = the token
;; Also: TOKENS (ZX81ROM)
PrintToken = $094B

.scope PrintToken

;; Also: ALL_CHARS (ZX81ROM)
NextCharacter = $0959

;; Also: TRAIL_SP (ZX81ROM)
Space = $096D

.endscope


;; Finds a token's word.
;; In: A = the token
;; Out: BC = the word; carry = set if a space goes before it: it is an operator or a statement, and starts with a letter
;; Keeps: DE, HL
;; Also: TOKEN_ADD (ZX81ROM)
FindToken = $0975

.scope FindToken

;; Also: TEST_HIGH (ZX81ROM)
TestWord = $097F

;; Also: WORDS (ZX81ROM)
NextCharacter = $0985

;; Also: COMP_FLAG (ZX81ROM)
HaveKind = $0992

;; Also: FOUND (ZX81ROM)
Found = $0993

.endscope


;; Makes room for a byte.
;; In: HL = the byte that the room goes before
;; Out: HL = the byte before the room; DE = the room
;; Errors: Out of memory
;; Also: ONE_SPACE (ZX81ROM)
MakeOneSpace = $099B

.scope MakeOneSpace

;; Makes room in one of the areas, by moving all that follows up to the calculator's stack.
;; In: HL = the byte that the room goes before; BC = how many bytes
;; Out: HL = the byte before the room; DE = the room's last byte; BC = 0
;; Errors: Out of memory
;; Also: MAKE_ROOM (ZX81ROM)
MakeRoom = $099E

.endscope


;; Changes the pointers from <DisplayFile> to <CalculatorTop> that are past a place, as what follows it moves.
;; In: HL = the place; BC = by how much, which can be negative
;; Out: HL = the place; DE = the old end of the calculator's stack; BC = the bytes from the one to the other, both
;; included
;; Also: POINTERS (ZX81ROM)
MovePointers = $09AD

.scope MovePointers

;; Also: NEXT_PTR (ZX81ROM)
Next = $09B4

;; Also: PTR_DONE (ZX81ROM)
PointerDone = $09C8

.endscope


;; Finds a line, or the first one after it.
;; In: HL = the number
;; Out: HL = the line; DE = the one before, or the program's start; BC = the number; zero = set if it has that number
;; Also: LINE_ADDR (ZX81ROM)
FindLine = $09D8

.scope FindLine

;; Also: NEXT_TEST (ZX81ROM)
NextLine = $09DE

.endscope


;; Compares a line's number, and leaves HL at the line.
;; In: HL = the line; BC = the number
;; Out: zero = set if it is the one; carry = set if the line's is lower
;; Keeps: BC, DE
;; Also: CP_LINES (ZX81ROM)
CompareLineNumber = $09EA

;; Finds the end of a line or a variable.
;; In: HL = the line or the variable
;; Out: DE = the next one; BC = the length; HL = as it was
;; Also: NEXT_ONE (ZX81ROM)
FindNext = $09F2

.scope FindNext

;; Also: NEXT_FIVE (ZX81ROM)
NumberLength = $0A01

;; Also: NEXT_LETT (ZX81ROM)
NextLetter = $0A08

;; Also: LINES (ZX81ROM)
Line = $0A0F

;; Also: BIT_5_NIL (ZX81ROM)
WithLength = $0A10

;; Also: NEXT_ADD (ZX81ROM)
Add = $0A15

.endscope


;; Subtracts two addresses.
;; In: HL = the higher; DE = the lower
;; Out: BC = HL - DE; HL and DE = exchanged
;; Also: DIFFER (ZX81ROM)
GetDistance = $0A17

;; Clears the editor's lines of the screen, and sets the place for PRINT to the start of the second of them, below an
;; empty line.
;; Also: LINE_ENDS (ZX81ROM)
ClearLowerLines = $0A1F

;; The statement CLS: clears the screen.
;;
;; With less than 3.25K of RAM its lines become empty, and otherwise they get all their spaces.
;; Also: CLS (ZX81ROM)
ClearScreen = $0A2A

.scope ClearScreen

;; Clears the lowest B lines.
;; Also: B_LINES (ZX81ROM)
ClearLines = $0A2C

;; Also: CLEAR_LOC (ZX81ROM)
NextSpace = $0A42

;; Also: COLLAPSED (ZX81ROM)
Collapse = $0A52

;; Takes the bytes from DE up to HL out of an area.
;; In: DE = the first byte; HL = the first one that stays
;; Out: HL = the place where they were
;; Also: RECLAIM_1 (ZX81ROM)
ReclaimUpTo = $0A5D

;; Takes bytes out of an area, by moving down all that follows them.
;; In: HL = the first byte; BC = how many
;; Out: HL = the place where they were
;; Also: RECLAIM_2 (ZX81ROM)
Reclaim = $0A60

.endscope


;; Gets the number at the start of the edited line, unless that is the answer to INPUT.
;; Out: BC = the number, or 0 if there is none; TextPointer = after it; zero = clear for INPUT
;; Errors: Nonsense
;; Also: E_LINE_NO (ZX81ROM)
GetEditedLineNumber = $0A73

.scope GetEditedLineNumber

;; Also: NO_NUMBER (ZX81ROM)
Check = $0A91

.endscope


;; Prints a line's number, with nothing before it.
;; In: BC = the number; one of $8000 and above, for the edited line, is shown as 0
;; Keeps: DE, HL
;; Also: OUT_NUM (ZX81ROM)
PrintLineNumber = $0A98

.scope PrintLineNumber

;; Prints the number of the line at HL, with spaces before it, up to four characters.
;; In: HL = the line
;; Out: HL = the address of its number's low byte
;; Also: OUT_NO (ZX81ROM)
PrintAtHl = $0AA5

;; Also: THOUSAND (ZX81ROM)
Thousands = $0AAD

;; Also: UNITS (ZX81ROM)
Ones = $0ABF

.endscope


;; Returns from the routine that calls it, if the program isn't running.
;; Also: UNSTACK_Z (ZX81ROM)
ReturnUnlessRunning = $0AC5

;; The statement LPRINT.
;; Also: LPRINT (ZX81ROM)
LprintStatement = $0ACB

.scope LprintStatement

;; The statement PRINT.
;; Also: PRINT (ZX81ROM)
PrintStatement = $0ACF

;; Prints an item: AT, TAB or an expression, or does what a `;` or a `,` before it asks for.
;; Also: PRINT_1 (ZX81ROM)
NextItem = $0AD5

;; Also: NOT_AT (ZX81ROM)
TestTab = $0AFA

;; Also: TAB_TEST (ZX81ROM)
ToColumn = $0B1E

;; Also: NOT_TAB (ZX81ROM)
Expression = $0B31

;; Also: PRINT_ON (ZX81ROM)
AfterItem = $0B37

;; Also: SPACING (ZX81ROM)
Separator = $0B44

.endscope


;; Goes on with <LprintStatement::AfterItem> in place of its caller if the program isn't running.
;; Also: SYNTAX_ON (ZX81ROM)
OnlyWhenRunning = $0B4E

;; Prints the value of an expression, if the program runs.
;; Also: PRINT_STK (ZX81ROM)
PrintValue = $0B55

.scope PrintValue

;; Also: PR_STR_1 (ZX81ROM)
Quote = $0B64

;; Also: PR_STR_2 (ZX81ROM)
Print = $0B66

;; Also: PR_STR_3 (ZX81ROM)
NextCharacter = $0B67

;; Prints a string.
;; In: DE = the text; BC = its length
;; Also: PR_STR_4 (ZX81ROM)
String = $0B6B

.endscope


;; Starts a new line, if the program runs.
;; Also: PRINT_END (ZX81ROM)
EndPrint = $0B84

;; Goes to the next half of the line, for a `,`.
;; Also: FIELD (ZX81ROM)
NextField = $0B8B

.scope NextField

;; Also: CENTRE (ZX81ROM)
TestHalf = $0BA4

;; Also: RIGHT (ZX81ROM)
SetColumn = $0BAB

.endscope


;; The statements PLOT and UNPLOT: set or clear a quarter of a character's square, from 0, 0 at the bottom left up to
;; 63, 43.
;; Errors: Integer out of range
;; Also: PLOT_UNP_ (ZX81ROM)
PlotStatement = $0BAF

.scope PlotStatement

;; Also: COLUMNS (ZX81ROM)
HaveRow = $0BC5

;; Also: FIND_ADDR (ZX81ROM)
HaveBit = $0BCA

;; Also: SQ_SAVED (ZX81ROM)
HaveQuarters = $0BD9

;; Also: TABLE_PTR (ZX81ROM)
TestStatement = $0BDA

;; Also: PLOT (ZX81ROM)
Plot = $0BE9

;; Also: UNPLOT (ZX81ROM)
Store = $0BEB

;; Also: PLOT_END (ZX81ROM)
Print = $0BF1

.endscope


;; Takes two numbers off the calculator's stack.
;; Out: B = the last one without its sign; D = its sign, 1 or -1; C = the other without its sign; E = its sign
;; Errors: Integer out of range
;; Also: STK_TO_BC (ZX81ROM)
GetCoordinates = $0BF5

;; Takes a number off the calculator's stack.
;; Out: A = the number without its sign; C = 1 or -1, its sign
;; Errors: Integer out of range
;; Also: STK_TO_A (ZX81ROM)
GetSignedByte = $0C02

;; The statement SCROLL: moves the screen up by a line, and sets the place for PRINT to its last one.
;; Also: SCROLL (ZX81ROM)
ScrollStatement = $0C0E

;; The keywords' entries in the table that follows, from <Token::LPRINT> on, each as the distance to it from here.
SyntaxOffsets = $0C29

;; The syntax of LET.
;; Also: P_LET (ZX81ROM)
LetSyntax = $0C48

;; The syntax of GOTO.
;; Also: P_GOTO (ZX81ROM)
GoToSyntax = $0C4B

;; The syntax of IF.
;; Also: P_IF (ZX81ROM)
IfSyntax = $0C4F

;; The syntax of GOSUB.
;; Also: P_GOSUB (ZX81ROM)
GoSubSyntax = $0C54

;; The syntax of STOP.
;; Also: P_STOP (ZX81ROM)
StopSyntax = $0C58

;; The syntax of RETURN.
;; Also: P_RETURN (ZX81ROM)
ReturnSyntax = $0C5B

;; The syntax of FOR.
;; Also: P_FOR (ZX81ROM)
ForSyntax = $0C5E

;; The syntax of NEXT.
;; Also: P_NEXT (ZX81ROM)
NextSyntax = $0C66

;; The syntax of PRINT.
;; Also: P_PRINT (ZX81ROM)
PrintSyntax = $0C6A

;; The syntax of INPUT.
;; Also: P_INPUT (ZX81ROM)
InputSyntax = $0C6D

;; The syntax of DIM.
;; Also: P_DIM (ZX81ROM)
DimSyntax = $0C71

;; The syntax of REM.
;; Also: P_REM (ZX81ROM)
RemSyntax = $0C74

;; The syntax of NEW.
;; Also: P_NEW (ZX81ROM)
NewSyntax = $0C77

;; The syntax of RUN.
;; Also: P_RUN (ZX81ROM)
RunSyntax = $0C7A

;; The syntax of LIST.
;; Also: P_LIST (ZX81ROM)
ListSyntax = $0C7D

;; The syntax of POKE.
;; Also: P_POKE (ZX81ROM)
PokeSyntax = $0C80

;; The syntax of RAND.
;; Also: P_RAND (ZX81ROM)
RandSyntax = $0C86

;; The syntax of LOAD.
;; Also: P_LOAD (ZX81ROM)
LoadSyntax = $0C89

;; The syntax of SAVE.
;; Also: P_SAVE (ZX81ROM)
SaveSyntax = $0C8C

;; The syntax of CONT.
;; Also: P_CONT (ZX81ROM)
ContSyntax = $0C8F

;; The syntax of CLEAR.
;; Also: P_CLEAR (ZX81ROM)
ClearSyntax = $0C92

;; The syntax of CLS.
;; Also: P_CLS (ZX81ROM)
ClsSyntax = $0C95

;; The syntax of PLOT.
;; Also: P_PLOT (ZX81ROM)
PlotSyntax = $0C98

;; The syntax of UNPLOT.
;; Also: P_UNPLOT (ZX81ROM)
UnplotSyntax = $0C9E

;; The syntax of SCROLL.
;; Also: P_SCROLL (ZX81ROM)
ScrollSyntax = $0CA4

;; The syntax of PAUSE.
;; Also: P_PAUSE (ZX81ROM)
PauseSyntax = $0CA7

;; The syntax of SLOW.
;; Also: P_SLOW (ZX81ROM)
SlowSyntax = $0CAB

;; The syntax of FAST.
;; Also: P_FAST (ZX81ROM)
FastSyntax = $0CAE

;; The syntax of COPY.
;; Also: P_COPY (ZX81ROM)
CopySyntax = $0CB1

;; The syntax of LPRINT.
;; Also: P_LPRINT (ZX81ROM)
LprintSyntax = $0CB4

;; The syntax of LLIST.
;; Also: P_LLIST (ZX81ROM)
LlistSyntax = $0CB7

;; Checks the syntax of the edited line, or the answer to INPUT.
;;
;; Numbers in it get their hidden forms as they are read. An error goes to where <ErrorStack> says.
;; Errors: Nonsense, Out of memory
;; Also: LINE_SCAN (ZX81ROM)
CheckLine = $0CBA

.scope CheckLine

;; Runs or checks a line's statement, or assigns the answer to INPUT.
;; In: A = the first character
;; Also: LINE_RUN (ZX81ROM)
RunLine = $0CC1

;; The statement STOP.
;; Errors: STOP
;; Also: STOP (ZX81ROM)
StopStatement = $0CDC

;; Runs or checks the statement at <TextPointer>, for IF too.
;; Also: LINE_NULL (ZX81ROM)
RunStatement = $0CDE

.endscope


;; Reads the next item of a statement's syntax: an operand or a character. Each operand's routine returns to it.
;; Also: SCAN_LOOP (ZX81ROM)
NextItem = $0CF4

.scope NextItem

;; Reads the item at HL.
;; Also: GET_PARAM (ZX81ROM)
GetItem = $0CF7

;; Also: SEPARATOR (ZX81ROM)
Separator = $0D10

.endscope


;; The routines for the kinds of operands, in the order of `SyntaxClass`, each as the distance to it from here.
OperandOffsets = $0D16

;; Checks that a statement ends here. While it runs, this only returns, and otherwise the check of the line is done.
;; Errors: Nonsense
;; Also: CHECK_END (ZX81ROM)
EndOfStatement = $0D1D

.scope EndOfStatement

;; Also: CHECK_2 (ZX81ROM)
TestEnd = $0D22

;; Also: REPORT_C2 (ZX81ROM)
Error = $0D26

.endscope


;; A last operand that is a number or left out, for 0; then the statement's routine.
;; Also: CLASS_3 (ZX81ROM)
NumberOrZero = $0D28

.scope NumberOrZero

;; No operand: the statement ends here, and its routine runs.
;; Also: CLASS_0 (ZX81ROM)
None = $0D2D

;; Operands that the statement's own routine reads. Zero is clear here, by the jump that comes to it.
;; Also: CLASS_5 (ZX81ROM)
Special = $0D2E

;; Also: CLASS_END (ZX81ROM)
GoToRoutine = $0D3A

.endscope


;; A variable to assign to, which need not be there yet.
;; Out: AssignedVariable, StringLength, AssignmentFlags = where and what it is
;; Errors: Variable not found, Subscript wrong, Nonsense
;; Also: CLASS_1 (ZX81ROM)
VariableToAssign = $0D3C

.scope VariableToAssign

;; Also: CLASS_4_2 (ZX81ROM)
Found = $0D3F

;; Also: REPORT_2 (ZX81ROM)
NotFound = $0D4B

;; Also: SET_STK (ZX81ROM)
Exists = $0D4D

;; Also: SET_STRLN (ZX81ROM)
Store = $0D63

;; The statement REM: does nothing.
;; Also: REM (ZX81ROM)
RemStatement = $0D6A

.endscope


;; The expression of LET, and the assignment.
;; Errors: Nonsense, and those of the expression and of <Assign>
;; Also: CLASS_2 (ZX81ROM)
ExpressionToAssign = $0D6B

.scope ExpressionToAssign

;; Reads an expression and assigns it, with the flags in A, where <IS_NUMBER> is the type.
;; Also: INPUT_REP (ZX81ROM)
WithType = $0D6F

.endscope


;; The variable of FOR or NEXT: a letter.
;; Errors: Nonsense
;; Also: CLASS_4 (ZX81ROM)
LoopVariable = $0D85

;; Reads a number.
;; Out: CalculatorStack = the number, if the program runs; A = the next character
;; Errors: Nonsense
;; Also: CLASS_6 (ZX81ROM)
GetNumber = $0D92

.scope GetNumber

;; Also: REPORT_C (ZX81ROM)
Nonsense = $0D9A

.endscope


;; Reads a number, or gives a 0 at the statement's end.
;; In: zero = set at the end
;; Out: CalculatorStack = the number, if the program runs
;; Also: NO_TO_STK (ZX81ROM)
GetNumberOrZero = $0D9C

;; Tests whether the program runs, or its syntax is being checked.
;; Out: zero = clear if it runs
;; Keeps: A, BC, DE, HL
;; Also: SYNTAX_Z (ZX81ROM)
IsRunning = $0DA6

;; The statement IF: does the statement after THEN if the number isn't 0.
;; Also: IF (ZX81ROM)
IfStatement = $0DAB

.scope IfStatement

;; Also: IF_END (ZX81ROM)
GoOn = $0DB6

.endscope


;; The statement FOR: starts a loop.
;;
;; The variable grows to 17 bytes after its name: the value, the limit, the step, and the number after this line's. If
;; the loop isn't to run at all, it looks for its NEXT, and goes on after that.
;; In: CalculatorStack = the first value and the limit; A = the next character
;; Errors: Out of memory, Nonsense
;; Also: FOR (ZX81ROM)
ForStatement = $0DB9

.scope ForStatement

;; Also: USE_ONE (ZX81ROM)
StepOfOne = $0DC6

;; Also: REORDER (ZX81ROM)
Reorder = $0DCC

;; Also: LMT (ZX81ROM)
StoreLimits = $0DEA

;; Also: NXTLIN_NO (ZX81ROM)
NextLine = $0E0E

;; Also: FOR_END (ZX81ROM)
NextFound = $0E2A

.endscope


;; The statement NEXT: adds the step, and goes on after the FOR unless the loop is done.
;; Errors: Variable not found, NEXT without FOR
;; Also: NEXT (ZX81ROM)
NextStatement = $0E2E

.scope NextStatement

;; Also: REPORT_1 (ZX81ROM)
NotALoop = $0E58

.endscope


;; Tests whether a loop is done: whether its value has gone past the limit, upward or, with a negative step, downward.
;; In: CalculatorMemory = the variable's value
;; Out: carry = set if it is done
;; Also: NEXT_LOOP (ZX81ROM)
TestLoop = $0E5A

.scope TestLoop

;; Also: LMT_V_VAL (ZX81ROM)
Compare = $0E62

;; Also: GOTO_2 (ZX81ROM)
NotDone = $0E66

;; Also: IMPOSS_ (ZX81ROM)
Done = $0E69

.endscope


;; The statement RAND: sets <RandomSeed>, from the frames counted if it is given 0.
;; Also: RAND (ZX81ROM)
RandStatement = $0E6C

.scope RandStatement

;; Also: SET_SEED (ZX81ROM)
Store = $0E77

.endscope


;; The statement CONT: goes on with the line of the last report.
;; Also: CONT (ZX81ROM)
ContStatement = $0E7C

.scope ContStatement

;; The statement GOTO: goes on with a line, or the first one after its number.
;; Errors: Integer out of range
;; Also: GOTO (ZX81ROM)
GoToStatement = $0E81

.endscope


;; The statement POKE: writes to memory a byte from -255 to 255.
;; Errors: Integer out of range
;; Also: POKE (ZX81ROM)
PokeStatement = $0E92

.scope PokeStatement

;; Also: POKE_SAVE (ZX81ROM)
Store = $0E9B

.endscope


;; Takes a number from 0 to 65535 off the calculator's stack.
;; Out: BC = the number
;; Errors: Integer out of range
;; Also: FIND_INT_ (ZX81ROM)
GetWord = $0EA7

.scope GetWord

;; Also: REPORT_B (ZX81ROM)
OutOfRange = $0EAD

.endscope


;; The statement RUN: goes to a line, and clears the variables.
;; Also: RUN (ZX81ROM)
RunProgram = $0EAF

;; The statement GOSUB: puts the number after this line's on the stack, below the return address, and goes to a line.
;; Errors: Integer out of range, Out of memory
;; Also: GOSUB (ZX81ROM)
GoSubStatement = $0EB5

.scope GoSubStatement

;; Tests whether there is room for more bytes, and 36 for the machine's stack.
;; In: BC = the bytes
;; Out: HL = less than 0: the room, by which the stack is above the end
;; Errors: Out of memory
;; Also: TEST_ROOM (ZX81ROM)
TestRoom = $0EC5

;; Also: REPORT_4 (ZX81ROM)
OutOfMemory = $0ED3

.endscope


;; The statement RETURN: goes to the line after the last GOSUB.
;; Errors: RETURN without GOSUB
;; Also: RETURN (ZX81ROM)
ReturnStatement = $0ED8

.scope ReturnStatement

;; Also: REPORT_7 (ZX81ROM)
NoGoSub = $0EE5

.endscope


;; The statement INPUT: starts an empty line for the answer. <NewLineKey> assigns it.
;; Errors: INPUT as a command, Out of memory
;; Also: INPUT (ZX81ROM)
InputStatement = $0EE9

.scope InputStatement

;; Also: PROMPT (ZX81ROM)
SetType = $0F05

;; Also: ENTER_CUR (ZX81ROM)
StoreCursor = $0F14

;; Also: REPORT_S (ZX81ROM)
Command = $0F21

.endscope


;; The statement FAST: shows no picture while the program runs.
;; Also: FAST (ZX81ROM)
FastStatement = $0F23

;; The statement SLOW: shows the picture while the program runs.
;; Also: SLOW (ZX81ROM)
SlowStatement = $0F2B

;; The statement PAUSE: shows the picture for frames, or until a key goes down.
;;
;; The versions of the ROM end it in different ways: bit 7 of <FrameCounter>'s high byte has to be set again, for the
;; counting to go on without an end.
;; Errors: Integer out of range
;; Also: PAUSE (ZX81ROM)
PauseStatement = $0F32

;; Tests whether BREAK, the key SPACE, is down.
;; Out: carry = clear if it is; A = $FF
;; Keeps: BC, DE, HL
;; Also: BREAK_1 (ZX81ROM)
TestBreak = $0F46

.scope TestBreak

;; Forgets the key that was down, so that one has to go up before the next counts.
;; Out: A = $FF
;; Keeps: BC, DE, HL, carry
;; Also: D_BOUNCE (ZX81ROM)
ForgetKey = $0F4B

.endscope


;; Reads an expression, from <TextPointer>.
;;
;; Each operator waits on the machine's stack, with its priority, until one of the same or a lower priority follows;
;; then the calculator runs it. An operator is a `CalcOp` with <NUMERIC_OPERANDS> and <NUMERIC_RESULT>.
;; Out: Flags = <IS_NUMBER> is set for a number; CalculatorStack = the value, if the program runs; A = the character
;; after it
;; Errors: Nonsense, and those of the operators and functions
;; Also: SCANNING (ZX81ROM)
Evaluate = $0F55

.scope Evaluate

;; Also: S_RND (ZX81ROM)
NextOperand = $0F59

;; Also: S_RND_END (ZX81ROM)
RandomDone = $0F8A

;; Also: S_PI (ZX81ROM)
TestPi = $0F8C

;; Also: S_PI_END (ZX81ROM)
AfterWord = $0F99

;; Also: S_INKEY_S (ZX81ROM)
TestInkey = $0F9D

;; Also: S_ALPHNUM (ZX81ROM)
TestName = $0FB2

;; Also: S_QUOTE (ZX81ROM)
TestQuote = $0FD6

;; Also: S_Q_NEXT (ZX81ROM)
NextQuoted = $0FE0

;; Also: S_Q_END_ (ZX81ROM)
TestQuoteEnd = $0FE3

;; Goes on with a string: DE = its text, BC = its length.
;; Also: S_STRING (ZX81ROM)
PushString = $0FED

;; Also: S_CONT_1 (ZX81ROM)
ToSlice = $0FF8

;; Also: S_N_L_ERR (ZX81ROM)
TestQuotedEnd = $0FFB

;; Also: S_RPRT_C1 (ZX81ROM)
Error = $0FFF

;; Also: S_FUNCT (ZX81ROM)
Function = $1002

;; Also: S_NO_TO_S (ZX81ROM)
TestResult = $101A

;; Has the operator in BC wait.
;; Also: S_PUSH_PO (ZX81ROM)
Push = $1020

;; Also: S_LET_NUM (ZX81ROM)
Name = $1025

;; A number. When the syntax is checked, its value goes into the line after it.
;; Also: S_DECIMAL (ZX81ROM)
Digits = $1047

;; Also: S_STK_DEC (ZX81ROM)
FindValue = $106F

;; Also: S_NUMERIC (ZX81ROM)
IsNumber = $1083

;; Goes on after an operand: slices a string, and takes the operator that follows.
;; Also: S_CONT_2 (ZX81ROM)
AfterOperand = $1087

;; Also: S_CONT_3 (ZX81ROM)
TestSlice = $1088

;; Also: S_OPERTR (ZX81ROM)
TakeOperator = $1098

;; Also: S_HIGH_OP (ZX81ROM)
TestTimes = $10A7

;; Also: S_END_OP (ZX81ROM)
HaveOperator = $10B5

;; Also: S_LOOP (ZX81ROM)
Compare = $10BC

;; Also: S_SYNTEST (ZX81ROM)
CheckType = $10D5

;; Also: S_RPRT_C2 (ZX81ROM)
TypeError = $10DB

;; Also: S_RUNTEST (ZX81ROM)
SetType = $10DE

;; Also: S_ENDLOOP (ZX81ROM)
Next = $10EA

;; Also: S_TIGHTER (ZX81ROM)
Wait = $10ED

;; Also: S_NOT_AND (ZX81ROM)
TestJoin = $1102

;; Also: S_NEXT (ZX81ROM)
PushNew = $110A

.endscope


;; The operators' priorities, from <CalcOp::SUBTRACT> to <CalcOp::ADD>. An operator with a higher one goes first.
Priorities = $110F

;; Looks for a variable by its name in the text.
;; Out: carry = set if it isn't there; zero = set for an array or a string that is there, and otherwise only for a name
;; that a bracket follows; C = the kind in bits 6 and 5, with the letter, or if the syntax is checked with bit 7 set;
;; HL = its first byte, or the last letter of a long name, or the name in the text if it isn't there; Flags =
;; <IS_NUMBER> has its type
;; Errors: Nonsense
;; Also: LOOK_VARS (ZX81ROM)
LookUpVariable = $111C

.scope LookUpVariable

;; Also: V_CHAR (ZX81ROM)
NextLetter = $1139

;; Also: V_STR_VAR (ZX81ROM)
String = $1143

;; Also: V_RUN_SYN (ZX81ROM)
Search = $1148

;; Also: V_RUN (ZX81ROM)
Running = $1156

;; Also: V_EACH (ZX81ROM)
NextVariable = $1159

;; Also: V_MATCHES (ZX81ROM)
NextCharacter = $116B

;; Also: V_SPACES (ZX81ROM)
SkipSpaces = $116C

;; Also: V_GET_PTR (ZX81ROM)
NotThisOne = $117F

;; Also: V_NEXT (ZX81ROM)
GoOn = $1180

;; Also: V_80_BYTE (ZX81ROM)
NotFound = $1188

;; Also: V_SYNTAX (ZX81ROM)
AtBracket = $118A

;; Also: V_FOUND_1 (ZX81ROM)
FoundLongName = $1194

;; Also: V_FOUND_2 (ZX81ROM)
FoundVariable = $1195

;; Also: V_PASS (ZX81ROM)
SkipName = $1199

;; Also: V_END (ZX81ROM)
Done = $11A1

.endscope


;; Gets a string, or an element of an array, by the subscripts in the text. When the syntax is checked, reads them only.
;; In: HL, C = what <LookUpVariable> gave
;; Out: HL = the byte before a number's value; CalculatorStack = a string, whose first byte is 1 if it is a whole
;; one
;; Errors: Subscript wrong, Nonsense, Out of memory, Integer out of range
;; Also: STK_VAR (ZX81ROM)
GetElement = $11A7

.scope GetElement

;; Also: SV_ARRAYS (ZX81ROM)
Array = $11BF

;; Also: SV_PTR (ZX81ROM)
HaveDimensions = $11D1

;; Also: SV_COMMA (ZX81ROM)
AfterSubscript = $11D4

;; Also: SV_CLOSE (ZX81ROM)
TestStringEnd = $11E9

;; Also: SV_COUNT (ZX81ROM)
Start = $11F8

;; Also: SV_LOOP (ZX81ROM)
NextSubscript = $11FB

;; Also: SV_MULT (ZX81ROM)
TakeOne = $120C

;; Also: SV_RPT_C (ZX81ROM)
TestError = $1223

;; Also: REPORT_3 (ZX81ROM)
SubscriptWrong = $1231

;; Also: SV_NUMBER (ZX81ROM)
Number = $1233

;; Also: SV_ELEMS (ZX81ROM)
StringElement = $123D

;; Also: SV_SLICE (ZX81ROM)
Slice = $1256

;; Also: SV_DIM (ZX81ROM)
AfterBracket = $1259

;; Also: SV_SLICE_ (ZX81ROM)
TestSlice = $125A

.endscope


;; Takes a part of a string, at a `(` with TO, one number, or nothing.
;; In: CalculatorStack = the string, if the program runs
;; Out: CalculatorStack = the part; TextPointer = the `)`
;; Errors: Subscript wrong, Nonsense, Out of memory, Integer out of range
;; Also: SLICING (ZX81ROM)
SliceString = $1263

.scope SliceString

;; Also: SL_RPT_C (ZX81ROM)
Error = $128B

;; Also: SL_SECOND (ZX81ROM)
Second = $1292

;; Also: SL_DEFINE (ZX81ROM)
Cut = $12A5

;; Also: SL_OVER (ZX81ROM)
Push = $12B9

;; Also: SL_STORE (ZX81ROM)
PushIfRunning = $12BE

.endscope


;; Puts a string on the calculator's stack that isn't a whole variable.
;; In: DE = the text; BC = the length
;; Errors: Out of memory
;; Also: STK_ST_0 (ZX81ROM)
PushPart = $12C2

.scope PushPart

;; Puts a string on the calculator's stack: A = 1 for a whole variable, or 0.
;; Also: STK_STORE (ZX81ROM)
PushString = $12C3

.endscope


;; Takes a number for a subscript or a part of a string, and tests that it is from 1 to a limit.
;; In: HL = the limit
;; Out: BC = the number; carry = set if it is wrong
;; Errors: Integer out of range
TakeSubscript = $12DD

.scope TakeSubscript

;; Does it with the errors so far in A, 0 or $FF; they come back in A, which is negative if there is one.
;; Also: INT__EXP2 (ZX81ROM)
Also = $12DE

.endscope


;; Gets the word after an address.
;; In: DE = the address
;; Out: DE = the word; HL = the address of its high byte
GetDimension = $12FF

;; Multiplies HL by DE, if the program runs.
;; In: HL, DE = the two
;; Out: HL = the product
;; Errors: Out of memory
;; Also: HL_HL_DE (ZX81ROM)
MultiplySizes = $1305

.scope MultiplySizes

;; Also: HL_LOOP (ZX81ROM)
NextBit = $1311

;; Also: HL_OVER (ZX81ROM)
TooLarge = $131A

;; Also: HL_AGAIN (ZX81ROM)
GoOn = $131D

.endscope


;; Assigns the value on the calculator's stack to a variable, for LET, FOR and INPUT.
;; In: AssignedVariable, StringLength, AssignmentFlags = the variable
;; Out: HL = a number's value, there
;; Errors: Out of memory
;; Also: LET (ZX81ROM)
Assign = $1321

.scope Assign

;; Also: L_EACH_CH (ZX81ROM)
CountLetter = $132D

;; Also: L_NO_SP (ZX81ROM)
NextCharacter = $132E

;; Also: L_CHAR (ZX81ROM)
CopyLetter = $134B

;; Also: L_SINGLE (ZX81ROM)
StoreName = $1359

;; Also: L_NUMERIC (ZX81ROM)
StoreNumber = $1361

;; Also: L_EXISTS (ZX81ROM)
Exists = $136E

;; Also: L_DELETE_S (ZX81ROM)
ExistingString = $137A

;; Also: L_LENGTH (ZX81ROM)
Fill = $13A3

;; Also: L_IN_W_S (ZX81ROM)
CopyBack = $13AB

;; Copies BC bytes from DE to HL; HL stays.
;; Also: L_ENTER (ZX81ROM)
Copy = $13AE

;; The new one is made first, and then the old one goes.
;; Also: L_ADD_S (ZX81ROM)
ReplaceString = $13B7

;; Also: L_NEW_S (ZX81ROM)
NewString = $13C8

;; Makes a string variable with the name in A from the string on the calculator's stack.
;; Also: L_STRING (ZX81ROM)
MakeString = $13CE

;; Takes out the edited line before the new variable, which was made in the workspace, and stores its first byte, A,
;; on the variables' old end mark.
;; Also: L_CLEAR (ZX81ROM)
Append = $13E7

.endscope


;; Takes five bytes off the calculator's stack: a string.
;; Out: A = 1 for a whole variable; DE = the text; BC = its length
;; Also: STK_FETCH (ZX81ROM)
PopFive = $13F8

.scope PopFive

;; Also: STK (ZX81ROM)
Get = $13FB

.endscope


;; The statement DIM: makes an array, in place of one with the same name.
;;
;; After the name are two bytes with the length of all that follows, the number of dimensions, a word for each, and the
;; elements.
;; Errors: Nonsense, Subscript wrong, Out of memory, Integer out of range
;; Also: DIM (ZX81ROM)
DimStatement = $1409

.scope DimStatement

;; Also: D_RPORT_C (ZX81ROM)
Error = $140C

;; Also: D_NO_LOOP (ZX81ROM)
NextDimension = $1435

;; Also: DIM_SIZES (ZX81ROM)
StoreDimension = $147F

.endscope


;; Makes room at the end of the workspace, for <Restart30>, with the count of bytes and <EditLine> on the stack.
;; Out: DE = the first of them; HL = the last
;; Errors: Out of memory
;; Also: RESERVE (ZX81ROM)
MakeWorkspace = $1488

;; The statement CLEAR: clears the variables.
;; Also: CLEAR (ZX81ROM)
ClearStatement = $149A

.scope ClearStatement

;; Makes the workspace and the calculator's stack empty.
;; Also: X_TEMP (ZX81ROM)
ClearWorkspace = $14A3

;; Makes the calculator's stack start, and end, at HL.
;; Also: SET_STK_B (ZX81ROM)
SetStack = $14A6

;; Makes it end at HL.
;; Also: SET_STK_E (ZX81ROM)
SetTop = $14A9

.endscope


;; Makes the edited line empty, with only the cursor, and gives it the two lowest lines of the screen.
;; Also: CURSOR_IN (ZX81ROM)
StartEditLine = $14AD

;; Makes the calculator's stack empty, and gives it back its usual memory.
;; Keeps: A, BC, DE
;; Also: SET_MEM (ZX81ROM)
ClearCalculator = $14BC

;; Takes the edited line out, up to HL.
;; In: HL = the first byte that stays
;; Also: RECLAIM_3 (ZX81ROM)
ReclaimEditLine = $14C7

;; Tests whether a character is a letter.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHA (ZX81ROM)
IsLetter = $14CE

;; Tests whether a character is a letter or a digit.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHANUM (ZX81ROM)
IsLetterOrDigit = $14D2

.scope IsLetterOrDigit

;; Also: ALPHA_2 (ZX81ROM)
TestEnd = $14D4

.endscope


;; Reads a number in the text: digits with a point and an exponent.
;; In: A = its first character
;; Out: CalculatorStack = the number
;; Errors: Number too big
;; Also: DEC_TO_FP (ZX81ROM)
ReadNumber = $14D9

.scope ReadNumber

;; Also: NXTDGT_1 (ZX81ROM)
NextDigit = $14E5

;; Also: E_FORMAT (ZX81ROM)
TestExponent = $14F5

;; Also: SIGN_DONE (ZX81ROM)
AfterSign = $1508

;; Also: ST_E_PART (ZX81ROM)
ExponentDigits = $1509

.endscope


;; Puts a digit's value on the calculator's stack.
;; In: A = the character
;; Out: carry = set if it is no digit
;; Also: STK_DIGIT (ZX81ROM)
PushDigit = $1514

.scope PushDigit

;; Puts the byte in A on the calculator's stack.
;; Also: STACK_A (ZX81ROM)
PushA = $151D

;; Puts the word in BC on the calculator's stack.
;; Also: STACK_BC (ZX81ROM)
PushBc = $1520

;; Also: NORML_FP (ZX81ROM)
Normalize = $1536

.endscope


;; Reads digits as a whole number.
;; In: A = the first character
;; Out: CalculatorStack = the number, 0 if there are none; A = the character after them
;; Also: INT_TO_FP (ZX81ROM)
ReadDigits = $1548

.scope ReadDigits

;; Also: NXT_DGT_2 (ZX81ROM)
NextDigit = $154D

.endscope


;; The calculator's `SCALE`: multiplies a number by a power of 10.
;; In: CalculatorStack = the number and the power
;; Out: CalculatorStack = the product
;; Errors: Number too big
;; Also: E_TO_FP (ZX81ROM)
ScaleByTen = $155A

.scope ScaleByTen

;; Also: E_YET (ZX81ROM)
Next = $1560

;; Also: E_ONE (ZX81ROM)
One = $157A

;; Also: E_M_D (ZX81ROM)
HaveFactor = $157D

;; Also: E_DIV (ZX81ROM)
Divide = $1583

;; Also: E_EXC (ZX81ROM)
GoOn = $1584

;; Also: END_E (ZX81ROM)
Done = $1587

.endscope


;; Takes a number off the calculator's stack, and rounds it.
;; Out: BC = its absolute value; A = the low byte; carry = set if it is too large; zero = set unless it is negative
;; Also: FP_TO_BC (ZX81ROM)
PopWord = $158A

.scope PopWord

;; Also: NOT_ZERO (ZX81ROM)
NotZero = $1595

;; Also: SHIFT_TST (ZX81ROM)
TestBits = $15AF

;; Also: SHIFT_BC (ZX81ROM)
NextShift = $15B5

;; Also: IN_PLACE (ZX81ROM)
Round = $15BC

;; Also: FBC_END (ZX81ROM)
Done = $15C6

.endscope


;; Takes a number off the calculator's stack, and rounds it.
;; Out: A = its absolute value; carry = set if it is above 255; zero = set unless it is negative
;; Also: FP_TO_A (ZX81ROM)
PopByte = $15CD

.scope PopByte

;; Also: FP_A_END (ZX81ROM)
Fits = $15D9

.endscope


;; Prints a number.
;; In: CalculatorStack = the number
;; Also: PRINT_FP (ZX81ROM)
PrintNumber = $15DB

.scope PrintNumber

;; Also: P_NEG (ZX81ROM)
Negative = $15EA

;; Also: P_POS (ZX81ROM)
Positive = $15F0

;; Also: NXT_DGT_3 (ZX81ROM)
NextDigit = $1615

;; Also: GET_FIRST (ZX81ROM)
FindFirst = $162C

;; Also: ROUNDUP (ZX81ROM)
RoundUp = $1639

;; Also: MARKERS (ZX81ROM)
NextEnd = $164B

;; Also: SIGND_EXP (ZX81ROM)
HaveExponent = $165B

;; Also: GET_FST_2 (ZX81ROM)
SkipZeros = $165F

;; Also: OUT_B_CHS (ZX81ROM)
NextWhole = $167B

;; Also: E_NEEDED (ZX81ROM)
WithExponent = $1682

;; Also: PLUS_SIGN (ZX81ROM)
PositiveExponent = $1698

;; Also: OUT_SIGN (ZX81ROM)
PrintExponent = $169A

;; Also: TEN_MORE (ZX81ROM)
NextTen = $169E

;; Also: BYTE_TWO (ZX81ROM)
Ones = $16AD

;; Also: EXP_MINUS (ZX81ROM)
SmallNumber = $16B2

;; Also: OUT_ZEROS (ZX81ROM)
NextZero = $16BA

;; Also: OUT_ZERO (ZX81ROM)
ZeroFirst = $16BF

;; Also: TEST_INT (ZX81ROM)
PrintPoint = $16C2

;; Also: TEST_DONE (ZX81ROM)
NextAfterPoint = $16C8

.endscope


;; Prints a digit, and goes to the next lower one.
;; In: HL = the digit
;; Out: HL = the next
;; Also: OUT_NEXT (ZX81ROM)
PrintNextDigit = $16D0

;; Makes a number a two's complement of five bytes, with its sign in the exponent's place.
;; In: HL = the number
;; Out: A = its exponent; HL = the same
;; Also: PREP_ADD (ZX81ROM)
PrepareToAdd = $16D8

.scope PrepareToAdd

;; Also: NEG_BYTE (ZX81ROM)
NextByte = $16EC

.endscope


;; Gets two numbers from memory. Of each, byte 1 is its exponent's byte and bytes 2 to 5 its mantissa.
;; In: HL = the first; DE = the second; A = what goes into the first one's byte 2, a sign for later
;; Out: H', B', C', C, B = the first one's bytes 1 to 5; L', D', E', D, E = the second one's
;; Keeps: A, HL
;; Also: FETCH_TWO (ZX81ROM)
FetchTwo = $16F7

;; Shifts a number right, and rounds it.
;; In: A = the bits; L' = the byte that comes in; DE'/DE = the number
;; Out: DE'/DE = the result
;; Also: SHIFT_FP (ZX81ROM)
ShiftRight = $171A

.scope ShiftRight

;; Also: ONE_SHIFT (ZX81ROM)
NextBit = $1722

;; Also: ADDEND_0 (ZX81ROM)
Zero = $1736

;; Makes the number 0, with A as its high byte.
;; Also: ZEROS_4_5 (ZX81ROM)
ZeroWithA = $1738

.endscope


;; Adds 1 to DE' DE.
;; Out: zero = set if it goes over
;; Also: ADD_BACK (ZX81ROM)
AddOne = $1741

.scope AddOne

;; Also: ALL (ZX81ROM)
Done = $174A

.endscope


;; The calculator's `SUBTRACT`.
;; Errors: Number too big
;; Also: SUBTRACT (ZX81ROM)
Subtract = $174C

.scope Subtract

;; The calculator's `ADD`.
;; Also: ADDITION (ZX81ROM)
Add = $1755

;; Also: SHIFT_LEN (ZX81ROM)
Align = $1769

;; Also: TEST_NEG (ZX81ROM)
TestSign = $1790

;; Also: ADD_REP_6 (ZX81ROM)
TestLarge = $17B3

;; Also: END_COMPL (ZX81ROM)
Complement = $17B7

;; Also: GO_NC_MLT (ZX81ROM)
Finish = $17B9

.endscope


;; Prepares a number to be multiplied or divided: takes its sign, and sets its first bit.
;; In: HL = the number; A = the sign so far
;; Out: A = the sign, in bit 7; carry = set if the number is 0
;; Also: PREP_M_D (ZX81ROM)
PrepareToMultiply = $17BC

;; The calculator's `MULTIPLY`.
;; Errors: Number too big
;; Also: MULTIPLY (ZX81ROM)
Multiply = $17C6

.scope Multiply

;; Also: MLT_LOOP (ZX81ROM)
NextBit = $17E7

;; Also: NO_ADD (ZX81ROM)
Shift = $17EE

;; Also: STRT_MLT (ZX81ROM)
Start = $17F8

;; Finishes a product: A and carry = the sum of the exponents.
;; Also: MAKE_EXPT (ZX81ROM)
HaveExponents = $180E

;; Finishes a quotient or a product: A and carry = the exponent less 129, with carry set if that is negative.
;; Also: DIVN_EXPT (ZX81ROM)
SetExponent = $1810

;; Also: OFLW1_CLR (ZX81ROM)
TestLargest = $1819

;; Also: OFLW2_CLR (ZX81ROM)
StoreExponent = $1824

;; Shifts the number in DE' DE and A left, until its first bit is 1, and stores it with the sign in the second byte
;; at HL.
;; Also: TEST (ZX81ROM)
Normalize = $1828

;; Also: NEAR_ZERO (ZX81ROM)
NearZero = $182C

;; Also: ZERO (ZX81ROM)
Zero = $1830

;; Also: SKIP (ZX81ROM)
StoreSmall = $1831

;; Also: NORMALIZE (ZX81ROM)
ShiftLeft = $183F

;; Also: SHIFT_ONE (ZX81ROM)
NextShift = $1841

;; Also: NORML_NOW (ZX81ROM)
RoundUp = $1859

;; Also: OFLOW_CLR (ZX81ROM)
Store = $1868

;; Also: REPORT_6 (ZX81ROM)
NumberTooBig = $1880

.endscope


;; The calculator's `DIVIDE`.
;;
;; After 32 bits, two more are made, to round by. Except in the ROM of the Timex Sinclair 1500, the step for the last
;; one doesn't double the remainder first, so that bit is always 0.
;; Errors: Number too big
;; Also: DIVISION (ZX81ROM)
Divide = $1882

.scope Divide

;; B' C' C A takes the quotient's bits.
;; Also: DIV_LOOP (ZX81ROM)
NextBit = $18A2

;; Also: DIV_START (ZX81ROM)
Start = $18B2

;; Also: SUBN (ZX81ROM)
Goes = $18C2

;; Also: COUNT_ONE (ZX81ROM)
Count = $18CA

.endscope


;; The calculator's `TRUNCATE`: leaves out a number's fraction.
;; Also: TRUNCATE (ZX81ROM)
Truncate = $18E4

.scope Truncate

;; Clears a number's A lowest bits.
;; Also: NIL_BYTES (ZX81ROM)
ClearBits = $18F4

;; Also: BYTE_ZERO (ZX81ROM)
ClearByte = $1900

;; Also: BITS_ZERO (ZX81ROM)
ClearRest = $1905

;; Also: LESS_MASK (ZX81ROM)
NextBit = $190C

;; Also: IX_END (ZX81ROM)
Done = $1912

.endscope


;; The numbers 0, 1, 1/2, pi/2 and 10, in the short form of <PushLiteral>.
Constants = $1915

;; The operations' routines, in the order of `CalcOp`. Those before <CalcOp::NEGATE> take two operands, the others one.
OperationRoutines = $1923

;; Does the operations after the call. `RST` <Restart28> goes here.
;; In: B = an operation for <CalcOp::DO_B>, or a count for <CalcOp::LOOP>
;; Out: HL = the last number on the calculator's stack; DE = the byte after it
;; Also: CALCULATE (ZX81ROM)
RunCalculator = $199D

.scope RunCalculator

;; Does it with HL and DE as they are.
;; Also: GEN_ENT_1 (ZX81ROM)
WithoutStack = $19A0

;; Does it with the count as it is, too.
;; Also: GEN_ENT_2 (ZX81ROM)
WithoutCount = $19A4

;; Where each operation's routine returns to.
;; Also: RE_ENTRY (ZX81ROM)
NextOperation = $19A7

;; Does the operation in A.
;; Also: SCAN_ENT (ZX81ROM)
Run = $19AE

;; Also: FIRST_38 (ZX81ROM)
Plain = $19C2

;; Also: DOUBLE_A (ZX81ROM)
GetIndex = $19CE

;; Also: ENT_TABLE (ZX81ROM)
GoToRoutine = $19D0

;; The calculator's `DELETE`: DE is the last operand's address already, and the stack ends there.
;; Also: DELETE (ZX81ROM)
Drop = $19E3

.endscope


;; The calculator's `DO_B`: does the operation that was in B at the start.
;; Also: FP_CALC_2 (ZX81ROM)
RunOperationB = $19E4

;; Tests whether there is room for five more bytes.
;; Out: BC = 5
;; Errors: Out of memory
;; Also: TEST_5_SP (ZX81ROM)
TestRoomForFive = $19EB

;; Copies a number. It is the calculator's `DUPLICATE`, too.
;; In: HL = the number; DE = where to
;; Out: HL, DE = the bytes after the two
;; Also: MOVE_FP (ZX81ROM)
CopyNumber = $19F6

;; The calculator's `NUMBER`: puts the number that follows on the calculator's stack.
;;
;; In its short form the first byte has the number of mantissa bytes, less 1, in bits 7 and 6, and the exponent less $50
;; in the others. If those are 0, the exponent less $50 is in the next byte. The mantissa's other bytes are 0.
;; Also: STK_DATA (ZX81ROM)
PushLiteral = $19FC

.scope PushLiteral

;; Does it for the number at HL', to DE.
;; Also: STK_CONST (ZX81ROM)
Expand = $19FE

;; Also: FORM_EXP (ZX81ROM)
HaveExponent = $1A14

;; Also: STK_ZEROS (ZX81ROM)
NextZero = $1A27

.endscope


;; Skips numbers in the short form at HL'. They are written to the ROM, which does nothing.
;; In: A = the numbers to skip
;; Also: SKIP_CONS (ZX81ROM)
SkipConstants = $1A2D

.scope SkipConstants

;; Also: SKIP_NEXT (ZX81ROM)
Next = $1A2E

.endscope


;; Gets where a number of the calculator's memory is.
;; In: HL = the memory; A = the number's place
;; Out: HL = its address
;; Also: LOC_MEM (ZX81ROM)
GetCell = $1A3C

;; The calculator's `RECALL`: copies a number from its memory to its stack.
;; Also: GET_MEM (ZX81ROM)
Recall = $1A45

;; The calculator's constants: puts one of <Constants> on its stack.
;; Also: STK_CON (ZX81ROM)
PushConstant = $1A51

;; The calculator's `STORE`: copies the last number on its stack to its memory. The number stays.
;; Also: ST_MEM (ZX81ROM)
Store = $1A63

;; The calculator's `EXCHANGE`: exchanges the two last operands on its stack.
;; Also: EXCHANGE (ZX81ROM)
Exchange = $1A72

.scope Exchange

;; Also: SWAP_BYTE (ZX81ROM)
NextByte = $1A74

.endscope


;; The calculator's `SERIES`: a sum of Chebyshev polynomials, for the functions.
;;
;; The coefficients follow, the highest first, in the short form of <PushLiteral>.
;; In: CalculatorStack = x, from -1 to 1
;; Out: CalculatorStack = the sum; CalculatorCells = 0, 1 and 2 are used
;; Also: SERIES (ZX81ROM)
Series = $1A7F

.scope Series

;; Also: G_LOOP (ZX81ROM)
NextTerm = $1A89

.endscope


;; The calculator's `NEGATE`.
;; Also: NEGATE (ZX81ROM)
Negate = $1AA0

;; The calculator's `ABS`.
;; Also: ABS (ZX81ROM)
Absolute = $1AAA

;; The calculator's `SGN`.
;; Also: SGN (ZX81ROM)
Sign = $1AAF

;; The calculator's `PEEK`.
;; Errors: Integer out of range
;; Also: PEEK (ZX81ROM)
Peek = $1ABE

;; The calculator's `USR`: calls a routine in machine code. Its value is what the routine leaves in BC.
;; Errors: Integer out of range
;; Also: USR (ZX81ROM)
CallMachineCode = $1AC5

;; The calculator's `GREATER_ZERO`: 1 if a number is above 0, or 0.
;; Also: GREATER_0 (ZX81ROM)
GreaterThanZero = $1ACE

;; The calculator's `NOT`: 1 if a number is 0, or 0.
;; Also: NOT (ZX81ROM)
Not = $1AD5

;; The calculator's `LESS_ZERO`: 1 if a number is below 0, or 0.
;; Also: LESS_0 (ZX81ROM)
LessThanZero = $1ADB

.scope LessThanZero

;; Also: SIGN_TO_C (ZX81ROM)
TestSign = $1ADC

;; Stores the number 1 at HL if carry is set, or 0.
;; Keeps: HL
;; Also: FP_0_1 (ZX81ROM)
StoreTruth = $1AE0

;; Also: FP_ZERO (ZX81ROM)
NextByte = $1AE3

.endscope


;; The calculator's `OR`: 1 if the second number isn't 0, or else the first number.
;; Also: OR (ZX81ROM)
Or = $1AED

;; The calculator's `AND`: 0 if the second number is 0, or else the first number.
;; Also: AND (ZX81ROM)
AndNumber = $1AF3

;; The calculator's `STRING_AND`: an empty string if the number is 0, or else the string.
;; Also: STR_AND (ZX81ROM)
AndString = $1AF8

;; The calculator's comparisons: 1 if one is true, or 0.
;;
;; An operation's number less 8 has what it needs. `<=` and `>=` are done as the reverse of `>` and `<`.
;; In: B = the operation
Compare = $1B03

.scope Compare

;; Also: EX_OR_NOT (ZX81ROM)
TestExchange = $1B0B

;; Also: BYTE_COMP (ZX81ROM)
NextCharacter = $1B2C

;; Also: SECND_LOW (ZX81ROM)
TestLonger = $1B33

;; Also: BOTH_NULL (ZX81ROM)
Same = $1B3A

;; Also: SEC_PLUS (ZX81ROM)
CompareCharacter = $1B3D

;; Also: FRST_LESS (ZX81ROM)
FirstIsLess = $1B4D

;; Also: STR_TEST (ZX81ROM)
PushZero = $1B50

;; Also: END_TESTS (ZX81ROM)
TestResult = $1B54

.endscope


;; The calculator's `JOIN`: makes a string of two.
;; Errors: Out of memory
;; Also: STRS_ADD (ZX81ROM)
Join = $1B62

.scope Join

;; Gets the calculator's HL and DE.
;; Also: STK_PNTRS (ZX81ROM)
SetPointers = $1B85

.endscope


;; The calculator's `CHR`.
;; Errors: Integer out of range
;; Also: CHR_S (ZX81ROM)
GetCharacter = $1B8F

.scope GetCharacter

;; Also: REPORT_B2 (ZX81ROM)
OutOfRange = $1BA2

.endscope


;; The calculator's `VAL`: the value of the expression in a string.
;; Errors: Nonsense, and those of the expression
;; Also: VAL (ZX81ROM)
EvaluateString = $1BA4

;; The calculator's `STR`: prints the number to a string.
;;
;; The text goes to the workspace, as the screen's place is there for so long.
;; Also: STR_S (ZX81ROM)
NumberToString = $1BD5

;; The calculator's `CODE`: a string's first character, or 0.
;; Also: CODE (ZX81ROM)
GetCode = $1C06

.scope GetCode

;; Also: STK_CODE (ZX81ROM)
Push = $1C0E

.endscope


;; The calculator's `LEN`.
;; Also: LEN (ZX81ROM)
GetLength = $1C11

;; The calculator's `LOOP`: jumps unless the count comes to 0.
;; Also: DEC_JR_NZ (ZX81ROM)
Loop = $1C17

;; The calculator's `JUMP`.
;; Also: JUMP (ZX81ROM)
Jump = $1C23

.scope Jump

;; Also: JUMP_2 (ZX81ROM)
Add = $1C24

;; Also: NEW_ADDR_ (ZX81ROM)
HaveDistance = $1C2B

.endscope


;; The calculator's `JUMP_TRUE`: jumps if a number isn't 0.
;; Also: JUMP_TRUE (ZX81ROM)
JumpIfTrue = $1C2F

;; The calculator's `MODULUS`: divides two numbers.
;; In: CalculatorStack = two numbers, whose quotient isn't negative
;; Out: CalculatorStack = the remainder and the quotient, a whole number
;; Also: N_MOD_M (ZX81ROM)
Modulus = $1C37

;; The calculator's `INT`: the largest whole number that isn't above a number.
;; Also: INT (ZX81ROM)
WholePart = $1C46

.scope WholePart

;; Also: X_NEG (ZX81ROM)
Negative = $1C4E

;; Also: EXIT (ZX81ROM)
Done = $1C59

.endscope


;; The calculator's `EXP`: 2 to the power of x/ln 2. The whole part of that goes to the exponent, and a series does the
;; rest.
;; Errors: Number too big
;; Also: EXP (ZX81ROM)
Exponential = $1C5B

.scope Exponential

;; Also: REPORT6_2 (ZX81ROM)
NumberTooBig = $1C99

;; Also: N_NEGTV (ZX81ROM)
Negative = $1C9B

;; Also: RESULTOK (ZX81ROM)
StoreExponent = $1CA2

;; Also: RSLT_ZERO (ZX81ROM)
Zero = $1CA4

.endscope


;; The calculator's `LN`: a number is m times 2 to the power of n. The logarithm is that of m, by a series, and n ln 2.
;; Errors: Invalid argument
;; Also: LN (ZX81ROM)
Logarithm = $1CA9

.scope Logarithm

;; Also: VALID (ZX81ROM)
Valid = $1CB1

;; Also: GRE_8 (ZX81ROM)
GetSeries = $1CD2

.endscope


;; The calculator's `GET_ARGUMENT`: brings an angle to a range from -1 to 1, whose sine is that of 90 degrees times it.
;; Out: CalculatorCells = in 0, 1 if the angle was in the left half circle, or 0
;; Also: GET_ARGT (ZX81ROM)
GetArgument = $1D18

;; The calculator's `COS`.
;; Also: COS (ZX81ROM)
Cosine = $1D3E

.scope Cosine

;; The calculator's `SIN`: a series times v.
;; Also: SIN (ZX81ROM)
Sine = $1D49

;; Also: CENT (ZX81ROM)
FromArgument = $1D4B

.endscope


;; The calculator's `TAN`: SIN/COS.
;; Errors: Number too big
;; Also: TAN (ZX81ROM)
Tangent = $1D6E

;; The calculator's `ATN`: a series times x, or of -1/x if x is 1 or more, or -1 or less.
;; Also: ATN (ZX81ROM)
ArcTangent = $1D76

.scope ArcTangent

;; Also: SMALL (ZX81ROM)
Small = $1D89

;; Also: CASES (ZX81ROM)
GetSeries = $1D8B

.endscope


;; The calculator's `ASN`: twice ATN (x/(1+SQR (1-x*x))).
;; Errors: Invalid argument
;; Also: ASN (ZX81ROM)
ArcSine = $1DC4

;; The calculator's `ACS`: pi/2-ASN x.
;; Errors: Invalid argument
;; Also: ACS (ZX81ROM)
ArcCosine = $1DD4

;; The calculator's `SQR`: x to the power of 1/2.
;; Errors: Invalid argument
;; Also: SQR (ZX81ROM)
SquareRoot = $1DDB

.scope SquareRoot

;; The calculator's `POWER`: x to the power of y is EXP (y*LN x).
;; Errors: Invalid argument, Number too big
;; Also: TO_POWER (ZX81ROM)
Power = $1DE2

;; Also: ONE (ZX81ROM)
IsOne = $1DFB

;; Also: LAST (ZX81ROM)
Done = $1DFD

.endscope


;; The characters with the codes $00 to $3F, with 8 bytes each, a row each from the top.
Font = $1E00

;; Where a ROM can be that the Timex Sinclair 1500 starts instead of BASIC: its first byte is a 1.
ExtraRom = $2000

;; The last error, an `ErrorCode`. IY always has this address, and most of the variables are reached through it.
;; Also: ERR_NR (ZX81ROM)
ErrorNumber = $4000

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
;; Also: FLAGS (ZX81ROM)
Flags = $4001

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

;; The column for the next character, from <COLUMN_0> down.
;; Also: S_POSN (ZX81ROM)
PrintColumn = $4039

;; The line for the next character, from <TEXT_LINES> down.
PrintLine = $403A

;; Flags of the picture, from <KEY_PRESSED> to <SLOW_NOW>.
;; Also: CDFLAG (ZX81ROM)
DisplayFlags = $403B

;; A line for the printer, of 32 characters and a <NEWLINE>.
;; Also: PRBUFF (ZX81ROM)
PrinterBuffer = $403C

;; The calculator's own memory, six numbers.
;; Also: MEMBOT (ZX81ROM)
CalculatorCells = $405D

;; Ten digits for <PrintNumber>, after a <ZERO_DIGIT>, in the last numbers of <CalculatorCells>.
DigitBuffer = $406B

;; Not used, but the Timex Sinclair 1500's ROM puts <ProgramStart> here.
;; Also: SPARE2 (ZX81ROM)
Unused2 = $407B

;; The program, and the first byte after the variables.
;; Also: PROG (ZX81ROM)
ProgramStart = $407D

