; retrocore: style=strict

;; Cassette BASIC's variables, tokens and constants.

ROM_BASE = $F6000

;; Not a variable. <ClipPoint> tests this byte by mistake, probably for the constant 1, which would not be right
;; either. It is 0, copied from the ROM at startup.
MisreadModeMask = $0001

;; The two bytes of text that <GetNextCharacter> leaves the text pointer at after a constant: <CONSTANT_REREAD>, which
;; gives the constant again, then <CONSTANT_SCANNED>, which goes on after it.
ConstantStandIn = $0004

;; A zero byte after <ConstantStandIn>.
FakeLineEnd = $0006

;; The low 16 bits of the last random number's 24-bit mantissa. The high byte, <LastRandomHigh>, follows. <RndFunction>
;; makes the next number from them. Its exponent, $80, is in the byte after that, which nothing reads.
;; Also: RNDX (GWBAS)
LastRandomNumber = $000B

;; The two high bytes of the last random number's mantissa, <LastRandomNumber>+1. `RANDOMIZE` stores its seed here.
RandomSeed = $000C

;; The high byte of the last random number's 24-bit mantissa, whose low 16 bits are at <LastRandomNumber>.
LastRandomHigh = $000D

;; The offsets of the machine language routines USR0 to USR9, a word each, set by `DEF USR`. They start as $FFFF, for
;; none.
UserRoutines = $12

;; <PromptAndReadLine> makes it 0 when it has printed its question mark, which it is from the start. Nothing in this ROM
;; reads it.
InputPromptFlag = $0027

;; The last error's code, which `EDIT` uses after a syntax error.
;; Also: ERRFLG (GWBAS)
LastError = $0028

;; The screen's width in characters: 40 or 80, or what `WIDTH` set.
ScreenWidth = $0029

;; The screen column of the last 14-column print zone that a comma in `PRINT` moves to: 56 on an 80-column screen, and
;; 14 on a 40-column one. <SetLastPrintZone> works it out from the width.
LastPrintZone = $002A

;; The highest address BASIC may use, which `CLEAR` can lower. The stack starts here and grows down to <StringsTop>.
StackTop = $002C

;; The line being run: $FFFF in direct mode, $FFFE while BASIC starts up.
;; Also: CURLIN (GWBAS)
CurrentLine = $002E

;; The program's first line. <LayOutMemory> sets it above the files' buffers.
;; Also: TXTTAB (GWBAS)
ProgramStart = $0030

;; Nonzero after `PEN ON`: the `PEN` function works, and <TimerTick> watches the light pen.
PenEnabled = $0034

;; $FF when the light pen's switch has been pressed since `PEN(0)` last asked, else 0. <PollPen> sets it and
;; <ReturnPenPressed> clears it.
PenPressed = $0035

;; The light pen's switch as <PollPen> last saw it: 1 when the BIOS gave a position, else 0. It tells a new press from
;; a switch that is held.
PenSwitch = $0036

;; The dot column where the light pen was last pressed, for `PEN(1)`. A word.
PenPressX = $0037

;; The dot row where the light pen was last pressed, for `PEN(2)`.
PenPressY = $0039

;; The dot column where the light pen was last seen, for `PEN(4)`. A word.
PenX = $003A

;; The dot row where the light pen was last seen, for `PEN(5)`.
PenY = $003C

;; The character column, from 0, where the light pen was last pressed, for `PEN(7)`. <PollPen> stores it and
;; <PenPressRow> as one word.
PenPressColumn = $003D

;; The character row, from 0, where the light pen was last pressed, for `PEN(6)`.
PenPressRow = $003E

;; The character column, from 0, where the light pen was last seen, for `PEN(9)`. It is stored with <PenRow> as one
;; word.
PenColumn = $003F

;; The character row, from 0, where the light pen was last seen, for `PEN(8)`.
PenRow = $0040

;; The joysticks' positions that `STICK(0)` measured, four bytes: x and y of joystick A, then x and y of joystick B.
StickPositions = $0041

;; Nonzero after `STRIG ON`: the `STRIG` function works, and <TimerTick> watches the joysticks' buttons.
TriggersEnabled = $0045

;; $FF when joystick A's button has been pressed since `STRIG(0)` last asked, else 0.
TriggerAPressed = $0046

;; $FF when joystick B's button has been pressed since `STRIG(2)` last asked, else 0.
TriggerBPressed = $0047

;; The BIOS's number for the screen mode: 0 and 1 are 40-column text, 2 and 3 are 80-column text, 4 and 5 are medium
;; resolution graphics, 6 is high resolution graphics, and 7 is the monochrome display.
ScreenMode = $0048

;; The page that `PRINT` writes to and the editor works on, from 0. <VisualPage> is the byte after it, and some code
;; reads or writes both as one word.
ActivePage = $0049

;; The page that the display shows, from 0. `SCREEN` sets it.
VisualPage = $004A

;; The foreground color that `COLOR` was given in a text mode, 0 to 31. From 16 the text blinks.
ForegroundColor = $004B

;; The background color that `COLOR` was given in a text mode, 0 to 15.
BackgroundColor = $004C

;; The border color that `COLOR` was given in a text mode, 0 to 15.
BorderColor = $004D

;; The attribute byte that characters are written with. In a graphics mode it is 7.
TextAttribute = $004E

;; The attribute byte for blanks: cleared lines, the lines that scrolling opens, and the gaps between the keys in line
;; 25. It is the same as <TextAttribute> in a text mode, and 0 in a graphics mode.
BlankAttribute = $004F

;; The character that blanks a place on the screen: a space.
BlankCharacter = $0050

;; The four values that `COLOR` was last given in medium resolution graphics: the background color, the palette, and
;; two that the BIOS has no use for.
GraphicsColors = $0051

;; The bits each pixel takes in the current screen mode: 1 in high resolution, 2 in medium resolution, 0 in a text
;; mode.
BitsPerPixel = $0055

