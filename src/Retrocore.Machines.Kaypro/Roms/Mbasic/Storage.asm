; retrocore: style=strict
;; MBASIC 5.21: the interpreter's variables and messages
;;
;; The interpreter's own variables, at $0774-$0C3F, with the values MBASIC.COM starts them at, and the four
;; messages after them, to $0C4F. GW-BASIC declares them in GWDATA.ASM, nearly in this order; the terminal's
;; width is in GWRAM.ASM there. Unlike a ROM BASIC, MBASIC needs no copy of initial values: they are part of
;; the program, and <Initialize> sets the rest from the command line and CP/M.
;;
;; In order: the output and console state, the pointers to the program and the current line, the disk files,
;; the line buffers, the interpreter's state, the user-defined functions' parameters, `FOR` and `NEXT`,
;; `OPTION BASE`, `CHAIN` and `MERGE`, the math package's accumulators, and <FormatNumber>'s buffer. The messages
;; follow.

.assert * = $0774, "The interpreter's variables start here."

; The output and console.

;; The address each USR function calls, USR0 to USR9. `DEF USR` sets them, and each starts at <IllegalFunctionCall>.
;; Also: USRTAB (GWBAS)
UserRoutines:
    .word IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall
    .word IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall, IllegalFunctionCall

;; The number of nulls printed after a carriage return. `NULL` sets it.
;; Also: NULCNT (GWBAS)
NullCount:
    .byte 1

;; The key the Control-C check read and kept, to be read next. Zero when none is waiting.
;; Also: CHARC (L2BAS)
HeldKey:
    .byte 0

;; The last error's code, which `EDIT` uses after a syntax error.
;; Also: ERRFLG (GWBAS)
LastError:
    .byte 0

;; The last printer operation. Zero means a line feed, and nonzero a print command. Nothing in this program
;; reads it. GW-BASIC keeps it for an Okidata printer only.
;; Also: LPTLST (GWBAS)
LastPrinterOperation:
    .byte 0

;; The printer's carriage position, for `LPOS` and `LPRINT`'s commas.
;; Also: LPTPOS (GWBAS)
PrinterColumn:
    .byte 0

;; Nonzero while output goes to the printer (`LPRINT`, `LLIST`).
;; Also: PRTFLG (GWBAS)
PrinterOutput:
    .byte 0

;; The last printer column where a comma starts a new print zone.
;; Also: NLPPOS (GWBAS)
PrinterZone:
    .byte 112

;; The printer's width. `WIDTH LPRINT` sets it, and 255 is no limit.
;; Also: LPTSIZ (GWBAS)
PrinterWidth:
    .byte 132

;; The terminal's width, where `PRINT` starts a new line. `WIDTH` sets it.
;; Also: LINLEN (GWBAS)
TerminalWidth:
    .byte 80

;; The last terminal column where a comma starts a new print zone.
;; Also: CLMLST (GWBAS)
TerminalZone:
    .byte 56

;; Nonzero while the line editor is echoing deleted characters, after a backslash.
;; Also: RUBSW (GWBAS)
RuboutEcho:
    .byte 0

;; Nonzero while Control-O suppresses output. `INPUT`, <ReadyForCommand> and errors clear it.
;; Also: CNTOFL (GWBAS)
OutputSuppressed:
    .byte 0

;; The data block of the file being read or written, or zero for the console.
;; Also: PTRFIL (GWBAS)
ActiveFile:
    .word 0

; The program's memory.

;; The top of the stack, below string space. <Initialize>, <LayOutMemory> and `CLEAR` set it.
;; Also: TOPMEM (GWBAS)
StackTop:
    .word $60A3

;; The line being run: $FFFF in direct mode, $FFFE while BASIC starts up.
;; Also: CURLIN (GWBAS)
CurrentLine:
    .word $FFFE

;; The program's first line. <LayOutMemory> sets it above the files' buffers.
;; Also: TXTTAB (GWBAS)
ProgramStart:
    .word $6040

;; The message the overflow routine prints: <OverflowMessage>, or <DivisionByZeroMessage> for a division by zero.
;; Also: OVERRI (GWBAS)
MathErrorMessage:
    .word OverflowMessage

; The disk files.

;; Nonzero when `LOAD` or `RUN` is to run the program once it is loaded.
;; Also: RUNFLG (GWBAS)
RunAfterLoad:
    .byte 0

;; <HighestFile>, saved while `LOAD` sets the file count to zero so the files stay open.
SavedFileCount:
    .byte 0

