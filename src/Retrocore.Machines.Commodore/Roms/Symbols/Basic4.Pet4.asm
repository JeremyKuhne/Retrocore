; rom: $B000-$DFFF sha256=71bb94523f666fc10a2da1b15790620d07ef0ed9696a37922cbea28d8f468025
; data: $B000-$B321
; data: $B86D-$B86D
; data: $B893-$B893
; data: $BB40-$BB40
; data: $BB43-$BB43
; data: $BC08-$BC08
; data: $BCF7-$BD18
; data: $BD88-$BD88
; data: $BDA2-$BDA2
; data: $BEA0-$BEA4
; data: $BEF1-$BEF1
; data: $BEF4-$BEF4
; data: $BF0C-$BF0C
; data: $BF41-$BF8B
; data: $C088-$C088
; data: $C2D9-$C2DC
; data: $C372-$C372
; data: $C4D6-$C4D6
; data: $CAF2-$CB1F
; data: $CBF9-$CBF9
; data: $CC2F-$CC33
; data: $CCFF-$CCFF
; data: $CEE9-$CF77
; data: $D0C7-$D107
; data: $D156-$D183
; data: $D221-$D228
; data: $D2FE-$D32B
; data: $D35C-$D398
; data: $D3B1-$D3B5
; data: $D44B-$D471
; data: $D533-$D533
; data: $D544-$D578
; data: $D838-$D872
; data: $DE9D-$DE9D
; data: $DEA4-$DFFF
;; The names of the PET's BASIC 4, revised, $B000-$DFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; 1 defines BASIC's six RAM vectors at $0300 and sends errors, the command loop, tokenizing and statements through
;; them; a root passes the listing and operand vectors to `ListTokens` and `OperandEvaluation` itself.
BASIC_RAM_VECTORS = 0

;; 1 places the three-byte clock at $0200 rather than in page zero.
CLOCK_IN_PAGE2 = 0

;; 1 reserves two vectors after the `USR` jump, to the float-to-integer and integer-to-float routines.
CONVERSION_VECTORS = 0

;; 1 reads the cursor's column through the kernal's `KernalPlot`, keeping `TAB`'s copy in a byte of BASIC's own.
CURSOR_COLUMN_FROM_PLOT = 0

;; 1 includes BASIC 1's five unused bytes in the long error table.
ERROR_PADDING5 = 0

;; 1 allows the stack to reach the top of page one instead of $01FB.
FULL_STACK_TOP = 0

;; 1 relinks a program that `LOAD` read while a program ran in `LOAD` itself, where the VIC-20's jumps to a patch at
;; the end of BASIC (the 64's).
INLINE_LOAD_RELINK = 0

;; Omit the later interpreter's line-width storage.
LINE_WIDTH_STORAGE = 0

;; 1 reserves BASIC's own cursor position and names the early editor column.
LOCAL_TERMINAL_POSITION = 0

;; 1 reserves the `NULL` count byte; BASIC 1 has the code but no `NULL` token.
;; Also: NULCMD (M6502)
NULL_COMMAND = 0

;; 1 numbers the errors from 1, the kernal's first, and finds each message through a table of addresses.
NUMBERED_ERRORS = 0

;; 1 selects the output channel for `PRINT#` and `CMD` through a patch that keeps A when there is no error (the 64's
;; BASIC in its kernal chips 901227-02 and -03).
PRINT_CHANNEL_PATCH = 0

;; 1 goes to READY through `ErrorVector`, with X = $80, at start-up, at the warm start, at the end of a program and
;; after `LIST`, so that a program's handler there sees READY too, and the vector's default sends errors on and an X
;; with bit 7 set to READY (the 64's).
READY_THROUGH_ERROR_VECTOR = 0

;; 1 makes RND(0) read from $9044 instead of the VIA at $E844.
RND_TIMER_9044 = 0

;; 1 has `VERIFY`'s mismatch branch to `LOAD`'s jump to the error, where the VIC-20's has a jump of its own (the 64's).
SHARED_LOAD_ERROR_JUMP = 0

;; 1 starts the " ERROR" after an error's name with a space, for the 64's 40 columns, where the VIC-20's starts it with
;; a carriage return; numbered errors only.
SPACED_ERROR_SUFFIX = 0

;; 1 makes the stack check reserve 19 levels instead of 23.
STACK_RESERVE_19 = 0

;; 1 for the VIC-20's and the 64's kernal: its jump table, status and clock, its errors returned with carry set, and
;; BASIC's own `LOAD`, `SAVE`, `VERIFY`, `OPEN`, `CLOSE` and `SYS` over it.
STANDARD_KERNAL = 0

;; 1 places the I/O status byte at $020C rather than in page zero.
STATUS_IN_PAGE2 = 0

;; 1 places terminal storage before general scratch, including a page-zero buffer.
TERMINAL_FIRST = 0

;; 1 puts the `USR` jump at $0310, after `SYS`'s registers, rather than at $00 (the 64's, whose 6510 has its port at
;; $00 and $01); page zero's workspace starts at $03 either way.
USR_JUMP_IN_PAGE_THREE = 0

;; 1 shares the variable-list pointer with the input line number.
VARIABLE_LIST_IN_LINE_NUMBER = 0

;; Reserve the disk-status string descriptor.
DISK_STATUS_STRING = 1

;; Include the disk-command vectors.
EXTENDED_DISK_VECTORS = 1

;; 1 reserves the Control-O output-suppression flag where the disk-status string does not replace it.
OUTPUT_SUPPRESSION_FLAG = 1

;; time-output selection in MsBasic.FloatOutput.asm, not a full clock switch
TIME = 1

;; Input buffer page: 0 for page zero or 2 for page two.
;; Also: BUFPAG (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_PAGE = 2

;; Microsoft build target: 3 selects Commodore I/O.
REALIO = 3

;; A unit (device) number was given, after `U` or `ON U`.
PARSED_UNIT = 8

;; Width of a print zone.
;; Also: CLMWID (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZONE_WIDTH = 10

;; The carriage return, which ends a line on every channel.
;; Also: CR (K4S79, HVK4)
CARRIAGE_RETURN = 13

;; Offset of "SYNTAX" in <ErrorMessages>.
;; Also: ERRSN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ERROR_SYNTAX = 16

;; The bit of <IoStatus> that reports a load or verify error.
;; Also: SPERR (K4S79, HVK4)
STATUS_LOAD_ERROR = 16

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
INPUT_BUFFER_LENGTH = 81

;; Channel 15, the drive's command and error channel.
COMMAND_CHANNEL = 111

;; A filename began with `@`, asking the drive to replace the file.
PARSED_REPLACE = 128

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
ERROR_STRING_TOO_LONG = 176

;; The high byte of a garbage string's link, which marks it as garbage; a live string's link holds its descriptor's
;; address, which on the PET is never in page $FF.
GARBAGE_MARK = 255

;; The PET's token for pi, a character of its own.
;; Also: PI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TOKEN_PI = 255

;; Upper stack limit.
;; Also: STKEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
STACK_END = 507

;; Start of the BASIC 4 ROM.
;; Also: ROMLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ROM_ORIGIN = 45056

;; Three-byte writable jump used by `USR`.
;; Also: USRPOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UserVector = $00

;; Delimiter character after the `USR` jump and any conversion vectors.
;; Also: CHARAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Delimiter = $03

;; One-byte integer result, sharing <Delimiter>.
;; Also: INTEGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SmallInteger = $03

;; Second delimiter character.
;; Also: ENDCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndDelimiter = $04

;; General counter.
;; Also: COUNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Counter = $05

;; Array-dimensioning flag: set while `DIM` is defining arrays.
;; Also: DIMFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), KIMY (M6502)
Dimensioning = $06

;; Value type: zero for numeric, $FF for string.
;; Also: VALTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueType = $07

;; Integer-variable type flag.
;; Also: INTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IntegerType = $08

;; Garbage-collection flag sharing <TokenizeState>.
;; Also: GARBFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectionState = $09

;; Tokenizer flag suppressing reserved words in `DATA`, shared with <CollectionState>.
;; Also: DORES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizeState = $09

;; Suppresses subscripted-variable recognition.
;; Also: SUBFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubscriptMode = $0A

;; Distinguishes `INPUT` from `READ`.
;; Also: INPFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputMode = $0B

;; Relation-operation mask, sharing <TangentSign>.
;; Also: DOMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationMask = $0C

;; Tangent sign scratch, shared with <RelationMask>.
;; Also: TANSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TangentSign = $0C

;; Three-byte DS$ disk-status string descriptor.
;; Also: DSDESC (CBM4S79, K4S79, HV4, HV4R, HVK4)
DiskStatusDescriptor = $0D

;; Current logical channel number, after the flags.
;; Also: CHANNL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), CHANL (K4S79, HVK4)
CurrentChannel = $10

.scope Disk
.scope PositionRecord

;; The record number <Statements::Record> left in <PokeAddress>'s bytes.
RecordNumber = $11

.endscope
.endscope


;; Two-byte input line number, shared with <PokeAddress>.
;; Also: LINNUM (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
LineNumber = $11

;; Two-byte `POKE` and WAIT address scratch, sharing <LineNumber>.
;; Also: POKER (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PokeAddress = $11

;; Page-zero pointer to the next free temporary descriptor.
;; Also: TEMPPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTemporary = $13

;; Two-byte pointer to the last-used temporary descriptor.
;; Also: LASTPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastTemporary = $14

;; Three consecutive three-byte temporary string descriptors.
;; Also: TEMPST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TemporaryDescriptors = $16

;; Two-byte index scratch.
;; Also: INDEX1 (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64), INDEX (M6502, CBM4S79, HV1, HV1R,
;;   HV2, HV4, HV4R, BV20)
Pointer1 = $1F

;; Second two-byte index scratch.
;; Also: INDEX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pointer2 = $21

;; High byte of multiplication or division result scratch.
;; Also: RESHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result1 = $23

;; Second byte of multiplication or division result scratch.
;; Also: RESMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result2 = $24

;; Multiplication addend scratch, sharing <Result3>.
;; Also: ADDEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Addend = $25

;; Third result byte, shared with <Addend>.
;; Also: RESMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result3 = $25

;; Low byte of multiplication or division result scratch.
;; Also: RESLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result4 = $26

;; Two-byte pointer to the first program line, after the result overflow byte.
;; Also: TXTTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ProgramStart = $28

;; Two-byte pointer to simple variables after the program.
;; Also: VARTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
VariablesStart = $2A

;; Two-byte pointer to arrays after the simple variables.
;; Also: ARYTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysStart = $2C

;; Two-byte pointer to the end of variable and array storage.
;; Also: STREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysEnd = $2E

;; Two-byte pointer to the bottom of allocated string space.
;; Also: FRETOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringsBottom = $30

;; Two-byte pointer to a newly allocated string.
;; Also: FRESPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewString = $32

;; Two-byte upper limit of BASIC's string storage.
;; Also: MEMSIZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MemoryTop = $34

;; Current two-byte line number; its high byte is $FF for direct execution.
;; Also: CURLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CurrentLine = $36

;; Two-byte line number saved for `CONT`.
;; Also: OLDLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedLine = $38

;; Two-byte text pointer saved for `CONT`.
;; Also: OLDTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedText = $3A

;; Two-byte line number of the current `DATA` statement.
;; Also: DATLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataLine = $3C

;; Two-byte pointer into `DATA` for `READ`.
;; Also: DATPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataPointer = $3E

;; Two-byte pointer into input for `INPUT` or `READ`.
;; Also: INPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputPointer = $40

;; Two-byte encoded variable name.
;; Also: VARNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableName = $42

;; Power-of-ten table pointer for numeric output, sharing <VariablePointer>.
;; Also: FDECPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowerTablePointer = $44

;; Two-byte pointer to a variable's value, shared with <PowerTablePointer>.
;; Also: VARPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariablePointer = $44

;; Two-byte `FOR` or assignment pointer, also used for the WAIT masks.
;; Also: FORPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignedVariable = $46

;; `LIST`'s saved index into the line it is listing, sharing <AssignedVariable>.
;; Also: LSTPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListOffset = $46

;; WAIT AND mask, sharing the first byte of <AssignedVariable>.
;; Also: ANDMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitAndMask = $46

;; WAIT exclusive-OR mask, sharing the second byte of <AssignedVariable>.
;; Also: EORMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitXorMask = $47

;; Two-byte pointer to the current operator table entry.
;; Also: OPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorPointer = $48

;; Variable-list pointer sharing <OperatorPointer>.
;; Also: VARTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableListPointer = $48

;; Current relational-operator mask.
;; Also: OPMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorMask = $4A

;; Garbage-collection pointer, sharing <FunctionPointer>.
;; Also: GRBPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorPointer = $4B

;; Five-byte floating-point temporary overlapping <FunctionPointer> and <DescriptorPointer>.
;; Also: TEMPF3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary3 = $4B

;; Two-byte function-definition pointer, shared with <CollectorPointer> and <FloatTemporary3>.
;; Also: DEFPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionPointer = $4B

;; The string package: allocating string space and building temporary strings, copying and releasing them, joining
;; them, and collecting the garbage left in string space.
.scope Strings
.scope CollectGarbage

;; The address just past the next string to read, and its link.
Source = $4B

.endscope
.endscope


;; Two-byte pointer to a string descriptor.
;; Also: DSCPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DescriptorPointer = $4D

;; Garbage collector's descriptor-size scratch, after the extra temporary byte.
;; Also: FOUR6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorStep = $50

;; Writable three-byte jump whose operand bytes are <CollectorOffset> and <FunctionJumpHigh>.
;; Also: JMPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJump = $51

;; The string collector's descriptor-offset scratch, sharing the first operand byte of <FunctionJump>.
;; Also: SIZE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorOffset = $52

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
UnshiftedExtension = $53

.endscope


;; The second operand byte of <FunctionJump>, which the floating-point code borrows: while adding, the extension
;; (rounding) byte of the operand that is not shifted, the shifted one's being in <FacExtension>; `EXP` keeps its
;; rounding byte here.
;; Also: OLDOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJumpHigh = $53

;; The handlers of BASIC's functions, each named for its keyword, which the function table dispatches to.
.scope Functions
.scope Exp

;; Where <Functions::Exp> keeps the product's rounding byte while it splits off the integer part. The byte is
;; <FunctionJumpHigh>, which Microsoft's source names OLDOV here too.
RoundingByte = $53

.endscope
.endscope


;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary1 = $54

;; Two-byte array-building pointer, sharing <DestinationEnd>.
;; Also: ARYPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayPointer = $55

;; Two-byte end of the destination block, shared with <ArrayPointer>.
;; Also: HIGHDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationEnd = $55

.scope Strings continued
.scope CollectGarbage continued

;; The byte whose bit 7 is set while a gap is open: once garbage has been skipped, live strings must move.
GapOpen = $55

.endscope
.endscope


;; Two-byte end of the source block.
;; Also: HIGHTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEnd = $57

;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary2 = $59

;; Two-byte transfer scratch, shared with <DigitCount> and <DecimalExponent>.
;; Also: LOWDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationStart = $5A

;; Decimal digit-count scratch, sharing <DestinationStart>.
;; Also: DECCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitCount = $5A

;; Decimal exponent scratch, sharing the second byte of <DestinationStart>.
;; Also: TENEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalExponent = $5B

;; Two-byte garbage-collection pointer, sharing <SourceStart>.
;; Also: GRBTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorTop = $5C

;; Decimal-point flag, sharing the first byte of <SourceStart>.
;; Also: DPTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPointSeen = $5C

;; Two-byte start of the source block, shared with <CollectorTop>.
;; Also: LOWTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceStart = $5C

.scope Strings continued
.scope CollectGarbage continued

;; The address just past where the next string kept goes, and its link.
Destination = $5C

.endscope
.endscope


;; Decimal exponent sign flag, sharing the second byte of <SourceStart>.
;; Also: EXPSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), EPSGN (BV20, BC64)
ExponentSign = $5D

;; Floating-point accumulator, also descriptor scratch <NewDescriptor>.
;; Also: FAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fac = $5E

;; Exponent of <Fac>.
;; Also: FACEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExponent = $5E

;; Temporary string descriptor built in <Fac>.
;; Also: DSCTMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewDescriptor = $5E

;; High mantissa byte of <Fac>.
;; Also: FACHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa1 = $5F

;; Second mantissa byte of <Fac>.
;; Also: FACMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa2 = $60

;; Integer-conversion scratch, sharing <FacMantissa3>.
;; Also: INDICE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayIndex = $61

;; Third mantissa byte of <Fac>, shared with <ArrayIndex>.
;; Also: FACMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa3 = $61

;; Low mantissa byte of <Fac>.
;; Also: FACLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa4 = $62

;; Unpacked sign of <Fac>.
;; Also: FACSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacSign = $63

;; The sign of the number being read: set by a leading minus, tested to negate it at the end. Shared with
;; <PolynomialDegree>.
;; Also: SGNFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputSign = $64

;; Polynomial degree counter, sharing <InputSign>.
;; Also: DEGREE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialDegree = $64

;; The fill byte for whole-byte right shifts: 0, or $FF to extend a sign.
;; Also: BITS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftFill = $65

;; Floating-point argument exponent.
;; Also: ARGEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgExponent = $66

;; High mantissa byte of the floating-point argument.
;; Also: ARGHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa1 = $67

;; Second mantissa byte of the floating-point argument.
;; Also: ARGMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa2 = $68

;; Third mantissa byte of the floating-point argument.
;; Also: ARGMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa3 = $69

;; Low mantissa byte of the floating-point argument.
;; Also: ARGLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa4 = $6A

;; Unpacked sign of the floating-point argument.
;; Also: ARGSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSign = $6B

;; Arithmetic result-sign scratch, shared with <StringPointer>.
;; Also: ARISGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResultSign = $6C

;; Two-byte string or descriptor pointer, sharing <ResultSign> and <FacExtension>.
;; Also: STRNG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), STRNGI (BV20, BC64)
StringPointer = $6C

;; Floating-point accumulator overflow byte.
;; Also: FACOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExtension = $6D

;; Two-byte linear array index, sharing <NumberBufferPointer>.
;; Also: CURTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinearIndex = $6E

;; Two-byte numeric-output pointer, shared with <TokenizePointer>, <SecondStringPointer>, <PolynomialPointer> and
;; <LinearIndex>.
;; Also: FBUFPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPointer = $6E

;; Two-byte polynomial-coefficient pointer, sharing <NumberBufferPointer>.
;; Also: POLYPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialPointer = $6E

;; Two-byte string or descriptor pointer, sharing <NumberBufferPointer>.
;; Also: STRNG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondStringPointer = $6E

;; Two-byte tokenizer buffer pointer, sharing <NumberBufferPointer>.
;; Also: BUFPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizePointer = $6E

