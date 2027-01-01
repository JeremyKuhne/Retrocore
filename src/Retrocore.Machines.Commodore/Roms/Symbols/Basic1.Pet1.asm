; rom: $C000-$E7F8 sha256=8ba2710289523eae4d41859433cc7f67b0d9ab2bde1ad807eb9aabe41d11e87a
; data: $C000-$C2AB
; data: $C598-$C598
; data: $C7DA-$C7DA
; data: $C800-$C800
; data: $CA46-$CA46
; data: $CB28-$CB28
; data: $CC12-$CC35
; data: $CCA8-$CCA8
; data: $CCC2-$CCC2
; data: $CDBC-$CDC0
; data: $CE0D-$CE0D
; data: $CE10-$CE10
; data: $CE3A-$CE3A
; data: $CE68-$CE68
; data: $CED8-$CED8
; data: $D01A-$D01B
; data: $D099-$D09C
; data: $D12F-$D12F
; data: $D891-$D8BE
; data: $D995-$D995
; data: $D9CB-$D9CF
; data: $DA9B-$DA9B
; data: $DC85-$DC93
; data: $DDE3-$DE23
; data: $DE72-$DE9F
; data: $DF3D-$DF44
; data: $E01A-$E047
; data: $E078-$E0B4
; data: $E0CD-$E0D1
; data: $E174-$E19A
; data: $E1E1-$E7F2
;; The names of the PET's BASIC 1, revised, $C000-$E7F8
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; 1 defines BASIC's six RAM vectors at $0300 and sends errors, the command loop, tokenizing and statements through
;; them; a root passes the listing and operand vectors to `ListTokens` and `OperandEvaluation` itself.
BASIC_RAM_VECTORS = 0

;; 1 reserves two vectors after the `USR` jump, to the float-to-integer and integer-to-float routines.
CONVERSION_VECTORS = 0

;; 1 reads the cursor's column through the kernal's `KernalPlot`, keeping `TAB`'s copy in a byte of BASIC's own.
CURSOR_COLUMN_FROM_PLOT = 0

;; 1 replaces output suppression with the three-byte disk-status descriptor.
DISK_STATUS_STRING = 0

;; 1 includes the disk-command jump table below $FFC0.
EXTENDED_DISK_VECTORS = 0