;; Nonzero when the sector routine writes the random file's sector, and zero when it reads it.
RandomWrite:
    .byte 0

    .byte 0                         ; nothing reads this byte

;; File 0's data block, which `LOAD`, `SAVE`, `MERGE` and the rest use for the program.
ProgramFile:
    .word 0

;; Each file's data block, files 0 to 15. <LayOutMemory> allocates <HighestFile> of them after file 0, which is the
;; program's. No checked document names this table.
;; Also: FILPTR (UNKN)
FileBlocks:
    .res 32

;; The highest file number, which `/F:` sets. It is 3 when the switch is not given. No checked document names it.
;; Also: MAXFIL (UNKN)
HighestFile:
    .byte 0

;; How many characters of the variable name being looked up follow its first two.
;; Also: NAMCNT (GWBAS)
NameLength:
    .byte 0

;; The characters of the variable name being looked up past its first two, which <FindVariable> compares.
;; Also: NAMBUF (GWBAS)
NameBuffer:
    .res 38

;; <FindVariable>'s work word while it saves a long name.
;; Also: NAMTMP (GWBAS)
NameWork:
    .word 0

;; The first 16 bytes of a second file control block, which `NAME` uses for the file's old name. The rename reads
;; the old name here and the new one in <FileControlBlock>, 16 bytes on.
;; Also: FILNA2 (GWBAS)
OldFileName:
    .res 16

;; The file control block of the file being opened. This byte is its drive, 0 for the current one. The name
;; follows, then the extension, and the extent is 12 bytes from here.
;; Also: FILNAM (GWBAS), FILDEV (GWBAS)
FileControlBlock:
    .byte 0

;; The file name, eight bytes, padded with spaces.
;; Also: FILNM (GWBAS)
FileName:
    .res 8

;; The file name's extension, three bytes, padded with spaces.
;; Also: FILEXT (GWBAS)
FileExtension:
    .res 3

    .res 21                         ; the extent, then the rest of the file control block

;; CP/M's version, from BDOS function 12. Zero before CP/M 2.
;; Also: CPMVRN (GWBAS)
CpmVersion:
    .byte 0

;; The BDOS function that reads a random record: 33, or a sequential read before CP/M 2.
;; Also: CPMREA (GWBAS)
ReadFunction:
    .byte 0

;; The BDOS function that writes a random record: 34, or a sequential write before CP/M 2.
;; Also: CPMWRI (GWBAS)
WriteFunction:
    .byte 0

; The line buffers.

;; A colon before <CrunchBuffer>. The crunched line's text pointer starts on it, and input can be restarted there.
CrunchColon:
    .byte ':'

;; The crunch buffer. <Tokenize> turns the typed line into tokens here.
;; Also: KBUF (GWBAS)
CrunchBuffer:
    .res 318

;; A comma before <InputBuffer>. `INPUT`'s data pointer always starts on a comma.
;; Also: BUFMIN (GWBAS)
InputComma:
    .byte ','

;; The line typed, which a direct statement runs from and `INPUT` reads. It must sit below <NewDescriptor>.
;; Also: BUF (GWBAS)
InputBuffer:
    .res 258

;; The byte after <InputBuffer>, where the line editor stops a long line.
;; Also: ENDBUF (GWBAS)
InputEnd:
    .byte 0

; The interpreter's state.

;; The terminal's cursor column, for `POS`, `TAB` and commas.
;; Also: TTYPOS (GWBAS)
CursorColumn:
    .byte 0

;; Nonzero while <FindVariable> looks up an array for `DIM`.
;; Also: DIMFLG (GWBAS)
Dimensioning:
    .byte 0

;; The type of the value in <Fac>: 2 integer, 3 string, 4 single, 8 double.
;; Also: VALTYP (GWBAS)
ValueType:
    .byte 0

;; Nonzero while <Tokenize> copies a `DATA` statement's words unchanged. The same byte holds the operator
;; number just before it is applied.
;; Also: DORES (GWBAS), OPRTYP (GWBAS)
TokenizeState:
    .byte 0

;; How <Tokenize> treats a number: 0 makes it a constant, 1 stores the line-number token and the binary
;; line number, and -1 leaves the digits, inside a variable name.
;; Also: DONUM (GWBAS)
NumberMode:
    .byte 0

;; The text pointer after a constant, which <GetNextCharacter> returns to after the constant.
;; Also: CONTXT (GWBAS)
ConstantText:
    .word 0