;; The cursor's line on the screen, from 1. The byte after it is the column, from 1, so a word read here puts the line
;; in BL and the column in BH.
CursorLine = $0056

;; The cursor's column, from 1. The byte before it is the cursor's row, and most code reads both as one word.
CursorColumn = $0057

;; The screen line where the line being typed starts, or 0 for none. It moves when the screen scrolls. A word read here
;; has <InputStartColumn> as its high byte.
InputStartLine = $0058

;; The column where the line being typed starts, on <InputStartLine>.
InputStartColumn = $0059

;; One more than the last column of <InputStartLine> that belongs to the line being typed.
InputEndColumn = $005A

;; The first screen line that scrolls: 1. A word read here has <ScreenBottom> as its high byte.
ScreenTop = $005B

;; The last screen line that scrolls: 24, since line 25 shows the function keys.
ScreenBottom = $005C

;; The last screen line that text may use: 24. <OpenRow> scrolls down as far as this.
LastTextLine = $005D

;; $FF once Control-Break has been pressed, until <ReadKey> returns it as Control-C. <OnBreak> sets it.
BreakPressed = $005E

;; Nonzero once `SAVE`, in any form, has started, until <WriteTapeImage> has written a program or memory to the
;; cassette or an error is reported. `SAVE` with the option A leaves it set. <OpenCassette> marks a file for output
;; that is opened meanwhile as type $40, a program as text.
SavingAsText = $005F

;; What a block of memory on tape is: 0 for a program, 1 for `BLOAD` to the address in the file, $FF for `BSAVE`, or
;; for `BLOAD` with an offset.
MemoryTransfer = $0060

;; How the cassette is in use: 0 when it is free, 1 for a file open for input, and $FF for a file open for output.
CassetteUse = $0061

;; The printer's width, 80 at first. `WIDTH "LPT1:"` sets it, and $FF means that BASIC never ends a line itself,
;; except in C1.00, which ends it after 255 columns. Opening the printer copies it to the file's block.
PrinterWidth = $0062

;; The printer's column, from 0. `LPOS` returns it plus one.
PrinterColumn = $0063

;; Whether BASIC last stopped the cassette motor: 1 stopped, 0 started. `MOTOR` with no number changes it over.
TapeMotorOff = $0064

;; Nonzero while <WaitForSound> waits, because another sound follows. <StopSpeaker> then leaves the speaker on, and
;; <StartSound> need not set the timer up again.
SoundWaiting = $0065

;; How many clock ticks, 18.2 to a second, the present sound still lasts. Zero when there is none. <TimerTick> counts
;; it down. A word.
SoundTicks = $0066

;; The text cursor's last scan line, with its first scan line in the byte after it, as the BIOS takes them in CX.
;; `LOCATE` sets them. They are 7 and 7 at first, or 12 and 11 on the monochrome display.
CursorLines = $0068

;; Whether <ReadKey> is giving out the text of a function key or an Alt key: 0 for no, $FF while characters of the text
;; remain, and 1 when only the space after a reserved word remains.
KeyTextState = $006A

;; The offset of the next character of the key's text that <ReadKey> gives out. <KeyTextSegment> follows it, so that
;; the two make a far pointer.
KeyTextPointer = $006B

;; The offset in the vector of interrupt $1B, which the BIOS calls for Control-Break. It is in segment 0, not in
;; BASIC's data.
BreakVector = $006C

;; The segment of the key's text at <KeyTextPointer>: BASIC's data for a function key, or the ROM for the reserved word
;; of an Alt key.
KeyTextSegment = $006D

;; The high byte of <KeyTextSegment>, by which <ReadKey> tells a reserved word in the ROM from a function key's text.
KeyTextSegmentHigh = $006E

;; Nonzero while `LIST` writes on the screen. <WriteOnScreen> then blanks the rest of a line before each Return, so
;; that a listing leaves nothing of what was there. <ReadyForCommand> clears it.
ListingOnScreen = $006F

;; How the cursor last left a screen line: 1 by a Return, $FF by a line feed or by filling the line, and 0 after a move
;; by words. Nothing in this ROM reads it.
LineEndKind = $0070

;; Nonzero while line 25 shows the function keys. `KEY ON` and `KEY OFF` set it.
;; Also: KEYSW (GWBAS)
KeyLineShown = $0071

;; $FF while the screen editor inserts characters, and 0 while it types over them.
InsertMode = $0072

;; One byte for each screen line, the first one's here: 0 when the text goes on in the next screen line, and nonzero
;; when it ends in this one.
LineEnds = $74

;; The offset of the patterns for characters $80 to $FF in graphics modes: interrupt vector $1F. This address is in
;; segment 0, not in BASIC's data.
GraphicsPatternsOffset = $007C

;; The segment of the patterns at <GraphicsPatternsOffset>, in segment 0 too.
GraphicsPatternsSegment = $007E

;; How many characters of the variable name being looked up follow its first two.
;; Also: NAMCNT (GWBAS)
NameLength = $008E

;; The text pointer, while <ReadSubscripts> puts an array's name back into <NameLength> and the bytes after it.
NameWork = $00B5

;; The byte before <CrunchBuffer>, a colon, so that a direct statement starts like any other.
CrunchColon = $00B7

;; The crunch buffer, 318 bytes. <Tokenize> turns the typed line into tokens here.
CrunchBuffer = $00B8

;; A comma before <InputBuffer>. `INPUT`'s data pointer always starts on a comma.
;; Also: BUFMIN (GWBAS)
InputComma = $01F6

;; The line typed, which a direct statement runs from and `INPUT` reads. It must sit below <NewDescriptor>.
;; Also: BUF (GWBAS)
InputBuffer = $01F7

;; A zero byte after <InputBuffer>, which stops a line that is too long.
InputBufferEnd = $02F9

;; Nonzero while <FindVariable> looks up an array for `DIM`.
;; Also: DIMFLG (GWBAS)
Dimensioning = $02FA

;; The type of the value in <Fac>: 2 integer, 3 string, 4 single, 8 double.
;; Also: VALTYP (GWBAS)
ValueType = $02FB