;; Character-fetch entry in the code copied to page zero.
;; Also: CHRGET (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetNextCharacter = $70

;; Fetch entry that does not first increment <TextPointer>; it skips spaces.
;; Also: CHRGOT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetCurrentCharacter = $76

;; Two-byte load operand in <GetCurrentCharacter>, the current BASIC text pointer.
;; Also: TXTPTR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
TextPointer = $77

;; Character-classification entry in the copied <GetNextCharacter> code.
;; Also: QNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClassifyCharacter = $7D

;; Return instruction in the copied <GetNextCharacter> code.
;; Also: CHRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderReturn = $87

;; Five-byte packed random-number state.
;; Also: RNDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomValue = $88

;; Three-byte clock in page zero.
;;
;; The kernal listings (K4S79, HVK4) call it `TIME`, a name the builds give a switch.
;; Also: CQTIMR (M6502), CTIMR (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
JiffyClock = $8D

;; The two-byte RAM interrupt vector; the monitor saves it on entry and restores it on `G`.
;; Also: CINV (K4S79, HVK4)
IrqVector = $90

;; I/O status byte in page zero.
;;
;; Also: CQSTAT (M6502), CSTAT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), SATUS (K4S79, HVK4)
IoStatus = $96

;; 0 for `LOAD`, 1 for `VERIFY`; the monitor and `DLOAD` clear it.
;; Also: VERCK (K4S79, HVK4)
LoadVerifyFlag = $9D

;; The number of entries in the kernal's file tables, <LogicalFileTable> and its neighbors.
;; Also: LDTND (K4S79, HVK4)
OpenFileCount = $AE

;; The kernal's current output device.
;; Also: DFLTO (K4S79, HVK4)
DefaultOutputDevice = $B0

;; The kernal's cassette write flag, which `CATALOG` reuses to keep its output file.
;; Also: WSW (K4S79, HVK4)
CatalogOutputFile = $B3

;; The index of the monitor command being run, in <Monitor::CommandKeys>; `L` and `S` test it.
;; Also: SAVX (K4S79, HVK4), T1 (K4S79, HVK4)
MonitorCommandIndex = $B4

;; The monitor's entry letter (`B` or `C`), then the count of bytes a command shows or alters.
;; Also: TMPC (K4S79, HVK4), RCNT (K4S79, HVK4), T2 (K4S79, HVK4)
MonitorCount = $B5

;; The kernal's cassette countdown, which `CATALOG` reuses to keep <DefaultOutputDevice>.
;; Also: CNTDN (K4S79, HVK4)
CatalogOutputDevice = $BA

;; Screen editor's terminal position.
;; Also: TRMPOS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminalPosition = $C6

;; The end address of a kernal save; the monitor's `S` sets it.
;; Also: EAL (K4S79, HVK4)
EndAddress = $C9

;; The high byte of <EndAddress>.
;; Also: EAH (K4S79, HVK4)
EndAddressHigh = $CA

;; The length of the kernal's current filename.
;; Also: FNLEN (K4S79, HVK4)
FilenameLength = $D1

;; The handlers of BASIC's statements and commands, each named for its keyword, which the statement table dispatches
;; to, with the entries they share.
.scope Statements
.scope Catalog

;; The count of byte pairs left to read in a line's header, in <FilenameLength>'s byte.
PairCount = $D1

.endscope
.endscope


;; The kernal's current logical file number.
;; Also: LA (K4S79, HVK4)
LogicalFile = $D2

;; The kernal's current secondary address.
;; Also: SA (K4S79, HVK4)
SecondaryAddress = $D3

;; The kernal's current device (primary address).
;; Also: FA (K4S79, HVK4)
DeviceNumber = $D4

;; The two-byte pointer to the kernal's current filename.
;; Also: FNADR (K4S79, HVK4)
FilenamePointer = $DA

;; Made nonzero (incremented) when the monitor's address passes $FFFF, so a display stops there.
;; Also: WRAP (K4S79, HVK4), FSBLK (K4S79, HVK4)
MonitorAddressWrapped = $DE

;; The two-byte address a monitor command is working on.
;; Also: TMP0 (K4S79, HVK4), STAL (K4S79, HVK4)
MonitorAddress = $FB

;; The two-byte second address of a monitor command: the end of a range.
;; Also: TMP2 (K4S79, HVK4)
MonitorEndAddress = $FD

;; The disk commands' pointer to their second filename, in <MonitorEndAddress>'s bytes.
;; Also: FNADR2 (K4S79, HVK4)
SecondFilenamePointer = $FD

.scope Statements continued
.scope Catalog continued

;; The pair just read: the line's block count, in <MonitorEndAddress>'s bytes.
BlockCount = $FD

.endscope
.endscope


;; Byte immediately before <NumberBuffer>, usable by `STR$` output.
;; Also: LOFBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPrefix = $FF

;; The byte where the monitor assembles a hexadecimal byte from its two digits: <NumberBuffer>'s first byte, which
;; the monitor borrows.
;; Also: BAD (K4S79, HVK4)
MonitorHexByte = $0100

;; Sixteen-byte numeric output buffer at the bottom of page one.
;; Also: FBUFFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBuffer = $0100

;; The 6502's stack, page one.
Stack = $0100

;; Page base used when indexing the input buffer.
;; Also: BUFOFS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_BASE = $0200

;; Page-two input and tokenization buffer.
;; Also: BUF (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
InputBuffer = $0200

;; The saved program counter's high byte, which the monitor stores below the low byte.
;; Also: PCH (K4S79, HVK4)
ProgramCounterHigh = $0200

;; The saved program counter's low byte.
;; Also: PCL (K4S79, HVK4)
ProgramCounter = $0201

;; The saved processor status, the first of the five register bytes the monitor shows and alters.
;; Also: FLGS (K4S79, HVK4)
SavedStatus = $0202

;; The saved accumulator.
;; Also: ACC (K4S79, HVK4)
SavedA = $0203

;; The saved X register.
;; Also: XR (K4S79, HVK4)
SavedX = $0204

;; The saved Y register.
;; Also: YR (K4S79, HVK4)
SavedY = $0205

;; The saved stack pointer.
;; Also: SP (K4S79, HVK4)
SavedStackPointer = $0206

;; The high byte of <IrqVector> as the monitor found it.
;; Also: INVH (K4S79, HVK4)
SavedIrqVectorHigh = $0207

;; The low byte of <IrqVector> as the monitor found it.
;; Also: INVL (K4S79, HVK4)
SavedIrqVector = $0208

;; The buffer for the monitor's `L` and `S` filename, at most 15 characters: a 16th fails the command.
;; Also: SAVNAM (K4S79, HVK4), ZZZ1 (K4S79, HVK4)
MonitorFilename = $0209

;; The kernal's table of the open files' logical file numbers.
;; Also: LAT (K4S79, HVK4)
LogicalFileTable = $0251

;; The kernal's table of the open files' devices.
;; Also: FAT (K4S79, HVK4)
DeviceTable = $025B

;; The kernal's table of the open files' secondary addresses.
;; Also: SAT (K4S79, HVK4)
SecondaryAddressTable = $0265

;; `RECORD`'s byte position in the record, in <SecondFilenameLength>'s byte.
;; Also: RECPOS (UNKN)
RecordPosition = $033A

;; The length of a disk command's second filename. The kernal listings (K4S79, HVK4) also call this byte POS, which
;; BASIC's POS function already has, so it is named here only in prose.
;; Also: FNLEN2 (K4S79, HVK4), TAPE2 (K4S79, HVK4)
SecondFilenameLength = $033A

;; The disk command's first drive number.
;; Also: DRIVE1 (K4S79, HVK4)
FirstDrive = $033B

;; The disk command's second drive number.
;; Also: DRIVE2 (K4S79, HVK4)
SecondDrive = $033C

;; Set once the parser has read a disk ID, in <RecordLength>'s byte.
;; Also: DIDCHK (K4S79, HVK4)
DiskIdSeen = $033D

;; A relative file's record length, from `DOPEN`'s `L`.
;; Also: LRECL (K4S79, HVK4)
RecordLength = $033D

;; The bits of the disk parameters the parser has read. The kernal listings (K4S79, HVK4) call this byte PARCHK, which
;; BASIC's `EvaluateParenthesized` already has, so it is named here only in prose.
;; Also: PRSCHK (UNKN)
ParsedParameters = $033E

;; The two-byte disk ID for `HEADER`.
;; Also: DISKID (K4S79, HVK4)
DiskId = $033F

.scope Disk continued
.scope ParseParameters

;; The first filename's length, in <TemplateCount>'s byte, while the name is copied.
NameLength = $0341

.endscope
.endscope


;; The bytes left in the disk-command template being expanded. The kernal listings (K4S79, HVK4) call this byte COUNT,
;; which BASIC's `Counter` already has, so it is named here only in prose.
;; Also: KCOUNT (UNKN)
TemplateCount = $0341

;; The disk command's first filename, as the parser copied it.
;; Also: TBUF2 (K4S79, HVK4)
FirstFilename = $0342

;; Where a disk command is built before it is sent to the drive.
;; Also: TBUFF (K4S79, HVK4)
DiskCommandBuffer = $0353

;; The vector the monitor jumps through for a command letter it does not know.
;; Also: USRCMD (K4S79, HVK4)
MonitorUserCommandVector = $03FA

;; Statement handler addresses minus one, indexed by token starting with `END`.
;; Disk commands, when present, follow `GO` in this table even though their tokens follow the functions.
;; Also: STMDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StatementTable = $B000

;; Function entry addresses, in token order from `SGN` through `MID$`.
;; Also: FUNDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionTable = $B066

.scope FunctionTable

;; `USR`'s entry: the writable jump at <UserVector>.
;; Also: USRLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Usr = $B06C

;; `COS`'s entry, Microsoft's patch point; nothing refers to it, and the label is kept for its old name.
;; Also: COSFIX (M6502)
Cos = $B07A

;; `SIN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: SINFIX (M6502)
Sin = $B07C

;; `TAN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: TANFIX (M6502)
Tan = $B07E

;; `ATN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: ATNFIX (M6502)
Atn = $B080

.endscope


;; Operator precedence bytes and handler addresses, in the order of tokens + through OR.
;;
;; Each entry is one precedence byte followed by a little-endian handler address minus one. The evaluator
;; stacks that address for RTS dispatch. Higher precedence binds more tightly; the following entries provide
;; unary negation, NOT and the shared relational handler.
;; Also: OPTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorTable = $B094

.scope OperatorTable

;; Precedence and handler address minus one for unary negation.
;; Also: NEGTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negation = $B0A9

;; Precedence and handler address minus one for NOT.
;; Also: NOTTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Not = $B0AC

;; Precedence and handler address minus one for relational comparisons.
;; Also: PTDORL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Relation = $B0AF

.endscope


;; Reserved words in token order; bit 7 marks the last character of each spelling.
;; <Tokenize> searches this list and <Statements::List> expands tokens from it. A zero byte ends the list.
;; Also: RESLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReservedWords = $B0B2

;; Error messages addressed by the ERROR_* constants' byte offsets.
;; Bit 7 on the last character ends each message; <ReportError> appends <ErrorSuffix>.
;; Also: ERRTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
ErrorMessages = $B20D

;; Suffix appended to an error message.
;; Also: ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ErrorSuffix = $B306

;; Introduction before the line number in an error or break message.
;; Also: INTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LineNumberPrefix = $B30D

;; Message shown when the interpreter is ready for another command.
;; Also: REDDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadyMessage = $B312

;; Message shown when execution is stopped.
;; Also: BRKTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BreakMessage = $B31B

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
FindForFrame = $B322

.scope FindForFrame

;; Stops at a frame not marked `TOKEN_FOR`; a zero <AssignedVariable> high byte adopts this frame's variable.
;; Also: FFLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextFrame = $B327

;; Compares the frame's variable pointer with <AssignedVariable>.
;; Also: CMPFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $B33C

;; Adds `FOR_FRAME_SIZE` to X, modulo 256, and loops unless X is then exactly 0.
;; Also: ADDFRS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipFrame = $B348

;; Returns.
;; Also: FFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B34F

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
MoveRangeUp = $B350

.scope MoveRangeUp

;; Copies without the space check or updating <ArraysEnd>.
;; Also: BLTUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unchecked = $B357

;; Lowers <DestinationEnd> by the partial-page length.
;; Also: BLT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDestination = $B374

;; (<SourceEnd>),y to (<DestinationEnd>),y.
;; Also: BLTLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyByte = $B380

;; Dey; loop; then copies offset 0.
;; Also: MOREN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $B384

;; Steps both high bytes down a page; X pages.
;; Also: DECBLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $B38B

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
CheckStack = $B393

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
CheckFreeMemory = $B3A0

.scope CheckFreeMemory

;; Pushes A, Y and nine scratch bytes, calls <Strings::CollectGarbage>.
;; Also: TRYMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $B3AA

;; Pushes <FloatTemporary1>+x for x = 9 down to 1.
;; Also: REASAV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveScratch = $B3AE

;; Pulls the nine bytes back after collection.
;; Also: REASTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreScratch = $B3B9

;; Returns.
;; Also: REARTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B3CC

.endscope


;; Reports an `OUT OF MEMORY` error: loads its offset, or with <NUMBERED_ERRORS> its number, and falls into
;; <ReportError>.
;; Also: OMERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportOutOfMemory = $B3CD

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
ReportError = $B3CF

.scope ReportError

;; Starts a new line and prints the question mark.
;; Also: ERRCRD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintMessage = $B3DA

;; Prints the message's characters until the one with bit 7 set, then falls into <ReportError::AddErrorSuffix>.
;; Also: GETERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $B3E0

;; Resets execution state and loads the address of <ErrorSuffix>, then falls into <ReportMessage>; the message loop
;; falls here at the message's last character.
;; Also: TYPERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4)
AddErrorSuffix = $B3ED

.endscope


;; Prints the message at A/Y and the current line number unless execution is direct, then falls into the vendor's
;; <ReadyForCommand>.
;; In: A = message address low byte, Y = message address high byte
;; See: <ReportError>, <Statements::Stop>, <PrintText>, <Float::PrintInLineNumber>, <ReadyForCommand>
;; Also: ERRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportMessage = $B3F4

;; Prints the READY message and falls into <CommandLoop>.
;;
;; Where `clearSuppression` is 1 (BASIC 1 and 2), it first clears the output-suppression flag. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it then turns the kernal's control messages on, for direct mode.
;; See: <CommandLoop>
;; Also: READY (M6502, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, CBM4S79, BV20)
ReadyForCommand = $B3FF

;; Reads and executes a direct command, or inserts, replaces or deletes a numbered program line.
;;
;; Where `resetBeforeInsert` is 1 (BASIC 2 and 4), a new line first clears the variables and relinks the program.
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `CommandLoopVector`, to its `Default` entry
;; unless a program has changed the vector.
;; See: <InputLine>, <Tokenize>, <FindLine>, <LinkProgram>
;; Also: MAIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CommandLoop = $B406

.scope CommandLoop

;; Finds the numbered input line and removes its old version when present, by moving the rest of the program down.
;;
;; No matching line leaves <SourceStart> at the insertion position.
;; See: <ReadLineNumber>, <Tokenize>, <FindLine>
;; Also: MAIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EditLine = $B41F

;; Both borrow paths join here to add the low offset into the move's source pointer.
;; Also: QDECT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMoveSource = $B45A

;; Copies a page at a time, X pages, from the source to <Pointer2>, closing the old line's gap.
;; Also: MLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MoveDown = $B462

;; After any deletion: an empty line relinks; otherwise opens space with <MoveRangeUp>.
;; Also: NODEL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InsertLine = $B470

;; Stores the high byte of the move's end and opens the gap with <MoveRangeUp>.
;; Also: NODELC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OpenGap = $B48B

;; Copies the tokenized line from the input buffer into the program.
;; Also: STOLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyLine = $B4A5

.endscope


;; Clears execution state and relinks the program after an edit, then enters <CommandLoop>; where `linkReturns`
;; is 0 (BASIC 1) it falls into <LinkProgram>, which enters <CommandLoop> itself.
;; See: <ResetProgramState>, <LinkProgram>
;; Also: FINI (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ClearAndRelink = $B4AD

;; Rebuilds the linked program addresses by scanning each zero-terminated line.
;;
;; Where `linkReturns` is 0 (BASIC 1) it enters <CommandLoop> at the end; in BASIC 2 and 4 it returns.
;; In: ProgramStart = the first line, with a zero high link byte marking the end of the program
;; Also: LNKPRG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinkProgram = $B4B6

.scope LinkProgram

;; Tests a line's link high byte; zero ends the program.
;; Also: CHEAD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $B4BF

;; Steps Y to the line's zero, then stores the next line's address, just past it, as the line's link.
;; Also: CZLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScanLine = $B4C7

;; Returns at the end of the program.
;; Also: LNKRTS (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
Return = $B4E1

.endscope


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
InputLine = $B4E2

.scope InputLine

;; Reads and stores the next character.
;; Also: INLINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $B4E4

;; Jumps on to <FinishInputLine>.
;; Also: FININ1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToFinishInputLine = $B4F8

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
Tokenize = $B4FB

.scope Tokenize

;; Reads the next input character; a high-bit character other than pi is skipped.
;; Also: KLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $B501

;; Copies a space; records the end delimiter and starts a quoted copy at a quote.
;; Also: CMPSPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSpace = $B50D

;; Copies digits, `:` and `;` unchanged.
;; Also: KLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDigit = $B523

;; Sets up the walk of <ReservedWords> from the current input position.
;; Also: MUSTCR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchWords = $B52B

;; A character matched: advances in the table and the input.
;; Also: RESER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterMatched = $B53D

;; Compares the input character with the table's.
;; Also: RESCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareCharacter = $B544

;; Reloads Y from <TokenizePointer> and stores the token in A; the keyword matcher's exit.
;; Also: GETBPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreToken = $B552

;; Stores A at the output position and ends at a zero; after a colon or `DATA` sets <TokenizeState>, and after `REM`
;; copies the rest of the line.
;; Also: STUFFH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreByte = $B554

;; Stores the colon's (0) or `DATA`'s (nonzero) difference in <TokenizeState>.
;; Also: COLIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTokenizeState = $B567

;; Not `REM`: goes back to the keyword loop; `REM`: clears <EndDelimiter> and copies the rest of the line.
;; Also: NODATT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRem = $B569

;; Reads the next input character, or folds its case, and stops at a zero or <EndDelimiter>.
;; Also: STR1 (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
CopyLiteral = $B570

;; Stores the literal character and continues copying; the vendor's tokenizer enters here at a quote.
;; Also: STRNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreLiteral = $B579

;; A mismatch: restores the input index, counts the word and skips to its end.
;; Also: NTHIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextWord = $B580

;; Reads table bytes until the word's last character.
;; Also: NTHIS1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $B584

;; Tests bit 7 after the pointer's page carry.
;; Also: NTHIS2 (CBM4S79, HV4, HV4R)
TestWordEnd = $B58D

;; Stores the line's end and sets <TextPointer> to the byte before <InputBuffer>.
;; Also: CRDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $B599

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: LISTRT (M6502)
Return = $B5A2

.endscope


;; Finds the stored program line equal to or immediately after <LineNumber>.
;; In: LineNumber = line number to find
;; Out: SourceStart = link field of the matching or following line or the end marker, carry = set for an exact match
;; Entry:
;;   FromAddress = searches from the line at A (low) and X (high)
;;   Done = returns; <Statements::New> and List's range parsing branch here for a syntax error return
;; Also: FNDLIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLine = $B5A3

.scope FindLine

;; Searches from the line at A (low) and X (high).
;; Also: FNDLNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromAddress = $B5A7

;; High bytes equal: compares the low bytes.
;; Also: FNDLO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareLow = $B5BE

;; Loads the link into A/X and loops.
;; Also: AFFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $B5C7

;; Zero link (end of program): clears carry.
;; Also: FLINRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotFound = $B5D0

;; Returns; <Statements::New> and List's range parsing branch here for a syntax error return.
;; Also: FLNRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B5D1

.endscope

.scope Statements continued

;; Discards the program and falls into the variable and stack reset; with text after the statement, returns.
;; In: zero = set at the end of the statement, carry = as <EraseProgram> takes it
;; See: <ClearVariables>, <EraseProgram>
;; Also: SCRATH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
New = $B5D2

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
EraseProgram = $B5D4

;; Positions the text pointer before the program and clears variables and execution state.
;;
;; It clears them by falling into the next entry the build emits: in BASIC 1 <ClearVariables>, elsewhere
;; <Statements::Clear>, which returns unless zero is set, so those builds pass `runSetsZero` = 1 to load zero
;; first.
;; See: <RewindTextPointer>, <ClearVariables>
;; Also: RUNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetProgramState = $B5E9

.scope Statements continued

;; Discards variables and execution state, retaining the program text; with text after the statement, returns.
;; In: zero = set at the end of the statement
;; See: <ClearVariables>
;; Also: CLEAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Clear = $B5EE

.endscope


;; Resets string, variable and array storage, then falls into the DATA and stack reset.
;;
;; Where `closeFiles` is 2 (the VIC-20 and the 64), it closes the files first, and `AfterClose` resets the storage
;; without closing them.
;; See: <ResetStack>, <Statements::Restore>
;; Also: CLEARC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearVariables = $B5F0

.scope ClearVariables

;; Calls <Statements::Restore>, then falls into <ResetStack>.
;; Also: FLOAD (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RestoreData = $B60B

.endscope


;; Discards FOR and GOSUB frames while preserving the return address and freeing string temporaries.
;;
;; <SubscriptMode> is cleared and CONT is disabled. The early stack sequence stores the return address before
;; moving the stack pointer; an interrupt in between can overwrite it.
;; Entry:
;;   Done = returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error
;; See: <FindForFrame>, <Statements::Cont>
;; Also: STKINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetStack = $B60E

.scope ResetStack

;; Returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error.
;; Also: STKRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B621

.endscope


;; Sets <TextPointer> to one byte before <ProgramStart>.
;; Also: STXTPT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RewindTextPointer = $B622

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
List = $B630

.endscope

.scope Statements continued
.scope List

;; <ReadLineNumber>, <FindLine>, then checks for the end, minus (or comma).
;; Also: GOLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFirstBound = $B638

;; Drops the statement loop's return; a zero upper bound becomes $FFFF; falls into <Statements::List::NextLine>.
;; Also: LSTEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StartListing = $B64F

;; Displays linked lines through the inclusive upper bound.
;;
;; The stop check and newline precede the upper-bound comparison. A zero high byte in the next link
;; ends the listing. With `trackQuotes`, each line starts with <TokenizeState> = 1, complemented for each quote.
;; In: SourceStart = link field of the first line, LineNumber = inclusive upper bound
;; See: <CheckStop>, <Statements::List::CheckToken>
;; Also: LIST4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $B65D

;; Carry set (line above the bound) finishes.
;; Also: TSTDUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPastEnd = $B67A

;; Saves the offset in <ListOffset>, prints the line number, then a space.
;; Also: TYPLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListLine = $B67C

;; Reloads the line offset, clears bit 7 of A, falls into <Statements::List::ListCharacter>.
;; Also: PRIT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResumeLine = $B683

;; Outputs A; with columnMode wraps at the column and indents to 5.
;; Also: PLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListCharacter = $B687

;; Next byte: nonzero to <Statements::List::CheckToken>; zero follows the link to the next line.
;; Also: PLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $B694

;; Optional carriage return, then jmp to the resume entry.
;; Also: GRODY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $B6A8

;; Prints a stored character or expands a token using <ReservedWords>.
;;
;; The high bit marks the last byte of each reserved word. In table mode 0 Y wraps after 256 table bytes; the two
;; indirect modes can walk farther. Tokens are not checked against the end of the table. Where the build passes `vector`
;; (the VIC-20 and the 64), it jumps through it first, to `CheckTokenDefault` unless a program has changed it.
;; In: A = nonzero stored byte, Y = offset in the current line, negative = bit 7 of A
;; See: <Statements::List::NextLine>, <PrintCharacter>
;; Also: QPLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckToken = $B6AB

;; Dex per keyword; reaching the token's count prints that word.
;; Also: RESRCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindWord = $B6C5

;; Reads table bytes until one with bit 7 set (a word's last byte).
;; Also: RESCR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $B6C8

.endscope
.endscope

;; The aliases for Commodore's names. Code uses the definitions' own names; these exist for the old names.
.scope Commodore

;; Inherit: <Statements::List::ReadWordByte>
;; Also: RESCR2 (CBM4S79, HV4, HV4R)
ReadListWordByte = $B6CE

.endscope

.scope Statements continued
.scope List continued

;; BASIC 4: reads (<Pointer1>),y after advancing the pointer.
ReadWordByte = $B6CE

;; Prints the keyword's bytes up to the one with bit 7 set.
;; Also: PRIT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListWord = $B6D4

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Statements::List::ListFirstWord>
;; Also: PRIT3B (CBM4S79, HV4, HV4R)
ListFirstWord = $B6D5

.endscope

.scope Statements continued
.scope List continued

;; BASIC 4: the first token ($80) skips the search.
ListFirstWord = $B6D5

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
For = $B6DE

.endscope

.scope Statements continued
.scope For

;; Drops the statement loop's return address (where an earlier frame for the variable was found, the stack pointer
;; already left it behind, and this drops the old frame's last two bytes), makes sure the stack has room for nine
;; more two-byte entries (<CheckStack>), and pushes the text pointer after the statement and <CurrentLine>. Then it
;; requires `TO`, evaluates the limit, puts its sign into the mantissa's top bit, and has
;; <EvaluateExpression::PushFac> push it and continue at <ReadStep>.
;; Also: NOTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BuildFrame = $B6EF

;; Loads the default step of one, or evaluates the expression after STEP, and completes the FOR frame.
;; Also: LDFONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadStep = $B727

;; Pushes the step through <EvaluateExpression::PushSignedFac>, its sign first (from <Float::GetSign>), then
;; <AssignedVariable>.
;; Also: ONEON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStep = $B73B

;; Pushes the `FOR` token, which completes the frame, and falls into the vendor's statement loop.
;; Also: NXTCON (M6502)
PushToken = $B747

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
NextStatement = $B74A

.scope NextStatement

;; Reads the byte at <TextPointer>: a zero reads the next line, and anything else is checked as a separator.
;; Also: DIRCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSeparator = $B759

;; A line follows: reads its number and moves <TextPointer> to its text.
;; Also: DIRCN1 (CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ReadLine = $B769

.endscope


;; Fetches a statement's first character, dispatches it with <DispatchStatement>, then continues at
;; <NextStatement>.
;;
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `StatementVector`, to its `Default` entry
;; unless a program has changed the vector.
;; Also: GONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExecuteStatement = $B77C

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
DispatchStatement = $B785

.scope DispatchStatement

;; Subtracts <TOKEN_END> from A and dispatches.
;; Also: GONE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithToken = $B787

;; Dispatches after mapping a disk token past the `GO` gap.
;; Also: GONE4 (HV4, HV4R, CBM4S79)
LookUp = $B795

;; Jumps on to <Statements::Let>.
;; Also: GLET (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToLet = $B7A2

.endscope


;; Runs the next statement after a colon; anything else is a syntax error.
;; In: A = the nonzero byte at <TextPointer>
;; Entry:
;;   ToSyntaxError = jumps to <SyntaxError>; for a token beyond the statements, <DispatchStatement> branches
;;     here where `diskCommands` is 1 (BASIC 4), and BASIC 2's `GO` check where it is 0
;; Errors: SYNTAX for any byte other than a colon
;; Also: MORSTS (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CheckStatementSeparator = $B7A5

.scope CheckStatementSeparator

;; Jumps on to <SyntaxError>.
;; Also: SNERR1 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $B7A9

.endscope

.scope Statements continued

;; `GO`: requires `TO` and continues as <Statements::GoTo>, BASIC 4's table entry for `GO TO`.
;; Also: GO (CBM4S79, HV4, HV4R)
Go = $B7AC

;; Positions the DATA reader before the first program line.
;; Entry:
;;   SetDataPointer = Stores A/Y in <DataPointer>; `READ`'s finish enters here
;;   Done = returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement
;; See: <Statements::Read>, <DataPointer>
;; Also: RESTOR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Restore = $B7B7

.endscope

.scope Statements continued
.scope Restore

;; Stores A/Y in <DataPointer>; `READ`'s finish enters here.
;; Also: RESFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDataPointer = $B7C1

;; Returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement.
;; Also: ISCRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B7C5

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
Stop = $B7C6

;; Ends the program without a message: clears carry and falls into <Statements::StopOrEnd>.
;; In: zero = set at the end of the statement
;; Also: END (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
End = $B7C8

;; Stops the program. With text after the statement it returns, and the dispatcher reports the syntax error. In a
;; program it saves <TextPointer> and <CurrentLine> in <StoppedText> and <StoppedLine> for `CONT`. Then it drops
;; the statement loop's return address and reports BREAK, with carry set, or goes to <ReadyForCommand>.
;; In: carry = set for BREAK, zero = set at the end of the statement
;; Entry:
;;   SaveLine = saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here
;;   Finish = reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers
;;     enter here at the end of the program
;; Also: STOPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StopOrEnd = $B7C9

.endscope

.scope Statements continued
.scope StopOrEnd

;; Saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here.
;; Also: STPEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveLine = $B7D8

;; Drops the statement loop's return address.
;; Also: DIRIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DiscardReturn = $B7E0

;; Reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers enter
;; here at the end of the program.
;; Also: ENDCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $B7E2

;; Jumps to <ReadyForCommand>, or to the macro's `ready` where it gives one.
;; Also: GORDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReady = $B7EB

.endscope
.endscope

.scope Statements continued

;; Resumes at the saved line and text position, or reports CAN'T CONTINUE.
;; Entry:
;;   Done = returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early
;;     dispatcher return through it
;; See: <Statements::Stop>, <ResetStack>
;; Also: CONT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cont = $B7EE

.endscope

.scope Statements continued
.scope Cont

;; Returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early dispatcher
;; return through it.
;; Also: CONTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B807

.endscope
.endscope

.scope Statements continued

;; Clears variables and runs from the beginning or the specified line.
;; In: zero = set at the end of the statement; any other text, even one that is not a line number, goes to the
;;   line <ReadLineNumber> reads there (line 0 when it reads no digits) after clearing the variables
;; Errors: UNDEF'D STATEMENT if the program lacks that line, line 0 included
;; See: <ResetProgramState>, <ClearVariables>, <Statements::GoSub::Transfer>
;; Also: RUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Run = $B808

;; Saves the caller and transfers to its target line.
;;
;; From low to high addresses the five-byte stack frame holds `TOKEN_GOSUB`, the current line number and the text
;; pointer at the target's line number, on its first digit. <Statements::Return> later skips the saved number.
;; Entry:
;;   Transfer = <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here
;; See: <Statements::GoTo>, <CheckStack>
;; Also: GOSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GoSub = $B813

.endscope

.scope Statements continued
.scope GoSub

;; <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here.
;; Also: RUNC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Transfer = $B827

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
GoTo = $B830

.endscope

.scope Statements continued
.scope GoTo

;; A/X = <ProgramStart>.
;; Also: LUK4IT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFromStart = $B847

;; <FindLine::FromAddress>.
;; Also: LUKALL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Search = $B84B

;; Not found: `UNDEF'D STATEMENT`.
;; Also: QFOUND (M6502)
CheckFound = $B84E

;; Returns; RETURN with trailing text returns through it.
;; Also: GORTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B85C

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
Return = $B85D

.endscope

.scope Statements continued
.scope Return

;; Reports `UNDEF'D STATEMENT` through <ReportError> (RETURN's error skips its load); <Statements::GoTo> enters
;; here.
;; Also: USERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UndefinedStatement = $B86E

;; Jumps to <SyntaxError>; <Statements::On> enters here.
;; Also: SNERR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $B873

;; Pops the frame into <CurrentLine> and <TextPointer> (POP: to AppleSoft's POP finish), falls into
;; <Statements::Data> to skip the rest.
;; Also: RETU1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreCaller = $B876

.endscope
.endscope

.scope Statements continued

;; Skips DATA fields up to an unquoted colon or end of line.
;; See: <FindStatementEnd>, <Statements::Read>
;; Also: DATA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Data = $B883

.endscope


;; Advances <TextPointer> by Y, to the terminator found by <FindStatementEnd> or <FindLineEnd>.
;; In: Y = offset of the terminator
;; Entry:
;;   Done = returns; <FindLineEnd>'s terminator branches return through it
;; Also: ADDON (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdvanceTextPointer = $B886

.scope AdvanceTextPointer

;; Returns; <FindLineEnd>'s terminator branches return through it.
;; Also: REMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B890

.endscope


;; Scans from <TextPointer> to an unquoted colon or a zero byte.
;; Out: Y = terminator offset, A = the terminator, zero = set
;; See: <Statements::Data>, <AssignVariableList::SearchData>, <FindLineEnd>
;; Also: DATAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindStatementEnd = $B891

;; Scans from <TextPointer> to the end-of-line zero.
;; Out: Y = terminator offset, A = 0, zero = set
;; Also: REMN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLineEnd = $B894

.scope FindLineEnd

;; Exchanges <Delimiter> and <EndDelimiter> (on entry and at each quote).
;; Also: EXCHQT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapDelimiters = $B89C

;; Zero or <EndDelimiter> ends; a quote swaps.
;; Also: REMER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $B8A4

.endscope

.scope Statements continued

;; Evaluates the condition; false skips the line, true executes the THEN statement or jumps to a line.
;; See: <Statements::Rem>, <Statements::GoTo>, <DispatchStatement>
;; Also: IF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
If = $B8B3

.endscope

.scope Statements continued
.scope If

;; <FacExponent> nonzero: true.
;; Also: OKGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $B8C2

.endscope
.endscope

.scope Statements continued

;; Skips the rest of the line.
;; Also: REM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Rem = $B8C6

;; A digit after `THEN` goes to its line through <Statements::GoTo>; anything else, `GOTO` included, runs as a
;; statement through <DispatchStatement>.
;; Also: DOCOND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IfTrue = $B8CB

.endscope

.scope Statements continued
.scope IfTrue

;; Jumps to <DispatchStatement>.
;; Also: DOCO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToExecuteStatement = $B8D3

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
On = $B8D6

.endscope

.scope Statements continued
.scope On

;; Requires `TOKEN_GOTO` in A, else a syntax error. <ReadLineNumber> branches here for a line number that is too
;; large, with its high byte in A, so a high byte equal to the token continues into the loop below.
;; Also: SNERR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireGoto = $B8DE

;; Decrements the selector; zero: dispatches the GOTO/GOSUB.
;; Also: ONGLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextEntry = $B8E2

;; Reads a line number; a comma continues.
;; Also: ONGLP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipEntry = $B8EA

;; Returns; <ReadLineNumber> exits through it at a non-digit.
;; Also: ONGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B8F5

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
ReadLineNumber = $B8F6

.scope ReadLineNumber

;; A non-digit exits through <Statements::On::Done>; otherwise multiplies by 10 and adds the digit.
;; Also: MORLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDigit = $B8FC

;; <GetNextCharacter> and loop.
;; Also: NXTLGC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $B92A

.endscope

.scope Statements continued

;; Evaluates an expression and assigns it to a numeric or string variable.
;; See: <FindVariable>, <StoreNumber>, <AssignString>
;; Also: LET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Let = $B930

.endscope

.scope Statements continued
.scope Let

;; Numeric result: pulls the saved <IntegerType> into A and falls into <StoreNumber>.
;; Also: COPNUM (M6502)
Number = $B94C

.endscope
.endscope


;; Stores numeric <Fac> in the variable at <AssignedVariable>, choosing integer or floating-point storage.
;; The integer is rounded and stored high byte first; a float is packed.
;; In: A = negative for an integer variable (as <IntegerType>), Fac = the value
;; Also: QINTGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreNumber = $B94D

.scope StoreNumber

;; Jumps to <Float::StoreFacInVariable>, which packs <Fac> into the variable.
;; Also: COPFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPackFac = $B961

.endscope

.scope Statements continued

;; LET's string path: drops the saved flag and falls into <AssignString>.
;; Also: COPSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LetString = $B964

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
AssignClockString = $B965

;; Assigns the string result of `LET`, `INPUT` or `READ` to the variable at <AssignedVariable>.
;;
;; The time-string implementation, when present, precedes <StoreString>.
;; Also: INPCOM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignString = $B965

.scope AssignClockString

;; Adds the next two digits to <Fac>, as (<Fac> + first) * 10 + second, and multiplies it by 6 unless it is
;; zero. With the last multiplication by 10, the clock gets HH * 216000 + MM * 3600 + SS * 60, the time in
;; sixtieths of a second.
;; Also: TIMELP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPair = $B978

;; Counts to six digits; then multiplies the whole value by 10 more, converts <Fac> to an integer and stores the
;; clock.
;; Also: NOML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipScale = $B992

;; Stores the integer's three low bytes in <JiffyClock>, interrupts off.
;; Also: TIMEST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
StoreClock = $B9A2

;; Adds the digit at <Pointer1>+Y to <Fac>: any byte from `0` up, counted from `0`
;; (see <AssignClockString>).
;; In: Pointer1 = the string's characters, Y = the digit's offset
;; Errors: ILLEGAL QUANTITY if the character is below `0` and not a space
;; Entry:
;;   ToIllegalQuantity = jumps to <IllegalQuantityError>; the length check branches here where `longLengthError`
;;     is 0
;; Also: TIMNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddClockDigit = $B9AB

.endscope

.scope AssignClockString continued
.scope AddClockDigit

;; Jumps to <IllegalQuantityError>.
;; Also: FCERR2 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $B9B2

;; A digit, or any byte above it: subtracts the character `0` (the operand is one less, since the carry is
;; clear) and adds the value with <Float::AddSignedByte>.
;; Also: GOTNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $B9B5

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
StoreString = $B9BA

.scope StoreString

;; Not `DS$`'s characters: pulls the high byte back and restores Y = 2.
;; Also: NOTDS1 (UNKN), DSKX1 (HV4, HV4R)
RestoreOffset = $B9D2

;; The ordinary assignment goes on.
;; Also: NOTDS (UNKN), DSKX2 (HV4, HV4R)
NotStatus = $B9D4

;; String is in string space: copies it only if its descriptor lies at or above <VariablesStart> (a variable's).
;; Also: QVARIA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDescriptor = $B9E1

;; Uses the source descriptor as it is and jumps to <StoreDescriptor>.
;; Also: DNTCPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepCharacters = $B9EF

;; Allocates the length, copies the characters with <Strings::CopyString> and stores <NewDescriptor>.
;; Also: COPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacters = $B9F6

.endscope

.scope Commodore continued

;; Inherit: <::StoreLinkedDescriptor>
;; Also: COPYC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinkedDescriptor = $BA13

.endscope


;; BASIC 4's <StoreLinkedDescriptor>, by the name with which the shared modules reach their builds' descriptor copy.
StoreDescriptor = $BA13

;; Releases the descriptor at Y:A if it is the latest temporary, links its string to the variable, marks the
;; variable's old string as garbage, and copies the descriptor to the variable: BASIC 4's <StoreDescriptor>, which
;; Commodore.HistoricalNames.asm gives BASIC 4's name (Basic.md E6).
;;
;; A live string's link holds its variable's address. Garbage's link holds $FF in its high byte and the string's
;; length in its low byte, so the collector can step over it.
;; In: A = the descriptor's address (low byte), Y = its high byte, AssignedVariable = the destination variable
;; Also: COPYZC (M6502)
StoreLinkedDescriptor = $BA13

.scope StoreLinkedDescriptor

;; Marks the variable's old string, if it has a link, as garbage: its length, then $FF.
;; Also: COPY00 (CBM4S79, HV4, HV4R)
ReleaseOld = $BA2E

;; Copies the descriptor's three bytes to the variable.
;; Also: COPY01 (CBM4S79, HV4, HV4R)
CopyDescriptor = $BA44

;; Copies one byte, the last first.
;; Also: COPY02 (CBM4S79, HV4, HV4R)
CopyByte = $BA46

.endscope


;; Finds the link after a string's characters, for a nonempty string in string space that is not the disk status
;; (`DS$`).
;;
;; A string whose address has bit 15 set is in ROM or I/O; one at an address below <StringsBottom> is in the program
;; text or the input buffer. Neither has a link. The test against <ROM_ORIGIN> after the bit-15 test never branches,
;; since BASIC 4's ROM starts above $8000. The original chip recognizes `DS$`'s characters by their address
;; alone, so after <ForgetDiskStatus> releases the buffer, a string later given the same address is taken for
;; `DS$` and never linked; the revised chip's `TestStatusString` also requires `DS$` to be nonempty.
;; In: Pointer1 = the string's descriptor
;; Out: carry = set if a link was found, Pointer1 = the link's address when found, X = the length when found,
;;   A = the length when not found, Y = 2 unless the string is empty (then 0)
;; Entry:
;;   CompareStatusLow = compares the address's low byte with `DS$`'s; the revised chip's `TestStatusString` jumps
;;     here when the high bytes match
;;   AddLength = adds the length to the address to give the link's; `TestStatusString` jumps here when they differ
;; Also: STRADJ (CBM4S79, HV4, HV4R)
FindStringLink = $BA4E

.scope FindStringLink

;; In string space: is it `DS$`'s? The revised chip asks `TestStatusString`.
;; Also: ADJ (CBM4S79, HV4, HV4R)
CheckStatus = $BA6C

;; Compares the address's low byte with `DS$`'s: equal means `DS$`, which has no link.
;; Also: ADJDS1 (UNKN)
CompareStatusLow = $BA70

;; Pointer1 = the string's address plus its length: the link's address.
;; Also: ADJ02 (UNKN)
AddLength = $BA74

;; Returns with carry set: found.
;; Also: ADJ00 (CBM4S79, HV4, HV4R)
Found = $BA83

;; Returns with carry clear and the length in A: no link.
;; Also: ADJ01 (CBM4S79, HV4, HV4R)
NoLink = $BA85

.endscope

.scope Statements continued

;; `PRINT#`: prints to a logical channel through <Statements::Cmd>, then restores the default channels.
;; Also: PRINTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNumber = $BA88

;; `CMD`: selects an output channel and prints any following items; the channel stays selected. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectOutput`, which reports the kernal's error.
;; Out: CurrentChannel = the selected logical channel
;; See: <KernalSelectOutput>
;; Also: CMD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cmd = $BA8E

.endscope

.scope Statements continued
.scope Cmd

;; Selects the channel for output, records it in <CurrentChannel> and enters PRINT, which reads A as the
;; character after the channel's comma. The VIC-20's and the 64's <KernalSelectOutput> leaves A changed, so
;; where `CheckedSelectOutput` calls it directly (the VIC-20, and the 64 with its kernal chip 901227-01) PRINT
;; starts from another A; the 64's later chips call it through a patch that keeps A (<PRINT_CHANNEL_PATCH>).
;; Also: SAVEIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SelectChannel = $BA98

.endscope
.endscope

.scope Statements continued

;; Prints a string expression and continues the PRINT statement.
;; In: FacMantissa3 = string descriptor address low byte, FacMantissa4 = its high byte
;; Also: STRDON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintStringItem = $BAA2

;; Continues PRINT at the current character.
;; Also: NEWCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNextItem = $BAA5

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
Print = $BAA8

.endscope

.scope Statements continued
.scope Print

;; Continues PRINT without adding a newline if the statement ends.
;; In: A = current character, zero = set at the end of the statement
;; Also: PRINTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Item = $BAAA

;; Prints a converted number and a trailing space, then continues PRINT.
;; Also: LINCHK (M6502)
NumberItem = $BACA

.endscope
.endscope


;; Terminates an input line, and prints a newline only for terminal input.
;; In: X = number of input bytes
;; Out: X = the low byte of the address before <InputBuffer>, Y = its high byte
;; Also: FININL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishInputLine = $BAD2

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
PrintNewline = $BADF

.scope PrintNewline

;; Sends the carriage return.
;; Also: GOCR (M6502)
SendReturn = $BADF

;; Finishes the newline after a string's return or the newline itself.
;; Also: CRFIN (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
Finish = $BAED

;; Returns.
;; Also: PRTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $BAEF

.endscope


;; PRINT's comma: prints spaces to the next <ZONE_WIDTH> zone from <TerminalPosition>, or with
;; <CURSOR_COLUMN_FROM_PLOT> (the VIC-20 and the 64) from the cursor's column, which it reads through `KernalPlot`.
;; Also: COMPRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintComma = $BAF0

.scope PrintComma

;; Starts the zone's modulus; nothing branches here, and the label is kept for its old name.
;; Also: MORCOM (M6502)
Modulus = $BAF2

;; Subtracts <ZONE_WIDTH> until the column goes negative, then negates it to the spaces needed.
;; Also: MORCO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractZone = $BAF3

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
PrintTabOrSpace = $BAFD

;; Prints A spaces, then continues PRINT; <PrintComma> branches here and <PrintTabOrSpace> falls into it.
;; Entry:
;;   CountInX = prints X spaces (zero prints none); <PrintTabOrSpace>'s `SPC` enters here
;;   ContinuePrint = reads the next character and continues PRINT at <Statements::Print::Item> without
;;     a newline; the shared PRINT and <PrintTabOrSpace> branch here
;; Also: ASPAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintSpaces = $BB0D

.scope PrintSpaces

;; Prints X spaces; zero prints none.
;; Also: XSPAC (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CountInX = $BB0E

;; Counts down; zero goes on to `ContinuePrint`.
;; Also: XSPAC2 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
Next = $BB0F

;; Reads the next character and continues PRINT without a newline.
;; Also: NOTABR (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ContinuePrint = $BB12

;; Prints one space and loops.
;; Also: XSPAC1 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
One = $BB18

.endscope


;; Prints text up to a quotation mark or zero.
;; In: A = low string address, Y = high string address
;; See: <Strings::FromText>, <PrintString>
;; Also: STROUT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintText = $BB1D

;; Prints the string whose descriptor is addressed by <FacMantissa3>, releasing the temporary if applicable.
;;
;; Each carriage return it prints is followed by the vendor's <PrintNewline::Finish>. It ends at
;; <PrintNewline::Return>, Print's return.
;; In: FacMantissa3 = string descriptor address (low byte), FacMantissa4 = its high byte
;; See: <Strings::ReleaseFac>, <PrintCharacter>
;; Also: STRPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintString = $BB20

.scope PrintString

;; Prints the next character until the count runs out.
;; Also: STRPR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $BB27

.endscope


;; Advances one space on the selected output channel: loads a space for a file, or <CURSOR_RIGHT> for the screen,
;; and skips <PrintQuestionMark>'s load, into <PrintCharacter>. Where `alwaysSkip` is 1 (BASIC 1), every channel
;; gets <CURSOR_RIGHT>.
;; Also: OUTSPC (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
PrintSpace = $BB3A

.scope PrintSpace

;; Loads the cursor-right code.
;; Also: CRTSKP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CursorRight = $BB41

.endscope


;; Prints a question mark.
;; Also: OUTQST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintQuestionMark = $BB44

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
PrintCharacter = $BB46

.scope PrintCharacter

;; Sends the character through <KernalCharacterOut>, or `CheckedCharacterOut`; nothing branches here, and the
;; label is kept for its old name.
;; Also: OUTLOC (M6502)
Send = $BB46

;; Sets zero from A and returns; where output can be suppressed, suppressed output branches here.
;; Also: OUTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetFlags = $BB49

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
HandleBadInput = $BB4C

.scope HandleBadInput

;; READ: takes <DataLine> as the error's line.
;; Also: GETDTL (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
UseDataLine = $BB56

;; Stores the error's line in <CurrentLine>.
;; Also: STCURL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLine = $BB5A

;; Jumps on to <SyntaxError>.
;; Also: SNERR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $BB5E

;; INPUT: from a channel reports `FILE DATA` (`BAD DATA` in BASIC 1); from the keyboard retries.
;; Also: TRMNO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckChannel = $BB61

.endscope


;; Prints the retry message and restores <TextPointer> from <StoppedText>.
;; Also: DOAGIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryInput = $BB6A

.scope Statements continued

;; `GET`: reads characters into the variable list, from a numbered input channel when `#` follows. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Errors: ILLEGAL DIRECT when used in direct mode
;; Also: GET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Get = $BB7A

.endscope

.scope Statements continued
.scope Get

;; Sets up an empty buffer, reads through the shared input code in GET mode, then releases a selected channel.
;; Also: GETTTY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCharacters = $BB91

.endscope
.endscope

.scope Statements continued

;; `INPUT#`: selects the input channel, runs INPUT from its direct-mode check, then falls into <RestoreChannels>.
;; With <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Also: INPUTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputNumber = $BBA4

.endscope


;; Restores the default channels after channel input or output, and clears <CurrentChannel>.
;; Entry:
;;   Release = restores the default channels and clears <CurrentChannel>; <Statements::Get> branches here after
;;     reading a channel
;; Also: IODONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreChannels = $BBB4

.scope RestoreChannels

;; Restores the default channels and clears <CurrentChannel>.
;; Also: IORELE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Release = $BBB6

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
Input = $BBBE

.endscope

.scope Statements continued
.scope Input

;; Rejects direct mode and puts a comma before the buffer.
;; Also: NOTQTI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDirect = $BBCD

;; Reads a line and checks the channel's status: a file error releases the channel and skips the statement.
;; Also: GETAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadLine = $BBD5

;; A nonempty line goes to the shared value parser; an empty one retries a channel, and from the terminal stops
;; the program or, where the build passes `blankSkips` (the VIC-20 and the 64), skips the rest of the statement.
;; Also: BUFFUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEmpty = $BBE8

.endscope
.endscope


;; Stops the program, as `END` does, after a blank terminal INPUT line.
;; Also: INPSTP (UNKN), PATCH1 (HV1, HV1R), BUFFU1 (HV4R)
StopEmptyInput = $BBF1

;; Reads an input line, printing `? ` first only when the keyboard is selected.
;; Also: QINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PromptAndInputLine = $BBF5

.scope PromptAndInputLine

;; Jumps on to <InputLine>.
;; Also: GINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToInputLine = $BBFF

.endscope

.scope Statements continued

;; Reads values for a variable list from `DATA`, starting at the saved <DataPointer>.
;; In: decimal = clear
;; See: <AssignVariableList>, <AssignVariableList::SearchData>, <Statements::Restore>
;; Also: READ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Read = $BC02

.endscope


;; Starts an `INPUT` variable list with X/Y pointing to its input buffer.
;;
;; It sets A to `INPUT_MODE_INPUT`: with `LDA` where the buffer is outside page zero, or from Y where it is in page
;; zero.
;; In: X = cursor low byte, Y = cursor high byte (zero for a page-zero buffer)
;; Also: INPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignInputList = $BC09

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
AssignVariableList = $BC0B

.scope AssignVariableList

;; Resolves the next variable, then switches from the variable list to the saved input cursor.
;; Also: INLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextVariable = $BC11

;; Continues `READ` at the next `DATA` statement or obtains another `INPUT` line.
;; Also: QDATA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEmpty = $BC3D

;; Reads a line with <PromptAndInputLine>.
;; Also: GETNTH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAnotherLine = $BC46

;; Sets <TextPointer> to X/Y.
;; Also: DATBK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetCursor = $BC49

;; Starts conversion of the next string or numeric value at the input cursor.
;; Also: DATBK1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $BC4D

;; Sets quote delimiters, or colon and comma delimiters for an unquoted string.
;; Also: SETQUT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDelimiters = $BC61

;; Uses the current text position as the start of an unquoted or single-character `GET` string.
;; In: A = ending delimiter, TextPointer = first character
;; Also: RESETC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringAtCursor = $BC6D

;; Builds and assigns a string from the input cursor.
;;
;; Carry set skips an opening quote; carry clear starts at the current character. <Strings::FromTextUntil> makes
;; the descriptor, <SetTextPointer> advances the input cursor, and <AssignString> assigns the result.
;; In: A = ending delimiter, TextPointer = text position, carry = set to skip a quote, decimal = clear
;; Also: NOWGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MakeString = $BC6E

;; Text address in A/Y: makes and assigns the string.
;; Also: NOWGE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $BC79

;; Converts and assigns a numeric value, including integer variables.
;; Also: NUMINS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertNumber = $BC85

;; Validates the input terminator and restores the variable-list cursor.
;;
;; A zero or colon is accepted by <GetCurrentCharacter>'s zero flag; a comma is also accepted. Otherwise the
;; platform's malformed-input handler decides whether to retry or report an error.
;; Also: STRDN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckTerminator = $BC8D

;; Saves the input cursor, returns to the variable list and continues after a comma.
;; Also: TRMOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminatorOk = $BC99

;; Searches forward for a `DATA` statement, remembering each new line number in <DataLine>.
;;
;; <FindStatementEnd> skips statements, including quoted colons. A zero high byte in the next line link reports
;; OUT OF DATA.
;; See: <AssignVariableList::NextValue>
;; Also: DATLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchData = $BCB4

;; Reads the statement's first token and loops until it is `DATA`.
;; Also: NOWLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatement = $BCCD

;; Saves `READ`'s cursor or warns about extra terminal `INPUT` characters.
;;
;; Channel input suppresses the warning. A zero at the input cursor needs no warning.
;; Also: VAREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListDone = $BCDA

;; Prints EXTRA IGNORED when input remains, except on a PET's input channel.
;; Also: VARY0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckExtra = $BCE5

;; Returns.
;; Also: INPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BCF6

.endscope


;; Zero-terminated warning for extra terminal `INPUT` values.
;; Also: EXIGNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtraIgnoredMessage = $BCF7

;; Zero-terminated prompt for retrying malformed terminal `INPUT`.
;; Also: TRYAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryMessage = $BD07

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
Next = $BD19

.endscope

.scope Statements continued
.scope Next

;; NEXT names a variable: <FindVariable>; the comma path jsr's here for the next variable.
;; Also: GETFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithVariable = $BD1F

;; <AssignedVariable> = A/Y (Y = 0: any), <FindForFrame>; no frame: NEXT WITHOUT FOR.
;; Also: STXFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFrame = $BD22

;; With zero set, relays to <RequireType::ToError>, as for NEXT WITHOUT FOR (offset 0) and for `READ`'s input
;; path (<AssignVariableList>), which branches here with `beq`; with zero clear, falls into <AddStep>. Where the
;; build passes `jumpToError` (the VIC-20 and the 64), only those paths come here, and it jumps to
;; <ReportError>.
;; Also: ERRGO5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $BD2D

;; Sets the stack to the frame, adds `ForFrame::STEP` to the variable, stores, compares with `ForFrame::LIMIT`
;; signed by STEP_SIGN.
;; Also: HAVFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddStep = $BD2F

;; Jumps to the continuation.
;; Also: NEWSGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNextStatement = $BD6F

;; Removes the frame (adds `FOR_FRAME_SIZE`); a comma continues with the next variable.
;; Also: LOOPDN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndLoop = $BD72

.endscope
.endscope


;; Evaluates an expression and requires its result to be numeric.
;; In: TextPointer = first character of the expression
;; Out: Fac = numeric result, TextPointer = terminating character
;; Errors: TYPE MISMATCH for a string
;; Also: FRMNUM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateNumber = $BD84

;; Requires the current expression result to be numeric.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a string
;; Also: CHKNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireNumber = $BD87

;; Requires the current expression result to be a string.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a number
;; Also: CHKSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireString = $BD89

;; Checks the result type selected by carry without changing <ValueType>.
;; In: carry = set for string or clear for numeric, ValueType = result type
;; Out: carry = selected type on success
;; Errors: TYPE MISMATCH if the types differ
;; Entry:
;;   ToError = jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its
;;     `jumpToError` (the VIC-20 and the 64)
;; Also: CHKVAL (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireType = $BD8A

.scope RequireType

;; Returns.
;; Also: CHKOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BD90

;; A string result: succeeds only with carry set.
;; Also: DOCSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsString = $BD91

;; Reports `TYPE MISMATCH`: loads its error offset into X and jumps on to the error handler.
;; Also: CHKERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mismatch = $BD93

;; Jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its `jumpToError`
;; (the VIC-20 and the 64).
;; Also: ERRGO4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $BD95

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
EvaluateExpression = $BD98

.scope EvaluateExpression

;; Decrements <TextPointer>'s low byte so the first operand's character is reread; starts with precedence 0.
;; Also: FRMEV1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BackUpLow = $BD9E

;; Pushes the precedence and mask, checks stack room and evaluates the next operand.
;; Also: LPOPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperand = $BDA3

;; Rereads the character after an operand; <Strings::Concatenate> jumps back here.
;; Also: TSTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperator = $BDB2

;; Accumulates the less-than, equal and greater-than signs into <OperatorMask>; a repeated one is a syntax
;; error.
;; Also: LOPREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextRelation = $BDB5

;; No more relations: finishes a relation, ends without an operator, or picks the arithmetic operator (`+` on
;; strings jumps to <Strings::Concatenate>).
;; Also: ENDREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndRelations = $BDD1

;; Compares the pending precedence with the new operator's in <OperatorTable>.
;; Also: QPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComparePrecedence = $BDEA

;; The new operator binds tighter: keeps the pending precedence on the stack.
;; Also: DOPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DeferOperator = $BDF3

;; Pushes the operation at Y and evaluates its operand; <ApplyPrefixOperator> jumps here for unary minus and
;; NOT.
;; Also: NEGPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Prefix = $BDF4

;; Combines the relation mask with the operand type and backs up <TextPointer>.
;; Also: FINREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishRelation = $BE01

;; Decrements <TextPointer>'s low byte and selects the relational operator's table entry.
;; Also: FINRE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationBackUpLow = $BE0B

;; After an operation's handler returns: compares precedence with the operator at <OperatorPointer>.
;; Also: QPREC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAfterPrefix = $BE13

;; Pushes the operator's dispatch address and <Fac> with its precedence, then evaluates the next operand.
;; Also: DOPRE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperation = $BE1A

;; Jumps to <SyntaxError>.
;; Also: SNERR5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $BE2A

;; Saves the current <Fac> and operator precedence for a pending operation.
;; Also: PUSHF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperand = $BE2D

;; Saves the sign in A and rounded <Fac> on the stack, then returns through <Pointer1>.
;;
;; Where `carryReturn` is 0 (AppleSoft, BASIC 1 and 2), only the return address's low byte is incremented, so a
;; call whose return address ends in $FF returns a page early; where it is 1 (BASIC 4), the increment carries.
;; Also: PUSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushSignedFac = $BE32

;; Saves the rounded <Fac> on the stack without pushing its sign, then jumps through <Pointer1>.
;;
;; `FOR` sets <Pointer1> to its continuation before entering here; <PushSignedFac> takes it from the return
;; address.
;; Also: FORPSH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushFac = $BE41

;; End of the expression: sets Y to $FF and pulls the pending precedence.
;; Also: QOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoOperator = $BE56

;; Precedence 0 means no pending operation: returns the result.
;; Also: QOPGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDone = $BE59

;; A relation's precedence skips the numeric check, so strings compare; others require a number.
;; Also: QCHNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckOperands = $BE5B

;; Saves Y in <OperatorPointer>.
;; Also: UNPSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveOperator = $BE62

;; Pulls the mask into <RelationMask> and the stacked operand into the argument register, setting <ResultSign>.
;; Also: PULSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopOperand = $BE64

;; Loads <FacExponent> (sets the flags) before the RTS that dispatches to the operator or returns.
;; Also: QOPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $BE7E

;; Returns into the operator routine whose address was pushed, or to the caller.
;; Also: UNPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $BE80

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
EvaluateOperand = $BE81

.scope EvaluateOperand

;; Reads the next character; a unary plus comes back here.
;; Also: EVAL0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $BE85

;; Jumps to <Float::ReadNumber> for a digit or decimal point.
;; Also: EVAL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToParseNumber = $BE8A

;; Not a digit: a letter goes to the vendor's variable operand, <EvaluateVariable>, and where `piToken` is 1 the
;; `PI` token loads pi.
;; Also: EVAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotDigit = $BE8D

;; Five-byte floating-point approximation of pi used by the PI token.
;; Also: PIVAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pi = $BEA0

;; Checks for a decimal point, the minus and plus tokens and a quote.
;; Also: QDOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $BEA5

.endscope


;; Builds a descriptor for the quoted literal at <TextPointer> and advances past it.
;; In: TextPointer = the opening quote, carry = set (as the comparison that found the quote leaves it), so that
;;   adding it skips the quote
;; Also: STRTXT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadQuotedString = $BEB5

.scope ReadQuotedString

;; Text address in A/Y (carry from the quote added): makes the string and sets <TextPointer>.
;; Also: STRTX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $BEBE

.endscope


;; An operand starting with a token: `NOT` goes to <ApplyPrefixOperator> with its table entry, others to
;; <EvaluateFunctionOperand>.
;; In: A = the token
;; Also: EVAL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateTokenOperand = $BEC4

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
Not = $BECC

.endscope


;; An operand starting with a token other than `NOT`: `FN` goes to <Functions::Fn>, a function token to
;; `functionEntry`, and any other token to <EvaluateParenthesized>, which requires a parenthesis.
;; In: A = the token
;; Also: EVAL4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateFunctionOperand = $BEDB

;; Requires an opening parenthesis, evaluates an expression, and requires the closing parenthesis.
;; Out: Fac = the value, ValueType = its type, A = the character after the parenthesis
;; Errors: SYNTAX for a missing parenthesis, and those of <EvaluateExpression>
;; Also: PARCHK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateParenthesized = $BEE9

;; Requires and consumes a closing parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `)`
;; Also: CHKCLS (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCloseParenthesis = $BEEF

;; Requires and consumes an opening parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `(`
;; Also: CHKOPN (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckOpenParenthesis = $BEF2

;; Requires and consumes a comma.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not a comma
;; Also: CHKCOM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckComma = $BEF5

;; Requires the character in A at <TextPointer>, then advances to the next character.
;; In: A = the character required
;; Out: A = the next character, as <GetNextCharacter> returns it, with its carry and zero
;; Errors: SYNTAX if the character does not match
;; Also: SYNCHR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCharacter = $BEF7

.scope CheckCharacter

;; Jumps to <GetNextCharacter> after a match.
;; Also: CHRGO5 (M6502)
ToGetNextCharacter = $BEFD

.endscope


;; Reports a syntax error.
;; Errors: SYNTAX
;; Also: SNERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
SyntaxError = $BF00

;; Selects the unary-minus entry of <OperatorTable> and falls into <ApplyPrefixOperator>.
;; Also: DOMIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMinus = $BF05

;; Drops <EvaluateOperand>'s return address and jumps to <EvaluateExpression::Prefix> with Y = the operator's table
;; offset.
;; Also: GONPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyPrefixOperator = $BF07

;; The byte that adjusts the $B000 chip's checksum; nothing reads it.
;; Also: CKSUMB (HV4, HV4R)
InterpreterChecksum = $BF0C

;; BASIC 4's variable operand: jumps over the patch area to <EvaluateVariableBody>. The shared evaluator branches
;; here, as it does to the other builds' own <EvaluateVariable>, so the patches can grow without moving its target.
;;
;; ISVAR is here because the overlay puts it here, and it cites, by the lineage rule, every bibliography document
;; naming Microsoft's ISVAR; BASIC 4's own documents (CBM4S79, HV4, HV4R) put the label on the lookup itself,
;; which in HV4 and HV4R is the code the trampoline jumps to.
;; Also: ISVAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateVariable = $BF0D

;; The revised chip's test of whether a string is the disk status (`DS$`), for <FindStringLink>: `DS$` must be
;; nonempty as well as at the same address, so a string that later takes the released buffer's address is
;; linked.
;; In: A = the string's address (high byte), X = its low byte
;; Also: ADJDS (UNKN), PATCHG (HV4R)
TestStatusString = $BF10

.scope TestStatusString

;; `DS$` is empty: pulls the high byte back.
;; Also: ADJDS2 (UNKN), PATH0 (HV4R)
NoStatus = $BF1D

;; Not `DS$`: jumps on to <FindStringLink::AddLength>.
;; Also: ADJDS3 (UNKN), PATH1 (HV4R)
ToAddLength = $BF1E

.endscope


;; The revised chip's statement fetch: gets the next character, and gives SYNTAX ERROR for the `PI` token,
;; which the original chip's <DispatchStatement> takes past the disk statements to an entry beyond the end of
;; <StatementTable>.
;; Out: A = the character, as <GetNextCharacter> leaves it, with its flags from <GetCurrentCharacter>
;; Errors: SYNTAX for `PI` as a statement
;; Also: GONEGT (UNKN), PATCHH (HV4R)
FetchStatementCharacter = $BF21

.scope FetchStatementCharacter

;; Jumps on to <GetCurrentCharacter>, which reloads the character and sets its flags.
;; Also: GONEG1 (UNKN)
ToGetCurrentCharacter = $BF2B

.endscope


;; The revised chip's handling of a blank `INPUT` line: from the keyboard it stops the program; from a file it
;; reads the next line, or at the file's end goes on to assign the empty line.
;; In: CurrentChannel = the input channel, 0 for the keyboard
;; Also: INPNUL (UNKN), PATCHI (HV4R)
HandleBlankInput = $BF2E

.scope HandleBlankInput

;; From a file: at its end, the empty line is assigned; otherwise the next line is read.
;; Also: INPNU1 (UNKN)
FromFile = $BF35

;; Jumps on to <AssignInputList>.
;; Also: INPNU2 (UNKN)
ToInputContinue = $BF3E

.endscope


;; BASIC 4's variable lookup beyond its patch area, which its trampoline reaches: looks up the variable operand
;; with <FindVariable> and falls into <LoadVariableValue>.
;; Also: ISVAR1 (UNKN)
EvaluateVariableBody = $BF8C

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
LoadVariableValue = $BF8F

.scope LoadVariableValue

;; `DS$` returns the disk-status string, reading it from the drive if it is empty.
;; Also: ISVDS (CBM4S79, HV4, HV4R)
DiskStatusString = $BFC1

;; Returns with a string's descriptor address in <FacMantissa3> and <FacMantissa4>.
;; Also: STRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $BFD3

;; Loads an integer variable through <FacMantissa3> and converts it to floating point.
;; For a real variable it returns nothing: the code after it, in the vendor's file, loads the value.
;; In: IntegerType = negative for an integer variable, FacMantissa3 = the value's address (low byte),
;;   FacMantissa4 = its high byte
;; Out: Fac = numeric value for an integer variable
;; Also: GOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadNumericVariable = $BFD4

.endscope

.scope LoadVariableValue continued
.scope LoadNumericVariable

;; A real variable: goes on into the vendor's code that loads it.
;; Also: GOOOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotInteger = $BFE5

.endscope
.endscope

.scope LoadVariableValue continued

;; Reads the disk status with <KernalReadDiskStatus> only if its descriptor is empty.
;; Also: CHKDS (CBM4S79, HV4, HV4R)
EnsureDiskStatus = $BFFC

;; Copies the jiffy clock into <Fac> with interrupts off.
;; Also: GETTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadClock = $C003

;; `ST` returns the channel status as a number; BASIC 1's editor-ROM `RouteNumericVariable` enters here.
;; Also: QSTATV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MatchStatus = $C00F

;; `DS` returns the disk status's first two digits as a number.
;; Also: QDSAV (CBM4S79, HV4, HV4R)
DiskStatusNumber = $C01C

;; Moves the real variable into <Fac>; BASIC 1's editor-ROM `RouteNumericVariable` enters here too.
;; Also: GOMOVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFloat = $C040

.endscope


;; Parses a built-in function's arguments and dispatches through <FunctionTable>.
;;
;; The string slicing functions take a string and a byte argument; their descriptors and arguments are
;; stacked for the callee. Ordinary functions take one parenthesized expression.
;; Also: ISFUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CallFunction = $C047

.scope CallFunction

;; Ordinary function: evaluates the parenthesized argument.
;; Also: OKNORM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OneArgument = $C071

;; Stores the routine's address from <FunctionTable> in <FunctionJump>, calls it, then requires a numeric
;; result.
;; Also: FINGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dispatch = $C076

.endscope

.scope Operators continued

;; Computes OR on the numeric argument and <Fac>.
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
;; Also: OROP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Or = $C086

.endscope

.scope Commodore continued

;; Inherit: <Operators::And>
;; Also: ANDOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AndOperator = $C089

.endscope

.scope Operators continued

;; Computes signed 16-bit AND on the numeric argument and <Fac>.
;;
;; Its old name names a different routine in each vendor's builds, so each vendor's historical names file gives
;; it (Basic.md E4).
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
And = $C089

.endscope


;; Compares numeric or string operands and applies the relation mask.
;; In: carry = set for an argument string or clear for a number, ValueType = accumulator type,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Errors: TYPE MISMATCH if the operand types differ
;; See: <ApplyRelation::CompareStrings>, <Float::Compare>
;; Also: DOREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyRelation = $C0B6

.scope ApplyRelation

;; Compares bytes up to the shorter string's length, then compares lengths if needed.
;; In: ArgMantissa3 = the low byte of the argument's descriptor address, ArgMantissa4 = its high byte,
;;   FacMantissa3 = the low byte of the accumulator's descriptor address, FacMantissa4 = its high byte,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Also: STRCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareStrings = $C0CE

;; Stores the length order (0, 1, $FF) for equal prefixes.
;; Also: STASGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLengthOrder = $C0F6

;; Counts down the shorter length; at its end uses the length order.
;; Also: NXTCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $C0FB

;; Turns the order in X into the carry form <ApplyRelation::ApplyMask> expects.
;; Also: QCOMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberResult = $C101

;; Compares one byte of each string.
;; Also: GETCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareByte = $C106

;; Maps the order to a relation bit and masks it with <RelationMask>.
;; Also: DOCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMask = $C112

;; Jumps on to <Float::ConvertSignedByte> with the result.
;; Also: GOFLOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToConvertSignedByte = $C11B

.endscope

.scope Statements continued

;; Consumes the comma between arrays in a `DIM` statement, then dimensions the next array.
;; Errors: SYNTAX if no comma follows
;; Also: DIM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DimNextArray = $C11E

;; Dimensions each array in a comma-separated `DIM` statement.
;;
;; The nonzero character in X becomes <Dimensioning>, which tells the variable search to create arrays with the
;; supplied bounds and to reject an array that already exists.
;; In: A = the first character of the array's name
;; Also: DIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dim = $C121

.endscope

.scope Statements continued
.scope Dim

;; Calls <FindVariable::WithDimensionFlag>, which creates the array.
;; Also: DIM1 (M6502)
DefineArray = $C122

;; Rereads the current character; a non-terminator goes back to <Statements::DimNextArray>.
;; Also: DIMCON (M6502)
CheckMore = $C125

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
FindVariable = $C12B

.scope FindVariable

;; Starts with A = first character and X = dimension flag.
;; Also: PTRGT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithDimensionFlag = $C130

;; Starts with A = first character, retaining the current dimension flag.
;; Also: PTRGT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepDimensionFlag = $C132

;; Jumps to <SyntaxError> for a bad first character or a forbidden `%`.
;; Also: INTERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $C13C

;; Clears <ValueType> and <IntegerType> and reads the second character.
;; Also: PTRGT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValidFirst = $C13F

;; Keeps a letter or digit as the second name character.
;; Also: ISSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondCharacter = $C14F

;; Consumes further letters and digits.
;; Also: EATEM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipRest = $C150

;; `$` makes a string: sets <ValueType> and the second byte's bit 7.
;; Also: NOSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSuffix = $C15A

;; `%` makes an integer (a syntax error where subscripts are not allowed) and sets both bytes' bit 7.
;; Also: NOTSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckInteger = $C164

;; Sets bit 7 of the second name byte and consumes the suffix.
;; Also: TURNON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MarkSecond = $C174

;; Stores the second byte and compares the next character, ORed with <SubscriptMode>, with `(`.
;; Also: STRNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSubscript = $C17B

;; Stores the entry pointer's high byte (start, and on a page crossing).
;; Also: STXFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEntryHigh = $C18F

;; Stores the low byte; at <ArraysStart> the name is not found.
;; Also: LOPFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $C191

;; Compares both name bytes with <VariableName>.
;; Also: LOPFN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $C19B

.endscope

.scope Commodore continued

;; Inherit: <FindVariable::SecondMismatch>
;; Also: NXTPTR (CBM4S79, HV4, HV4R)
SecondNameMismatch = $C1AB

.endscope

.scope FindVariable continued

;; The second byte differs: restores Y.
SecondMismatch = $C1AB

;; Steps past an entry and loops.
;;
;; Only a table that wrapped past $FFFF would fall out of the routine, into the code after it.
;; Also: NOTIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $C1AC

.endscope


;; Tests whether A holds an uppercase letter, $41 through $5A.
;;
;; The two subtractions take $5B and then $A5 from the character, $100 in all, so A comes back unchanged.
;; In: A = character, decimal = clear
;; Out: carry = set for A through Z, clear otherwise
;; Keeps: A, X, Y
;; Also: ISLETC (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsLetter = $C1B6

.scope IsLetter

;; Returns; a character below `A` branches here.
;; Also: ISLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C1BF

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
NotFound = $C1C0

;; Returns the address of the shared zero without allocating a variable.
;;
;; BASIC 1 and AppleSoft place two zero bytes here. BASIC 2 and 4 use bytes within <Float::Half> instead.
;; Out: A = low address, Y = high address
;; Also: LDZR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnZero = $C1C6

;; Rejects the names the PET reserves, and returns the zero for `TI$`; other names fall into <Create>.
;;
;; Where `clockNames` is 1 (the PET), `TI` is rejected with a syntax error and `TI$` gets the zero; where
;; `statusName` is 1 (the PET), `ST`; where `diskNames` is 1 (BASIC 4), `DS` and `DS$`. In AppleSoft it is empty.
;; In: VariableName = encoded name, Y = 0
;; Errors: SYNTAX for a reserved name
;; Also: NOTEVL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckReservedName = $C1CB

.endscope

.scope Variables continued
.scope CheckReservedName

;; Jumps to <SyntaxError> for a reserved name.
;; Also: GOBADV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $C1DB

;; Checks for `ST`.
;; Also: QSTAVR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatus = $C1DE

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::CheckReservedName::CheckDiskStatus>
;; Also: QDSVAR (CBM4S79, HV4, HV4R)
CheckDiskStatusName = $C1E6

.endscope

.scope Variables continued
.scope CheckReservedName continued

;; Checks for `DS` and `DS$`.
CheckDiskStatus = $C1E6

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
Create = $C1F2

.endscope

.scope Variables continued
.scope Create

;; Stores the arrays' new end and moves them.
;; Also: NOTEVE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetNewEnd = $C208

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::NextArray>
;; Also: ARYVA2 (CBM4S79, HV4, HV4R)
CreateNextArray = $C21C

.endscope

.scope Variables continued
.scope Create continued

;; Adjusts back-links for live strings in arrays moved to make room for a scalar.
;;
;; String descriptors are three bytes. For a nonempty string, the descriptor address is stored immediately
;; after its characters. If that back-link address is at or above <StringsBottom>, its value is increased by
;; the entry's seven bytes.
;; Numeric arrays, empty strings and back-links below <StringsBottom> are left alone.
;; In: ArrayPointer = first moved array, ArraysEnd = end of array storage, decimal = clear
NextArray = $C21C

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::CheckArraysEnd>
;; Also: ARYVA3 (CBM4S79, HV4, HV4R)
CreateCheckArraysEnd = $C220

.endscope

.scope Variables continued
.scope Create continued

;; Stops at <ArraysEnd>.
CheckArraysEnd = $C220

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::ReadArray>
;; Also: ARYVGO (CBM4S79, HV4, HV4R)
CreateReadArray = $C228

.endscope

.scope Variables continued
.scope Create continued

;; Advances <ArrayPointer> past the array and, for a string array, points <Pointer1> at its first element.
ReadArray = $C228

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::ScanElements>
;; Also: ARYGET (CBM4S79, HV4, HV4R)
CreateScanElements = $C259

.endscope

.scope Variables continued
.scope Create continued

;; Stops at the array's end.
ScanElements = $C259

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::CheckElement>
;; Also: GOGO (CBM4S79, HV4, HV4R)
CreateCheckElement = $C263

.endscope

.scope Variables continued
.scope Create continued

;; Skips an empty string or one below <StringsBottom>.
CheckElement = $C263

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::MoveLink>
;; Also: GOGO1 (CBM4S79, HV4, HV4R)
CreateMoveLink = $C281

.endscope

.scope Variables continued
.scope Create continued

;; Adds the entry's seven bytes to the back-link after the string's characters.
MoveLink = $C281

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::Advance>
;; Also: DVARTS (CBM4S79, HV4, HV4R)
CreateAdvance = $C290

.endscope

.scope Variables continued
.scope Create continued

;; Steps <Pointer1> to the next descriptor.
Advance = $C290

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Variables::Create::WriteEntry>
;; Also: ARYDON (CBM4S79, HV4, HV4R)
CreateWriteEntry = $C29D

.endscope

.scope Variables continued
.scope Create continued

;; Back-links done: writes the new entry.
WriteEntry = $C29D

.endscope
.endscope

.scope Variables continued

;; Returns the value address two bytes after the scalar entry at <SourceStart>.
;; In: SourceStart = scalar entry address, decimal = clear
;; Out: A = low value address, Y = high value address, VariablePointer = value address
;; Also: FINPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueAddress = $C2B9

.endscope

.scope Variables continued
.scope ValueAddress

;; Stores <VariablePointer> and returns.
;; Also: FINNOW (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $C2C3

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
ElementsStart = $C2C8

.endscope

.scope Variables continued
.scope ElementsStart

;; Stores <ArrayPointer> and returns.
;; Also: JSRGM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $C2D4

.endscope
.endscope


;; The packed -32768 that <FacToInteger> compares with <Fac>: a four-byte prefix, or all five bytes where the build
;; passes `fifthByte` (the VIC-20 and the 64).
;;
;; <Float::Compare> reads five bytes: without `fifthByte` the fifth is the $20 JSR opcode at <EvaluateSubscript>, not a
;; zero byte; `fifthByte` gives it a zero of its own.
;; Also: N32768 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinimumInteger = $C2D9

;; Evaluates the next subscript and converts it to a nonnegative integer.
;;
;; <GetNextCharacter> advances to the expression before the selected evaluator is called.
;; In: TextPointer = character immediately before the expression
;; Out: ArrayIndex = integer subscript, high byte first in <FacMantissa3>/<FacMantissa4>
;; Errors: TYPE MISMATCH if the selected evaluator or <FacToNonnegativeInteger> checks the type and the result is a
;;   string, ILLEGAL QUANTITY if <FacToNonnegativeInteger> rejects the value
;; See: <FacToNonnegativeInteger>
;; Also: INTIDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateSubscript = $C2DD

;; Converts a nonnegative <Fac> to an integer.
;;
;; When selected, the type check runs before the sign check. Otherwise the caller must supply a numeric result.
;; A set sign bit is rejected even when the exponent is zero.
;; In: Fac = numeric result, ValueType = result type when the type check is selected
;; Out: FacMantissa3 = the integer's high byte, FacMantissa4 = its low byte
;; Errors: TYPE MISMATCH if the selected type check rejects a string, ILLEGAL QUANTITY if negative or too large
;; See: <FacToInteger>
;; Also: POSINT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacToNonnegativeInteger = $C2E3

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
FacToInteger = $C2EA

.scope FacToInteger

;; A nonzero result (Compare unequal, or <FacSign> negative) goes to ILLEGAL QUANTITY.
;; Also: NONONO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FailUnlessEqual = $C2F7

;; Converts <Fac> without checking its type, sign or range.
;; See: <Float::ToLongInteger>
;; Also: QINTGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToLongInteger = $C2F9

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
FindArray = $C2FC

.endscope

.scope Variables continued
.scope FindArray

;; Evaluates one subscript and swaps it under the saved flags on the stack; loops while a comma follows.
;; Also: INDLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $C306

;; Points <SourceStart> at the next array header and stops at <ArraysEnd>.
;; Also: LOPFDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $C347

;; Compares the header's two name bytes with <VariableName>.
;; Also: LOPFDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $C353

;; Adds the header's length to <SourceStart>; on an address carry falls into <BadSubscriptError>, which a table
;; that ends below $FFFF never reaches.
;; Also: NMARY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextArray = $C362

.endscope
.endscope


;; Reports a bad subscript.
;;
;; It loads the error and skips <IllegalQuantityError>'s load with a `BIT`.
;; Errors: BAD SUBSCRIPT
;; Also: BSERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BadSubscriptError = $C370

;; Reports ILLEGAL QUANTITY.
;; Errors: ILLEGAL QUANTITY
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with
;;   `REDIM'D ARRAY`
;; Also: FCERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IllegalQuantityError = $C373

.scope IllegalQuantityError

;; Jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with `REDIM'D ARRAY`.
;; Also: ERRGO3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $C375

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
ArrayFound = $C378

;; Builds an array descriptor and clears its values after checking that the allocation fits.
;;
;; <Statements::Dim> supplies each upper bound; implicit arrays use 11 elements per dimension. <MultiplyByBound>
;; checks for overflow while multiplying the dimensions by the element size. <Statements::Dim> returns after
;; allocation; a normal reference continues into <ElementAddress> to find the requested element.
;; In: SourceStart = where the header goes (<ArraysEnd>), Counter = the number of subscripts on the stack
;; Errors: OUT OF MEMORY when the array does not fit; for an element reference, then BAD SUBSCRIPT for a
;;   subscript out of bounds
;; Also: NOTFDD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CreateArray = $C38C

.endscope

.scope Variables continued
.scope CreateArray

;; Element size so far: 5, minus 1 if the first name byte has bit 7 set; now tests the second byte.
;; Also: NOTFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $C39F

;; Saves the element size (5, 3 or 2) in <LinearIndex> and writes the dimension count.
;; Also: STOMLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSize = $C3A8

;; Takes the next bound: 11 by default, or the stacked DIM subscript plus one.
;; Also: LOPPTA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDimension = $C3B1

;; Writes the bound high byte first and multiplies it into the running size.
;; Also: NOTDIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreBound = $C3C1

;; Checks the new <ArraysEnd> with <CheckFreeMemory> and stores it, then clears the values page by page.
;; Also: GREASE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRoom = $C3E4

;; Zeroes the bytes of one page of values downward.
;; Also: ZERITA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $C3F3

;; Moves <ArrayPointer> down a page and counts pages, then writes the header's length.
;; Also: DECCUR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $C3F8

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
ElementAddress = $C415

.endscope

.scope Variables continued
.scope ElementAddress

;; Pops the next subscript into <ArrayIndex> and compares it with the bound, high byte first.
;; Also: INLPNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $C41D

;; Jumps to <BadSubscriptError> for a subscript at or above its bound.
;; Also: BSERR7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToBadSubscriptError = $C433

;; Jumps to <ReportOutOfMemory>; <CreateArray> and <MultiplyUnsigned> branch here on overflow.
;; Also: OMERR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOutOfMemoryError = $C436

;; High byte below the bound: skips the bound's low byte.
;; Also: INLPN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipLow = $C439

;; Multiplies the index so far by this dimension's bound and adds the subscript's low byte.
;; Also: INLPN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InBounds = $C43A

;; Adds the subscript's high byte and counts down the dimensions.
;; Also: ADDIND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSubscript = $C44B

;; Element size so far from the first name byte; now tests the second.
;; Also: NOTFL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $C45C

;; Multiplies the linear index by the element size and adds <ArrayPointer> to give <VariablePointer>.
;; Also: STOML1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleBySize = $C462

;; Returns; <CreateArray> (for DIM) and <RejectDirectMode> branch here as the nearest `RTS`.
;; Also: DIMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C476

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
MultiplyByBound = $C477

;; Multiplies <LinearIndex> by A:<Addend>, with A holding the high byte.
;;
;; This entry likewise consumes <LinearIndex>, leaving it zero on successful return.
;; In: A = high multiplier byte, Addend = low multiplier byte, LinearIndex = multiplicand
;; Out: X = low product byte, A = high product byte, Y = high product byte
;; Errors: OUT OF MEMORY on 16-bit overflow
;; Uses: Addend, DigitCount, LinearIndex
;; Also: UMULTD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUnsigned = $C480

.endscope

.scope Variables continued
.scope MultiplyUnsigned

;; Doubles the partial product in X/Y and adds the multiplier when the bit shifted out of <LinearIndex> is set.
;; Also: UMULTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $C48A

;; Counts down <DigitCount>, once for each of the 16 bits, and loops to <NextBit>.
;; Also: UMLCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountBit = $C4A3

;; The routine's RTS; nothing branches here, and the label is kept for its old name.
;; Also: UMLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C4A7

.endscope
.endscope

.scope Functions continued

;; Collects unused strings and returns free space between <ArraysEnd> and <StringsBottom> in <Fac>.
;;
;; If the argument is a string, its temporary descriptor is released before collection. The 16-bit
;; difference is converted as a signed integer, so free space of 32768 bytes or more appears negative.
;; Also: FRE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fre = $C4A8

.endscope

.scope Functions continued
.scope Fre

;; Collects garbage and subtracts.
;; Also: NOFREF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $C4AF

.endscope
.endscope


;; Converts the signed 16-bit value in A:Y to floating point in <Fac>.
;; In: A = high byte, Y = low byte
;; Out: Fac = numeric result, ValueType = numeric
;; Also: GIVAYF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnSignedWord = $C4BC

.scope Functions continued

;; Returns the current text output column in <Fac>.
;; Also: POS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pos = $C4C9

.endscope


;; Converts the unsigned byte in Y to floating point in <Fac>.
;; In: Y = value
;; Out: Fac = numeric result, ValueType = numeric
;; Also: SNGFLT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnByte = $C4CB

;; Rejects a statement in direct mode.
;;
;; Where the undefined-function check tests the argument's high byte, `UndefinedFunction` follows inside the
;; routine: `FN` enters there to report UNDEF'D FUNCTION, and the direct-mode path's `BIT` skips its load.
;; Errors: ILLEGAL DIRECT when no program line is executing
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN`
;;     enters here
;; Also: ERRDIR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RejectDirectMode = $C4CF

.scope RejectDirectMode

;; Reports a call to a function with no definition.
;; Also: ERRGUF (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
UndefinedFunction = $C4D7

;; Jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN` enters here.
;; Also: ERRGO1 (M6502, HV1, HV1R)
ToError = $C4D9

.endscope

.scope Statements continued

;; Defines a single-argument numeric function from the rest of the current program statement.
;;
;; The function entry records the expression's text pointer and the argument variable's value pointer.
;; The formula is evaluated when called, not when defined.
;; Errors: ILLEGAL DIRECT in direct mode, TYPE MISMATCH for a string name or argument
;; Also: DEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Def = $C4DC

.endscope


;; Parses FN and its name, finding or creating the function's scalar entry.
;; Out: FunctionPointer = function entry value address
;; Also: GETFNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFunctionName = $C50A

.scope Functions continued

;; Calls a user-defined function with a numeric argument.
;;
;; The argument variable's old value and the caller's text pointer are saved on the stack. The function
;; expression is evaluated with the new argument, then both are restored. An undefined function is an error.
;; The early check tests the low byte of the argument variable's address for none, so it also takes a function
;; whose argument variable's address ends in $00 as undefined.
;; Out: Fac = function result
;; Also: FNDOER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fn = $C51D

.endscope

.scope Functions continued
.scope Fn

;; Pushes the argument variable's five bytes.
;; Also: DEFSTF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveArgument = $C541

.endscope
.endscope


;; Copies five stacked bytes into the destination at <FunctionPointer>.
;;
;; DEF uses this to install its text and argument pointers; <Functions::Fn> uses it to restore the argument value.
;; Also: DEFFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopToFunctionPointer = $C578

.scope PopToFunctionPointer

;; Returns.
;; Also: DEFRTS (M6502)
Done = $C58D

.endscope

.scope Commodore continued

;; Inherit: <Functions::Str>
;; Also: STRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Str = $C58E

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
Str = $C58E

.endscope

.scope Strings continued

;; Copies the text at <NumberBufferPrefix> to a temporary string through <Strings::FromText>.
;;
;; The text ends at a quote or zero. Unlike <Functions::Str>, this entry does not discard a return address.
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0, ValueType = string
;; Errors: OUT OF MEMORY or FORMULA TOO COMPLEX while making the result
;; Also: TIMSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromNumberBuffer = $C598

;; Allocates space for a result string, saving the current descriptor pointer in <DescriptorPointer>.
;; In: A = string length, FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte
;; Out: DescriptorPointer = original descriptor address, NewDescriptor = length and character address
;; Also: STRINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AllocateForFac = $C59E

;; Allocates space and builds a temporary descriptor without saving the previous descriptor.
;;
;; With the linked allocator, a zero-length descriptor has low address byte zero and the entry's Y as its
;; unused high byte. When reached through <Strings::AllocateForFac>, Y is the original <FacMantissa4>.
;; In: A = string length
;; Out: NewDescriptor = length and character address, A = the length, X = the address's low byte, Y = its high byte
;; Errors: OUT OF MEMORY if the string does not fit after collection
;; Also: STRSPA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Allocate = $C5A6

;; Builds a temporary string from text beginning at A:Y, stopping at a quote or zero.
;;
;; For a quoted literal the leading quote has already been consumed; a closing quote is skipped.
;; See: <Strings::FromTextUntil>
;; In: A = low text address, Y = high text address
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0,
;;   SecondStringPointer = position after a quote or at zero
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available, or OUT OF MEMORY while copying
;; Also: STRLIT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromText = $C5B0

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
FromTextUntil = $C5B6

.endscope

.scope Strings continued
.scope FromTextUntil

;; Reads characters until a terminator.
;; Also: STRGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scan = $C5C0

;; Sets carry to skip a closing quote.
;; Also: STRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtDelimiter = $C5CD

;; Clears carry: the terminator is not skipped.
;; Also: STRFI1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtZero = $C5D1

;; Stores the length and the end position in <SecondStringPointer>.
;; Also: STRFI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLength = $C5D2

;; Chooses copying by the text's page.
;; Also: STRST2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPage = $C5DE

;; Allocates and copies the text into string space.
;; Also: STRCP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CopyText = $C5E8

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
PushTemporary = $C5F3

.endscope

.scope Strings continued
.scope PushTemporary

;; Jumps to <ReportError> with the error in X; both allocators branch here with `OUT OF MEMORY`.
;; Also: ERRGO2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $C5FB

;; Stores the descriptor and advances <NextTemporary> and <LastTemporary>.
;; Also: PUTNW1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $C5FE

.endscope
.endscope

.scope Strings continued

;; Reserves string space below <StringsBottom>, with a two-byte link above the characters, collecting garbage once
;; if a nonempty request does not fit.
;;
;; A nonempty string gets a link containing its length followed by $FF, marking it as garbage until assignment.
;; Equality with <ArraysEnd> fits. A zero-length request returns at once with X = 0 and Y unchanged, without
;; changing <StringsBottom> or <NewString> or creating a link.
;; In: A = number of character bytes
;; Out: A = byte count after a successful check, X = low address for a nonempty string,
;;   Y = high address for a nonempty string, NewString = address for a nonempty string
;; Errors: OUT OF MEMORY if a nonempty request still does not fit after collection
;; Also: GETSPA (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReserveSpace = $C61D

.endscope

.scope Strings continued
.scope ReserveSpace

;; Returns at once for length 0, else computes the link address below <StringsBottom>.
;; Also: TRYAG2 (M6502, CBM4S79, HV4, HV4R)
Try = $C61F

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReserveSpace::BelowLink>
;; Also: TRYAG3 (CBM4S79, HV4, HV4R)
ReserveBelowLink = $C62D

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Saves the link address in <Pointer1> and subtracts the length. BASIC 4's documents give it Microsoft's old
;; name of the room check, so Commodore's historical names give it (Basic.md E4).
BelowLink = $C62D

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReserveSpace::CheckLinkedRoom>
;; Also: TRYAG4 (CBM4S79, HV4, HV4R)
ReserveCheckRoom = $C63A

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Compares the new bottom with <ArraysEnd>.
CheckLinkedRoom = $C63A

;; Writes the garbage link (length, $FF) and sets <NewString> and <StringsBottom>.
;; Also: STRFRE (M6502, CBM4S79, HV4, HV4R)
Take = $C644

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReserveSpace::Done>
;; Also: GETRTS (CBM4S79, HV4, HV4R)
ReserveReturn = $C65A

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Returns. BASIC 4's documents give it Microsoft's old name of the output routine's return, so Commodore's
;; historical names give it (Basic.md E3).
Done = $C65A

;; Collects once (`OUT OF MEMORY` if already collected) and retries.
;; Also: GARBAG (M6502, CBM4S79, HV4, HV4R)
Collect = $C65B

.endscope
.endscope

.scope Strings continued

;; Compacts the linked strings toward <MemoryTop> in one pass, and repairs their descriptors: BASIC 4's
;; <Strings::CollectGarbage>, by the classic collector's name (Basic.md E6).
;;
;; Every nonempty string in string space ends in a two-byte link. A live string's link holds its descriptor's
;; address; a garbage string's holds its length and then <GARBAGE_MARK>. Starting at <MemoryTop>, the collector
;; walks down through the strings by their links, skips the garbage, moves each live string below it up over the
;; gap, and points its descriptor at the new place. It does not scan the variables or the temporary descriptors,
;; so every string must have a valid link, even a temporary's. The allocator marks a new string as garbage until
;; an assignment links it to a variable, so a collection before then reclaims it while a temporary descriptor
;; still points at its old characters.
;; In: MemoryTop = the top of string space (exclusive), StringsBottom = the lowest string, decimal = clear
;; Out: StringsBottom = the new lowest string, NewString = the same
;; See: <Strings::CollectGarbage::LoadDescriptorAddress>
;; Also: GARBA2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectGarbage = $C66A

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Stops at <StringsBottom>, the last string.
;; Also: GLOOP (CBM4S79, HV4, HV4R)
NextString = $C67E

;; Lowers the destination past a link, unless a gap is open: then it still points at the link of the garbage
;; that opened the gap, whose place the next string kept takes.
;; Also: COL00 (CBM4S79, HV4, HV4R)
Examine = $C68A

;; Lowers the source past the link and tests it for garbage.
;; Also: COL00B (CBM4S79, HV4, HV4R)
ReadLink = $C693

;; Garbage: lowers the source past its characters, by the length in the link's low byte, and opens a gap.
;; Also: COL00A (CBM4S79, HV4, HV4R)
SkipGarbage = $C69E

;; A live string: loads its descriptor's address, and moves it only when a gap is open.
;; Also: COL01 (CBM4S79, HV4, HV4R)
LiveString = $C6A9

;; Moves a live string up over the gap: copies its link and characters to the destination, and points its
;; descriptor there; then, while live strings follow, goes on moving them.
;; Also: COL02 (CBM4S79, HV4, HV4R)
MoveString = $C6B2

;; Copies one character, the last first.
;; Also: GLOP1 (CBM4S79, HV4, HV4R)
CopyByte = $C6CE

;; Points the descriptor at the destination: Y = 2, then 1, for the address's high and low bytes.
;; Also: COL02B (CBM4S79, HV4, HV4R)
UpdateDescriptor = $C6D8

;; The next string while moving: garbage opens the gap again; a live string is moved at once.
;; Also: COL02A (CBM4S79, HV4, HV4R)
NextMoved = $C6F0

;; Jumps on to <Strings::CollectGarbage::Finish>.
;; Also: GRBEND (CBM4S79, HV4, HV4R)
ToFinish = $C700

;; A live string with no gap below it stays: both pointers go down past its characters.
;; Also: COL03 (CBM4S79, HV4, HV4R)
KeepString = $C703

;; Sets <StringsBottom> to <NewString>, the lowest string kept.
;; Also: ENDGRB (CBM4S79, HV4, HV4R)
Finish = $C716

;; Lowers the destination and then the source past a link.
;; Out: A = the source's low byte, Y = its high byte
;; Also: SKIP2 (CBM4S79, HV4, HV4R)
SkipLinks = $C71F

;; Lowers the source past a link.
;; Out: A = the source's low byte, Y = its high byte
;; Also: SKIP2A (CBM4S79, HV4, HV4R)
SkipSourceLink = $C724

;; Subtracts A from the source pointer.
;; In: A = the count
;; Out: A = the source's low byte, Y = its high byte
;; Keeps: X
;; Also: MOVPNT (CBM4S79, HV4, HV4R)
LowerSource = $C726

.endscope
.endscope

.scope Strings continued
.scope CollectGarbage continued
.scope LowerSource

;; Stores the new pointer.
;; Also: MOV00 (CBM4S79, HV4, HV4R)
Store = $C730

.endscope
.endscope
.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Subtracts A from the destination pointer.
;; In: A = the count
;; Out: A = the destination's low byte, Y = its high byte
;; Keeps: X
;; Also: MOVTOP (CBM4S79, HV4, HV4R)
LowerDestination = $C735

.endscope
.endscope

.scope Strings continued
.scope CollectGarbage continued
.scope LowerDestination

;; Stores the new pointer.
;; Also: MOV01 (CBM4S79, HV4, HV4R)
Store = $C73F

.endscope
.endscope
.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads <Pointer1> from the link at the source: the live string's descriptor's address.
;; Out: Pointer1 = the descriptor's address, Y = $FF, negative = set
;; Keeps: X
;; Also: SETINX (CBM4S79, HV4, HV4R)
LoadDescriptorAddress = $C744

.endscope
.endscope

.scope Strings continued
.scope CollectGarbage continued
.scope LoadDescriptorAddress

;; Copies one byte, the high first.
;; Also: SET00 (CBM4S79, HV4, HV4R)
NextByte = $C746

.endscope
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
Concatenate = $C74F

.endscope

.scope Strings continued
.scope Concatenate

;; Allocates the combined string and copies the two strings into it.
;; Also: SIZEOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LengthOk = $C76F

.endscope
.endscope

.scope Strings continued

;; Copies the characters described by <StringPointer> to <NewString>, from the last character to the first.
;; In: StringPointer = descriptor address, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, X = source low byte, Y = 0
;; See: <Strings::CopyFrom>, <Strings::CopyBytes>
;; Also: MOVINS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyString = $C78C

;; Copies A bytes from X:Y to <NewString> and advances the destination pointer.
;; In: A = length, X = source low byte, Y = source high byte, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, Y = 0
;; Keeps: X
;; See: <Strings::CopyBytes>
;; Also: MOVSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFrom = $C79A

;; Copies A bytes from <Pointer1> to <NewString> and advances the destination pointer.
;;
;; Bytes are copied in descending offset order, including across page boundaries. If the ranges overlap,
;; the destination must not start below the source. A zero length reads and writes no characters.
;; In: A = length, Pointer1 = source address, NewString = destination, decimal = clear
;; Out: A = destination low byte after the copy, Y = 0, NewString = destination after the copy
;; Keeps: X
;; Also: MOVDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyBytes = $C79E

.endscope

.scope Strings continued
.scope CopyBytes

;; Copies one byte downward.
;; Also: MOVLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $C7A2

;; Loops while bytes remain.
;; Also: QMOVE (M6502)
CheckMore = $C7A7

;; Adds the length to <NewString>.
;; Also: MVDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $C7AB

;; Returns.
;; Also: MVSTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C7B4

.endscope
.endscope

.scope Strings continued

;; Checks the <Fac> type, then releases its descriptor if it is the latest temporary.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; See: <Strings::ReleaseFac>, <Strings::ReleaseDescriptor>
;; Also: FRESTR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReleaseFacString = $C7B5

;; Releases the <Fac> string without checking its type.
;; In: FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte, decimal = clear
;; Out: A = length, X = character address low byte, Y = character address high byte, Pointer1 = character address
;; See: <Strings::ReleaseDescriptor>
;; Also: FREFAC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseFac = $C7B8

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
ReleaseDescriptor = $C7BC

.endscope

.scope Commodore continued

;; Inherit: <Strings::ReleaseDescriptor::CheckBottom>
;; Also: RES00 (CBM4S79, HV4, HV4R)
ReleaseCheckBottom = $C7DE

.endscope

.scope Strings continued
.scope ReleaseDescriptor

;; Stores the string's start and checks whether it is <StringsBottom>.
CheckBottom = $C7DE

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReleaseDescriptor::SkipLink>
;; Also: FRE01 (CBM4S79, HV4, HV4R)
ReleaseSkipLink = $C7F6

.endscope

.scope Strings continued
.scope ReleaseDescriptor continued

;; Raises <StringsBottom> past the second link byte.
SkipLink = $C7F6

;; Pulls the length back into A.
;; Also: FREPLA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreLength = $C7FC

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReleaseDescriptor::ReadDescriptor>
;; Also: FRE02 (CBM4S79, HV4, HV4R)
ReleaseReadDescriptor = $C7FE

.endscope

.scope Strings continued
.scope ReleaseDescriptor continued

;; Loads the length into A and the address into <Pointer1> and X/Y.
ReadDescriptor = $C7FE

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
ReleaseTemporary = $C811

.endscope

.scope Strings continued
.scope ReleaseTemporary

;; Returns; where `linkedRelease` is 1 (BASIC 4), <Strings::ReleaseDescriptor> branches here.
;; Also: FRERTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C821

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Chr>
;; Also: CHRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Chr = $C822

.endscope

.scope Functions continued

;; Returns `CHR$(n)`, a one-byte string containing the value of n.
;;
;; It discards the function dispatcher's return, so that <CallFunction> does not check for a number.
;; Errors: ILLEGAL QUANTITY if the argument cannot be converted to a byte
;; Also: CHR (M6502)
Chr = $C822

.endscope

.scope Functions continued
.scope Chr

;; Jumps to <Strings::PushTemporary>.
;; Also: RLZRET (M6502)
ToPushTemporary = $C833

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Left>
;; Also: LEFTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Left = $C836

.endscope

.scope Functions continued

;; Returns the leftmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: LEFT (M6502)
Left = $C836

;; Shared by `LEFT$`, `RIGHT$` and `MID$`: allocates the slice, releases the source and copies from its start
;; offset, then pushes the result as a temporary.
;; In: A = the start offset, X = the count, carry = clear to use them, set to take the whole string from offset
;;   0, DescriptorPointer = the source descriptor, Y = 0
;; Entry:
;;   CountInX = takes the count from X; <Mid> branches here
;;   CountInA = pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here
;; Also: RLEFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Slice = $C83C

.endscope

.scope Functions continued
.scope Slice

;; Pushes the start offset.
;; Also: RLEFT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStart = $C842

;; Takes the count from X; <Mid> branches here.
;; Also: RLEFT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInX = $C843

;; Pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here.
;; Also: RLEFT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInA = $C844

;; Copies the characters and pushes the result.
;; Also: PULMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Copy = $C85B

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Right>
;; Also: RIGHTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Right = $C862

.endscope

.scope Functions continued

;; Returns the rightmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: RIGHT (M6502)
Right = $C862

.endscope

.scope Commodore continued

;; Inherit: <Functions::Mid>
;; Also: MIDD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mid = $C86D

.endscope

.scope Functions continued

;; Returns `MID$(string, start [, length])`, with a one-based start and an optional length.
;;
;; A start beyond the end produces an empty string; a length extending past the end is shortened.
;;
;; Errors: ILLEGAL QUANTITY for a zero start
;; Also: MID (M6502)
Mid = $C86D

.endscope

.scope Functions continued
.scope Mid

;; Gets the descriptor and start with <Functions::SliceArguments>.
;; Also: MID2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveLength = $C87E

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
SliceArguments = $C897

;; Returns the length of a string in <Fac>.
;;
;; Where `sharedLenJump` is 1 (BASIC 1), <Asc> jumps to this routine's `ToFloat`, the jump to <ReturnByte>.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Len = $C8B2

;; Checks and releases a string, returning its length and character address for string functions.
;; Out: A = length, Y = length, zero = set for an empty string, X = 0, Pointer1 = character address,
;;   ValueType = numeric
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseArgument = $C8B8

;; Returns the first character's byte value in <Fac>.
;; Errors: TYPE MISMATCH if <Fac> is not a string, ILLEGAL QUANTITY for an empty string
;; Also: ASC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Asc = $C8C1

;; Jumps to <IllegalQuantityError>, shared by the string functions, <ConvertToByte> and the memory statements.
;; Also: GOFUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantityError = $C8CE

.endscope


;; Advances past the current character and reads a byte-valued numeric expression.
;; Also: GTBYTC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipAndEvaluateByte = $C8D1

;; Reads a byte-valued numeric expression.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it, TextPointer = terminating
;;   character
;; Errors: TYPE MISMATCH for a string, ILLEGAL QUANTITY if the value is outside the byte range
;; Also: GETBYT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateByte = $C8D4

;; Converts <Fac> to a nonnegative byte and refreshes the current text character.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it
;; Errors: ILLEGAL QUANTITY if the value is outside the byte range
;; Also: CONINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertToByte = $C8D7

.scope ConvertToByte

;; Jumps to <GetCurrentCharacter>.
;; Also: CHRGO2 (M6502)
ToGetCurrentCharacter = $C8E0

.endscope

.scope Functions continued

;; Converts the numeric prefix of a string to <Fac>; an empty string yields zero.
;;
;; The byte immediately after the counted characters must be writable. It is saved and replaced with zero for
;; <Float::ReadNumber>; on success, that byte and the caller's <TextPointer> are restored. An error from
;; <Float::ReadNumber> bypasses restoration.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: VAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Val = $C8E3

.endscope

.scope Functions continued
.scope Val

;; Saves the byte after the string, writes a terminator and parses the number.
;; Also: VAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEnd = $C903

.endscope
.endscope


;; Sets <TextPointer> from <SecondStringPointer>.
;;
;; After <Strings::FromTextUntil> that moves past the scanned text; after <Functions::Val> it restores the caller's
;; position.
;; Also: ST2TXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTextPointer = $C918

.scope SetTextPointer

;; Returns.
;; Also: VALRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C920

.endscope


;; Reads an address expression followed by a comma and a byte expression.
;;
;; The address is placed in <PokeAddress> before the byte is evaluated. A nested <Functions::Peek> can change it
;; when that entry is configured not to preserve <PokeAddress>.
;; Out: X = byte value, TextPointer = terminating character
;; See: <EvaluateNumber>, <ConvertToAddress>, <ReadCommaAndByte>
;; Also: GETNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAddressAndByte = $C921

;; Requires a comma and reads the following byte expression.
;;
;; Out: X = byte value, TextPointer = terminating character
;; See: <CheckComma>, <EvaluateByte>
;; Also: COMBYT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCommaAndByte = $C927

;; Converts <Fac> to a 16-bit address in <PokeAddress>.
;;
;; An exponent of $91 or more is rejected. When the sign check is selected, a set sign bit in <FacSign> is also
;; rejected; otherwise negative values are rounded down by <Float::ToLongInteger> and their low 16 bits wrap as an
;; address.
;; Out: PokeAddress = address, A = high byte, Y = low byte
;; Errors: ILLEGAL QUANTITY for an exponent or sign rejected by this configuration
;; Also: GETADR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ConvertToAddress = $C92D

.scope Functions continued

;; Returns the byte at the address in <Fac> as a floating-point number.
;;
;; Configurations either restore the previous <PokeAddress> or leave the read address there. With the optional ROM
;; guard, addresses whose high byte is at least the high byte of `ROMLOC` and less than that of `LASTWR` return
;; zero without reading memory; the page containing `LASTWR` itself remains readable.
;; Errors: ILLEGAL QUANTITY if <ConvertToAddress> rejects the address
;; Also: PEEK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Peek = $C943

.endscope

.scope Functions continued
.scope Peek

;; Reads the byte at <PokeAddress> into A and Y.
;; Also: GETCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fetch = $C94E

;; Restores <PokeAddress> where selected, then jumps to <ReturnByte>; the ROM guard branches here with Y = 0.
;; Also: DOSGFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReturnByte = $C951

.endscope
.endscope

.scope Statements continued

;; Stores the byte from a POKE statement at its specified address.
;;
;; The byte expression may call <Functions::Peek>; its address-preservation configuration determines whether that
;; nested call leaves the original destination in <PokeAddress>.
;; See: <ReadAddressAndByte>
;; Also: POKE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poke = $C95A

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
Wait = $C963

.endscope

.scope Statements continued
.scope Wait

;; Stores X as <WaitXorMask>; the hidden-message extension (BASIC 2's, and BASIC 1's when `WAIT_EASTER_EGG` is
;; 1) continues here.
;; Also: STORDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreMask = $C972

;; The polling loop.
;; Also: WAITER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poll = $C976

;; Returns; <Float::AlignAndAdd> branches here as its own return.
;; Also: ZERRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $C97E

.endscope
.endscope

.scope Float continued

;; Adds one half to <Fac>.
;; See: <Float::AddPacked>, <Float::Half>
;; Also: FADDH (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddHalf = $C97F

;; Subtracts <Fac> from a packed number, leaving the result in <Fac>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Also: FSUB (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromPacked = $C986

;; Subtracts <Fac> from the unpacked argument accumulator.
;; Also: FSUBT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromArg = $C989

;; Shifts the smaller operand right through <Float::ShiftRight> (eight bits or more), then joins
;; <Float::AlignAndAdd::Combine>.
;; Also: FADD5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftAndAdd = $C998

;; Adds a packed number to <Fac>, leaving the result in <Fac>.
;;
;; The smaller mantissa is shifted to align exponents; equal signs add and opposite signs subtract. The result
;; is normalized, with low shifted bits retained in <FacExtension>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::LoadArg>, <Float::Normalize>
;; Also: FADD (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPacked = $C99D

;; Adds the unpacked argument accumulator to <Fac>, with zero set from <FacExponent> and <ResultSign> already set.
;; Also: FADDT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddArg = $C9A0

;; Aligns and adds <Fac> and the argument accumulator using A as the exponent of the second operand.
;;
;; <Float::MultiplyByTen> uses this entry after setting up the operands and their common sign.
;; Entry:
;;   Combine = Tests <ResultSign>: equal signs go to <Float::AddMantissas>, opposite signs subtract
;; Also: FADDC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AlignAndAdd = $C9AD

.endscope

.scope Float continued
.scope AlignAndAdd

;; <ArgExponent> is smaller than <FacExponent>: clears <FacExtension>, so the argument mantissa's shifted-out
;; bits, returned in A, are its only low bits.
;; Also: FADDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSmaller = $C9C9

;; A shift of 8 to 135 bits goes to <Float::ShiftAndAdd>; any other shifts the operand at X bit by bit through
;; <Float::ShiftRight::ShiftLow>, because `bmi` tests bit 7 of A - $F9, which wraps for the larger counts.
;; Also: FADD1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Align = $C9CD

;; Adds or subtracts aligned mantissas according to <ResultSign>.
;; Also: FADD4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Combine = $C9D9

;; Picks Y as the operand that was not shifted, so the shifted one (X) is subtracted from it.
;; Also: FADD3 (M6502)
OppositeSigns = $C9DD

;; Subtracts the operand at X from the one at Y, guard bytes first, into <Fac>'s mantissa; falls into
;; <Float::NormalizeSigned>.
;; Also: SUBIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $C9E5

.endscope
.endscope

.scope Float continued

;; Normalizes <Fac>, negating its mantissa and sign first if carry is clear.
;; In: carry = clear to negate <Fac> before normalization
;; See: <Float::Normalize>, <Float::Complement>
;; Also: FADFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeSigned = $CA08

;; Normalizes <Fac> after addition, multiplication or division.
;;
;; Whole zero bytes are shifted first, then individual bits. An exponent underflow produces zero. A carry out of
;; addition is handled where <Float::AddMantissas> joins at <Float::NormalizeBits::CheckCarry>.
;; See: <Float::SetZero>, <Float::ShiftInCarry>
;; Also: NORMAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Normalize = $CA0D

.endscope

.scope Float continued
.scope Normalize

;; While the top mantissa byte is zero, moves each byte up one and counts 8 in A; four zero bytes fall into
;; <Float::SetZero>.
;; Also: NORM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftBytes = $CA11

.endscope
.endscope

.scope Float continued

;; Sets the <Fac> exponent and sign to zero; its mantissa need not be cleared.
;; Also: ZEROFC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetZero = $CA2D

;; Stores A in the exponent and sign.
;; Also: ZEROF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponentAndSign = $CA2F

;; Stores A in the sign only.
;; Also: ZEROML (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetSign = $CA31

;; Equal signs: adds the argument accumulator's mantissa and the saved guard byte to <Fac>'s, then goes to
;; <Float::NormalizeBits::CheckCarry>.
;; Also: FADD2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddMantissas = $CA34

;; The bit loop: adds 1 to the shift count and shifts <Fac> (and <FacExtension>) left one bit.
;; Entry:
;;   Test = Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;;     <Float::SetZero>
;;   CheckCarry = A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns
;; Also: NORM2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeBits = $CA53

.endscope

.scope Float continued
.scope NormalizeBits

;; Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;; <Float::SetZero>.
;; Also: NORM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $CA5F

;; A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns.
;; Also: SQUEEZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckCarry = $CA6C

.endscope
.endscope

.scope Float continued

;; Shifts <Fac> right after a mantissa carry and increments its exponent.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Entry:
;;   Done = The shared rts
;; Also: RNDSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftInCarry = $CA6E

.endscope

.scope Float continued
.scope ShiftInCarry

;; The shared rts.
;; Also: RNDRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CA7C

.endscope
.endscope

.scope Float continued

;; Complements the <Fac> sign and negates its mantissa and rounding byte.
;; Also: NEGFAC (M6502, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Complement = $CA7D

;; Negates only the mantissa and rounding byte.
;; Also: NEGFCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComplementMantissa = $CA83

;; Increments the <Fac> mantissa, propagating a carry from its low byte.
;; Entry:
;;   Done = The shared rts
;; See: <Float::Round>
;; Also: INCFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IncrementMantissa = $CAA5

.endscope

.scope Float continued
.scope IncrementMantissa

;; The shared rts.
;; Also: INCFRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CAB3

.endscope
.endscope

.scope Float continued

;; Reports the floating-point overflow error through <ReportError>.
;; Also: OVERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OverflowError = $CAB4

;; Shifts the multiplication result right by a byte, then continues through <Float::ShiftRight>.
;;
;; With A = 0 and carry set, <Float::ShiftRight> returns after the byte; with carry clear it shifts one bit more.
;; <Float::MultiplyByte>'s zero path passes on whatever carry it was given: set after a nonzero multiplier byte,
;; clear after a zero one. So a second zero byte in a row shifts <Result1> through <Result4> nine bits, halving
;; the partial product so far; the bit shift leaves <FacExtension> alone.
;; In: A = 0
;; Also: MULSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftProductByte = $CAB9

;; Moves the four bytes at X+1..X+4 down a byte, the low one into <FacExtension>, filling the top from
;; <ShiftFill>; falls into <Float::ShiftRight>.
;; Also: SHFTR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRightByte = $CABB

;; Shifts the four bytes at X+1 through X+4 right by the negative count in A.
;;
;; Whole-byte shifts fill from <ShiftFill>; bit shifts preserve the high byte's sign and shift low bits into A.
;; In: X = byte before the high byte, A = negative shift count, carry = clear
;; Out: A = shifted-out low bits, carry = clear
;; Entry:
;;   ShiftLow = rotates the lower three bytes and A with the carry supplied by the caller
;; Also: SHIFTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRight = $CACF

.endscope

.scope Float continued
.scope ShiftRight

;; Copies the top byte's bit 7 into carry so the rotate keeps the sign.
;; Also: SHFTR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $CADC

;; Rotates the top byte right twice, the first to place the copied sign bit, the second to shift.
;; Also: SHFTR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftHigh = $CAE2

;; Rotates the lower three bytes and A with the carry supplied by the caller.
;; Also: ROLSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftLow = $CAE6

;; Counts one bit up toward zero and loops while bits remain.
;; Also: SHFTR7 (M6502)
Count = $CAED

;; Clears carry and returns.
;; Also: SHFTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CAF0

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant 1.
;; Also: FONE (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
One = $CAF2

;; Logarithm polynomial: degree 3, followed by four packed coefficients.
;; Also: LOGCN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogPolynomial = $CAF7

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfHalf>
;; Also: SQR05 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfHalf = $CB0C

.endscope

.scope Float continued

;; Packed approximation to the square root of one half.
;; Also: SQRHLF (M6502)
SquareRootOfHalf = $CB0C

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfTwo>
;; Also: SQR20 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfTwo = $CB11

.endscope

.scope Float continued

;; Packed approximation to the square root of two.
;; Also: SQRTWO (M6502)
SquareRootOfTwo = $CB11

;; Packed floating-point constant minus one half.
;; Also: NEGHLF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinusHalf = $CB16

;; Packed approximation to the natural logarithm of two.
;; Also: LOG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogOfTwo = $CB1B

.endscope

.scope Functions continued

;; Computes the natural logarithm of <Fac>.
;;
;; It reduces <Fac> to a fractional range, evaluates a polynomial, adds the binary exponent, and multiplies by
;; ln(2).
;; Errors: illegal argument = jumps to <IllegalQuantityError> for zero or a negative argument
;; See: <Float::LogPolynomial>, <Float::EvaluateOddPolynomial>
;; Also: LOG (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Log = $CB20

.endscope

.scope Functions continued
.scope Log

;; Jumps on to the ILLEGAL QUANTITY error for zero or a negative argument.
;; Also: LOGERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $CB27

;; Saves the unbiased exponent and sets <Fac>'s exponent to $80.
;; Also: LOG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $CB2A

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Log::MultiplyByLogOfTwo>
;; Also: MULLN2 (M6502, CBM4S79, HV4, HV4R)
MultiplyByLogOfTwo = $CB5A

.endscope

.scope Functions continued
.scope Log continued

;; Selects ln(2) and falls through to <Float::MultiplyPacked>.
MultiplyByLogOfTwo = $CB5A

.endscope
.endscope

.scope Float continued

;; Multiplies <Fac> by a packed number and leaves the product in <Fac>.
;;
;; Each multiplier byte is shifted through the result, adding the argument accumulator when a multiplier bit is set.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::CombineExponents>, <Float::NormalizeResult>
;; Also: FMULT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyPacked = $CB5E

;; Multiplies the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FMULTT (M6502, ASTIL, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
MultiplyArg = $CB61

;; Accumulates one byte of the multiplier, shifting the partial product right.
;; In: A = multiplier byte
;; Entry:
;;   NonZero = skips the zero test, for a byte that is never zero
;;   Done = The shared rts
;; Also: MLTPLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByte = $CB8F

.endscope

.scope Float continued
.scope MultiplyByte

;; Shifts the first multiplier bit into carry and sets bit 7 as a marker, which ends the loop when it shifts
;; out.
;; Also: MLTPL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonZero = $CB94

;; Carry set: adds the argument accumulator's mantissa to <Result1> through <Result4>.
;; Also: MLTPL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $CB97

;; Rotates <Result1> through <Result4> and <FacExtension> right; loops until only the marker bit has gone.
;; Also: MLTPL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $CBB3

;; The shared rts.
;; Also: MULTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CBC1

.endscope
.endscope

.scope Float continued

;; Unpacks a five-byte memory operand into the argument accumulator and sets the relative sign in <ResultSign>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Out: A = exponent of <Fac>, zero = set when <Fac> is zero
;; See: <Float::LoadFac>
;; Also: CONUPK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadArg = $CBC2

;; Combines the exponents and signs for multiplication or division.
;;
;; A zero operand or a combined exponent below the range discards the caller's return address and returns zero
;; from the arithmetic operation. A sum that rebiases to exactly zero stores a zero exponent, clears the sign and
;; returns to the caller. Overflow goes to <Float::OverflowError>.
;; Also: MULDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CombineExponents = $CBED

;; Uses the exponent already in A.
;; Also: MLDEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddExponent = $CBEF

.endscope

.scope Float continued
.scope AddExponent

;; No carry from the add: a sum under $80 underflows; otherwise rebiases and stores the exponent, clearing the
;; sign when it is zero.
;; Also: TRYOFF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoCarry = $CBFA

.endscope
.endscope

.scope Float continued

;; Handles an exceptional exponent in <Functions::Exp>, choosing overflow or zero from the sign of <Fac>.
;; Also: MLDVEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentOutOfRange = $CC0A

;; Drops the caller's return address and sets <Fac> to zero, so the caller's caller gets zero.
;; Also: ZEREMV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Underflow = $CC10

;; Jumps on to <Float::OverflowError>.
;; Also: GOOVER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOverflowError = $CC15

;; Multiplies <Fac> by ten, using an addition and exponent adjustments.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Also: MUL10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByTen = $CC18

;; Adds the argument accumulator, scaled by A as its exponent, to <Fac> through <Float::AlignAndAdd> with
;; <ResultSign> cleared, then doubles the sum (exponent + 1); overflow is an error. From <Float::MultiplyByTen>,
;; A is the copy's exponent plus 2, so the sum is five times <Fac> and the result ten times.
;; In: A = the exponent to give the argument accumulator's mantissa
;; Entry:
;;   Done = The shared rts
;; Also: FINML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddScaledArgAndDouble = $CC23

.endscope

.scope Float continued
.scope AddScaledArgAndDouble

;; The shared rts.
;; Also: MUL10R (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CC2E

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::Ten>
;; Also: TENC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Ten = $CC2F

.endscope

.scope Float continued

;; Packed floating-point constant ten.
;; Also: TENZC (M6502)
Ten = $CC2F

;; Divides <Fac> by ten.
;; See: <Float::DivideArgByPacked>, <Float::Ten>
;; Also: DIV10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideByTen = $CC34

;; Divides the unpacked argument accumulator by the packed number at Y:A.
;; In: A = low byte of divisor address, Y = high byte of divisor address, X = relative sign
;; Also: FDIVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArgByPacked = $CC3D

;; Divides a packed number by <Fac> and leaves the quotient in <Fac>.
;;
;; The divisor is rounded, then repeated comparisons and subtractions build the quotient a bit at a time.
;; In: A = low byte of packed dividend address, Y = high byte of packed dividend address
;; Errors: divide by zero = jumps to <ReportError>, overflow = jumps to <Float::OverflowError>
;; Also: FDIV (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DividePacked = $CC45

;; Divides the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FDIVT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArg = $CC48

.endscope

.scope Float continued
.scope DivideArg

;; Builds quotient bits by comparing and subtracting the divisor from the argument accumulator.
;; Also: DIVIDE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $CC5F

;; Rotates the comparison's carry into the quotient byte; each full byte is stored in <Result1> through
;; <Result4>. After the fourth it goes on to <Float::DivideArg::LastBits>, and the partial fifth to
;; <Float::DivideArg::Finish>.
;; Also: SAVQUO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveBit = $CC75

;; Restores the comparison's flags: subtracts when the argument accumulator is at least <Fac>.
;; Also: QSHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSubtract = $CC82

;; Shifts the argument accumulator left one bit. A carry out gives quotient bit 1 and a clear top bit gives 0,
;; both without comparing; otherwise it compares again.
;; Also: SHFARG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftDividend = $CC85

;; Subtracts <Fac>'s mantissa from the argument accumulator's, then shifts.
;; Also: DIVSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $CC93

;; After four quotient bytes, sets A to $40 to collect two more bits.
;; Also: LD100 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastBits = $CCB0

;; Moves the two extra bits to the top of <FacExtension> and normalizes the quotient (<Float::NormalizeResult>).
;; Also: DIVNRM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $CCB4

;; Reports division by zero through <ReportError>.
;; Also: DV0ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivisionByZero = $CCC0

.endscope
.endscope

.scope Float continued

;; Moves the four-byte arithmetic result to <Fac> and normalizes it.
;; See: <Float::Normalize>
;; Also: MOVFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeResult = $CCC5

;; Unpacks a five-byte memory value into <Fac> and clears <FacExtension>.
;; In: A = low byte of packed value address, Y = high byte of packed value address
;; Out: A = exponent of <Fac>, zero = set when the exponent is zero
;; Also: MOVFM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFac = $CCD8

;; Rounds and packs <Fac> into the temporary at <FloatTemporary2>.
;; See: <Float::StoreFac>
;; Also: MOV2F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary2 = $CCFD

;; Rounds and packs <Fac> into the temporary at <FloatTemporary1>.
;; See: <Float::StoreFac>
;; Also: MOV1F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary1 = $CD00

.endscope

.scope Float continued
.scope StoreFacInTemporary1

;; Sets Y = 0 and branches to <Float::StoreFac>: stores <Fac> at the page-zero address in X.
;; Also: MOVML (M6502, ASTIL)
InPageZero = $CD02

.endscope
.endscope

.scope Float continued

;; Rounds and packs <Fac> into the variable addressed by <AssignedVariable>.
;; See: <Float::StoreFac>
;; Also: MOVVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInVariable = $CD06

;; Rounds and packs <Fac> into five bytes at Y:X.
;; In: X = low byte of destination address, Y = high byte of destination address
;; Out: Y = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVMF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFac = $CD0A

;; Copies the unpacked argument accumulator to <Fac>, clearing <FacExtension>.
;; Also: MOVFA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFac = $CD32

;; Uses A as the <Fac> sign instead of <ArgSign>.
;; Also: MOVFA1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFacWithSign = $CD34

.endscope

.scope Float continued
.scope CopyArgToFacWithSign

;; Copies one byte, from the top down.
;; Also: MOVFAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $CD38

.endscope
.endscope

.scope Float continued

;; Rounds <Fac> and copies it into the argument accumulator.
;; Out: A = exponent of <Fac>, X = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVAF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArg = $CD42

;; Copies <Fac>, sign included, without first rounding it, and clears <FacExtension>.
;; Out: A = exponent of <Fac>, X = 0
;; Entry:
;;   Done = The shared rts
;; Also: MOVEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArgUnrounded = $CD45

.endscope

.scope Float continued
.scope CopyFacToArgUnrounded

;; Copies one byte, from the top down.
;; Also: MOVAFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $CD47

;; The shared rts.
;; Also: MOVRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CD50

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
Round = $CD51

.endscope

.scope Float continued
.scope Round

;; <Float::IncrementMantissa>; a mantissa that wrapped to zero goes to <Float::ShiftInCarry>.
;; Also: INCRND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Increment = $CD59

.endscope
.endscope

.scope Float continued

;; Returns the sign of <Fac> as -1, 0 or 1 in A.
;; Out: A = $FF for negative, 0 for zero or 1 for positive
;; Entry:
;;   FromSignByte = Takes the sign from <FacSign> without testing the exponent
;;   FromBit7 = Returns $FF if bit 7 of A is set, else 1
;; Also: SIGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetSign = $CD61

.endscope

.scope Float continued
.scope GetSign

;; Takes the sign from <FacSign> without testing the exponent.
;; Also: FCSIGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromSignByte = $CD65

;; Returns $FF if bit 7 of A is set, else 1.
;; Also: FCOMPS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromBit7 = $CD67

;; The shared rts.
;; Also: SIGNRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CD6E

.endscope
.endscope

.scope Functions continued

;; Replaces <Fac> with its sign as a floating-point number.
;; See: <Float::GetSign>, <Float::ConvertSignedByte>
;; Also: SGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sgn = $CD6F

.endscope

.scope Float continued

;; Converts the signed byte in A to floating point in <Fac>.
;; In: A = signed byte
;; See: <Float::ConvertSignedWord>
;; Also: FLOAT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedByte = $CD72

;; Converts the signed 16-bit integer in <FacMantissa1> and <FacMantissa2> to floating point.
;;
;; The lower two mantissa bytes are cleared and the signed value is normalized using X as the initial exponent.
;; In: FacMantissa1 = high byte of integer, FacMantissa2 = low byte of integer, X = initial biased exponent
;; Also: FLOATS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedWord = $CD7A

;; Takes the sign complement in carry.
;; Also: FLOATC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertWord = $CD7F

;; Uses A for the sign and rounding byte.
;; Also: FLOATB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertMantissa = $CD85

.endscope

.scope Functions continued

;; Makes <Fac> nonnegative by clearing the high bit of its sign byte.
;; Also: ABS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Abs = $CD8E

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
Compare = $CD91

;; As <Float::Compare>, with the low byte of the packed operand's address already in <Pointer2> and its high byte
;; in Y.
;; Also: FCOMPN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAtPointer2 = $CD93

.endscope

.scope Float continued
.scope CompareAtPointer2

;; Signs agree: compares exponents, then mantissa bytes, the last against <FacMantissa4> and <FacExtension>'s
;; bit 7.
;; Also: FOUTCP (M6502)
SameSign = $CDA3

;; Turns the carry of the unequal byte and <FacSign> into the order: inverts <FacSign> when the operand's
;; magnitude is the larger, so a positive <Fac> is the lesser.
;; Also: FCOMPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unequal = $CDC8

;; Jumps on to <Float::GetSign::FromBit7>.
;; Also: FCOMPD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSignFromBit7 = $CDCE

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
ToLongInteger = $CDD1

.endscope

.scope Float continued
.scope ToLongInteger

;; A long shift goes through <Float::ShiftRight>, then clears <ShiftFill> with the zero it returns in Y.
;; Also: QISHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $CDE5

;; The shared rts.
;; Also: QINTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CDF0

;; Fewer than eight bits: shifts the top byte right one place, filling bit 7 from <FacSign> (sign extension),
;; then rotates the displaced bit through the lower bytes with <Float::ShiftRight::ShiftLow>.
;; Also: QINT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShortShift = $CDF1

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
Int = $CE02

.endscope

.scope Float continued

;; Clears the <Fac> mantissa and Y when the exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: CLRFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearMantissa = $CE1F

.endscope

.scope Float continued
.scope ClearMantissa

;; The shared rts.
;; Also: INTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $CE28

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
ReadNumber = $CE29

.endscope

.scope Float continued
.scope ReadNumber

;; Zeroes the eleven work bytes from <DigitCount> up without touching carry.
;; Also: FINZLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $CE2D

;; Skips a leading plus sign.
;; Also: QPLUS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPlus = $CE3C

;; Reads the next character (<GetNextCharacter>).
;; Also: FINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $CE40

;; A digit (carry clear) goes to <Float::ReadNumber::Digit>.
;; Also: FINDGQ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestDigit = $CE43

;; Tests for '.' and 'E'; after E reads the exponent's sign, as a character or a sign token.
;; Also: FIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $CE45

;; Sets <ExponentSign>'s bit 7 for a minus sign after E.
;; Also: FINEC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NegativeExponent = $CE64

;; Reads the next exponent character.
;; Also: FINEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextExponentCharacter = $CE66

;; A digit goes to <Float::AccumulateExponentDigit>.
;; Also: FNEDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestExponentDigit = $CE69

;; Negates <DecimalExponent> if <ExponentSign> is set, then scales.
;; Also: FINEC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentDone = $CE6B

;; Rotates carry into <DecimalPointSeen>; a second point (bit 6 then set) ends the number.
;; Also: FINDP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPoint = $CE77

;; Loads <DecimalExponent> to scale.
;; Also: FINE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndOfNumber = $CE7D

;; Subtracts the digits counted after the point from <DecimalExponent> and picks the scaling loop.
;; Also: FINE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdjustExponent = $CE7F

;; <Float::DivideByTen> until <DecimalExponent> is zero.
;; Also: FINDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideLoop = $CE88

;; <Float::MultiplyByTen> until <DecimalExponent> is zero.
;; Also: FINMUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyLoop = $CE91

;; Negates the result if <InputSign> is negative.
;; Also: FINQNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplySign = $CE98

;; Jumps on to <Float::Negate>.
;; Also: NEGXQS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNegate = $CE9D

;; Counts a digit after the point, then multiplies <Fac> by ten.
;; Also: FINDIG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $CEA0

;; <Float::MultiplyByTen>, then adds the digit's value (<Float::AddSignedByte>).
;; Also: FINDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddDigit = $CEA7

.endscope
.endscope

.scope Float continued

;; Adds the signed byte in A to <Fac>, converting it to floating point first.
;; In: A = signed byte
;; Also: FINLOG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSignedByte = $CEB4

;; Accumulates a decimal exponent digit into <DecimalExponent>.
;;
;; With the later limit, a further digit after an accumulated exponent of ten or more signals overflow when
;; positive and makes it 100 when negative. With the earlier limit, a further digit after twelve or more signals
;; overflow when positive; when negative, the arithmetic uses eleven for the first term but still adds the old
;; <DecimalExponent>. The resulting exponent is (88 + twice the old exponent + the next digit), modulo 256.
;; Also: FINEDG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AccumulateExponentDigit = $CEC7

.endscope

.scope Float continued
.scope AccumulateExponentDigit

;; Computes (4 * A + <DecimalExponent>) * 2 + the digit at <TextPointer>: ten times <DecimalExponent> plus the
;; digit, except on the earlier build's clamp path, where A is 11.
;; Also: MLEX10 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TimesTen = $CED6

;; Negative exponent over the limit: earlier build continues with 11, later build stores 100.
;; Also: MLEXMI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClampNegative = $CEE4

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::LowerOutputLimit>
;; Also: N0999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LowerOutputLimit = $CEE9

.endscope

.scope Float continued

;; Packed lower scaling threshold, 99,999,999.90625.
;; Also: NZ0999 (M6502)
LowerOutputLimit = $CEE9

.endscope

.scope Commodore continued

;; Inherit: <Float::UpperOutputLimit>
;; Also: N9999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UpperOutputLimit = $CEEE

.endscope

.scope Float continued

;; Packed upper scaling threshold, selected by the macro's preciseUpper parameter.
;; Also: NZ9999 (M6502)
UpperOutputLimit = $CEEE

.endscope

.scope Commodore continued

;; Inherit: <Float::Billion>
;; Also: NMIL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Billion = $CEF3

.endscope

.scope Float continued

;; Packed floating-point constant one billion, used to scale small output values.
;; Also: NZMIL (M6502)
Billion = $CEF3

.endscope


;; The byte that adjusts the checksum of BASIC 4's $C000 ROM, before the patch space.
;; Also: CHSUMC (HV4, HV4R)
RomChecksumAdjustment = $CEF8

.scope Float continued

;; Prints the line-number prefix and the current line number.
;; See: <Float::PrintDecimalAX>, <LineNumberPrefix>
;; Also: INPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintInLineNumber = $CF78

;; Prints the unsigned line number in A:X.
;; In: A = high byte of line number, X = low byte of line number
;; See: <Float::FormatFac>, <Float::FormatFacAtOffset>, <PrintText>
;; Also: LINPRT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PrintDecimalAX = $CF83

;; Prints <Fac> as a decimal number through <Float::FormatFac> and <PrintText>; where the build passes `keepY` (the
;; VIC-20 and the 64), through <Float::FormatFacAtOffset> with the caller's Y instead of <Float::FormatFac>.
;; Entry:
;;   ToPrintString = Jumps on to <PrintText>, printing the string at Y:A
PrintFac = $CF8D

.endscope

.scope Float continued
.scope PrintFac

;; Prints the string addressed by Y:A through <PrintText>.
;; Also: STROU2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPrintString = $CF90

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
FormatFac = $CF93

;; Uses the caller's Y to select the initial output position.
;; Entry:
;;   ExtractDigits = With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits; the PET's TI$
;;     conversion enters here with Y at a time divisor
;; Also: FOUTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FormatFacAtOffset = $CF95

.endscope

.scope Float continued
.scope FormatFacAtOffset

;; Stores the sign character, a space or a minus.
;; Also: FOUT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSign = $CF9D

;; <Fac> below 1: multiplies by <Float::Billion> and starts the decimal scale at -9.
;; Also: FOUT37 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleUpSmall = $CFB6

;; Stores the starting decimal scale in <DigitCount>.
;; Also: FOUT7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetScale = $CFBF

;; Compares with <Float::UpperOutputLimit>: equal goes straight to <Float::FormatFacAtOffset::ConvertInteger>,
;; larger divides.
;; Also: FOUT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckUpper = $CFC1

;; Compares with <Float::LowerOutputLimit>: larger rounds.
;; Also: FOUT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckLower = $CFCC

;; <Float::MultiplyByTen> and lowers the scale.
;; Also: FOUT38 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUp = $CFD7

;; <Float::DivideByTen> and raises the scale.
;; Also: FOUT9 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideDown = $CFDE

;; Adds 1/2 (<Float::AddHalf>) to round.
;; Also: FOUT5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RoundHalf = $CFE5

;; <Float::ToLongInteger>, then decides between fixed point and an E exponent from the scale.
;; Also: BIGGES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertInteger = $CFE8

;; Sets carry for the subtraction that follows: branched to when the decimal scale is below -10 (the value,
;; rounded to nine digits, is below .01), or fallen into with A = 2, which makes the printed exponent zero
;; (fixed point). A large value goes on to <Float::FormatFacAtOffset::SetExponent> with carry already set.
;; Also: FOUTPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UseExponent = $CFFD

;; Stores the printed exponent in <DecimalExponent> (0 means fixed point) and the digits before the point.
;; Also: FOUT6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponent = $CFFE

;; No digits before the point: writes '.' and, if needed, '0'.
;; Also: FOUT39 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LeadingPoint = $D009

;; Saves the buffer position.
;; Also: FOUT16 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePosition = $D01A

;; Starts at the first power of ten.
;; Also: FOUT8 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FirstPower = $D01C

;; With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits. The PET's TI$ conversion
;; enters here with Y at a time divisor.
;; Also: FOUTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtractDigits = $D01E

;; Extracts one decimal digit by repeated addition of an alternating signed power of ten.
;; Also: FOUT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPower = $D020

;; A carry with a negative power: keep adding.
;; Also: FOUT41 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Carried = $D044

;; Turns the count into the digit (complemented for a positive power).
;; Also: FOUT40 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitFound = $D046

;; Makes the count a digit character, stores it and writes '.' when the digits before the point are done.
;; Also: FOUTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDigit = $D04D

;; Saves the buffer position and reloads the table offset.
;; Also: STXBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePointer = $D068

;; Flips X's bit 7 for the next power's sign; loops until the table (or the TI$ divisors) ends.
;; Also: FOUTCM (M6502)
NextPower = $D06C

;; Reloads the buffer position.
;; Also: FOULDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitsDone = $D07A

;; Removes trailing fractional zeroes and an unnecessary decimal point before emitting any exponent.
;; Also: FOUT11 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TrimZeros = $D07C

;; Writes no exponent for fixed point; otherwise picks its sign.
;; Also: FOUT12 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exponent = $D089

;; Writes 'E' and the exponent's sign.
;; Also: FOUT14 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreExponentSign = $D099

;; Counts the exponent's tens, then writes its two digits and the terminator.
;; Also: FOUT15 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentTens = $D0A5

;; <Fac> is zero: writes '0'.
;; Also: FOUT19 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreZero = $D0BA

;; Writes the zero terminator.
;; Also: FOUT17 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Terminate = $D0BD

;; Returns Y:A = <NumberBuffer>.
;; Also: FOUT20 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnBuffer = $D0C2

;; The rts.
;; Also: FPWRRT (M6502)
Return = $D0C6

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant one half.
;; Also: FHALF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Half = $D0C7

.endscope


;; Three zero bytes shared by <Float::Half> and other constants.
;; Also: ZERO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZeroValue = $D0C9

.scope Float continued

;; Nine signed, big-endian powers of ten, alternating from -100,000,000 to -1.
;;
;; Repeated addition of these values extracts the nine output digits.
;; Also: FOUTBL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTen = $D0CC

;; End of the decimal powers in <Float::PowersOfTen>.
;; Also: FDCEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTenEnd = $D0F0

;; End of the time-conversion divisors following <Float::PowersOfTenEnd>.
;; Also: TIMEND (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
TimeDivisorsEnd = $D108

.endscope

.scope Functions continued

;; Takes the square root of <Fac> by raising it to one half.
;; Errors: <Functions::Log> reports an illegal quantity for a negative argument
;; Also: SQR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sqr = $D108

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
RaiseArg = $D112

.endscope

.scope Float continued
.scope RaiseArg

;; Saves the power in <FloatTemporary3>; for a negative base checks the power is whole and takes its parity.
;; Also: FPWRT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonzeroBase = $D11B

;; Copies the argument accumulator to <Fac>, taking its sign from A: positive for a negative base's whole power,
;; so the parity negates the result, and negative for a fractional power, which <Functions::Log> rejects.
;; Then EXP(power * LOG(base)), negated for an
;; odd power.
;; Also: FPWR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TakeLog = $D135

.endscope
.endscope

.scope Float continued

;; Negates <Fac> unless its exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: NEGOP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negate = $D14B

.endscope

.scope Float continued
.scope Negate

;; Returns without changing the result.
;; Also: NEGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D155

.endscope
.endscope

.scope Float continued

;; The five-byte floating-point constant log base 2 of e.
;; Also: LOGEB2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogBase2OfE = $D156

;; <Functions::Exp>'s polynomial: degree 7, followed by eight five-byte coefficients in evaluation order.
;; Also: EXPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentialPolynomial = $D15B

.endscope

.scope Functions continued

;; Computes e raised to <Fac>, returning the result in <Fac>.
;;
;; It multiplies by log2(e), keeps the integer part for scaling and evaluates <Float::ExponentialPolynomial> on the
;; reduced argument. A sufficiently negative argument underflows to zero.
;; Errors: floating-point overflow when the result is too large
;; Also: EXP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exp = $D184

.endscope

.scope Functions continued
.scope Exp continued

;; Saves the rounding byte, copies <Fac> to the argument accumulator; exponent $88 or more is out of range.
;; Also: STOLD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRange = $D194

;; <Float::ExponentOutOfRange>: the `ERROR_OVERFLOW` error for a large positive argument, zero for a large
;; negative one.
;; Also: GOMLDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OutOfRange = $D19F

;; Takes the integer part (<Functions::Int>) for the power of two and keeps the fraction.
;; Also: EXP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $D1A2

;; Exchanges <Fac> and the argument accumulator byte by byte.
;; Also: SWAPLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapLoop = $D1B2

.endscope
.endscope

.scope Float continued

;; Evaluates X * P(X squared) for X in <Fac>.
;; In: A = low byte of coefficient table, Y = high byte of coefficient table
;; Out: Fac = polynomial result
;; See: <Float::EvaluatePolynomial>
;; Also: POLYX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateOddPolynomial = $D1D7

;; Evaluates a polynomial at <Fac> using Horner's method.
;;
;; The table starts with the degree (the number of coefficients minus one), followed by five-byte coefficients
;; from highest power to constant.
;; In: A = low byte of table, Y = high byte of table
;; Out: Fac = polynomial result
;; Also: POLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluatePolynomial = $D1ED

;; Uses the table already saved in <PolynomialPointer>.
;; Entry:
;;   Done = The shared rts
;; Also: POLY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateStoredPolynomial = $D1F1

.endscope

.scope Float continued
.scope EvaluateStoredPolynomial

;; Stores the first coefficient's address.
;; Also: POLY3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetPointer = $D200

;; Multiplies by the coefficient at Y:A on the first pass, and by x (<FloatTemporary2>) on later ones, and steps
;; to the next coefficient.
;; Also: POLY2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTerm = $D204

;; Adds the coefficient; loops <PolynomialDegree> times.
;; Also: POLY4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddTerm = $D211

;; Returns the current floating-point result.
;; Also: RANDRT (M6502)
Done = $D220

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::RandomMultiplier>
;; Also: RMULC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomMultiplier = $D221

.endscope

.scope Float continued

;; Multiplier for <Functions::Rnd>, stored as four bytes followed by the first byte of <Float::RandomAddend>.
;;
;; The five-byte operands intentionally overlap; <Float::RandomAddend>'s fifth byte is the opcode at <Functions::Rnd>.
;; Also: RMULZC (M6502)
RandomMultiplier = $D221

.endscope

.scope Commodore continued

;; Inherit: <Float::RandomAddend>
;; Also: RADDC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomAddend = $D225

.endscope

.scope Float continued

;; Addend for <Functions::Rnd>: four bytes followed by the first instruction byte at <Functions::Rnd>.
;; Also: RADDZC (M6502)
RandomAddend = $D225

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
Rnd = $D229

.endscope

.scope Functions continued
.scope Rnd

;; Loads <RandomValue>. Without timers, a zero argument returns it unchanged through
;; <Float::EvaluateStoredPolynomial::Done>; otherwise it is multiplied by <Float::RandomMultiplier> and
;; <Float::RandomAddend> is added.
;; Also: QSETNR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $D247

;; Swaps the top and bottom mantissa bytes (and the middle two, timer build).
;; Also: RND1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scramble = $D25C

;; Normalizes and saves the current mantissa.
;; Also: STRNEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeAndSave = $D26C

;; Stores <Fac> in the floating-point variable addressed by X and Y via <Float::StoreFac>.
;; Also: GMOVMF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToStoreFac = $D27F

.endscope
.endscope

.scope Functions continued

;; Computes cosine of <Fac> in radians by adding pi/2 and falling into <Functions::Sin>.
;; Also: COS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cos = $D282

;; Computes sine of <Fac> in radians.
;;
;; Division by 2*pi removes whole turns; quadrant identities reduce the remaining fraction for
;; <Float::SinePolynomial>. <TangentSign> records a quadrant change for <Functions::Tan>.
;; Entry:
;;   Reflect = Negates <Fac> (<Float::Negate>)
;; Also: SIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sin = $D289

.endscope

.scope Functions continued
.scope Sin

;; Negates <Fac> (<Float::Negate>).
;; Also: SIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reflect = $D2BB

;; Adds Quarter; restores a negative quadrant's sign.
;; Also: SIN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddQuarter = $D2BE

;; Points Y:A at <Float::SinePolynomial>.
;; Also: SIN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $D2CB

;; Evaluates the odd polynomial addressed by A and Y via <Float::EvaluateOddPolynomial>.
;; Also: GPOLYX (M6502)
ToEvaluateOddPolynomial = $D2CF

.endscope
.endscope

.scope Functions continued

;; Computes tangent of <Fac> in radians as sine divided by cosine.
;;
;; The sine is saved; the cosine is computed from the magnitude of the reduced argument <Functions::Sin> leaves in
;; <FloatTemporary1>, which replaces the input stored there first, and the quadrant sign.
;; Also: TAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Tan = $D2D2

.endscope

.scope Commodore continued

;; Inherit: <Functions::Tan::ToDividePacked>
;; Also: GFDIV (M6502)
ToDividePacked = $D2F7

.endscope

.scope Functions continued
.scope Tan

;; Divides the sine by the cosine through <Float::DividePacked>.
ToDividePacked = $D2F7

;; Continues the cosine calculation using the quadrant sign in A from <Functions::Tan>.
;; Also: COSC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cosine = $D2FA

.endscope
.endscope

.scope Float continued

;; Five-byte floating-point pi/2.
;; Also: PI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HalfPi = $D2FE

;; Five-byte floating-point 2*pi.
;; Also: TWOPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TwoPi = $D303

;; Five-byte floating-point one quarter.
;; Also: FR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Quarter = $D308

;; <Functions::Sin>'s odd-polynomial table: degree 5 for P and six five-byte coefficients for X * P(X squared).
;; Also: SINCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SinePolynomial = $D30D

.endscope

.scope Functions continued

;; Computes arctangent of <Fac> in radians.
;;
;; It reduces the magnitude to at most one using atan(x) = pi/2 - atan(1/x), evaluates
;; <Float::ArctangentPolynomial>, then restores the original sign.
;; Also: ATN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Atn = $D32C

.endscope

.scope Functions continued
.scope Atn

;; Pushes the exponent; a magnitude of 1 or more takes the reciprocal (One / <Fac>).
;; Also: ATN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Positive = $D334

;; Evaluates <Float::ArctangentPolynomial> and subtracts from <Float::HalfPi> if the reciprocal was taken.
;; Also: ATN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $D342

;; Negates for a negative argument.
;; Also: ATN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreSign = $D355

;; The rts.
;; Also: ATN4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D35B

.endscope
.endscope

.scope Float continued

;; <Functions::Atn>'s odd-polynomial table: degree 11 for P and twelve five-byte coefficients for X * P(X squared).
;; Also: ATNCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArctangentPolynomial = $D35C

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
CharacterReaderTemplate = $D399

.scope CharacterReaderTemplate

;; Fetches the current character without first advancing the pointer; a space there is skipped, which does.
;; Also: CHZGOT (M6502)
GetCurrent = $D39F

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::GetCurrent>
;; Also: CHDGOT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderGetCurrent = $D39F

.endscope

.scope CharacterReaderTemplate continued

;; Returns; a colon or anything above it branches here. The seed bytes follow.
;; Also: CHZRTS (M6502)
Done = $D3B0

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::Done>
;; Also: CHDRTS (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderDone = $D3B0

.endscope


;; Cold-starts BASIC: sets the stack and the `USR` vector, copies the character reader, clears the workspace, finds
;; the top of memory, prints the sign-on and the free bytes, and enters <ReadyForCommand>.
;;
;; Where `markDirect` is 1 (BASIC 1), it marks the line number as direct. The memory probe that
;; `CommodoreMemoryProbe` emits next establishes BASIC's limit, and `CommodoreStartProgram` ends the routine.
;; Also: INIT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ColdStart = $D3B6

.scope ColdStart

;; Copies the character reader and the random seed to page zero.
;; Also: MOVCHG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacterReader = $D3C9

;; Steps to the next address, stopping at the screen's $8000.
;; Also: LOOPMM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
ProbeMemory = $D400

;; Writes and checks the probe byte and its shift; a mismatch ends the probe.
;; Also: LOOPM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
TestByte = $D408

;; Takes the failing address as the top of memory.
;; Also: USEDEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
FoundMemoryTop = $D417

;; Sets <MemoryTop> and <StringsBottom> from A and Y.
;; Also: USEDEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMemoryTop = $D41B

;; Puts the zero before the first line and advances <ProgramStart> past it; nothing branches here, and the label is
;; kept for its old name.
;; Also: TTYW (M6502)
StartProgram = $D423

.endscope


;; The free-memory count's suffix, `BYTES FREE`. BASIC 2 and 4 end it with a carriage return; BASIC 1 goes on, in
;; the same string, with the cursor home, its sign-on and three cursor-downs.
;; Also: WORDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BytesFreeMessage = $D44B

;; The later sign-on, printed before the free-memory count: BASIC 2's, and BASIC 1's where its banner switch is 0.
;; BASIC 4 keeps the string but prints its own banner.
;; Also: FREMES (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
SignOnMessage = $D458

;; The address after the interpreter's last byte, where the monitor and disk-command extension begin. BASIC 4's `PEEK`
;; has no ROM guard, so nothing refers to it; the extension's `.assert` checks the same address.
;; Also: LASTWR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, K4S79, HVK4)
InterpreterEnd = $D472

;; The machine-language monitor: its entries, its command loop and commands, and the helpers that read and print
;; hexadecimal. The commands are entered by <Monitor::Dispatch>, and none returns: `G` resumes the program
;; with `rti`, `X` goes back to <ReadyForCommand>, and the others go back to <Monitor::Prompt>. Its saved
;; registers and work bytes are the kernal's, in Commodore.Basic4SystemEquates.asm.
.scope Monitor

;; Enters the monitor with `C` as the entry letter.
;;
;; The kernal jumps here at reset when the diagnostic line is held low (the overlay's comment calls it the entry
;; after a `CALL`). The carry is not set up before <Monitor::SaveState>'s `adc #$FF`, which <Monitor::EnterByBreak>
;; prepares: with carry set, the saved program counter is the address on the stack itself; with it clear, one
;; less.
;; Also: CALLE (K4S79, HVK4)
EnterByCall = $D472

;; Enters the monitor after a `BRK`, with `B` as the entry letter, saving the interrupted program's registers; it
;; first restores the default channels.
;;
;; The 6502 pushed the return address and the status for the `BRK`, and the kernal's interrupt entry pushed A,
;; X and Y after them before jumping here. This pops Y, X, A and the status into the save area and clears the
;; carry for <Monitor::SaveState>, which then saves the address after the `BRK` instruction's opcode.
;; Also: BRKE (K4S79, HVK4)
EnterByBreak = $D478

;; Saves the program counter, the interrupt vector and the stack pointer, enables interrupts, and shows the
;; registers.
;;
;; It pops the address on top of the stack, adding $FFFF and the carry: with the carry clear, the address less one.
;; It prints the entry letter in <MonitorCount> and `*`, then runs `R`.
;; In: carry = clear to save the popped address less one, MonitorCount = the entry letter
;; Entry:
;;   ShowEntry = prints the entry letter and `*`, then runs `R`
;; Also: B3 (K4S79, HVK4)
SaveState = $D491

.endscope

.scope Monitor continued
.scope SaveState

;; Prints a carriage return, the entry letter and `*`, then runs `R`.
;; Also: B5 (K4S79, HVK4)
ShowEntry = $D4AC

.endscope
.endscope

.scope Monitor continued

;; Prints the `.` prompt on a new line and reads a command letter, skipping periods and spaces.
;;
;; It stores 2 in <TextPointer>'s low byte, which the monitor itself never reads, and clears
;; <MonitorAddressWrapped>. It does not reset the stack pointer.
;; Entry:
;;   SkipSeparator = reads the next character, skipping periods and spaces
;; Also: STRT (K4S79, HVK4)
Prompt = $D4BA

.endscope

.scope Monitor continued
.scope Prompt

;; Reads a character, skipping periods and spaces.
;; Also: ST1 (K4S79, HVK4)
SkipSeparator = $D4C9

.endscope
.endscope

.scope Monitor continued

;; Runs the command for a letter, or jumps through <MonitorUserCommandVector> for a letter it does not know.
;;
;; It stores the letter's index in <MonitorCommandIndex> and returns into the command, by pushing the command's
;; address less one from <Monitor::CommandsHigh> and <Monitor::CommandsLow>.
;; In: A = the command letter
;; Entry:
;;   Compare = compares A with the key at index X
;;   Next = tries the key before index X
;; Also: S0 (K4S79, HVK4)
Dispatch = $D4D4

.endscope

.scope Monitor continued
.scope Dispatch

;; Compares A with the command key at index X.
;; Also: S1 (K4S79, HVK4)
Compare = $D4D6

;; Tries the key before index X, or the user's command vector after the first.
;; Also: S2 (K4S79, HVK4)
Next = $D4E6

.endscope
.endscope

.scope Monitor continued

;; Copies <MonitorAddress> to the saved program counter.
;; Out: ProgramCounter = the low byte of <MonitorAddress>, ProgramCounterHigh = its high byte, A = its high byte
;; Keeps: X, Y
;; Also: PUTP (K4S79, HVK4)
SetProgramCounter = $D4EC

;; Prints A bytes from <MonitorAddress> in hexadecimal, each after a space, advancing the address past them.
;; In: A = the count, 0 for 256
;; Out: MonitorAddress = the address after the bytes, MonitorCount = 0, zero = set, Y = 0
;; Entry:
;;   NextByte = prints the next byte
;; Also: DM (K4S79, HVK4)
PrintBytes = $D4F7

.endscope

.scope Monitor continued
.scope PrintBytes

;; Prints a space and the byte at <MonitorAddress>, and advances it.
;; Also: DM1 (K4S79, HVK4)
NextByte = $D4FB

.endscope
.endscope

.scope Monitor continued

;; Reads a hexadecimal byte and, when one is there, stores it at <MonitorAddress> and checks that it was
;; stored; then advances the address and counts <MonitorCount> down.
;;
;; A byte that does not read back as written (ROM, or no memory there) abandons the command: it discards its
;; own return address and goes to <Monitor::ShowError>.
;; In: MonitorAddress = where to store, MonitorCount = the bytes left
;; Out: MonitorAddress = the next address, MonitorCount = one less, zero = set when it reaches zero
;; Entry:
;;   Advance = advances <MonitorAddress> and counts <MonitorCount> down
;; Also: BYTE (K4S79, HVK4)
AlterByte = $D50B

.endscope

.scope Monitor continued
.scope AlterByte

;; Advances <MonitorAddress> and counts <MonitorCount> down.
;; Also: BY3 (K4S79, HVK4)
Advance = $D51D

.endscope
.endscope

.scope Monitor continued

;; Points <MonitorAddress> at the five saved register bytes, from <SavedStatus>, for showing or altering them.
;; Out: MonitorAddress = the address of <SavedStatus>, A = 5, zero = clear
;; Keeps: X, Y
;; Also: SETR (K4S79, HVK4)
SelectRegisters = $D523

;; Prints two spaces.
;; Also: SPAC2 (K4S79, HVK4)
PrintTwoSpaces = $D52E

;; Prints a space.
;; Also: SPACE (K4S79, HVK4)
OutputSpace = $D531

;; Prints a carriage return.
;; Also: CRLF (K4S79, HVK4)
PrintCarriageReturn = $D534

;; Advances <MonitorAddress> by one, counting a wrap past $FFFF in <MonitorAddressWrapped>.
;; Out: MonitorAddress = one more, MonitorAddressWrapped = one more when the address wrapped to zero
;; Keeps: A, X, Y
;; Entry:
;;   Done = returns
;; Also: INCTMP (K4S79, HVK4)
NextAddress = $D539

.endscope

.scope Monitor continued
.scope NextAddress

;; Returns.
;; Also: SETWR (K4S79, HVK4)
Done = $D543

.endscope
.endscope

.scope Monitor continued

;; The command letters, in the order of <Monitor::CommandsHigh> and <Monitor::CommandsLow>: `:` and `;` alter
;; memory and the registers, `R` and `M` show them, then `G`, `X`, `L` and `S`.
;; Also: CMDS (K4S79, HVK4)
CommandKeys = $D544

;; The high bytes of each command's address less one, which <Monitor::Dispatch> returns into.
;; Also: ADRH (K4S79, HVK4)
CommandsHigh = $D54C

;; The low bytes of each command's address less one.
;; Also: ADRL (K4S79, HVK4)
CommandsLow = $D554

;; A carriage return and the heading `R` prints over the registers.
;; Also: REGK (K4S79, HVK4)
RegisterHeading = $D55C

;; Starts a line to edit and re-enter: a carriage return, `.`, the command letter, and two spaces.
;; In: Y = the command letter
;; Also: ALTRIT (K4S79, HVK4)
StartLine = $D579

;; `R`: prints the heading, then a `;` line of the saved program counter, interrupt vector and the five register
;; bytes, and goes back to the prompt.
;; Entry:
;;   PrintHeading = prints the heading's character at X
;; Also: DSPLYR (K4S79, HVK4)
DisplayRegisters = $D587

.endscope

.scope Monitor continued
.scope DisplayRegisters

;; Prints the heading's character at X.
;; Also: D2 (K4S79, HVK4)
PrintHeading = $D589

.endscope
.endscope

.scope Monitor continued

;; `M`: reads a start and an end address and prints a `:` line of eight bytes for each start address up to the
;; end, stopping early for the `STOP` key or a wrap past $FFFF; then goes back to the prompt.
;; Entry:
;;   NextRow = checks `STOP`, the wrap and the end, then prints a row
;; Also: DSPLYM (K4S79, HVK4)
DisplayMemory = $D5BC

.endscope

.scope Monitor continued
.scope DisplayMemory

;; Stops for `STOP`, a wrap or an address past the end; otherwise prints a row of eight bytes.
;; Also: DSP1 (K4S79, HVK4)
NextRow = $D5D2

.endscope
.endscope

.scope Monitor continued

;; Jumps on to <Monitor::Prompt>; the commands branch here.
;; Also: BEQS1 (K4S79, HVK4)
ToPrompt = $D5F5

;; Jumps on to <Monitor::ShowError>; the commands branch here.
;; Also: ERRS1 (K4S79, HVK4)
ToShowError = $D5F8

;; `;`: reads an edited register line: an optional program counter, an optional interrupt vector, then up to five
;; register bytes, and goes back to the prompt.
;;
;; It reads past the blank field after the command letter first, and past the space between the two addresses.
;; Entry:
;;   ReadVector = reads an optional interrupt vector
;;   AlterSaved = alters the five saved register bytes
;; Also: ALTR (K4S79, HVK4)
AlterRegisters = $D5FB

.endscope

.scope Monitor continued
.scope AlterRegisters

;; Reads the separating space and an optional interrupt vector.
;; Also: AL2 (K4S79, HVK4)
ReadVector = $D606

;; Alters the five saved register bytes.
;; Also: AL3 (K4S79, HVK4)
AlterSaved = $D618

.endscope
.endscope

.scope Monitor continued

;; `:`: reads an edited memory line, an address and up to eight bytes to store from it, and goes back to the
;; prompt.
;;
;; It reads past the blank field after the command letter first.
;; Also: ALTM (K4S79, HVK4)
AlterMemory = $D61D

;; Alters up to A bytes from <MonitorAddress>, one per field read, until the count runs out; then goes back to the
;; prompt. A carriage return ends the line early, through <Monitor::ReadCharacter>.
;; In: A = the count, MonitorAddress = the first address
;; Entry:
;;   NextByte = alters the next byte
;;   Done = goes back to the prompt
;; Also: A4 (K4S79, HVK4)
AlterBytes = $D627

.endscope

.scope Monitor continued
.scope AlterBytes

;; Reads the separating character and alters the next byte.
;; Also: A5 (K4S79, HVK4)
NextByte = $D629

;; Goes back to the prompt.
;; Also: A9 (K4S79, HVK4)
Done = $D631

.endscope
.endscope

.scope Monitor continued

;; `G`: resumes the program with the saved registers, at the saved program counter or, after a space, at an
;; address that follows.
;;
;; Basic4.mac spells it MGO. Commodore's kernal listing and its reconstruction (K4S79, HVK4) call it `GO`,
;; which BASIC 4 gives its `GO` statement, so their name is here in prose.
;; Entry:
;;   Resume = restores the saved stack pointer, interrupt vector and registers, and returns into the program
;; Also: MGO (UNKN)
Go = $D633

.endscope

.scope Monitor continued
.scope Go

;; Restores the saved stack pointer, interrupt vector, status and registers, and returns into the program at the
;; saved program counter.
;; Also: G1 (K4S79, HVK4)
Resume = $D646

.endscope
.endscope

.scope Monitor continued

;; `X`: restores the saved stack pointer and goes back to BASIC's <ReadyForCommand>.
;; Also: EXIT (K4S79, HVK4)
Exit = $D66B

;; Jumps on to <Monitor::ShowError>, within branch range of <Monitor::LoadOrSave>'s checks.
;; Also: ERRL (K4S79, HVK4)
LoadOrSaveFail = $D672

;; `L` and `S`: reads `"name",device` and, for `S`, `,start,end`, then loads from or saves to the device; then
;; goes back to the prompt.
;;
;; The name may be left out, and has at most 15 characters: the 16th fails. The device defaults to 1, the first
;; cassette; 0 (the keyboard) and 3 (the screen) are refused. `L` takes no addresses and `S` needs them; a load
;; that sets <STATUS_LOAD_ERROR> in <IoStatus> fails. A failure shows `?`. Many of the labels are branches that
;; relay a failure to <Monitor::LoadOrSaveFail> out of range, while testing something themselves.
;; Entry:
;;   SkipSpaces = skips spaces before the name
;;   ToFail = fails unless zero is set
;;   NextNameCharacter = reads the next character of the name
;;   CheckLength = fails at the name's 16th character
;;   Perform = loads, for `L`, when the line ends
;;   RequireLoad = fails unless zero is set
;;   CheckLoadError = fails on a load error, else goes back to the prompt
;;   AfterName = reads a carriage return or a comma and the device
;;   RequireComma = fails unless zero is set
;;   RejectKeyboard = fails for device 0
;;   RejectScreen = fails for device 3
;;   ReadStart = reads the start address
;;   ReadEnd = reads the end address
;;   SkipTrailingSpaces = skips spaces after the end address
;;   RequireSave = saves, for `S`
;; Also: LD (K4S79, HVK4)
LoadOrSave = $D675

.endscope

.scope Monitor continued
.scope LoadOrSave

;; Skips spaces; the line may end, or a quoted name follow.
;; Also: L1 (K4S79, HVK4)
SkipSpaces = $D688

;; Fails unless the character tested is the one expected.
;; Also: L2 (K4S79, HVK4)
ToFail = $D695

;; Reads a character of the name, up to the closing quote or the line's end.
;; Also: L3 (K4S79, HVK4)
NextNameCharacter = $D697

;; Fails when the name reaches 16 characters, else reads on.
;; Also: L4 (K4S79, HVK4)
CheckLength = $D6A9

;; At the line's end: only `L` may stop here; loads, and fails on a load error.
;; Also: L5 (K4S79, HVK4)
Perform = $D6AD

;; Fails unless the command is `L`.
;; Also: L6 (K4S79, HVK4)
RequireLoad = $D6B1

;; Fails on a load error, else goes back to the prompt.
;; Also: L7 (K4S79, HVK4)
CheckLoadError = $D6BD

;; After the name: the line ends, or a comma and the device follow.
;; Also: L8 (K4S79, HVK4)
AfterName = $D6C2

;; Fails unless a comma follows.
;; Also: L9 (K4S79, HVK4)
RequireComma = $D6CB

;; Fails for device 0, the keyboard.
;; Also: L10 (K4S79, HVK4)
RejectKeyboard = $D6D2

;; Fails for device 3, the screen.
;; Also: L11 (K4S79, HVK4)
RejectScreen = $D6D6

;; Fails unless a comma follows; reads the start address into <MonitorEndAddress>.
;; Also: L12 (K4S79, HVK4)
ReadStart = $D6E3

;; Fails unless a comma follows; reads the end address into <EndAddress>, and the start back into
;; <MonitorAddress>.
;; Also: L13 (K4S79, HVK4)
ReadEnd = $D6F0

;; Skips spaces after the end address, up to the line's end.
;; Also: L20 (K4S79, HVK4)
SkipTrailingSpaces = $D700

;; Fails unless the line ends and the command is `S`; saves.
;; Also: L14 (K4S79, HVK4)
RequireSave = $D709

.endscope
.endscope

.scope Monitor continued

;; Prints <MonitorAddress> as four hexadecimal digits.
;; Entry:
;;   PrintHigh = prints the byte at X, then the one below it
;; Also: WROA (K4S79, HVK4)
PrintAddress = $D717

.endscope

.scope Monitor continued
.scope PrintAddress

;; Prints the address's high byte, keeping the low one for <Monitor::PrintByte>.
;; Also: WROA1 (K4S79, HVK4)
PrintHigh = $D719

.endscope
.endscope

.scope Monitor continued

;; Prints A as two hexadecimal digits.
;; In: A = the byte
;; Also: WROB (K4S79, HVK4)
PrintByte = $D722

;; Prints the character in X, then the one in A.
;; In: X = the first character, A = the second
;; Also: WRTWO (K4S79, HVK4)
PrintPair = $D731

;; Converts a nibble to its hexadecimal digit, 0 to 9 or A to F.
;; In: A = the nibble, 0 to 15
;; Out: A = the digit's character, carry = set for 0 to 9
;; Keeps: X, Y
;; Entry:
;;   Digit = adds the base of the digits
;; Also: ASCII (K4S79, HVK4)
HexDigit = $D73A

.endscope

.scope Monitor continued
.scope HexDigit

;; Adds the base of the digits: `0` for 0 to 9, or, after the adjustment above, `A` for 10 to 15.
;; Also: ASC1 (K4S79, HVK4)
Digit = $D741

.endscope
.endscope

.scope Monitor continued

;; Exchanges <MonitorAddress> and <MonitorEndAddress>.
;; Out: X = 0, zero = set
;; Keeps: Y
;; Entry:
;;   NextByte = exchanges the bytes at X - 1
;; Also: T2T2 (K4S79, HVK4)
SwapAddresses = $D744

.endscope

.scope Monitor continued
.scope SwapAddresses

;; Exchanges the two addresses' bytes at X - 1.
;; Also: T2T21 (K4S79, HVK4)
NextByte = $D746

.endscope
.endscope

.scope Monitor continued

;; Reads two hexadecimal fields into <MonitorAddress>, high byte first; a blank field leaves its byte as it was.
;; Out: carry = set when the low byte was given
;; Entry:
;;   LowByte = reads the low byte
;;   Done = returns
;; Also: RDOA (K4S79, HVK4)
ReadAddress = $D754

.endscope

.scope Monitor continued
.scope ReadAddress

;; Reads the low byte.
;; Also: RDOA2 (K4S79, HVK4)
LowByte = $D75B

;; Returns.
;; Also: RDEXIT (K4S79, HVK4)
Done = $D762

.endscope
.endscope

.scope Monitor continued

;; Reads a hexadecimal field: two digits, or a space and one digit, or two spaces for a blank field.
;;
;; It does not check the digits: <Monitor::HexValue> converts whatever it reads.
;; Out: A = the byte and carry = set, or A = a space and carry = clear for a blank field;
;;   MonitorHexByte = the high digit times 16, or 0
;; Entry:
;;   CheckBlank = tests the first character for a space
;;   HighDigit = reads the high digit and then the low one
;;   LowDigit = converts the low digit and combines it with the high one
;; Also: RDOB (K4S79, HVK4)
ReadByte = $D763

.endscope

.scope Monitor continued
.scope ReadByte

;; Tests the first character for a space.
;; Also: RDOB1 (K4S79, HVK4)
CheckBlank = $D76B

;; Converts the high digit and reads the low one.
;; Also: RDOB2 (K4S79, HVK4)
HighDigit = $D778

;; Converts the low digit and combines it with the high one.
;; Also: RDOB3 (K4S79, HVK4)
LowDigit = $D785

.endscope
.endscope

.scope Monitor continued

;; Converts a hexadecimal digit to its value, without checking it.
;; In: A = `0` to `9` or `A` to `F`
;; Out: A = the value, 0 to 15, carry = clear
;; Keeps: X, Y
;; Also: HEXIT (K4S79, HVK4)
HexValue = $D78D

;; Returns, for <Monitor::HexValue> and <Monitor::ReadCharacter>.
;; Also: HEX09 (K4S79, HVK4)
Return = $D797

;; Reads a character from the screen editor's line, abandoning the command for the prompt at the line's end.
;;
;; At a carriage return it discards only its own return address before going to <Monitor::Prompt>, which does
;; not reset the stack pointer, so a line that ends inside a nested read leaves the callers' return addresses on
;; the stack.
;; Out: A = the character, not a carriage return, zero = clear
;; Also: RDOC (K4S79, HVK4)
ReadCharacter = $D798

;; Prints `?` and goes back to the prompt.
;; Also: ERROPR (K4S79, HVK4)
ShowError = $D7A4

.endscope

.scope Statements continued

;; Jumps on to <SyntaxError>; <Statements::Record> branches back here.
;; Also: SYNERR (K4S79, HVK4)
ToSyntaxError = $D7AC

;; `RECORD #file, record[, position]`: positions a relative file at a record, and at a byte in it.
;;
;; The record is an expression that starts with a digit, or one in parentheses; the position is 1 to 254 and
;; defaults to 1. The record number is left in <PokeAddress>, which <Disk::PositionRecord> reads as the record
;; number.
;; Out: LogicalFile = the file, RecordPosition = the position, PokeAddress = the record number
;; Errors: ILLEGAL QUANTITY for file 0, a file over 255, a record outside 0 to 65535, or a position outside 1 to
;;   254; SYNTAX for a missing record or text after the position; `FILE NOT OPEN` (from <Disk::PositionRecord>)
;;   for a file that is not open
;; Also: RECORD (K4S79, HVK4)
Record = $D7AF

.endscope

.scope Statements continued
.scope Record

;; A record given as a number.
;; Also: NUMADR (K4S79, HVK4)
Number = $D7DB

;; Reads the optional position, 1 to 254, after a comma; nothing may follow it.
;; Also: REXNEX (K4S79, HVK4)
Position = $D7E1

;; Jumps on to <Disk::PositionRecord>, which sends the position to the drive.
;; Also: DONER (K4S79, HVK4)
ToPositionRecord = $D7FE

;; Jumps on to <Disk::QuantityError>.
;; Also: QTYER1 (K4S79, HVK4)
ToQuantityError = $D801

.endscope
.endscope

.scope Disk continued

;; `HEADER` and `SCRATCH`: rejects all but a first name, a unit and a first drive, then branches to
;; <Disk::RequireFirstName>'s test.
;; In: A = the parsed parameters
;; Out: A = <ParsedParameters>
;; Errors: SYNTAX for another parameter or a missing name
;; Also: CHK1 (K4S79, HVK4)
CheckSingleName = $D804

;; Jumps on to <SyntaxError>; every check branches here.
;; Also: CHKER1 (K4S79, HVK4)
ToSyntaxError = $D808

;; Requires a first filename.
;; Out: A = <ParsedParameters>
;; Errors: SYNTAX for a missing name
;; Also: CHK2 (K4S79, HVK4)
RequireFirstName = $D80B

;; `COLLECT` and `CATALOG`: rejects all but a unit and a first drive.
;; In: A = the parsed parameters
;; Out: A = 0
;; Errors: SYNTAX for another parameter
;; Also: CHK3 (K4S79, HVK4)
CheckDriveOnly = $D818

;; `COPY` and `CONCAT`: rejects a file number, a record and a replacement, then falls into
;; <Disk::RequireTwoNames>.
;; In: A = the parsed parameters
;; Out: A = <ParsedParameters>
;; Errors: SYNTAX for another parameter or a missing name
;; Also: CHK4 (K4S79, HVK4)
CheckTwoNames = $D81D

;; Requires both filenames; `RENAME` calls it first.
;; In: A = the parsed parameters
;; Out: A = <ParsedParameters>
;; Errors: SYNTAX for a missing name
;; Also: CHK5 (K4S79, HVK4)
RequireTwoNames = $D824

;; `DOPEN` and `APPEND`: requires a first filename and a file number.
;; In: A = the parsed parameters
;; Out: A = <ParsedParameters>
;; Errors: SYNTAX for a missing name or file number
;; Also: CHK6 (K4S79, HVK4)
RequireNameAndFile = $D82E

;; The templates <Disk::BuildCommand> expands into the commands the disk statements send to the drive, one after
;; another, each at its `TEMPLATE_` offset. The first byte only puts `CATALOG`'s template at offset 1.
;;
;; Every template that has both filenames inserts the second before the first, since inserting the first
;; (<Disk::AppendFirstName>) overwrites the second's pointer and length. `COPY`'s one template serves both its
;; forms: for a whole drive the names are empty, and their separators are removed with them.
;; Also: TABLD (K4S79, HVK4)
CommandTemplates = $D838

.endscope

.scope Statements continued

;; `CATALOG` and `DIRECTORY`: lists a disk's directory on the output channel selected when it began.
;;
;; The directory is read as the drive sends it for `LOAD "$"`: a load address, then a line for each entry, each
;; a link, a block count and the line's text, ending in a zero. `STOP` ends the listing, and a space pauses it
;; until another key. <CatalogOutputFile> and <CatalogOutputDevice> keep the output channel and its device
;; meanwhile.
;; In: LogicalFile = the kernal's current file, which the listing is written to unless the default output device
;;   is the screen
;; Errors: SYNTAX for a parameter other than a drive and a unit
;; Also: CATLOG (K4S79, HVK4)
Catalog = $D873

.endscope

.scope Statements continued
.scope Catalog continued

;; Chooses the template's length: with a drive, its digit too.
;; Also: CATALG (K4S79, HVK4)
SelectTemplate = $D87D

;; Builds the `$` command and opens the directory as file 14.
;; Also: CATBLD (K4S79, HVK4)
Open = $D889

;; Reads Y byte pairs, leaving the last, the line's block count, in <BlockCount>.
;; Also: WG220 (K4S79, HVK4)
ReadPairs = $D8A5

;; Prints the space after the block count.
;; Also: SKIPB (K4S79, HVK4)
PrintSeparator = $D8D2

;; Reads and prints one character of the line, then checks `STOP` and the space bar.
;; Also: WG250 (K4S79, HVK4)
NextCharacter = $D8D8

;; Waits for a key after a space paused the listing.
;; Also: WG255 (K4S79, HVK4)
Paused = $D8FE

;; Ends the line, then reads the next line's link and block count.
;; Also: WG240 (K4S79, HVK4)
EndOfLine = $D905

;; Pulls a byte before closing; nothing branches here.
;; Also: WG235 (K4S79, HVK4)
DropAndClose = $D911

;; Restores the default channels and closes the directory.
;; Also: WG230 (K4S79, HVK4)
Close = $D912

;; Prints a character on the listing's output, then restores the default channels.
;; In: A = the character
;; Also: SUBA (K4S79, HVK4)
OutputCharacter = $D91A

;; Selects the listing's output file, unless its device is the screen, which is the default.
;; Also: SUBB (K4S79, HVK4)
SelectOutput = $D923

.endscope
.endscope

.scope Statements continued
.scope Catalog continued
.scope SelectOutput

;; Returns.
;; Also: SUBBR (K4S79, HVK4)
Done = $D92E

.endscope
.endscope
.endscope

.scope Disk continued

;; Finds the first secondary address from $62 that no open file uses.
;; Out: SecondaryAddress = the address, Y = the address
;; Also: ENTRY0 (K4S79, HVK4)
FindSecondaryAddress = $D92F

.endscope

.scope Disk continued
.scope FindSecondaryAddress

;; Tries the next secondary address.
;; Also: ENTRY1 (K4S79, HVK4)
NextAddress = $D931

;; Compares it with the next open file's.
;; Also: ENTRY2 (K4S79, HVK4)
NextFile = $D935

;; Takes the address no open file uses.
;; Also: RFOUND (K4S79, HVK4)
Found = $D93F

.endscope
.endscope

.scope Statements continued

;; `DOPEN`: opens a disk file, for a relative file with its record length, and with `@` to replace it.
;; Errors: SYNTAX without a name and a file number, or with a second name or drive
;; Also: DOPEN (K4S79, HVK4)
DOpen = $D942

.endscope

.scope Statements continued
.scope DOpen

;; Chooses a secondary address and the template's length: the drive and the name, with the type and the record
;; length when either was given.
;; Also: DOPEN2 (K4S79, HVK4)
Open = $D94F

;; With a type or a record length, the whole template.
;; Also: RECLCK (K4S79, HVK4)
TypedOpen = $D95B

;; With `@`, the command starts with it.
;; Also: LEAV (K4S79, HVK4)
CheckReplace = $D95D

;; Builds the command from its start and opens the file.
;; Also: LEAV1 (K4S79, HVK4)
NoReplace = $D970

.endscope
.endscope

.scope Statements continued

;; `APPEND`: opens a sequential disk file to write at its end.
;; Errors: SYNTAX without a name and a file number, or with another parameter but a drive and a unit
;; Also: APPEND (K4S79, HVK4)
Append = $D977

.endscope

.scope Statements continued
.scope Append

;; Chooses a secondary address and opens the file to append.
;; Also: DAPPEN (K4S79, HVK4)
Open = $D984

.endscope
.endscope

.scope Disk continued

;; Reads the drive's error channel into the disk-status buffer, first allocating the buffer if `DS$` has none.
;; Out: DiskStatusDescriptor = the status, of 40 characters
;; Also: ERRCHL (K4S79, HVK4)
ReadStatus = $D991

;; Allocates the 40-byte disk-status buffer, links it back to <DiskStatusDescriptor>, clears <IoStatus>, then
;; falls into <Disk::ReadErrorChannel>.
;;
;; The back-link after the buffer's last byte is the descriptor's address, so the linked-string collector can
;; move the buffer.
;; Also: GETDS (K4S79, HVK4)
AllocateStatus = $D995

;; Reads the drive's error channel into the disk-status buffer, up to a carriage return, and ends the text with a
;; zero.
;;
;; The unit defaults to 8. Nothing limits the length, and only a carriage return ends it (a zero is stored like
;; any other byte): a reply of 40 characters or more runs on over the buffer's back-link and beyond.
;; In: DeviceNumber = the unit, 0 for 8
;; Also: ECHKS (K4S79, HVK4)
ReadErrorChannel = $D9AB

.endscope

.scope Disk continued
.scope ReadErrorChannel

;; Has the unit talk on its error channel.
;; Also: EREAD (K4S79, HVK4)
SendTalk = $D9B3

;; Stores the next character received, until a carriage return. The `bne` after the store always branches: the
;; `cmp` that let the character through left zero clear.
;; Also: LOOP1 (K4S79, HVK4)
NextCharacter = $D9BF

;; Ends the text with a zero and releases the bus.
;; Also: ERREND (K4S79, HVK4)
Terminate = $D9CB

.endscope
.endscope

.scope Statements continued

;; `HEADER`: formats a disk, with a new disk ID when `I` gives one, after asking in direct mode.
;;
;; It closes the unit's files before it asks, so they are closed even when the answer is no. A result of 20 or
;; more prints the bad-disk message in direct mode.
;; Errors: SYNTAX without a name and a drive, or with another parameter but a unit and the disk ID
;; Also: FORMAT (K4S79, HVK4)
Header = $D9D2

.endscope

.scope Statements continued
.scope Header

;; Jumps on to <SyntaxError>.
;; Also: FERRO (K4S79, HVK4)
Reject = $D9DE

;; Closes the unit's files, then asks; a no returns.
;; Also: DFORMA (K4S79, HVK4)
Confirm = $D9E1

;; Chooses the template's length: with an ID, the ID too.
;; Also: FBUILD (K4S79, HVK4)
Build = $D9EA

;; Sends the new command.
;; Also: FCONT (K4S79, HVK4)
Send = $D9F5

;; Reads the result: an error number of 20 or more is a bad disk.
;; Also: FERRS (K4S79, HVK4)
CheckResult = $D9F8

;; Jumps on to <Disk::BadDisk>.
;; Also: FERRP (K4S79, HVK4)
ToBadDisk = $DA04

.endscope
.endscope

.scope Statements continued

;; `DCLOSE`: closes a disk file, or with no file number all the unit's files, forgetting `DS$`.
;; Errors: SYNTAX for a parameter other than a file number and a unit
;; Also: DCLOSE (K4S79, HVK4)
DClose = $DA07

.endscope

.scope Statements continued
.scope DClose

;; Forgets `DS$`, then closes the file, or all the unit's files.
;; Also: DCLSE (K4S79, HVK4)
Close = $DA11

.endscope
.endscope

.scope Disk continued

;; Closes every open file on <DeviceNumber>, looking through the file tables again after each close.
;; Also: DCLALL (K4S79, HVK4)
CloseDeviceFiles = $DA1B

.endscope

.scope Disk continued
.scope CloseDeviceFiles

;; Steps down the file tables.
;; Also: DCLLP (K4S79, HVK4)
NextFile = $DA1F

;; Returns once no file of the unit is open.
;; Also: DCLBYE (K4S79, HVK4)
Done = $DA30

.endscope
.endscope

.scope Disk continued

;; Sends the drive the position command for `RECORD`'s file: its channel, the record and the byte in it.
;; In: LogicalFile = the file, PokeAddress = the record, RecordPosition = the byte
;; Errors: `FILE NOT OPEN` when the file is not open
;; Also: BOBREC (K4S79, HVK4)
PositionRecord = $DA31

.endscope

.scope Disk continued
.scope PositionRecord continued

;; Takes the file's channel from its table entries and forgets `DS$`.
;; Also: DRECG (K4S79, HVK4)
FileOpen = $DA3D

;; Builds the command and sends it on the command channel.
;; Also: DREBLD (K4S79, HVK4)
Build = $DA43

.endscope
.endscope

.scope Statements continued

;; `COLLECT`: validates a disk, freeing the blocks no file uses, after closing the unit's files.
;; Errors: SYNTAX for a parameter other than a drive and a unit
;; Also: COLECT (K4S79, HVK4)
Collect = $DA65

.endscope

.scope Statements continued
.scope Collect

;; Closes the unit's files and chooses the template's length: with a drive, its digit too.
;; Also: DCOLLE (K4S79, HVK4)
CloseFiles = $DA6B

;; Sends the validate command.
;; Also: DCOLL0 (K4S79, HVK4)
Send = $DA7A

.endscope
.endscope

.scope Statements continued

;; `BACKUP`: copies a whole disk to the unit's other drive, after closing the unit's files; then falls into
;; <Disk::SendCommand>.
;; Errors: SYNTAX without both drives, or with another parameter but a unit
;; Also: BACKUP (K4S79, HVK4)
Backup = $DA7E

.endscope

.scope Statements continued
.scope Backup

;; Jumps on to <SyntaxError>.
;; Also: BERRO (K4S79, HVK4)
Reject = $DA87

;; Rejects the names, a file number, a record and a replacement.
;; Also: BBACK (K4S79, HVK4)
CheckOthers = $DA8A

;; Closes the unit's files and chooses the duplicate command.
;; Also: DBACKU (K4S79, HVK4)
CloseFiles = $DA91

.endscope
.endscope

.scope Disk continued

;; Builds a command from a template, then falls into <Disk::OpenCommandChannel> to send it.
;; In: A = the template's length, Y = its offset less 1
;; Also: TRANS (K4S79, HVK4)
SendCommand = $DA98

;; Sends the command in <DiskCommandBuffer> to the unit's command channel, as an `OPEN` of it would.
;; In: FilenameLength and FilenamePointer = the command, DeviceNumber = the unit
;; Also: TRANS1 (K4S79, HVK4)
OpenCommandChannel = $DA9B

.endscope

.scope Statements continued

;; `COPY`: copies a file, or with two drives alone every file of one drive to the other.
;;
;; Both forms send the one template; for a whole drive the names are empty. Basic4.mac spells the routine DCOPY;
;; Commodore's kernal listing and its reconstruction (K4S79, HVK4) call it `COPY`, which in BASIC 4 is already
;; Microsoft's name for `StoreString::CopyCharacters`, so their name is here in prose.
;; Errors: SYNTAX for a file copy without two names, or with a file number, a record or a replacement
;; Also: DCOPY (UNKN)
Copy = $DAA7

.endscope

.scope Statements continued
.scope Copy

;; A file copy: checks the names and the options.
;; Also: COPY2 (K4S79, HVK4)
CheckFiles = $DAB7

;; Loads the parameters' bits again, for nothing.
;; Also: COPCON (K4S79, HVK4)
LoadFlags = $DABD

;; Sends the copy command.
;; Also: COPY3 (K4S79, HVK4)
Send = $DAC0

.endscope
.endscope

.scope Statements continued

;; `CONCAT`: adds the first file to the end of the second.
;; Errors: SYNTAX without two names, or with a file number, a record or a replacement
;; Also: CONCAT (K4S79, HVK4)
Concat = $DAC7

.endscope

.scope Disk continued

;; Makes the first filename the second as well, then falls into <Disk::AppendSecondName> to append it.
;;
;; Since it overwrites the second filename's pointer and length, a template inserts the second name first.
;; In: X = the command's length so far, Y = the template's offset
;; Out: X = past the name (for an empty name, one less: the separator is removed), A = Y = the template's offset,
;;   carry = set
;; Keeps: Y
;; Also: RSFN (K4S79, HVK4)
AppendFirstName = $DAD4

;; Appends the second filename to <DiskCommandBuffer> at X, or, when it is empty, removes the separator before
;; it.
;; In: X = the command's length so far, Y = the template's offset
;; Out: X = past the name (for an empty name, one less: the separator is removed), A = Y = the template's offset,
;;   carry = set
;; Keeps: Y
;; Also: RDFN (K4S79, HVK4)
AppendSecondName = $DAE1

.endscope

.scope Disk continued
.scope AppendSecondName

;; Copies one character.
;; Also: RDMOV (K4S79, HVK4)
NextCharacter = $DAEA

;; Removes the separator before an empty name.
;; Also: RDRT0 (K4S79, HVK4)
Empty = $DAF8

;; Restores Y and sets carry.
;; Also: RDRT1 (K4S79, HVK4)
Done = $DAF9

.endscope
.endscope

.scope Disk continued

;; Appends the two characters of <DiskId> to <DiskCommandBuffer> at X.
;; In: X = the command's length so far
;; Out: X = past the ID, A = X
;; Keeps: Y
;; Also: RID (K4S79, HVK4)
AppendDiskId = $DAFD

.endscope

.scope Statements continued

;; `DSAVE`: saves the program to a disk file, replacing it when its name begins with `@`.
;; Errors: SYNTAX without a name, or with a parameter other than a drive, a unit and `@`
;; Also: DSAVE (K4S79, HVK4)
DSave = $DB0D

.endscope

.scope Statements continued
.scope DSave

;; Chooses the name's template, with `@` before it when replacing.
;; Also: DSAVE2 (K4S79, HVK4)
Save = $DB1A

;; Starts the command with `@`, then builds and saves.
;; Also: SAVLD0 (K4S79, HVK4)
Replace = $DB23

;; Builds the command from its start and saves.
;; Also: SAVLD1 (K4S79, HVK4)
NoReplace = $DB32

.endscope
.endscope

.scope Statements continued

;; `DLOAD`: loads a program from a disk file.
;; Entry:
;;   Reject = jumps to <SyntaxError>; <Statements::Rename> branches here
;; Errors: SYNTAX without a name, or with a parameter other than a drive and a unit
;; Also: DLOAD (K4S79, HVK4)
DLoad = $DB3A

.endscope

.scope Statements continued
.scope DLoad

;; Jumps on to <SyntaxError>.
;; Also: DLOERR (K4S79, HVK4)
Reject = $DB44

;; Builds the name, clears <LoadVerifyFlag> for a load, and loads.
;; Also: DLOAD2 (K4S79, HVK4)
Load = $DB47

.endscope
.endscope

.scope Statements continued

;; `RENAME`: renames a disk file, from the first name to the second.
;; Errors: SYNTAX without two names, or with a parameter other than a drive and a unit
;; Also: RENAME (K4S79, HVK4)
Rename = $DB55

.endscope

.scope Statements continued
.scope Rename

;; Sends the rename command.
;; Also: DREN (K4S79, HVK4)
Send = $DB5F

.endscope
.endscope

.scope Statements continued

;; `SCRATCH`: deletes disk files, after asking in direct mode, and in direct mode prints the drive's reply.
;;
;; Basic4.mac spells the routine DSCRTC; Commodore's kernal listing and its reconstruction (K4S79, HVK4) call it
;; `SCRTCH`, Microsoft's name for `EraseProgram`, so their name is here in prose.
;; Errors: SYNTAX without a name, or with a parameter other than a drive and a unit
;; Also: DSCRTC (UNKN)
Scratch = $DB66

.endscope

.scope Statements continued
.scope Scratch

;; Asks; a no returns.
;; Also: DSCRAT (K4S79, HVK4)
Confirm = $DB6C

;; In direct mode, reads the status and prints it between carriage returns.
;; Also: NUMSCR (K4S79, HVK4)
ShowResult = $DB78

;; Prints the status's next character, up to its zero.
;; Also: NUMLP (K4S79, HVK4)
NextCharacter = $DB87

;; Prints the closing carriage return.
;; Also: NUMPRT (K4S79, HVK4)
EndLine = $DB93

;; Returns.
;; Also: NUMBYE (K4S79, HVK4)
Done = $DB98

.endscope
.endscope

.scope Disk continued

;; Tests for direct mode: whether <TextPointer> is in the input buffer's page.
;; Out: zero = set in direct mode
;; Keeps: X, Y
;; Also: DDIREC (K4S79, HVK4)
TestDirect = $DB99

.endscope

.scope Disk continued
.scope TestDirect

;; Returns.
;; Also: DXCR0 (K4S79, HVK4)
Done = $DB9D

.endscope
.endscope

.scope Disk continued

;; In direct mode, asks `ARE YOU SURE ?` and accepts `Y` or `YES`, then a carriage return; in a program,
;; accepts at once.
;;
;; A rejected answer is read to its carriage return. The drain tests the zero flag <KernalInputCharacter> leaves,
;; not the character: a read that returned with zero set would end it as accepted, but the screen editor's line
;; input, which the restored channels read, always returns with zero clear.
;; Out: carry = set when the answer is no
;; Also: RUSURE (K4S79, HVK4)
Confirm = $DB9E

.endscope

.scope Disk continued
.scope Confirm

;; Asks, and restores the default channels to read the answer.
;; Also: RUSUR1 (K4S79, HVK4)
Ask = $DBA3

;; Matches the answer against `Y` and `YES`.
;; Also: RUSUR2 (K4S79, HVK4)
ReadAnswer = $DBAB

;; Reads the rest of a rejected answer to its carriage return, with carry set.
;; Also: ANSNO (K4S79, HVK4)
Rejected = $DBCB

;; Clears carry: the answer is yes.
;; Also: ANSYES (K4S79, HVK4)
Accepted = $DBD5

.endscope
.endscope

.scope Disk continued

;; Returns, for <Disk::Confirm> and <Disk::BadDisk>.
;; Also: ANSBYE (K4S79, HVK4)
Return = $DBD6

;; In direct mode, prints the kernal's bad-disk message.
;; Also: BADDIS (K4S79, HVK4)
BadDisk = $DBD7

.endscope


;; Forgets the disk status last read, so that the next `DS` or `DS$` reads the drive again, and clears
;; <IoStatus>.
;;
;; It marks the status buffer as garbage for the linked-string collector: the back-link becomes the buffer's
;; length and $FF. The kernal's input and output channel selectors (CHKIN and CHKOUT) call it before
;; addressing a unit on the bus.
;; Out: DiskStatusDescriptor = 0 (its length byte only), IoStatus = 0, A = Y
;; Keeps: X, Y
;; Also: OLDCLR (K4S79, HVK4)
ForgetDiskStatus = $DBE1

.scope ForgetDiskStatus

;; Clears <IoStatus> and the status's length.
;; Also: OLDCL1 (K4S79, HVK4)
Clear = $DBF1

.endscope

.scope Disk continued

;; Builds a command from a template at the start of <DiskCommandBuffer>, falling into <Disk::BuildCommandAt>.
;; In: A = the template's length, Y = its offset less 1
;; Out: FilenameLength = the command's length, FilenamePointer = <DiskCommandBuffer>
;; Also: SENDP (K4S79, HVK4)
BuildCommand = $DBFA

;; Forgets `DS$`, then expands a template into <DiskCommandBuffer> after the X bytes already there, and goes on
;; to <Disk::SetCommandName> to make it the kernal's filename (by a branch when the template ends; it falls in only
;; if X wraps past 255).
;;
;; Each insertion code is replaced by what it names; any other byte is copied, and a byte from $80 that is not a
;; code is dropped.
;; In: A = the template's length, Y = its offset less 1, X = the bytes already in the buffer
;; Out: FilenameLength = the command's length, FilenamePointer = <DiskCommandBuffer>
;; Also: SENDP1 (K4S79, HVK4)
BuildCommandAt = $DBFC

.endscope

.scope Disk continued
.scope BuildCommandAt

;; Counts the template's bytes down and reads the next.
;; Also: SENDP2 (K4S79, HVK4)
NextByte = $DC02

;; Tests for the first filename.
;; Also: RXFN1 (K4S79, HVK4)
FirstName = $DC0D

;; Tests for the second filename.
;; Also: RXFN2 (K4S79, HVK4)
SecondName = $DC14

;; Tests for the record length, which is left out when it is 0.
;; Also: RXREC (K4S79, HVK4)
PutRecordLength = $DC1B

;; Tests for the disk ID.
;; Also: RXID (K4S79, HVK4)
PutDiskId = $DC24

;; Tests for the file's type.
;; Also: RXWRT (K4S79, HVK4)
FileType = $DC2B

;; Tests for the first drive.
;; Also: RXD1 (K4S79, HVK4)
PutFirstDrive = $DC34

;; Tests for the second drive; any other byte is dropped.
;; Also: RXD2 (K4S79, HVK4)
PutSecondDrive = $DC3D

;; Makes the drive a digit.
;; Also: RXDD (K4S79, HVK4)
DriveDigit = $DC44

;; Stores the byte and goes on.
;; Also: RPLCE (K4S79, HVK4)
StoreByte = $DC46

.endscope
.endscope

.scope Disk continued

;; Makes the X bytes in <DiskCommandBuffer> the kernal's current filename.
;; In: X = the command's length
;; Out: FilenameLength = X, FilenamePointer = <DiskCommandBuffer>
;; Keeps: X, Y
;; Also: TRANR (K4S79, HVK4)
SetCommandName = $DC4C

;; Chooses the file's type or mode for `DOPEN`: `L` for a relative file, given a record length; otherwise `W`, to
;; write a sequential file, leaving `S` in <RecordLength> for the template's record slot.
;; Out: A = `L` or `W`, zero = clear
;; Keeps: X, Y
;; Also: RWRT (K4S79, HVK4)
ChooseFileType = $DC57

.endscope

.scope Disk continued
.scope ChooseFileType

;; A sequential file to write: `W` here, and `S` as its type in the record slot.
;; Also: RWRT1 (K4S79, HVK4)
Sequential = $DC60

;; Returns.
;; Also: RWRTS (K4S79, HVK4)
Done = $DC67

.endscope
.endscope

.scope Disk continued

;; Parses a disk statement's parameters into the kernal's file fields and <ParsedParameters>.
;;
;; It clears the fields, with the unit defaulting to 8, then reads the parameters in any order: `#` and a file
;; number (not 0), `W`, `L` and a record length (not 0 or 255), `R`, `D` and a drive (0 or 1, which sets both
;; drives), `U` or `ON U` and a unit (3 to 31), `I` and the two characters of a disk ID, and a filename, quoted
;; or in parentheses. `TO` then starts the second part: a second drive, a unit and a second filename. Most
;; parameters set a bit of <ParsedParameters>, and giving one of those twice is a syntax error; but a unit given
;; twice is not checked, `I` is tracked by <DiskIdSeen> instead, and `R` is accepted and skipped, with no effect.
;; The first filename is copied to <FirstFilename> as given; a leading `@` of a replacement is left out of the
;; kernal's filename only. The second is left where it is, `@` and all.
;;
;; <DiskIdSeen> shares <RecordLength>'s byte, so a record length given before `I` makes the `I` a syntax error,
;; and `I` leaves $FF as the record length.
;; In: TextPointer = the statement's first parameter character
;; Out: A = <ParsedParameters>, ParsedParameters = the bits of the parameters given, LogicalFile = the file or 0,
;;   DeviceNumber = the unit or 8, FirstDrive = the first drive or 0, SecondDrive = the second drive, else the
;;   first, RecordLength = the record length, 0, or $FF after `I`, DiskId = the disk ID, FilenameLength = the
;;   first name's length or 0, FilenamePointer = the first name, SecondFilenameLength = the second name's length or
;;   0, SecondFilenamePointer = the second name
;; Errors: SYNTAX for an unknown or repeated parameter; ILLEGAL QUANTITY for a value out of range or an empty
;;   name; STRING TOO LONG for a long name
;; Entry:
;;   RejectParameter = jumps to <SyntaxError>; <Disk::ParseOnUnit> and <Disk::EvaluateName> branch here
;; Also: DOSPAR (K4S79, HVK4)
ParseParameters = $DC68

.endscope

.scope Disk continued
.scope ParseParameters continued

;; Dispatches on a parameter of the first part.
;; Also: PARSEL (K4S79, HVK4)
NextParameter = $DC89

;; Tests for `D`, `ON`, `U` and `I`.
;; Also: PARNXT (K4S79, HVK4)
CheckDrive = $DC9F

;; Tests for a filename, quoted or in parentheses.
;; Also: NEXT7 (K4S79, HVK4)
CheckName = $DCB2

;; Jumps on to <SyntaxError>, for an unknown or repeated parameter of the first part.
;; Also: SNER1 (K4S79, HVK4)
Reject = $DCBA

;; Reads the file number after `#`, which may not be 0.
;; Also: LOGADR (K4S79, HVK4)
ReadLogicalFile = $DCBD

;; `W` sets the record bit alone; `L` also reads a record length, which may not be 0 or 255.
;; Also: RECLEN (K4S79, HVK4)
ReadRecordLength = $DCD8

;; Reads `L`'s record length.
;; Also: RECOO (K4S79, HVK4)
ReadLength = $DCEA

;; Sets the record bit.
;; Also: RECON (K4S79, HVK4)
RecordSeen = $DCF8

;; Jumps on to <Disk::ParseParameters::Done>.
;; Also: DONE1 (K4S79, HVK4)
ToDone = $DD03

;; Jumps on to <Disk::ParseParameters::FirstName>.
;; Also: NAME11 (K4S79, HVK4)
ToFirstName = $DD06

;; Reads `ON U` and a unit.
;; Also: ON1 (K4S79, HVK4)
OnUnit = $DD09

;; Reads `U` and a unit.
;; Also: UNIT1 (K4S79, HVK4)
Unit = $DD0F

;; Reads the drive after `D`, 0 or 1, as both the first and the second drive.
;; Also: DRV1 (K4S79, HVK4)
ReadFirstDrive = $DD15

;; Jumps on to <Disk::QuantityError>.
;; Also: QTYER2 (K4S79, HVK4)
ToQuantityError = $DD34

;; Reads the two characters of the disk ID after `I`; a second `I` is a syntax error.
;; Also: IDENT (K4S79, HVK4)
ReadDiskId = $DD37

;; Copies the two ID characters to <DiskId>.
;; Also: IDCON (K4S79, HVK4)
CopyId = $DD41

;; Advances <TextPointer> to the next ID character.
;; Also: NEXT3 (K4S79, HVK4)
NextIdByte = $DD45

;; Stores one ID character.
;; Also: NEXT4 (K4S79, HVK4)
StoreIdByte = $DD4B

;; Evaluates the first filename and copies it to <FirstFilename>; a leading `@` stays in the copy but not in the
;; kernal's filename.
;; Also: NAME1 (K4S79, HVK4)
FirstName = $DD60

;; Copies one character; a leading `@` moves the kernal's filename past itself.
;; Also: LOOP6 (K4S79, HVK4)
CopyName = $DD77

;; Stores the character in <FirstFilename>.
;; Also: NAMCON (K4S79, HVK4)
StoreNameByte = $DD85

;; After a parameter of the first part: the end, a comma and another parameter, `ON`, or `TO` and the second
;; part.
;; Also: DELIM1 (K4S79, HVK4)
FirstDelimiter = $DD96

;; A comma goes on with the first part.
;; Also: NXXX (K4S79, HVK4)
ExpectComma = $DD9E

;; `ON` needs no comma before it.
;; Also: NEXT6 (K4S79, HVK4)
CheckOn = $DDA8

;; `TO` starts the second part.
;; Also: NEXT6A (K4S79, HVK4)
CheckTo = $DDAF

;; Jumps on to <SyntaxError>, for another character after a parameter.
;; Also: SNER8 (K4S79, HVK4)
RejectDelimiter = $DDB3

;; Dispatches on a parameter of the second part: `D`, `ON`, `U` or a filename.
;; Also: PARSE2 (K4S79, HVK4)
SecondPart = $DDB6

;; Jumps on to <SyntaxError>, for an unknown parameter of the second part.
;; Also: SNER2 (K4S79, HVK4)
RejectSecond = $DDCD

;; Reads the second drive, 0 or 1.
;; Also: DRV2 (K4S79, HVK4)
ReadSecondDrive = $DDD0

;; Reads `ON U` and a unit in the second part.
;; Also: ON2 (K4S79, HVK4)
SecondOnUnit = $DDEC

;; Reads `U` and a unit in the second part.
;; Also: UNIT2 (K4S79, HVK4)
SecondUnit = $DDF2

;; Evaluates the second filename, which stays where the expression left it.
;; Also: NAME2 (K4S79, HVK4)
SecondName = $DDF8

;; After a parameter of the second part: the end, a comma and another, `ON` or `U`.
;; Also: DELIM2 (K4S79, HVK4)
SecondDelimiter = $DE0F

;; Jumps on to <SyntaxError>; the unit and filename helpers branch here too.
;; Also: SNER3 (K4S79, HVK4)
RejectParameter = $DE20

;; Returns the parameters' bits.
;; Also: DONE (K4S79, HVK4)
Done = $DE23

.endscope
.endscope

.scope Disk continued

;; Gives ILLEGAL QUANTITY ERROR, for a parameter's value out of range.
;; Also: QTYERR (K4S79, HVK4)
QuantityError = $DE27

;; Requires `U` after the `ON` token, then falls into <Disk::ParseUnit>.
;; Out: DeviceNumber = the unit, ParsedParameters = with <PARSED_UNIT> set
;; Errors: SYNTAX without the `U`; ILLEGAL QUANTITY for a unit out of range
;; Also: ON (K4S79, HVK4)
ParseOnUnit = $DE2C

;; Reads a unit, 3 to 31, into <DeviceNumber>, and sets its bit. Giving a unit twice is not checked.
;; Out: DeviceNumber = the unit, ParsedParameters = with <PARSED_UNIT> set
;; Errors: ILLEGAL QUANTITY for a unit out of range
;; Also: UNIT (K4S79, HVK4)
ParseUnit = $DE33

;; Evaluates a filename of 1 to 16 characters, or 17 with a leading `@`, which sets <PARSED_REPLACE>.
;;
;; A second filename that begins with `@`, once one has, is a syntax error.
;; In: zero = set when this filename has not been given yet
;; Out: A = the length, `@` included, X = the name's address, low byte, Y = its high byte
;; Errors: SYNTAX for a repeated name; ILLEGAL QUANTITY for an empty name; STRING TOO LONG for a long one
;; Also: NEWNAM (K4S79, HVK4)
EvaluateName = $DE49

.endscope

.scope Disk continued
.scope EvaluateName

;; Without `@`, the name may have at most 16 characters.
;; Also: LENCHK (K4S79, HVK4)
CheckLength = $DE6C

;; Gives STRING TOO LONG ERROR.
;; Also: ERRLEN (K4S79, HVK4)
TooLong = $DE74

;; Sets the replacement bit.
;; Also: NXXT5 (K4S79, HVK4)
Replace = $DE79

;; Returns the length in A.
;; Also: NEXT5 (K4S79, HVK4)
LoadLength = $DE81

;; Returns the name's address in X and Y.
;; Also: NXX5 (K4S79, HVK4)
LoadAddress = $DE82

.endscope
.endscope

.scope Disk continued

;; Advances to the next character, then falls into <Disk::ReadValue>.
;; Out: X = the value
;; Errors: SYNTAX at the statement's end; ILLEGAL QUANTITY for a value over 255
;; Also: GETVAL (K4S79, HVK4)
ReadNextValue = $DE87

;; Evaluates a parameter's byte value: a number, or an expression in parentheses.
;; In: A = the current character, as <GetCurrentCharacter> returns it, with carry clear for a numeral and zero set
;;   at the statement's end
;; Out: X = the value
;; Errors: SYNTAX at the statement's end or for a character other than a digit without `(`; ILLEGAL QUANTITY for a
;;   value outside 0 to 255
;; Also: GTVL2 (K4S79, HVK4)
ReadValue = $DE8A

.endscope

.scope Disk continued
.scope ReadValue

;; A value is there: a digit starts a number, and any other character must start an expression in parentheses.
;; Basic4.mac spells the label GTVLCN; Commodore's kernal listing and its reconstruction (K4S79, HVK4) call it
;; `CONT`, Microsoft's name for `Statements::Cont`, so their name is here in prose.
;; Also: GTVLCN (UNKN)
Present = $DE8F

;; A digit starts a number.
;; Also: NUMERC (K4S79, HVK4)
Number = $DE9A

.endscope
.endscope


;; The byte that adjusts the $D000 chip's checksum; nothing reads it.
;; Also: CKSUMD (K4S79, HVK4)
ExtensionChecksum = $DE9D

.scope Disk continued

;; Stores A in <IoStatus> and in the disk-status buffer at offset Y, then steps Y down.
;;
;; <Disk::AllocateStatus> calls it with A = 0 and Y at the buffer's back-link: it clears the I/O status and
;; stores the link's high byte in one call.
;; In: A = the byte, Y = its offset in the buffer at <DiskStatusDescriptor>
;; Out: Y = the offset less 1
;; Keeps: A, X
;; Also: DSLINK (UNKN), PATCH5 (HVK4)
StoreStatusLink = $DE9E

.endscope


;; BASIC 4's sign-on banner, then two carriage returns, ending in a zero.
;; Also: SIGNON (HV4, HV4R, HVK4)
Basic4SignOnMessage = $DEA4

;; The screen editor's character output, which prints the disk status to the screen.
;; Also: PRT (K4S79, HVK4)
ScreenOut = $E202

;; RND(0) reads the VIA timer registers at offsets 0, 1, 4 and 5.
;; Also: CQHTIM (M6502), CHTIM (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), TIL (K4S79, HVK4)
RandomTimer = $E844

;; The base of the kernal's messages; an offset from it selects one.
;; Also: MS1 (K4S79, HVK4), MSG1 (K4S79, HVK4)
KernalMessages = $F000

;; The kernal's `FILE NOT OPEN` message.
;; Also: MS3 (K4S79, HVK4)
FileNotOpenMessage = $F017

;; The kernal's confirmation prompt.
;; Also: MSG30 (K4S79, HVK4)
ConfirmMessage = $F0B6

;; The kernal's bad-disk message.
;; Also: MSG31 (K4S79, HVK4)
BadDiskMessage = $F0C5

;; Addresses a device on the IEEE bus as a talker.
;; Also: TALK (K4S79, HVK4)
KernalTalk = $F0D2

;; Addresses a device on the IEEE bus as a listener.
;; Also: LISTN (K4S79, HVK4)
KernalListen = $F0D5

;; Prints the kernal message at offset Y from <KernalMessages>.
;; Also: MSG (K4S79, HVK4)
KernalPrintMessage = $F185

;; Sends a secondary address after <KernalTalk>. The overlay's SECND is the kernal's name for another routine, the
;; one called after LISTEN, at a different address.
;; Also: SECND (UNKN), TKSA (K4S79, HVK4)
KernalSendSecondary = $F193

;; Sends UNTALK on the bus.
;; Also: UNTLK (K4S79, HVK4)
KernalUntalk = $F1AE

;; Sends UNLISTEN on the bus.
;; Also: UNLSN (K4S79, HVK4)
KernalUnlisten = $F1B9

;; Receives a byte from the bus's talker.
;; Also: ACPTR (K4S79, HVK4)
KernalReceiveByte = $F1C0

;; Gets a character without waiting.
;; Also: GETIN (K4S79, HVK4)
KernalGetInput = $F205

;; Reads a character from the selected input.
;; Also: BASIN (K4S79, HVK4)
KernalInputCharacter = $F215

;; Writes a character to the selected output.
;; Also: BSOUT (K4S79, HVK4)
KernalOutputCharacter = $F266

;; Restores the default input and output channels.
;; Also: CLRCH (K4S79, HVK4), CLRCHN (K4S79, HVK4)
KernalRestoreChannels = $F2A6

;; Looks up <LogicalFile> in the kernal's file tables; zero is set when it is found.
;; Also: JLTLK (K4S79, HVK4)
KernalFindLogicalFile = $F2C1

;; Loads the found file's table entries into the current file's fields.
;; Also: JZ100 (K4S79, HVK4)
KernalLoadFileEntry = $F2CD

;; Closes the selected logical file.
;; Also: CLOS5 (K4S79, HVK4), FCLOSE (K4S79, HVK4)
KernalCloseLogicalFile = $F2E2

;; Closes the file at table position X.
;; Also: CLOS10 (K4S79, HVK4)
KernalCloseFileAt = $F2E7

;; Tests the `STOP` key; zero is set when it is down.
;; Also: STOP1 (K4S79, HVK4)
KernalTestStopKey = $F335

;; The kernal's load entry that the monitor's `L` calls.
;; Also: LD15 (K4S79, HVK4)
KernalMonitorLoad = $F356

;; Loads without parsing a filename, for `DLOAD`.
;; Also: LOADNP (K4S79, HVK4)
KernalLoadWithoutName = $F408

;; Sends an `OPEN` with the filename on the bus.
;; Also: OPENIB (K4S79, HVK4)
KernalSendOpen = $F4B4

;; Opens the filename a disk command prepared.
;; Also: OP94 (K4S79, HVK4)
KernalOpenPrepared = $F563

;; Opens a file from the current file's fields.
;; Also: FOPEN (K4S79, HVK4)
KernalOpenCurrentFile = $F565

;; Reports kernal message Y as an error.
;; Also: ERMSG (K4S79, HVK4)
KernalReportMessage = $F5AF

;; The kernal's save entry for BASIC, which `DSAVE` calls.
;; Also: SV3 (K4S79, HVK4)
KernalBasicSave = $F6E0

;; The kernal's save entry that the monitor's `S` calls.
;; Also: SV5 (K4S79, HVK4)
KernalMonitorSave = $F6E3

;; Selects a logical file for input.
;; Also: CHKIN (K4S79, HVK4)
KernalSetInputChannel = $F7AF

;; Selects a logical file for output.
;; Also: CHKOUT (K4S79, HVK4), CKOUT (K4S79, HVK4)
KernalSetOutputChannel = $F7FE

;; Waits for the tape operation to finish.
;; Also: TWAIT (K4S79, HVK4)
KernalWaitForTape = $F92B

;; Concatenate two files.
;; Also: CQCONC (UNKN)
KernalConcat = $FF93

;; Open a disk file.
;; Also: CQDOPN (UNKN)
KernalDiskOpen = $FF96

;; Close disk files.
;; Also: CQDCLS (UNKN)
KernalDiskClose = $FF99

;; Position a relative record.
;; Also: CQRECD (UNKN)
KernalRecord = $FF9C

;; Prepare disk media.
;; Also: CQFORM (UNKN)
KernalHeader = $FF9F

;; Validate the disk block allocation map.
;; Also: CQCOLL (UNKN)
KernalCollect = $FFA2

;; Copy a whole disk.
;; Also: CQBACK (UNKN)
KernalBackup = $FFA5

;; Copy a file. BASIC 4's jump table (CBM4S79, HV4, HV4R) calls this entry DCOPY, a name the overlay gives
;; `Statements::Copy`, so it is named here only in prose.
;; Also: CQCOPY (UNKN)
KernalCopy = $FFA8

;; Open a file to append.
;; Also: CQAPND (UNKN)
KernalAppend = $FFAB

;; Save a BASIC program to disk.
;; Also: CQDSAV (UNKN)
KernalDiskSave = $FFAE

;; Load a BASIC program from disk.
;; Also: CQDLOD (UNKN)
KernalDiskLoad = $FFB1

;; List a disk directory.
;; Also: CQDCAT (UNKN), DCAT (CBM4S79, HV4, HV4R)
KernalDirectory = $FFB4

;; Rename a disk file.
;; Also: CQRENM (UNKN)
KernalRename = $FFB7

;; Scratch a disk file.
;; Also: CQSCRA (UNKN), SCRATC (CBM4S79, HV4, HV4R)
KernalScratch = $FFBA

;; Read the disk status.
;; Also: CQRDDS (UNKN), READDS (CBM4S79, HV4, HV4R)
KernalReadDiskStatus = $FFBD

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