;; The token of the constant <GetNextCharacter> has just scanned.
;; Also: CONSAV (GWBAS)
ConstantToken:
    .byte 0

;; The constant's type, as in <ValueType>.
;; Also: CONTYP (GWBAS)
ConstantType:
    .byte 0

;; The saved constant: four bytes, and four more for a double. A single's high mantissa and exponent are
;; the two bytes at <ConstantLow>+2. A double is all eight bytes from here.
;; Also: CONLO (GWBAS)
ConstantLow:
    .word 0
    .res 6

;; The top of string space, the highest byte BASIC uses.
;; Also: MEMSIZ (GWBAS)
MemoryTop:
    .word 0

;; The next free descriptor in <TemporaryDescriptors>.
;; Also: TEMPPT (GWBAS)
NextTemporary:
    .word 0

;; The temporary string descriptors, ten of three bytes: a string's length and its address.
;; Also: TEMPST (GWBAS)
TemporaryDescriptors:
    .res 30

;; The descriptor of the string a string function builds. This byte is its length.
;; Also: DSCTMP (GWBAS)
NewDescriptor:
    .byte 0

;; The address in <NewDescriptor>: where the string being built is.
;; Also: DSCPTR (GWBAS)
DescriptorText:
    .word 0

;; The bottom of the strings in string space. Free space is below it.
;; Also: FRETOP (GWBAS)
StringsBottom:
    .word 0

;; A work word: <EvaluateExpression>, <FormatNumber>, user functions, arrays and garbage collection.
;; Also: TEMP3 (GWBAS)
Work3:
    .word 0

;; A work word for garbage collection, and <Initialize>'s pointer to the file to run.
;; Also: TEMP8 (GWBAS)
Work8:
    .word 0

;; The text pointer after a `FOR` statement.
;; Also: ENDFOR (GWBAS)
ForText:
    .word 0

;; The line of the `DATA` statement being read, for an error in it.
;; Also: DATLIN (GWBAS)
DataLine:
    .word 0

;; Nonzero when <FindVariable> is not to take a subscript: `FOR` and user functions.
;; Also: SUBFLG (GWBAS)
SubscriptMode:
    .byte 0

;; Nonzero for `READ`, and zero for `INPUT`. The same byte says whether a `PRINT USING` pass printed a value.
;; Also: FLGINP (GWBAS), USFLG (GWBAS)
ReadingData:
    .byte 0

;; A work word: the address of the variable `LET` or `FOR` assigns, or the text pointer that `NEXT`, `CLEAR`, `CALL`
;; and the file statements keep while they work.
;; Also: TEMP (GWBAS)
Work:
    .word 0

;; Nonzero when line numbers in the program have been turned into pointers.
;; Also: PTRFLG (GWBAS)
LinePointers:
    .byte 0

;; Nonzero while `AUTO` numbers lines.
;; Also: AUTFLG (GWBAS)
AutoNumbering:
    .byte 0

;; The line number `AUTO` offers next.
;; Also: AUTLIN (GWBAS)
AutoLine:
    .word 0

;; `AUTO`'s increment.
;; Also: AUTINC (GWBAS)
AutoIncrement:
    .word 0

;; The text pointer <NextStatement> saves at each statement, for `RESUME`.
;; Also: SAVTXT (GWBAS)
StatementText:
    .word 0

;; The stack pointer <NextStatement> saves at each statement, which an error restores.
;; Also: SAVSTK (GWBAS)
StatementStack:
    .word 0

;; `ERL`: the line of the last error.
;; Also: ERRLIN (GWBAS)
ErrorLine:
    .word 0

;; The current line for `EDIT` and `LIST`, ".": the last listed, typed or in error.
;; Also: DOT (GWBAS)
EditLine:
    .word 0

;; The text pointer of the last error, for `RESUME`.
;; Also: ERRTXT (GWBAS)
ErrorText:
    .word 0

;; The `ON ERROR GOTO` line's text, or zero when errors are not trapped.
;; Also: ONELIN (GWBAS)
ErrorTrap:
    .word 0

;; Nonzero while an error trap routine runs.
;; Also: ONEFLG (GWBAS)
InErrorHandler:
    .byte 0

;; A work word <EvaluateExpression> keeps across operators. <FormatNumber>, user functions and arrays use it too.
;; Also: TEMP2 (GWBAS)
Work2:
    .word 0

;; The line `STOP`, `END` or Control-C stopped in, for `CONT`.
;; Also: OLDLIN (GWBAS)
StoppedLine:
    .word 0