;; Nonzero while <Tokenize> copies a `DATA` statement's words unchanged. <ExpandLine> uses it too: bit 0 is set in a
;; string, bit 1 in `DATA` and bit 2 in a remark. The same byte holds the operator number just before it is applied.
;; Also: DORES (GWBAS), OPRTYP (GWBAS)
TokenizeState = $02FC

;; How <Tokenize> treats a number: 0 makes it a constant, 1 stores the line-number token and the binary
;; line number, and -1 leaves the digits, inside a variable name.
;; Also: DONUM (GWBAS)
NumberMode = $02FD

;; The text after a constant in a program line, while <GetNextCharacter> has the caller read <ConstantStandIn> instead.
ConstantText = $02FE

;; The token of the constant <GetNextCharacter> has just scanned.
;; Also: CONSAV (GWBAS)
ConstantToken = $0300

;; The constant's type, as in <ValueType>.
;; Also: CONTYP (GWBAS)
ConstantType = $0301

;; The saved constant: four bytes, and four more for a double. A single's high mantissa and exponent are
;; the two bytes at <ConstantLow>+2. A double is all eight bytes from here.
;; Also: CONLO (GWBAS)
ConstantLow = $0302

;; The second word of <ConstantLow>'s constant: a single's high mantissa byte and exponent.
ConstantHigh = $0304

;; The top of string space, just below the stack's room. Strings grow down from here to <StringsBottom>, and
;; <CheckStackRoom> keeps the stack above it.
StringsTop = $030A

;; The address of the next free descriptor in <StringTemporaries>. It is <NewDescriptor> when all ten are in use.
NextTemporary = $030C

;; Ten string descriptors of three bytes, a length and an address each, for the strings an expression makes.
;; <NextTemporary> points at the next free one.
StringTemporaries = $030E

;; The descriptor of the string being built: its length, then its address in <DescriptorText>. It follows the last of
;; <StringTemporaries>.
NewDescriptor = $032C

;; The address in <NewDescriptor>: where the string being built is.
;; Also: DSCPTR (GWBAS)
DescriptorText = $032D

;; The highest free byte of string space. The strings lie above it, and it moves down as strings are made; garbage
;; collection moves it up again.
StringsBottom = $032F

;; A work word: <EvaluateExpression>, <StartNumberText>, user functions and arrays.
;; Also: TEMP3 (GWBAS)
Work3 = $0331

;; The end of the string array whose elements garbage collection is checking.
GarbageArrayEnd = $0333

;; The text after the `FOR` statement being run, which tells two loops on the same variable apart, or the text after
;; the word `WHILE`, its condition.
LoopText = $0335

;; The line of the `DATA` statement that `READ` has reached, for a syntax error in its values.
DataLine = $0337

;; How <FindVariable> takes a subscript: 0 as usual, 1 to look for an array as a whole, for `ERASE`, and any other
;; value not at all, for `FOR`, `CALL`, user functions and the first pass of `INPUT`.
;; Also: SUBFLG (GWBAS)
SubscriptMode = $0339

;; Nonzero for `READ`, and zero for `INPUT`. The same byte says whether a `PRINT USING` pass printed a value.
;; Also: FLGINP (GWBAS), USFLG (GWBAS)
ReadingData = $033A

;; A work word: the address of the variable `LET` or `FOR` assigns, or the text pointer that `NEXT`, `CLEAR`, `CALL`
;; and `LIST` keep while they work.
;; Also: TEMP (GWBAS)
Work = $033B

;; Nonzero when line numbers in the program have been turned into pointers.
;; Also: PTRFLG (GWBAS)
LinePointers = $033D

;; Nonzero while `AUTO` numbers lines.
;; Also: AUTFLG (GWBAS)
AutoNumbering = $033E

;; The line number `AUTO` offers next.
AutoLine = $033F

;; The increment of `AUTO`.
AutoIncrement = $0341

;; The text pointer <NextStatement> saves at the start of each statement, for `RESUME`, `CONT` and an `INPUT` that
;; starts over.
StatementText = $0343

;; The stack pointer <NextStatement> saves at each statement, which an error restores.
;; Also: SAVSTK (GWBAS)
StatementStack = $0345

;; The line of the last error, which `ERL` returns: $FFFF in direct mode.
ErrorLine = $0347

;; The current line of `LIST .` and `EDIT .`: the line last listed, entered, edited or in error.
DotLine = $0349

;; The text pointer of the statement that caused the last error, at the colon or zero in front of it: `RESUME` goes
;; back there.
ErrorText = $034B

;; The address of the line `ON ERROR GOTO` names, or 0 when errors are not trapped.
ErrorTrap = $034D

;; Nonzero while an error trap routine runs.
;; Also: ONEFLG (GWBAS)
InErrorHandler = $034F

;; The segment that `DEF SEG` chose, for `PEEK`, `POKE`, `CALL`, `USR`, `BLOAD` and `BSAVE`. BASIC's own data segment
;; at first.
;; Also: SAVSEG (GWBAS)
DefinedSegment = $0350

;; A work word. <EvaluateExpression> keeps the text pointer here across operators. The number formatting, user
;; functions, arrays and program changes use it too.
Work2 = $0352

;; The line `CONT` goes on in, set with <ContinueText>.
ContinueLine = $0354

;; Where `CONT` goes on in the program's text, or 0 when it can't.
ContinueText = $0356

;; The simple variables, after the program.
;; Also: VARTAB (GWBAS)
VariablesStart = $0358

;; The arrays, after the simple variables.
ArraysStart = $035A

;; The end of the arrays: the first free byte.
;; Also: STREND (GWBAS)
ArraysEnd = $035C

;; The place in the program where the next `READ` starts to look for data: just before the program, or the end of the
;; last item read.
DataPointer = $035E

;; Each letter's default type, A to Z, as in <ValueType>. `CLEAR` sets them to single, and `DEFSTR`, `DEFINT`, `DEFSNG`
;; and `DEFDBL` change them.
DefaultTypes = $0360