;; 1 relinks a program that `LOAD` read while a program ran in `LOAD` itself, where the VIC-20's jumps to a patch at
;; the end of BASIC (the 64's).
INLINE_LOAD_RELINK = 0

;; Input buffer page: 0 for page zero or 2 for page two.
;; Also: BUFPAG (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_PAGE = 0

;; 1 numbers the errors from 1, the kernal's first, and finds each message through a table of addresses.
NUMBERED_ERRORS = 0

;; 1 selects the output channel for `PRINT#` and `CMD` through a patch that keeps A when there is no error (the 64's
;; BASIC in its kernal chips 901227-02 and -03).
PRINT_CHANNEL_PATCH = 0

;; 1 goes to READY through `ErrorVector`, with X = $80, at start-up, at the warm start, at the end of a program and
;; after `LIST`, so that a program's handler there sees READY too, and the vector's default sends errors on and an X
;; with bit 7 set to READY (the 64's).
READY_THROUGH_ERROR_VECTOR = 0

;; 1 has `VERIFY`'s mismatch branch to `LOAD`'s jump to the error, where the VIC-20's has a jump of its own (the 64's).
SHARED_LOAD_ERROR_JUMP = 0

;; 1 starts the " ERROR" after an error's name with a space, for the 64's 40 columns, where the VIC-20's starts it with
;; a carriage return; numbered errors only.
SPACED_ERROR_SUFFIX = 0

;; 1 for the VIC-20's and the 64's kernal: its jump table, status and clock, its errors returned with carry set, and
;; BASIC's own `LOAD`, `SAVE`, `VERIFY`, `OPEN`, `CLOSE` and `SYS` over it.
STANDARD_KERNAL = 0

;; 1 puts the `USR` jump at $0310, after `SYS`'s registers, rather than at $00 (the 64's, whose 6510 has its port at
;; $00 and $01); page zero's workspace starts at $03 either way.
USR_JUMP_IN_PAGE_THREE = 0

;; Place the clock in page two.
CLOCK_IN_PAGE2 = 1

;; Retain five unused error-table bytes.
ERROR_PADDING5 = 1

;; Use the whole page-one stack.
FULL_STACK_TOP = 1

;; 1 reserves the line-width and last-print-zone bytes.
LINE_WIDTH_STORAGE = 1

;; Keep BASIC's terminal position.
LOCAL_TERMINAL_POSITION = 1

;; 1 reserves the `NULL` count byte; BASIC 1 has the code but no `NULL` token.
;; Also: NULCMD (M6502)
NULL_COMMAND = 1

;; 1 reserves the Control-O output-suppression flag where the disk-status string does not replace it.
OUTPUT_SUPPRESSION_FLAG = 1

;; Use the early hardware timer for <Functions::Rnd>(0).
RND_TIMER_9044 = 1

;; Reserve 19 stack levels.
STACK_RESERVE_19 = 1

;; Place I/O status in page two.
STATUS_IN_PAGE2 = 1

;; Place terminal storage before general scratch.
TERMINAL_FIRST = 1

;; time-output selection in MsBasic.FloatOutput.asm, not a full clock switch
TIME = 1

;; Share the variable-list and input-line pointers.
VARIABLE_LIST_IN_LINE_NUMBER = 1

;; Microsoft build target: 3 selects Commodore I/O.
REALIO = 3

;; Width of a print zone.
;; Also: CLMWID (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZONE_WIDTH = 10

;; The carriage return, which ends a line on every channel.
;; Also: CR (K4S79, HVK4)
CARRIAGE_RETURN = 13

;; Offset of "SYNTAX" in <ErrorMessages>.
;; Also: ERRSN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ERROR_SYNTAX = 16

;; The screen editor's cursor-right code, which the screen gets for a space.
CURSOR_RIGHT = 29

;; Default terminal line width.
;; Also: LINLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LINE_LENGTH = 40

;; Offset of "ILLEGAL QUANTITY" in <ErrorMessages>.
;; Also: ERRFC (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ERROR_ILLEGAL_QUANTITY = 53

;; The bit of <IoStatus> that reports the end of a file.
STATUS_END_OF_FILE = 64

;; Input buffer length in bytes.
;; Also: BUFLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_LENGTH = 80

;; The token of `END`, the first statement token.
;; Also: ENDTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TOKEN_END = 128

;; The token of `ON`, which the BASIC 4 disk commands also read as the keyword before a unit number.
;; Also: ONTK (K4S79, HVK4)
TOKEN_ON = 145

;; The screen's clear code, which the sign-on starts with.
CLEAR_SCREEN = 147

;; The token of `TO`.
;; Also: TOTK (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
TOKEN_TO = 164

;; Offset of "STRING TOO LONG" in <ErrorMessages>.
;; Also: ERRLS (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ERROR_STRING_TOO_LONG = 181

;; The PET's token for pi, a character of its own.
;; Also: PI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TOKEN_PI = 255

;; Upper stack limit.
;; Also: STKEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
STACK_END = 511

;; Start of the BASIC ROM protected by <Functions::Peek>.
;; Also: ROMLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ROM_ORIGIN = 49152

;; Three-byte writable jump used by `USR`.
;; Also: USRPOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UserVector = $00

;; Current logical channel number.
;; Also: CHANNL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), CHANL (K4S79, HVK4)
CurrentChannel = $03

;; Number of `NULL` characters to print.
;; Also: NULCNT (M6502, HV1, HV1R)
NullCount = $04

;; BASIC's own terminal position.
;; Also: TRMPOS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminalPosition = $05

;; Stored terminal line width.
;; Also: LINWID (M6502, HV2)
LineWidth = $06

;; Stored last print-zone column.
;; Also: NCMWID (M6502), NCMWFL (HV2)
LastCommaColumn = $07

;; Two-byte input line number, shared with <PokeAddress>.
;; Also: LINNUM (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
LineNumber = $08

;; Two-byte `POKE` and WAIT address scratch, sharing <LineNumber>.
;; Also: POKER (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PokeAddress = $08

;; Variable-list pointer sharing <LineNumber>.
;; Also: VARTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableListPointer = $08

;; Page-zero input buffer after the line-number and comma bytes.
;; Also: BUF (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
InputBuffer = $0A

;; Delimiter character after the page-zero input buffer.
;; Also: CHARAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Delimiter = $5A

;; One-byte integer result, sharing <Delimiter>.
;; Also: INTEGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SmallInteger = $5A

;; Second delimiter character.
;; Also: ENDCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndDelimiter = $5B

;; General counter.
;; Also: COUNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Counter = $5C

;; Array-dimensioning flag: set while `DIM` is defining arrays.
;; Also: DIMFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), KIMY (M6502)
Dimensioning = $5D

;; Value type: zero for numeric, $FF for string.
;; Also: VALTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueType = $5E

;; Integer-variable type flag.
;; Also: INTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IntegerType = $5F

;; Garbage-collection flag sharing <TokenizeState>.
;; Also: GARBFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectionState = $60

;; Tokenizer flag suppressing reserved words in `DATA`, shared with <CollectionState>.
;; Also: DORES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizeState = $60

;; Suppresses subscripted-variable recognition.
;; Also: SUBFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubscriptMode = $61

;; Distinguishes `INPUT` from `READ`.
;; Also: INPFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputMode = $62

;; Relation-operation mask, sharing <TangentSign>.
;; Also: DOMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationMask = $63

;; Tangent sign scratch, shared with <RelationMask>.
;; Also: TANSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TangentSign = $63

;; Output-suppression flag.
;; Also: CNTWFL (M6502, HV1, HV1R, HV2)
OutputSuppressed = $64

;; Page-zero pointer to the next free temporary descriptor.
;; Also: TEMPPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTemporary = $65

;; Two-byte pointer to the last-used temporary descriptor.
;; Also: LASTPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastTemporary = $66

;; Three consecutive three-byte temporary string descriptors.
;; Also: TEMPST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TemporaryDescriptors = $68

;; Two-byte index scratch.
;; Also: INDEX1 (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64), INDEX (M6502, CBM4S79, HV1, HV1R,
;;   HV2, HV4, HV4R, BV20)
Pointer1 = $71

;; Second two-byte index scratch.
;; Also: INDEX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pointer2 = $73

;; High byte of multiplication or division result scratch.
;; Also: RESHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result1 = $75

;; Second byte of multiplication or division result scratch.
;; Also: RESMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result2 = $76

;; Multiplication addend scratch, sharing <Result3>.
;; Also: ADDEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Addend = $77

;; Third result byte, shared with <Addend>.
;; Also: RESMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result3 = $77

;; Low byte of multiplication or division result scratch.
;; Also: RESLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result4 = $78

;; Two-byte pointer to the first program line, after the result overflow byte.
;; Also: TXTTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ProgramStart = $7A

;; Two-byte pointer to simple variables after the program.
;; Also: VARTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
VariablesStart = $7C

;; Two-byte pointer to arrays after the simple variables.
;; Also: ARYTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysStart = $7E

;; Two-byte pointer to the end of variable and array storage.
;; Also: STREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysEnd = $80

;; Two-byte pointer to the bottom of allocated string space.
;; Also: FRETOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringsBottom = $82

;; Two-byte pointer to a newly allocated string.
;; Also: FRESPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewString = $84

;; Two-byte upper limit of BASIC's string storage.
;; Also: MEMSIZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MemoryTop = $86

;; Current two-byte line number; its high byte is $FF for direct execution.
;; Also: CURLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CurrentLine = $88

;; Two-byte line number saved for `CONT`.
;; Also: OLDLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedLine = $8A

;; Two-byte text pointer saved for `CONT`.
;; Also: OLDTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedText = $8C

;; Two-byte line number of the current `DATA` statement.
;; Also: DATLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataLine = $8E

;; Two-byte pointer into `DATA` for `READ`.
;; Also: DATPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataPointer = $90

;; Two-byte pointer into input for `INPUT` or `READ`.
;; Also: INPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputPointer = $92

;; Two-byte encoded variable name.
;; Also: VARNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableName = $94

;; Power-of-ten table pointer for numeric output, sharing <VariablePointer>.
;; Also: FDECPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowerTablePointer = $96

;; Two-byte pointer to a variable's value, shared with <PowerTablePointer>.
;; Also: VARPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariablePointer = $96

;; Two-byte `FOR` or assignment pointer, also used for the WAIT masks.
;; Also: FORPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignedVariable = $98

;; `LIST`'s saved index into the line it is listing, sharing <AssignedVariable>.
;; Also: LSTPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListOffset = $98

;; WAIT AND mask, sharing the first byte of <AssignedVariable>.
;; Also: ANDMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitAndMask = $98

;; WAIT exclusive-OR mask, sharing the second byte of <AssignedVariable>.
;; Also: EORMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitXorMask = $99

;; Two-byte pointer to the current operator table entry.
;; Also: OPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorPointer = $9A

;; Current relational-operator mask.
;; Also: OPMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorMask = $9C

;; Garbage-collection pointer, sharing <FunctionPointer>.
;; Also: GRBPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorPointer = $9D

;; Five-byte floating-point temporary overlapping <FunctionPointer> and <DescriptorPointer>.
;; Also: TEMPF3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary3 = $9D

;; Two-byte function-definition pointer, shared with <CollectorPointer> and <FloatTemporary3>.
;; Also: DEFPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionPointer = $9D

;; Two-byte pointer to a string descriptor.
;; Also: DSCPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DescriptorPointer = $9F

;; Garbage collector's descriptor-size scratch, after the extra temporary byte.
;; Also: FOUR6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorStep = $A2

;; Writable three-byte jump whose operand bytes are <CollectorOffset> and <FunctionJumpHigh>.
;; Also: JMPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJump = $A3

;; The string collector's descriptor-offset scratch, sharing the first operand byte of <FunctionJump>.
;; Also: SIZE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorOffset = $A4

;; The floating-point package: arithmetic on <Fac> and the argument register, packing and unpacking, conversion to
;; and from integers and text, and the polynomial evaluator, with the constants they use.
;;
;; A number in memory is packed: an exponent byte (zero for zero, otherwise 128 plus the binary exponent), then four
;; mantissa bytes, most significant first, whose top bit is the sign. Unpacked in <Fac> or the argument register, the
;; sign is a byte of its own and the mantissa's top bit is set.
.scope Float

;; The unshifted operand's extension byte while two numbers are added: <Float::AddArg> saves <FacExtension> here,
;; <Float::AlignAndAdd> clears it when <Fac> is the one shifted, and <Float::AddMantissas> adds it in or
;; <Float::AlignAndAdd::Subtract> subtracts the shifted bits from it. The byte is <FunctionJumpHigh>, which
;; Microsoft's source names OLDOV here too.
UnshiftedExtension = $A5

.endscope


;; The second operand byte of <FunctionJump>, which the floating-point code borrows: while adding, the extension
;; (rounding) byte of the operand that is not shifted, the shifted one's being in <FacExtension>; `EXP` keeps its
;; rounding byte here.
;; Also: OLDOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJumpHigh = $A5

;; The handlers of BASIC's functions, each named for its keyword, which the function table dispatches to.
.scope Functions
.scope Exp

;; Where <Functions::Exp> keeps the product's rounding byte while it splits off the integer part. The byte is
;; <FunctionJumpHigh>, which Microsoft's source names OLDOV here too.
RoundingByte = $A5

.endscope
.endscope


;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary1 = $A6

;; Two-byte array-building pointer, sharing <DestinationEnd>.
;; Also: ARYPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayPointer = $A7

;; Two-byte end of the destination block, shared with <ArrayPointer>.
;; Also: HIGHDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationEnd = $A7

;; Two-byte end of the source block.
;; Also: HIGHTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEnd = $A9

;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary2 = $AB

;; Two-byte transfer scratch, shared with <DigitCount> and <DecimalExponent>.
;; Also: LOWDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationStart = $AC

;; Decimal digit-count scratch, sharing <DestinationStart>.
;; Also: DECCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitCount = $AC

;; Decimal exponent scratch, sharing the second byte of <DestinationStart>.
;; Also: TENEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalExponent = $AD

;; Two-byte garbage-collection pointer, sharing <SourceStart>.
;; Also: GRBTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorTop = $AE

;; Decimal-point flag, sharing the first byte of <SourceStart>.
;; Also: DPTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPointSeen = $AE

;; Two-byte start of the source block, shared with <CollectorTop>.
;; Also: LOWTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceStart = $AE

;; Decimal exponent sign flag, sharing the second byte of <SourceStart>.
;; Also: EXPSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), EPSGN (BV20, BC64)
ExponentSign = $AF

;; Floating-point accumulator, also descriptor scratch <NewDescriptor>.
;; Also: FAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fac = $B0

;; Exponent of <Fac>.
;; Also: FACEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExponent = $B0

;; Temporary string descriptor built in <Fac>.
;; Also: DSCTMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewDescriptor = $B0

;; High mantissa byte of <Fac>.
;; Also: FACHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa1 = $B1

;; Second mantissa byte of <Fac>.
;; Also: FACMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa2 = $B2

;; Integer-conversion scratch, sharing <FacMantissa3>.
;; Also: INDICE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayIndex = $B3

;; Third mantissa byte of <Fac>, shared with <ArrayIndex>.
;; Also: FACMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa3 = $B3

;; Low mantissa byte of <Fac>.
;; Also: FACLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa4 = $B4

;; Unpacked sign of <Fac>.
;; Also: FACSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacSign = $B5

;; The sign of the number being read: set by a leading minus, tested to negate it at the end. Shared with
;; <PolynomialDegree>.
;; Also: SGNFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputSign = $B6

;; Polynomial degree counter, sharing <InputSign>.
;; Also: DEGREE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialDegree = $B6

;; The fill byte for whole-byte right shifts: 0, or $FF to extend a sign.
;; Also: BITS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftFill = $B7

;; Floating-point argument exponent.
;; Also: ARGEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgExponent = $B8

;; High mantissa byte of the floating-point argument.
;; Also: ARGHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa1 = $B9

;; Second mantissa byte of the floating-point argument.
;; Also: ARGMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa2 = $BA

;; Third mantissa byte of the floating-point argument.
;; Also: ARGMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa3 = $BB

;; Low mantissa byte of the floating-point argument.
;; Also: ARGLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa4 = $BC

;; Unpacked sign of the floating-point argument.
;; Also: ARGSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSign = $BD

;; Arithmetic result-sign scratch, shared with <StringPointer>.
;; Also: ARISGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResultSign = $BE

;; Two-byte string or descriptor pointer, sharing <ResultSign> and <FacExtension>.
;; Also: STRNG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), STRNGI (BV20, BC64)
StringPointer = $BE

;; Floating-point accumulator overflow byte.
;; Also: FACOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExtension = $BF

;; Two-byte linear array index, sharing <NumberBufferPointer>.
;; Also: CURTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinearIndex = $C0

;; Two-byte numeric-output pointer, shared with <TokenizePointer>, <SecondStringPointer>, <PolynomialPointer> and
;; <LinearIndex>.
;; Also: FBUFPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPointer = $C0

;; Two-byte polynomial-coefficient pointer, sharing <NumberBufferPointer>.
;; Also: POLYPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialPointer = $C0

;; Two-byte string or descriptor pointer, sharing <NumberBufferPointer>.
;; Also: STRNG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondStringPointer = $C0

;; Two-byte tokenizer buffer pointer, sharing <NumberBufferPointer>.
;; Also: BUFPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizePointer = $C0

;; Character-fetch entry in the code copied to page zero.
;; Also: CHRGET (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetNextCharacter = $C2

;; Fetch entry that does not first increment <TextPointer>; it skips spaces.
;; Also: CHRGOT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetCurrentCharacter = $C8

;; Two-byte load operand in <GetCurrentCharacter>, the current BASIC text pointer.
;; Also: TXTPTR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
TextPointer = $C9

;; Character-classification entry in the copied <GetNextCharacter> code.
;; Also: QNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClassifyCharacter = $CF

;; Return instruction in the copied <GetNextCharacter> code.
;; Also: CHRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderReturn = $D9

;; Five-byte packed random-number state.
;; Also: RNDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomValue = $DA

;; Early screen editor's cursor column, used when <TerminalPosition> wraps.
;; Also: CQPNTR (UNKN)
EditorCursorColumn = $E2

;; Byte immediately before <NumberBuffer>, usable by `STR$` output.
;; Also: LOFBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPrefix = $FF

;; Sixteen-byte numeric output buffer at the bottom of page one.
;; Also: FBUFFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBuffer = $0100

;; The 6502's stack, page one.
Stack = $0100

;; Three-byte clock in the early kernal's page-two workspace.
;;
;; BASIC 4's kernal listings (K4S79, HVK4) call it `TIME` at its page-zero location, a name the builds give a switch.
;; Also: CQTIMR (M6502), CTIMR (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
JiffyClock = $0200

;; I/O status byte in the early kernal's page-two workspace.
;;
;; BASIC 4's kernal listings call it `SATUS` at its page-zero location.
;; Also: CQSTAT (M6502), CSTAT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), SATUS (K4S79, HVK4)
IoStatus = $020C

;; RND(0) reads here and at offsets 1, 4 and 5, not the VIA timer.
;; Also: CQHTIM (M6502), CHTIM (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), TIL (K4S79, HVK4)
RandomTimer = $9044

;; Statement handler addresses minus one, indexed by token starting with `END`.
;; Disk commands, when present, follow `GO` in this table even though their tokens follow the functions.
;; Also: STMDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StatementTable = $C000

;; Function entry addresses, in token order from `SGN` through `MID$`.
;; Also: FUNDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionTable = $C046

.scope FunctionTable

;; `USR`'s entry: the writable jump at <UserVector>.
;; Also: USRLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Usr = $C04C

;; `COS`'s entry, Microsoft's patch point; nothing refers to it, and the label is kept for its old name.
;; Also: COSFIX (M6502)
Cos = $C05A

;; `SIN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: SINFIX (M6502)
Sin = $C05C

;; `TAN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: TANFIX (M6502)
Tan = $C05E

;; `ATN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: ATNFIX (M6502)
Atn = $C060

.endscope


;; Operator precedence bytes and handler addresses, in the order of tokens + through OR.
;;
;; Each entry is one precedence byte followed by a little-endian handler address minus one. The evaluator
;; stacks that address for RTS dispatch. Higher precedence binds more tightly; the following entries provide
;; unary negation, NOT and the shared relational handler.
;; Also: OPTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorTable = $C074

.scope OperatorTable

;; Precedence and handler address minus one for unary negation.
;; Also: NEGTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negation = $C089

;; Precedence and handler address minus one for NOT.
;; Also: NOTTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Not = $C08C

;; Precedence and handler address minus one for relational comparisons.
;; Also: PTDORL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Relation = $C08F

.endscope


;; Reserved words in token order; bit 7 marks the last character of each spelling.
;; <Tokenize> searches this list and <Statements::List> expands tokens from it. A zero byte ends the list.
;; Also: RESLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReservedWords = $C092

;; Error messages addressed by the ERROR_* constants' byte offsets.
;; Bit 7 on the last character ends each message; <ReportError> appends <ErrorSuffix>.
;; Also: ERRTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
ErrorMessages = $C190

;; Suffix appended to an error message.
;; Also: ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ErrorSuffix = $C28D

;; Introduction before the line number in an error or break message.
;; Also: INTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LineNumberPrefix = $C294

;; Message shown when the interpreter is ready for another command.
;; Also: REDDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadyMessage = $C299

;; Message shown when execution is stopped.
;; Also: BRKTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BreakMessage = $C2A4

;; Finds the active FOR frame for <AssignedVariable>, starting just above the caller's return and statement
;; addresses.
;;
;; Consecutive FOR frames begin with `TOKEN_FOR` and occupy `FOR_FRAME_SIZE` bytes. A zero high byte in
;; <AssignedVariable> selects the first FOR frame and copies its variable pointer to <AssignedVariable>. A different
;; frame kind ends the search. A matching comparison leaves zero set; reaching another frame kind leaves it clear. A
;; search that steps X to exactly $00 also stops with zero set, and one that steps past $FF to another offset reads
;; on from the bottom of the stack page, so callers rely on there being a non-FOR frame below the FOR frames.
;; Out: X = stack offset immediately below the frame, or $00 if the search steps to it,
;;   zero = set for a match or a search ending at $00, clear for another frame kind, carry = set for a match,
;;   A = with zero clear, the token of the frame kind the search stopped at (<Statements::Return> tests it for
;;   `TOKEN_GOSUB`); on a match, the variable's low byte; on a search ending at $00, 0
;; Keeps: Y
;; See: <Statements::For>, <Statements::Next>
;; Also: FNDFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindForFrame = $C2AC

.scope FindForFrame

;; Stops at a frame not marked `TOKEN_FOR`; a zero <AssignedVariable> high byte adopts this frame's variable.
;; Also: FFLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextFrame = $C2B1

;; Compares the frame's variable pointer with <AssignedVariable>.
;; Also: CMPFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $C2C6

;; Adds `FOR_FRAME_SIZE` to X, modulo 256, and loops unless X is then exactly 0.
;; Also: ADDFRS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipFrame = $C2D2

;; Returns.
;; Also: FFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C2D9

.endscope


;; Makes room by copying a block toward higher addresses, checking its new end against string space.
;;
;; The source is <SourceStart> up to but not including <SourceEnd>; <DestinationEnd> is the corresponding
;; destination end. Copying backward permits overlap. The checked entry tests the supplied end and sets <ArraysEnd>
;; to it; the collector enters at <MoveRangeUp::Unchecked> instead because it manages string space itself.
;; In: A = destination end low byte, Y = destination end high byte, DestinationEnd = destination end,
;;   SourceStart = source start, SourceEnd = source end
;; Out: ArraysEnd = destination end, SourceStart = unchanged, SourceEnd = source start minus $100,
;;   DestinationEnd = destination start minus $100
;; Errors: OUT OF MEMORY if the destination end is not below <StringsBottom> after collection
;; Entry:
;;   Unchecked = copies without the space check or updating <ArraysEnd>
;; See: <CheckFreeMemory>, <Strings::CollectGarbage>
;; Also: BLTU (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MoveRangeUp = $C2DA

.scope MoveRangeUp

;; Copies without the space check or updating <ArraysEnd>.
;; Also: BLTUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unchecked = $C2E1

;; Lowers <DestinationEnd> by the partial-page length.
;; Also: BLT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDestination = $C2FE

;; (<SourceEnd>),y to (<DestinationEnd>),y.
;; Also: BLTLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyByte = $C30A

;; Dey; loop; then copies offset 0.
;; Also: MOREN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $C30E

;; Steps both high bytes down a page; X pages.
;; Also: DECBLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $C315

.endscope


;; Checks that the hardware stack has room for a requested number of two-byte entries and its reserve.
;;
;; The selected reserve is added to twice the entry count. AppleSoft uses $36, PET BASIC 1 $36 at its default of 19
;; levels, and PET BASIC 2 and 4 $3E. Recursive evaluation and permanent FOR and GOSUB frames call this before
;; allocating space. Counts above $7F are not independently rejected: the bit shifted into carry is added to the low
;; byte.
;; In: A = number of two-byte entries, 0 through $7F
;; Errors: OUT OF MEMORY if the reserve addition overflows or the resulting threshold exceeds the stack pointer
;; See: <EvaluateExpression>, <Statements::For>, <Statements::GoSub>
;; Also: GETSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStack = $C31D

;; Checks that an address is below the bottom of allocated string space, collecting strings if necessary.
;;
;; If the address meets or exceeds <StringsBottom>, <Strings::CollectGarbage> compacts strings. The address and the
;; nine bytes of shared floating-point and transfer scratch from <DestinationEnd> through <SourceStart>+1 are saved
;; across collection. The save loop pushes Y first, then <SourceStart>+1 down to <DestinationEnd>. Its last load
;; reads <FloatTemporary1> but is not pushed. On AppleSoft those scratch addresses are $9C through $94 and the
;; unused last load is at $93.
;; In: A = address low byte, Y = address high byte
;; Out: A = address low byte, Y = address high byte
;; Errors: OUT OF MEMORY if the address is still at or above <StringsBottom>
;; Also: REASON (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckFreeMemory = $C32A

.scope CheckFreeMemory

;; Pushes A, Y and nine scratch bytes, calls <Strings::CollectGarbage>.
;; Also: TRYMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $C334

;; Pushes <FloatTemporary1>+x for x = 9 down to 1.
;; Also: REASAV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveScratch = $C338

;; Pulls the nine bytes back after collection.
;; Also: REASTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreScratch = $C343

;; Returns.
;; Also: REARTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C356

.endscope


;; Reports an `OUT OF MEMORY` error: loads its offset, or with <NUMBERED_ERRORS> its number, and falls into
;; <ReportError>.
;; Also: OMERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportOutOfMemory = $C357

;; Restores the default channels when one is selected and prints the error, then returns to the command prompt.
;;
;; Where `clearSuppression` is 1 (BASIC 1 and 2), it first clears the output-suppression flag. With
;; <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `ErrorVector`, which a program may change; by
;; default it goes to `Default` (on the 64 to `ReportErrorOrReady`, which comes here for an error); with
;; <NUMBERED_ERRORS>, X is the error's number, its message is found through `ErrorMessageAddresses`, and the
;; channels are reset whether or not one is selected.
;; In: X = the message's offset in `ErrorMessages`, or with <NUMBERED_ERRORS> the error's number
;; See: <KernalResetChannels>, <PrintCharacter>, <ReportMessage>
;; Also: ERROR (M6502, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, CBM4S79, BV20, BC64)
ReportError = $C359

.scope ReportError

;; Starts a new line and prints the question mark.
;; Also: ERRCRD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintMessage = $C366

;; Prints the message's characters until the one with bit 7 set, then falls into <ReportError::AddErrorSuffix>.
;; Also: GETERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $C36C

;; Resets execution state and loads the address of <ErrorSuffix>, then falls into <ReportMessage>; the message loop
;; falls here at the message's last character.
;; Also: TYPERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4)
AddErrorSuffix = $C379

.endscope


;; Prints the message at A/Y and the current line number unless execution is direct, then falls into the vendor's
;; <ReadyForCommand>.
;; In: A = message address low byte, Y = message address high byte
;; See: <ReportError>, <Statements::Stop>, <PrintText>, <Float::PrintInLineNumber>, <ReadyForCommand>
;; Also: ERRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportMessage = $C380

;; Prints the READY message and falls into <CommandLoop>.
;;
;; Where `clearSuppression` is 1 (BASIC 1 and 2), it first clears the output-suppression flag. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it then turns the kernal's control messages on, for direct mode.
;; See: <CommandLoop>
;; Also: READY (M6502, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, CBM4S79, BV20)
ReadyForCommand = $C38B

;; Reads and executes a direct command, or inserts, replaces or deletes a numbered program line.
;;
;; Where `resetBeforeInsert` is 1 (BASIC 2 and 4), a new line first clears the variables and relinks the program.
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `CommandLoopVector`, to its `Default` entry
;; unless a program has changed the vector.
;; See: <InputLine>, <Tokenize>, <FindLine>, <LinkProgram>
;; Also: MAIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CommandLoop = $C394

.scope CommandLoop

;; Finds the numbered input line and removes its old version when present, by moving the rest of the program down.
;;
;; No matching line leaves <SourceStart> at the insertion position.
;; See: <ReadLineNumber>, <Tokenize>, <FindLine>
;; Also: MAIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EditLine = $C3AC

;; Both borrow paths join here to add the low offset into the move's source pointer.
;; Also: QDECT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMoveSource = $C3E7

;; Copies a page at a time, X pages, from the source to <Pointer2>, closing the old line's gap.
;; Also: MLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MoveDown = $C3EF

;; After any deletion: an empty line relinks; otherwise opens space with <MoveRangeUp>.
;; Also: NODEL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InsertLine = $C3FD

;; Stores the high byte of the move's end and opens the gap with <MoveRangeUp>.
;; Also: NODELC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OpenGap = $C418

;; Copies the tokenized line from the input buffer into the program.
;; Also: STOLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyLine = $C428

.endscope


;; Clears execution state and relinks the program after an edit, then enters <CommandLoop>; where `linkReturns`
;; is 0 (BASIC 1) it falls into <LinkProgram>, which enters <CommandLoop> itself.
;; See: <ResetProgramState>, <LinkProgram>
;; Also: FINI (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ClearAndRelink = $C430

;; Rebuilds the linked program addresses by scanning each zero-terminated line.
;;
;; Where `linkReturns` is 0 (BASIC 1) it enters <CommandLoop> at the end; in BASIC 2 and 4 it returns.
;; In: ProgramStart = the first line, with a zero high link byte marking the end of the program
;; Also: LNKPRG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinkProgram = $C433

.scope LinkProgram

;; Tests a line's link high byte; zero ends the program.
;; Also: CHEAD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $C43C

;; Steps Y to the line's zero, then stores the next line's address, just past it, as the line's link.
;; Also: CZLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScanLine = $C447

.endscope


;; Backs the input index up one, and before the buffer falls into <RestartInputLine>; nothing enters here,
;; and the routine is kept for its old name.
;; Also: LINLIN (M6502, HV1, HV1R)
EraseInputCharacter = $C462

;; Prints a newline and falls into <InputLine>; nothing enters here, and the routine is kept for its old name.
;; Also: INLINN (M6502, HV1, HV1R)
RestartInputLine = $C465

;; Reads a carriage-return-terminated line into <InputBuffer>.
;;
;; Where `checkedInput` is 1 (BASIC 4), it reports STRING TOO LONG when it fills the buffer. The earlier readers
;; rely on the editor's limit and continue until carriage return or an eight-bit index wrap. With <STANDARD_KERNAL>
;; (the VIC-20 and the 64), it reads through `CheckedCharacterIn`, which reports the kernal's errors.
;; Out: X/Y = address before <InputBuffer> after <FinishInputLine>
;; Errors: STRING TOO LONG for a full buffer where `checkedInput` is 1
;; Entry:
;;   NextCharacter = reads and stores the next character; BASIC 1's erase step branches here
;; Also: INLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputLine = $C468

.scope InputLine

;; Reads and stores the next character.
;; Also: INLINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $C46A

;; Stores the character in the buffer; nothing branches here, and the label is kept for its old name.
;; Also: GOODCH (M6502)
StoreCharacter = $C471

;; Jumps on to <FinishInputLine>.
;; Also: FININ1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToFinishInputLine = $C476

.endscope


;; Reads a character, and toggles <OutputSuppressed> on Control-O from the keyboard.
;;
;; Control-O on a selected nonterminal channel is returned without changing the flag.
;; Out: A = input character
;; See: <KernalCharacterIn>
;; Also: INCHR (M6502, HV1, HV1R, HV2)
InputCharacter = $C479

.scope InputCharacter

;; Returns.
;; Also: INCRTS (M6502, HV1, HV1R, HV2)
Return = $C48C

.endscope


;; Replaces reserved words in the input buffer with tokens from <ReservedWords>.
;;
;; Spaces are retained. Quoted strings, `DATA` fields and `REM` text are copied without tokenization; a colon ends a
;; `DATA` field and `?` abbreviates `PRINT`. High-bit characters other than pi are discarded outside quoted strings
;; and `REM` text, including in an unquoted `DATA` field. Where `skipKeywordSpaces` is 1 (BASIC 1), the walker
;; ignores spaces within a word; where `indirectTable` is 1 (BASIC 4), it walks the table through <Pointer1>. With
;; <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `TokenizeVector`, to its `Default` entry unless a
;; program has changed the vector.
;; In: TextPointer = the first character's address, whose low byte is its offset in <InputBuffer>'s page
;; Out: TextPointer = address before <InputBuffer>, Y = encoded line length including the link and line-number
;;   header
;; See: <Statements::List>
;; Also: CRUNCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Tokenize = $C48D

.scope Tokenize

;; Reads the next input character; a high-bit character other than pi is skipped.
;; Also: KLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $C493

;; Copies a space; records the end delimiter and starts a quoted copy at a quote.
;; Also: CMPSPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSpace = $C49E

;; Copies digits, `:` and `;` unchanged.
;; Also: KLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDigit = $C4B4

;; Sets up the walk of <ReservedWords> from the current input position.
;; Also: MUSTCR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchWords = $C4BC

;; A character matched: advances in the table and the input.
;; Also: RESER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterMatched = $C4C6

;; Advances the input index; BASIC 1 skips spaces here.
;; Also: RESPUL (M6502, HV1, HV1R)
AdvanceInput = $C4C7

;; Compares the input character with the table's.
;; Also: RESCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareCharacter = $C4C8

;; Reloads Y from <TokenizePointer> and stores the token in A; the keyword matcher's exit.
;; Also: GETBPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreToken = $C4DA

;; Stores A at the output position and ends at a zero; after a colon or `DATA` sets <TokenizeState>, and after `REM`
;; copies the rest of the line.
;; Also: STUFFH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreByte = $C4DC

;; Stores the colon's (0) or `DATA`'s (nonzero) difference in <TokenizeState>.
;; Also: COLIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTokenizeState = $C4EF

;; Not `REM`: goes back to the keyword loop; `REM`: clears <EndDelimiter> and copies the rest of the line.
;; Also: NODATT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRem = $C4F1

;; Reads the next input character, or folds its case, and stops at a zero or <EndDelimiter>.
;; Also: STR1 (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
CopyLiteral = $C4F8

;; Stores the literal character and continues copying; the vendor's tokenizer enters here at a quote.
;; Also: STRNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreLiteral = $C500

;; A mismatch: restores the input index, counts the word and skips to its end.
;; Also: NTHIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextWord = $C507

;; Reads table bytes until the word's last character.
;; Also: NTHIS1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $C50B

;; Stores the line's end and sets <TextPointer> to the byte before <InputBuffer>.
;; Also: CRDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $C51A

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: LISTRT (M6502)
Return = $C521

.endscope


;; Finds the stored program line equal to or immediately after <LineNumber>.
;; In: LineNumber = line number to find
;; Out: SourceStart = link field of the matching or following line or the end marker, carry = set for an exact match
;; Entry:
;;   FromAddress = searches from the line at A (low) and X (high)
;;   Done = returns; <Statements::New> and List's range parsing branch here for a syntax error return
;; Also: FNDLIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLine = $C522

.scope FindLine

;; Searches from the line at A (low) and X (high).
;; Also: FNDLNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromAddress = $C526

;; High bytes equal: compares the low bytes.
;; Also: FNDLO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareLow = $C53D

;; Loads the link into A/X and loops.
;; Also: AFFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $C546

;; Zero link (end of program): clears carry.
;; Also: FLINRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotFound = $C54F

;; Returns; <Statements::New> and List's range parsing branch here for a syntax error return.
;; Also: FLNRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C550

.endscope

;; The handlers of BASIC's statements and commands, each named for its keyword, which the statement table dispatches
;; to, with the entries they share.
.scope Statements

;; Discards the program and falls into the variable and stack reset; with text after the statement, returns.
;; In: zero = set at the end of the statement, carry = as <EraseProgram> takes it
;; See: <ClearVariables>, <EraseProgram>
;; Also: SCRATH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
New = $C551

.endscope


;; Stores a zero link at <ProgramStart> and sets <VariablesStart> just past it, then falls into
;; <ResetProgramState>.
;;
;; Where the build passes `clearCarry` = 1 (PET BASIC 2 and 4), <VariablesStart> is <ProgramStart> + 2. Elsewhere
;; the incoming carry is added too: `NEW` arrives from the dispatcher with carry set, as the character reader
;; leaves it at the end of a statement, so AppleSoft's and, by default, BASIC 1's `NEW` leave <VariablesStart> at
;; <ProgramStart> + 3. The startup code calls it too, with the carry its own code leaves.
;; In: carry = added to the address where `clearCarry` is 0
;; Also: SCRTCH (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EraseProgram = $C553

;; Positions the text pointer before the program and clears variables and execution state.
;;
;; It clears them by falling into the next entry the build emits: in BASIC 1 <ClearVariables>, elsewhere
;; <Statements::Clear>, which returns unless zero is set, so those builds pass `runSetsZero` = 1 to load zero
;; first.
;; See: <RewindTextPointer>, <ClearVariables>
;; Also: RUNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetProgramState = $C567

;; Resets string, variable and array storage, then falls into the DATA and stack reset.
;;
;; Where `closeFiles` is 2 (the VIC-20 and the 64), it closes the files first, and `AfterClose` resets the storage
;; without closing them.
;; See: <ResetStack>, <Statements::Restore>
;; Also: CLEARC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearVariables = $C56A

.scope ClearVariables

;; Calls <Statements::Restore>, then falls into <ResetStack>.
;; Also: FLOAD (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RestoreData = $C581

.endscope


;; Discards FOR and GOSUB frames while preserving the return address and freeing string temporaries.
;;
;; <SubscriptMode> is cleared and CONT is disabled. The early stack sequence stores the return address before
;; moving the stack pointer; an interrupt in between can overwrite it.
;; Entry:
;;   Done = returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error
;; See: <FindForFrame>, <Statements::Cont>
;; Also: STKINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetStack = $C584

.scope ResetStack

;; Returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error.
;; Also: STKRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C599

.endscope


;; Sets <TextPointer> to one byte before <ProgramStart>.
;; Also: STXTPT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RewindTextPointer = $C59A

.scope Statements continued

;; Lists the selected stored lines, or all lines when no bound is supplied.
;;
;; A nonzero single number selects that line; a minus token introduces an upper bound. When selected, a
;; comma is also accepted. A zero upper bound, including an omitted one, becomes $FFFF. A valid command
;; discards the statement dispatcher's return address before listing; trailing text after a bound returns to
;; the dispatcher. A second bound with no digits counts as omitted, since <ReadLineNumber> then returns with zero
;; set, so `LIST 10-X` lists from line 10 to the end and the text after the minus is ignored.
;; In: A = current character, carry = clear for a digit, zero = set for a null or colon
;; See: <ReadLineNumber>, <FindLine>, <Statements::List::NextLine>
;; Also: LIST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
List = $C5A8

.endscope

.scope Statements continued
.scope List

;; <ReadLineNumber>, <FindLine>, then checks for the end, minus (or comma).
;; Also: GOLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFirstBound = $C5B0

;; Drops the statement loop's return; a zero upper bound becomes $FFFF; falls into <Statements::List::NextLine>.
;; Also: LSTEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StartListing = $C5C7

;; Displays linked lines through the inclusive upper bound.
;;
;; The stop check and newline precede the upper-bound comparison. A zero high byte in the next link
;; ends the listing. With `trackQuotes`, each line starts with <TokenizeState> = 1, complemented for each quote.
;; In: SourceStart = link field of the first line, LineNumber = inclusive upper bound
;; See: <CheckStop>, <Statements::List::CheckToken>
;; Also: LIST4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $C5D5

;; Carry set (line above the bound) finishes.
;; Also: TSTDUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPastEnd = $C5F2

;; Saves the offset in <ListOffset>, prints the line number, then a space.
;; Also: TYPLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListLine = $C5F4

;; Reloads the line offset, clears bit 7 of A, falls into <Statements::List::ListCharacter>.
;; Also: PRIT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResumeLine = $C5FB

;; Outputs A; with columnMode wraps at the column and indents to 5.
;; Also: PLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListCharacter = $C5FF

;; Next byte: nonzero to <Statements::List::CheckToken>; zero follows the link to the next line.
;; Also: PLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $C60C

;; Optional carriage return, then jmp to the resume entry.
;; Also: GRODY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $C61E

;; Prints a stored character or expands a token using <ReservedWords>.
;;
;; The high bit marks the last byte of each reserved word. In table mode 0 Y wraps after 256 table bytes; the two
;; indirect modes can walk farther. Tokens are not checked against the end of the table. Where the build passes `vector`
;; (the VIC-20 and the 64), it jumps through it first, to `CheckTokenDefault` unless a program has changed it.
;; In: A = nonzero stored byte, Y = offset in the current line, negative = bit 7 of A
;; See: <Statements::List::NextLine>, <PrintCharacter>
;; Also: QPLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckToken = $C621

;; Dex per keyword; reaching the token's count prints that word.
;; Also: RESRCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindWord = $C633

;; Reads table bytes until one with bit 7 set (a word's last byte).
;; Also: RESCR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $C636

;; Prints the keyword's bytes up to the one with bit 7 set.
;; Also: PRIT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListWord = $C63E

.endscope
.endscope

.scope Statements continued

;; Assigns the initial value and builds a loop frame, replacing an earlier FOR for the same variable.
;;
;; The frame is a `ForFrame`, built on the stack from its last field down, so that from low addresses to high it holds
;; the `FOR` token, the variable's address, the step in packed order (its top mantissa bit the normalized 1, not the
;; sign), the step's sign, the packed limit, the line number and the text pointer after the statement. A frame for the
;; same variable, and every frame above it, is discarded first.
;; Entry:
;;   ReadStep = the continuation the limit's push jumps to: loads 1, or evaluates the expression after `STEP`
;; See: <FindForFrame>, <EvaluateExpression::PushFac>, <Statements::Next>
;; Also: FOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
For = $C649

.endscope

.scope Statements continued
.scope For

;; Drops the statement loop's return address (where an earlier frame for the variable was found, the stack pointer
;; already left it behind, and this drops the old frame's last two bytes), makes sure the stack has room for nine
;; more two-byte entries (<CheckStack>), and pushes the text pointer after the statement and <CurrentLine>. Then it
;; requires `TO`, evaluates the limit, puts its sign into the mantissa's top bit, and has
;; <EvaluateExpression::PushFac> push it and continue at <ReadStep>.
;; Also: NOTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BuildFrame = $C65A

;; Loads the default step of one, or evaluates the expression after STEP, and completes the FOR frame.
;; Also: LDFONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadStep = $C692

;; Pushes the step through <EvaluateExpression::PushSignedFac>, its sign first (from <Float::GetSign>), then
;; <AssignedVariable>.
;; Also: ONEON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStep = $C6A6

;; Pushes the `FOR` token, which completes the frame, and falls into the vendor's statement loop.
;; Also: NXTCON (M6502)
PushToken = $C6B2

.endscope
.endscope


;; Runs the next statement or advances to the next linked line, checking for STOP first.
;;
;; The text position is saved in <StoppedText>, for INPUT's retry and CONT, when execution is not in the direct
;; buffer's page. A zero line link ends the program. Where `earlySeparators` is 1 (BASIC 1), it checks for a colon
;; before reading the link, and a byte that is neither a colon nor a zero is a syntax error here.
;; In: TextPointer = the statement separator or line terminator
;; Errors: SYNTAX for a byte that is neither a colon nor a zero, here where `earlySeparators` is 1 and otherwise
;;   through the separator check that follows the dispatcher
;; See: <ExecuteStatement>, <Statements::StopOrEnd::Finish>
;; Also: NEWSTT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextStatement = $C6B5

.scope NextStatement

;; Reads the byte at <TextPointer>: a zero reads the next line, and anything else is checked as a separator.
;; Also: DIRCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSeparator = $C6C4

;; Jumps on to <SyntaxError>; <DispatchStatement> branches here too.
;; Also: SNERR1 (M6502, HV1, HV1R)
ToSyntaxError = $C6CC

;; Reads the next line's link and number.
;; Also: NXTLIN (UNKN), CKEOL (HV1, HV1R)
NextLine = $C6CF

.endscope


;; Fetches a statement's first character, dispatches it with <DispatchStatement>, then continues at
;; <NextStatement>.
;;
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `StatementVector`, to its `Default` entry
;; unless a program has changed the vector.
;; Also: GONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExecuteStatement = $C6E9

;; Returns at the end of a statement; otherwise dispatches a statement token through <StatementTable>. A
;; character below <TOKEN_END> is <Statements::Let>, and any other token is a syntax error, except BASIC 2's `GO`,
;; which goes on to <Statements::GoTo>.
;;
;; Where `diskCommands` is 1 (BASIC 4), the disk tokens after `GO` dispatch from the table's next entries.
;; In: A = statement token or first character, zero = set at the end of the statement, carry = set for a non-digit
;;   (where `earlyDispatch` is 1, BASIC 1, the routine sets carry itself)
;; Errors: SYNTAX for a non-statement reserved word, and where `diskCommands` and `earlyDispatch` are 0
;;   (BASIC 2) for `GO` without `TO`
;; Entry:
;;   WithToken = subtracts <TOKEN_END> from A and dispatches; <Statements::On> enters here
;; Also: GONE3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DispatchStatement = $C6F2

.scope DispatchStatement

;; Subtracts <TOKEN_END> from A and dispatches.
;; Also: GONE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithToken = $C6F5

;; Jumps on to <Statements::Let>.
;; Also: GLET (HV1, HV1R)
ToLet = $C6F9

;; Checks the statement range and indexes <StatementTable>.
;; Also: GONE4 (UNKN)
LookUp = $C6FC

.endscope

.scope Statements continued

;; Positions the DATA reader before the first program line.
;; Entry:
;;   SetDataPointer = Stores A/Y in <DataPointer>; `READ`'s finish enters here
;;   Done = returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement
;; See: <Statements::Read>, <DataPointer>
;; Also: RESTOR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Restore = $C70D

.endscope

.scope Statements continued
.scope Restore

;; Stores A/Y in <DataPointer>; `READ`'s finish enters here.
;; Also: RESFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDataPointer = $C717

;; Returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement.
;; Also: ISCRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C71B

.endscope
.endscope

.scope Statements continued

;; Stops the program with the BREAK message.
;;
;; The statement dispatcher arrives with carry set unless a digit follows, and the Control-C check with carry set
;; by its comparison; a set carry goes on to <Statements::StopOrEnd>, which reports BREAK, and a clear one falls
;; into <Statements::End>. In BASIC 4, Commodore's kernal listing (K4S79) and Martin Hoffmann-Vetter's
;; reconstruction of the kernal (HVK4) call this entry `BSTOP`, an equate of the kernal's.
;; In: carry = set for BREAK, zero = set at the end of the statement
;; See: <Statements::End>, <Statements::Cont>
;; Also: STOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Stop = $C71C

;; Ends the program without a message: clears carry and falls into <Statements::StopOrEnd>.
;; In: zero = set at the end of the statement
;; Also: END (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
End = $C71E

;; Stops the program. With text after the statement it returns, and the dispatcher reports the syntax error. In a
;; program it saves <TextPointer> and <CurrentLine> in <StoppedText> and <StoppedLine> for `CONT`. Then it drops
;; the statement loop's return address and reports BREAK, with carry set, or goes to <ReadyForCommand>.
;; In: carry = set for BREAK, zero = set at the end of the statement
;; Entry:
;;   SaveLine = saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here
;;   Finish = reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers
;;     enter here at the end of the program
;; Also: STOPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StopOrEnd = $C71F

.endscope

.scope Statements continued
.scope StopOrEnd

;; Saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here.
;; Also: STPEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveLine = $C72B

;; Drops the statement loop's return address.
;; Also: DIRIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DiscardReturn = $C733

;; Reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers enter
;; here at the end of the program.
;; Also: ENDCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $C735

;; Jumps to <ReadyForCommand>, or to the macro's `ready` where it gives one.
;; Also: GORDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReady = $C742

.endscope
.endscope

.scope Statements continued

;; Resumes at the saved line and text position, or reports CAN'T CONTINUE.
;; Entry:
;;   Done = returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early
;;     dispatcher return through it
;; See: <Statements::Stop>, <ResetStack>
;; Also: CONT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cont = $C745

.endscope

.scope Statements continued
.scope Cont

;; Returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early dispatcher
;; return through it.
;; Also: CONTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C75E

.endscope
.endscope

.scope Statements continued

;; Sets the number of null characters printed after a line ending.
;;
;; The comparison is made after incrementing X: values from zero through incrementedLimit - 2 pass, as does
;; 255 because the increment wraps. With text after the byte, it returns for the dispatcher's syntax error. Some
;; builds retain this entry without exposing a NULL token.
;; Errors: ILLEGAL QUANTITY for other byte values
;; See: <EvaluateByte>
;; Also: NULL (M6502, HV1, HV1R)
Null = $C75F

.endscope

.scope Statements continued
.scope Null

;; Jumps to <IllegalQuantityError>.
;; Also: FCERR1 (M6502, HV1, HV1R)
ToIllegalQuantity = $C76D

.endscope
.endscope

.scope Statements continued

;; Discards variables and execution state, retaining the program text; with text after the statement, returns.
;; In: zero = set at the end of the statement
;; See: <ClearVariables>
;; Also: CLEAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Clear = $C770

;; Clears variables and runs from the beginning or the specified line.
;; In: zero = set at the end of the statement; any other text, even one that is not a line number, goes to the
;;   line <ReadLineNumber> reads there (line 0 when it reads no digits) after clearing the variables
;; Errors: UNDEF'D STATEMENT if the program lacks that line, line 0 included
;; See: <ResetProgramState>, <ClearVariables>, <Statements::GoSub::Transfer>
;; Also: RUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Run = $C775

;; Saves the caller and transfers to its target line.
;;
;; From low to high addresses the five-byte stack frame holds `TOKEN_GOSUB`, the current line number and the text
;; pointer at the target's line number, on its first digit. <Statements::Return> later skips the saved number.
;; Entry:
;;   Transfer = <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here
;; See: <Statements::GoTo>, <CheckStack>
;; Also: GOSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GoSub = $C780

.endscope

.scope Statements continued
.scope GoSub

;; <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here.
;; Also: RUNC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Transfer = $C794

.endscope
.endscope

.scope Statements continued

;; Finds the requested line and points <TextPointer> just before its link field.
;;
;; It searches from just after the current statement's line when the target's high byte is greater than the current
;; line's, a later block of 256 line numbers; otherwise, a forward jump within the same block included, it searches
;; from <ProgramStart>. Where `wholeLineCompare` is 1 (the VIC-20 and the 64), it compares the whole line numbers
;; instead, so it searches on from the current line whenever the target is greater.
;; Errors: UNDEF'D STATEMENT if the line is absent
;; Entry:
;;   Done = returns; RETURN with trailing text returns through it
;; See: <ReadLineNumber>, <FindLine::FromAddress>
;; Also: GOTO (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GoTo = $C79D

.endscope

.scope Statements continued
.scope GoTo

;; A/X = <ProgramStart>.
;; Also: LUK4IT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFromStart = $C7B4

;; <FindLine::FromAddress>.
;; Also: LUKALL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Search = $C7B8

;; Not found: `UNDEF'D STATEMENT`.
;; Also: QFOUND (M6502)
CheckFound = $C7BB

;; Returns; RETURN with trailing text returns through it.
;; Also: GORTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C7C9

.endscope
.endscope

.scope Statements continued

;; Searches past FOR frames and restores the <Statements::GoSub> caller's line and text position.
;;
;; Where `searchLow` is 1 (AppleSoft, and PET BASIC 1 by default) the search sets the low byte of <AssignedVariable>
;; to $FF; where it is 0 (PET BASIC 2 and 4) it sets the high byte instead. The low-byte search can still match a
;; FOR variable ending in $FF, or select the first frame if the previous high byte is zero.
;;
;; Where `popEntry` is 1 (AppleSoft), `POP` enters here too, and Y tells them apart: for `POP` the routine
;; discards the frame through AppleSoft's POP finish instead of returning to the caller.
;; In: zero = set at the end of the statement, Y = the statement token's offset in the dispatch table
;; Errors: RETURN WITHOUT GOSUB if there is no GOSUB frame or, where `searchLow` is 1, if the search stops at a
;;   FOR frame it matched; a matched frame whose variable address ends in the GOSUB token raises no error, and
;;   RETURN restores the caller from that FOR frame's bytes
;; Entry:
;;   UndefinedStatement = reports `UNDEF'D STATEMENT` through <ReportError> (RETURN's error skips its load);
;;     <Statements::GoTo> enters here
;;   ToSyntaxError = jumps to <SyntaxError>; <Statements::On> enters here
;; See: <Statements::GoSub>, <FindForFrame>
;; Also: RETURN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $C7CA

.endscope

.scope Statements continued
.scope Return

;; Reports `UNDEF'D STATEMENT` through <ReportError> (RETURN's error skips its load); <Statements::GoTo> enters
;; here.
;; Also: USERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UndefinedStatement = $C7DB

;; Jumps to <SyntaxError>; <Statements::On> enters here.
;; Also: SNERR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $C7E0

;; Pops the frame into <CurrentLine> and <TextPointer> (POP: to AppleSoft's POP finish), falls into
;; <Statements::Data> to skip the rest.
;; Also: RETU1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreCaller = $C7E3

.endscope
.endscope

.scope Statements continued

;; Skips DATA fields up to an unquoted colon or end of line.
;; See: <FindStatementEnd>, <Statements::Read>
;; Also: DATA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Data = $C7F0

.endscope


;; Advances <TextPointer> by Y, to the terminator found by <FindStatementEnd> or <FindLineEnd>.
;; In: Y = offset of the terminator
;; Entry:
;;   Done = returns; <FindLineEnd>'s terminator branches return through it
;; Also: ADDON (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdvanceTextPointer = $C7F3

.scope AdvanceTextPointer

;; Returns; <FindLineEnd>'s terminator branches return through it.
;; Also: REMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C7FD

.endscope


;; Scans from <TextPointer> to an unquoted colon or a zero byte.
;; Out: Y = terminator offset, A = the terminator, zero = set
;; See: <Statements::Data>, <AssignVariableList::SearchData>, <FindLineEnd>
;; Also: DATAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindStatementEnd = $C7FE

;; Scans from <TextPointer> to the end-of-line zero.
;; Out: Y = terminator offset, A = 0, zero = set
;; Also: REMN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLineEnd = $C801

.scope FindLineEnd

;; Exchanges <Delimiter> and <EndDelimiter> (on entry and at each quote).
;; Also: EXCHQT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapDelimiters = $C809

;; Zero or <EndDelimiter> ends; a quote swaps.
;; Also: REMER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $C811

.endscope

.scope Statements continued

;; Evaluates the condition; false skips the line, true executes the THEN statement or jumps to a line.
;; See: <Statements::Rem>, <Statements::GoTo>, <DispatchStatement>
;; Also: IF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
If = $C820

.endscope

.scope Statements continued
.scope If

;; <FacExponent> nonzero: true.
;; Also: OKGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $C82F

.endscope
.endscope

.scope Statements continued

;; Skips the rest of the line.
;; Also: REM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Rem = $C833

;; A digit after `THEN` goes to its line through <Statements::GoTo>; anything else, `GOTO` included, runs as a
;; statement through <DispatchStatement>.
;; Also: DOCOND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IfTrue = $C838

.endscope

.scope Statements continued
.scope IfTrue

;; Jumps to <DispatchStatement>.
;; Also: DOCO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToExecuteStatement = $C840

.endscope
.endscope

.scope Statements continued

;; Selects a one-based entry in a <Statements::GoTo> or <Statements::GoSub> line-number list.
;;
;; Proceeds past the list when the selector is 0 or exceeds the number of entries: a selector of 0 counts down
;; through $FF and walks every entry.
;; Entry:
;;   RequireGoto = requires `TOKEN_GOTO` in A, else a syntax error; <ReadLineNumber> branches here for a line
;;     number that is too large, with its high byte in A
;;   Done = returns; <ReadLineNumber> exits through it at a non-digit
;; Also: ONGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
On = $C843

.endscope

.scope Statements continued
.scope On

;; Requires `TOKEN_GOTO` in A, else a syntax error. <ReadLineNumber> branches here for a line number that is too
;; large, with its high byte in A, so a high byte equal to the token continues into the loop below.
;; Also: SNERR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireGoto = $C84B

;; Decrements the selector; zero: dispatches the GOTO/GOSUB.
;; Also: ONGLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextEntry = $C84F

;; Reads a line number; a comma continues.
;; Also: ONGLP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipEntry = $C857

;; Returns; <ReadLineNumber> exits through it at a non-digit.
;; Also: ONGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C862

.endscope
.endscope


;; Reads a decimal line number from the current text position, rejecting values at or above 64000.
;;
;; The character reader skips spaces between the digits. Before adding a digit to a value of 6400 ($1900) or more,
;; the routine branches to <Statements::On::RequireGoto> with the value's high byte in A, for the syntax error. That
;; code tests A for `TOKEN_GOTO`, so a value whose high byte is the token, followed by another digit, goes on into
;; <Statements::On>'s selection loop with whatever selector it holds instead: 43776 to 44031 in AppleSoft, 35072 to
;; 35327 on the PET.
;; In: A = current character, carry = clear for a digit
;; Out: LineNumber = line number, TextPointer = terminating character, A = terminating character, carry = set,
;;   zero = set when no digit was read or the terminator is a null or colon
;; Errors: SYNTAX for a value of 64000 or more, except the values above that go on into <Statements::On>'s loop
;; Also: LINGET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadLineNumber = $C863

.scope ReadLineNumber

;; A non-digit exits through <Statements::On::Done>; otherwise multiplies by 10 and adds the digit.
;; Also: MORLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDigit = $C869

;; <GetNextCharacter> and loop.
;; Also: NXTLGC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $C897

.endscope

.scope Statements continued

;; Evaluates an expression and assigns it to a numeric or string variable.
;; See: <FindVariable>, <StoreNumber>, <AssignString>
;; Also: LET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Let = $C89D

.endscope

.scope Statements continued
.scope Let

;; Numeric result: pulls the saved <IntegerType> into A and falls into <StoreNumber>.
;; Also: COPNUM (M6502)
Number = $C8B9

.endscope
.endscope


;; Stores numeric <Fac> in the variable at <AssignedVariable>, choosing integer or floating-point storage.
;; The integer is rounded and stored high byte first; a float is packed.
;; In: A = negative for an integer variable (as <IntegerType>), Fac = the value
;; Also: QINTGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreNumber = $C8BA

.scope StoreNumber

;; Jumps to <Float::StoreFacInVariable>, which packs <Fac> into the variable.
;; Also: COPFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPackFac = $C8CE

.endscope

.scope Statements continued

;; LET's string path: drops the saved flag and falls into <AssignString>.
;; Also: COPSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LetString = $C8D1

.endscope


;; Assigns a string to `TI$`, setting the clock, or passes any other variable on to <StoreString>.
;;
;; The reserved variables' values are in ROM, in <ZeroValue>'s page, so a destination there is `TI$` (the only
;; reserved string variable). The string must be six characters, `HHMMSS`; it is converted to 60 Hz ticks
;; (sixtieths of a second), and the low three bytes of the integer are stored in <JiffyClock>
;; with interrupts off, so the clock interrupt never sees half of the new value (with <STANDARD_KERNAL>, the
;; VIC-20's and the 64's, by the kernal's `KernalSetClock`). The value is not checked against
;; 24 hours: `TI$ = "999999"` sets the clock past a day. Nor are the digits checked as digits: <ClassifyCharacter>
;; is the reader's entry after its colon test, so it takes every byte from `0` up for a digit, with the value of
;; its distance from `0` (`A` counts 17), and rejects only the bytes below `0`. A space it skips by going on to
;; <GetNextCharacter>, which moves <TextPointer> on and reads through it (past the statement's end, for `LET`);
;; that byte takes the digit's place with the reader's full test, so a byte from `:` up is rejected there and
;; another space is skipped too.
;; In: AssignedVariable = the destination variable, FacMantissa3 = the string descriptor's address (low byte),
;;   FacMantissa4 = its high byte
;; Errors: ILLEGAL QUANTITY if the length is not six, a character other than a space is below `0`, or the byte
;;   read for a space is not a digit
AssignClockString = $C8D2

;; Assigns the string result of `LET`, `INPUT` or `READ` to the variable at <AssignedVariable>.
;;
;; The time-string implementation, when present, precedes <StoreString>.
;; Also: INPCOM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignString = $C8D2

.scope AssignClockString

;; Adds the next two digits to <Fac>, as (<Fac> + first) * 10 + second, and multiplies it by 6 unless it is
;; zero. With the last multiplication by 10, the clock gets HH * 216000 + MM * 3600 + SS * 60, the time in
;; sixtieths of a second.
;; Also: TIMELP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPair = $C8E8

;; Counts to six digits; then multiplies the whole value by 10 more, converts <Fac> to an integer and stores the
;; clock.
;; Also: NOML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipScale = $C902

;; Stores the integer's three low bytes in <JiffyClock>, interrupts off.
;; Also: TIMEST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
StoreClock = $C912

;; Adds the digit at <Pointer1>+Y to <Fac>: any byte from `0` up, counted from `0`
;; (see <AssignClockString>).
;; In: Pointer1 = the string's characters, Y = the digit's offset
;; Errors: ILLEGAL QUANTITY if the character is below `0` and not a space
;; Entry:
;;   ToIllegalQuantity = jumps to <IllegalQuantityError>; the length check branches here where `longLengthError`
;;     is 0
;; Also: TIMNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddClockDigit = $C91C

.endscope

.scope AssignClockString continued
.scope AddClockDigit

;; Jumps to <IllegalQuantityError>.
;; Also: FCERR2 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $C923

;; A digit, or any byte above it: subtracts the character `0` (the operand is one less, since the carry is
;; clear) and adds the value with <Float::AddSignedByte>.
;; Also: GOTNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $C926

.endscope
.endscope


;; Copies a string's descriptor to <AssignedVariable>, copying the characters first if necessary.
;;
;; In AppleSoft, Apple Computer, in The Apple Orchard (March/April 1980, p. 15), calls the <StoreDescriptor> entry
;; `COPY`, which is distinct from Microsoft's <StoreString::CopyCharacters> entry.
;;
;; In: FacMantissa3 = the descriptor's address (low byte), FacMantissa4 = its high byte,
;;   AssignedVariable = the destination variable
;; See: <Strings::AllocateForFac>, <Strings::ReleaseTemporary>
;; Also: GETSPT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreString = $C92B

.scope StoreString

;; String is in string space: copies it only if its descriptor lies at or above <VariablesStart> (a variable's).
;; Also: QVARIA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDescriptor = $C93C

;; Uses the source descriptor as it is and jumps to <StoreDescriptor>.
;; Also: DNTCPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepCharacters = $C94A

;; Allocates the length, copies the characters with <Strings::CopyString> and stores <NewDescriptor>.
;; Also: COPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacters = $C951

.endscope

;; The aliases for Commodore's names. Code uses the definitions' own names; these exist for the old names.
.scope Commodore

;; Inherit: <::StoreDescriptor>
;; Also: COPYC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDescriptor = $C967

.endscope


;; Releases the descriptor addressed by Y:A if it is the latest temporary and copies it to <AssignedVariable>:
;; the classic collector's copy (BASIC 4's is its own, in its vendor's file).
;; In: A = descriptor address (low byte), Y = its high byte, AssignedVariable = the destination variable
;; Also: COPYZC (M6502)
StoreDescriptor = $C967

.scope Statements continued

;; `PRINT#`: prints to a logical channel through <Statements::Cmd>, then restores the default channels.
;; Also: PRINTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNumber = $C97F

;; `CMD`: selects an output channel and prints any following items; the channel stays selected. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectOutput`, which reports the kernal's error.
;; Out: CurrentChannel = the selected logical channel
;; See: <KernalSelectOutput>
;; Also: CMD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cmd = $C985

.endscope

.scope Statements continued
.scope Cmd

;; Selects the channel for output, records it in <CurrentChannel> and enters PRINT, which reads A as the
;; character after the channel's comma. The VIC-20's and the 64's <KernalSelectOutput> leaves A changed, so
;; where `CheckedSelectOutput` calls it directly (the VIC-20, and the 64 with its kernal chip 901227-01) PRINT
;; starts from another A; the 64's later chips call it through a patch that keeps A (<PRINT_CHANNEL_PATCH>).
;; Also: SAVEIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SelectChannel = $C98F

.endscope
.endscope

.scope Statements continued

;; Prints a string expression and continues the PRINT statement.
;; In: FacMantissa3 = string descriptor address low byte, FacMantissa4 = its high byte
;; Also: STRDON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintStringItem = $C999

;; Continues PRINT at the current character.
;; Also: NEWCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNextItem = $C99C

;; Prints expressions, handling comma zones, semicolons, `TAB` and SPC.
;;
;; At the end of the statement it prints a carriage return; the PET's `PRINT#` and `CMD` enter here too.
;; In: A = current character, zero = set at the end of the statement
;; Entry:
;;   Item = prints the next item: at the end of the statement, returns without a carriage return; otherwise
;;     `TAB(`, `SPC(`, a comma, a semicolon, or an expression, a number formatted by <Float::FormatFac> through
;;     <Strings::FromText>; the `TAB(`, `SPC(`, comma and semicolon code, the vendors' included, returns here
;; See: <PrintString>, <Float::FormatFac>, <PrintComma>
;; Also: PRINT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Print = $C99F

.endscope

.scope Statements continued
.scope Print

;; Continues PRINT without adding a newline if the statement ends.
;; In: A = current character, zero = set at the end of the statement
;; Also: PRINTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Item = $C9A1

;; Prints a converted number and a trailing space, then continues PRINT.
;; Also: LINCHK (M6502)
NumberItem = $C9C0

.endscope
.endscope


;; Terminates an input line, and prints a newline only for terminal input.
;; In: X = number of input bytes
;; Out: X = the low byte of the address before <InputBuffer>, Y = its high byte
;; Also: FININL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishInputLine = $C9C8

;; Prints a carriage return and the line feed and padding this build needs.
;;
;; Where `localPosition` is 1 (BASIC 1), the screen's return also resets the column; where `channelLineFeed` is 1
;; (BASIC 4) or 2 (the VIC-20 and the 64, testing with `BIT`), only a channel with bit 7 set gets the line feed, so
;; the complement at the end is of the line feed for such a channel, and for another of the channel number where it
;; is 1 or of the return where it is 2; where `nullPadding` is 1 (BASIC 1), it sends as many zero bytes as its
;; null-padding count holds, and the other builds complement A instead.
;; Entry:
;;   Finish = finishes the newline (padding, column, or A complemented); the shared <PrintString> enters here
;;   Return = returns; <FinishInputLine>, the shared PRINT and <PrintString> branch here
;; Also: CRDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNewline = $C9D2

.scope PrintNewline

;; Sends the carriage return.
;; Also: GOCR (M6502)
SendReturn = $C9D8

;; Finishes the newline after a string's return or the newline itself.
;; Also: CRFIN (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
Finish = $C9E2

;; Sends the NULL count of zero bytes.
;; Also: PRTNUL (M6502, HV1, HV1R)
PadNulls = $C9EE

;; Clears <TerminalPosition> and restores X.
;; Also: CLRPOS (M6502, HV1, HV1R)
ResetColumn = $C9F4

;; Returns.
;; Also: PRTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $C9F8

.endscope


;; PRINT's comma: prints spaces to the next <ZONE_WIDTH> zone from <TerminalPosition>, or with
;; <CURSOR_COLUMN_FROM_PLOT> (the VIC-20 and the 64) from the cursor's column, which it reads through `KernalPlot`.
;; Also: COMPRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintComma = $C9F9

.scope PrintComma

;; Starts the zone's modulus; nothing branches here, and the label is kept for its old name.
;; Also: MORCOM (M6502)
Modulus = $C9FB

;; Subtracts <ZONE_WIDTH> until the column goes negative, then negates it to the spaces needed.
;; Also: MORCO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractZone = $C9FC

.endscope


;; `TAB(` or `SPC(`: reads the byte argument and the `)`, then prints spaces to the column (`TAB`) or the count
;; (`SPC`), and falls into <PrintSpaces>.
;;
;; Where `tokenDispatch` is 1 (BASIC 1), it tells them apart by the token it saved, and `SPC(0)` prints 256 spaces;
;; the later builds tell them apart by carry, and print none. Where `tokenDispatch` is 0 and
;; <CURSOR_COLUMN_FROM_PLOT> is 1 (the VIC-20 and the 64), it first reads the cursor's column through `KernalPlot`
;; into <TerminalPosition>.
;; In: A = the token where `tokenDispatch` is 1; carry = set for `TAB`, clear for `SPC`, where it is 0
;; Errors: SYNTAX if the closing parenthesis is missing
;; Also: TABER (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
PrintTabOrSpace = $CA06

;; Prints A spaces, then continues PRINT; <PrintComma> branches here and <PrintTabOrSpace> falls into it.
;; Entry:
;;   CountInX = prints X spaces, 256 for zero; <PrintTabOrSpace>'s `SPC` enters here
;;   ContinuePrint = reads the next character and continues PRINT at <Statements::Print::Item> without
;;     a newline; the shared PRINT and <PrintTabOrSpace> branch here
;; Also: ASPAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintSpaces = $CA1A

.scope PrintSpaces

;; Prints X spaces, 256 for zero.
;; Also: XSPAC (M6502), XSPAC1 (HV1, HV1R)
CountInX = $CA1B

;; Counts down and loops.
;; Also: XSPAC2 (HV1, HV1R)
Next = $CA1E

;; Reads the next character and continues PRINT without a newline.
;; Also: NOTABR (M6502, HV1, HV1R)
ContinuePrint = $CA21

.endscope


;; Prints text up to a quotation mark or zero.
;; In: A = low string address, Y = high string address
;; See: <Strings::FromText>, <PrintString>
;; Also: STROUT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintText = $CA27

;; Prints the string whose descriptor is addressed by <FacMantissa3>, releasing the temporary if applicable.
;;
;; Each carriage return it prints is followed by the vendor's <PrintNewline::Finish>. It ends at
;; <PrintNewline::Return>, Print's return.
;; In: FacMantissa3 = string descriptor address (low byte), FacMantissa4 = its high byte
;; See: <Strings::ReleaseFac>, <PrintCharacter>
;; Also: STRPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintString = $CA2A

.scope PrintString

;; Prints the next character until the count runs out.
;; Also: STRPR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $CA31

.endscope


;; Advances one space on the selected output channel: loads a space for a file, or <CURSOR_RIGHT> for the screen,
;; and skips <PrintQuestionMark>'s load, into <PrintCharacter>. Where `alwaysSkip` is 1 (BASIC 1), every channel
;; gets <CURSOR_RIGHT>.
;; Also: OUTSPC (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
PrintSpace = $CA44

.scope PrintSpace

;; Loads the cursor-right code; HV1 and HV1R give BASIC 1's routine this name.
;; Also: CRTSKP (HV1, HV1R)
CursorRight = $CA44

.endscope


;; Prints a question mark.
;; Also: OUTQST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintQuestionMark = $CA47

;; Sends A to the selected output channel unless output is suppressed.
;;
;; Where `localPosition` is 1 (BASIC 1), it tracks the screen column itself and calls its editor-ROM patch on an
;; advance. Where `honorSuppression` is 0 (BASIC 4, the VIC-20 and the 64), output is never suppressed. With
;; <STANDARD_KERNAL>, it sends through `CheckedCharacterOut`, which reports the kernal's error. Every build sets
;; zero from A before returning.
;; In: A = character
;; Out: A = the character if output is suppressed, else the output routine's result, zero = set when A is zero
;; See: <KernalCharacterOut>
;; Also: OUTDO (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
PrintCharacter = $CA49

.scope PrintCharacter

;; Cursor-left or delete moves the screen column back, unless it is at 0 or a channel is selected.
;; Also: DECTRM (UNKN)
MoveLeft = $CA5A

;; Only printable characters advance the column.
;; Also: OUTDO2 (UNKN)
CheckPrintable = $CA64

;; Advances the column through BASIC 1's editor-ROM patch, `AdvanceTerminalPosition`.
;; Also: OUTDO1 (M6502, HV1, HV1R)
Advance = $CA6A

;; Recovers the character before sending it.
;; Also: TRYOUT (M6502, HV1, HV1R)
RestoreCharacter = $CA70

;; Sends the character through <KernalCharacterOut>, or `CheckedCharacterOut`; nothing branches here, and the
;; label is kept for its old name.
;; Also: OUTLOC (M6502)
Send = $CA71

;; Sets zero from A and returns; where output can be suppressed, suppressed output branches here.
;; Also: OUTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetFlags = $CA74

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: GETRTS (M6502)
Return = $CA76

.endscope


;; Retries malformed terminal INPUT, or reports an error for READ, GET or file INPUT.
;;
;; READ reports the DATA line, GET reports a direct line, and file INPUT reports `FILE DATA` (`BAD DATA` in BASIC
;; 1). Terminal INPUT prints the retry message and restores <TextPointer> to the start of the current statement.
;; Where `editorPatch` is 1 (BASIC 1), the editor ROM's `GetDataLine` gives READ's line.
;; In: InputMode = the input's source, CurrentChannel = the selected channel
;; Out: TextPointer = the restored statement position when retrying, CurrentLine = the error's line for READ or GET
;; Errors: SYNTAX for READ or GET; `FILE DATA` (`BAD DATA` in BASIC 1) for file INPUT
;; Entry:
;;   ToSyntaxError = jumps to <SyntaxError>; <PrintTabOrSpace> branches here
;; Also: TRMNOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HandleBadInput = $CA77

.scope HandleBadInput

;; Stores the error's line in <CurrentLine>.
;; Also: STCURL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLine = $CA7F

;; Jumps on to <SyntaxError>.
;; Also: SNERR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $CA83

;; INPUT: from a channel reports `FILE DATA` (`BAD DATA` in BASIC 1); from the keyboard retries.
;; Also: TRMNO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckChannel = $CA86

.endscope


;; Prints the retry message and restores <TextPointer> from <StoppedText>.
;; Also: DOAGIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryInput = $CA8F

.scope Statements continued

;; `GET`: reads characters into the variable list, from a numbered input channel when `#` follows. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Errors: ILLEGAL DIRECT when used in direct mode
;; Also: GET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Get = $CA9F

.endscope

.scope Statements continued
.scope Get

;; Sets up an empty buffer, reads through the shared input code in GET mode, then releases a selected channel.
;; Also: GETTTY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCharacters = $CAB6

.endscope
.endscope

.scope Statements continued

;; `INPUT#`: selects the input channel, runs INPUT from its direct-mode check, then falls into <RestoreChannels>.
;; With <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Also: INPUTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputNumber = $CAC6

.endscope


;; Restores the default channels after channel input or output, and clears <CurrentChannel>.
;; Entry:
;;   Release = restores the default channels and clears <CurrentChannel>; <Statements::Get> branches here after
;;     reading a channel
;; Also: IODONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreChannels = $CAD6

.scope RestoreChannels

;; Restores the default channels and clears <CurrentChannel>.
;; Also: IORELE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Release = $CAD8

.endscope

.scope Statements continued

;; `INPUT`: reads values from the keyboard or the selected channel.
;;
;; An optional quoted prompt is printed first. Terminal input receives a question-mark prompt and a blank line stops
;; the program; a file error releases the channel and skips to the next statement. Where `revisedEof` is 1 (the
;; revised BASIC 4), its patch `HandleBlankInput`, in BASIC's patch area, takes the blank-line and end-of-file
;; handling. Where the build passes `blankSkips` (the VIC-20 and the 64), a blank terminal line skips the rest of
;; the statement instead. With <STANDARD_KERNAL> (the VIC-20 and the 64), the channel's status comes from
;; `KernalReadStatus`.
;; Entry:
;;   CheckDirect = rejects direct mode and puts a comma before the buffer; <Statements::InputNumber> enters here
;;   ReadLine = reads a line and checks the channel's status; the revised BASIC 4's `HandleBlankInput` re-enters
;;     here
;; Errors: ILLEGAL DIRECT when used in direct mode; SYNTAX when a quoted prompt is not followed by a semicolon
;; Also: INPUT (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
Input = $CAE0

.endscope

.scope Statements continued
.scope Input

;; Rejects direct mode and puts a comma before the buffer.
;; Also: NOTQTI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDirect = $CAF1

;; Reads a line and checks the channel's status: a file error releases the channel and skips the statement.
;; Also: GETAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadLine = $CAF8

;; A nonempty line goes to the shared value parser; an empty one retries a channel, and from the terminal stops
;; the program or, where the build passes `blankSkips` (the VIC-20 and the 64), skips the rest of the statement.
;; Also: BUFFUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEmpty = $CB0C

.endscope
.endscope


;; Reads an input line, printing `? ` first only when the keyboard is selected.
;; Also: QINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PromptAndInputLine = $CB17

.scope PromptAndInputLine

;; Jumps on to <InputLine>.
;; Also: GINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToInputLine = $CB21

.endscope

.scope Statements continued

;; Reads values for a variable list from `DATA`, starting at the saved <DataPointer>.
;; In: decimal = clear
;; See: <AssignVariableList>, <AssignVariableList::SearchData>, <Statements::Restore>
;; Also: READ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Read = $CB24

.endscope


;; Starts an `INPUT` variable list with X/Y pointing to its input buffer.
;;
;; It sets A to `INPUT_MODE_INPUT`: with `LDA` where the buffer is outside page zero, or from Y where it is in page
;; zero.
;; In: X = cursor low byte, Y = cursor high byte (zero for a page-zero buffer)
;; Also: INPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignInputList = $CB29

;; Assigns a `GET`, `INPUT` or `READ` value to each variable in the statement's list.
;;
;; <InputPointer> tracks the input cursor while <VariableListPointer> saves the variable-list position. `GET`
;; obtains one character when its sentinel is reached; `READ` searches subsequent `DATA` statements. A comma in the
;; variable list continues the loop. BASIC 1 uses its `BeginGetString` patch; AppleSoft masks `GET` characters and
;; retries an empty terminal numeric `INPUT`. On the PET, a selected file channel suppresses terminal prompts and
;; warnings.
;; In: A = `INPUT_MODE_GET`, `INPUT_MODE_INPUT` or `INPUT_MODE_READ`, X = cursor low byte, Y = cursor high byte,
;;   decimal = clear
;; Errors: OUT OF DATA when `READ` finds no more `DATA`, and the vendor's handling of a malformed value
;;   (<HandleBadInput>)
;; Entry:
;;   StringAtCursor = clears carry so the string starts at the current character; BASIC 1's `ResumeGetString`
;;     patch jumps back here
;; See: <FindVariable>, <AssignString>, <StoreNumber>, <AssignVariableList::SearchData>
;; Also: INPCO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignVariableList = $CB2A

.scope AssignVariableList

;; Resolves the next variable, then switches from the variable list to the saved input cursor.
;; Also: INLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextVariable = $CB30

;; Continues `READ` at the next `DATA` statement or obtains another `INPUT` line.
;; Also: QDATA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEmpty = $CB5B

;; Reads a line with <PromptAndInputLine>.
;; Also: GETNTH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAnotherLine = $CB64

;; Sets <TextPointer> to X/Y.
;; Also: DATBK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetCursor = $CB67

;; Starts conversion of the next string or numeric value at the input cursor.
;; Also: DATBK1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $CB6B

;; Sets quote delimiters, or colon and comma delimiters for an unquoted string.
;; Also: SETQUT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDelimiters = $CB7C

;; Uses the current text position as the start of an unquoted or single-character `GET` string.
;; In: A = ending delimiter, TextPointer = first character
;; Also: RESETC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringAtCursor = $CB88

;; Builds and assigns a string from the input cursor.
;;
;; Carry set skips an opening quote; carry clear starts at the current character. <Strings::FromTextUntil> makes
;; the descriptor, <SetTextPointer> advances the input cursor, and <AssignString> assigns the result.
;; In: A = ending delimiter, TextPointer = text position, carry = set to skip a quote, decimal = clear
;; Also: NOWGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MakeString = $CB89

;; Text address in A/Y: makes and assigns the string.
;; Also: NOWGE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $CB94

;; Converts and assigns a numeric value, including integer variables.
;; Also: NUMINS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertNumber = $CBA0

;; Validates the input terminator and restores the variable-list cursor.
;;
;; A zero or colon is accepted by <GetCurrentCharacter>'s zero flag; a comma is also accepted. Otherwise the
;; platform's malformed-input handler decides whether to retry or report an error.
;; Also: STRDN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckTerminator = $CBA8

;; Saves the input cursor, returns to the variable list and continues after a comma.
;; Also: TRMOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminatorOk = $CBB4

;; Searches forward for a `DATA` statement, remembering each new line number in <DataLine>.
;;
;; <FindStatementEnd> skips statements, including quoted colons. A zero high byte in the next line link reports
;; OUT OF DATA.
;; See: <AssignVariableList::NextValue>
;; Also: DATLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchData = $CBCF

;; Reads the statement's first token and loops until it is `DATA`.
;; Also: NOWLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatement = $CBE8

;; Saves `READ`'s cursor or warns about extra terminal `INPUT` characters.
;;
;; Channel input suppresses the warning. A zero at the input cursor needs no warning.
;; Also: VAREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListDone = $CBF5

;; Prints EXTRA IGNORED when input remains, except on a PET's input channel.
;; Also: VARY0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckExtra = $CC00

;; Returns.
;; Also: INPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CC11

.endscope


;; Zero-terminated warning for extra terminal `INPUT` values.
;; Also: EXIGNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtraIgnoredMessage = $CC12

;; Zero-terminated prompt for retrying malformed terminal `INPUT`.
;; Also: TRYAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryMessage = $CC23

.scope Statements continued

;; Executes NEXT, optionally naming a FOR variable and optionally continuing with a comma-separated list.
;;
;; <FindForFrame> locates the frame. The step is added to the variable and compared with the limit using the
;; step's sign; on continuation, the frame's line and text pointers restore the loop body. Otherwise the
;; frame is removed. An unmatched variable raises NEXT WITHOUT FOR.
;; Entry:
;;   ToError = with zero set, relays to <RequireType::ToError>, as for NEXT WITHOUT FOR (offset 0) and for
;;     `READ`'s input path (<AssignVariableList>), which branches here with `beq`; with zero clear, falls into
;;     <Statements::Next::AddStep>; where the build passes `jumpToError` (the VIC-20 and the 64), jumps to
;;     <ReportError>
;; Also: NEXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Next = $CC36

.endscope

.scope Statements continued
.scope Next

;; NEXT names a variable: <FindVariable>; the comma path jsr's here for the next variable.
;; Also: GETFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithVariable = $CC3C

;; <AssignedVariable> = A/Y (Y = 0: any), <FindForFrame>; no frame: NEXT WITHOUT FOR.
;; Also: STXFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFrame = $CC3F

;; With zero set, relays to <RequireType::ToError>, as for NEXT WITHOUT FOR (offset 0) and for `READ`'s input
;; path (<AssignVariableList>), which branches here with `beq`; with zero clear, falls into <AddStep>. Where the
;; build passes `jumpToError` (the VIC-20 and the 64), only those paths come here, and it jumps to
;; <ReportError>.
;; Also: ERRGO5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $CC4A

;; Sets the stack to the frame, adds `ForFrame::STEP` to the variable, stores, compares with `ForFrame::LIMIT`
;; signed by STEP_SIGN.
;; Also: HAVFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddStep = $CC4C

;; Jumps to the continuation.
;; Also: NEWSGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNextStatement = $CC8F

;; Removes the frame (adds `FOR_FRAME_SIZE`); a comma continues with the next variable.
;; Also: LOOPDN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndLoop = $CC92

.endscope
.endscope


;; Evaluates an expression and requires its result to be numeric.
;; In: TextPointer = first character of the expression
;; Out: Fac = numeric result, TextPointer = terminating character
;; Errors: TYPE MISMATCH for a string
;; Also: FRMNUM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateNumber = $CCA4

;; Requires the current expression result to be numeric.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a string
;; Also: CHKNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireNumber = $CCA7

;; Requires the current expression result to be a string.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a number
;; Also: CHKSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireString = $CCA9

;; Checks the result type selected by carry without changing <ValueType>.
;; In: carry = set for string or clear for numeric, ValueType = result type
;; Out: carry = selected type on success
;; Errors: TYPE MISMATCH if the types differ
;; Entry:
;;   ToError = jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its
;;     `jumpToError` (the VIC-20 and the 64)
;; Also: CHKVAL (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireType = $CCAA

.scope RequireType

;; Returns.
;; Also: CHKOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CCB0

;; A string result: succeeds only with carry set.
;; Also: DOCSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsString = $CCB1

;; Reports `TYPE MISMATCH`: loads its error offset into X and jumps on to the error handler.
;; Also: CHKERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mismatch = $CCB3

;; Jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its `jumpToError`
;; (the VIC-20 and the 64).
;; Also: ERRGO4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $CCB5

.endscope


;; Evaluates an expression with operator precedence.
;;
;; Each pending operation has its dispatch address, unpacked operand and precedence on the stack. A
;; relational mask also records the operand type so <ApplyRelation> can compare either numbers or strings.
;; In: TextPointer = first character of the expression
;; Out: Fac = numeric result or string descriptor pointer, ValueType = result type,
;;   TextPointer = terminating character
;; Errors: SYNTAX for a repeated relation, TYPE MISMATCH for a string where a number is needed, OUT OF MEMORY when
;;   the stack runs out (<CheckStack>), FORMULA TOO COMPLEX when the string temporaries are full, and those of the
;;   operands, operators and functions it evaluates
;; Entry:
;;   NextOperator = rereads the character after an operand; <Strings::Concatenate> jumps back here
;;   Prefix = pushes the operation at Y and evaluates its operand; <ApplyPrefixOperator> jumps here for unary minus
;;     and `NOT`
;;   PushSignedFac = pops its return address into <Pointer1>, pushes A (the sign) and the rounded <Fac>, and jumps
;;     back; `FOR` calls it
;;   PushFac = rounds <Fac>, pushes its five bytes and jumps through <Pointer1>; `FOR` enters here
;; Also: FRMEVL (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateExpression = $CCB8

.scope EvaluateExpression

;; Decrements <TextPointer>'s low byte so the first operand's character is reread; starts with precedence 0.
;; Also: FRMEV1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BackUpLow = $CCBE

;; Pushes the precedence and mask, checks stack room and evaluates the next operand.
;; Also: LPOPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperand = $CCC3

;; Rereads the character after an operand; <Strings::Concatenate> jumps back here.
;; Also: TSTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperator = $CCD2

;; Accumulates the less-than, equal and greater-than signs into <OperatorMask>; a repeated one is a syntax
;; error.
;; Also: LOPREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextRelation = $CCD5

;; No more relations: finishes a relation, ends without an operator, or picks the arithmetic operator (`+` on
;; strings jumps to <Strings::Concatenate>).
;; Also: ENDREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndRelations = $CCF1

;; Compares the pending precedence with the new operator's in <OperatorTable>.
;; Also: QPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComparePrecedence = $CD0A

;; The new operator binds tighter: keeps the pending precedence on the stack.
;; Also: DOPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DeferOperator = $CD13

;; Pushes the operation at Y and evaluates its operand; <ApplyPrefixOperator> jumps here for unary minus and
;; NOT.
;; Also: NEGPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Prefix = $CD14

;; Combines the relation mask with the operand type and backs up <TextPointer>.
;; Also: FINREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishRelation = $CD21

;; Decrements <TextPointer>'s low byte and selects the relational operator's table entry.
;; Also: FINRE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationBackUpLow = $CD2B

;; After an operation's handler returns: compares precedence with the operator at <OperatorPointer>.
;; Also: QPREC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAfterPrefix = $CD33

;; Pushes the operator's dispatch address and <Fac> with its precedence, then evaluates the next operand.
;; Also: DOPRE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperation = $CD3A

;; Jumps to <SyntaxError>.
;; Also: SNERR5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $CD4A

;; Saves the current <Fac> and operator precedence for a pending operation.
;; Also: PUSHF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperand = $CD4D

;; Saves the sign in A and rounded <Fac> on the stack, then returns through <Pointer1>.
;;
;; Where `carryReturn` is 0 (AppleSoft, BASIC 1 and 2), only the return address's low byte is incremented, so a
;; call whose return address ends in $FF returns a page early; where it is 1 (BASIC 4), the increment carries.
;; Also: PUSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushSignedFac = $CD52

;; Saves the rounded <Fac> on the stack without pushing its sign, then jumps through <Pointer1>.
;;
;; `FOR` sets <Pointer1> to its continuation before entering here; <PushSignedFac> takes it from the return
;; address.
;; Also: FORPSH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushFac = $CD5D

;; End of the expression: sets Y to $FF and pulls the pending precedence.
;; Also: QOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoOperator = $CD72

;; Precedence 0 means no pending operation: returns the result.
;; Also: QOPGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDone = $CD75

;; A relation's precedence skips the numeric check, so strings compare; others require a number.
;; Also: QCHNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckOperands = $CD77

;; Saves Y in <OperatorPointer>.
;; Also: UNPSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveOperator = $CD7E

;; Pulls the mask into <RelationMask> and the stacked operand into the argument register, setting <ResultSign>.
;; Also: PULSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopOperand = $CD80

;; Loads <FacExponent> (sets the flags) before the RTS that dispatches to the operator or returns.
;; Also: QOPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $CD9A

;; Returns into the operator routine whose address was pushed, or to the caller.
;; Also: UNPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $CD9C

.endscope


;; Evaluates a numeric constant, variable, string literal, parenthesized expression or function.
;;
;; A quoted literal falls into <ReadQuotedString>, a unary minus goes to <ApplyPrefixOperator>, and the other tokens
;; to <EvaluateTokenOperand>, which sends `NOT` to <ApplyPrefixOperator> and the rest to <EvaluateFunctionOperand>.
;; Where the build gives `vector` (the VIC-20 and the 64), the routine jumps through it first, to its `Default`
;; entry unless a program has changed the vector.
;; In: TextPointer = character preceding the operand
;; Out: Fac = value or string descriptor, ValueType = result type, TextPointer = terminating character
;; Also: EVAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateOperand = $CD9D

.scope EvaluateOperand

;; Reads the next character; a unary plus comes back here.
;; Also: EVAL0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $CDA1

;; Jumps to <Float::ReadNumber> for a digit or decimal point.
;; Also: EVAL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToParseNumber = $CDA6

;; Not a digit: a letter goes to the vendor's variable operand, <EvaluateVariable>, and where `piToken` is 1 the
;; `PI` token loads pi.
;; Also: EVAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotDigit = $CDA9

;; Five-byte floating-point approximation of pi used by the PI token.
;; Also: PIVAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pi = $CDBC

;; Checks for a decimal point, the minus and plus tokens and a quote.
;; Also: QDOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $CDC1

.endscope


;; Builds a descriptor for the quoted literal at <TextPointer> and advances past it.
;; In: TextPointer = the opening quote, carry = set (as the comparison that found the quote leaves it), so that
;;   adding it skips the quote
;; Also: STRTXT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadQuotedString = $CDD1

.scope ReadQuotedString

;; Text address in A/Y (carry from the quote added): makes the string and sets <TextPointer>.
;; Also: STRTX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $CDDA

.endscope


;; An operand starting with a token: `NOT` goes to <ApplyPrefixOperator> with its table entry, others to
;; <EvaluateFunctionOperand>.
;; In: A = the token
;; Also: EVAL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateTokenOperand = $CDE0

;; The handlers of BASIC's logical operators, which the operator table dispatches to.
.scope Operators

;; Applies `NOT` to <Fac>.
;;
;; Where `bitwiseNot` is 1 (the PET), the result is the signed 16-bit complement of the integer; where it is 0
;; (AppleSoft), it is 1 for zero and 0 otherwise.
;; In: Fac = the operand
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY where `bitwiseNot` is 1 and the operand is outside -32768 to 32767
;; Also: NOTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Not = $CDE8

.endscope


;; An operand starting with a token other than `NOT`: `FN` goes to <Functions::Fn>, a function token to
;; `functionEntry`, and any other token to <EvaluateParenthesized>, which requires a parenthesis.
;; In: A = the token
;; Also: EVAL4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateFunctionOperand = $CDF7

;; Requires an opening parenthesis, evaluates an expression, and requires the closing parenthesis.
;; Out: Fac = the value, ValueType = its type, A = the character after the parenthesis
;; Errors: SYNTAX for a missing parenthesis, and those of <EvaluateExpression>
;; Also: PARCHK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateParenthesized = $CE05

;; Requires and consumes a closing parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `)`
;; Also: CHKCLS (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCloseParenthesis = $CE0B

;; Requires and consumes an opening parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `(`
;; Also: CHKOPN (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckOpenParenthesis = $CE0E

;; Requires and consumes a comma.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not a comma
;; Also: CHKCOM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckComma = $CE11

;; Requires the character in A at <TextPointer>, then advances to the next character.
;; In: A = the character required
;; Out: A = the next character, as <GetNextCharacter> returns it, with its carry and zero
;; Errors: SYNTAX if the character does not match
;; Also: SYNCHR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCharacter = $CE13

.scope CheckCharacter

;; Jumps to <GetNextCharacter> after a match.
;; Also: CHRGO5 (M6502)
ToGetNextCharacter = $CE19

.endscope


;; Reports a syntax error.
;; Errors: SYNTAX
;; Also: SNERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
SyntaxError = $CE1C

;; Selects the unary-minus entry of <OperatorTable> and falls into <ApplyPrefixOperator>.
;; Also: DOMIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMinus = $CE21

;; Drops <EvaluateOperand>'s return address and jumps to <EvaluateExpression::Prefix> with Y = the operator's table
;; offset.
;; Also: GONPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyPrefixOperator = $CE23

;; Looks up the variable operand with <FindVariable> and falls into <LoadVariableValue>.
;; Also: ISVAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateVariable = $CE28

;; Makes `TI$` and, in BASIC 4, `DS$` strings, and otherwise leaves a string variable's descriptor address in
;; <FacMantissa3> and <FacMantissa4>; loads `TI`, `ST` and, in BASIC 4, `DS` as numbers, and a numeric variable's
;; value, into <Fac>.
;;
;; Where `clockPatch` is 1 (BASIC 1), the editor ROM's `CheckClockString` and `RouteNumericVariable` test for
;; `TI$` and `TI`, returning to this routine's `MatchClockString` and `MatchClockNumber`, and
;; `RouteNumericVariable` to `MatchStatus` and `LoadFloat`.
;; In: A = the value's address (low byte), Y = its high byte, VariableName = the variable's name, ValueType = its
;;   type, IntegerType = negative for an integer variable
;; Out: Fac = the numeric value; for a string, FacMantissa3 = its descriptor's address (low byte), FacMantissa4 =
;;   its high byte
;; Also: ISVRET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadVariableValue = $CE2B

.scope LoadVariableValue

;; BASIC 1's `CheckClockString` returns here to check the `I` of `TI$`.
;; Also: TISTR1 (UNKN)
MatchClockString = $CE3B

;; Returns with a string's descriptor address in <FacMantissa3> and <FacMantissa4>.
;; Also: STRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $CE53

;; Loads an integer variable through <FacMantissa3> and converts it to floating point.
;; For a real variable it returns nothing: the code after it, in the vendor's file, loads the value.
;; In: IntegerType = negative for an integer variable, FacMantissa3 = the value's address (low byte),
;;   FacMantissa4 = its high byte
;; Out: Fac = numeric value for an integer variable
;; Also: GOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadNumericVariable = $CE54

.endscope

.scope LoadVariableValue continued
.scope LoadNumericVariable

;; A real variable: goes on into the vendor's code that loads it.
;; Also: GOOOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotInteger = $CE65

.endscope
.endscope

.scope LoadVariableValue continued

;; BASIC 1's `RouteNumericVariable` returns here to check the `I` of `TI`.
;; Also: TINUM1 (UNKN)
MatchClockNumber = $CE69

;; Copies the jiffy clock into <Fac> with interrupts off.
;; Also: GETTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadClock = $CE76

;; `ST` returns the channel status as a number; BASIC 1's editor-ROM `RouteNumericVariable` enters here.
;; Also: QSTATV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MatchStatus = $CE82

;; Moves the real variable into <Fac>; BASIC 1's editor-ROM `RouteNumericVariable` enters here too.
;; Also: GOMOVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFloat = $CE90

.endscope


;; Parses a built-in function's arguments and dispatches through <FunctionTable>.
;;
;; The string slicing functions take a string and a byte argument; their descriptors and arguments are
;; stacked for the callee. Ordinary functions take one parenthesized expression.
;; Also: ISFUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CallFunction = $CE97

.scope CallFunction

;; Ordinary function: evaluates the parenthesized argument.
;; Also: OKNORM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OneArgument = $CEC1

;; Stores the routine's address from <FunctionTable> in <FunctionJump>, calls it, then requires a numeric
;; result.
;; Also: FINGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dispatch = $CEC6

.endscope

.scope Operators continued

;; Computes OR on the numeric argument and <Fac>.
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
;; Also: OROP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Or = $CED6

.endscope

.scope Commodore continued

;; Inherit: <Operators::And>
;; Also: ANDOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AndOperator = $CED9

.endscope

.scope Operators continued

;; Computes signed 16-bit AND on the numeric argument and <Fac>.
;;
;; Its old name names a different routine in each vendor's builds, so each vendor's historical names file gives
;; it (Basic.md E4).
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
And = $CED9

.endscope


;; Compares numeric or string operands and applies the relation mask.
;; In: carry = set for an argument string or clear for a number, ValueType = accumulator type,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Errors: TYPE MISMATCH if the operand types differ
;; See: <ApplyRelation::CompareStrings>, <Float::Compare>
;; Also: DOREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyRelation = $CF06

.scope ApplyRelation

;; Compares bytes up to the shorter string's length, then compares lengths if needed.
;; In: ArgMantissa3 = the low byte of the argument's descriptor address, ArgMantissa4 = its high byte,
;;   FacMantissa3 = the low byte of the accumulator's descriptor address, FacMantissa4 = its high byte,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Also: STRCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareStrings = $CF1E

;; Stores the length order (0, 1, $FF) for equal prefixes.
;; Also: STASGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLengthOrder = $CF46

;; Counts down the shorter length; at its end uses the length order.
;; Also: NXTCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $CF4B

;; Turns the order in X into the carry form <ApplyRelation::ApplyMask> expects.
;; Also: QCOMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberResult = $CF51

;; Compares one byte of each string.
;; Also: GETCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareByte = $CF56

;; Maps the order to a relation bit and masks it with <RelationMask>.
;; Also: DOCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMask = $CF62

;; Jumps on to <Float::ConvertSignedByte> with the result.
;; Also: GOFLOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToConvertSignedByte = $CF6B

.endscope

.scope Statements continued

;; Consumes the comma between arrays in a `DIM` statement, then dimensions the next array.
;; Errors: SYNTAX if no comma follows
;; Also: DIM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DimNextArray = $CF6E

;; Dimensions each array in a comma-separated `DIM` statement.
;;
;; The nonzero character in X becomes <Dimensioning>, which tells the variable search to create arrays with the
;; supplied bounds and to reject an array that already exists.
;; In: A = the first character of the array's name
;; Also: DIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dim = $CF71

.endscope

.scope Statements continued
.scope Dim

;; Calls <FindVariable::WithDimensionFlag>, which creates the array.
;; Also: DIM1 (M6502)
DefineArray = $CF72

;; Rereads the current character; a non-terminator goes back to <Statements::DimNextArray>.
;; Also: DIMCON (M6502)
CheckMore = $CF75

.endscope
.endscope


;; Parses a variable name and finds or creates its value.
;;
;; The name starts with a letter; only its first two letters or digits are significant, though further letters
;; and digits are consumed. A dollar suffix sets the high bit of the second name byte and makes a string;
;; a percent suffix sets both name bits and selects an integer. Subscripts can recursively evaluate expressions.
;; Scalar entries are seven bytes.
;; An absent scalar read by the expression evaluator can return a shared zero without setting <VariablePointer>.
;; The array check ORs the following character with <SubscriptMode> before comparing it with '('. PET rejects a
;; percent suffix for any nonzero flag; AppleSoft tests bit 7 instead and, when bit 7 is clear, uses bit 6
;; for the existing-array lookup of the cassette `STORE` and `RECALL`, which the IIc and Apple IIgs lack. That
;; lookup returns carry set without an element address, or reports OUT OF DATA when the array is absent.
;; In: TextPointer = first character, SubscriptMode = subscript mode, decimal = clear
;; Out: A = low value address and Y = high value address for a scalar or an array element,
;;   TextPointer = next non-space character,
;;   ValueType = $FF for a string or 0 for a number, IntegerType = $80 for an integer or 0 otherwise; at
;;   WithDimensionFlag, an array `DIM` creates returns without an element address
;; Errors: SYNTAX for an invalid first character, a disallowed integer name or a name the PET reserves
;;   (<Variables::CheckReservedName>), OUT OF MEMORY when a new variable does not fit (<Variables::Create>), and
;;   the array path's: BAD SUBSCRIPT, REDIM'D ARRAY, ILLEGAL QUANTITY, OUT OF MEMORY, and OUT OF DATA for
;;   AppleSoft's existing-array lookup
;; Entry:
;;   WithDimensionFlag = starts with A = first character and X = dimension flag
;;   KeepDimensionFlag = starts with A = first character, retaining the current dimension flag
;; See: <IsLetter>, <Variables::NotFound>, <Variables::ValueAddress>, <Variables::FindArray>
;; Also: PTRGET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindVariable = $CF7B

.scope FindVariable

;; Starts with A = first character and X = dimension flag.
;; Also: PTRGT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithDimensionFlag = $CF80

;; Starts with A = first character, retaining the current dimension flag.
;; Also: PTRGT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepDimensionFlag = $CF82

;; Jumps to <SyntaxError> for a bad first character or a forbidden `%`.
;; Also: INTERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $CF8C

;; Clears <ValueType> and <IntegerType> and reads the second character.
;; Also: PTRGT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValidFirst = $CF8F

;; Keeps a letter or digit as the second name character.
;; Also: ISSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondCharacter = $CF9F

;; Consumes further letters and digits.
;; Also: EATEM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipRest = $CFA0

;; `$` makes a string: sets <ValueType> and the second byte's bit 7.
;; Also: NOSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSuffix = $CFAA

;; `%` makes an integer (a syntax error where subscripts are not allowed) and sets both bytes' bit 7.
;; Also: NOTSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckInteger = $CFB4

;; Sets bit 7 of the second name byte and consumes the suffix.
;; Also: TURNON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MarkSecond = $CFC4

;; Stores the second byte and compares the next character, ORed with <SubscriptMode>, with `(`.
;; Also: STRNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSubscript = $CFCB

;; Stores the entry pointer's high byte (start, and on a page crossing).
;; Also: STXFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEntryHigh = $CFE1

;; Stores the low byte; at <ArraysStart> the name is not found.
;; Also: LOPFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $CFE3

;; Compares both name bytes with <VariableName>.
;; Also: LOPFN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $CFED

;; Steps past an entry and loops.
;;
;; Only a table that wrapped past $FFFF would fall out of the routine, into the code after it.
;; Also: NOTIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $CFFB

.endscope


;; Tests whether A holds an uppercase letter, $41 through $5A.
;;
;; The two subtractions take $5B and then $A5 from the character, $100 in all, so A comes back unchanged.
;; In: A = character, decimal = clear
;; Out: carry = set for A through Z, clear otherwise
;; Keeps: A, X, Y
;; Also: ISLETC (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsLetter = $D005

.scope IsLetter

;; Returns; a character below `A` branches here.
;; Also: ISLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D00E

.endscope

;; The internals of variable and array lookup: creating a variable or an array, finding an array element's address,
;; and returning the zero an absent variable reads.
.scope Variables

;; Handles a missing scalar, returning a shared zero to the expression evaluator or creating an entry.
;;
;; The stacked return address is compared with <LoadVariableValue>-1. PET compares only the low byte, so another
;; caller with the same low byte also receives the zero; AppleSoft checks the high byte as well.
;; The zero return does not update <VariablePointer>. Otherwise reserved names are checked before insertion.
;; With clock support, TI is rejected and TI$ returns the zero; ST is rejected with channel status support.
;; BASIC 4 additionally rejects DS and DS$. Other names proceed to insertion.
;; In: VariableName = encoded name, Y = 0, decimal = clear
;; See: <Variables::ReturnZero>, <Variables::Create>
;; Also: NOTFNS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotFound = $D00F

;; Returns the address of the shared zero without allocating a variable.
;;
;; BASIC 1 and AppleSoft place two zero bytes here. BASIC 2 and 4 use bytes within <Float::Half> instead.
;; Out: A = low address, Y = high address
;; Also: LDZR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnZero = $D015

.endscope


;; Two zero bytes that an absent scalar reads.
;;
;; BASIC 2 and 4 have no such bytes here: their <ZeroValue> lies inside <Float::Half>.
;; Also: ZERO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZeroValue = $D01A

.scope Variables continued

;; Rejects the names the PET reserves, and returns the zero for `TI$`; other names fall into <Create>.
;;
;; Where `clockNames` is 1 (the PET), `TI` is rejected with a syntax error and `TI$` gets the zero; where
;; `statusName` is 1 (the PET), `ST`; where `diskNames` is 1 (BASIC 4), `DS` and `DS$`. In AppleSoft it is empty.
;; In: VariableName = encoded name, Y = 0
;; Errors: SYNTAX for a reserved name
;; Also: NOTEVL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckReservedName = $D01C

.endscope

.scope Variables continued
.scope CheckReservedName

;; Jumps to <SyntaxError> for a reserved name.
;; Also: GOBADV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $D02C

;; Checks for `ST`.
;; Also: QSTAVR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatus = $D02F

.endscope
.endscope

.scope Variables continued

;; Inserts a zero-initialized seven-byte scalar entry before the array table.
;;
;; <MoveRangeUp> moves existing arrays upward and checks that the new end fits. When enabled, the linked-string
;; collector's array back-links are adjusted after the move. The entry's two name bytes precede five zero bytes.
;; In: VariableName = encoded name, decimal = clear
;; Out: VariablePointer = address of the new value, A = its low byte, Y = its high byte
;; Errors: OUT OF MEMORY if the enlarged tables cannot fit
;; See: <MoveRangeUp>, <Variables::ValueAddress>
;; Also: VAROK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Create = $D037

.endscope

.scope Variables continued
.scope Create

;; Stores the arrays' new end and moves them.
;; Also: NOTEVE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetNewEnd = $D04D

.endscope
.endscope

.scope Variables continued

;; Returns the value address two bytes after the scalar entry at <SourceStart>.
;; In: SourceStart = scalar entry address, decimal = clear
;; Out: A = low value address, Y = high value address, VariablePointer = value address
;; Also: FINPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueAddress = $D079

.endscope

.scope Variables continued
.scope ValueAddress

;; Stores <VariablePointer> and returns.
;; Also: FINNOW (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $D083

.endscope
.endscope

.scope Variables continued

;; Computes the start of array values from the descriptor and dimension count.
;;
;; Where `countEntry` is 1 (AppleSoft), `FromCount` takes the count in A instead, for the `STORE` and
;; `RECALL` of the II Plus and the original IIe.
;; In: SourceStart = array descriptor, Counter = number of dimensions, decimal = clear
;; Out: ArrayPointer = first value address, A = its low byte, Y = its high byte
;; Also: FMAPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ElementsStart = $D088

.endscope

.scope Variables continued
.scope ElementsStart

;; Stores <ArrayPointer> and returns.
;; Also: JSRGM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $D094

.endscope
.endscope


;; The packed -32768 that <FacToInteger> compares with <Fac>: a four-byte prefix, or all five bytes where the build
;; passes `fifthByte` (the VIC-20 and the 64).
;;
;; <Float::Compare> reads five bytes: without `fifthByte` the fifth is the $20 JSR opcode at <EvaluateSubscript>, not a
;; zero byte; `fifthByte` gives it a zero of its own.
;; Also: N32768 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinimumInteger = $D099

;; Evaluates the next subscript and converts it to a nonnegative integer.
;;
;; <GetNextCharacter> advances to the expression before the selected evaluator is called.
;; In: TextPointer = character immediately before the expression
;; Out: ArrayIndex = integer subscript, high byte first in <FacMantissa3>/<FacMantissa4>
;; Errors: TYPE MISMATCH if the selected evaluator or <FacToNonnegativeInteger> checks the type and the result is a
;;   string, ILLEGAL QUANTITY if <FacToNonnegativeInteger> rejects the value
;; See: <FacToNonnegativeInteger>
;; Also: INTIDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateSubscript = $D09D

;; Converts a nonnegative <Fac> to an integer.
;;
;; When selected, the type check runs before the sign check. Otherwise the caller must supply a numeric result.
;; A set sign bit is rejected even when the exponent is zero.
;; In: Fac = numeric result, ValueType = result type when the type check is selected
;; Out: FacMantissa3 = the integer's high byte, FacMantissa4 = its low byte
;; Errors: TYPE MISMATCH if the selected type check rejects a string, ILLEGAL QUANTITY if negative or too large
;; See: <FacToInteger>
;; Also: POSINT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacToNonnegativeInteger = $D0A3

;; Converts <Fac> to a signed integer after the exponent and boundary checks.
;;
;; Exponents below $90 go directly to <Float::ToLongInteger>; otherwise <Float::Compare> must report equality with
;; <MinimumInteger>. Where its fifth byte is the $20 after it (all builds but the VIC-20 and the 64, which
;; pass `fifthByte`), exact -32768 with a zero guard compares unequal, while the packed value $90 $80 $00 $00 $20
;; compares equal; with its own zero fifth byte, exact -32768 compares equal. <Float::Compare> also uses the
;; <FacExtension> guard in its last-byte comparison. <Float::ToLongInteger> rounds fractions down and the result
;; here is its low 16 bits.
;; In: Fac = numeric result
;; Out: FacMantissa3 = the signed integer's high byte, FacMantissa4 = its low byte
;; Errors: ILLEGAL QUANTITY if the exponent is at least $90 and the comparison is unequal
;; Entry:
;;   FailUnlessEqual = A nonzero result (Compare unequal, or <FacSign> negative) goes to ILLEGAL QUANTITY
;; See: <Float::Compare>, <MinimumInteger>, <Float::ToLongInteger>
;; Also: AYINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacToInteger = $D0A7

.scope FacToInteger

;; A nonzero result (Compare unequal, or <FacSign> negative) goes to ILLEGAL QUANTITY.
;; Also: NONONO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FailUnlessEqual = $D0B4

;; Converts <Fac> without checking its type, sign or range.
;; See: <Float::ToLongInteger>
;; Also: QINTGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToLongInteger = $D0B6

.endscope

.scope Variables continued

;; Parses subscripts and locates or creates an array.
;;
;; The array descriptor contains the two name bytes, total byte length (low byte first), a dimension
;; count, and one two-byte bound per dimension (high byte first). Each bound is the maximum index plus
;; one. A new implicitly dimensioned array has bound `DEFAULT_BOUND`, indexes 0 to 10, in every
;; dimension. Subscripts and type flags are stacked while recursive expressions are evaluated.
;;
;; Where `existingArrays` is 1 (AppleSoft), the existing-array lookup's chooser enters at `Search` to skip the
;; subscripts.
;; Also: ISARY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindArray = $D0B9

.endscope

.scope Variables continued
.scope FindArray

;; Evaluates one subscript and swaps it under the saved flags on the stack; loops while a comma follows.
;; Also: INDLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $D0C3

;; Points <SourceStart> at the next array header and stops at <ArraysEnd>.
;; Also: LOPFDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $D104

;; Compares the header's two name bytes with <VariableName>.
;; Also: LOPFDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $D110

;; Adds the header's length to <SourceStart>; on an address carry falls into <BadSubscriptError>, which a table
;; that ends below $FFFF never reaches.
;; Also: NMARY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextArray = $D11F

.endscope
.endscope


;; Reports a bad subscript.
;;
;; It loads the error and skips <IllegalQuantityError>'s load with a `BIT`.
;; Errors: BAD SUBSCRIPT
;; Also: BSERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BadSubscriptError = $D12D

;; Reports ILLEGAL QUANTITY.
;; Errors: ILLEGAL QUANTITY
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with
;;   `REDIM'D ARRAY`
;; Also: FCERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IllegalQuantityError = $D130

.scope IllegalQuantityError

;; Jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with `REDIM'D ARRAY`.
;; Also: ERRGO3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $D132

.endscope

.scope Variables continued

;; Goes on to the element of an array <Variables::FindArray> found, or reports `REDIM'D ARRAY` when dimensioning.
;;
;; Where `existingArrays` is 1 (AppleSoft), a nonzero <SubscriptMode> (the existing-array lookup) returns at once
;; with carry set and the header at <SourceStart>.
;; In: SourceStart = the array's header, Counter = the number of subscripts on the stack
;; Errors: `REDIM'D ARRAY` when dimensioning, BAD SUBSCRIPT for a different number of subscripts or one out of
;;   bounds, OUT OF MEMORY if the element offset overflows
;; Also: GOTARY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayFound = $D135

;; Builds an array descriptor and clears its values after checking that the allocation fits.
;;
;; <Statements::Dim> supplies each upper bound; implicit arrays use 11 elements per dimension. <MultiplyByBound>
;; checks for overflow while multiplying the dimensions by the element size. <Statements::Dim> returns after
;; allocation; a normal reference continues into <ElementAddress> to find the requested element.
;; In: SourceStart = where the header goes (<ArraysEnd>), Counter = the number of subscripts on the stack
;; Errors: OUT OF MEMORY when the array does not fit; for an element reference, then BAD SUBSCRIPT for a
;;   subscript out of bounds
;; Also: NOTFDD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CreateArray = $D149

.endscope

.scope Variables continued
.scope CreateArray

;; Element size so far: 5, minus 1 if the first name byte has bit 7 set; now tests the second byte.
;; Also: NOTFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $D15D

;; Saves the element size (5, 3 or 2) in <LinearIndex> and writes the dimension count.
;; Also: STOMLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSize = $D166

;; Takes the next bound: 11 by default, or the stacked DIM subscript plus one.
;; Also: LOPPTA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDimension = $D16F

;; Writes the bound high byte first and multiplies it into the running size.
;; Also: NOTDIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreBound = $D17F

;; Checks the new <ArraysEnd> with <CheckFreeMemory> and stores it, then clears the values page by page.
;; Also: GREASE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRoom = $D1A2

;; Zeroes the bytes of one page of values downward.
;; Also: ZERITA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $D1B1

;; Moves <ArrayPointer> down a page and counts pages, then writes the header's length.
;; Also: DECCUR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $D1B6

.endscope
.endscope

.scope Variables continued

;; Checks each subscript against its bound and computes the element's linear offset.
;;
;; The accumulated offset is multiplied by each successive dimension and increased by the next subscript,
;; then scaled by the element size and added to <ArrayPointer>. Where `saveOffsetHigh` is 0 (BASIC 1), the final
;; offset's high byte is not stored before the scaling, which uses the high byte left from the step before: an
;; element whose offset is 256 or more can be misplaced, BASIC 1's array bug.
;; In: SourceStart = the array's header, Y = the offset of its dimension count, ArrayPointer = its first value
;; Out: VariablePointer = address of the selected array element, A = its low byte, Y = its high byte
;; Errors: BAD SUBSCRIPT if a subscript is out of bounds, OUT OF MEMORY if the offset overflows
;; Entry:
;;   ToOutOfMemoryError = jumps to <ReportOutOfMemory>; <CreateArray> and <MultiplyUnsigned> branch here on overflow
;;   Done = returns; <CreateArray> (for DIM) and <RejectDirectMode> branch here as the nearest `RTS`
;; Also: GETDEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ElementAddress = $D1D3

.endscope

.scope Variables continued
.scope ElementAddress

;; Pops the next subscript into <ArrayIndex> and compares it with the bound, high byte first.
;; Also: INLPNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $D1DB

;; Jumps to <BadSubscriptError> for a subscript at or above its bound.
;; Also: BSERR7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToBadSubscriptError = $D1F1

;; Jumps to <ReportOutOfMemory>; <CreateArray> and <MultiplyUnsigned> branch here on overflow.
;; Also: OMERR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOutOfMemoryError = $D1F4

;; High byte below the bound: skips the bound's low byte.
;; Also: INLPN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipLow = $D1F7

;; Multiplies the index so far by this dimension's bound and adds the subscript's low byte.
;; Also: INLPN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InBounds = $D1F8

;; Adds the subscript's high byte and counts down the dimensions.
;; Also: ADDIND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSubscript = $D209

;; Element size so far from the first name byte; now tests the second.
;; Also: NOTFL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $D218

;; Multiplies the linear index by the element size and adds <ArrayPointer> to give <VariablePointer>.
;; Also: STOML1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleBySize = $D21E

;; Returns; <CreateArray> (for DIM) and <RejectDirectMode> branch here as the nearest `RTS`.
;; Also: DIMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D232

.endscope
.endscope

.scope Variables continued

;; Multiplies <LinearIndex> by a big-endian two-byte dimension in an array descriptor.
;;
;; The 16 shifts consume <LinearIndex>; it is zero on successful return. <Pointer1> saves the original Y.
;; In: SourceStart = descriptor address, Y = offset of the dimension's low byte, LinearIndex = multiplicand
;; Out: X = low product byte, A = high product byte, Y = high product byte
;; Errors: OUT OF MEMORY on 16-bit overflow
;; Uses: Addend, DigitCount, LinearIndex, Pointer1
;; Also: UMULT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByBound = $D233

;; Multiplies <LinearIndex> by A:<Addend>, with A holding the high byte.
;;
;; This entry likewise consumes <LinearIndex>, leaving it zero on successful return.
;; In: A = high multiplier byte, Addend = low multiplier byte, LinearIndex = multiplicand
;; Out: X = low product byte, A = high product byte, Y = high product byte
;; Errors: OUT OF MEMORY on 16-bit overflow
;; Uses: Addend, DigitCount, LinearIndex
;; Also: UMULTD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUnsigned = $D23C

.endscope

.scope Variables continued
.scope MultiplyUnsigned

;; Doubles the partial product in X/Y and adds the multiplier when the bit shifted out of <LinearIndex> is set.
;; Also: UMULTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $D246

;; Counts down <DigitCount>, once for each of the 16 bits, and loops to <NextBit>.
;; Also: UMLCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountBit = $D25F

;; The routine's RTS; nothing branches here, and the label is kept for its old name.
;; Also: UMLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D263

.endscope
.endscope

.scope Functions continued

;; Collects unused strings and returns free space between <ArraysEnd> and <StringsBottom> in <Fac>.
;;
;; If the argument is a string, its temporary descriptor is released before collection. The 16-bit
;; difference is converted as a signed integer, so free space of 32768 bytes or more appears negative.
;; Also: FRE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fre = $D264

.endscope

.scope Functions continued
.scope Fre

;; Collects garbage and subtracts.
;; Also: NOFREF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $D26B

.endscope
.endscope


;; Converts the signed 16-bit value in A:Y to floating point in <Fac>.
;; In: A = high byte, Y = low byte
;; Out: Fac = numeric result, ValueType = numeric
;; Also: GIVAYF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnSignedWord = $D278

.scope Functions continued

;; Returns the current text output column in <Fac>.
;; Also: POS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pos = $D285

.endscope


;; Converts the unsigned byte in Y to floating point in <Fac>.
;; In: Y = value
;; Out: Fac = numeric result, ValueType = numeric
;; Also: SNGFLT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnByte = $D287

;; Rejects a statement in direct mode.
;;
;; Where the undefined-function check tests the argument's high byte, `UndefinedFunction` follows inside the
;; routine: `FN` enters there to report UNDEF'D FUNCTION, and the direct-mode path's `BIT` skips its load.
;; Errors: ILLEGAL DIRECT when no program line is executing
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN`
;;     enters here
;; Also: ERRDIR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RejectDirectMode = $D28B

.scope RejectDirectMode

;; Jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN` enters here.
;; Also: ERRGO1 (M6502, HV1, HV1R)
ToError = $D292

.endscope

.scope Statements continued

;; Defines a single-argument numeric function from the rest of the current program statement.
;;
;; The function entry records the expression's text pointer and the argument variable's value pointer.
;; The formula is evaluated when called, not when defined.
;; Errors: ILLEGAL DIRECT in direct mode, TYPE MISMATCH for a string name or argument
;; Also: DEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Def = $D295

.endscope


;; Parses FN and its name, finding or creating the function's scalar entry.
;; Out: FunctionPointer = function entry value address
;; Also: GETFNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFunctionName = $D2C3

.scope Functions continued

;; Calls a user-defined function with a numeric argument.
;;
;; The argument variable's old value and the caller's text pointer are saved on the stack. The function
;; expression is evaluated with the new argument, then both are restored. An undefined function is an error.
;; The early check tests the low byte of the argument variable's address for none, so it also takes a function
;; whose argument variable's address ends in $00 as undefined.
;; Out: Fac = function result
;; Also: FNDOER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fn = $D2D6

.endscope

.scope Functions continued
.scope Fn

;; Pushes the argument variable's five bytes.
;; Also: DEFSTF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveArgument = $D2FC

.endscope
.endscope


;; Copies five stacked bytes into the destination at <FunctionPointer>.
;;
;; DEF uses this to install its text and argument pointers; <Functions::Fn> uses it to restore the argument value.
;; Also: DEFFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopToFunctionPointer = $D333

.scope PopToFunctionPointer

;; Returns.
;; Also: DEFRTS (M6502)
Done = $D348

.endscope

.scope Commodore continued

;; Inherit: <Functions::Str>
;; Also: STRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Str = $D349

.endscope

.scope Functions continued

;; Converts numeric <Fac> to a decimal string in a temporary descriptor.
;;
;; It enters <Float::FormatFacAtOffset> with Y = 0 so the result starts at <NumberBufferPrefix>. AppleSoft omits
;; the leading blank on a nonnegative value; PET BASIC retains it. A negative sign is emitted when bit 7 of
;; <FacSign> is set, even when the exponent is zero. It discards the function dispatcher's return, so that
;; <CallFunction> does not check for a number, before continuing at <Strings::FromNumberBuffer>.
;;
;; In: Fac = numeric value, ValueType = numeric, decimal = clear
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0, ValueType = string
;; Errors: TYPE MISMATCH for a string, OUT OF MEMORY or FORMULA TOO COMPLEX while making the result
;; Also: STR (M6502)
Str = $D349

.endscope

;; The string package: allocating string space and building temporary strings, copying and releasing them, joining
;; them, and collecting the garbage left in string space.
.scope Strings

;; Copies the text at <NumberBufferPrefix> to a temporary string through <Strings::FromText>.
;;
;; The text ends at a quote or zero. Unlike <Functions::Str>, this entry does not discard a return address.
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0, ValueType = string
;; Errors: OUT OF MEMORY or FORMULA TOO COMPLEX while making the result
;; Also: TIMSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromNumberBuffer = $D353

;; Allocates space for a result string, saving the current descriptor pointer in <DescriptorPointer>.
;; In: A = string length, FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte
;; Out: DescriptorPointer = original descriptor address, NewDescriptor = length and character address
;; Also: STRINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AllocateForFac = $D359

;; Allocates space and builds a temporary descriptor without saving the previous descriptor.
;;
;; With the linked allocator, a zero-length descriptor has low address byte zero and the entry's Y as its
;; unused high byte. When reached through <Strings::AllocateForFac>, Y is the original <FacMantissa4>.
;; In: A = string length
;; Out: NewDescriptor = length and character address, A = the length, X = the address's low byte, Y = its high byte
;; Errors: OUT OF MEMORY if the string does not fit after collection
;; Also: STRSPA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Allocate = $D361

;; Builds a temporary string from text beginning at A:Y, stopping at a quote or zero.
;;
;; For a quoted literal the leading quote has already been consumed; a closing quote is skipped.
;; See: <Strings::FromTextUntil>
;; In: A = low text address, Y = high text address
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0,
;;   SecondStringPointer = position after a quote or at zero
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available, or OUT OF MEMORY while copying
;; Also: STRLIT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromText = $D36B

;; Scans a literal using <Delimiter> and <EndDelimiter> as additional terminators.
;;
;; A quote terminator is skipped, but a zero or other terminator is not. The initial text page alone
;; selects copying: page zero and the configured nonzero input-buffer page are copied to string space;
;; other pages remain in place. A terminator must occur within the first 256 bytes.
;; In: A = low text address, Y = high text address
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0,
;;   SecondStringPointer = position after a quote or at another terminator
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available, or OUT OF MEMORY while copying
;; Also: STRLT2 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromTextUntil = $D371

.endscope

.scope Strings continued
.scope FromTextUntil

;; Reads characters until a terminator.
;; Also: STRGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scan = $D37B

;; Sets carry to skip a closing quote.
;; Also: STRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtDelimiter = $D388

;; Clears carry: the terminator is not skipped.
;; Also: STRFI1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtZero = $D38C

;; Stores the length and the end position in <SecondStringPointer>.
;; Also: STRFI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLength = $D38D

;; Chooses copying by the text's page.
;; Also: STRST2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPage = $D399

;; Allocates and copies the text into string space.
;; Also: STRCP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CopyText = $D39F

.endscope
.endscope

.scope Strings continued

;; Copies <NewDescriptor> to the next temporary descriptor and marks the result as a string.
;;
;; Only the low byte of <LastTemporary> is updated; its high byte must already identify page zero.
;; The overflow check tests equality with the end of the temporary stack.
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0, ValueType = string ($FF)
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; both allocators branch here with `OUT OF MEMORY`
;; Also: PUTNEW (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushTemporary = $D3AA

.endscope

.scope Strings continued
.scope PushTemporary

;; Jumps to <ReportError> with the error in X; both allocators branch here with `OUT OF MEMORY`.
;; Also: ERRGO2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $D3B2

;; Stores the descriptor and advances <NextTemporary> and <LastTemporary>.
;; Also: PUTNW1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $D3B5

.endscope
.endscope

.scope Strings continued

;; Reserves string space below <StringsBottom>, collecting garbage once if the request does not fit.
;;
;; Equality with <ArraysEnd> fits. A zero-length request is checked too; if that check fails, the zero after
;; collection falls through into <Strings::CollectGarbage> a second time rather than retrying.
;; In: A = number of character bytes
;; Out: A = byte count after a successful check, X = low address, Y = high address, NewString = the address
;; Errors: OUT OF MEMORY if a nonempty request still does not fit after collection
;; Also: GETSPA (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReserveSpace = $D3D2

.endscope

.scope Strings continued
.scope ReserveSpace

;; Computes <StringsBottom> minus the length.
;; Also: TRYAG2 (M6502, HV1, HV1R, HV2, BV20, BC64)
Try = $D3D4

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReserveSpace::CheckRoom>
;; Also: TRYAG3 (M6502, HV1, HV1R, HV2, BV20, BC64)
UnlinkedCheckRoom = $D3DF

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Compares the new bottom with <ArraysEnd> (equality fits). Its old name is another step's in BASIC 4, so each
;; vendor's historical names give it (Basic.md E4).
CheckRoom = $D3DF

;; Sets <StringsBottom> and <NewString> to the new bottom; returns X/Y = address, A = length.
;; Also: STRFRE (M6502, HV1, HV1R, HV2, BV20, BC64)
Take = $D3E9

;; Collects once (`OUT OF MEMORY` if already collected) and retries a nonempty request.
;; Also: GARBAG (M6502, HV1, HV1R, HV2, BV20, BC64)
Collect = $D3F4

.endscope
.endscope

.scope Strings continued

;; Compacts live strings toward <MemoryTop>, updating the descriptors that refer to them.
;;
;; Each pass scans temporaries, scalars and string arrays, chooses the highest nonempty string at or
;; above <ArraysEnd> and below <StringsBottom>, moves it upward, and repeats. Literal strings below <ArraysEnd>
;; and other scalar and array types are left alone. <CollectorStep> must initially hold `DESCRIPTOR_SIZE`.
;; Where `fullDescriptorPointer` is 0 (AppleSoft, and PET BASIC 1 by default), only the selected descriptor
;; pointer's high byte is tested: if the selected descriptor is in page zero, as for a temporary, collection
;; ends without moving it or any lower remaining strings. PET BASIC 2 tests both bytes and collects those
;; temporaries.
;;
;; In AppleSoft, Apple Computer, in The Apple Orchard (March/April 1980, p. 16), calls it `GARBAG`, which is
;; distinct from Microsoft's `GARBAG` allocation-retry entry.
;;
;; In: CollectorStep = `DESCRIPTOR_SIZE`, as Microsoft's and AppleSoft's cold starts set it and every collection
;;   leaves it (the temporaries' scan reads it before the pass sets it), decimal = clear
;; Out: StringsBottom = lower boundary after collection
;; See: <Strings::CollectGarbage::ConsiderDescriptor>, <Strings::CollectGarbage::MoveBest>, <MoveRangeUp::Unchecked>
;; Also: GARBA2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectGarbage = $D404

.endscope

.scope Strings continued
.scope CollectGarbage

;; Sets <StringsBottom> to the top of the collected strings, clears the best candidate and starts at the
;; temporaries.
;; Also: FNDVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
NextPass = $D408

;; Considers each temporary descriptor up to <NextTemporary>.
;; Also: TVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanTemporaries = $D420

;; Sets the step to a scalar entry's size and starts at <VariablesStart>.
;; Also: SVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
StartScalars = $D429

;; Stops at <ArraysStart>.
;; Also: SVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanScalars = $D435

;; Considers one scalar if it is a string variable.
;; Also: SVARGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckScalar = $D43D

;; Sets <ArrayPointer> to the arrays and the step to a descriptor's size.
;; Also: ARYVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
StartArrays = $D442

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::NextArray>
;; Also: ARYVA2 (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorNextArray = $D44A

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads the next array's address.
NextArray = $D44A

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::CheckArraysEnd>
;; Also: ARYVA3 (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorCheckArraysEnd = $D44E

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; At <ArraysEnd> the scan is over: moves the best string.
CheckArraysEnd = $D44E

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::ReadArray>
;; Also: ARYVGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorReadArray = $D459

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Advances <ArrayPointer> past this array and, for a string array, points <Pointer1> at its first element.
ReadArray = $D459

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::ElementsReady>
;; Also: ARYGET (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorElementsReady = $D488

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads <Pointer1>'s high byte for the element loop.
ElementsReady = $D488

;; Stops at the array's end (<ArrayPointer>).
;; Also: ARYSTR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanElements = $D48A

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::CheckElement>
;; Also: GOGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorCheckElement = $D492

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Considers one element's descriptor.
CheckElement = $D492

;; Considers a scalar string descriptor during garbage collection, skipping other scalar types.
;; Also: DVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderScalar = $D497

;; Considers the descriptor at <Pointer1> for the current garbage-collection pass.
;;
;; <CollectorStep> is the descriptor stride, either three bytes for a temporary or array element or seven for
;; a scalar variable. Empty strings need no storage moved.
;; Also: DVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderDescriptor = $D4A1

;; Compares the string's address with <CollectorTop> (the best so far).
;; Also: DVAR2 (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckBest = $D4B6

;; Records the string's address in <CollectorTop>, the descriptor in <CollectorPointer> and the step in
;; <CollectorOffset>.
;; Also: DVAR3 (M6502, HV1, HV1R, HV2, BV20, BC64)
NewBest = $D4C0

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::Advance>
;; Also: DVARTS (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorAdvance = $D4D0

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Adds the step (<CollectorStep>) to <Pointer1>.
Advance = $D4D0

;; Returns with X = <Pointer1>'s high byte and Y = 0 (also the collector's exit when nothing is left to move).
;; Also: GRBRTS (M6502, HV1, HV1R, HV2, BV20, BC64)
Return = $D4DB

;; Moves the string chosen by the completed scan and rewrites its descriptor.
;; Also: GRBPAS (M6502, HV1, HV1R, HV2, BV20, BC64)
MoveBest = $D4E0

.endscope
.endscope

.scope Strings continued

;; Concatenates the <Fac> string with the next operand and resumes expression evaluation at
;; <EvaluateExpression::NextOperator>.
;;
;; It saves the first descriptor, evaluates the second string and allocates a combined result. It copies
;; the first string, releases and copies the second, then releases the first and creates a new temporary.
;; In: FacMantissa3 = first descriptor address (low byte), FacMantissa4 = its high byte, TextPointer = the plus
;;   sign, decimal = clear
;; Errors: STRING TOO LONG for a combined length above 255, TYPE MISMATCH for a non-string second operand,
;;   or an error from evaluation or allocation
;; Also: CAT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Concatenate = $D515

.endscope

.scope Strings continued
.scope Concatenate

;; Allocates the combined string and copies the two strings into it.
;; Also: SIZEOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LengthOk = $D535

.endscope
.endscope

.scope Strings continued

;; Copies the characters described by <StringPointer> to <NewString>, from the last character to the first.
;; In: StringPointer = descriptor address, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, X = source low byte, Y = 0
;; See: <Strings::CopyFrom>, <Strings::CopyBytes>
;; Also: MOVINS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyString = $D552

;; Copies A bytes from X:Y to <NewString> and advances the destination pointer.
;; In: A = length, X = source low byte, Y = source high byte, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, Y = 0
;; Keeps: X
;; See: <Strings::CopyBytes>
;; Also: MOVSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFrom = $D560

;; Copies A bytes from <Pointer1> to <NewString> and advances the destination pointer.
;;
;; Bytes are copied in descending offset order, including across page boundaries. If the ranges overlap,
;; the destination must not start below the source. A zero length reads and writes no characters.
;; In: A = length, Pointer1 = source address, NewString = destination, decimal = clear
;; Out: A = destination low byte after the copy, Y = 0, NewString = destination after the copy
;; Keeps: X
;; Also: MOVDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyBytes = $D564

.endscope

.scope Strings continued
.scope CopyBytes

;; Copies one byte downward.
;; Also: MOVLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $D568

;; Loops while bytes remain.
;; Also: QMOVE (M6502)
CheckMore = $D56D

;; Adds the length to <NewString>.
;; Also: MVDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $D571

;; Returns.
;; Also: MVSTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D57A

.endscope
.endscope

.scope Strings continued

;; Checks the <Fac> type, then releases its descriptor if it is the latest temporary.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; See: <Strings::ReleaseFac>, <Strings::ReleaseDescriptor>
;; Also: FRESTR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReleaseFacString = $D57B

;; Releases the <Fac> string without checking its type.
;; In: FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte, decimal = clear
;; Out: A = length, X = character address low byte, Y = character address high byte, Pointer1 = character address
;; See: <Strings::ReleaseDescriptor>
;; Also: FREFAC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseFac = $D57E

;; Releases a descriptor if it is the latest temporary and returns its characters' address and length.
;;
;; Only the latest temporary is removed. With unlinked strings, its character space is reclaimed only if it begins
;; at <StringsBottom>. With linked strings, the platform's link helper finds the link of an eligible nonempty heap
;; string, and this routine marks it as garbage; a string at <StringsBottom> also returns its two link bytes.
;; Literals and other ineligible strings are not marked. The character bytes themselves are left in place.
;; In: A = descriptor low byte, Y = descriptor high byte, decimal = clear
;; Out: A = length, X = character address low byte, Y = character address high byte, Pointer1 = character address
;; See: <Strings::ReleaseTemporary>
;; Also: FRETMP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseDescriptor = $D582

.endscope

.scope Strings continued
.scope ReleaseDescriptor

;; Pulls the length back into A.
;; Also: FREPLA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreLength = $D5AD

;; Stores the address in <Pointer1> and returns.
;; Also: FRETRT (M6502, HV1, HV1R, HV2, BV20, BC64)
StoreAddress = $D5AE

.endscope
.endscope

.scope Strings continued

;; Removes the descriptor A:Y from the temporary stack only if it is the latest entry.
;;
;; On a match, <NextTemporary> becomes the descriptor's low byte and the low byte of <LastTemporary> is reduced
;; by `DESCRIPTOR_SIZE`, without changing its high byte. The zero flag reports the match.
;; In: A = descriptor low byte, Y = descriptor high byte, decimal = clear
;; Out: zero = set if the descriptor matched <LastTemporary>, Y = 0 on a match
;; Keeps: X
;; Entry:
;;   Done = returns; where `linkedRelease` is 1 (BASIC 4), <Strings::ReleaseDescriptor> branches here
;; Also: FRETMS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseTemporary = $D5B3

.endscope

.scope Strings continued
.scope ReleaseTemporary

;; Returns; where `linkedRelease` is 1 (BASIC 4), <Strings::ReleaseDescriptor> branches here.
;; Also: FRERTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D5C3

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Chr>
;; Also: CHRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Chr = $D5C4

.endscope

.scope Functions continued

;; Returns `CHR$(n)`, a one-byte string containing the value of n.
;;
;; It discards the function dispatcher's return, so that <CallFunction> does not check for a number.
;; Errors: ILLEGAL QUANTITY if the argument cannot be converted to a byte
;; Also: CHR (M6502)
Chr = $D5C4

.endscope

.scope Functions continued
.scope Chr

;; Jumps to <Strings::PushTemporary>.
;; Also: RLZRET (M6502)
ToPushTemporary = $D5D5

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Left>
;; Also: LEFTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Left = $D5D8

.endscope

.scope Functions continued

;; Returns the leftmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: LEFT (M6502)
Left = $D5D8

;; Shared by `LEFT$`, `RIGHT$` and `MID$`: allocates the slice, releases the source and copies from its start
;; offset, then pushes the result as a temporary.
;; In: A = the start offset, X = the count, carry = clear to use them, set to take the whole string from offset
;;   0, DescriptorPointer = the source descriptor, Y = 0
;; Entry:
;;   CountInX = takes the count from X; <Mid> branches here
;;   CountInA = pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here
;; Also: RLEFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Slice = $D5DE

.endscope

.scope Functions continued
.scope Slice

;; Pushes the start offset.
;; Also: RLEFT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStart = $D5E4

;; Takes the count from X; <Mid> branches here.
;; Also: RLEFT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInX = $D5E5

;; Pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here.
;; Also: RLEFT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInA = $D5E6

;; Copies the characters and pushes the result.
;; Also: PULMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Copy = $D5FD

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Right>
;; Also: RIGHTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Right = $D604

.endscope

.scope Functions continued

;; Returns the rightmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: RIGHT (M6502)
Right = $D604

.endscope

.scope Commodore continued

;; Inherit: <Functions::Mid>
;; Also: MIDD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mid = $D60F

.endscope

.scope Functions continued

;; Returns `MID$(string, start [, length])`, with a one-based start and an optional length.
;;
;; A start beyond the end produces an empty string; a length extending past the end is shortened.
;;
;; Errors: ILLEGAL QUANTITY for a zero start
;; Also: MID (M6502)
Mid = $D60F

.endscope

.scope Functions continued
.scope Mid

;; Gets the descriptor and start with <Functions::SliceArguments>.
;; Also: MID2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveLength = $D620

.endscope
.endscope

.scope Functions continued

;; Checks the closing parenthesis and retrieves the stacked string descriptor and byte argument.
;;
;; The dispatcher's return address is discarded. Where `indirectReturn` is 1 (BASIC 1), the return increments
;; only the saved low byte, so its continuation wraps within the same page when that byte was $FF; the stack
;; return (`indirectReturn` = 0) carries normally.
;; The stack holds the preamble return, dispatcher return, byte argument, and descriptor low and high bytes.
;; The stack return sets zero from the argument; the indirect return sets it from the incremented return byte.
;; Out: A = byte argument, X = byte argument, Y = 0, DescriptorPointer = descriptor address
;; Errors: ILLEGAL QUANTITY for a zero byte argument where `rejectZeroSlices` is 1
;; Also: PREAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SliceArguments = $D637

;; Returns the length of a string in <Fac>.
;;
;; Where `sharedLenJump` is 1 (BASIC 1), <Asc> jumps to this routine's `ToFloat`, the jump to <ReturnByte>.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Len = $D654

;; Checks and releases a string, returning its length and character address for string functions.
;; Out: A = length, Y = length, zero = set for an empty string, X = 0, Pointer1 = character address,
;;   ValueType = numeric
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseArgument = $D65A

;; Returns the first character's byte value in <Fac>.
;; Errors: TYPE MISMATCH if <Fac> is not a string, ILLEGAL QUANTITY for an empty string
;; Also: ASC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Asc = $D663

;; Jumps to <IllegalQuantityError>, shared by the string functions, <ConvertToByte> and the memory statements.
;; Also: GOFUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantityError = $D670

.endscope


;; Advances past the current character and reads a byte-valued numeric expression.
;; Also: GTBYTC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipAndEvaluateByte = $D673

;; Reads a byte-valued numeric expression.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it, TextPointer = terminating
;;   character
;; Errors: TYPE MISMATCH for a string, ILLEGAL QUANTITY if the value is outside the byte range
;; Also: GETBYT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateByte = $D676

;; Converts <Fac> to a nonnegative byte and refreshes the current text character.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it
;; Errors: ILLEGAL QUANTITY if the value is outside the byte range
;; Also: CONINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertToByte = $D679

.scope ConvertToByte

;; Jumps to <GetCurrentCharacter>.
;; Also: CHRGO2 (M6502)
ToGetCurrentCharacter = $D682

.endscope

.scope Functions continued

;; Converts the numeric prefix of a string to <Fac>; an empty string yields zero.
;;
;; The byte immediately after the counted characters must be writable. It is saved and replaced with zero for
;; <Float::ReadNumber>; on success, that byte and the caller's <TextPointer> are restored. An error from
;; <Float::ReadNumber> bypasses restoration.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: VAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Val = $D685

.endscope

.scope Functions continued
.scope Val

;; Saves the byte after the string, writes a terminator and parses the number.
;; Also: VAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEnd = $D6A5

.endscope
.endscope


;; Sets <TextPointer> from <SecondStringPointer>.
;;
;; After <Strings::FromTextUntil> that moves past the scanned text; after <Functions::Val> it restores the caller's
;; position.
;; Also: ST2TXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTextPointer = $D6BB

.scope SetTextPointer

;; Returns.
;; Also: VALRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D6C3

.endscope


;; Reads an address expression followed by a comma and a byte expression.
;;
;; The address is placed in <PokeAddress> before the byte is evaluated. A nested <Functions::Peek> can change it
;; when that entry is configured not to preserve <PokeAddress>.
;; Out: X = byte value, TextPointer = terminating character
;; See: <EvaluateNumber>, <ConvertToAddress>, <ReadCommaAndByte>
;; Also: GETNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAddressAndByte = $D6C4

;; Requires a comma and reads the following byte expression.
;;
;; Out: X = byte value, TextPointer = terminating character
;; See: <CheckComma>, <EvaluateByte>
;; Also: COMBYT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCommaAndByte = $D6CA

;; Converts <Fac> to a 16-bit address in <PokeAddress>.
;;
;; An exponent of $91 or more is rejected. When the sign check is selected, a set sign bit in <FacSign> is also
;; rejected; otherwise negative values are rounded down by <Float::ToLongInteger> and their low 16 bits wrap as an
;; address.
;; Out: PokeAddress = address, A = high byte, Y = low byte
;; Errors: ILLEGAL QUANTITY for an exponent or sign rejected by this configuration
;; Also: GETADR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ConvertToAddress = $D6D0

.scope Functions continued

;; Returns the byte at the address in <Fac> as a floating-point number.
;;
;; Configurations either restore the previous <PokeAddress> or leave the read address there. With the optional ROM
;; guard, addresses whose high byte is at least the high byte of `ROMLOC` and less than that of `LASTWR` return
;; zero without reading memory; the page containing `LASTWR` itself remains readable.
;; Errors: ILLEGAL QUANTITY if <ConvertToAddress> rejects the address
;; Also: PEEK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Peek = $D6E6

.endscope

.scope Functions continued
.scope Peek

;; Reads the byte at <PokeAddress> into A and Y.
;; Also: GETCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fetch = $D6F3

;; Restores <PokeAddress> where selected, then jumps to <ReturnByte>; the ROM guard branches here with Y = 0.
;; Also: DOSGFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReturnByte = $D6F6

.endscope
.endscope

.scope Statements continued

;; Stores the byte from a POKE statement at its specified address.
;;
;; The byte expression may call <Functions::Peek>; its address-preservation configuration determines whether that
;; nested call leaves the original destination in <PokeAddress>.
;; See: <ReadAddressAndByte>
;; Also: POKE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poke = $D6F9

;; Waits until ((memory at the address XOR mask2) AND mask1) is nonzero.
;;
;; The optional second mask normally defaults to zero. The omitted-mask branch may instead enter a separately
;; placed extension; the ordinary path stores the mask at <WaitXorMask> and polls with <WaitAndMask>.
;; Entry:
;;   StoreMask = Stores X as <WaitXorMask>; the hidden-message extension (BASIC 2's, and BASIC 1's when
;;     `WAIT_EASTER_EGG` is 1) continues here
;;   Done = returns; <Float::AlignAndAdd> branches here as its own return
;; See: <ReadAddressAndByte>, <ReadCommaAndByte>, <Statements::Wait::StoreMask>
;; Also: FNWAIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Wait = $D702

.endscope

.scope Statements continued
.scope Wait

;; Stores X as <WaitXorMask>; the hidden-message extension (BASIC 2's, and BASIC 1's when `WAIT_EASTER_EGG` is
;; 1) continues here.
;; Also: STORDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreMask = $D711

;; The polling loop.
;; Also: WAITER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poll = $D715

;; Returns; <Float::AlignAndAdd> branches here as its own return.
;; Also: ZERRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D71D

.endscope
.endscope

.scope Float continued

;; Adds one half to <Fac>.
;; See: <Float::AddPacked>, <Float::Half>
;; Also: FADDH (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddHalf = $D71E

;; Subtracts <Fac> from a packed number, leaving the result in <Fac>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Also: FSUB (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromPacked = $D725

;; Subtracts <Fac> from the unpacked argument accumulator.
;; Also: FSUBT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromArg = $D728

;; Shifts the smaller operand right through <Float::ShiftRight> (eight bits or more), then joins
;; <Float::AlignAndAdd::Combine>.
;; Also: FADD5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftAndAdd = $D737

;; Adds a packed number to <Fac>, leaving the result in <Fac>.
;;
;; The smaller mantissa is shifted to align exponents; equal signs add and opposite signs subtract. The result
;; is normalized, with low shifted bits retained in <FacExtension>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::LoadArg>, <Float::Normalize>
;; Also: FADD (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPacked = $D73C

;; Adds the unpacked argument accumulator to <Fac>, with zero set from <FacExponent> and <ResultSign> already set.
;; Also: FADDT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddArg = $D73F

;; Aligns and adds <Fac> and the argument accumulator using A as the exponent of the second operand.
;;
;; <Float::MultiplyByTen> uses this entry after setting up the operands and their common sign.
;; Entry:
;;   Combine = Tests <ResultSign>: equal signs go to <Float::AddMantissas>, opposite signs subtract
;; Also: FADDC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AlignAndAdd = $D74C

.endscope

.scope Float continued
.scope AlignAndAdd

;; <ArgExponent> is smaller than <FacExponent>: clears <FacExtension>, so the argument mantissa's shifted-out
;; bits, returned in A, are its only low bits.
;; Also: FADDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSmaller = $D768

;; A shift of 8 to 135 bits goes to <Float::ShiftAndAdd>; any other shifts the operand at X bit by bit through
;; <Float::ShiftRight::ShiftLow>, because `bmi` tests bit 7 of A - $F9, which wraps for the larger counts.
;; Also: FADD1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Align = $D76C

;; Adds or subtracts aligned mantissas according to <ResultSign>.
;; Also: FADD4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Combine = $D778

;; Picks Y as the operand that was not shifted, so the shifted one (X) is subtracted from it.
;; Also: FADD3 (M6502)
OppositeSigns = $D77C

;; Subtracts the operand at X from the one at Y, guard bytes first, into <Fac>'s mantissa; falls into
;; <Float::NormalizeSigned>.
;; Also: SUBIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $D784

.endscope
.endscope

.scope Float continued

;; Normalizes <Fac>, negating its mantissa and sign first if carry is clear.
;; In: carry = clear to negate <Fac> before normalization
;; See: <Float::Normalize>, <Float::Complement>
;; Also: FADFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeSigned = $D7A7

;; Normalizes <Fac> after addition, multiplication or division.
;;
;; Whole zero bytes are shifted first, then individual bits. An exponent underflow produces zero. A carry out of
;; addition is handled where <Float::AddMantissas> joins at <Float::NormalizeBits::CheckCarry>.
;; See: <Float::SetZero>, <Float::ShiftInCarry>
;; Also: NORMAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Normalize = $D7AC

.endscope

.scope Float continued
.scope Normalize

;; While the top mantissa byte is zero, moves each byte up one and counts 8 in A; four zero bytes fall into
;; <Float::SetZero>.
;; Also: NORM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftBytes = $D7B0

.endscope
.endscope

.scope Float continued

;; Sets the <Fac> exponent and sign to zero; its mantissa need not be cleared.
;; Also: ZEROFC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetZero = $D7CC

;; Stores A in the exponent and sign.
;; Also: ZEROF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponentAndSign = $D7CE

;; Stores A in the sign only.
;; Also: ZEROML (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetSign = $D7D0

;; Equal signs: adds the argument accumulator's mantissa and the saved guard byte to <Fac>'s, then goes to
;; <Float::NormalizeBits::CheckCarry>.
;; Also: FADD2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddMantissas = $D7D3

;; The bit loop: adds 1 to the shift count and shifts <Fac> (and <FacExtension>) left one bit.
;; Entry:
;;   Test = Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;;     <Float::SetZero>
;;   CheckCarry = A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns
;; Also: NORM2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeBits = $D7F2

.endscope

.scope Float continued
.scope NormalizeBits

;; Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;; <Float::SetZero>.
;; Also: NORM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $D7FE

;; A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns.
;; Also: SQUEEZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckCarry = $D80B

.endscope
.endscope

.scope Float continued

;; Shifts <Fac> right after a mantissa carry and increments its exponent.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Entry:
;;   Done = The shared rts
;; Also: RNDSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftInCarry = $D80D

.endscope

.scope Float continued
.scope ShiftInCarry

;; The shared rts.
;; Also: RNDRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D81B

.endscope
.endscope

.scope Float continued

;; Complements the <Fac> sign and negates its mantissa and rounding byte.
;; Also: NEGFAC (M6502, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Complement = $D81C

;; Negates only the mantissa and rounding byte.
;; Also: NEGFCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComplementMantissa = $D822

;; Increments the <Fac> mantissa, propagating a carry from its low byte.
;; Entry:
;;   Done = The shared rts
;; See: <Float::Round>
;; Also: INCFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IncrementMantissa = $D844

.endscope

.scope Float continued
.scope IncrementMantissa

;; The shared rts.
;; Also: INCFRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D852

.endscope
.endscope

.scope Float continued

;; Reports the floating-point overflow error through <ReportError>.
;; Also: OVERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OverflowError = $D853

;; Shifts the multiplication result right by a byte, then continues through <Float::ShiftRight>.
;;
;; With A = 0 and carry set, <Float::ShiftRight> returns after the byte; with carry clear it shifts one bit more.
;; <Float::MultiplyByte>'s zero path passes on whatever carry it was given: set after a nonzero multiplier byte,
;; clear after a zero one. So a second zero byte in a row shifts <Result1> through <Result4> nine bits, halving
;; the partial product so far; the bit shift leaves <FacExtension> alone.
;; In: A = 0
;; Also: MULSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftProductByte = $D858

;; Moves the four bytes at X+1..X+4 down a byte, the low one into <FacExtension>, filling the top from
;; <ShiftFill>; falls into <Float::ShiftRight>.
;; Also: SHFTR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRightByte = $D85A

;; Shifts the four bytes at X+1 through X+4 right by the negative count in A.
;;
;; Whole-byte shifts fill from <ShiftFill>; bit shifts preserve the high byte's sign and shift low bits into A.
;; In: X = byte before the high byte, A = negative shift count, carry = clear
;; Out: A = shifted-out low bits, carry = clear
;; Entry:
;;   ShiftLow = rotates the lower three bytes and A with the carry supplied by the caller
;; Also: SHIFTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRight = $D86E

.endscope

.scope Float continued
.scope ShiftRight

;; Copies the top byte's bit 7 into carry so the rotate keeps the sign.
;; Also: SHFTR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $D87B

;; Rotates the top byte right twice, the first to place the copied sign bit, the second to shift.
;; Also: SHFTR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftHigh = $D881

;; Rotates the lower three bytes and A with the carry supplied by the caller.
;; Also: ROLSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftLow = $D885

;; Counts one bit up toward zero and loops while bits remain.
;; Also: SHFTR7 (M6502)
Count = $D88C

;; Clears carry and returns.
;; Also: SHFTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D88F

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant 1.
;; Also: FONE (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
One = $D891

;; Logarithm polynomial: degree 3, followed by four packed coefficients.
;; Also: LOGCN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogPolynomial = $D896

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfHalf>
;; Also: SQR05 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfHalf = $D8AB

.endscope

.scope Float continued

;; Packed approximation to the square root of one half.
;; Also: SQRHLF (M6502)
SquareRootOfHalf = $D8AB

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfTwo>
;; Also: SQR20 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfTwo = $D8B0

.endscope

.scope Float continued

;; Packed approximation to the square root of two.
;; Also: SQRTWO (M6502)
SquareRootOfTwo = $D8B0

;; Packed floating-point constant minus one half.
;; Also: NEGHLF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinusHalf = $D8B5

;; Packed approximation to the natural logarithm of two.
;; Also: LOG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogOfTwo = $D8BA

.endscope

.scope Functions continued

;; Computes the natural logarithm of <Fac>.
;;
;; It reduces <Fac> to a fractional range, evaluates a polynomial, adds the binary exponent, and multiplies by
;; ln(2).
;; Errors: illegal argument = jumps to <IllegalQuantityError> for zero or a negative argument
;; See: <Float::LogPolynomial>, <Float::EvaluateOddPolynomial>
;; Also: LOG (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Log = $D8BF

.endscope

.scope Functions continued
.scope Log

;; Jumps on to the ILLEGAL QUANTITY error for zero or a negative argument.
;; Also: LOGERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $D8C6

;; Saves the unbiased exponent and sets <Fac>'s exponent to $80.
;; Also: LOG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $D8C9

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Log::MultiplyByLogOfTwo>
;; Also: MULLN2 (M6502, CBM4S79, HV4, HV4R)
MultiplyByLogOfTwo = $D8F9

.endscope

.scope Functions continued
.scope Log continued

;; Selects ln(2) and falls through to <Float::MultiplyPacked>.
MultiplyByLogOfTwo = $D8F9

.endscope
.endscope

.scope Float continued

;; Multiplies <Fac> by a packed number and leaves the product in <Fac>.
;;
;; Each multiplier byte is shifted through the result, adding the argument accumulator when a multiplier bit is set.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::CombineExponents>, <Float::NormalizeResult>
;; Also: FMULT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyPacked = $D8FD

;; Multiplies the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FMULTT (M6502, ASTIL, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
MultiplyArg = $D900

;; Accumulates one byte of the multiplier, shifting the partial product right.
;; In: A = multiplier byte
;; Entry:
;;   NonZero = skips the zero test, for a byte that is never zero
;;   Done = The shared rts
;; Also: MLTPLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByte = $D92B

.endscope

.scope Float continued
.scope MultiplyByte

;; Shifts the first multiplier bit into carry and sets bit 7 as a marker, which ends the loop when it shifts
;; out.
;; Also: MLTPL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonZero = $D930

;; Carry set: adds the argument accumulator's mantissa to <Result1> through <Result4>.
;; Also: MLTPL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $D933

;; Rotates <Result1> through <Result4> and <FacExtension> right; loops until only the marker bit has gone.
;; Also: MLTPL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $D94F

;; The shared rts.
;; Also: MULTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D95D

.endscope
.endscope

.scope Float continued

;; Unpacks a five-byte memory operand into the argument accumulator and sets the relative sign in <ResultSign>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Out: A = exponent of <Fac>, zero = set when <Fac> is zero
;; See: <Float::LoadFac>
;; Also: CONUPK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadArg = $D95E

;; Combines the exponents and signs for multiplication or division.
;;
;; A zero operand or a combined exponent below the range discards the caller's return address and returns zero
;; from the arithmetic operation. A sum that rebiases to exactly zero stores a zero exponent, clears the sign and
;; returns to the caller. Overflow goes to <Float::OverflowError>.
;; Also: MULDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CombineExponents = $D989

;; Uses the exponent already in A.
;; Also: MLDEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddExponent = $D98B

.endscope

.scope Float continued
.scope AddExponent

;; No carry from the add: a sum under $80 underflows; otherwise rebiases and stores the exponent, clearing the
;; sign when it is zero.
;; Also: TRYOFF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoCarry = $D996

.endscope
.endscope

.scope Float continued

;; Handles an exceptional exponent in <Functions::Exp>, choosing overflow or zero from the sign of <Fac>.
;; Also: MLDVEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentOutOfRange = $D9A6

;; Drops the caller's return address and sets <Fac> to zero, so the caller's caller gets zero.
;; Also: ZEREMV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Underflow = $D9AC

;; Jumps on to <Float::OverflowError>.
;; Also: GOOVER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOverflowError = $D9B1

;; Multiplies <Fac> by ten, using an addition and exponent adjustments.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Also: MUL10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByTen = $D9B4

;; Adds the argument accumulator, scaled by A as its exponent, to <Fac> through <Float::AlignAndAdd> with
;; <ResultSign> cleared, then doubles the sum (exponent + 1); overflow is an error. From <Float::MultiplyByTen>,
;; A is the copy's exponent plus 2, so the sum is five times <Fac> and the result ten times.
;; In: A = the exponent to give the argument accumulator's mantissa
;; Entry:
;;   Done = The shared rts
;; Also: FINML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddScaledArgAndDouble = $D9BF

.endscope

.scope Float continued
.scope AddScaledArgAndDouble

;; The shared rts.
;; Also: MUL10R (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D9CA

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::Ten>
;; Also: TENC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Ten = $D9CB

.endscope

.scope Float continued

;; Packed floating-point constant ten.
;; Also: TENZC (M6502)
Ten = $D9CB

;; Divides <Fac> by ten.
;; See: <Float::DivideArgByPacked>, <Float::Ten>
;; Also: DIV10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideByTen = $D9D0

;; Divides the unpacked argument accumulator by the packed number at Y:A.
;; In: A = low byte of divisor address, Y = high byte of divisor address, X = relative sign
;; Also: FDIVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArgByPacked = $D9D9

;; Divides a packed number by <Fac> and leaves the quotient in <Fac>.
;;
;; The divisor is rounded, then repeated comparisons and subtractions build the quotient a bit at a time.
;; In: A = low byte of packed dividend address, Y = high byte of packed dividend address
;; Errors: divide by zero = jumps to <ReportError>, overflow = jumps to <Float::OverflowError>
;; Also: FDIV (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DividePacked = $D9E1

;; Divides the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FDIVT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArg = $D9E4

.endscope

.scope Float continued
.scope DivideArg

;; Builds quotient bits by comparing and subtracting the divisor from the argument accumulator.
;; Also: DIVIDE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $D9FB

;; Rotates the comparison's carry into the quotient byte; each full byte is stored in <Result1> through
;; <Result4>. After the fourth it goes on to <Float::DivideArg::LastBits>, and the partial fifth to
;; <Float::DivideArg::Finish>.
;; Also: SAVQUO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveBit = $DA11

;; Restores the comparison's flags: subtracts when the argument accumulator is at least <Fac>.
;; Also: QSHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSubtract = $DA1E

;; Shifts the argument accumulator left one bit. A carry out gives quotient bit 1 and a clear top bit gives 0,
;; both without comparing; otherwise it compares again.
;; Also: SHFARG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftDividend = $DA21

;; Subtracts <Fac>'s mantissa from the argument accumulator's, then shifts.
;; Also: DIVSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $DA2F

;; After four quotient bytes, sets A to $40 to collect two more bits.
;; Also: LD100 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastBits = $DA4C

;; Moves the two extra bits to the top of <FacExtension> and normalizes the quotient (<Float::NormalizeResult>).
;; Also: DIVNRM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $DA50

;; Reports division by zero through <ReportError>.
;; Also: DV0ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivisionByZero = $DA5C

.endscope
.endscope

.scope Float continued

;; Moves the four-byte arithmetic result to <Fac> and normalizes it.
;; See: <Float::Normalize>
;; Also: MOVFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeResult = $DA61

;; Unpacks a five-byte memory value into <Fac> and clears <FacExtension>.
;; In: A = low byte of packed value address, Y = high byte of packed value address
;; Out: A = exponent of <Fac>, zero = set when the exponent is zero
;; Also: MOVFM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFac = $DA74

;; Rounds and packs <Fac> into the temporary at <FloatTemporary2>.
;; See: <Float::StoreFac>
;; Also: MOV2F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary2 = $DA99

;; Rounds and packs <Fac> into the temporary at <FloatTemporary1>.
;; See: <Float::StoreFac>
;; Also: MOV1F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary1 = $DA9C

.endscope

.scope Float continued
.scope StoreFacInTemporary1

;; Sets Y = 0 and branches to <Float::StoreFac>: stores <Fac> at the page-zero address in X.
;; Also: MOVML (M6502, ASTIL)
InPageZero = $DA9E

.endscope
.endscope

.scope Float continued

;; Rounds and packs <Fac> into the variable addressed by <AssignedVariable>.
;; See: <Float::StoreFac>
;; Also: MOVVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInVariable = $DAA2

;; Rounds and packs <Fac> into five bytes at Y:X.
;; In: X = low byte of destination address, Y = high byte of destination address
;; Out: Y = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVMF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFac = $DAA6

;; Copies the unpacked argument accumulator to <Fac>, clearing <FacExtension>.
;; Also: MOVFA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFac = $DACE

;; Uses A as the <Fac> sign instead of <ArgSign>.
;; Also: MOVFA1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFacWithSign = $DAD0

.endscope

.scope Float continued
.scope CopyArgToFacWithSign

;; Copies one byte, from the top down.
;; Also: MOVFAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $DAD4

.endscope
.endscope

.scope Float continued

;; Rounds <Fac> and copies it into the argument accumulator.
;; Out: A = exponent of <Fac>, X = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVAF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArg = $DADE

;; Copies <Fac>, sign included, without first rounding it, and clears <FacExtension>.
;; Out: A = exponent of <Fac>, X = 0
;; Entry:
;;   Done = The shared rts
;; Also: MOVEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArgUnrounded = $DAE1

.endscope

.scope Float continued
.scope CopyFacToArgUnrounded

;; Copies one byte, from the top down.
;; Also: MOVAFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $DAE3

;; The shared rts.
;; Also: MOVRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DAEC

.endscope
.endscope

.scope Float continued

;; Rounds the <Fac> mantissa upward when bit 7 of <FacExtension> is set.
;;
;; A carry out of the mantissa shifts it right and increments the exponent. A zero exponent needs no rounding;
;; otherwise <FacExtension> is shifted left, its bit 7 out.
;; Entry:
;;   Increment = <Float::IncrementMantissa>; a mantissa that wrapped to zero goes to <Float::ShiftInCarry>
;; See: <Float::IncrementMantissa>, <Float::ShiftInCarry>
;; Also: ROUND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Round = $DAED

.endscope

.scope Float continued
.scope Round

;; <Float::IncrementMantissa>; a mantissa that wrapped to zero goes to <Float::ShiftInCarry>.
;; Also: INCRND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Increment = $DAF5

.endscope
.endscope

.scope Float continued

;; Returns the sign of <Fac> as -1, 0 or 1 in A.
;; Out: A = $FF for negative, 0 for zero or 1 for positive
;; Entry:
;;   FromSignByte = Takes the sign from <FacSign> without testing the exponent
;;   FromBit7 = Returns $FF if bit 7 of A is set, else 1
;; Also: SIGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetSign = $DAFD

.endscope

.scope Float continued
.scope GetSign

;; Takes the sign from <FacSign> without testing the exponent.
;; Also: FCSIGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromSignByte = $DB01

;; Returns $FF if bit 7 of A is set, else 1.
;; Also: FCOMPS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromBit7 = $DB03

;; The shared rts.
;; Also: SIGNRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DB0A

.endscope
.endscope

.scope Functions continued

;; Replaces <Fac> with its sign as a floating-point number.
;; See: <Float::GetSign>, <Float::ConvertSignedByte>
;; Also: SGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sgn = $DB0B

.endscope

.scope Float continued

;; Converts the signed byte in A to floating point in <Fac>.
;; In: A = signed byte
;; See: <Float::ConvertSignedWord>
;; Also: FLOAT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedByte = $DB0E

;; Converts the signed 16-bit integer in <FacMantissa1> and <FacMantissa2> to floating point.
;;
;; The lower two mantissa bytes are cleared and the signed value is normalized using X as the initial exponent.
;; In: FacMantissa1 = high byte of integer, FacMantissa2 = low byte of integer, X = initial biased exponent
;; Also: FLOATS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedWord = $DB16

;; Takes the sign complement in carry.
;; Also: FLOATC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertWord = $DB1B

;; Uses A for the sign and rounding byte.
;; Also: FLOATB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertMantissa = $DB21

.endscope

.scope Functions continued

;; Makes <Fac> nonnegative by clearing the high bit of its sign byte.
;; Also: ABS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Abs = $DB2A

.endscope

.scope Float continued

;; Compares <Fac> to a packed number and returns an ordering byte in A.
;;
;; After the exponent and upper mantissa bytes match, it subtracts <FacMantissa4> and bit 7 of <FacExtension> from
;; the packed low byte. The zero result is tested without checking the borrow: if the packed low byte is $00,
;; <FacMantissa4> is $FF and bit 7 of <FacExtension> is set, this last subtraction wraps to zero and the routine
;; reports equality.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Out: A = normally 1 if <Fac> is greater, 0 if equal, $FF if less
;; Also: FCOMP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $DB2D

;; As <Float::Compare>, with the low byte of the packed operand's address already in <Pointer2> and its high byte
;; in Y.
;; Also: FCOMPN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAtPointer2 = $DB2F

.endscope

.scope Float continued
.scope CompareAtPointer2

;; Signs agree: compares exponents, then mantissa bytes, the last against <FacMantissa4> and <FacExtension>'s
;; bit 7.
;; Also: FOUTCP (M6502)
SameSign = $DB3F

;; Turns the carry of the unequal byte and <FacSign> into the order: inverts <FacSign> when the operand's
;; magnitude is the larger, so a positive <Fac> is the lesser.
;; Also: FCOMPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unequal = $DB64

;; Jumps on to <Float::GetSign::FromBit7>.
;; Also: FCOMPD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSignFromBit7 = $DB6A

.endscope
.endscope

.scope Float continued

;; Aligns <Fac>'s mantissa to a four-byte integer in <FacMantissa1> through <FacMantissa4>.
;;
;; A negative value first has its mantissa and guard byte negated by <Float::ComplementMantissa>; the subsequent
;; right shifts use sign extension, with <ShiftFill> supplying whole-byte fill. The exponent and sign are not
;; converted into an integer representation. <Functions::Int> uses this intermediate integer to construct the
;; floating-point greatest integer. Magnitudes outside the signed four-byte range are not checked.
;; Entry:
;;   Done = The shared rts
;; See: <Functions::Int>, <Float::ShiftRight>
;; Also: QINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToLongInteger = $DB6D

.endscope

.scope Float continued
.scope ToLongInteger

;; A long shift goes through <Float::ShiftRight>, then clears <ShiftFill> with the zero it returns in Y.
;; Also: QISHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $DB81

;; The shared rts.
;; Also: QINTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DB8C

;; Fewer than eight bits: shifts the top byte right one place, filling bit 7 from <FacSign> (sign extension),
;; then rotates the displaced bit through the lower bytes with <Float::ShiftRight::ShiftLow>.
;; Also: QINT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShortShift = $DB8D

.endscope
.endscope

.scope Functions continued

;; Replaces <Fac> with the greatest integer not greater than <Fac>.
;;
;; For exponents below $A0, <Float::ToLongInteger> aligns the signed integer and this routine normalizes it back to
;; floating point; the integer's low byte is also saved in <SmallInteger>. Values with an exponent at least $A0
;; already have no fractional bits at <Fac> precision.
;; See: <Float::ToLongInteger>
;; Also: INT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Int = $DB9E

.endscope

.scope Float continued

;; Clears the <Fac> mantissa and Y when the exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: CLRFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearMantissa = $DBBB

.endscope

.scope Float continued
.scope ClearMantissa

;; The shared rts.
;; Also: INTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DBC4

.endscope
.endscope

.scope Float continued

;; Reads a decimal number from BASIC text into <Fac>.
;;
;; Digits are accumulated by multiplying by ten and adding; <DigitCount> counts fractional digits and
;; <DecimalExponent> holds the decimal exponent. An optional exponent accepts either the plus and minus characters
;; or BASIC's sign tokens. The final scale is applied by <Float::MultiplyByTen> or <Float::DivideByTen>, then the
;; original sign is applied.
;; In: A = first character, TextPointer = address of first character, carry = clear if it is a digit
;; Entry:
;;   NextExponentCharacter = Reads the next exponent character
;; See: <GetNextCharacter>, <Float::AddSignedByte>
;; Also: FIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadNumber = $DBC5

.endscope

.scope Float continued
.scope ReadNumber

;; Zeroes the eleven work bytes from <DigitCount> up without touching carry.
;; Also: FINZLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $DBC9

;; Skips a leading plus sign.
;; Also: QPLUS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPlus = $DBD8

;; Reads the next character (<GetNextCharacter>).
;; Also: FINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $DBDC

;; A digit (carry clear) goes to <Float::ReadNumber::Digit>.
;; Also: FINDGQ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestDigit = $DBDF

;; Tests for '.' and 'E'; after E reads the exponent's sign, as a character or a sign token.
;; Also: FIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $DBE1

;; Sets <ExponentSign>'s bit 7 for a minus sign after E.
;; Also: FINEC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NegativeExponent = $DC00

;; Reads the next exponent character.
;; Also: FINEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextExponentCharacter = $DC02

;; A digit goes to <Float::AccumulateExponentDigit>.
;; Also: FNEDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestExponentDigit = $DC05

;; Negates <DecimalExponent> if <ExponentSign> is set, then scales.
;; Also: FINEC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentDone = $DC07

;; Rotates carry into <DecimalPointSeen>; a second point (bit 6 then set) ends the number.
;; Also: FINDP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPoint = $DC13

;; Loads <DecimalExponent> to scale.
;; Also: FINE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndOfNumber = $DC19

;; Subtracts the digits counted after the point from <DecimalExponent> and picks the scaling loop.
;; Also: FINE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdjustExponent = $DC1B

;; <Float::DivideByTen> until <DecimalExponent> is zero.
;; Also: FINDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideLoop = $DC24

;; <Float::MultiplyByTen> until <DecimalExponent> is zero.
;; Also: FINMUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyLoop = $DC2D

;; Negates the result if <InputSign> is negative.
;; Also: FINQNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplySign = $DC34

;; Jumps on to <Float::Negate>.
;; Also: NEGXQS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNegate = $DC39

;; Counts a digit after the point, then multiplies <Fac> by ten.
;; Also: FINDIG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $DC3C

;; <Float::MultiplyByTen>, then adds the digit's value (<Float::AddSignedByte>).
;; Also: FINDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddDigit = $DC43

.endscope
.endscope

.scope Float continued

;; Adds the signed byte in A to <Fac>, converting it to floating point first.
;; In: A = signed byte
;; Also: FINLOG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSignedByte = $DC50

;; Accumulates a decimal exponent digit into <DecimalExponent>.
;;
;; With the later limit, a further digit after an accumulated exponent of ten or more signals overflow when
;; positive and makes it 100 when negative. With the earlier limit, a further digit after twelve or more signals
;; overflow when positive; when negative, the arithmetic uses eleven for the first term but still adds the old
;; <DecimalExponent>. The resulting exponent is (88 + twice the old exponent + the next digit), modulo 256.
;; Also: FINEDG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AccumulateExponentDigit = $DC63

.endscope

.scope Float continued
.scope AccumulateExponentDigit

;; Negative exponent over the limit: earlier build continues with 11, later build stores 100.
;; Also: MLEXMI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClampNegative = $DC70

;; Computes (4 * A + <DecimalExponent>) * 2 + the digit at <TextPointer>: ten times <DecimalExponent> plus the
;; digit, except on the earlier build's clamp path, where A is 11.
;; Also: MLEX10 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TimesTen = $DC72

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::LowerOutputLimit>
;; Also: N0999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LowerOutputLimit = $DC85

.endscope

.scope Float continued

;; Packed lower scaling threshold, 99,999,999.90625.
;; Also: NZ0999 (M6502)
LowerOutputLimit = $DC85

.endscope

.scope Commodore continued

;; Inherit: <Float::UpperOutputLimit>
;; Also: N9999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UpperOutputLimit = $DC8A

.endscope

.scope Float continued

;; Packed upper scaling threshold, selected by the macro's preciseUpper parameter.
;; Also: NZ9999 (M6502)
UpperOutputLimit = $DC8A

.endscope

.scope Commodore continued

;; Inherit: <Float::Billion>
;; Also: NMIL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Billion = $DC8F

.endscope

.scope Float continued

;; Packed floating-point constant one billion, used to scale small output values.
;; Also: NZMIL (M6502)
Billion = $DC8F

;; Prints the line-number prefix and the current line number.
;; See: <Float::PrintDecimalAX>, <LineNumberPrefix>
;; Also: INPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintInLineNumber = $DC94

;; Prints the unsigned line number in A:X.
;; In: A = high byte of line number, X = low byte of line number
;; See: <Float::FormatFac>, <Float::FormatFacAtOffset>, <PrintText>
;; Also: LINPRT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PrintDecimalAX = $DC9F

;; Prints <Fac> as a decimal number through <Float::FormatFac> and <PrintText>; where the build passes `keepY` (the
;; VIC-20 and the 64), through <Float::FormatFacAtOffset> with the caller's Y instead of <Float::FormatFac>.
;; Entry:
;;   ToPrintString = Jumps on to <PrintText>, printing the string at Y:A
PrintFac = $DCA9

.endscope

.scope Float continued
.scope PrintFac

;; Prints the string addressed by Y:A through <PrintText>.
;; Also: STROU2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPrintString = $DCAC

.endscope
.endscope

.scope Float continued

;; Formats <Fac> as a zero-terminated decimal string in <NumberBuffer>.
;;
;; It scales the magnitude between the thresholds, rounds by adding one half, and converts the integer with
;; <Float::PowersOfTen>. It suppresses trailing fractional zeroes and emits a signed, two-digit E exponent when
;; needed. <Fac> is changed. The positive sign is either a space or omitted, according to the variant.
;; <Float::FormatFacAtOffset> also serves `STR$`: with Y = 0 its string begins one byte earlier at
;; <NumberBufferPrefix>.
;; Out: A = low byte of <NumberBuffer>, Y = high byte of <NumberBuffer>
;; Also: FOUT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FormatFac = $DCAF

;; Uses the caller's Y to select the initial output position.
;; Entry:
;;   ExtractDigits = With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits; the PET's TI$
;;     conversion enters here with Y at a time divisor
;; Also: FOUTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FormatFacAtOffset = $DCB1

.endscope

.scope Float continued
.scope FormatFacAtOffset

;; Stores the sign character, a space or a minus.
;; Also: FOUT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSign = $DCB9

;; <Fac> below 1: multiplies by <Float::Billion> and starts the decimal scale at -9.
;; Also: FOUT37 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleUpSmall = $DCD2

;; Stores the starting decimal scale in <DigitCount>.
;; Also: FOUT7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetScale = $DCDB

;; Compares with <Float::UpperOutputLimit>: equal goes straight to <Float::FormatFacAtOffset::ConvertInteger>,
;; larger divides.
;; Also: FOUT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckUpper = $DCDD

;; Compares with <Float::LowerOutputLimit>: larger rounds.
;; Also: FOUT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckLower = $DCE8

;; <Float::MultiplyByTen> and lowers the scale.
;; Also: FOUT38 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUp = $DCF3

;; <Float::DivideByTen> and raises the scale.
;; Also: FOUT9 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideDown = $DCFA

;; Adds 1/2 (<Float::AddHalf>) to round.
;; Also: FOUT5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RoundHalf = $DD01

;; <Float::ToLongInteger>, then decides between fixed point and an E exponent from the scale.
;; Also: BIGGES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertInteger = $DD04

;; Sets carry for the subtraction that follows: branched to when the decimal scale is below -10 (the value,
;; rounded to nine digits, is below .01), or fallen into with A = 2, which makes the printed exponent zero
;; (fixed point). A large value goes on to <Float::FormatFacAtOffset::SetExponent> with carry already set.
;; Also: FOUTPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UseExponent = $DD19

;; Stores the printed exponent in <DecimalExponent> (0 means fixed point) and the digits before the point.
;; Also: FOUT6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponent = $DD1A

;; No digits before the point: writes '.' and, if needed, '0'.
;; Also: FOUT39 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LeadingPoint = $DD25

;; Saves the buffer position.
;; Also: FOUT16 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePosition = $DD36

;; Starts at the first power of ten.
;; Also: FOUT8 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FirstPower = $DD38

;; With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits. The PET's TI$ conversion
;; enters here with Y at a time divisor.
;; Also: FOUTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtractDigits = $DD3A

;; Extracts one decimal digit by repeated addition of an alternating signed power of ten.
;; Also: FOUT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPower = $DD3C

;; A carry with a negative power: keep adding.
;; Also: FOUT41 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Carried = $DD60

;; Turns the count into the digit (complemented for a positive power).
;; Also: FOUT40 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitFound = $DD62

;; Makes the count a digit character, stores it and writes '.' when the digits before the point are done.
;; Also: FOUTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDigit = $DD69

;; Saves the buffer position and reloads the table offset.
;; Also: STXBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePointer = $DD84

;; Flips X's bit 7 for the next power's sign; loops until the table (or the TI$ divisors) ends.
;; Also: FOUTCM (M6502)
NextPower = $DD88

;; Reloads the buffer position.
;; Also: FOULDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitsDone = $DD96

;; Removes trailing fractional zeroes and an unnecessary decimal point before emitting any exponent.
;; Also: FOUT11 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TrimZeros = $DD98

;; Writes no exponent for fixed point; otherwise picks its sign.
;; Also: FOUT12 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exponent = $DDA5

;; Writes 'E' and the exponent's sign.
;; Also: FOUT14 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreExponentSign = $DDB5

;; Counts the exponent's tens, then writes its two digits and the terminator.
;; Also: FOUT15 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentTens = $DDC1

;; <Fac> is zero: writes '0'.
;; Also: FOUT19 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreZero = $DDD6

;; Writes the zero terminator.
;; Also: FOUT17 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Terminate = $DDD9

;; Returns Y:A = <NumberBuffer>.
;; Also: FOUT20 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnBuffer = $DDDE

;; The rts.
;; Also: FPWRRT (M6502)
Return = $DDE2

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant one half.
;; Also: FHALF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Half = $DDE3

;; Nine signed, big-endian powers of ten, alternating from -100,000,000 to -1.
;;
;; Repeated addition of these values extracts the nine output digits.
;; Also: FOUTBL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTen = $DDE8

;; End of the decimal powers in <Float::PowersOfTen>.
;; Also: FDCEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTenEnd = $DE0C

;; End of the time-conversion divisors following <Float::PowersOfTenEnd>.
;; Also: TIMEND (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
TimeDivisorsEnd = $DE24

.endscope

.scope Functions continued

;; Takes the square root of <Fac> by raising it to one half.
;; Errors: <Functions::Log> reports an illegal quantity for a negative argument
;; Also: SQR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sqr = $DE24

.endscope

.scope Float continued

;; Raises the argument accumulator to the power in <Fac> and returns the result in <Fac>.
;;
;; Any base to the zero power is one, and zero to any other power is zero. A negative base is accepted only for an
;; integer exponent; the parity of that exponent determines the sign. Otherwise the result is exp(exponent *
;; log(base)).
;; In: zero = set when the exponent is zero
;; Errors: illegal quantity for a negative base with a noninteger exponent
;; Also: FPWRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RaiseArg = $DE2E

.endscope

.scope Float continued
.scope RaiseArg

;; Saves the power in <FloatTemporary3>; for a negative base checks the power is whole and takes its parity.
;; Also: FPWRT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonzeroBase = $DE37

;; Copies the argument accumulator to <Fac>, taking its sign from A: positive for a negative base's whole power,
;; so the parity negates the result, and negative for a fractional power, which <Functions::Log> rejects.
;; Then EXP(power * LOG(base)), negated for an
;; odd power.
;; Also: FPWR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TakeLog = $DE51

.endscope
.endscope

.scope Float continued

;; Negates <Fac> unless its exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: NEGOP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negate = $DE67

.endscope

.scope Float continued
.scope Negate

;; Returns without changing the result.
;; Also: NEGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DE71

.endscope
.endscope

.scope Float continued

;; The five-byte floating-point constant log base 2 of e.
;; Also: LOGEB2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogBase2OfE = $DE72

;; <Functions::Exp>'s polynomial: degree 7, followed by eight five-byte coefficients in evaluation order.
;; Also: EXPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentialPolynomial = $DE77

.endscope

.scope Functions continued

;; Computes e raised to <Fac>, returning the result in <Fac>.
;;
;; It multiplies by log2(e), keeps the integer part for scaling and evaluates <Float::ExponentialPolynomial> on the
;; reduced argument. A sufficiently negative argument underflows to zero.
;; Errors: floating-point overflow when the result is too large
;; Also: EXP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exp = $DEA0

.endscope

.scope Functions continued
.scope Exp continued

;; Saves the rounding byte, copies <Fac> to the argument accumulator; exponent $88 or more is out of range.
;; Also: STOLD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRange = $DEB0

;; <Float::ExponentOutOfRange>: the `ERROR_OVERFLOW` error for a large positive argument, zero for a large
;; negative one.
;; Also: GOMLDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OutOfRange = $DEBB

;; Takes the integer part (<Functions::Int>) for the power of two and keeps the fraction.
;; Also: EXP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $DEBE

;; Exchanges <Fac> and the argument accumulator byte by byte.
;; Also: SWAPLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapLoop = $DECE

.endscope
.endscope

.scope Float continued

;; Evaluates X * P(X squared) for X in <Fac>.
;; In: A = low byte of coefficient table, Y = high byte of coefficient table
;; Out: Fac = polynomial result
;; See: <Float::EvaluatePolynomial>
;; Also: POLYX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateOddPolynomial = $DEF3

;; Evaluates a polynomial at <Fac> using Horner's method.
;;
;; The table starts with the degree (the number of coefficients minus one), followed by five-byte coefficients
;; from highest power to constant.
;; In: A = low byte of table, Y = high byte of table
;; Out: Fac = polynomial result
;; Also: POLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluatePolynomial = $DF09

;; Uses the table already saved in <PolynomialPointer>.
;; Entry:
;;   Done = The shared rts
;; Also: POLY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateStoredPolynomial = $DF0D

.endscope

.scope Float continued
.scope EvaluateStoredPolynomial

;; Stores the first coefficient's address.
;; Also: POLY3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetPointer = $DF1C

;; Multiplies by the coefficient at Y:A on the first pass, and by x (<FloatTemporary2>) on later ones, and steps
;; to the next coefficient.
;; Also: POLY2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTerm = $DF20

;; Adds the coefficient; loops <PolynomialDegree> times.
;; Also: POLY4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddTerm = $DF2D

;; Returns the current floating-point result.
;; Also: RANDRT (M6502)
Done = $DF3C

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::RandomMultiplier>
;; Also: RMULC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomMultiplier = $DF3D

.endscope

.scope Float continued

;; Multiplier for <Functions::Rnd>, stored as four bytes followed by the first byte of <Float::RandomAddend>.
;;
;; The five-byte operands intentionally overlap; <Float::RandomAddend>'s fifth byte is the opcode at <Functions::Rnd>.
;; Also: RMULZC (M6502)
RandomMultiplier = $DF3D

.endscope

.scope Commodore continued

;; Inherit: <Float::RandomAddend>
;; Also: RADDC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomAddend = $DF41

.endscope

.scope Float continued

;; Addend for <Functions::Rnd>: four bytes followed by the first instruction byte at <Functions::Rnd>.
;; Also: RADDZC (M6502)
RandomAddend = $DF41

.endscope

.scope Functions continued

;; Implements RND using the sign of <Fac>.
;;
;; A negative argument starts a sequence from that argument. A positive argument advances the saved value using
;; <Float::RandomMultiplier> and <Float::RandomAddend>. Zero returns the last value in <RandomValue> unless the
;; timer variant reads hardware timers: the PET's at fixed addresses or, in mode 2 (the VIC-20 and the 64), four
;; bytes at offsets 4, 5, 8 and 9 from the address the kernal's `KernalIoBase` returns: the VIC-20's first VIA's
;; timers 1 and 2, or the 64's CIA 1's timer A and time-of-day tenths and seconds. For a nonzero argument the high
;; and low mantissa bytes are exchanged (and, in the timer variants, the middle two); a zero argument's timer bytes
;; are loaded already permuted and skip the exchange. The exponent is shifted into the mantissa during
;; normalization, and the positive result is saved in <RandomValue>.
;; Out: Fac = pseudorandom value
;; Entry:
;;   ToStoreFac = Jumps on to <Float::StoreFac>
;; Also: RND (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Rnd = $DF45

.endscope

.scope Functions continued
.scope Rnd

;; Loads <RandomValue>. Without timers, a zero argument returns it unchanged through
;; <Float::EvaluateStoredPolynomial::Done>; otherwise it is multiplied by <Float::RandomMultiplier> and
;; <Float::RandomAddend> is added.
;; Also: QSETNR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $DF63

;; Swaps the top and bottom mantissa bytes (and the middle two, timer build).
;; Also: RND1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scramble = $DF78

;; Normalizes and saves the current mantissa.
;; Also: STRNEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeAndSave = $DF88

;; Stores <Fac> in the floating-point variable addressed by X and Y via <Float::StoreFac>.
;; Also: GMOVMF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToStoreFac = $DF9B

.endscope
.endscope

.scope Functions continued

;; Computes cosine of <Fac> in radians by adding pi/2 and falling into <Functions::Sin>.
;; Also: COS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cos = $DF9E

;; Computes sine of <Fac> in radians.
;;
;; Division by 2*pi removes whole turns; quadrant identities reduce the remaining fraction for
;; <Float::SinePolynomial>. <TangentSign> records a quadrant change for <Functions::Tan>.
;; Entry:
;;   Reflect = Negates <Fac> (<Float::Negate>)
;; Also: SIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sin = $DFA5

.endscope

.scope Functions continued
.scope Sin

;; Negates <Fac> (<Float::Negate>).
;; Also: SIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reflect = $DFD7

;; Adds Quarter; restores a negative quadrant's sign.
;; Also: SIN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddQuarter = $DFDA

;; Points Y:A at <Float::SinePolynomial>.
;; Also: SIN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $DFE7

;; Evaluates the odd polynomial addressed by A and Y via <Float::EvaluateOddPolynomial>.
;; Also: GPOLYX (M6502)
ToEvaluateOddPolynomial = $DFEB

.endscope
.endscope

.scope Functions continued

;; Computes tangent of <Fac> in radians as sine divided by cosine.
;;
;; The sine is saved; the cosine is computed from the magnitude of the reduced argument <Functions::Sin> leaves in
;; <FloatTemporary1>, which replaces the input stored there first, and the quadrant sign.
;; Also: TAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Tan = $DFEE

.endscope

.scope Commodore continued

;; Inherit: <Functions::Tan::ToDividePacked>
;; Also: GFDIV (M6502)
ToDividePacked = $E013

.endscope

.scope Functions continued
.scope Tan

;; Divides the sine by the cosine through <Float::DividePacked>.
ToDividePacked = $E013

;; Continues the cosine calculation using the quadrant sign in A from <Functions::Tan>.
;; Also: COSC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cosine = $E016

.endscope
.endscope

.scope Float continued

;; Five-byte floating-point pi/2.
;; Also: PI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HalfPi = $E01A

;; Five-byte floating-point 2*pi.
;; Also: TWOPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TwoPi = $E01F

;; Five-byte floating-point one quarter.
;; Also: FR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Quarter = $E024

;; <Functions::Sin>'s odd-polynomial table: degree 5 for P and six five-byte coefficients for X * P(X squared).
;; Also: SINCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SinePolynomial = $E029

.endscope

.scope Functions continued

;; Computes arctangent of <Fac> in radians.
;;
;; It reduces the magnitude to at most one using atan(x) = pi/2 - atan(1/x), evaluates
;; <Float::ArctangentPolynomial>, then restores the original sign.
;; Also: ATN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Atn = $E048

.endscope

.scope Functions continued
.scope Atn

;; Pushes the exponent; a magnitude of 1 or more takes the reciprocal (One / <Fac>).
;; Also: ATN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Positive = $E050

;; Evaluates <Float::ArctangentPolynomial> and subtracts from <Float::HalfPi> if the reciprocal was taken.
;; Also: ATN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $E05E

;; Negates for a negative argument.
;; Also: ATN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreSign = $E071

;; The rts.
;; Also: ATN4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E077

.endscope
.endscope

.scope Float continued

;; <Functions::Atn>'s odd-polynomial table: degree 11 for P and twelve five-byte coefficients for X * P(X squared).
;; Also: ATNCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArctangentPolynomial = $E078

.endscope


;; Template for the character-fetch code copied to <GetNextCharacter> in page zero.
;;
;; The copy increments <TextPointer>, whose two bytes are the operand at <CharacterReaderTemplate::GetCurrent>, and
;; skips spaces. Five seed bytes follow the code, but startup copies only the first four to <RandomValue>. BASIC 1
;; stores $59 by default as the fifth byte; AppleSoft and the later PET BASICs store $58.
;;
;; Commodore's BASIC 4 source and Martin Hoffmann-Vetter's reconstructions spell the labels CHZGOT and CHZRTS
;; their own way; the PET builds take those spellings as Commodore's historical names, in
;; Commodore.HistoricalNames.asm.
;; In: decimal = clear
;; Out: A = the non-space character, carry = clear for a digit and set otherwise, zero = set for a null or colon
;; Keeps: X, Y
;; Also: INITAT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderTemplate = $E0B5

.scope CharacterReaderTemplate

;; Fetches the current character without first advancing the pointer; a space there is skipped, which does.
;; Also: CHZGOT (M6502)
GetCurrent = $E0BB

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::GetCurrent>
;; Also: CHDGOT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderGetCurrent = $E0BB

.endscope

.scope CharacterReaderTemplate continued

;; Returns; a colon or anything above it branches here. The seed bytes follow.
;; Also: CHZRTS (M6502)
Done = $E0CC

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::Done>
;; Also: CHDRTS (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderDone = $E0CC

.endscope


;; Cold-starts BASIC: sets the stack and the `USR` vector, copies the character reader, clears the workspace, finds
;; the top of memory, prints the sign-on and the free bytes, and enters <ReadyForCommand>.
;;
;; Where `markDirect` is 1 (BASIC 1), it marks the line number as direct. The memory probe that
;; `CommodoreMemoryProbe` emits next establishes BASIC's limit, and `CommodoreStartProgram` ends the routine.
;; Also: INIT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ColdStart = $E0D2

.scope ColdStart

;; Copies the character reader and the random seed to page zero.
;; Also: MOVCHG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacterReader = $E0E7

;; Steps to the next address, stopping at the screen's $8000.
;; Also: LOOPMM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
ProbeMemory = $E116

;; Writes and checks the probe byte and its shift; a mismatch ends the probe.
;; Also: LOOPM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
TestByte = $E122

;; Takes the failing address as the top of memory.
;; Also: USEDEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
FoundMemoryTop = $E131

;; Sets <MemoryTop> and <StringsBottom> from A and Y.
;; Also: USEDEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMemoryTop = $E135

;; Puts the zero before the first line and advances <ProgramStart> past it; nothing branches here, and the label is
;; kept for its old name.
;; Also: TTYW (M6502)
StartProgram = $E13D

;; Checks room for the program from <ProgramStart>.
;; Also: QROOM (M6502), INIT20 (HV1, HV1R)
CheckRoom = $E150

.endscope


;; The free-memory count's suffix, `BYTES FREE`. BASIC 2 and 4 end it with a carriage return; BASIC 1 goes on, in
;; the same string, with the cursor home, its sign-on and three cursor-downs.
;; Also: WORDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BytesFreeMessage = $E174

;; BASIC 1's sign-on, which goes on from <BytesFreeMessage> in the same string.
;; Also: FREMES (HV1, HV1R)
SignOnMessage = $E17F

;; Stops the program, as `END` does, after a blank terminal INPUT line, without printing `BREAK`.
;; Also: INPSTP (UNKN), PATCH1 (HV1, HV1R), BUFFU1 (HV4R)
StopEmptyInput = $E19B

;; Sends a string variable named `T` in the reserved variables' area back to <LoadVariableValue> as `TI$`.
;;
;; <LoadVariableValue> jumps here, so this routine's `rts` returns from the whole variable evaluation: an ordinary
;; string variable keeps the descriptor address <LoadVariableValue> left in <FacMantissa3> and <FacMantissa4>.
;; In: A = the name's first character, Y = its second, FacMantissa4 = the value's address (high byte), negative for
;;   a reserved variable
;; Also: TISTR (UNKN), PATCH2 (HV1, HV1R)
CheckClockString = $E19F

.scope CheckClockString

;; Not `TI$`: returns from the variable evaluation.
;; Also: TISTR2 (UNKN)
NotClock = $E1AA

.endscope


;; Sends a numeric variable on: an ordinary one to <LoadVariableValue::LoadFloat>, a reserved one named `T` to
;; <LoadVariableValue::MatchClockNumber> and any other to <LoadVariableValue::MatchStatus>.
;; In: A = the name's first character, Y = its second, FacMantissa4 = the value's address (high byte), negative for
;;   a reserved variable
;; Also: TINUM (UNKN), PATCH3 (HV1, HV1R)
RouteNumericVariable = $E1AB

.scope RouteNumericVariable

;; A reserved variable: `T` is the clock, anything else goes to the status test.
;; Also: TINUM2 (UNKN)
Reserved = $E1B2

;; Jumps on to <LoadVariableValue::MatchClockNumber>.
;; Also: TINUM3 (UNKN)
ToClockNumber = $E1B9

.endscope


;; `GET`'s string: stores A as the string's delimiter and advances X to the character, then goes on to
;; <ResumeGetString>, which does not return here.
;; In: A = the delimiter (0, so the string is the one character), X = <TextPointer>'s low byte, one before the
;;   character
;; Also: GETSTR (UNKN), PATCH4 (HV1, HV1R)
BeginGetString = $E1BC

;; Gives the line an input error reports: <DataLine> for `READ`, or a direct line for `GET`.
;; In: negative = set for `READ` (from <InputMode>)
;; Out: A = <DataLine>'s low byte and Y = its high byte for `READ`; Y = $FF for `GET`
;; Also: GETDTL (UNKN), PATCH5 (HV1, HV1R)
GetDataLine = $E1C2

.scope GetDataLine

;; `GET`: Y = $FF, the high byte of a direct line.
;; Also: GETDT1 (UNKN)
NotRead = $E1C9

.endscope


;; Advances BASIC's <TerminalPosition> for output to the screen only; when it wraps to zero, it restarts from the
;; editor's <EditorCursorColumn>.
;; In: zero = set when the output goes to the screen
;; Also: INCTRM (UNKN), PATCH6 (HV1, HV1R)
AdvanceTerminalPosition = $E1CC

.scope AdvanceTerminalPosition

;; Increments the column; a wrap to zero reloads it from <EditorCursorColumn> and increments again.
;; Also: INCTR1 (UNKN)
Increment = $E1CE

;; Returns.
;; Also: INCTR2 (UNKN)
Done = $E1D8

.endscope


;; Finishes <BeginGetString>: points <TextPointer> at the character, drops the return address of the `jsr` to
;; <BeginGetString>, and goes on to <AssignVariableList::StringAtCursor> with A = Y, its ending delimiter.
;; In: X = the character's offset, Y = the ending delimiter (on `GET`'s path, the input cursor's high byte, which
;;   for BASIC 1's page-zero buffer is 0)
;; Also: GETST1 (UNKN), PATCH7 (HV1, HV1R)
ResumeGetString = $E1D9

;; The address after BASIC 1's last patch in the editor ROM's spill (the array patch at $E7F3 comes later);
;; <Functions::Peek>'s ROM guard protects the pages from the ROM's start to the one before its page.
;; Also: LASTWR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, K4S79, HVK4)
InterpreterEnd = $E1E1

;; Gives the size of an array's header, for the string collector's walk through the arrays: two bytes for each
;; dimension, plus five.
;;
;; The shift's carry, the dimension count's bit 7, is added in, as the code it replaces did.
;; In: A = the dimension count
;; Out: A = the header's size, Y = 0
;; Keeps: X
;; Also: ARYINC (UNKN)
ArrayHeaderSize = $E7F3

;; Execute BASIC's OPEN.
;; Also: CQOPEN (M6502), COPEN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalOpen = $FFC0

;; Execute BASIC's CLOSE.
;; Also: CQCLOS (M6502), CCLOS (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalClose = $FFC3

;; Select a logical channel for input.
;; Also: CQOIN (M6502), COIN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalSelectInput = $FFC6

;; Select a logical channel for output.
;; Also: CQOOUT (M6502), COOUT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalSelectOutput = $FFC9

;; Restore the default input and output channels.
;; Also: CQCCHN (M6502), CCCHN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), CLSCHN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20,
;;   BC64)
KernalResetChannels = $FFCC

;; Read a character from the current input.
;;
;; BASIC 4's source and reconstructions (CBM4S79, HV4, HV4R) also call it `INCHR`, which in BASIC 1 and 2 is BASIC's
;; own label for another routine; the lineage rule would give the name to those builds too, so it stays in prose.
;; Also: CQINCH (M6502), CINCH (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalCharacterIn = $FFCF

;; Write a character to the current output.
;; Also: OUTCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalCharacterOut = $FFD2

;; Execute BASIC's LOAD.
;; Also: CQLOAD (M6502), CLOAD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalLoad = $FFD5

;; Execute BASIC's SAVE.
;; Also: CQSAVE (M6502), CSAVE (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalSave = $FFD8

;; Execute BASIC's VERIFY.
;; Also: CQVERF (M6502), CVERF (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalVerify = $FFDB

;; Execute BASIC's SYS.
;; Also: CQSYS (M6502), CSYS (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalSys = $FFDE

;; Test the `STOP` key.
;; Also: ISCNTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStop = $FFE1

;; Get one character for BASIC's `GET`.
;; Also: CZGETL (M6502), CGETL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetCharacter = $FFE4

;; Close all open channels.
;; Also: CQCALL (M6502), CCALL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KernalCloseAll = $FFE7