;; The text pointer of the statement to run next, for `CONT`.
;; Also: OLDTXT (GWBAS)
StoppedText:
    .word 0

;; The simple variables, after the program.
;; Also: VARTAB (GWBAS)
VariablesStart:
    .word 0

;; The arrays, after the simple variables.
;; Also: ARYTAB (GWBAS)
ArraysStart:
    .word 0

;; The end of the arrays: the first free byte.
;; Also: STREND (GWBAS)
ArraysEnd:
    .word 0

;; The next `DATA` item. `RESTORE` sets it before the program.
;; Also: DATPTR (GWBAS)
DataPointer:
    .word 0

;; Each letter's default type, A to Z, as in <ValueType>. `CLEAR` sets them to single, and `DEFSTR`,
;; `DEFINT`, `DEFSNG` and `DEFDBL` change them.
;; Also: DEFTBL (GWBAS)
DefaultTypes:
    .res 26

; The user-defined functions' parameters.

;; The previous parameter block on the stack, for garbage collection.
;; Also: PRMSTK (GWBAS)
PreviousParameters:
    .word 0

;; The number of bytes in <ActiveParameters>.
;; Also: PRMLEN (GWBAS)
ParameterLength:
    .word 0

;; The active function's parameters, which <FindVariable> searches before the simple variables.
;; Also: PARM1 (GWBAS)
ActiveParameters:
    .res 100

;; The previous parameter block, <PreviousParameters> at first, for garbage collection.
;; Also: PRMPRV (GWBAS)
ParameterChain:
    .word 0

;; The number of bytes in <NewParameters>.
;; Also: PRMLN2 (GWBAS)
NewParameterLength:
    .word 0

;; The parameters of the function being called, built here before they become <ActiveParameters>.
;; Also: PARM2 (GWBAS)
NewParameters:
    .res 100

;; Nonzero while <FindVariable> searches <ActiveParameters>, before the simple variables.
;; Also: PRMFLG (GWBAS)
SearchingParameters:
    .byte 0

;; Where <FindVariable>'s search of simple variables stops: <ArraysStart>, or the end of <ActiveParameters>.
;; Garbage collection keeps a pointer here too. Its high byte is read at <SearchLimit>+1.
;; Also: ARYTA2 (GWBAS)
SearchLimit:
    .word 0

;; Zero when no user function is active, so <FindVariable> need not search <ActiveParameters>.
;; Also: NOFUNS (GWBAS)
NoFunctions:
    .byte 0

;; Garbage collection's pointer through the parameter blocks, and `CHAIN`'s work word.
;; Also: TEMP9 (GWBAS)
Work9:
    .word 0

;; The number of user functions active.
;; Also: FUNACT (GWBAS)
ActiveFunctions:
    .word 0

; FOR and NEXT, OPTION BASE.

;; Zero while `INPUT` checks its line on the first pass, and nonzero while it assigns the line.
;; Also: INPPAS (GWBAS)
InputPass:
    .byte 0

;; The text pointer at the start of a `NEXT`.
;; Also: NXTTXT (GWBAS)
NextText:
    .word 0

;; Zero while `FOR` uses `NEXT`'s code to check for a loop to skip.
;; Also: NXTFLG (GWBAS)
CheckingLoop:
    .byte 0

;; `FOR`'s start value, single precision, kept until the limit and the step have been evaluated.
;; Also: FVALSV (GWBAS)
ForStart:
    .res 4

;; The line being scanned for a `NEXT` or a `WEND`.
;; Also: NXTLIN (GWBAS)
NextScanLine:
    .word 0

;; `OPTION BASE`: the lowest subscript, 0 or 1.
;; Also: OPTVAL (GWBAS)
OptionBase:
    .byte 0

;; Nonzero once `OPTION BASE` has run. It may not run twice.
;; Also: OPTFLG (GWBAS)
OptionBaseSet:
    .byte 0

    .res 30                         ; nothing reads these bytes

; CALL, LIST and INPUT, CHAIN and MERGE.

;; A work word. `LIST` uses the low byte as its spacing flag, and `INPUT` uses the byte after it: nonzero
;; to print "? " after the prompt. `CALL` keeps an address here, and `FIELD` a length.
;; Also: TEMPA (GWBAS)
WorkA:
    .word 0

;; <StringsBottom>, saved by `CHAIN`.
;; Also: SAVFRE (GWBAS)
SavedStringBottom:
    .word 0