;; The previous parameter block on the stack, for garbage collection.
;; Also: PRMSTK (GWBAS)
PreviousParameters = $037A

;; The number of bytes in <ActiveParameters>.
;; Also: PRMLEN (GWBAS)
ParameterLength = $037C

;; The names and values of the parameters of the user function being evaluated, at most 100 bytes. <FindVariable>
;; searches them before the simple variables.
ActiveParameters = $037E

;; The address of <PreviousParameters>, always: the start of the chain of parameter blocks, for garbage collection.
;; Also: PRMPRV (GWBAS)
ParameterChain = $03E2

;; The number of bytes in <NewParameters>.
;; Also: PRMLN2 (GWBAS)
NewParameterLength = $03E4

;; The parameters of a user function while its arguments are being assigned. They then move to <ActiveParameters>.
NewParameters = $03E6

;; Nonzero while <FindVariable> searches <ActiveParameters>, before the simple variables.
;; Also: PRMFLG (GWBAS)
SearchingParameters = $044A

;; Where <FindVariable>'s search of simple variables stops: <ArraysStart>, or the end of <ActiveParameters>.
;; Garbage collection keeps a pointer here too.
;; Also: ARYTA2 (GWBAS)
SearchLimit = $044B

;; Nonzero while a user function is active. When it is zero, <FindVariable> need not search <ActiveParameters>.
;; Also: NOFUNS (GWBAS)
FunctionsActive = $044D

;; The user function parameter block that garbage collection checks next. It follows the chain that starts at
;; <ParameterChain>.
GarbageParameterBlock = $044E

;; The number of user functions being evaluated, one inside the other.
ActiveFunctions = $0450

;; Zero while `INPUT` checks its line on the first pass, and nonzero while it assigns the line.
;; Also: INPPAS (GWBAS)
InputPass = $0452

;; The text after the word `NEXT`, or at a later variable of its list, by which <StepLoop> knows the loop's own `NEXT`.
;; Also: NXTTXT (GWBAS)
NextText = $0453

;; Nonzero while `NEXT` steps its loop, and zero while `FOR` uses `NEXT`'s code to check for a loop to skip.
;; Also: NXTFLG (GWBAS)
SteppingLoop = $0455

;; `FOR`'s start value, an integer or a single as its variable is, kept until the limit and the step have been
;; evaluated.
;; Also: FVALSV (GWBAS)
ForStart = $0456

;; The number of the line where the scan for a loop's `NEXT` or `WEND` is, and so of the line it finds. `WEND` keeps
;; its own line here while it evaluates the condition of its `WHILE`.
LoopEndLine = $045A

;; `OPTION BASE`: the lowest subscript, 0 or 1.
;; Also: OPTVAL (GWBAS)
OptionBase = $045C

;; Nonzero once `OPTION BASE` has run. It may not run twice.
;; Also: OPTFLG (GWBAS)
OptionBaseSet = $045D

;; A work word. `LIST` uses the low byte as its spacing flag, and `CALL` keeps an address here. The high byte is
;; <QuestionPrompt>.
;; Also: TEMPA (GWBAS)
WorkA = $045E

;; Nonzero when `INPUT` prints "? " after its prompt. A comma after the prompt makes it zero.
QuestionPrompt = $045F

;; Nonzero while `SAVE` with `,P` has the program in memory encoded.
SaveProtected = $0462

;; The $20 bit of the type of the file being loaded, nonzero for a protected program. <LoadTokenizedProgram> keeps it
;; here while it clears the old program, and then copies it to <ProtectedProgram>.
LoadedProtected = $0463

;; Nonzero when a protected program has been loaded.
;; Also: PROFLG (GWBAS)
ProtectedProgram = $0464

;; Nonzero while `CHAIN MERGE` runs.
;; Also: MRGFLG (GWBAS)
Merging = $0465

;; Nonzero while `CHAIN` runs.
;; Also: CHNFLG (GWBAS)
Chaining = $046B

;; Where `SWAP` keeps the first variable's value while it copies the second one's over it.
SwapValue = $046E

;; Nonzero while `TRON` traces line numbers.
;; Also: TRCFLG (GWBAS)
TraceMode = $0476

;; A work number of eight bytes: a constant copied out of the ROM to be compared, or the multiplier or divisor of a
;; double precision operation. <StartDoubleWork> puts the accumulator one byte higher, over a zero guard byte.
OperandBuffer = $0478

;; The upper half of <OperandBuffer>, which is where a single precision number lies: its low mantissa word.
OperandBufferSingle = $047C

;; The top word of <OperandBuffer>: the high mantissa byte with the sign, and the exponent. The comparison routines
;; start from this word and go down.
OperandBufferHigh = $047E

;; `PRINT USING`: the field's places after the decimal point, counting the point itself. While digits are put in the
;; text, <PutPointOrComma> counts the digits to the next comma here. It is the low byte of a word whose high byte is
;; <FieldDigits>.
FieldDecimals = $0481

;; `PRINT USING`: the field's digit positions before the decimal point. While digits are put in the text,
;; <PutPointOrComma> counts the digits to the decimal point here.
FieldDigits = $0482

;; `PRINT USING`'s format flags, zero in free format: bit 6 = commas, bit 5 = leading asterisks, bit 4 = a floating $,
;; bit 3 = a + on positive numbers, bit 2 = the sign after the number, bit 0 = exponential notation. The byte after it
;; is 3 when commas are wanted, otherwise 0.
FormatFlags = $0483

;; A copy of the accumulator from which <CountEndingZeros> takes one digit after the other.
ZerosNumber = $0486

;; <ZerosNumber> as it was before its last digit was taken off.
ZerosPrevious = $048E

;; The low half of the 16-byte product of two doubles, while <MultiplyDouble> and the division work. The high half is
;; <AccumulatorDoubleLow> to <AccumulatorHigh> and the byte after it.
ProductLow = $0497