;; The longest random record. <Initialize> sets it from `/S:`, and it is 128 when the switch is not given.
LongestRecord:
    .word 0

;; Nonzero when a protected program has been loaded.
;; Also: PROFLG (GWBAS)
ProtectedProgram:
    .byte 0

;; Nonzero while `CHAIN MERGE` runs.
;; Also: MRGFLG (GWBAS)
Merging:
    .byte 0

;; Nonzero while `CHAIN MERGE` with `DELETE` runs.
;; Also: MDLFLG (GWBAS)
MergeDelete:
    .byte 0

;; The line after the last one `CHAIN`'s `DELETE` removes.
;; Also: CMEPTR (GWBAS)
DeleteEnd:
    .word 0

;; The first line `CHAIN`'s `DELETE` removes.
;; Also: CMSPTR (GWBAS)
DeleteStart:
    .word 0

;; Nonzero while `CHAIN` runs.
;; Also: CHNFLG (GWBAS)
Chaining:
    .byte 0

;; The line `CHAIN` starts the new program at, or zero for its first line.
;; Also: CHNLIN (GWBAS)
ChainLine:
    .word 0

;; The first `SWAP` variable's value, up to double precision.
;; Also: SWPTMP (GWBAS)
SwapValue:
    .res 8

;; Nonzero while `TRON` traces line numbers.
;; Also: TRCFLG (GWBAS)
TraceMode:
    .byte 0

; The math package.

;; The accumulator's extra low byte, kept for rounding.
AccumulatorRound:
    .byte 0

;; The first two low bytes of a double, below <AccumulatorLow>. GW-BASIC's `DFACLO` is the four bytes from
;; here, so it includes <AccumulatorMiddle>.
;; Also: DFACLO (GWBAS)
AccumulatorDoubleLow:
    .word 0

;; The double precision accumulator's third and fourth bytes.
AccumulatorMiddle:
    .word 0

;; The accumulator: an integer, a string's descriptor, or a single's low mantissa.
;; Also: FACLO (GWBAS)
AccumulatorLow:
    .word 0

;; The sign and the high bits of the accumulator's mantissa.
;; Also: FACHI (L2BAS)
AccumulatorHigh:
    .byte 0

;; The accumulator's exponent. Zero when the number is zero. GW-BASIC's `FAC` is this byte and the sign byte,
;; <ResultSign>.
;; Also: FAC (GWBAS)
Fac:
    .byte 0

;; The result's sign, complemented, while arithmetic runs. Level II keeps this at `FAC`+1, with no name.
ResultSign:
    .byte 0

;; How an overflow prints: 0 always, 1 once (for `INPUT`), then 2.
;; Also: FLGOVC (GWBAS)
OverflowPrint:
    .byte 0

;; <OverflowPrint> as number input left it, so `INPUT` can tell a number overflowed.
;; Also: OVCSTR (GWBAS)
OverflowSaved:
    .byte 0

;; Bit 7 set for <FormatNumber>'s second pass, which writes a number that fits without an exponent.
FixedNotation:
    .byte 0

;; The second accumulator's extra low byte.
ArgumentRound:
    .byte 0

;; The second accumulator's first six bytes. GW-BASIC's `ARGLO` is the seven bytes from here, including
;; <ArgumentHigh>, the high mantissa byte.
;; Also: ARGLO (GWBAS)
ArgumentLow:
    .res 6

;; The sign and the high bits of the second accumulator's mantissa.
;; Also: ARGHI (L2BAS)
ArgumentHigh:
    .byte 0

;; The second accumulator's exponent.
;; Also: ARG (GWBAS)
Argument:
    .byte 0

;; <FormatNumber>'s buffer, where a number is written as text. Double multiply and divide reuse bytes 27 to 34.
;; Also: FBUFFR (GWBAS)
NumberBuffer:
    .res 43

; The messages.

;; The text after an error's message in a program, before its line. It ends at <EmptyString>.
;; Also: INTXT (GWBAS)
LineNumberPrefix:
    .byte " in "

;; The zero that ends <LineNumberPrefix>, which is also an empty string's descriptor: a length of zero.
EmptyString:
    .byte 0

;; The prompt in direct mode.
;; Also: REDDY (GWBAS)
ReadyMessage:
    .byte "Ok", $0D, $0A, 0

;; The message when Control-C stops a program.
;; Also: BRKTXT (GWBAS)
BreakMessage:
    .byte "Break", 0

.assert * = $0C50, "The interpreter follows these messages."