;; The byte below a double's mantissa at <AccumulatorDoubleLow>. It holds the bits a calculation shifts out, which
;; <RoundDouble> rounds by. Bit 5 stands for all lower bits that were lost.
AccumulatorGuard = $049E

;; The low four mantissa bytes of a double precision number, which starts here. The rest is <AccumulatorLow> and
;; <AccumulatorHigh>.
;; Also: DFACLO (GWBAS)
AccumulatorDoubleLow = $049F

;; The next two bytes of a double, between <AccumulatorDoubleLow> and <AccumulatorLow>.
AccumulatorMiddle = $04A1

;; The byte of a double just below the four bytes that a single keeps, from <AccumulatorLow>. <DoubleToSingle> rounds
;; by it.
BitsBelowSingle = $04A2

;; The accumulator, which GW-BASIC calls the FAC. It holds an integer, the address of a string's descriptor, or the low
;; mantissa word of a single or double precision number.
;; Also: FACLO (GWBAS)
AccumulatorLow = $04A3

;; The high mantissa byte of the number in the accumulator. Bit 7 is the sign, in the place of the mantissa's top bit,
;; which is always 1. Read as a word it has the exponent, <Fac>, in the high byte. This word and <AccumulatorLow> make
;; a single precision number.
AccumulatorHigh = $04A5

;; The accumulator's exponent, plus $80, or zero when the number is zero. A number is the exponent's power of two times
;; a mantissa from 0.5 to 1.
;; Also: FAC (GWBAS)
Fac = $04A6

;; The sign of the result being worked out, in bit 7, while the mantissa in the accumulator has its top bit in the
;; sign's place. Rounding puts it into <AccumulatorHigh>. It also gives the sign of the number that an overflow or a
;; division by zero leaves.
ResultSign = $04A7

;; How an overflow prints: 0 always, 1 once, while a number is read or a function or power worked out, and then it
;; becomes 2.
;; Also: FLGOVC (GWBAS)
OverflowPrint = $04A8

;; <OverflowPrint> as number input left it, so `INPUT` can tell a number overflowed.
;; Also: OVCSTR (GWBAS)
OverflowSaved = $04A9

;; The guard byte below <ArgumentLow>: the bits that a double precision argument loses when it is shifted right. Bit 5
;; stays set once a 1 has passed through it.
ArgumentGuard = $04AA

;; The second number of a double precision operation, eight bytes in the accumulator's format. The first word here is
;; its lowest mantissa word.
ArgumentLow = $04AB

;; The third and fourth bytes of the double at <ArgumentLow>. <SqrFunction> keeps a single at <ArgumentLow>, whose sign
;; and exponent are the word here.
ArgumentMiddle = $04AD

;; The high mantissa byte of the second number, with its sign in bit 7. Read as a word it has the exponent in the high
;; byte.
ArgumentHigh = $04B1

;; The second operand's exponent, zero when that number is zero. The operand is the eight bytes that end here, from
;; <ArgumentLow>, laid out as the accumulator is. <PowerByMultiplying> keeps its integer power in the word here.
Argument = $04B2

;; Where a number is made into text: a byte for the sign that `PRINT USING` may want, the sign, and then the digits,
;; ending in a zero byte.
NumberBuffer = $04B3

;; The highest file number that may be opened: 4. File 0 is the one that `LOAD`, `SAVE`, `LIST` and the like use.
HighestFile = $04DF

;; The address of the table of file blocks at $070E. It has a word for each file number, with the address of that
;; file's block.
FileBlockTable = $04E0

;; The address of the byte 51 bytes into file 0's block. <LayOutMemory> sets it, and nothing in this ROM reads it.
FileZeroBuffer = $04E4

;; The address of the control block of the file that characters are read from or printed to, or 0 for the keyboard and
;; the screen. See <FindFile> for the block's layout.
ActiveFile = $04E9

;; Nonzero when the program is to run once it is loaded: for `RUN` with a file name and `LOAD` with `,R`.
;; Also: RUNFLG (GWBAS)
RunWhenLoaded = $04EF

;; The name of the file being opened, saved or loaded: eight characters and an extension of three, filled up with
;; spaces.
;; Also: FILNAM (GWBAS)
FileName = $04F0

;; BASIC's data segment. It is in segment 0, at the start of the area that the BIOS leaves to programs, where the
;; interrupt routines can find it.
BasicSegment = $0510

;; Which files stay open when files are closed: bit 0 = file 0, which a program is being loaded from, bit 7 = all of
;; them, after `,R`. It is $FF while BASIC starts up.
;; Also: NLONLY (GWBAS)
KeepFilesOpen = $0536

;; The horizontal position of the second end of a line or box. <SetPoint> sets it to <LastX>.
PointX = $0537

;; The vertical position of the second end of a line or box. <SetPoint> sets it to <LastY>.
PointY = $0539

;; The vertical position of the last point a graphics statement named, which `STEP` counts from. A mode change puts it
;; halfway down the screen.
LastY = $053B

;; The horizontal position of the last point a graphics statement named, which `STEP` counts from. A change to a
;; graphics mode puts it halfway across the screen.
LastX = $053D

;; The header of a cassette file being written, 17 bytes: the mark $A5, the name's 8 characters, the type, then
;; <TapeHeaderLength>, <TapeHeaderSegment>, <TapeHeaderOffset> and a byte. The name and the type also say which file to
;; look for when one is opened for input.
TapeHeader = $053F

;; The 8 characters of the file's name in <TapeHeader>.
TapeHeaderName = $0540

;; The type of a cassette file, in the header that is written: 0 for data, $40 for a program saved as text, $80 for a
;; program in tokens, $A0 for a protected one, and 1 for a memory image from `BSAVE`.
CassetteFileType = $0548

;; The number of bytes in the program or memory image that <TapeHeader> describes. A word.
TapeHeaderLength = $0549

;; The segment that the memory image in <TapeHeader> came from. A word.
TapeHeaderSegment = $054B

;; The offset that the memory image in <TapeHeader> came from. A word.
TapeHeaderOffset = $054D

;; Nonzero while the cassette file open for input has characters left. `EOF` is true when it is 0.
CassetteHasMore = $0550

;; The character that <KeepCassetteCharacter> gave back to the file `CAS1:`, to be read again. Zero when there is none.
KeptCassetteCharacter = $0551

;; The character that <KeepKeyboardCharacter> gave back to the file `KYBD:`, to be read again. Zero when there is none.
KeptKey = $0552

;; The 256-byte cassette buffer. The first byte is the number of bytes in use, with itself, or 0 when all 256 are and
;; more blocks follow. <ReadCassetteHeader> reads a file's header here too.
CassetteBuffer = $0553

;; The texts of the function keys F1 to F10, 16 bytes each: up to 15 characters and a zero byte. `KEY` changes them.
FunctionKeys = $0653

;; The offset in the screen's memory, segment $B800, of the byte that holds the current pixel.
PixelAddress = $06F3

;; The bits of the current pixel in its byte: one bit in high resolution, two in medium resolution.
PixelMask = $06F5

;; The color to plot in, repeated for every pixel of a byte.
PixelColor = $06F6

;; The routine that moves one pixel along a line's longer direction, <MoveDown>, <MoveRight> or <MoveLeft>.
LineLongStep = $06F7

;; The routine that moves one pixel along a line's shorter direction, <MoveDown>, <MoveRight> or <MoveLeft>.
LineShortStep = $06F9

;; The distance between a line's ends in its longer direction.
;; Also: MAXDEL (GWBAS)
LineLongDelta = $06FB

;; The distance between a line's ends in its shorter direction.
;; Also: MINDEL (GWBAS)
LineShortDelta = $06FD

;; Set to 1 when a file name has a period, and to 0 when not. Nothing in the ROM reads it.
NameHasPeriod = $06FF

;; The address just past the last byte that `SAVE` or `BSAVE` writes.
SaveEnd = $0704

;; The table that <FileBlockTable> points at, five words, with the blocks of files 0 to 4 after it.
FileBlocks = $070E

;; Not a variable. C1.00 reads this address of the data segment by mistake: the byte it wants is at the same offset in
;; the ROM (see <AdvanceRandom>).
MisreadMultiplier = $626D

;; `Syntax error`.
;; Also: ERRSN (GWBAS)
ERROR_BAD_SYNTAX = $02

;; `RETURN without GOSUB`.
;; Also: ERRRG (GWBAS)
ERROR_RETURN_WITHOUT_GOSUB = $03

;; `Out of DATA`.
;; Also: ERROD (GWBAS)
ERROR_OUT_OF_DATA = $04

;; `Out of memory`.
;; Also: ERROM (GWBAS)
ERROR_OUT_OF_MEMORY = $07

;; `Undefined line number`.
;; Also: ERRUS (GWBAS)
ERROR_UNDEFINED_LINE = $08

;; `Subscript out of range`.
;; Also: ERRBS (GWBAS)
ERROR_SUBSCRIPT_OUT_OF_RANGE = $09

;; `Illegal direct`.
;; Also: ERRID (GWBAS)
ERROR_ILLEGAL_DIRECT = $0C

;; `Type mismatch`.
;; Also: ERRTM (GWBAS)
ERROR_TYPE_MISMATCH = $0D

;; `Out of string space`.
;; Also: ERRSO (GWBAS)
ERROR_OUT_OF_STRING_SPACE = $0E

;; `String too long`.
;; Also: ERRLS (GWBAS)
ERROR_STRING_TOO_LONG = $0F

;; `String formula too complex`.
;; Also: ERRST (GWBAS)
ERROR_STRING_FORMULA_TOO_COMPLEX = $10

;; `Can't continue`.
;; Also: ERRCN (GWBAS)
ERROR_CANT_CONTINUE = $11

;; `No RESUME`.
;; Also: ERRNR (GWBAS)
ERROR_NO_RESUME = $13

;; `Line buffer overflow`.
;; Also: ERRLBO (GWBAS)
ERROR_LINE_BUFFER_OVERFLOW = $17

;; `FOR Without NEXT`.
;; Also: ERRFN (GWBAS)
ERROR_FOR_WITHOUT_NEXT = $1A

;; `WHILE without WEND`.
;; Also: ERRWH (GWBAS)
ERROR_WHILE_WITHOUT_WEND = $1D

;; `Internal error`.
ERROR_INTERNAL = $33

;; `Bad file number`.
ERROR_BAD_FILE_NUMBER = $34

;; `File not found`.
ERROR_FILE_NOT_FOUND = $35

;; `Bad file mode`.
ERROR_BAD_FILE_MODE = $36

;; `File already open`.
ERROR_FILE_ALREADY_OPEN = $37

;; `Device I/O Error`.
ERROR_DEVICE_IO = $39

;; `Input past end`.
ERROR_INPUT_PAST_END = $3E

;; The token of `END`.
TOKEN_END = $81

;; The token of `FOR`.
TOKEN_FOR = $82

;; The token of `NEXT`.
TOKEN_NEXT = $83

;; The token of `DATA`.
TOKEN_DATA = $84

;; The token of `INPUT`.
TOKEN_INPUT = $85

;; The token of `DIM`.
TOKEN_DIM = $86

;; The token of `READ`.
TOKEN_READ = $87

;; The token of `LET`.
TOKEN_LET = $88

;; The token of `GOTO`.
TOKEN_GOTO = $89

;; The token of `RUN`.
TOKEN_RUN = $8A

;; The token of `IF`.
TOKEN_IF = $8B

;; The token of `RESTORE`.
TOKEN_RESTORE = $8C

;; The token of `GOSUB`.
TOKEN_GOSUB = $8D

;; The token of `RETURN`.
TOKEN_RETURN = $8E

;; The token of `REM`.
TOKEN_REM = $8F

;; The token of `STOP`.
TOKEN_STOP = $90

;; The token of `PRINT`.
TOKEN_PRINT = $91

;; The token of `CLEAR`.
TOKEN_CLEAR = $92

;; The token of `LIST`.
TOKEN_LIST = $93

;; The token of `NEW`.
TOKEN_NEW = $94

;; The token of `ON`.
TOKEN_ON = $95

;; The token of `WAIT`.
TOKEN_WAIT = $96

;; The token of `DEF`.
TOKEN_DEF = $97

;; The token of `POKE`.
TOKEN_POKE = $98

;; The token of `CONT`.
TOKEN_CONT = $99

;; The token of `OUT`.
TOKEN_OUT = $9C

;; The token of `LPRINT`.
TOKEN_LPRINT = $9D

;; The token of `LLIST`.
TOKEN_LLIST = $9E

;; The token of `WIDTH`.
TOKEN_WIDTH = $A0

;; The token of `ELSE`.
TOKEN_ELSE = $A1

;; The token of `TRON`.
TOKEN_TRON = $A2

;; The token of `TROFF`.
TOKEN_TROFF = $A3

;; The token of `SWAP`.
TOKEN_SWAP = $A4

;; The token of `ERASE`.
TOKEN_ERASE = $A5

;; The token of `EDIT`.
TOKEN_EDIT = $A6

;; The token of `ERROR`.
TOKEN_ERROR = $A7

;; The token of `RESUME`.
TOKEN_RESUME = $A8

;; The token of `DELETE`.
TOKEN_DELETE = $A9

;; The token of `AUTO`.
TOKEN_AUTO = $AA

;; The token of `RENUM`.
TOKEN_RENUM = $AB

;; The token of `DEFSTR`.
TOKEN_DEFSTR = $AC

;; The token of `DEFINT`.
TOKEN_DEFINT = $AD

;; The token of `DEFSNG`.
TOKEN_DEFSNG = $AE

;; The token of `DEFDBL`.
TOKEN_DEFDBL = $AF

;; The token of `LINE`.
TOKEN_LINE = $B0

;; The token of `WHILE`.
TOKEN_WHILE = $B1

;; The token of `WEND`.
TOKEN_WEND = $B2

;; The token of `CALL`.
TOKEN_CALL = $B3

;; The token of `WRITE`.
TOKEN_WRITE = $B7

;; The token of `OPTION`.
TOKEN_OPTION = $B8

;; The token of `RANDOMIZE`.
TOKEN_RANDOMIZE = $B9

;; The token of `OPEN`.
TOKEN_OPEN = $BA

;; The token of `CLOSE`.
TOKEN_CLOSE = $BB

;; The token of `LOAD`.
TOKEN_LOAD = $BC

;; The token of `MERGE`.
TOKEN_MERGE = $BD

;; The token of `SAVE`.
TOKEN_SAVE = $BE

;; The token of `COLOR`.
TOKEN_COLOR = $BF

;; The token of `CLS`.
TOKEN_CLS = $C0

;; The token of `MOTOR`.
TOKEN_MOTOR = $C1

;; The token of `BSAVE`.
TOKEN_BSAVE = $C2

;; The token of `BLOAD`.
TOKEN_BLOAD = $C3

;; The token of `SOUND`.
TOKEN_SOUND = $C4

;; The token of `BEEP`.
TOKEN_BEEP = $C5

;; The token of `PSET`.
TOKEN_PSET = $C6

;; The token of `PRESET`.
TOKEN_PRESET = $C7

;; The token of `SCREEN`.
TOKEN_SCREEN = $C8

;; The token of `KEY`.
TOKEN_KEY = $C9

;; The token of `LOCATE`.
TOKEN_LOCATE = $CA

;; The token of `TO`.
TOKEN_TO = $CC

;; The token of `THEN`.
TOKEN_THEN = $CD

;; The token of `TAB(`.
TOKEN_TAB = $CE

;; The token of `STEP`.
TOKEN_STEP = $CF

;; The token of `USR`.
TOKEN_USR = $D0

;; The token of `FN`.
TOKEN_FN = $D1

;; The token of `SPC(`.
TOKEN_SPC = $D2

;; The token of `NOT`.
TOKEN_NOT = $D3

;; The token of `ERL`.
TOKEN_ERL = $D4

;; The token of `ERR`.
TOKEN_ERR = $D5

;; The token of `STRING$`.
TOKEN_STRING = $D6

;; The token of `USING`.
TOKEN_USING = $D7

;; The token of `INSTR`.
TOKEN_INSTR = $D8

;; The token of `'`.
TOKEN_APOSTROPHE = $D9

;; The token of `VARPTR`.
TOKEN_VARPTR = $DA

;; The token of `CSRLIN`.
TOKEN_CSRLIN = $DB

;; The token of `POINT`.
TOKEN_POINT = $DC

;; The token of `OFF`.
TOKEN_OFF = $DD

;; The token of `INKEY$`.
TOKEN_INKEY = $DE

;; The token of `>`.
TOKEN_GREATER = $E6

;; The token of `=`.
TOKEN_EQUAL = $E7

;; The token of `<`.
TOKEN_LESS = $E8

;; The token of `+`.
TOKEN_PLUS = $E9

;; The token of `-`.
TOKEN_MINUS = $EA

;; The token of `*`.
TOKEN_TIMES = $EB

;; The token of `/`.
TOKEN_DIVIDE = $EC

;; The token of `^`.
TOKEN_POWER = $ED

;; The token of `AND`.
TOKEN_AND = $EE

;; The token of `OR`.
TOKEN_OR = $EF

;; The token of `XOR`.
TOKEN_XOR = $F0

;; The token of `EQV`.
TOKEN_EQV = $F1

;; The token of `IMP`.
TOKEN_IMP = $F2

;; The token of `MOD`.
TOKEN_MOD = $F3

;; The token of `\`.
TOKEN_IDIV = $F4

;; The byte before a function's number in a program line.
TOKEN_FUNCTION = $FF

;; The function number of `LEFT$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LEFT = $81

;; The function number of `RIGHT$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_RIGHT = $82

;; The function number of `MID$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_MID = $83

;; The function number of `SGN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_SGN = $84

;; The function number of `INT`, the byte after <TOKEN_FUNCTION>.
FUNCTION_INT = $85

;; The function number of `ABS`, the byte after <TOKEN_FUNCTION>.
FUNCTION_ABS = $86

;; The function number of `SQR`, the byte after <TOKEN_FUNCTION>.
FUNCTION_SQR = $87

;; The function number of `RND`, the byte after <TOKEN_FUNCTION>.
FUNCTION_RND = $88

;; The function number of `SIN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_SIN = $89

;; The function number of `LOG`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LOG = $8A

;; The function number of `EXP`, the byte after <TOKEN_FUNCTION>.
FUNCTION_EXP = $8B

;; The function number of `COS`, the byte after <TOKEN_FUNCTION>.
FUNCTION_COS = $8C

;; The function number of `TAN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_TAN = $8D

;; The function number of `ATN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_ATN = $8E

;; The function number of `FRE`, the byte after <TOKEN_FUNCTION>.
FUNCTION_FRE = $8F

;; The function number of `INP`, the byte after <TOKEN_FUNCTION>.
FUNCTION_INP = $90

;; The function number of `POS`, the byte after <TOKEN_FUNCTION>.
FUNCTION_POS = $91

;; The function number of `LEN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LEN = $92

;; The function number of `STR$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_STR = $93

;; The function number of `VAL`, the byte after <TOKEN_FUNCTION>.
FUNCTION_VAL = $94

;; The function number of `ASC`, the byte after <TOKEN_FUNCTION>.
FUNCTION_ASC = $95

;; The function number of `CHR$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_CHR = $96

;; The function number of `PEEK`, the byte after <TOKEN_FUNCTION>.
FUNCTION_PEEK = $97

;; The function number of `SPACE$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_SPACE = $98

;; The function number of `OCT$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_OCT = $99

;; The function number of `HEX$`, the byte after <TOKEN_FUNCTION>.
FUNCTION_HEX = $9A

;; The function number of `LPOS`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LPOS = $9B

;; The function number of `CINT`, the byte after <TOKEN_FUNCTION>.
FUNCTION_CINT = $9C

;; The function number of `CSNG`, the byte after <TOKEN_FUNCTION>.
FUNCTION_CSNG = $9D

;; The function number of `CDBL`, the byte after <TOKEN_FUNCTION>.
FUNCTION_CDBL = $9E

;; The function number of `FIX`, the byte after <TOKEN_FUNCTION>.
FUNCTION_FIX = $9F

;; The function number of `PEN`, the byte after <TOKEN_FUNCTION>.
FUNCTION_PEN = $A0

;; The function number of `STICK`, the byte after <TOKEN_FUNCTION>.
FUNCTION_STICK = $A1

;; The function number of `STRIG`, the byte after <TOKEN_FUNCTION>.
FUNCTION_STRIG = $A2

;; The function number of `EOF`, the byte after <TOKEN_FUNCTION>.
FUNCTION_EOF = $A3

;; The function number of `LOC`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LOC = $A4

;; The function number of `LOF`, the byte after <TOKEN_FUNCTION>.
FUNCTION_LOF = $A5

;; What <GetNextCharacter> reads in <ConstantStandIn> after a constant. It then goes on with the text after the
;; constant.
;; Also: CONCN2 (GWBAS)
CONSTANT_SCANNED = $10

;; What <CurrentCharacter> reads in <ConstantStandIn> for a constant it has already read. It returns the constant's
;; token again.
;; Also: CONCON (GWBAS)
CONSTANT_REREAD = $1E

;; A hexadecimal constant (`&BH`), stored with two bytes.
;; Also: HEXCON (GWBAS)
HEX_CONSTANT = $0C

;; An integer, stored with two bytes.
;; Also: INTCON (GWBAS)
INTEGER_CONSTANT = $1C

;; A line number `RUN` has turned into its line's address, less one, with two bytes.
;; Also: PTRCON (GWBAS)
LINE_POINTER = $0D

;; A line number, stored with two bytes.
;; Also: LINCON (GWBAS)
LINE_NUMBER = $0E

;; An octal constant (`&O`), stored with two bytes.
;; Also: OCTCON (GWBAS)
OCTAL_CONSTANT = $0B

;; An integer from 10 to 255, stored with one byte.
;; Also: IN2CON (GWBAS)
SHORT_INTEGER = $0F

;; The integers 0 to 9 are this value through this value plus 9, with no extra bytes.
;; Also: ONECON (GWBAS)
SMALL_INTEGER = $11

;; The operation number of <CallDevice> for `WIDTH`.
DEVICE_WIDTH = $14

;; The operation number of <CallDevice> that opens a file.
DEVICE_OPEN = $00

;; The offset of the device number in a file's control block (<FindFile>). A number from 0 to 8 is a disk drive, for
;; Disk BASIC.
FILE_DEVICE = $2E

;; Where a file's control block holds its column, from 0.
FILE_COLUMN = $32

;; The operation number of <CallDevice> that closes a file.
DEVICE_CLOSE = $02

;; The operation number of <CallDevice> that writes a character.
DEVICE_PRINT = $06

;; The operation number of <CallDevice> that reads a character.
DEVICE_READ = $08

;; The operation number of <CallDevice> for `LOC`.
DEVICE_LOC = $0A

;; The operation number of <CallDevice> for `LOF`.
DEVICE_LOF = $0C

;; The operation number of <CallDevice> for `EOF`.
DEVICE_EOF = $0E

;; The operation number of <CallDevice> that puts back the character just read.
DEVICE_UNREAD = $12

;; The device number of the cassette, `CAS1:`. The others are $FF for `KYBD:`, $FE for `SCRN:` and $FD for `LPT1:`.
CASSETTE_DEVICE = $FC

;; The offset of the file type in a file's control block (<FindFile>).
FILE_TYPE = $31

;; The offset of the buffer in a file's control block (<FindFile>).
FILE_DATA = $33
