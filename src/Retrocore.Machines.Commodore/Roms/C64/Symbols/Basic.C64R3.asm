; rom: $A000-$E4B6 sha256=9e8cabbed0745db6b5f3f8a93d85cd380ad4d83c041bc09dd295c5f8a1e392db
; rom: $A000-$E4B6 sha256=54e4d6cafeaeb7c3662cedb7318771a4ffa1b71c8b9a4c17a544237867f98048
; data: $A000-$A389
; data: $A8E2-$A8E2
; data: $A908-$A908
; data: $AB41-$AB41
; data: $AB44-$AB44
; data: $AC0C-$AC0C
; data: $ACFC-$AD1D
; data: $AD8E-$AD8E
; data: $ADA8-$ADA8
; data: $AEA8-$AEAC
; data: $AEF9-$AEF9
; data: $AEFC-$AEFC
; data: $AFE8-$AFE8
; data: $B1A5-$B1A9
; data: $B247-$B247
; data: $B3AD-$B3AD
; data: $B9BC-$B9E9
; data: $BAC3-$BAC3
; data: $BAF9-$BAFD
; data: $BBC9-$BBC9
; data: $BDB3-$BDC1
; data: $BF11-$BF70
; data: $BFBF-$BFEC
; data: $C000-$DFFF
; data: $E08D-$E096
; data: $E167-$E167
; data: $E2E0-$E30D
; data: $E33E-$E37A
; data: $E3BA-$E3BE
; data: $E447-$E452
; data: $E45F-$E4AC
;; The names of the Commodore 64's BASIC, with the kernal 901227-03 and 901227-02, $A000-$E4B6
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; 1 places the three-byte clock at $0200 rather than in page zero.
CLOCK_IN_PAGE2 = 0

;; 1 replaces output suppression with the three-byte disk-status descriptor.
DISK_STATUS_STRING = 0

;; 1 includes BASIC 1's five unused bytes in the long error table.
ERROR_PADDING5 = 0

;; 1 includes the disk-command jump table below $FFC0.
EXTENDED_DISK_VECTORS = 0

;; 1 allows the stack to reach the top of page one instead of $01FB.
FULL_STACK_TOP = 0

;; No line-width bytes.
LINE_WIDTH_STORAGE = 0

;; 1 reserves BASIC's own cursor position and names the early editor column.
LOCAL_TERMINAL_POSITION = 0

;; 1 reserves the `NULL` count byte; BASIC 1 has the code but no `NULL` token.
;; Also: NULCMD (M6502)
NULL_COMMAND = 0

;; No Control-O output suppression.
OUTPUT_SUPPRESSION_FLAG = 0

;; 1 makes RND(0) read from $9044 instead of the VIA at $E844.
RND_TIMER_9044 = 0

;; 1 makes the stack check reserve 19 levels instead of 23.
STACK_RESERVE_19 = 0

;; 1 places the I/O status byte at $020C rather than in page zero.
STATUS_IN_PAGE2 = 0

;; 1 places terminal storage before general scratch, including a page-zero buffer.
TERMINAL_FIRST = 0

;; 1 shares the variable-list pointer with the input line number.
VARIABLE_LIST_IN_LINE_NUMBER = 0

;; The RAM vectors at $0300.
BASIC_RAM_VECTORS = 1

;; The float-to-integer and integer-to-float vectors at $03.
CONVERSION_VECTORS = 1

;; The cursor's column read through the kernal's <KernalPlot>.
CURSOR_COLUMN_FROM_PLOT = 1

;; `LOAD`'s relink in line.
INLINE_LOAD_RELINK = 1

;; Errors numbered from 1.
NUMBERED_ERRORS = 1

;; `PRINT#`'s channel through the patch, from the kernal chip 901227-02 on.
PRINT_CHANNEL_PATCH = 1

;; READY through the error vector.
READY_THROUGH_ERROR_VECTOR = 1

;; `VERIFY`'s mismatch through `LOAD`'s jump to the error.
SHARED_LOAD_ERROR_JUMP = 1

;; A space before " ERROR".
SPACED_ERROR_SUFFIX = 1

;; The standard kernal's jump table, which the VIC-20 and the 64 share.
STANDARD_KERNAL = 1

;; time-output selection in MsBasic.FloatOutput.asm, not a full clock switch
TIME = 1

;; The `USR` jump at $0310.
USR_JUMP_IN_PAGE_THREE = 1

;; Input buffer page: 0 for page zero or 2 for page two.
;; Also: BUFPAG (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_PAGE = 2

;; Microsoft build target: 3 selects Commodore I/O.
REALIO = 3

;; `PRINT`'s comma zones: 10 columns, four to a line.
;; Also: CLMWID (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZONE_WIDTH = 10

;; The number of "SYNTAX".
;; Also: ERRSN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ERROR_SYNTAX = 11

;; The carriage return, which ends a line on every channel.
;; Also: CR (K4S79, HVK4)
CARRIAGE_RETURN = 13

;; The number of "ILLEGAL QUANTITY".
;; Also: ERRFC (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ERROR_ILLEGAL_QUANTITY = 14

;; <IoStatus>: bytes that `VERIFY` found different (and, on tape, bytes that both copies of a block had wrong).
STATUS_SECOND_PASS_ERROR = 16

;; The number of "STRING TOO LONG".
;; Also: ERRLS (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ERROR_STRING_TOO_LONG = 23

;; The screen editor's cursor-right code, which the screen gets for a space.
CURSOR_RIGHT = 29

;; The screen's width.
;; Also: LINLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LINE_LENGTH = 40

;; The bit of <IoStatus> that reports the end of a file.
STATUS_END_OF_FILE = 64

;; The input buffer's length, as the VIC-20's: two of the 64's 40-column lines and nine characters more.
;; Also: BUFLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_LENGTH = 89

;; What <ReadyThroughErrorVector> passes in X, for <ReportErrorOrReady>: bit 7 set, which no error's number
;; has.
READY_CODE = 128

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

;; The byte at $BF52 that makes the BASIC chip's checksum come out to $A0, its page, adding each carry into the next
;; byte.
BASIC_ROM_CHECKSUM = 236

;; What RS-232's OPEN and CLOSE return in A, with carry set, after moving the top of memory to X/Y for their buffers:
;; not an error, but a signal that BASIC's own top has moved.
KERNAL_MEMORY_TOP_MOVED = 240

;; The PET's token for pi, a character of its own.
;; Also: PI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TOKEN_PI = 255

;; Upper stack limit.
;; Also: STKEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
STACK_END = 507

;; Start of the BASIC ROM.
;; Also: ROMLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ROM_ORIGIN = 40960

;; The address of the routine that converts <Fac> to a signed two-byte integer in A and Y, high byte first, for machine
;; code to call: start-up points it at <FacToSignedWord>.
;; Also: ADRAY1 (BV20, BC64)
FloatToIntegerVector = $03

;; The address of the routine that converts the signed two-byte integer in A and Y, high byte first, to a number in
;; <Fac>, for machine code to call: start-up points it at <ReturnSignedWord>.
;; Also: ADRAY2 (BV20, BC64)
IntegerToFloatVector = $05

;; Delimiter character after the `USR` jump and any conversion vectors.
;; Also: CHARAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Delimiter = $07

;; One-byte integer result, sharing <Delimiter>.
;; Also: INTEGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SmallInteger = $07

;; Second delimiter character.
;; Also: ENDCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndDelimiter = $08

;; The cursor's column, which `TAB` reads through <KernalPlot> and keeps here while it evaluates its argument.
;; Also: TRMPOS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminalPosition = $09

;; 0 while `LOAD` runs, 1 while `VERIFY` does: the mode <KernalLoad> is called with, and how BASIC finishes.
;; Also: VERCK (BV20, BC64)
LoadVerifyFlag = $0A

;; General counter.
;; Also: COUNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Counter = $0B

;; Array-dimensioning flag: set while `DIM` is defining arrays.
;; Also: DIMFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), KIMY (M6502)
Dimensioning = $0C

;; Value type: zero for numeric, $FF for string.
;; Also: VALTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueType = $0D

;; Integer-variable type flag.
;; Also: INTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IntegerType = $0E

;; Garbage-collection flag sharing <TokenizeState>.
;; Also: GARBFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectionState = $0F

;; Tokenizer flag suppressing reserved words in `DATA`, shared with <CollectionState>.
;; Also: DORES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizeState = $0F

;; Suppresses subscripted-variable recognition.
;; Also: SUBFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubscriptMode = $10

;; Distinguishes `INPUT` from `READ`.
;; Also: INPFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputMode = $11

;; Relation-operation mask, sharing <TangentSign>.
;; Also: DOMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationMask = $12

;; Tangent sign scratch, shared with <RelationMask>.
;; Also: TANSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TangentSign = $12

;; Current logical channel number, after the flags.
;; Also: CHANNL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), CHANL (K4S79, HVK4)
CurrentChannel = $13

;; Two-byte input line number, shared with <PokeAddress>.
;; Also: LINNUM (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
LineNumber = $14

;; Two-byte `POKE` and WAIT address scratch, sharing <LineNumber>.
;; Also: POKER (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PokeAddress = $14

;; Page-zero pointer to the next free temporary descriptor.
;; Also: TEMPPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTemporary = $16

;; Two-byte pointer to the last-used temporary descriptor.
;; Also: LASTPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastTemporary = $17

;; Three consecutive three-byte temporary string descriptors.
;; Also: TEMPST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TemporaryDescriptors = $19

;; Two-byte index scratch.
;; Also: INDEX1 (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64), INDEX (M6502, CBM4S79, HV1, HV1R,
;;   HV2, HV4, HV4R, BV20)
Pointer1 = $22

;; Second two-byte index scratch.
;; Also: INDEX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pointer2 = $24

;; High byte of multiplication or division result scratch.
;; Also: RESHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result1 = $26

;; Second byte of multiplication or division result scratch.
;; Also: RESMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result2 = $27

;; Multiplication addend scratch, sharing <Result3>.
;; Also: ADDEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Addend = $28

;; Third result byte, shared with <Addend>.
;; Also: RESMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result3 = $28

;; Low byte of multiplication or division result scratch.
;; Also: RESLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Result4 = $29

;; Two-byte pointer to the first program line, after the result overflow byte.
;; Also: TXTTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ProgramStart = $2B

;; Two-byte pointer to simple variables after the program.
;; Also: VARTAB (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
VariablesStart = $2D

;; Two-byte pointer to arrays after the simple variables.
;; Also: ARYTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysStart = $2F

;; Two-byte pointer to the end of variable and array storage.
;; Also: STREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArraysEnd = $31

;; Two-byte pointer to the bottom of allocated string space.
;; Also: FRETOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringsBottom = $33

;; Two-byte pointer to a newly allocated string.
;; Also: FRESPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewString = $35

;; Two-byte upper limit of BASIC's string storage.
;; Also: MEMSIZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MemoryTop = $37

;; Current two-byte line number; its high byte is $FF for direct execution.
;; Also: CURLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CurrentLine = $39

;; Two-byte line number saved for `CONT`.
;; Also: OLDLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedLine = $3B

;; Two-byte text pointer saved for `CONT`.
;; Also: OLDTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoppedText = $3D

;; Two-byte line number of the current `DATA` statement.
;; Also: DATLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataLine = $3F

;; Two-byte pointer into `DATA` for `READ`.
;; Also: DATPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DataPointer = $41

;; Two-byte pointer into input for `INPUT` or `READ`.
;; Also: INPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputPointer = $43

;; Two-byte encoded variable name.
;; Also: VARNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableName = $45

;; Power-of-ten table pointer for numeric output, sharing <VariablePointer>.
;; Also: FDECPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowerTablePointer = $47

;; Two-byte pointer to a variable's value, shared with <PowerTablePointer>.
;; Also: VARPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariablePointer = $47

;; Two-byte `FOR` or assignment pointer, also used for the WAIT masks.
;; Also: FORPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignedVariable = $49

;; The logical file number that `OPEN` and `CLOSE` parse, and in `LOAD` and `SAVE` the device: the first byte of
;; <AssignedVariable>, which `WAIT` uses for its AND mask.
FileParameter = $49

;; `LIST`'s saved index into the line it is listing, sharing <AssignedVariable>.
;; Also: LSTPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListOffset = $49

;; WAIT AND mask, sharing the first byte of <AssignedVariable>.
;; Also: ANDMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitAndMask = $49

;; The device number that `OPEN` parses: the second byte of <AssignedVariable>, `WAIT`'s exclusive-OR mask.
DeviceParameter = $4A

;; WAIT exclusive-OR mask, sharing the second byte of <AssignedVariable>.
;; Also: EORMSK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WaitXorMask = $4A

;; Two-byte pointer to the current operator table entry.
;; Also: OPPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorPointer = $4B

;; Variable-list pointer sharing <OperatorPointer>.
;; Also: VARTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
VariableListPointer = $4B

;; Current relational-operator mask.
;; Also: OPMASK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorMask = $4D

;; Garbage-collection pointer, sharing <FunctionPointer>.
;; Also: GRBPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorPointer = $4E

;; Five-byte floating-point temporary overlapping <FunctionPointer> and <DescriptorPointer>.
;; Also: TEMPF3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary3 = $4E

;; Two-byte function-definition pointer, shared with <CollectorPointer> and <FloatTemporary3>.
;; Also: DEFPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionPointer = $4E

;; Two-byte pointer to a string descriptor.
;; Also: DSCPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DescriptorPointer = $50

;; Garbage collector's descriptor-size scratch, after the extra temporary byte.
;; Also: FOUR6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorStep = $53

;; Writable three-byte jump whose operand bytes are <CollectorOffset> and <FunctionJumpHigh>.
;; Also: JMPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJump = $54

;; The string collector's descriptor-offset scratch, sharing the first operand byte of <FunctionJump>.
;; Also: SIZE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorOffset = $55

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
UnshiftedExtension = $56

.endscope


;; The second operand byte of <FunctionJump>, which the floating-point code borrows: while adding, the extension
;; (rounding) byte of the operand that is not shifted, the shifted one's being in <FacExtension>; `EXP` keeps its
;; rounding byte here.
;; Also: OLDOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionJumpHigh = $56

;; The handlers of BASIC's functions, each named for its keyword, which the function table dispatches to.
.scope Functions
.scope Exp

;; Where <Functions::Exp> keeps the product's rounding byte while it splits off the integer part. The byte is
;; <FunctionJumpHigh>, which Microsoft's source names OLDOV here too.
RoundingByte = $56

.endscope
.endscope


;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary1 = $57

;; Two-byte array-building pointer, sharing <DestinationEnd>.
;; Also: ARYPNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayPointer = $58

;; Two-byte end of the destination block, shared with <ArrayPointer>.
;; Also: HIGHDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationEnd = $58

;; Two-byte end of the source block.
;; Also: HIGHTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEnd = $5A

;; Five-byte floating-point temporary overlapping transfer scratch.
;; Also: TEMPF2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FloatTemporary2 = $5C

;; Two-byte transfer scratch, shared with <DigitCount> and <DecimalExponent>.
;; Also: LOWDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DestinationStart = $5D

;; Decimal digit-count scratch, sharing <DestinationStart>.
;; Also: DECCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitCount = $5D

;; Decimal exponent scratch, sharing the second byte of <DestinationStart>.
;; Also: TENEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalExponent = $5E

;; Two-byte garbage-collection pointer, sharing <SourceStart>.
;; Also: GRBTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CollectorTop = $5F

;; Decimal-point flag, sharing the first byte of <SourceStart>.
;; Also: DPTFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPointSeen = $5F

;; Two-byte start of the source block, shared with <CollectorTop>.
;; Also: LOWTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceStart = $5F

;; Decimal exponent sign flag, sharing the second byte of <SourceStart>.
;; Also: EXPSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), EPSGN (BV20, BC64)
ExponentSign = $60

;; Floating-point accumulator, also descriptor scratch <NewDescriptor>.
;; Also: FAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fac = $61

;; Exponent of <Fac>.
;; Also: FACEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExponent = $61

;; Temporary string descriptor built in <Fac>.
;; Also: DSCTMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NewDescriptor = $61

;; High mantissa byte of <Fac>.
;; Also: FACHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa1 = $62

;; Second mantissa byte of <Fac>.
;; Also: FACMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa2 = $63

;; Integer-conversion scratch, sharing <FacMantissa3>.
;; Also: INDICE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArrayIndex = $64

;; Third mantissa byte of <Fac>, shared with <ArrayIndex>.
;; Also: FACMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa3 = $64

;; Low mantissa byte of <Fac>.
;; Also: FACLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacMantissa4 = $65

;; Unpacked sign of <Fac>.
;; Also: FACSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacSign = $66

;; The sign of the number being read: set by a leading minus, tested to negate it at the end. Shared with
;; <PolynomialDegree>.
;; Also: SGNFLG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputSign = $67

;; Polynomial degree counter, sharing <InputSign>.
;; Also: DEGREE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialDegree = $67

;; The fill byte for whole-byte right shifts: 0, or $FF to extend a sign.
;; Also: BITS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftFill = $68

;; Floating-point argument exponent.
;; Also: ARGEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgExponent = $69

;; High mantissa byte of the floating-point argument.
;; Also: ARGHO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa1 = $6A

;; Second mantissa byte of the floating-point argument.
;; Also: ARGMOH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa2 = $6B

;; Third mantissa byte of the floating-point argument.
;; Also: ARGMO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa3 = $6C

;; Low mantissa byte of the floating-point argument.
;; Also: ARGLO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgMantissa4 = $6D

;; Unpacked sign of the floating-point argument.
;; Also: ARGSGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSign = $6E

;; Arithmetic result-sign scratch, shared with <StringPointer>.
;; Also: ARISGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResultSign = $6F

;; Two-byte string or descriptor pointer, sharing <ResultSign> and <FacExtension>.
;; Also: STRNG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64), STRNGI (BV20, BC64)
StringPointer = $6F

;; Floating-point accumulator overflow byte.
;; Also: FACOV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacExtension = $70

;; Two-byte linear array index, sharing <NumberBufferPointer>.
;; Also: CURTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinearIndex = $71

;; Two-byte numeric-output pointer, shared with <TokenizePointer>, <SecondStringPointer>, <PolynomialPointer> and
;; <LinearIndex>.
;; Also: FBUFPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPointer = $71

;; Two-byte polynomial-coefficient pointer, sharing <NumberBufferPointer>.
;; Also: POLYPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PolynomialPointer = $71

;; Two-byte string or descriptor pointer, sharing <NumberBufferPointer>.
;; Also: STRNG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondStringPointer = $71

;; Two-byte tokenizer buffer pointer, sharing <NumberBufferPointer>.
;; Also: BUFPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TokenizePointer = $71

;; Character-fetch entry in the code copied to page zero.
;; Also: CHRGET (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetNextCharacter = $73

;; Fetch entry that does not first increment <TextPointer>; it skips spaces.
;; Also: CHRGOT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
GetCurrentCharacter = $79

;; Two-byte load operand in <GetCurrentCharacter>, the current BASIC text pointer.
;; Also: TXTPTR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
TextPointer = $7A

;; Character-classification entry in the copied <GetNextCharacter> code.
;; Also: QNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClassifyCharacter = $80

;; Return instruction in the copied <GetNextCharacter> code.
;; Also: CHRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderReturn = $8A

;; Five-byte packed random-number state.
;; Also: RNDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomValue = $8B

;; I/O status byte in the standard kernal's page zero. BASIC reads it through <KernalReadStatus>.
;;
;; Also: CQSTAT (M6502), CSTAT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), SATUS (K4S79, HVK4)
IoStatus = $90

;; Three-byte clock in the standard kernal's page zero. BASIC reads and sets it through <KernalReadClock> and
;; <KernalSetClock>.
;;
;; The PET's kernal listings (K4S79, HVK4) call the PET's clock, at $8D, `TIME`, a name the builds give a switch.
;; Also: CQTIMR (M6502), CTIMR (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
JiffyClock = $A0

;; Byte immediately before <NumberBuffer>, usable by `STR$` output.
;; Also: LOFBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberBufferPrefix = $FF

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

;; Where <ReportError> goes, with the error's number in X.
;; Also: IERROR (BV20, BC64)
ErrorVector = $0300

;; Where <CommandLoop> goes to read the next line typed.
;; Also: IMAIN (BV20, BC64)
CommandLoopVector = $0302

;; Where <Tokenize> goes to turn a typed line's keywords into tokens.
;; Also: ICRNCH (BV20, BC64)
TokenizeVector = $0304

;; Where `LIST` goes to print a character or token of a program line.
;; Also: IQPLOP (BV20, BC64)
ListTokenVector = $0306

;; Where <ExecuteStatement> goes to run the statement at the text pointer.
;; Also: IGONE (BV20, BC64)
StatementVector = $0308

;; Where <EvaluateOperand> goes to read an operand: a number, a variable, a function or a bracketed expression.
;; Also: IEVAL (BV20, BC64)
OperandVector = $030A

;; The accumulator `SYS` loads before it calls, and keeps when the routine returns.
;; Also: SAREG (BV20, BC64)
SysAccumulator = $030C

;; The X register `SYS` loads before it calls, and keeps when the routine returns.
;; Also: SXREG (BV20, BC64)
SysX = $030D

;; The Y register `SYS` loads before it calls, and keeps when the routine returns.
;; Also: SYREG (BV20, BC64)
SysY = $030E

;; The status register `SYS` loads before it calls, and keeps when the routine returns.
;; Also: SPREG (BV20, BC64)
SysStatus = $030F

;; Three-byte writable jump used by `USR`, after `SYS`'s registers.
;; Also: USRPOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UserVector = $0310

;; The kernal's start-up starts BASIC through this word: <ColdStart>'s address.
BasicColdStartVector = $A000

;; STOP-RESTORE and BRK start BASIC warm through this word: <WarmStart>'s address.
BasicWarmStartVector = $A002

;; The signature after the vectors, the ROM's name.
BasicSignature = $A004

;; Statement handler addresses minus one, indexed by token starting with `END`.
;; Disk commands, when present, follow `GO` in this table even though their tokens follow the functions.
;; Also: STMDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StatementTable = $A00C

;; Function entry addresses, in token order from `SGN` through `MID$`.
;; Also: FUNDSP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FunctionTable = $A052

.scope FunctionTable

;; `USR`'s entry: the writable jump at <UserVector>.
;; Also: USRLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Usr = $A058

;; `COS`'s entry, Microsoft's patch point; nothing refers to it, and the label is kept for its old name.
;; Also: COSFIX (M6502)
Cos = $A066

;; `SIN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: SINFIX (M6502)
Sin = $A068

;; `TAN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: TANFIX (M6502)
Tan = $A06A

;; `ATN`'s entry, Microsoft's patch point; kept for its old name.
;; Also: ATNFIX (M6502)
Atn = $A06C

.endscope


;; Operator precedence bytes and handler addresses, in the order of tokens + through OR.
;;
;; Each entry is one precedence byte followed by a little-endian handler address minus one. The evaluator
;; stacks that address for RTS dispatch. Higher precedence binds more tightly; the following entries provide
;; unary negation, NOT and the shared relational handler.
;; Also: OPTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorTable = $A080

.scope OperatorTable

;; Precedence and handler address minus one for unary negation.
;; Also: NEGTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negation = $A095

;; Precedence and handler address minus one for NOT.
;; Also: NOTTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Not = $A098

;; Precedence and handler address minus one for relational comparisons.
;; Also: PTDORL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Relation = $A09B

.endscope


;; Reserved words in token order; bit 7 marks the last character of each spelling.
;; <Tokenize> searches this list and <Statements::List> expands tokens from it. A zero byte ends the list.
;; Also: RESLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReservedWords = $A09E

;; "TOO MANY FILES": the kernal's error 1, an eleventh file opened while its table holds ten.
;; Also: ERR01 (BV20, BC64)
TooManyFilesMessage = $A19E

;; "FILE OPEN": the kernal's error 2, a logical file number already open.
;; Also: ERR02 (BV20, BC64)
FileOpenMessage = $A1AC

;; "FILE NOT OPEN": the kernal's error 3.
;; Also: ERR03 (BV20, BC64)
FileNotOpenMessage = $A1B5

;; "FILE NOT FOUND": the kernal's error 4.
;; Also: ERR04 (BV20, BC64)
FileNotFoundMessage = $A1C2

;; "DEVICE NOT PRESENT": the kernal's error 5.
;; Also: ERR05 (BV20, BC64)
DeviceNotPresentMessage = $A1D0

;; "NOT INPUT FILE": the kernal's error 6.
;; Also: ERR06 (BV20, BC64)
NotInputFileMessage = $A1E2

;; "NOT OUTPUT FILE": the kernal's error 7.
;; Also: ERR07 (BV20, BC64)
NotOutputFileMessage = $A1F0

;; "MISSING FILE NAME": the kernal's error 8.
;; Also: ERR08 (BV20, BC64)
MissingFileNameMessage = $A1FF

;; "ILLEGAL DEVICE NUMBER": the kernal's error 9.
;; Also: ERR09 (BV20, BC64)
IllegalDeviceNumberMessage = $A210

;; "NEXT WITHOUT FOR".
;; Also: ERR10 (BV20, BC64)
NextWithoutForMessage = $A225

;; "SYNTAX".
;; Also: ERR11 (BV20, BC64)
SyntaxMessage = $A235

;; "RETURN WITHOUT GOSUB".
;; Also: ERR12 (BV20, BC64)
ReturnWithoutGosubMessage = $A23B

;; "OUT OF DATA".
;; Also: ERR13 (BV20, BC64)
OutOfDataMessage = $A24F

;; "ILLEGAL QUANTITY".
;; Also: ERR14 (BV20, BC64)
IllegalQuantityMessage = $A25A

;; "OVERFLOW".
;; Also: ERR15 (BV20, BC64)
OverflowMessage = $A26A

;; "OUT OF MEMORY".
;; Also: ERR16 (BV20, BC64)
OutOfMemoryMessage = $A272

;; "UNDEF'D STATEMENT".
;; Also: ERR17 (BV20, BC64)
UndefinedStatementMessage = $A27F

;; "BAD SUBSCRIPT".
;; Also: ERR18 (BV20, BC64)
BadSubscriptMessage = $A290

;; "REDIM'D ARRAY".
;; Also: ERR19 (BV20, BC64)
RedimensionedArrayMessage = $A29D

;; "DIVISION BY ZERO".
;; Also: ERR20 (BV20, BC64)
DivisionByZeroMessage = $A2AA

;; "ILLEGAL DIRECT".
;; Also: ERR21 (BV20, BC64)
IllegalDirectMessage = $A2BA

;; "TYPE MISMATCH".
;; Also: ERR22 (BV20, BC64)
TypeMismatchMessage = $A2C8

;; "STRING TOO LONG".
;; Also: ERR23 (BV20, BC64)
StringTooLongMessage = $A2D5

;; "FILE DATA".
;; Also: ERR24 (BV20, BC64)
FileDataMessage = $A2E4

;; "FORMULA TOO COMPLEX".
;; Also: ERR25 (BV20, BC64)
FormulaTooComplexMessage = $A2ED

;; "CAN'T CONTINUE".
;; Also: ERR26 (BV20, BC64)
CantContinueMessage = $A300

;; "UNDEF'D FUNCTION".
;; Also: ERR27 (BV20, BC64)
UndefinedFunctionMessage = $A30E

;; "VERIFY": a `VERIFY` that found the file different.
;; Also: ERR28 (BV20, BC64)
VerifyMessage = $A31E

;; "LOAD": a `LOAD` that failed with a status other than end of file.
;; Also: ERR29 (BV20, BC64)
LoadMessage = $A324

;; The addresses of the messages, by error number from 1: <ReportError> reads entry X at this table's address plus 2X
;; minus 2.
;; Also: ERRTAB (BV20, BC64)
ErrorMessageAddresses = $A328

;; The message after a `VERIFY` typed directly that found the file the same.
;; Also: OKMSG (BV20, BC64)
OkMessage = $A364

;; Suffix appended to an error message; it starts with a space more, for the 64's 40 columns.
;; Also: ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ErrorSuffix = $A369

;; Introduction before the line number in an error or break message.
;; Also: INTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LineNumberPrefix = $A371

;; Message shown when the interpreter is ready for another command.
;; Also: REDDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadyMessage = $A376

;; Message shown when execution is stopped.
;; Also: BRKTXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BreakMessage = $A381

;; "BREAK", error 30's message: the end of <BreakMessage>. Unlike the other messages it ends with a zero, so
;; <ReportError> prints the zero and then a space, the shifted space with its bit 7 masked off, and stops at that
;; bit 7.
;; Also: ERR30 (BV20, BC64)
BreakErrorMessage = $A383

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
FindForFrame = $A38A

.scope FindForFrame

;; Stops at a frame not marked `TOKEN_FOR`; a zero <AssignedVariable> high byte adopts this frame's variable.
;; Also: FFLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextFrame = $A38F

;; Compares the frame's variable pointer with <AssignedVariable>.
;; Also: CMPFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $A3A4

;; Adds `FOR_FRAME_SIZE` to X, modulo 256, and loops unless X is then exactly 0.
;; Also: ADDFRS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipFrame = $A3B0

;; Returns.
;; Also: FFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A3B7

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
MoveRangeUp = $A3B8

.scope MoveRangeUp

;; Copies without the space check or updating <ArraysEnd>.
;; Also: BLTUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unchecked = $A3BF

;; Lowers <DestinationEnd> by the partial-page length.
;; Also: BLT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDestination = $A3DC

;; (<SourceEnd>),y to (<DestinationEnd>),y.
;; Also: BLTLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyByte = $A3E8

;; Dey; loop; then copies offset 0.
;; Also: MOREN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $A3EC

;; Steps both high bytes down a page; X pages.
;; Also: DECBLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $A3F3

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
CheckStack = $A3FB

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
CheckFreeMemory = $A408

.scope CheckFreeMemory

;; Pushes A, Y and nine scratch bytes, calls <Strings::CollectGarbage>.
;; Also: TRYMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $A412

;; Pushes <FloatTemporary1>+x for x = 9 down to 1.
;; Also: REASAV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveScratch = $A416

;; Pulls the nine bytes back after collection.
;; Also: REASTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreScratch = $A421

;; Returns.
;; Also: REARTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A434

.endscope


;; Reports an `OUT OF MEMORY` error: loads its offset, or with <NUMBERED_ERRORS> its number, and falls into
;; <ReportError>.
;; Also: OMERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportOutOfMemory = $A435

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
ReportError = $A437

;; The aliases for Commodore's names. Code uses the definitions' own names; these exist for the old names.
.scope Commodore

;; Inherit: <ReportError::Default>
;; Also: NERROX (BC64)
ReportErrorDefault = $A43A

.endscope

.scope ReportError

;; The ROM's error handler, where the VIC-20's <ErrorVector> points unless a program changes it; the 64's
;; points at `ReportErrorOrReady`, which comes here for an error.
;; Also: NERROR (BV20)
Default = $A43A

;; Starts a new line and prints the question mark.
;; Also: ERRCRD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintMessage = $A44E

;; Prints the message's characters until the one with bit 7 set, then falls into <ReportError::AddErrorSuffix>.
;; Also: GETERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $A456

;; Resets execution state and loads the address of <ErrorSuffix>, then falls into <ReportMessage>; the message loop
;; falls here at the message's last character.
;; Also: TYPERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4)
AddErrorSuffix = $A462

.endscope


;; Prints the message at A/Y and the current line number unless execution is direct, then falls into the vendor's
;; <ReadyForCommand>.
;; In: A = message address low byte, Y = message address high byte
;; See: <ReportError>, <Statements::Stop>, <PrintText>, <Float::PrintInLineNumber>, <ReadyForCommand>
;; Also: ERRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportMessage = $A469

.scope Commodore continued

;; Inherit: <::ReadyForCommand>
;; Also: READYX (BC64)
ReadyForCommand = $A474

.endscope


;; Prints the READY message and falls into <CommandLoop>.
;;
;; Where `clearSuppression` is 1 (BASIC 1 and 2), it first clears the output-suppression flag. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it then turns the kernal's control messages on, for direct mode.
;; See: <CommandLoop>
;; Also: READY (M6502, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, CBM4S79, BV20)
ReadyForCommand = $A474

;; Reads and executes a direct command, or inserts, replaces or deletes a numbered program line.
;;
;; Where `resetBeforeInsert` is 1 (BASIC 2 and 4), a new line first clears the variables and relinks the program.
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `CommandLoopVector`, to its `Default` entry
;; unless a program has changed the vector.
;; See: <InputLine>, <Tokenize>, <FindLine>, <LinkProgram>
;; Also: MAIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CommandLoop = $A480

.scope CommandLoop

;; The ROM's command loop, where <CommandLoopVector> points unless a program changes it.
;; Also: NMAIN (BV20, BC64)
Default = $A483

;; Finds the numbered input line and removes its old version when present, by moving the rest of the program down.
;;
;; No matching line leaves <SourceStart> at the insertion position.
;; See: <ReadLineNumber>, <Tokenize>, <FindLine>
;; Also: MAIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EditLine = $A49C

;; Both borrow paths join here to add the low offset into the move's source pointer.
;; Also: QDECT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMoveSource = $A4D7

;; Copies a page at a time, X pages, from the source to <Pointer2>, closing the old line's gap.
;; Also: MLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MoveDown = $A4DF

;; After any deletion: an empty line relinks; otherwise opens space with <MoveRangeUp>.
;; Also: NODEL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InsertLine = $A4ED

;; Stores the high byte of the move's end and opens the gap with <MoveRangeUp>.
;; Also: NODELC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OpenGap = $A508

;; Copies the tokenized line from the input buffer into the program.
;; Also: STOLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyLine = $A522

.endscope


;; Clears execution state and relinks the program after an edit, then enters <CommandLoop>; where `linkReturns`
;; is 0 (BASIC 1) it falls into <LinkProgram>, which enters <CommandLoop> itself.
;; See: <ResetProgramState>, <LinkProgram>
;; Also: FINI (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ClearAndRelink = $A52A

;; Rebuilds the linked program addresses by scanning each zero-terminated line.
;;
;; Where `linkReturns` is 0 (BASIC 1) it enters <CommandLoop> at the end; in BASIC 2 and 4 it returns.
;; In: ProgramStart = the first line, with a zero high link byte marking the end of the program
;; Also: LNKPRG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LinkProgram = $A533

.scope LinkProgram

;; Tests a line's link high byte; zero ends the program.
;; Also: CHEAD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $A53C

;; Steps Y to the line's zero, then stores the next line's address, just past it, as the line's link.
;; Also: CZLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScanLine = $A544

;; Returns at the end of the program.
;; Also: LNKRTS (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
Return = $A55F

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
InputLine = $A560

.scope InputLine

;; Reads and stores the next character.
;; Also: INLINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $A562

;; Jumps on to <FinishInputLine>.
;; Also: FININ1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToFinishInputLine = $A576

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
Tokenize = $A579

.scope Tokenize

;; The ROM's tokenizer, where <TokenizeVector> points unless a program changes it.
;; Also: NCRNCH (BV20, BC64)
Default = $A57C

;; Reads the next input character; a high-bit character other than pi is skipped.
;; Also: KLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $A582

;; Copies a space; records the end delimiter and starts a quoted copy at a quote.
;; Also: CMPSPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSpace = $A58E

;; Copies digits, `:` and `;` unchanged.
;; Also: KLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDigit = $A5A4

;; Sets up the walk of <ReservedWords> from the current input position.
;; Also: MUSTCR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchWords = $A5AC

;; A character matched: advances in the table and the input.
;; Also: RESER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterMatched = $A5B6

;; Advances the input index; BASIC 1 skips spaces here.
;; Also: RESPUL (M6502, HV1, HV1R)
AdvanceInput = $A5B7

;; Compares the input character with the table's.
;; Also: RESCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareCharacter = $A5B8

;; Reloads Y from <TokenizePointer> and stores the token in A; the keyword matcher's exit.
;; Also: GETBPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreToken = $A5C7

;; Stores A at the output position and ends at a zero; after a colon or `DATA` sets <TokenizeState>, and after `REM`
;; copies the rest of the line.
;; Also: STUFFH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreByte = $A5C9

;; Stores the colon's (0) or `DATA`'s (nonzero) difference in <TokenizeState>.
;; Also: COLIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTokenizeState = $A5DC

;; Not `REM`: goes back to the keyword loop; `REM`: clears <EndDelimiter> and copies the rest of the line.
;; Also: NODATT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRem = $A5DE

;; Reads the next input character, or folds its case, and stops at a zero or <EndDelimiter>.
;; Also: STR1 (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
CopyLiteral = $A5E5

;; Stores the literal character and continues copying; the vendor's tokenizer enters here at a quote.
;; Also: STRNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreLiteral = $A5EE

;; A mismatch: restores the input index, counts the word and skips to its end.
;; Also: NTHIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextWord = $A5F5

;; Reads table bytes until the word's last character.
;; Also: NTHIS1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $A5F9

;; Stores the line's end and sets <TextPointer> to the byte before <InputBuffer>.
;; Also: CRDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $A609

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: LISTRT (M6502)
Return = $A612

.endscope


;; Finds the stored program line equal to or immediately after <LineNumber>.
;; In: LineNumber = line number to find
;; Out: SourceStart = link field of the matching or following line or the end marker, carry = set for an exact match
;; Entry:
;;   FromAddress = searches from the line at A (low) and X (high)
;;   Done = returns; <Statements::New> and List's range parsing branch here for a syntax error return
;; Also: FNDLIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLine = $A613

.scope FindLine

;; Searches from the line at A (low) and X (high).
;; Also: FNDLNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromAddress = $A617

;; High bytes equal: compares the low bytes.
;; Also: FNDLO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareLow = $A62E

;; Loads the link into A/X and loops.
;; Also: AFFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $A637

;; Zero link (end of program): clears carry.
;; Also: FLINRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotFound = $A640

;; Returns; <Statements::New> and List's range parsing branch here for a syntax error return.
;; Also: FLNRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A641

.endscope

;; The handlers of BASIC's statements and commands, each named for its keyword, which the statement table dispatches
;; to, with the entries they share.
.scope Statements

;; Discards the program and falls into the variable and stack reset; with text after the statement, returns.
;; In: zero = set at the end of the statement, carry = as <EraseProgram> takes it
;; See: <ClearVariables>, <EraseProgram>
;; Also: SCRATH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
New = $A642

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
EraseProgram = $A644

;; Positions the text pointer before the program and clears variables and execution state.
;;
;; It clears them by falling into the next entry the build emits: in BASIC 1 <ClearVariables>, elsewhere
;; <Statements::Clear>, which returns unless zero is set, so those builds pass `runSetsZero` = 1 to load zero
;; first.
;; See: <RewindTextPointer>, <ClearVariables>
;; Also: RUNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetProgramState = $A659

.scope Statements continued

;; Discards variables and execution state, retaining the program text; with text after the statement, returns.
;; In: zero = set at the end of the statement
;; See: <ClearVariables>
;; Also: CLEAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Clear = $A65E

.endscope


;; Resets string, variable and array storage, then falls into the DATA and stack reset.
;;
;; Where `closeFiles` is 2 (the VIC-20 and the 64), it closes the files first, and `AfterClose` resets the storage
;; without closing them.
;; See: <ResetStack>, <Statements::Restore>
;; Also: CLEARC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearVariables = $A660

.scope ClearVariables

;; Resets the storage without closing the files, as BASIC does when RS-232 has moved the top of memory.
AfterClose = $A663

.endscope

.scope Commodore continued

;; Inherit: <ClearVariables::AfterClose>
;; Also: CLEART (BV20, BC64)
ClearVariablesAfterClose = $A663

.endscope

.scope ClearVariables continued

;; Calls <Statements::Restore>, then falls into <ResetStack>.
;; Also: FLOAD (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RestoreData = $A677

.endscope


;; Discards FOR and GOSUB frames while preserving the return address and freeing string temporaries.
;;
;; <SubscriptMode> is cleared and CONT is disabled. The early stack sequence stores the return address before
;; moving the stack pointer; an interrupt in between can overwrite it.
;; Entry:
;;   Done = returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error
;; See: <FindForFrame>, <Statements::Cont>
;; Also: STKINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetStack = $A67A

.scope ResetStack

;; Returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error.
;; Also: STKRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A68D

.endscope


;; Sets <TextPointer> to one byte before <ProgramStart>.
;; Also: STXTPT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RewindTextPointer = $A68E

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
List = $A69C

.endscope

.scope Statements continued
.scope List

;; <ReadLineNumber>, <FindLine>, then checks for the end, minus (or comma).
;; Also: GOLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFirstBound = $A6A4

;; Drops the statement loop's return; a zero upper bound becomes $FFFF; falls into <Statements::List::NextLine>.
;; Also: LSTEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StartListing = $A6BB

;; Displays linked lines through the inclusive upper bound.
;;
;; The stop check and newline precede the upper-bound comparison. A zero high byte in the next link
;; ends the listing. With `trackQuotes`, each line starts with <TokenizeState> = 1, complemented for each quote.
;; In: SourceStart = link field of the first line, LineNumber = inclusive upper bound
;; See: <CheckStop>, <Statements::List::CheckToken>
;; Also: LIST4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $A6C9

;; Carry set (line above the bound) finishes.
;; Also: TSTDUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPastEnd = $A6E6

;; Saves the offset in <ListOffset>, prints the line number, then a space.
;; Also: TYPLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListLine = $A6E8

;; Reloads the line offset, clears bit 7 of A, falls into <Statements::List::ListCharacter>.
;; Also: PRIT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResumeLine = $A6EF

;; Outputs A; with columnMode wraps at the column and indents to 5.
;; Also: PLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListCharacter = $A6F3

;; Next byte: nonzero to <Statements::List::CheckToken>; zero follows the link to the next line.
;; Also: PLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $A700

;; Optional carriage return, then jmp to the resume entry.
;; Also: GRODY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $A714

;; Prints a stored character or expands a token using <ReservedWords>.
;;
;; The high bit marks the last byte of each reserved word. In table mode 0 Y wraps after 256 table bytes; the two
;; indirect modes can walk farther. Tokens are not checked against the end of the table. Where the build passes `vector`
;; (the VIC-20 and the 64), it jumps through it first, to `CheckTokenDefault` unless a program has changed it.
;; In: A = nonzero stored byte, Y = offset in the current line, negative = bit 7 of A
;; See: <Statements::List::NextLine>, <PrintCharacter>
;; Also: QPLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckToken = $A717

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Statements::List::CheckTokenDefault>
;; Also: NQPLOP (BV20, BC64)
CheckTokenDefault = $A71A

.endscope

.scope Statements continued
.scope List continued

;; The ROM's <Statements::List::CheckToken>, where the RAM vector points unless a program changes it.
CheckTokenDefault = $A71A

;; Dex per keyword; reaching the token's count prints that word.
;; Also: RESRCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindWord = $A72C

;; Reads table bytes until one with bit 7 set (a word's last byte).
;; Also: RESCR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $A72F

;; Prints the keyword's bytes up to the one with bit 7 set.
;; Also: PRIT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListWord = $A737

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
For = $A742

.endscope

.scope Statements continued
.scope For

;; Drops the statement loop's return address (where an earlier frame for the variable was found, the stack pointer
;; already left it behind, and this drops the old frame's last two bytes), makes sure the stack has room for nine
;; more two-byte entries (<CheckStack>), and pushes the text pointer after the statement and <CurrentLine>. Then it
;; requires `TO`, evaluates the limit, puts its sign into the mantissa's top bit, and has
;; <EvaluateExpression::PushFac> push it and continue at <ReadStep>.
;; Also: NOTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BuildFrame = $A753

;; Loads the default step of one, or evaluates the expression after STEP, and completes the FOR frame.
;; Also: LDFONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadStep = $A78B

;; Pushes the step through <EvaluateExpression::PushSignedFac>, its sign first (from <Float::GetSign>), then
;; <AssignedVariable>.
;; Also: ONEON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStep = $A79F

;; Pushes the `FOR` token, which completes the frame, and falls into the vendor's statement loop.
;; Also: NXTCON (M6502)
PushToken = $A7AB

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
NextStatement = $A7AE

.scope NextStatement

;; Reads the byte at <TextPointer>: a zero reads the next line, and anything else is checked as a separator.
;; Also: DIRCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSeparator = $A7BE

;; A line follows: reads its number and moves <TextPointer> to its text.
;; Also: DIRCN1 (CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ReadLine = $A7CE

.endscope


;; Fetches a statement's first character, dispatches it with <DispatchStatement>, then continues at
;; <NextStatement>.
;;
;; With <BASIC_RAM_VECTORS> (the VIC-20 and the 64), it jumps through `StatementVector`, to its `Default` entry
;; unless a program has changed the vector.
;; Also: GONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExecuteStatement = $A7E1

.scope ExecuteStatement

;; The ROM's statement execution, where <StatementVector> points unless a program changes it.
;; Also: NGONE (BV20, BC64)
Default = $A7E4

;; Dispatches the statement; nothing branches here, and the label is kept for its old name.
;; Also: NGONE1 (BV20, BC64)
Dispatch = $A7E7

.endscope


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
DispatchStatement = $A7ED

.scope DispatchStatement

;; Subtracts <TOKEN_END> from A and dispatches.
;; Also: GONE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithToken = $A7EF

;; Jumps on to <Statements::Let>.
;; Also: GLET (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToLet = $A804

.endscope


;; Runs the next statement after a colon; anything else is a syntax error.
;; In: A = the nonzero byte at <TextPointer>
;; Entry:
;;   ToSyntaxError = jumps to <SyntaxError>; for a token beyond the statements, <DispatchStatement> branches
;;     here where `diskCommands` is 1 (BASIC 4), and BASIC 2's `GO` check where it is 0
;; Errors: SYNTAX for any byte other than a colon
;; Also: MORSTS (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CheckStatementSeparator = $A807

.scope CheckStatementSeparator

;; Jumps on to <SyntaxError>.
;; Also: SNERR1 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $A80B

.endscope


;; BASIC 2's token past the statements: `GO` requires `TO` and continues as <Statements::GoTo>, and any
;; other token is a syntax error.
;; In: A = the token less <TOKEN_END>
;; Also: SNERRX (M6502, HV2, BV20, BC64)
CheckGoStatement = $A80E

.scope Statements continued

;; Positions the DATA reader before the first program line.
;; Entry:
;;   SetDataPointer = Stores A/Y in <DataPointer>; `READ`'s finish enters here
;;   Done = returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement
;; See: <Statements::Read>, <DataPointer>
;; Also: RESTOR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Restore = $A81D

.endscope

.scope Statements continued
.scope Restore

;; Stores A/Y in <DataPointer>; `READ`'s finish enters here.
;; Also: RESFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDataPointer = $A827

;; Returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement.
;; Also: ISCRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A82B

.endscope
.endscope


;; Tests the STOP key, between statements, and falls into <Statements::Stop>: with the key down, the program
;; stops at BREAK. The kernal's test leaves zero set while the key is down, and carry set then too.
;; See: <Statements::StopOrEnd>
;; Also: ISCNTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStop = $A82C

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
Stop = $A82F

;; Ends the program without a message: clears carry and falls into <Statements::StopOrEnd>.
;; In: zero = set at the end of the statement
;; Also: END (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
End = $A831

;; Stops the program. With text after the statement it returns, and the dispatcher reports the syntax error. In a
;; program it saves <TextPointer> and <CurrentLine> in <StoppedText> and <StoppedLine> for `CONT`. Then it drops
;; the statement loop's return address and reports BREAK, with carry set, or goes to <ReadyForCommand>.
;; In: carry = set for BREAK, zero = set at the end of the statement
;; Entry:
;;   SaveLine = saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here
;;   Finish = reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers
;;     enter here at the end of the program
;; Also: STOPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StopOrEnd = $A832

.endscope

.scope Statements continued
.scope StopOrEnd

;; Saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here.
;; Also: STPEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveLine = $A841

;; Drops the statement loop's return address.
;; Also: DIRIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DiscardReturn = $A849

;; Reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers enter
;; here at the end of the program.
;; Also: ENDCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $A84B

;; Jumps to <ReadyForCommand>, or to the macro's `ready` where it gives one.
;; Also: GORDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReady = $A854

.endscope
.endscope

.scope Statements continued

;; Resumes at the saved line and text position, or reports CAN'T CONTINUE.
;; Entry:
;;   Done = returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early
;;     dispatcher return through it
;; See: <Statements::Stop>, <ResetStack>
;; Also: CONT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cont = $A857

.endscope

.scope Statements continued
.scope Cont

;; Returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early dispatcher
;; return through it.
;; Also: CONTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A870

.endscope
.endscope

.scope Statements continued

;; Clears variables and runs from the beginning or the specified line.
;; In: zero = set at the end of the statement; any other text, even one that is not a line number, goes to the
;;   line <ReadLineNumber> reads there (line 0 when it reads no digits) after clearing the variables
;; Errors: UNDEF'D STATEMENT if the program lacks that line, line 0 included
;; See: <ResetProgramState>, <ClearVariables>, <Statements::GoSub::Transfer>
;; Also: RUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Run = $A871

;; Saves the caller and transfers to its target line.
;;
;; From low to high addresses the five-byte stack frame holds `TOKEN_GOSUB`, the current line number and the text
;; pointer at the target's line number, on its first digit. <Statements::Return> later skips the saved number.
;; Entry:
;;   Transfer = <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here
;; See: <Statements::GoTo>, <CheckStack>
;; Also: GOSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GoSub = $A883

.endscope

.scope Statements continued
.scope GoSub

;; <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here.
;; Also: RUNC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Transfer = $A897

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
GoTo = $A8A0

.endscope

.scope Statements continued
.scope GoTo

;; A/X = <ProgramStart>.
;; Also: LUK4IT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFromStart = $A8BC

;; <FindLine::FromAddress>.
;; Also: LUKALL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Search = $A8C0

;; Not found: `UNDEF'D STATEMENT`.
;; Also: QFOUND (M6502)
CheckFound = $A8C3

;; Returns; RETURN with trailing text returns through it.
;; Also: GORTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A8D1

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
Return = $A8D2

.endscope

.scope Statements continued
.scope Return

;; Reports `UNDEF'D STATEMENT` through <ReportError> (RETURN's error skips its load); <Statements::GoTo> enters
;; here.
;; Also: USERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UndefinedStatement = $A8E3

;; Jumps to <SyntaxError>; <Statements::On> enters here.
;; Also: SNERR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $A8E8

;; Pops the frame into <CurrentLine> and <TextPointer> (POP: to AppleSoft's POP finish), falls into
;; <Statements::Data> to skip the rest.
;; Also: RETU1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreCaller = $A8EB

.endscope
.endscope

.scope Statements continued

;; Skips DATA fields up to an unquoted colon or end of line.
;; See: <FindStatementEnd>, <Statements::Read>
;; Also: DATA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Data = $A8F8

.endscope


;; Advances <TextPointer> by Y, to the terminator found by <FindStatementEnd> or <FindLineEnd>.
;; In: Y = offset of the terminator
;; Entry:
;;   Done = returns; <FindLineEnd>'s terminator branches return through it
;; Also: ADDON (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdvanceTextPointer = $A8FB

.scope AdvanceTextPointer

;; Returns; <FindLineEnd>'s terminator branches return through it.
;; Also: REMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A905

.endscope


;; Scans from <TextPointer> to an unquoted colon or a zero byte.
;; Out: Y = terminator offset, A = the terminator, zero = set
;; See: <Statements::Data>, <AssignVariableList::SearchData>, <FindLineEnd>
;; Also: DATAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindStatementEnd = $A906

;; Scans from <TextPointer> to the end-of-line zero.
;; Out: Y = terminator offset, A = 0, zero = set
;; Also: REMN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLineEnd = $A909

.scope FindLineEnd

;; Exchanges <Delimiter> and <EndDelimiter> (on entry and at each quote).
;; Also: EXCHQT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapDelimiters = $A911

;; Zero or <EndDelimiter> ends; a quote swaps.
;; Also: REMER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $A919

.endscope

.scope Statements continued

;; Evaluates the condition; false skips the line, true executes the THEN statement or jumps to a line.
;; See: <Statements::Rem>, <Statements::GoTo>, <DispatchStatement>
;; Also: IF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
If = $A928

.endscope

.scope Statements continued
.scope If

;; <FacExponent> nonzero: true.
;; Also: OKGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $A937

.endscope
.endscope

.scope Statements continued

;; Skips the rest of the line.
;; Also: REM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Rem = $A93B

;; A digit after `THEN` goes to its line through <Statements::GoTo>; anything else, `GOTO` included, runs as a
;; statement through <DispatchStatement>.
;; Also: DOCOND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IfTrue = $A940

.endscope

.scope Statements continued
.scope IfTrue

;; Jumps to <DispatchStatement>.
;; Also: DOCO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToExecuteStatement = $A948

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
On = $A94B

.endscope

.scope Statements continued
.scope On

;; Requires `TOKEN_GOTO` in A, else a syntax error. <ReadLineNumber> branches here for a line number that is too
;; large, with its high byte in A, so a high byte equal to the token continues into the loop below.
;; Also: SNERR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireGoto = $A953

;; Decrements the selector; zero: dispatches the GOTO/GOSUB.
;; Also: ONGLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextEntry = $A957

;; Reads a line number; a comma continues.
;; Also: ONGLP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipEntry = $A95F

;; Returns; <ReadLineNumber> exits through it at a non-digit.
;; Also: ONGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $A96A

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
ReadLineNumber = $A96B

.scope ReadLineNumber

;; A non-digit exits through <Statements::On::Done>; otherwise multiplies by 10 and adds the digit.
;; Also: MORLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDigit = $A971

;; <GetNextCharacter> and loop.
;; Also: NXTLGC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $A99F

.endscope

.scope Statements continued

;; Evaluates an expression and assigns it to a numeric or string variable.
;; See: <FindVariable>, <StoreNumber>, <AssignString>
;; Also: LET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Let = $A9A5

.endscope

.scope Statements continued
.scope Let

;; Numeric result: pulls the saved <IntegerType> into A and falls into <StoreNumber>.
;; Also: COPNUM (M6502)
Number = $A9C1

.endscope
.endscope


;; Stores numeric <Fac> in the variable at <AssignedVariable>, choosing integer or floating-point storage.
;; The integer is rounded and stored high byte first; a float is packed.
;; In: A = negative for an integer variable (as <IntegerType>), Fac = the value
;; Also: QINTGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreNumber = $A9C2

.scope StoreNumber

;; Jumps to <Float::StoreFacInVariable>, which packs <Fac> into the variable.
;; Also: COPFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPackFac = $A9D6

.endscope

.scope Statements continued

;; LET's string path: drops the saved flag and falls into <AssignString>.
;; Also: COPSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LetString = $A9D9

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
AssignClockString = $A9DA

;; Assigns the string result of `LET`, `INPUT` or `READ` to the variable at <AssignedVariable>.
;;
;; The time-string implementation, when present, precedes <StoreString>.
;; Also: INPCOM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignString = $A9DA

.scope AssignClockString

;; Adds the next two digits to <Fac>, as (<Fac> + first) * 10 + second, and multiplies it by 6 unless it is
;; zero. With the last multiplication by 10, the clock gets HH * 216000 + MM * 3600 + SS * 60, the time in
;; sixtieths of a second.
;; Also: TIMELP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPair = $A9ED

;; Counts to six digits; then multiplies the whole value by 10 more, converts <Fac> to an integer and stores the
;; clock.
;; Also: NOML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipScale = $AA07

;; Adds the digit at <Pointer1>+Y to <Fac>: any byte from `0` up, counted from `0`
;; (see <AssignClockString>).
;; In: Pointer1 = the string's characters, Y = the digit's offset
;; Errors: ILLEGAL QUANTITY if the character is below `0` and not a space
;; Entry:
;;   ToIllegalQuantity = jumps to <IllegalQuantityError>; the length check branches here where `longLengthError`
;;     is 0
;; Also: TIMNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddClockDigit = $AA1D

.endscope

.scope AssignClockString continued
.scope AddClockDigit

;; Jumps to <IllegalQuantityError>.
;; Also: FCERR2 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $AA24

;; A digit, or any byte above it: subtracts the character `0` (the operand is one less, since the carry is
;; clear) and adds the value with <Float::AddSignedByte>.
;; Also: GOTNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $AA27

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
StoreString = $AA2C

.scope StoreString

;; String is in string space: copies it only if its descriptor lies at or above <VariablesStart> (a variable's).
;; Also: QVARIA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDescriptor = $AA3D

;; Uses the source descriptor as it is and jumps to <StoreDescriptor>.
;; Also: DNTCPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepCharacters = $AA4B

;; Allocates the length, copies the characters with <Strings::CopyString> and stores <NewDescriptor>.
;; Also: COPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacters = $AA52

.endscope

.scope Commodore continued

;; Inherit: <::StoreDescriptor>
;; Also: COPYC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDescriptor = $AA68

.endscope


;; Releases the descriptor addressed by Y:A if it is the latest temporary and copies it to <AssignedVariable>:
;; the classic collector's copy (BASIC 4's is its own, in its vendor's file).
;; In: A = descriptor address (low byte), Y = its high byte, AssignedVariable = the destination variable
;; Also: COPYZC (M6502)
StoreDescriptor = $AA68

.scope Statements continued

;; `PRINT#`: prints to a logical channel through <Statements::Cmd>, then restores the default channels.
;; Also: PRINTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNumber = $AA80

;; `CMD`: selects an output channel and prints any following items; the channel stays selected. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectOutput`, which reports the kernal's error.
;; Out: CurrentChannel = the selected logical channel
;; See: <KernalSelectOutput>
;; Also: CMD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cmd = $AA86

.endscope

.scope Statements continued
.scope Cmd

;; Selects the channel for output, records it in <CurrentChannel> and enters PRINT, which reads A as the
;; character after the channel's comma. The VIC-20's and the 64's <KernalSelectOutput> leaves A changed, so
;; where `CheckedSelectOutput` calls it directly (the VIC-20, and the 64 with its kernal chip 901227-01) PRINT
;; starts from another A; the 64's later chips call it through a patch that keeps A (<PRINT_CHANNEL_PATCH>).
;; Also: SAVEIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SelectChannel = $AA90

.endscope
.endscope

.scope Statements continued

;; Prints a string expression and continues the PRINT statement.
;; In: FacMantissa3 = string descriptor address low byte, FacMantissa4 = its high byte
;; Also: STRDON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintStringItem = $AA9A

;; Continues PRINT at the current character.
;; Also: NEWCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNextItem = $AA9D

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
Print = $AAA0

.endscope

.scope Statements continued
.scope Print

;; Continues PRINT without adding a newline if the statement ends.
;; In: A = current character, zero = set at the end of the statement
;; Also: PRINTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Item = $AAA2

;; Prints a converted number and a trailing space, then continues PRINT.
;; Also: LINCHK (M6502)
NumberItem = $AAC2

.endscope
.endscope


;; Terminates an input line, and prints a newline only for terminal input.
;; In: X = number of input bytes
;; Out: X = the low byte of the address before <InputBuffer>, Y = its high byte
;; Also: FININL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishInputLine = $AACA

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
PrintNewline = $AAD7

.scope PrintNewline

;; Sends the carriage return.
;; Also: GOCR (M6502)
SendReturn = $AAD7

;; Finishes the newline after a string's return or the newline itself.
;; Also: CRFIN (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
Finish = $AAE5

;; Returns.
;; Also: PRTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $AAE7

.endscope


;; PRINT's comma: prints spaces to the next <ZONE_WIDTH> zone from <TerminalPosition>, or with
;; <CURSOR_COLUMN_FROM_PLOT> (the VIC-20 and the 64) from the cursor's column, which it reads through `KernalPlot`.
;; Also: COMPRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintComma = $AAE8

.scope PrintComma

;; Starts the zone's modulus; nothing branches here, and the label is kept for its old name.
;; Also: MORCOM (M6502)
Modulus = $AAED

;; Subtracts <ZONE_WIDTH> until the column goes negative, then negates it to the spaces needed.
;; Also: MORCO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractZone = $AAEE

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
PrintTabOrSpace = $AAF8

;; Prints A spaces, then continues PRINT; <PrintComma> branches here and <PrintTabOrSpace> falls into it.
;; Entry:
;;   CountInX = prints X spaces (zero prints none); <PrintTabOrSpace>'s `SPC` enters here
;;   ContinuePrint = reads the next character and continues PRINT at <Statements::Print::Item> without
;;     a newline; the shared PRINT and <PrintTabOrSpace> branch here
;; Also: ASPAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintSpaces = $AB0E

.scope PrintSpaces

;; Prints X spaces; zero prints none.
;; Also: XSPAC (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CountInX = $AB0F

;; Counts down; zero goes on to `ContinuePrint`.
;; Also: XSPAC2 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
Next = $AB10

;; Reads the next character and continues PRINT without a newline.
;; Also: NOTABR (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
ContinuePrint = $AB13

;; Prints one space and loops.
;; Also: XSPAC1 (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
One = $AB19

.endscope


;; Prints text up to a quotation mark or zero.
;; In: A = low string address, Y = high string address
;; See: <Strings::FromText>, <PrintString>
;; Also: STROUT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintText = $AB1E

;; Prints the string whose descriptor is addressed by <FacMantissa3>, releasing the temporary if applicable.
;;
;; Each carriage return it prints is followed by the vendor's <PrintNewline::Finish>. It ends at
;; <PrintNewline::Return>, Print's return.
;; In: FacMantissa3 = string descriptor address (low byte), FacMantissa4 = its high byte
;; See: <Strings::ReleaseFac>, <PrintCharacter>
;; Also: STRPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintString = $AB21

.scope PrintString

;; Prints the next character until the count runs out.
;; Also: STRPR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $AB28

.endscope


;; Advances one space on the selected output channel: loads a space for a file, or <CURSOR_RIGHT> for the screen,
;; and skips <PrintQuestionMark>'s load, into <PrintCharacter>. Where `alwaysSkip` is 1 (BASIC 1), every channel
;; gets <CURSOR_RIGHT>.
;; Also: OUTSPC (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
PrintSpace = $AB3B

.scope PrintSpace

;; Loads the cursor-right code.
;; Also: CRTSKP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CursorRight = $AB42

.endscope


;; Prints a question mark.
;; Also: OUTQST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintQuestionMark = $AB45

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
PrintCharacter = $AB47

.scope PrintCharacter

;; Sends the character through <KernalCharacterOut>, or `CheckedCharacterOut`; nothing branches here, and the
;; label is kept for its old name.
;; Also: OUTLOC (M6502)
Send = $AB47

;; Sets zero from A and returns; where output can be suppressed, suppressed output branches here.
;; Also: OUTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetFlags = $AB4A

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: GETRTS (M6502)
Return = $AB4C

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
HandleBadInput = $AB4D

.scope HandleBadInput

;; READ: takes <DataLine> as the error's line.
;; Also: GETDTL (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
UseDataLine = $AB57

;; Stores the error's line in <CurrentLine>.
;; Also: STCURL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLine = $AB5B

;; Jumps on to <SyntaxError>.
;; Also: SNERR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $AB5F

;; INPUT: from a channel reports `FILE DATA` (`BAD DATA` in BASIC 1); from the keyboard retries.
;; Also: TRMNO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckChannel = $AB62

.endscope


;; Prints the retry message and restores <TextPointer> from <StoppedText>.
;; Also: DOAGIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryInput = $AB6B

.scope Statements continued

;; `GET`: reads characters into the variable list, from a numbered input channel when `#` follows. With
;; <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Errors: ILLEGAL DIRECT when used in direct mode
;; Also: GET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Get = $AB7B

.endscope

.scope Statements continued
.scope Get

;; Sets up an empty buffer, reads through the shared input code in GET mode, then releases a selected channel.
;; Also: GETTTY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCharacters = $AB92

.endscope
.endscope

.scope Statements continued

;; `INPUT#`: selects the input channel, runs INPUT from its direct-mode check, then falls into <RestoreChannels>.
;; With <STANDARD_KERNAL> (the VIC-20 and the 64), it records the channel first and selects it through
;; `CheckedSelectInput`.
;; Also: INPUTN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InputNumber = $ABA5

.endscope


;; Restores the default channels after channel input or output, and clears <CurrentChannel>.
;; Entry:
;;   Release = restores the default channels and clears <CurrentChannel>; <Statements::Get> branches here after
;;     reading a channel
;; Also: IODONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreChannels = $ABB5

.scope RestoreChannels

;; Restores the default channels and clears <CurrentChannel>.
;; Also: IORELE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Release = $ABB7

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
Input = $ABBF

.endscope

.scope Statements continued
.scope Input

;; Rejects direct mode and puts a comma before the buffer.
;; Also: NOTQTI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDirect = $ABCE

;; Reads a line and checks the channel's status: a file error releases the channel and skips the statement.
;; Also: GETAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadLine = $ABD6

;; A nonempty line goes to the shared value parser; an empty one retries a channel, and from the terminal stops
;; the program or, where the build passes `blankSkips` (the VIC-20 and the 64), skips the rest of the statement.
;; Also: BUFFUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEmpty = $ABEA

.endscope
.endscope


;; Reads an input line, printing `? ` first only when the keyboard is selected.
;; Also: QINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PromptAndInputLine = $ABF9

.scope PromptAndInputLine

;; Jumps on to <InputLine>.
;; Also: GINLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToInputLine = $AC03

.endscope

.scope Statements continued

;; Reads values for a variable list from `DATA`, starting at the saved <DataPointer>.
;; In: decimal = clear
;; See: <AssignVariableList>, <AssignVariableList::SearchData>, <Statements::Restore>
;; Also: READ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Read = $AC06

.endscope


;; Starts an `INPUT` variable list with X/Y pointing to its input buffer.
;;
;; It sets A to `INPUT_MODE_INPUT`: with `LDA` where the buffer is outside page zero, or from Y where it is in page
;; zero.
;; In: X = cursor low byte, Y = cursor high byte (zero for a page-zero buffer)
;; Also: INPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignInputList = $AC0D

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
AssignVariableList = $AC0F

.scope AssignVariableList

;; Resolves the next variable, then switches from the variable list to the saved input cursor.
;; Also: INLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextVariable = $AC15

;; Continues `READ` at the next `DATA` statement or obtains another `INPUT` line.
;; Also: QDATA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEmpty = $AC41

;; Reads a line with <PromptAndInputLine>.
;; Also: GETNTH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAnotherLine = $AC4A

;; Sets <TextPointer> to X/Y.
;; Also: DATBK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetCursor = $AC4D

;; Starts conversion of the next string or numeric value at the input cursor.
;; Also: DATBK1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $AC51

;; Sets quote delimiters, or colon and comma delimiters for an unquoted string.
;; Also: SETQUT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDelimiters = $AC65

;; Uses the current text position as the start of an unquoted or single-character `GET` string.
;; In: A = ending delimiter, TextPointer = first character
;; Also: RESETC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringAtCursor = $AC71

;; Builds and assigns a string from the input cursor.
;;
;; Carry set skips an opening quote; carry clear starts at the current character. <Strings::FromTextUntil> makes
;; the descriptor, <SetTextPointer> advances the input cursor, and <AssignString> assigns the result.
;; In: A = ending delimiter, TextPointer = text position, carry = set to skip a quote, decimal = clear
;; Also: NOWGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MakeString = $AC72

;; Text address in A/Y: makes and assigns the string.
;; Also: NOWGE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $AC7D

;; Converts and assigns a numeric value, including integer variables.
;; Also: NUMINS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertNumber = $AC89

;; Validates the input terminator and restores the variable-list cursor.
;;
;; A zero or colon is accepted by <GetCurrentCharacter>'s zero flag; a comma is also accepted. Otherwise the
;; platform's malformed-input handler decides whether to retry or report an error.
;; Also: STRDN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckTerminator = $AC91

;; Saves the input cursor, returns to the variable list and continues after a comma.
;; Also: TRMOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminatorOk = $AC9D

;; Searches forward for a `DATA` statement, remembering each new line number in <DataLine>.
;;
;; <FindStatementEnd> skips statements, including quoted colons. A zero high byte in the next line link reports
;; OUT OF DATA.
;; See: <AssignVariableList::NextValue>
;; Also: DATLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchData = $ACB8

;; Reads the statement's first token and loops until it is `DATA`.
;; Also: NOWLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatement = $ACD1

;; Saves `READ`'s cursor or warns about extra terminal `INPUT` characters.
;;
;; Channel input suppresses the warning. A zero at the input cursor needs no warning.
;; Also: VAREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListDone = $ACDF

;; Prints EXTRA IGNORED when input remains, except on a PET's input channel.
;; Also: VARY0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckExtra = $ACEA

;; Returns.
;; Also: INPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $ACFB

.endscope


;; Zero-terminated warning for extra terminal `INPUT` values.
;; Also: EXIGNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtraIgnoredMessage = $ACFC

;; Zero-terminated prompt for retrying malformed terminal `INPUT`.
;; Also: TRYAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryMessage = $AD0C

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
Next = $AD1E

.endscope

.scope Statements continued
.scope Next

;; NEXT names a variable: <FindVariable>; the comma path jsr's here for the next variable.
;; Also: GETFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithVariable = $AD24

;; <AssignedVariable> = A/Y (Y = 0: any), <FindForFrame>; no frame: NEXT WITHOUT FOR.
;; Also: STXFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFrame = $AD27

;; With zero set, relays to <RequireType::ToError>, as for NEXT WITHOUT FOR (offset 0) and for `READ`'s input
;; path (<AssignVariableList>), which branches here with `beq`; with zero clear, falls into <AddStep>. Where the
;; build passes `jumpToError` (the VIC-20 and the 64), only those paths come here, and it jumps to
;; <ReportError>.
;; Also: ERRGO5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $AD32

;; Sets the stack to the frame, adds `ForFrame::STEP` to the variable, stores, compares with `ForFrame::LIMIT`
;; signed by STEP_SIGN.
;; Also: HAVFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddStep = $AD35

;; Jumps to the continuation.
;; Also: NEWSGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNextStatement = $AD75

;; Removes the frame (adds `FOR_FRAME_SIZE`); a comma continues with the next variable.
;; Also: LOOPDN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndLoop = $AD78

.endscope
.endscope


;; Evaluates an expression and requires its result to be numeric.
;; In: TextPointer = first character of the expression
;; Out: Fac = numeric result, TextPointer = terminating character
;; Errors: TYPE MISMATCH for a string
;; Also: FRMNUM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateNumber = $AD8A

;; Requires the current expression result to be numeric.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a string
;; Also: CHKNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireNumber = $AD8D

;; Requires the current expression result to be a string.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a number
;; Also: CHKSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireString = $AD8F

;; Checks the result type selected by carry without changing <ValueType>.
;; In: carry = set for string or clear for numeric, ValueType = result type
;; Out: carry = selected type on success
;; Errors: TYPE MISMATCH if the types differ
;; Entry:
;;   ToError = jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its
;;     `jumpToError` (the VIC-20 and the 64)
;; Also: CHKVAL (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireType = $AD90

.scope RequireType

;; Returns.
;; Also: CHKOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $AD96

;; A string result: succeeds only with carry set.
;; Also: DOCSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsString = $AD97

;; Reports `TYPE MISMATCH`: loads its error offset into X and jumps on to the error handler.
;; Also: CHKERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mismatch = $AD99

;; Jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its `jumpToError`
;; (the VIC-20 and the 64).
;; Also: ERRGO4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $AD9B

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
EvaluateExpression = $AD9E

.scope EvaluateExpression

;; Decrements <TextPointer>'s low byte so the first operand's character is reread; starts with precedence 0.
;; Also: FRMEV1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BackUpLow = $ADA4

;; Pushes the precedence and mask, checks stack room and evaluates the next operand.
;; Also: LPOPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperand = $ADA9

;; Rereads the character after an operand; <Strings::Concatenate> jumps back here.
;; Also: TSTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperator = $ADB8

;; Accumulates the less-than, equal and greater-than signs into <OperatorMask>; a repeated one is a syntax
;; error.
;; Also: LOPREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextRelation = $ADBB

;; No more relations: finishes a relation, ends without an operator, or picks the arithmetic operator (`+` on
;; strings jumps to <Strings::Concatenate>).
;; Also: ENDREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndRelations = $ADD7

;; Compares the pending precedence with the new operator's in <OperatorTable>.
;; Also: QPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComparePrecedence = $ADF0

;; The new operator binds tighter: keeps the pending precedence on the stack.
;; Also: DOPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DeferOperator = $ADF9

;; Pushes the operation at Y and evaluates its operand; <ApplyPrefixOperator> jumps here for unary minus and
;; NOT.
;; Also: NEGPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Prefix = $ADFA

;; Combines the relation mask with the operand type and backs up <TextPointer>.
;; Also: FINREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishRelation = $AE07

;; Decrements <TextPointer>'s low byte and selects the relational operator's table entry.
;; Also: FINRE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationBackUpLow = $AE11

;; After an operation's handler returns: compares precedence with the operator at <OperatorPointer>.
;; Also: QPREC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAfterPrefix = $AE19

;; Pushes the operator's dispatch address and <Fac> with its precedence, then evaluates the next operand.
;; Also: DOPRE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperation = $AE20

;; Jumps to <SyntaxError>.
;; Also: SNERR5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $AE30

;; Saves the current <Fac> and operator precedence for a pending operation.
;; Also: PUSHF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperand = $AE33

;; Saves the sign in A and rounded <Fac> on the stack, then returns through <Pointer1>.
;;
;; Where `carryReturn` is 0 (AppleSoft, BASIC 1 and 2), only the return address's low byte is incremented, so a
;; call whose return address ends in $FF returns a page early; where it is 1 (BASIC 4), the increment carries.
;; Also: PUSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushSignedFac = $AE38

;; Saves the rounded <Fac> on the stack without pushing its sign, then jumps through <Pointer1>.
;;
;; `FOR` sets <Pointer1> to its continuation before entering here; <PushSignedFac> takes it from the return
;; address.
;; Also: FORPSH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushFac = $AE43

;; End of the expression: sets Y to $FF and pulls the pending precedence.
;; Also: QOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoOperator = $AE58

;; Precedence 0 means no pending operation: returns the result.
;; Also: QOPGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDone = $AE5B

;; A relation's precedence skips the numeric check, so strings compare; others require a number.
;; Also: QCHNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckOperands = $AE5D

;; Saves Y in <OperatorPointer>.
;; Also: UNPSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveOperator = $AE64

;; Pulls the mask into <RelationMask> and the stacked operand into the argument register, setting <ResultSign>.
;; Also: PULSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopOperand = $AE66

;; Loads <FacExponent> (sets the flags) before the RTS that dispatches to the operator or returns.
;; Also: QOPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $AE80

;; Returns into the operator routine whose address was pushed, or to the caller.
;; Also: UNPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $AE82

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
EvaluateOperand = $AE83

.scope Commodore continued

;; Inherit: <EvaluateOperand::Default>
;; Also: NEVAL (BV20, BC64)
EvaluateOperandDefault = $AE86

.endscope

.scope EvaluateOperand

;; The ROM's operand evaluation, where the RAM vector points unless a program changes it.
Default = $AE86

;; Reads the next character; a unary plus comes back here.
;; Also: EVAL0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $AE8A

;; Jumps to <Float::ReadNumber> for a digit or decimal point.
;; Also: EVAL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToParseNumber = $AE8F

;; Not a digit: a letter goes to the vendor's variable operand, <EvaluateVariable>, and where `piToken` is 1 the
;; `PI` token loads pi.
;; Also: EVAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotDigit = $AE92

;; Five-byte floating-point approximation of pi used by the PI token.
;; Also: PIVAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pi = $AEA8

;; Checks for a decimal point, the minus and plus tokens and a quote.
;; Also: QDOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $AEAD

.endscope


;; Builds a descriptor for the quoted literal at <TextPointer> and advances past it.
;; In: TextPointer = the opening quote, carry = set (as the comparison that found the quote leaves it), so that
;;   adding it skips the quote
;; Also: STRTXT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadQuotedString = $AEBD

.scope ReadQuotedString

;; Text address in A/Y (carry from the quote added): makes the string and sets <TextPointer>.
;; Also: STRTX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $AEC6

.endscope


;; An operand starting with a token: `NOT` goes to <ApplyPrefixOperator> with its table entry, others to
;; <EvaluateFunctionOperand>.
;; In: A = the token
;; Also: EVAL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateTokenOperand = $AECC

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
Not = $AED4

.endscope


;; An operand starting with a token other than `NOT`: `FN` goes to <Functions::Fn>, a function token to
;; `functionEntry`, and any other token to <EvaluateParenthesized>, which requires a parenthesis.
;; In: A = the token
;; Also: EVAL4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateFunctionOperand = $AEE3

;; Requires an opening parenthesis, evaluates an expression, and requires the closing parenthesis.
;; Out: Fac = the value, ValueType = its type, A = the character after the parenthesis
;; Errors: SYNTAX for a missing parenthesis, and those of <EvaluateExpression>
;; Also: PARCHK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateParenthesized = $AEF1

;; Requires and consumes a closing parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `)`
;; Also: CHKCLS (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCloseParenthesis = $AEF7

;; Requires and consumes an opening parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `(`
;; Also: CHKOPN (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckOpenParenthesis = $AEFA

;; Requires and consumes a comma.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not a comma
;; Also: CHKCOM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckComma = $AEFD

;; Requires the character in A at <TextPointer>, then advances to the next character.
;; In: A = the character required
;; Out: A = the next character, as <GetNextCharacter> returns it, with its carry and zero
;; Errors: SYNTAX if the character does not match
;; Also: SYNCHR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCharacter = $AEFF

.scope CheckCharacter

;; Jumps to <GetNextCharacter> after a match.
;; Also: CHRGO5 (M6502)
ToGetNextCharacter = $AF05

.endscope


;; Reports a syntax error.
;; Errors: SYNTAX
;; Also: SNERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
SyntaxError = $AF08

;; Selects the unary-minus entry of <OperatorTable> and falls into <ApplyPrefixOperator>.
;; Also: DOMIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMinus = $AF0D

;; Drops <EvaluateOperand>'s return address and jumps to <EvaluateExpression::Prefix> with Y = the operator's table
;; offset.
;; Also: GONPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyPrefixOperator = $AF0F

;; Tells whether the variable's value is in BASIC's ROM, as a reserved variable's and an undefined simple
;; variable's are: from <ROM_ORIGIN> up to <CharacterReaderTemplate>. An array element's is in RAM, so `TI(1)` and
;; `ST(1)` are ordinary.
;; In: FacMantissa3 = the value's address (low byte), FacMantissa4 = its high byte
;; Out: carry = set for an address in that range
;; Keeps: X, Y
;; Also: TSTROM (BV20, BC64)
IsRomVariable = $AF14

.scope IsRomVariable

;; Returns.
;; Also: TSTR10 (BV20, BC64)
Return = $AF27

.endscope


;; Looks up the variable operand with <FindVariable> and falls into <LoadVariableValue>.
;; Also: ISVAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateVariable = $AF28

;; Makes `TI$` a string, and otherwise leaves a string variable's descriptor address in <FacMantissa3> and
;; <FacMantissa4>; loads `TI` and `ST` as numbers, and a numeric variable's value, into <Fac>.
;; In: A = the value's address (low byte), Y = its high byte, VariableName = the variable's name, ValueType = its
;;   type, IntegerType = negative for an integer variable
;; Out: Fac = the numeric value; for a string, FacMantissa3 = its descriptor's address (low byte), FacMantissa4 =
;;   its high byte
;; Also: ISVRET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadVariableValue = $AF2B

.scope LoadVariableValue

;; Returns with a string's descriptor address in <FacMantissa3> and <FacMantissa4>.
;; Also: STRRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $AF5C

;; Loads an integer variable through <FacMantissa3> and converts it to floating point.
;; For a real variable it returns nothing: the code after it, in the vendor's file, loads the value.
;; In: IntegerType = negative for an integer variable, FacMantissa3 = the value's address (low byte),
;;   FacMantissa4 = its high byte
;; Out: Fac = numeric value for an integer variable
;; Also: GOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadNumericVariable = $AF5D

.endscope

.scope LoadVariableValue continued
.scope LoadNumericVariable

;; A real variable: goes on into the vendor's code that loads it.
;; Also: GOOOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotInteger = $AF6E

.endscope
.endscope

.scope LoadVariableValue continued

;; Reads the jiffy clock through <KernalReadClock> into <Fac>'s low three mantissa bytes, with zero above them.
;; Out: Y = 0
;; Also: GETTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadClock = $AF84

;; `ST` returns <KernalReadStatus>'s status as a number.
;; Also: QSTATV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MatchStatus = $AF92

;; Moves the real variable into <Fac>.
;; Also: GOMOVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFloat = $AFA0

.endscope


;; Parses a built-in function's arguments and dispatches through <FunctionTable>.
;;
;; The string slicing functions take a string and a byte argument; their descriptors and arguments are
;; stacked for the callee. Ordinary functions take one parenthesized expression.
;; Also: ISFUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CallFunction = $AFA7

.scope CallFunction

;; Ordinary function: evaluates the parenthesized argument.
;; Also: OKNORM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OneArgument = $AFD1

;; Stores the routine's address from <FunctionTable> in <FunctionJump>, calls it, then requires a numeric
;; result.
;; Also: FINGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dispatch = $AFD6

.endscope

.scope Operators continued

;; Computes OR on the numeric argument and <Fac>.
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
;; Also: OROP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Or = $AFE6

.endscope

.scope Commodore continued

;; Inherit: <Operators::And>
;; Also: ANDOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AndOperator = $AFE9

.endscope

.scope Operators continued

;; Computes signed 16-bit AND on the numeric argument and <Fac>.
;;
;; Its old name names a different routine in each vendor's builds, so each vendor's historical names file gives
;; it (Basic.md E4).
;; Out: Fac = numeric result
;; Errors: ILLEGAL QUANTITY if an operand is outside -32768 to 32767
And = $AFE9

.endscope


;; Compares numeric or string operands and applies the relation mask.
;; In: carry = set for an argument string or clear for a number, ValueType = accumulator type,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Errors: TYPE MISMATCH if the operand types differ
;; See: <ApplyRelation::CompareStrings>, <Float::Compare>
;; Also: DOREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyRelation = $B016

.scope ApplyRelation

;; Compares bytes up to the shorter string's length, then compares lengths if needed.
;; In: ArgMantissa3 = the low byte of the argument's descriptor address, ArgMantissa4 = its high byte,
;;   FacMantissa3 = the low byte of the accumulator's descriptor address, FacMantissa4 = its high byte,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Also: STRCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareStrings = $B02E

;; Stores the length order (0, 1, $FF) for equal prefixes.
;; Also: STASGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLengthOrder = $B056

;; Counts down the shorter length; at its end uses the length order.
;; Also: NXTCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $B05B

;; Turns the order in X into the carry form <ApplyRelation::ApplyMask> expects.
;; Also: QCOMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberResult = $B061

;; Compares one byte of each string.
;; Also: GETCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareByte = $B066

;; Maps the order to a relation bit and masks it with <RelationMask>.
;; Also: DOCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMask = $B072

;; Jumps on to <Float::ConvertSignedByte> with the result.
;; Also: GOFLOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToConvertSignedByte = $B07B

.endscope

.scope Statements continued

;; Consumes the comma between arrays in a `DIM` statement, then dimensions the next array.
;; Errors: SYNTAX if no comma follows
;; Also: DIM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DimNextArray = $B07E

;; Dimensions each array in a comma-separated `DIM` statement.
;;
;; The nonzero character in X becomes <Dimensioning>, which tells the variable search to create arrays with the
;; supplied bounds and to reject an array that already exists.
;; In: A = the first character of the array's name
;; Also: DIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dim = $B081

.endscope

.scope Statements continued
.scope Dim

;; Calls <FindVariable::WithDimensionFlag>, which creates the array.
;; Also: DIM1 (M6502)
DefineArray = $B082

;; Rereads the current character; a non-terminator goes back to <Statements::DimNextArray>.
;; Also: DIMCON (M6502)
CheckMore = $B085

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
FindVariable = $B08B

.scope FindVariable

;; Starts with A = first character and X = dimension flag.
;; Also: PTRGT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithDimensionFlag = $B090

;; Starts with A = first character, retaining the current dimension flag.
;; Also: PTRGT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepDimensionFlag = $B092

;; Jumps to <SyntaxError> for a bad first character or a forbidden `%`.
;; Also: INTERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $B09C

;; Clears <ValueType> and <IntegerType> and reads the second character.
;; Also: PTRGT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValidFirst = $B09F

;; Keeps a letter or digit as the second name character.
;; Also: ISSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondCharacter = $B0AF

;; Consumes further letters and digits.
;; Also: EATEM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipRest = $B0B0

;; `$` makes a string: sets <ValueType> and the second byte's bit 7.
;; Also: NOSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSuffix = $B0BA

;; `%` makes an integer (a syntax error where subscripts are not allowed) and sets both bytes' bit 7.
;; Also: NOTSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckInteger = $B0C4

;; Sets bit 7 of the second name byte and consumes the suffix.
;; Also: TURNON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MarkSecond = $B0D4

;; Stores the second byte and compares the next character, ORed with <SubscriptMode>, with `(`.
;; Also: STRNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSubscript = $B0DB

;; Stores the entry pointer's high byte (start, and on a page crossing).
;; Also: STXFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEntryHigh = $B0EF

;; Stores the low byte; at <ArraysStart> the name is not found.
;; Also: LOPFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $B0F1

;; Compares both name bytes with <VariableName>.
;; Also: LOPFN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $B0FB

;; Steps past an entry and loops.
;;
;; Only a table that wrapped past $FFFF would fall out of the routine, into the code after it.
;; Also: NOTIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $B109

.endscope


;; Tests whether A holds an uppercase letter, $41 through $5A.
;;
;; The two subtractions take $5B and then $A5 from the character, $100 in all, so A comes back unchanged.
;; In: A = character, decimal = clear
;; Out: carry = set for A through Z, clear otherwise
;; Keeps: A, X, Y
;; Also: ISLETC (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsLetter = $B113

.scope IsLetter

;; Returns; a character below `A` branches here.
;; Also: ISLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B11C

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
NotFound = $B11D

;; Returns the address of the shared zero without allocating a variable.
;;
;; BASIC 1 and AppleSoft place two zero bytes here. BASIC 2 and 4 use bytes within <Float::Half> instead.
;; Out: A = low address, Y = high address
;; Also: LDZR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnZero = $B123

;; Rejects the names the PET reserves, and returns the zero for `TI$`; other names fall into <Create>.
;;
;; Where `clockNames` is 1 (the PET), `TI` is rejected with a syntax error and `TI$` gets the zero; where
;; `statusName` is 1 (the PET), `ST`; where `diskNames` is 1 (BASIC 4), `DS` and `DS$`. In AppleSoft it is empty.
;; In: VariableName = encoded name, Y = 0
;; Errors: SYNTAX for a reserved name
;; Also: NOTEVL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckReservedName = $B128

.endscope

.scope Variables continued
.scope CheckReservedName

;; Jumps to <SyntaxError> for a reserved name.
;; Also: GOBADV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $B138

;; Checks for `ST`.
;; Also: QSTAVR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatus = $B13B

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
Create = $B143

.endscope

.scope Variables continued
.scope Create

;; Stores the arrays' new end and moves them.
;; Also: NOTEVE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetNewEnd = $B159

.endscope
.endscope

.scope Variables continued

;; Returns the value address two bytes after the scalar entry at <SourceStart>.
;; In: SourceStart = scalar entry address, decimal = clear
;; Out: A = low value address, Y = high value address, VariablePointer = value address
;; Also: FINPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueAddress = $B185

.endscope

.scope Variables continued
.scope ValueAddress

;; Stores <VariablePointer> and returns.
;; Also: FINNOW (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $B18F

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
ElementsStart = $B194

.endscope

.scope Variables continued
.scope ElementsStart

;; Stores <ArrayPointer> and returns.
;; Also: JSRGM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $B1A0

.endscope
.endscope


;; The packed -32768 that <FacToInteger> compares with <Fac>: a four-byte prefix, or all five bytes where the build
;; passes `fifthByte` (the VIC-20 and the 64).
;;
;; <Float::Compare> reads five bytes: without `fifthByte` the fifth is the $20 JSR opcode at <EvaluateSubscript>, not a
;; zero byte; `fifthByte` gives it a zero of its own.
;; Also: N32768 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinimumInteger = $B1A5

.scope Commodore continued

;; Inherit: <::FacToSignedWord>
;; Also: FLPINT (BV20, BC64)
FloatToInteger = $B1AA

.endscope


;; Converts <Fac> to a signed integer and returns it in A and Y, high byte first: the routine
;; <FloatToIntegerVector> points at, for machine code to call.
;; Out: A = the integer's high byte, Y = its low byte
;; Errors: ILLEGAL QUANTITY outside -32768 to 32767
;; See: <FacToInteger>
FacToSignedWord = $B1AA

;; Evaluates the next subscript and converts it to a nonnegative integer.
;;
;; <GetNextCharacter> advances to the expression before the selected evaluator is called.
;; In: TextPointer = character immediately before the expression
;; Out: ArrayIndex = integer subscript, high byte first in <FacMantissa3>/<FacMantissa4>
;; Errors: TYPE MISMATCH if the selected evaluator or <FacToNonnegativeInteger> checks the type and the result is a
;;   string, ILLEGAL QUANTITY if <FacToNonnegativeInteger> rejects the value
;; See: <FacToNonnegativeInteger>
;; Also: INTIDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateSubscript = $B1B2

;; Converts a nonnegative <Fac> to an integer.
;;
;; When selected, the type check runs before the sign check. Otherwise the caller must supply a numeric result.
;; A set sign bit is rejected even when the exponent is zero.
;; In: Fac = numeric result, ValueType = result type when the type check is selected
;; Out: FacMantissa3 = the integer's high byte, FacMantissa4 = its low byte
;; Errors: TYPE MISMATCH if the selected type check rejects a string, ILLEGAL QUANTITY if negative or too large
;; See: <FacToInteger>
;; Also: POSINT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacToNonnegativeInteger = $B1B8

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
FacToInteger = $B1BF

.scope FacToInteger

;; A nonzero result (Compare unequal, or <FacSign> negative) goes to ILLEGAL QUANTITY.
;; Also: NONONO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FailUnlessEqual = $B1CC

;; Converts <Fac> without checking its type, sign or range.
;; See: <Float::ToLongInteger>
;; Also: QINTGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToLongInteger = $B1CE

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
FindArray = $B1D1

.endscope

.scope Variables continued
.scope FindArray

;; Evaluates one subscript and swaps it under the saved flags on the stack; loops while a comma follows.
;; Also: INDLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $B1DB

;; Points <SourceStart> at the next array header and stops at <ArraysEnd>.
;; Also: LOPFDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $B21C

;; Compares the header's two name bytes with <VariableName>.
;; Also: LOPFDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $B228

;; Adds the header's length to <SourceStart>; on an address carry falls into <BadSubscriptError>, which a table
;; that ends below $FFFF never reaches.
;; Also: NMARY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextArray = $B237

.endscope
.endscope


;; Reports a bad subscript.
;;
;; It loads the error and skips <IllegalQuantityError>'s load with a `BIT`.
;; Errors: BAD SUBSCRIPT
;; Also: BSERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BadSubscriptError = $B245

;; Reports ILLEGAL QUANTITY.
;; Errors: ILLEGAL QUANTITY
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with
;;   `REDIM'D ARRAY`
;; Also: FCERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IllegalQuantityError = $B248

.scope IllegalQuantityError

;; Jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with `REDIM'D ARRAY`.
;; Also: ERRGO3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $B24A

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
ArrayFound = $B24D

;; Builds an array descriptor and clears its values after checking that the allocation fits.
;;
;; <Statements::Dim> supplies each upper bound; implicit arrays use 11 elements per dimension. <MultiplyByBound>
;; checks for overflow while multiplying the dimensions by the element size. <Statements::Dim> returns after
;; allocation; a normal reference continues into <ElementAddress> to find the requested element.
;; In: SourceStart = where the header goes (<ArraysEnd>), Counter = the number of subscripts on the stack
;; Errors: OUT OF MEMORY when the array does not fit; for an element reference, then BAD SUBSCRIPT for a
;;   subscript out of bounds
;; Also: NOTFDD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CreateArray = $B261

.endscope

.scope Variables continued
.scope CreateArray

;; Element size so far: 5, minus 1 if the first name byte has bit 7 set; now tests the second byte.
;; Also: NOTFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $B274

;; Saves the element size (5, 3 or 2) in <LinearIndex> and writes the dimension count.
;; Also: STOMLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSize = $B27D

;; Takes the next bound: 11 by default, or the stacked DIM subscript plus one.
;; Also: LOPPTA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDimension = $B286

;; Writes the bound high byte first and multiplies it into the running size.
;; Also: NOTDIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreBound = $B296

;; Checks the new <ArraysEnd> with <CheckFreeMemory> and stores it, then clears the values page by page.
;; Also: GREASE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRoom = $B2B9

;; Zeroes the bytes of one page of values downward.
;; Also: ZERITA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $B2C8

;; Moves <ArrayPointer> down a page and counts pages, then writes the header's length.
;; Also: DECCUR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $B2CD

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
ElementAddress = $B2EA

.endscope

.scope Variables continued
.scope ElementAddress

;; Pops the next subscript into <ArrayIndex> and compares it with the bound, high byte first.
;; Also: INLPNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $B2F2

;; Jumps to <BadSubscriptError> for a subscript at or above its bound.
;; Also: BSERR7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToBadSubscriptError = $B308

;; Jumps to <ReportOutOfMemory>; <CreateArray> and <MultiplyUnsigned> branch here on overflow.
;; Also: OMERR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOutOfMemoryError = $B30B

;; High byte below the bound: skips the bound's low byte.
;; Also: INLPN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipLow = $B30E

;; Multiplies the index so far by this dimension's bound and adds the subscript's low byte.
;; Also: INLPN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InBounds = $B30F

;; Adds the subscript's high byte and counts down the dimensions.
;; Also: ADDIND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSubscript = $B320

;; Element size so far from the first name byte; now tests the second.
;; Also: NOTFL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $B331

;; Multiplies the linear index by the element size and adds <ArrayPointer> to give <VariablePointer>.
;; Also: STOML1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleBySize = $B337

;; Returns; <CreateArray> (for DIM) and <RejectDirectMode> branch here as the nearest `RTS`.
;; Also: DIMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B34B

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
MultiplyByBound = $B34C

;; Multiplies <LinearIndex> by A:<Addend>, with A holding the high byte.
;;
;; This entry likewise consumes <LinearIndex>, leaving it zero on successful return.
;; In: A = high multiplier byte, Addend = low multiplier byte, LinearIndex = multiplicand
;; Out: X = low product byte, A = high product byte, Y = high product byte
;; Errors: OUT OF MEMORY on 16-bit overflow
;; Uses: Addend, DigitCount, LinearIndex
;; Also: UMULTD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUnsigned = $B355

.endscope

.scope Variables continued
.scope MultiplyUnsigned

;; Doubles the partial product in X/Y and adds the multiplier when the bit shifted out of <LinearIndex> is set.
;; Also: UMULTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $B35F

;; Counts down <DigitCount>, once for each of the 16 bits, and loops to <NextBit>.
;; Also: UMLCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountBit = $B378

;; The routine's RTS; nothing branches here, and the label is kept for its old name.
;; Also: UMLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B37C

.endscope
.endscope

.scope Functions continued

;; Collects unused strings and returns free space between <ArraysEnd> and <StringsBottom> in <Fac>.
;;
;; If the argument is a string, its temporary descriptor is released before collection. The 16-bit
;; difference is converted as a signed integer, so free space of 32768 bytes or more appears negative.
;; Also: FRE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fre = $B37D

.endscope

.scope Functions continued
.scope Fre

;; Collects garbage and subtracts.
;; Also: NOFREF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $B384

.endscope
.endscope


;; Converts the signed 16-bit value in A:Y to floating point in <Fac>.
;; In: A = high byte, Y = low byte
;; Out: Fac = numeric result, ValueType = numeric
;; Also: GIVAYF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnSignedWord = $B391

.scope Functions continued

;; Returns the current text output column in <Fac>.
;; Also: POS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pos = $B39E

.endscope


;; Converts the unsigned byte in Y to floating point in <Fac>.
;; In: Y = value
;; Out: Fac = numeric result, ValueType = numeric
;; Also: SNGFLT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnByte = $B3A2

;; Rejects a statement in direct mode.
;;
;; Where the undefined-function check tests the argument's high byte, `UndefinedFunction` follows inside the
;; routine: `FN` enters there to report UNDEF'D FUNCTION, and the direct-mode path's `BIT` skips its load.
;; Errors: ILLEGAL DIRECT when no program line is executing
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN`
;;     enters here
;; Also: ERRDIR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RejectDirectMode = $B3A6

.scope RejectDirectMode

;; Reports a call to a function with no definition.
;; Also: ERRGUF (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
UndefinedFunction = $B3AE

;; Jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN` enters here.
;; Also: ERRGO1 (M6502, HV1, HV1R)
ToError = $B3B0

.endscope

.scope Statements continued

;; Defines a single-argument numeric function from the rest of the current program statement.
;;
;; The function entry records the expression's text pointer and the argument variable's value pointer.
;; The formula is evaluated when called, not when defined.
;; Errors: ILLEGAL DIRECT in direct mode, TYPE MISMATCH for a string name or argument
;; Also: DEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Def = $B3B3

.endscope


;; Parses FN and its name, finding or creating the function's scalar entry.
;; Out: FunctionPointer = function entry value address
;; Also: GETFNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFunctionName = $B3E1

.scope Functions continued

;; Calls a user-defined function with a numeric argument.
;;
;; The argument variable's old value and the caller's text pointer are saved on the stack. The function
;; expression is evaluated with the new argument, then both are restored. An undefined function is an error.
;; The early check tests the low byte of the argument variable's address for none, so it also takes a function
;; whose argument variable's address ends in $00 as undefined.
;; Out: Fac = function result
;; Also: FNDOER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fn = $B3F4

.endscope

.scope Functions continued
.scope Fn

;; Pushes the argument variable's five bytes.
;; Also: DEFSTF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveArgument = $B418

.endscope
.endscope


;; Copies five stacked bytes into the destination at <FunctionPointer>.
;;
;; DEF uses this to install its text and argument pointers; <Functions::Fn> uses it to restore the argument value.
;; Also: DEFFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopToFunctionPointer = $B44F

.scope PopToFunctionPointer

;; Returns.
;; Also: DEFRTS (M6502)
Done = $B464

.endscope

.scope Commodore continued

;; Inherit: <Functions::Str>
;; Also: STRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Str = $B465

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
Str = $B465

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
FromNumberBuffer = $B46F

;; Allocates space for a result string, saving the current descriptor pointer in <DescriptorPointer>.
;; In: A = string length, FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte
;; Out: DescriptorPointer = original descriptor address, NewDescriptor = length and character address
;; Also: STRINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AllocateForFac = $B475

;; Allocates space and builds a temporary descriptor without saving the previous descriptor.
;;
;; With the linked allocator, a zero-length descriptor has low address byte zero and the entry's Y as its
;; unused high byte. When reached through <Strings::AllocateForFac>, Y is the original <FacMantissa4>.
;; In: A = string length
;; Out: NewDescriptor = length and character address, A = the length, X = the address's low byte, Y = its high byte
;; Errors: OUT OF MEMORY if the string does not fit after collection
;; Also: STRSPA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Allocate = $B47D

;; Builds a temporary string from text beginning at A:Y, stopping at a quote or zero.
;;
;; For a quoted literal the leading quote has already been consumed; a closing quote is skipped.
;; See: <Strings::FromTextUntil>
;; In: A = low text address, Y = high text address
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0,
;;   SecondStringPointer = position after a quote or at zero
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available, or OUT OF MEMORY while copying
;; Also: STRLIT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromText = $B487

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
FromTextUntil = $B48D

.endscope

.scope Strings continued
.scope FromTextUntil

;; Reads characters until a terminator.
;; Also: STRGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scan = $B497

;; Sets carry to skip a closing quote.
;; Also: STRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtDelimiter = $B4A4

;; Clears carry: the terminator is not skipped.
;; Also: STRFI1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtZero = $B4A8

;; Stores the length and the end position in <SecondStringPointer>.
;; Also: STRFI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLength = $B4A9

;; Chooses copying by the text's page.
;; Also: STRST2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPage = $B4B5

;; Allocates and copies the text into string space.
;; Also: STRCP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CopyText = $B4BF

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
PushTemporary = $B4CA

.endscope

.scope Strings continued
.scope PushTemporary

;; Jumps to <ReportError> with the error in X; both allocators branch here with `OUT OF MEMORY`.
;; Also: ERRGO2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $B4D2

;; Stores the descriptor and advances <NextTemporary> and <LastTemporary>.
;; Also: PUTNW1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $B4D5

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
ReserveSpace = $B4F4

.endscope

.scope Strings continued
.scope ReserveSpace

;; Computes <StringsBottom> minus the length.
;; Also: TRYAG2 (M6502, HV1, HV1R, HV2, BV20, BC64)
Try = $B4F6

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::ReserveSpace::CheckRoom>
;; Also: TRYAG3 (M6502, HV1, HV1R, HV2, BV20, BC64)
UnlinkedCheckRoom = $B501

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Compares the new bottom with <ArraysEnd> (equality fits). Its old name is another step's in BASIC 4, so each
;; vendor's historical names give it (Basic.md E4).
CheckRoom = $B501

;; Sets <StringsBottom> and <NewString> to the new bottom; returns X/Y = address, A = length.
;; Also: STRFRE (M6502, HV1, HV1R, HV2, BV20, BC64)
Take = $B50B

;; Collects once (`OUT OF MEMORY` if already collected) and retries a nonempty request.
;; Also: GARBAG (M6502, HV1, HV1R, HV2, BV20, BC64)
Collect = $B516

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
CollectGarbage = $B526

.endscope

.scope Strings continued
.scope CollectGarbage

;; Sets <StringsBottom> to the top of the collected strings, clears the best candidate and starts at the
;; temporaries.
;; Also: FNDVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
NextPass = $B52A

;; Considers each temporary descriptor up to <NextTemporary>.
;; Also: TVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanTemporaries = $B544

;; Sets the step to a scalar entry's size and starts at <VariablesStart>.
;; Also: SVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
StartScalars = $B54D

;; Stops at <ArraysStart>.
;; Also: SVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanScalars = $B559

;; Considers one scalar if it is a string variable.
;; Also: SVARGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckScalar = $B561

;; Sets <ArrayPointer> to the arrays and the step to a descriptor's size.
;; Also: ARYVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
StartArrays = $B566

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::NextArray>
;; Also: ARYVA2 (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorNextArray = $B56E

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads the next array's address.
NextArray = $B56E

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::CheckArraysEnd>
;; Also: ARYVA3 (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorCheckArraysEnd = $B572

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; At <ArraysEnd> the scan is over: moves the best string.
CheckArraysEnd = $B572

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::ReadArray>
;; Also: ARYVGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorReadArray = $B57D

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Advances <ArrayPointer> past this array and, for a string array, points <Pointer1> at its first element.
ReadArray = $B57D

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::ElementsReady>
;; Also: ARYGET (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorElementsReady = $B5AE

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads <Pointer1>'s high byte for the element loop.
ElementsReady = $B5AE

;; Stops at the array's end (<ArrayPointer>).
;; Also: ARYSTR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanElements = $B5B0

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::CheckElement>
;; Also: GOGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorCheckElement = $B5B8

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Considers one element's descriptor.
CheckElement = $B5B8

;; Considers a scalar string descriptor during garbage collection, skipping other scalar types.
;; Also: DVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderScalar = $B5BD

;; Considers the descriptor at <Pointer1> for the current garbage-collection pass.
;;
;; <CollectorStep> is the descriptor stride, either three bytes for a temporary or array element or seven for
;; a scalar variable. Empty strings need no storage moved.
;; Also: DVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderDescriptor = $B5C7

;; Compares the string's address with <CollectorTop> (the best so far).
;; Also: DVAR2 (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckBest = $B5DC

;; Records the string's address in <CollectorTop>, the descriptor in <CollectorPointer> and the step in
;; <CollectorOffset>.
;; Also: DVAR3 (M6502, HV1, HV1R, HV2, BV20, BC64)
NewBest = $B5E6

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Strings::CollectGarbage::Advance>
;; Also: DVARTS (M6502, HV1, HV1R, HV2, BV20, BC64)
CollectorAdvance = $B5F6

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Adds the step (<CollectorStep>) to <Pointer1>.
Advance = $B5F6

;; Returns with X = <Pointer1>'s high byte and Y = 0 (also the collector's exit when nothing is left to move).
;; Also: GRBRTS (M6502, HV1, HV1R, HV2, BV20, BC64)
Return = $B601

;; Moves the string chosen by the completed scan and rewrites its descriptor.
;; Also: GRBPAS (M6502, HV1, HV1R, HV2, BV20, BC64)
MoveBest = $B606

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
Concatenate = $B63D

.endscope

.scope Strings continued
.scope Concatenate

;; Allocates the combined string and copies the two strings into it.
;; Also: SIZEOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LengthOk = $B65D

.endscope
.endscope

.scope Strings continued

;; Copies the characters described by <StringPointer> to <NewString>, from the last character to the first.
;; In: StringPointer = descriptor address, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, X = source low byte, Y = 0
;; See: <Strings::CopyFrom>, <Strings::CopyBytes>
;; Also: MOVINS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyString = $B67A

;; Copies A bytes from X:Y to <NewString> and advances the destination pointer.
;; In: A = length, X = source low byte, Y = source high byte, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, Y = 0
;; Keeps: X
;; See: <Strings::CopyBytes>
;; Also: MOVSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFrom = $B688

;; Copies A bytes from <Pointer1> to <NewString> and advances the destination pointer.
;;
;; Bytes are copied in descending offset order, including across page boundaries. If the ranges overlap,
;; the destination must not start below the source. A zero length reads and writes no characters.
;; In: A = length, Pointer1 = source address, NewString = destination, decimal = clear
;; Out: A = destination low byte after the copy, Y = 0, NewString = destination after the copy
;; Keeps: X
;; Also: MOVDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyBytes = $B68C

.endscope

.scope Strings continued
.scope CopyBytes

;; Copies one byte downward.
;; Also: MOVLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $B690

;; Loops while bytes remain.
;; Also: QMOVE (M6502)
CheckMore = $B695

;; Adds the length to <NewString>.
;; Also: MVDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $B699

;; Returns.
;; Also: MVSTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B6A2

.endscope
.endscope

.scope Strings continued

;; Checks the <Fac> type, then releases its descriptor if it is the latest temporary.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; See: <Strings::ReleaseFac>, <Strings::ReleaseDescriptor>
;; Also: FRESTR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReleaseFacString = $B6A3

;; Releases the <Fac> string without checking its type.
;; In: FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte, decimal = clear
;; Out: A = length, X = character address low byte, Y = character address high byte, Pointer1 = character address
;; See: <Strings::ReleaseDescriptor>
;; Also: FREFAC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseFac = $B6A6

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
ReleaseDescriptor = $B6AA

.endscope

.scope Strings continued
.scope ReleaseDescriptor

;; Pulls the length back into A.
;; Also: FREPLA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreLength = $B6D5

;; Stores the address in <Pointer1> and returns.
;; Also: FRETRT (M6502, HV1, HV1R, HV2, BV20, BC64)
StoreAddress = $B6D6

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
ReleaseTemporary = $B6DB

.endscope

.scope Strings continued
.scope ReleaseTemporary

;; Returns; where `linkedRelease` is 1 (BASIC 4), <Strings::ReleaseDescriptor> branches here.
;; Also: FRERTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B6EB

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Chr>
;; Also: CHRD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Chr = $B6EC

.endscope

.scope Functions continued

;; Returns `CHR$(n)`, a one-byte string containing the value of n.
;;
;; It discards the function dispatcher's return, so that <CallFunction> does not check for a number.
;; Errors: ILLEGAL QUANTITY if the argument cannot be converted to a byte
;; Also: CHR (M6502)
Chr = $B6EC

.endscope

.scope Functions continued
.scope Chr

;; Jumps to <Strings::PushTemporary>.
;; Also: RLZRET (M6502)
ToPushTemporary = $B6FD

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Left>
;; Also: LEFTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Left = $B700

.endscope

.scope Functions continued

;; Returns the leftmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: LEFT (M6502)
Left = $B700

;; Shared by `LEFT$`, `RIGHT$` and `MID$`: allocates the slice, releases the source and copies from its start
;; offset, then pushes the result as a temporary.
;; In: A = the start offset, X = the count, carry = clear to use them, set to take the whole string from offset
;;   0, DescriptorPointer = the source descriptor, Y = 0
;; Entry:
;;   CountInX = takes the count from X; <Mid> branches here
;;   CountInA = pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here
;; Also: RLEFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Slice = $B706

.endscope

.scope Functions continued
.scope Slice

;; Pushes the start offset.
;; Also: RLEFT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStart = $B70C

;; Takes the count from X; <Mid> branches here.
;; Also: RLEFT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInX = $B70D

;; Pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here.
;; Also: RLEFT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInA = $B70E

;; Copies the characters and pushes the result.
;; Also: PULMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Copy = $B725

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Right>
;; Also: RIGHTD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Right = $B72C

.endscope

.scope Functions continued

;; Returns the rightmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: RIGHT (M6502)
Right = $B72C

.endscope

.scope Commodore continued

;; Inherit: <Functions::Mid>
;; Also: MIDD (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mid = $B737

.endscope

.scope Functions continued

;; Returns `MID$(string, start [, length])`, with a one-based start and an optional length.
;;
;; A start beyond the end produces an empty string; a length extending past the end is shortened.
;;
;; Errors: ILLEGAL QUANTITY for a zero start
;; Also: MID (M6502)
Mid = $B737

.endscope

.scope Functions continued
.scope Mid

;; Gets the descriptor and start with <Functions::SliceArguments>.
;; Also: MID2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveLength = $B748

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
SliceArguments = $B761

;; Returns the length of a string in <Fac>.
;;
;; Where `sharedLenJump` is 1 (BASIC 1), <Asc> jumps to this routine's `ToFloat`, the jump to <ReturnByte>.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Len = $B77C

;; Checks and releases a string, returning its length and character address for string functions.
;; Out: A = length, Y = length, zero = set for an empty string, X = 0, Pointer1 = character address,
;;   ValueType = numeric
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseArgument = $B782

;; Returns the first character's byte value in <Fac>.
;; Errors: TYPE MISMATCH if <Fac> is not a string, ILLEGAL QUANTITY for an empty string
;; Also: ASC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Asc = $B78B

;; Jumps to <IllegalQuantityError>, shared by the string functions, <ConvertToByte> and the memory statements.
;; Also: GOFUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantityError = $B798

.endscope


;; Advances past the current character and reads a byte-valued numeric expression.
;; Also: GTBYTC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipAndEvaluateByte = $B79B

;; Reads a byte-valued numeric expression.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it, TextPointer = terminating
;;   character
;; Errors: TYPE MISMATCH for a string, ILLEGAL QUANTITY if the value is outside the byte range
;; Also: GETBYT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateByte = $B79E

;; Converts <Fac> to a nonnegative byte and refreshes the current text character.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it
;; Errors: ILLEGAL QUANTITY if the value is outside the byte range
;; Also: CONINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertToByte = $B7A1

.scope ConvertToByte

;; Jumps to <GetCurrentCharacter>.
;; Also: CHRGO2 (M6502)
ToGetCurrentCharacter = $B7AA

.endscope

.scope Functions continued

;; Converts the numeric prefix of a string to <Fac>; an empty string yields zero.
;;
;; The byte immediately after the counted characters must be writable. It is saved and replaced with zero for
;; <Float::ReadNumber>; on success, that byte and the caller's <TextPointer> are restored. An error from
;; <Float::ReadNumber> bypasses restoration.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: VAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Val = $B7AD

.endscope

.scope Functions continued
.scope Val

;; Saves the byte after the string, writes a terminator and parses the number.
;; Also: VAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEnd = $B7CD

.endscope
.endscope


;; Sets <TextPointer> from <SecondStringPointer>.
;;
;; After <Strings::FromTextUntil> that moves past the scanned text; after <Functions::Val> it restores the caller's
;; position.
;; Also: ST2TXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTextPointer = $B7E2

.scope SetTextPointer

;; Returns.
;; Also: VALRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B7EA

.endscope


;; Reads an address expression followed by a comma and a byte expression.
;;
;; The address is placed in <PokeAddress> before the byte is evaluated. A nested <Functions::Peek> can change it
;; when that entry is configured not to preserve <PokeAddress>.
;; Out: X = byte value, TextPointer = terminating character
;; See: <EvaluateNumber>, <ConvertToAddress>, <ReadCommaAndByte>
;; Also: GETNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAddressAndByte = $B7EB

;; Requires a comma and reads the following byte expression.
;;
;; Out: X = byte value, TextPointer = terminating character
;; See: <CheckComma>, <EvaluateByte>
;; Also: COMBYT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCommaAndByte = $B7F1

;; Converts <Fac> to a 16-bit address in <PokeAddress>.
;;
;; An exponent of $91 or more is rejected. When the sign check is selected, a set sign bit in <FacSign> is also
;; rejected; otherwise negative values are rounded down by <Float::ToLongInteger> and their low 16 bits wrap as an
;; address.
;; Out: PokeAddress = address, A = high byte, Y = low byte
;; Errors: ILLEGAL QUANTITY for an exponent or sign rejected by this configuration
;; Also: GETADR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ConvertToAddress = $B7F7

.scope Functions continued

;; Returns the byte at the address in <Fac> as a floating-point number.
;;
;; Configurations either restore the previous <PokeAddress> or leave the read address there. With the optional ROM
;; guard, addresses whose high byte is at least the high byte of `ROMLOC` and less than that of `LASTWR` return
;; zero without reading memory; the page containing `LASTWR` itself remains readable.
;; Errors: ILLEGAL QUANTITY if <ConvertToAddress> rejects the address
;; Also: PEEK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Peek = $B80D

.endscope

.scope Functions continued
.scope Peek

;; Reads the byte at <PokeAddress> into A and Y.
;; Also: GETCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fetch = $B818

;; Restores <PokeAddress> where selected, then jumps to <ReturnByte>; the ROM guard branches here with Y = 0.
;; Also: DOSGFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReturnByte = $B81B

.endscope
.endscope

.scope Statements continued

;; Stores the byte from a POKE statement at its specified address.
;;
;; The byte expression may call <Functions::Peek>; its address-preservation configuration determines whether that
;; nested call leaves the original destination in <PokeAddress>.
;; See: <ReadAddressAndByte>
;; Also: POKE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poke = $B824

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
Wait = $B82D

.endscope

.scope Statements continued
.scope Wait

;; Stores X as <WaitXorMask>; the hidden-message extension (BASIC 2's, and BASIC 1's when `WAIT_EASTER_EGG` is
;; 1) continues here.
;; Also: STORDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreMask = $B83C

;; The polling loop.
;; Also: WAITER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poll = $B840

;; Returns; <Float::AlignAndAdd> branches here as its own return.
;; Also: ZERRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B848

.endscope
.endscope

.scope Float continued

;; Adds one half to <Fac>.
;; See: <Float::AddPacked>, <Float::Half>
;; Also: FADDH (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddHalf = $B849

;; Subtracts <Fac> from a packed number, leaving the result in <Fac>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Also: FSUB (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromPacked = $B850

;; Subtracts <Fac> from the unpacked argument accumulator.
;; Also: FSUBT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromArg = $B853

;; Shifts the smaller operand right through <Float::ShiftRight> (eight bits or more), then joins
;; <Float::AlignAndAdd::Combine>.
;; Also: FADD5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftAndAdd = $B862

;; Adds a packed number to <Fac>, leaving the result in <Fac>.
;;
;; The smaller mantissa is shifted to align exponents; equal signs add and opposite signs subtract. The result
;; is normalized, with low shifted bits retained in <FacExtension>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::LoadArg>, <Float::Normalize>
;; Also: FADD (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPacked = $B867

;; Adds the unpacked argument accumulator to <Fac>, with zero set from <FacExponent> and <ResultSign> already set.
;; Also: FADDT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddArg = $B86A

;; Aligns and adds <Fac> and the argument accumulator using A as the exponent of the second operand.
;;
;; <Float::MultiplyByTen> uses this entry after setting up the operands and their common sign.
;; Entry:
;;   Combine = Tests <ResultSign>: equal signs go to <Float::AddMantissas>, opposite signs subtract
;; Also: FADDC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AlignAndAdd = $B877

.endscope

.scope Float continued
.scope AlignAndAdd

;; <ArgExponent> is smaller than <FacExponent>: clears <FacExtension>, so the argument mantissa's shifted-out
;; bits, returned in A, are its only low bits.
;; Also: FADDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSmaller = $B893

;; A shift of 8 to 135 bits goes to <Float::ShiftAndAdd>; any other shifts the operand at X bit by bit through
;; <Float::ShiftRight::ShiftLow>, because `bmi` tests bit 7 of A - $F9, which wraps for the larger counts.
;; Also: FADD1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Align = $B897

;; Adds or subtracts aligned mantissas according to <ResultSign>.
;; Also: FADD4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Combine = $B8A3

;; Picks Y as the operand that was not shifted, so the shifted one (X) is subtracted from it.
;; Also: FADD3 (M6502)
OppositeSigns = $B8A7

;; Subtracts the operand at X from the one at Y, guard bytes first, into <Fac>'s mantissa; falls into
;; <Float::NormalizeSigned>.
;; Also: SUBIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $B8AF

.endscope
.endscope

.scope Float continued

;; Normalizes <Fac>, negating its mantissa and sign first if carry is clear.
;; In: carry = clear to negate <Fac> before normalization
;; See: <Float::Normalize>, <Float::Complement>
;; Also: FADFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeSigned = $B8D2

;; Normalizes <Fac> after addition, multiplication or division.
;;
;; Whole zero bytes are shifted first, then individual bits. An exponent underflow produces zero. A carry out of
;; addition is handled where <Float::AddMantissas> joins at <Float::NormalizeBits::CheckCarry>.
;; See: <Float::SetZero>, <Float::ShiftInCarry>
;; Also: NORMAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Normalize = $B8D7

.endscope

.scope Float continued
.scope Normalize

;; While the top mantissa byte is zero, moves each byte up one and counts 8 in A; four zero bytes fall into
;; <Float::SetZero>.
;; Also: NORM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftBytes = $B8DB

.endscope
.endscope

.scope Float continued

;; Sets the <Fac> exponent and sign to zero; its mantissa need not be cleared.
;; Also: ZEROFC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetZero = $B8F7

;; Stores A in the exponent and sign.
;; Also: ZEROF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponentAndSign = $B8F9

;; Stores A in the sign only.
;; Also: ZEROML (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetSign = $B8FB

;; Equal signs: adds the argument accumulator's mantissa and the saved guard byte to <Fac>'s, then goes to
;; <Float::NormalizeBits::CheckCarry>.
;; Also: FADD2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddMantissas = $B8FE

;; The bit loop: adds 1 to the shift count and shifts <Fac> (and <FacExtension>) left one bit.
;; Entry:
;;   Test = Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;;     <Float::SetZero>
;;   CheckCarry = A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns
;; Also: NORM2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeBits = $B91D

.endscope

.scope Float continued
.scope NormalizeBits

;; Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;; <Float::SetZero>.
;; Also: NORM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $B929

;; A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns.
;; Also: SQUEEZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckCarry = $B936

.endscope
.endscope

.scope Float continued

;; Shifts <Fac> right after a mantissa carry and increments its exponent.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Entry:
;;   Done = The shared rts
;; Also: RNDSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftInCarry = $B938

.endscope

.scope Float continued
.scope ShiftInCarry

;; The shared rts.
;; Also: RNDRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B946

.endscope
.endscope

.scope Float continued

;; Complements the <Fac> sign and negates its mantissa and rounding byte.
;; Also: NEGFAC (M6502, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Complement = $B947

;; Negates only the mantissa and rounding byte.
;; Also: NEGFCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComplementMantissa = $B94D

;; Increments the <Fac> mantissa, propagating a carry from its low byte.
;; Entry:
;;   Done = The shared rts
;; See: <Float::Round>
;; Also: INCFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IncrementMantissa = $B96F

.endscope

.scope Float continued
.scope IncrementMantissa

;; The shared rts.
;; Also: INCFRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B97D

.endscope
.endscope

.scope Float continued

;; Reports the floating-point overflow error through <ReportError>.
;; Also: OVERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OverflowError = $B97E

;; Shifts the multiplication result right by a byte, then continues through <Float::ShiftRight>.
;;
;; With A = 0 and carry set, <Float::ShiftRight> returns after the byte; with carry clear it shifts one bit more.
;; <Float::MultiplyByte>'s zero path passes on whatever carry it was given: set after a nonzero multiplier byte,
;; clear after a zero one. So a second zero byte in a row shifts <Result1> through <Result4> nine bits, halving
;; the partial product so far; the bit shift leaves <FacExtension> alone.
;; In: A = 0
;; Also: MULSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftProductByte = $B983

;; Moves the four bytes at X+1..X+4 down a byte, the low one into <FacExtension>, filling the top from
;; <ShiftFill>; falls into <Float::ShiftRight>.
;; Also: SHFTR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRightByte = $B985

;; Shifts the four bytes at X+1 through X+4 right by the negative count in A.
;;
;; Whole-byte shifts fill from <ShiftFill>; bit shifts preserve the high byte's sign and shift low bits into A.
;; In: X = byte before the high byte, A = negative shift count, carry = clear
;; Out: A = shifted-out low bits, carry = clear
;; Entry:
;;   ShiftLow = rotates the lower three bytes and A with the carry supplied by the caller
;; Also: SHIFTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRight = $B999

.endscope

.scope Float continued
.scope ShiftRight

;; Copies the top byte's bit 7 into carry so the rotate keeps the sign.
;; Also: SHFTR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $B9A6

;; Rotates the top byte right twice, the first to place the copied sign bit, the second to shift.
;; Also: SHFTR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftHigh = $B9AC

;; Rotates the lower three bytes and A with the carry supplied by the caller.
;; Also: ROLSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftLow = $B9B0

;; Counts one bit up toward zero and loops while bits remain.
;; Also: SHFTR7 (M6502)
Count = $B9B7

;; Clears carry and returns.
;; Also: SHFTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $B9BA

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant 1.
;; Also: FONE (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
One = $B9BC

;; Logarithm polynomial: degree 3, followed by four packed coefficients.
;; Also: LOGCN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogPolynomial = $B9C1

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfHalf>
;; Also: SQR05 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfHalf = $B9D6

.endscope

.scope Float continued

;; Packed approximation to the square root of one half.
;; Also: SQRHLF (M6502)
SquareRootOfHalf = $B9D6

.endscope

.scope Commodore continued

;; Inherit: <Float::SquareRootOfTwo>
;; Also: SQR20 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SquareRootOfTwo = $B9DB

.endscope

.scope Float continued

;; Packed approximation to the square root of two.
;; Also: SQRTWO (M6502)
SquareRootOfTwo = $B9DB

;; Packed floating-point constant minus one half.
;; Also: NEGHLF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinusHalf = $B9E0

;; Packed approximation to the natural logarithm of two.
;; Also: LOG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogOfTwo = $B9E5

.endscope

.scope Functions continued

;; Computes the natural logarithm of <Fac>.
;;
;; It reduces <Fac> to a fractional range, evaluates a polynomial, adds the binary exponent, and multiplies by
;; ln(2).
;; Errors: illegal argument = jumps to <IllegalQuantityError> for zero or a negative argument
;; See: <Float::LogPolynomial>, <Float::EvaluateOddPolynomial>
;; Also: LOG (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Log = $B9EA

.endscope

.scope Functions continued
.scope Log

;; Jumps on to the ILLEGAL QUANTITY error for zero or a negative argument.
;; Also: LOGERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $B9F1

;; Saves the unbiased exponent and sets <Fac>'s exponent to $80.
;; Also: LOG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $B9F4

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Functions::Log::MultiplyByLogOfTwo>
;; Also: MULLN2 (M6502, CBM4S79, HV4, HV4R)
MultiplyByLogOfTwo = $BA24

.endscope

.scope Functions continued
.scope Log continued

;; Selects ln(2) and falls through to <Float::MultiplyPacked>.
MultiplyByLogOfTwo = $BA24

.endscope
.endscope

.scope Float continued

;; Multiplies <Fac> by a packed number and leaves the product in <Fac>.
;;
;; Each multiplier byte is shifted through the result, adding the argument accumulator when a multiplier bit is set.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::CombineExponents>, <Float::NormalizeResult>
;; Also: FMULT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyPacked = $BA28

;; Multiplies the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FMULTT (M6502, ASTIL, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
MultiplyArg = $BA2B

;; Accumulates one byte of the multiplier, shifting the partial product right.
;; In: A = multiplier byte
;; Entry:
;;   NonZero = skips the zero test, for a byte that is never zero
;;   Done = The shared rts
;; Also: MLTPLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByte = $BA59

.endscope

.scope Float continued
.scope MultiplyByte

;; Shifts the first multiplier bit into carry and sets bit 7 as a marker, which ends the loop when it shifts
;; out.
;; Also: MLTPL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonZero = $BA5E

;; Carry set: adds the argument accumulator's mantissa to <Result1> through <Result4>.
;; Also: MLTPL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $BA61

;; Rotates <Result1> through <Result4> and <FacExtension> right; loops until only the marker bit has gone.
;; Also: MLTPL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $BA7D

;; The shared rts.
;; Also: MULTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BA8B

.endscope
.endscope

.scope Float continued

;; Unpacks a five-byte memory operand into the argument accumulator and sets the relative sign in <ResultSign>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Out: A = exponent of <Fac>, zero = set when <Fac> is zero
;; See: <Float::LoadFac>
;; Also: CONUPK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadArg = $BA8C

;; Combines the exponents and signs for multiplication or division.
;;
;; A zero operand or a combined exponent below the range discards the caller's return address and returns zero
;; from the arithmetic operation. A sum that rebiases to exactly zero stores a zero exponent, clears the sign and
;; returns to the caller. Overflow goes to <Float::OverflowError>.
;; Also: MULDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CombineExponents = $BAB7

;; Uses the exponent already in A.
;; Also: MLDEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddExponent = $BAB9

.endscope

.scope Float continued
.scope AddExponent

;; No carry from the add: a sum under $80 underflows; otherwise rebiases and stores the exponent, clearing the
;; sign when it is zero.
;; Also: TRYOFF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoCarry = $BAC4

.endscope
.endscope

.scope Float continued

;; Handles an exceptional exponent in <Functions::Exp>, choosing overflow or zero from the sign of <Fac>.
;; Also: MLDVEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentOutOfRange = $BAD4

;; Drops the caller's return address and sets <Fac> to zero, so the caller's caller gets zero.
;; Also: ZEREMV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Underflow = $BADA

;; Jumps on to <Float::OverflowError>.
;; Also: GOOVER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOverflowError = $BADF

;; Multiplies <Fac> by ten, using an addition and exponent adjustments.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Also: MUL10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByTen = $BAE2

;; Adds the argument accumulator, scaled by A as its exponent, to <Fac> through <Float::AlignAndAdd> with
;; <ResultSign> cleared, then doubles the sum (exponent + 1); overflow is an error. From <Float::MultiplyByTen>,
;; A is the copy's exponent plus 2, so the sum is five times <Fac> and the result ten times.
;; In: A = the exponent to give the argument accumulator's mantissa
;; Entry:
;;   Done = The shared rts
;; Also: FINML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddScaledArgAndDouble = $BAED

.endscope

.scope Float continued
.scope AddScaledArgAndDouble

;; The shared rts.
;; Also: MUL10R (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BAF8

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::Ten>
;; Also: TENC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Ten = $BAF9

.endscope

.scope Float continued

;; Packed floating-point constant ten.
;; Also: TENZC (M6502)
Ten = $BAF9

;; Divides <Fac> by ten.
;; See: <Float::DivideArgByPacked>, <Float::Ten>
;; Also: DIV10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideByTen = $BAFE

;; Divides the unpacked argument accumulator by the packed number at Y:A.
;; In: A = low byte of divisor address, Y = high byte of divisor address, X = relative sign
;; Also: FDIVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArgByPacked = $BB07

;; Divides a packed number by <Fac> and leaves the quotient in <Fac>.
;;
;; The divisor is rounded, then repeated comparisons and subtractions build the quotient a bit at a time.
;; In: A = low byte of packed dividend address, Y = high byte of packed dividend address
;; Errors: divide by zero = jumps to <ReportError>, overflow = jumps to <Float::OverflowError>
;; Also: FDIV (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DividePacked = $BB0F

;; Divides the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FDIVT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArg = $BB12

.endscope

.scope Float continued
.scope DivideArg

;; Builds quotient bits by comparing and subtracting the divisor from the argument accumulator.
;; Also: DIVIDE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $BB29

;; Rotates the comparison's carry into the quotient byte; each full byte is stored in <Result1> through
;; <Result4>. After the fourth it goes on to <Float::DivideArg::LastBits>, and the partial fifth to
;; <Float::DivideArg::Finish>.
;; Also: SAVQUO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveBit = $BB3F

;; Restores the comparison's flags: subtracts when the argument accumulator is at least <Fac>.
;; Also: QSHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSubtract = $BB4C

;; Shifts the argument accumulator left one bit. A carry out gives quotient bit 1 and a clear top bit gives 0,
;; both without comparing; otherwise it compares again.
;; Also: SHFARG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftDividend = $BB4F

;; Subtracts <Fac>'s mantissa from the argument accumulator's, then shifts.
;; Also: DIVSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $BB5D

;; After four quotient bytes, sets A to $40 to collect two more bits.
;; Also: LD100 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastBits = $BB7A

;; Moves the two extra bits to the top of <FacExtension> and normalizes the quotient (<Float::NormalizeResult>).
;; Also: DIVNRM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $BB7E

;; Reports division by zero through <ReportError>.
;; Also: DV0ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivisionByZero = $BB8A

.endscope
.endscope

.scope Float continued

;; Moves the four-byte arithmetic result to <Fac> and normalizes it.
;; See: <Float::Normalize>
;; Also: MOVFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeResult = $BB8F

;; Unpacks a five-byte memory value into <Fac> and clears <FacExtension>.
;; In: A = low byte of packed value address, Y = high byte of packed value address
;; Out: A = exponent of <Fac>, zero = set when the exponent is zero
;; Also: MOVFM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFac = $BBA2

;; Rounds and packs <Fac> into the temporary at <FloatTemporary2>.
;; See: <Float::StoreFac>
;; Also: MOV2F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary2 = $BBC7

;; Rounds and packs <Fac> into the temporary at <FloatTemporary1>.
;; See: <Float::StoreFac>
;; Also: MOV1F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary1 = $BBCA

.endscope

.scope Float continued
.scope StoreFacInTemporary1

;; Sets Y = 0 and branches to <Float::StoreFac>: stores <Fac> at the page-zero address in X.
;; Also: MOVML (M6502, ASTIL)
InPageZero = $BBCC

.endscope
.endscope

.scope Float continued

;; Rounds and packs <Fac> into the variable addressed by <AssignedVariable>.
;; See: <Float::StoreFac>
;; Also: MOVVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInVariable = $BBD0

;; Rounds and packs <Fac> into five bytes at Y:X.
;; In: X = low byte of destination address, Y = high byte of destination address
;; Out: Y = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVMF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFac = $BBD4

;; Copies the unpacked argument accumulator to <Fac>, clearing <FacExtension>.
;; Also: MOVFA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFac = $BBFC

;; Uses A as the <Fac> sign instead of <ArgSign>.
;; Also: MOVFA1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFacWithSign = $BBFE

.endscope

.scope Float continued
.scope CopyArgToFacWithSign

;; Copies one byte, from the top down.
;; Also: MOVFAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $BC02

.endscope
.endscope

.scope Float continued

;; Rounds <Fac> and copies it into the argument accumulator.
;; Out: A = exponent of <Fac>, X = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVAF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArg = $BC0C

;; Copies <Fac>, sign included, without first rounding it, and clears <FacExtension>.
;; Out: A = exponent of <Fac>, X = 0
;; Entry:
;;   Done = The shared rts
;; Also: MOVEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArgUnrounded = $BC0F

.endscope

.scope Float continued
.scope CopyFacToArgUnrounded

;; Copies one byte, from the top down.
;; Also: MOVAFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $BC11

;; The shared rts.
;; Also: MOVRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BC1A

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
Round = $BC1B

.endscope

.scope Float continued
.scope Round

;; <Float::IncrementMantissa>; a mantissa that wrapped to zero goes to <Float::ShiftInCarry>.
;; Also: INCRND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Increment = $BC23

.endscope
.endscope

.scope Float continued

;; Returns the sign of <Fac> as -1, 0 or 1 in A.
;; Out: A = $FF for negative, 0 for zero or 1 for positive
;; Entry:
;;   FromSignByte = Takes the sign from <FacSign> without testing the exponent
;;   FromBit7 = Returns $FF if bit 7 of A is set, else 1
;; Also: SIGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetSign = $BC2B

.endscope

.scope Float continued
.scope GetSign

;; Takes the sign from <FacSign> without testing the exponent.
;; Also: FCSIGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromSignByte = $BC2F

;; Returns $FF if bit 7 of A is set, else 1.
;; Also: FCOMPS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromBit7 = $BC31

;; The shared rts.
;; Also: SIGNRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BC38

.endscope
.endscope

.scope Functions continued

;; Replaces <Fac> with its sign as a floating-point number.
;; See: <Float::GetSign>, <Float::ConvertSignedByte>
;; Also: SGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sgn = $BC39

.endscope

.scope Float continued

;; Converts the signed byte in A to floating point in <Fac>.
;; In: A = signed byte
;; See: <Float::ConvertSignedWord>
;; Also: FLOAT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedByte = $BC3C

;; Converts the signed 16-bit integer in <FacMantissa1> and <FacMantissa2> to floating point.
;;
;; The lower two mantissa bytes are cleared and the signed value is normalized using X as the initial exponent.
;; In: FacMantissa1 = high byte of integer, FacMantissa2 = low byte of integer, X = initial biased exponent
;; Also: FLOATS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedWord = $BC44

;; Takes the sign complement in carry.
;; Also: FLOATC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertWord = $BC49

;; Uses A for the sign and rounding byte.
;; Also: FLOATB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertMantissa = $BC4F

.endscope

.scope Functions continued

;; Makes <Fac> nonnegative by clearing the high bit of its sign byte.
;; Also: ABS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Abs = $BC58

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
Compare = $BC5B

;; As <Float::Compare>, with the low byte of the packed operand's address already in <Pointer2> and its high byte
;; in Y.
;; Also: FCOMPN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAtPointer2 = $BC5D

.endscope

.scope Float continued
.scope CompareAtPointer2

;; Signs agree: compares exponents, then mantissa bytes, the last against <FacMantissa4> and <FacExtension>'s
;; bit 7.
;; Also: FOUTCP (M6502)
SameSign = $BC6D

;; Turns the carry of the unequal byte and <FacSign> into the order: inverts <FacSign> when the operand's
;; magnitude is the larger, so a positive <Fac> is the lesser.
;; Also: FCOMPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unequal = $BC92

;; Jumps on to <Float::GetSign::FromBit7>.
;; Also: FCOMPD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSignFromBit7 = $BC98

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
ToLongInteger = $BC9B

.endscope

.scope Float continued
.scope ToLongInteger

;; A long shift goes through <Float::ShiftRight>, then clears <ShiftFill> with the zero it returns in Y.
;; Also: QISHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $BCAF

;; The shared rts.
;; Also: QINTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BCBA

;; Fewer than eight bits: shifts the top byte right one place, filling bit 7 from <FacSign> (sign extension),
;; then rotates the displaced bit through the lower bytes with <Float::ShiftRight::ShiftLow>.
;; Also: QINT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShortShift = $BCBB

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
Int = $BCCC

.endscope

.scope Float continued

;; Clears the <Fac> mantissa and Y when the exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: CLRFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearMantissa = $BCE9

.endscope

.scope Float continued
.scope ClearMantissa

;; The shared rts.
;; Also: INTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BCF2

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
ReadNumber = $BCF3

.endscope

.scope Float continued
.scope ReadNumber

;; Zeroes the eleven work bytes from <DigitCount> up without touching carry.
;; Also: FINZLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $BCF7

;; Skips a leading plus sign.
;; Also: QPLUS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPlus = $BD06

;; Reads the next character (<GetNextCharacter>).
;; Also: FINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $BD0A

;; A digit (carry clear) goes to <Float::ReadNumber::Digit>.
;; Also: FINDGQ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestDigit = $BD0D

;; Tests for '.' and 'E'; after E reads the exponent's sign, as a character or a sign token.
;; Also: FIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $BD0F

;; Sets <ExponentSign>'s bit 7 for a minus sign after E.
;; Also: FINEC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NegativeExponent = $BD2E

;; Reads the next exponent character.
;; Also: FINEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextExponentCharacter = $BD30

;; A digit goes to <Float::AccumulateExponentDigit>.
;; Also: FNEDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestExponentDigit = $BD33

;; Negates <DecimalExponent> if <ExponentSign> is set, then scales.
;; Also: FINEC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentDone = $BD35

;; Rotates carry into <DecimalPointSeen>; a second point (bit 6 then set) ends the number.
;; Also: FINDP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPoint = $BD41

;; Loads <DecimalExponent> to scale.
;; Also: FINE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndOfNumber = $BD47

;; Subtracts the digits counted after the point from <DecimalExponent> and picks the scaling loop.
;; Also: FINE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdjustExponent = $BD49

;; <Float::DivideByTen> until <DecimalExponent> is zero.
;; Also: FINDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideLoop = $BD52

;; <Float::MultiplyByTen> until <DecimalExponent> is zero.
;; Also: FINMUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyLoop = $BD5B

;; Negates the result if <InputSign> is negative.
;; Also: FINQNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplySign = $BD62

;; Jumps on to <Float::Negate>.
;; Also: NEGXQS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNegate = $BD67

;; Counts a digit after the point, then multiplies <Fac> by ten.
;; Also: FINDIG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $BD6A

;; <Float::MultiplyByTen>, then adds the digit's value (<Float::AddSignedByte>).
;; Also: FINDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddDigit = $BD71

.endscope
.endscope

.scope Float continued

;; Adds the signed byte in A to <Fac>, converting it to floating point first.
;; In: A = signed byte
;; Also: FINLOG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSignedByte = $BD7E

;; Accumulates a decimal exponent digit into <DecimalExponent>.
;;
;; With the later limit, a further digit after an accumulated exponent of ten or more signals overflow when
;; positive and makes it 100 when negative. With the earlier limit, a further digit after twelve or more signals
;; overflow when positive; when negative, the arithmetic uses eleven for the first term but still adds the old
;; <DecimalExponent>. The resulting exponent is (88 + twice the old exponent + the next digit), modulo 256.
;; Also: FINEDG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AccumulateExponentDigit = $BD91

.endscope

.scope Float continued
.scope AccumulateExponentDigit

;; Computes (4 * A + <DecimalExponent>) * 2 + the digit at <TextPointer>: ten times <DecimalExponent> plus the
;; digit, except on the earlier build's clamp path, where A is 11.
;; Also: MLEX10 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TimesTen = $BDA0

;; Negative exponent over the limit: earlier build continues with 11, later build stores 100.
;; Also: MLEXMI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClampNegative = $BDAE

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::LowerOutputLimit>
;; Also: N0999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LowerOutputLimit = $BDB3

.endscope

.scope Float continued

;; Packed lower scaling threshold, 99,999,999.90625.
;; Also: NZ0999 (M6502)
LowerOutputLimit = $BDB3

.endscope

.scope Commodore continued

;; Inherit: <Float::UpperOutputLimit>
;; Also: N9999 (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UpperOutputLimit = $BDB8

.endscope

.scope Float continued

;; Packed upper scaling threshold, selected by the macro's preciseUpper parameter.
;; Also: NZ9999 (M6502)
UpperOutputLimit = $BDB8

.endscope

.scope Commodore continued

;; Inherit: <Float::Billion>
;; Also: NMIL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Billion = $BDBD

.endscope

.scope Float continued

;; Packed floating-point constant one billion, used to scale small output values.
;; Also: NZMIL (M6502)
Billion = $BDBD

;; Prints the line-number prefix and the current line number.
;; See: <Float::PrintDecimalAX>, <LineNumberPrefix>
;; Also: INPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintInLineNumber = $BDC2

;; Prints the unsigned line number in A:X.
;; In: A = high byte of line number, X = low byte of line number
;; See: <Float::FormatFac>, <Float::FormatFacAtOffset>, <PrintText>
;; Also: LINPRT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PrintDecimalAX = $BDCD

;; Prints <Fac> as a decimal number through <Float::FormatFac> and <PrintText>; where the build passes `keepY` (the
;; VIC-20 and the 64), through <Float::FormatFacAtOffset> with the caller's Y instead of <Float::FormatFac>.
;; Entry:
;;   ToPrintString = Jumps on to <PrintText>, printing the string at Y:A
PrintFac = $BDD7

.endscope

.scope Float continued
.scope PrintFac

;; Prints the string addressed by Y:A through <PrintText>.
;; Also: STROU2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPrintString = $BDDA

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
FormatFac = $BDDD

;; Uses the caller's Y to select the initial output position.
;; Entry:
;;   ExtractDigits = With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits; the PET's TI$
;;     conversion enters here with Y at a time divisor
;; Also: FOUTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FormatFacAtOffset = $BDDF

.endscope

.scope Float continued
.scope FormatFacAtOffset

;; Stores the sign character, a space or a minus.
;; Also: FOUT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSign = $BDE7

;; <Fac> below 1: multiplies by <Float::Billion> and starts the decimal scale at -9.
;; Also: FOUT37 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleUpSmall = $BE00

;; Stores the starting decimal scale in <DigitCount>.
;; Also: FOUT7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetScale = $BE09

;; Compares with <Float::UpperOutputLimit>: equal goes straight to <Float::FormatFacAtOffset::ConvertInteger>,
;; larger divides.
;; Also: FOUT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckUpper = $BE0B

;; Compares with <Float::LowerOutputLimit>: larger rounds.
;; Also: FOUT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckLower = $BE16

;; <Float::MultiplyByTen> and lowers the scale.
;; Also: FOUT38 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUp = $BE21

;; <Float::DivideByTen> and raises the scale.
;; Also: FOUT9 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideDown = $BE28

;; Adds 1/2 (<Float::AddHalf>) to round.
;; Also: FOUT5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RoundHalf = $BE2F

;; <Float::ToLongInteger>, then decides between fixed point and an E exponent from the scale.
;; Also: BIGGES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertInteger = $BE32

;; Sets carry for the subtraction that follows: branched to when the decimal scale is below -10 (the value,
;; rounded to nine digits, is below .01), or fallen into with A = 2, which makes the printed exponent zero
;; (fixed point). A large value goes on to <Float::FormatFacAtOffset::SetExponent> with carry already set.
;; Also: FOUTPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UseExponent = $BE47

;; Stores the printed exponent in <DecimalExponent> (0 means fixed point) and the digits before the point.
;; Also: FOUT6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponent = $BE48

;; No digits before the point: writes '.' and, if needed, '0'.
;; Also: FOUT39 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LeadingPoint = $BE53

;; Saves the buffer position.
;; Also: FOUT16 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePosition = $BE64

;; Starts at the first power of ten.
;; Also: FOUT8 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FirstPower = $BE66

;; With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits. The PET's TI$ conversion
;; enters here with Y at a time divisor.
;; Also: FOUTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtractDigits = $BE68

;; Extracts one decimal digit by repeated addition of an alternating signed power of ten.
;; Also: FOUT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPower = $BE6A

;; A carry with a negative power: keep adding.
;; Also: FOUT41 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Carried = $BE8E

;; Turns the count into the digit (complemented for a positive power).
;; Also: FOUT40 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitFound = $BE90

;; Makes the count a digit character, stores it and writes '.' when the digits before the point are done.
;; Also: FOUTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDigit = $BE97

;; Saves the buffer position and reloads the table offset.
;; Also: STXBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePointer = $BEB2

;; Flips X's bit 7 for the next power's sign; loops until the table (or the TI$ divisors) ends.
;; Also: FOUTCM (M6502)
NextPower = $BEB6

;; Reloads the buffer position.
;; Also: FOULDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitsDone = $BEC4

;; Removes trailing fractional zeroes and an unnecessary decimal point before emitting any exponent.
;; Also: FOUT11 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TrimZeros = $BEC6

;; Writes no exponent for fixed point; otherwise picks its sign.
;; Also: FOUT12 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exponent = $BED3

;; Writes 'E' and the exponent's sign.
;; Also: FOUT14 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreExponentSign = $BEE3

;; Counts the exponent's tens, then writes its two digits and the terminator.
;; Also: FOUT15 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentTens = $BEEF

;; <Fac> is zero: writes '0'.
;; Also: FOUT19 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreZero = $BF04

;; Writes the zero terminator.
;; Also: FOUT17 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Terminate = $BF07

;; Returns Y:A = <NumberBuffer>.
;; Also: FOUT20 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnBuffer = $BF0C

;; The rts.
;; Also: FPWRRT (M6502)
Return = $BF10

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant one half.
;; Also: FHALF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Half = $BF11

.endscope


;; Three zero bytes shared by <Float::Half> and other constants.
;; Also: ZERO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZeroValue = $BF13

.scope Float continued

;; Nine signed, big-endian powers of ten, alternating from -100,000,000 to -1.
;;
;; Repeated addition of these values extracts the nine output digits.
;; Also: FOUTBL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTen = $BF16

;; End of the decimal powers in <Float::PowersOfTen>.
;; Also: FDCEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTenEnd = $BF3A

.endscope


;; The byte that makes the BASIC chip's checksum come out to its page: the root defines <BASIC_ROM_CHECKSUM>.
;; Also: CKSMC0 (BV20), CKSMA0 (BC64)
BasicRomChecksumAdjustment = $BF52

.scope Float continued

;; End of the time-conversion divisors following <Float::PowersOfTenEnd>.
;; Also: TIMEND (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
TimeDivisorsEnd = $BF52

.endscope


;; Unused patch space, filled with $AA, up to `SQR`.
;; Also: PATCHS (BV20, BC64)
PatchSpace = $BF53

.scope Functions continued

;; Takes the square root of <Fac> by raising it to one half.
;; Errors: <Functions::Log> reports an illegal quantity for a negative argument
;; Also: SQR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sqr = $BF71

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
RaiseArg = $BF7B

.endscope

.scope Float continued
.scope RaiseArg

;; Saves the power in <FloatTemporary3>; for a negative base checks the power is whole and takes its parity.
;; Also: FPWRT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonzeroBase = $BF84

;; Copies the argument accumulator to <Fac>, taking its sign from A: positive for a negative base's whole power,
;; so the parity negates the result, and negative for a fractional power, which <Functions::Log> rejects.
;; Then EXP(power * LOG(base)), negated for an
;; odd power.
;; Also: FPWR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TakeLog = $BF9E

.endscope
.endscope

.scope Float continued

;; Negates <Fac> unless its exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: NEGOP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negate = $BFB4

.endscope

.scope Float continued
.scope Negate

;; Returns without changing the result.
;; Also: NEGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $BFBE

.endscope
.endscope

.scope Float continued

;; The five-byte floating-point constant log base 2 of e.
;; Also: LOGEB2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogBase2OfE = $BFBF

;; <Functions::Exp>'s polynomial: degree 7, followed by eight five-byte coefficients in evaluation order.
;; Also: EXPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentialPolynomial = $BFC4

.endscope

.scope Functions continued

;; Computes e raised to <Fac>, returning the result in <Fac>.
;;
;; It multiplies by log2(e), keeps the integer part for scaling and evaluates <Float::ExponentialPolynomial> on the
;; reduced argument. A sufficiently negative argument underflows to zero.
;; Errors: floating-point overflow when the result is too large
;; Also: EXP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exp = $BFED

.endscope

.scope Commodore continued

;; Inherit: <Functions::Exp::ToCheckRange>
;; Also: STOLDX (BC64)
ExpToCheckRange = $BFFD

.endscope

.scope Functions continued
.scope Exp continued

;; Jumps across the gap between the ROMs to <Functions::Exp::CheckRange>.
ToCheckRange = $BFFD

;; Saves the rounding byte, copies <Fac> to the argument accumulator; exponent $88 or more is out of range.
;; Also: STOLD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRange = $E000

;; <Float::ExponentOutOfRange>: the `ERROR_OVERFLOW` error for a large positive argument, zero for a large
;; negative one.
;; Also: GOMLDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OutOfRange = $E00B

;; Takes the integer part (<Functions::Int>) for the power of two and keeps the fraction.
;; Also: EXP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $E00E

;; Exchanges <Fac> and the argument accumulator byte by byte.
;; Also: SWAPLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapLoop = $E01E

.endscope
.endscope

.scope Float continued

;; Evaluates X * P(X squared) for X in <Fac>.
;; In: A = low byte of coefficient table, Y = high byte of coefficient table
;; Out: Fac = polynomial result
;; See: <Float::EvaluatePolynomial>
;; Also: POLYX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateOddPolynomial = $E043

;; Evaluates a polynomial at <Fac> using Horner's method.
;;
;; The table starts with the degree (the number of coefficients minus one), followed by five-byte coefficients
;; from highest power to constant.
;; In: A = low byte of table, Y = high byte of table
;; Out: Fac = polynomial result
;; Also: POLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluatePolynomial = $E059

;; Uses the table already saved in <PolynomialPointer>.
;; Entry:
;;   Done = The shared rts
;; Also: POLY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateStoredPolynomial = $E05D

.endscope

.scope Float continued
.scope EvaluateStoredPolynomial

;; Stores the first coefficient's address.
;; Also: POLY3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetPointer = $E06C

;; Multiplies by the coefficient at Y:A on the first pass, and by x (<FloatTemporary2>) on later ones, and steps
;; to the next coefficient.
;; Also: POLY2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTerm = $E070

;; Adds the coefficient; loops <PolynomialDegree> times.
;; Also: POLY4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddTerm = $E07D

;; Returns the current floating-point result.
;; Also: RANDRT (M6502)
Done = $E08C

.endscope
.endscope

.scope Commodore continued

;; Inherit: <Float::RandomMultiplier>
;; Also: RMULC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomMultiplier = $E08D

.endscope

.scope Float continued

;; Multiplier for <Functions::Rnd>, five bytes.
;; Also: RMULZC (M6502)
RandomMultiplier = $E08D

.endscope

.scope Commodore continued

;; Inherit: <Float::RandomAddend>
;; Also: RADDC (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RandomAddend = $E092

.endscope

.scope Float continued

;; Addend for <Functions::Rnd>, five bytes.
;; Also: RADDZC (M6502)
RandomAddend = $E092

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
Rnd = $E097

.endscope

.scope Functions continued
.scope Rnd

;; Loads <RandomValue>. Without timers, a zero argument returns it unchanged through
;; <Float::EvaluateStoredPolynomial::Done>; otherwise it is multiplied by <Float::RandomMultiplier> and
;; <Float::RandomAddend> is added.
;; Also: QSETNR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $E0BE

;; Swaps the top and bottom mantissa bytes (and the middle two, timer build).
;; Also: RND1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scramble = $E0D3

;; Normalizes and saves the current mantissa.
;; Also: STRNEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeAndSave = $E0E3

;; Stores <Fac> in the floating-point variable addressed by X and Y via <Float::StoreFac>.
;; Also: GMOVMF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToStoreFac = $E0F6

.endscope
.endscope


;; Reports the error a kernal routine returned with carry set, or, for RS-232's moved top of memory, takes the new
;; top and clears the variables as `CLR` does, without closing the files.
;;
;; Error 0, a call the STOP key ended, is reported as BREAK; the kernal's errors 1 to 9 are BASIC's errors of the
;; same numbers.
;; In: A = the kernal's error number, or <KERNAL_MEMORY_TOP_MOVED> with the new top of memory in X/Y
;; Errors: the error numbered A, or BREAK for 0
;; Entry:
;;   ReportCode = reports error A
;; See: <ReportError>, <ClearVariables::AfterClose>
;; Also: EREXIT (BV20, BC64)
ReportKernalError = $E0F9

.scope ReportKernalError

;; Reports error A, taking 0 as BREAK.
;; Also: EREXIX (BV20, BC64)
ReportCode = $E104

;; Reports error X.
;; Also: EREXIY (BV20, BC64)
Report = $E109

.endscope


;; Writes a character to the output channel through <KernalCharacterOut>, reporting its error.
;; In: A = the character
;; Errors: the kernal's, through <ReportKernalError>
;; Also: OUTCH (BV20, BC64)
CheckedCharacterOut = $E10C

;; Reads a character from the input channel through <KernalCharacterIn>, reporting its error.
;; Out: A = the character
;; Errors: the kernal's, through <ReportKernalError>
;; Also: INCHR (BV20, BC64)
CheckedCharacterIn = $E112

;; Makes a logical file the output channel through <KernalSelectOutput>, reporting its error. Where
;; <PRINT_CHANNEL_PATCH> is 1 it calls the kernal through the root's `SelectOutputKeepingA`, which returns with A as
;; it was unless there is an error.
;; In: X = the logical file number
;; Errors: the kernal's, through <ReportKernalError>
;; Also: COOUT (BV20, BC64)
CheckedSelectOutput = $E118

;; Makes a logical file the input channel through <KernalSelectInput>, reporting its error.
;; In: X = the logical file number
;; Errors: the kernal's, through <ReportKernalError>
;; Also: COIN (BV20, BC64)
CheckedSelectInput = $E11E

;; Gets a character from the input channel without waiting, through <KernalGetInput>, reporting its error: `GET`'s
;; character.
;; Out: A = the character, 0 when there is none
;; Errors: the kernal's, through <ReportKernalError>
;; Also: CZGETL (M6502), CGETL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetCharacter = $E124

.scope Statements continued

;; `SYS`: calls machine code at an address, with A, X, Y and the status register loaded from <SysAccumulator>,
;; <SysX>, <SysY> and <SysStatus>, and stores the registers there again when it returns.
;; Errors: TYPE MISMATCH, ILLEGAL QUANTITY for an address outside 0-65535
;; Entry:
;;   Returned = where the called routine's RTS comes back to
;; See: <ConvertToAddress>
;; Also: CSYS (BV20, BC64)
Sys = $E12A

.endscope

.scope Statements continued
.scope Sys

;; The address the called routine's RTS takes, one before <Statements::Sys::Returned>.
;; Also: CSYSRZ (BV20, BC64)
ReturnAddress = $E146

;; Where the called routine returns: keeps the registers for the next `SYS` and for a program to read.
Returned = $E147

.endscope
.endscope

.scope Statements continued

;; `SAVE`: saves the program, from <ProgramStart> to <VariablesStart>, to the file its parameters name.
;; Errors: the kernal's, through <ReportKernalError>; those of <ParseLoadSave>
;; Also: CSAVE (BV20, BC64)
Save = $E156

;; `VERIFY`: compares the program with the file its parameters name, through <Statements::Load>'s code.
;;
;; The `BIT` absolute opcode after its first instruction makes `LOAD`'s first instruction an operand, so it goes on
;; with <LoadVerifyFlag> 1.
;; Errors: VERIFY for a difference; the kernal's, through <ReportKernalError>
;; Also: CVERF (BV20, BC64)
Verify = $E165

;; `LOAD`: loads a program from the file its parameters name, at <ProgramStart> unless the secondary address is
;; nonzero, or, with <LoadVerifyFlag> 1, verifies it.
;;
;; Typed directly, a load sets the program's end, prints READY. and relinks the program. In a program, it puts the
;; text pointer back to the program's start and relinks it, keeping the variables, so that the program runs from
;; its start with the variables it had; the VIC-20 relinks in a patch at the end of its BASIC,
;; `RelinkLoadedProgram`, and the 64 here (<INLINE_LOAD_RELINK>). A verify that matches prints OK, which the code
;; means for direct mode; but it tests the text pointer's low byte, not its page (unlike the load's test), so it
;; prints OK whenever that byte is not 2, in a program too.
;; Errors: LOAD for a status other than the end of the file, VERIFY for a difference; the kernal's, through
;;   <ReportKernalError>
;; Entry:
;;   Return = returns
;; See: <ParseLoadSave>
;; Also: CLOAD (BV20, BC64)
Load = $E168

.endscope

.scope Statements continued
.scope Load

;; Loads or verifies. Commodore's listing has a wait for the STOP key here, commented out.
;; Also: CLD10 (BV20, BC64)
CallLoad = $E16F

;; Returns.
;; Also: CLD20 (BV20, BC64)
Return = $E194

;; A load: any status but the end of the file is an error.
;; Also: CLD50 (BV20, BC64)
Loaded = $E195

;; Jumps to <ReportError> with the error in X: LOAD, or VERIFY for a verify's mismatch.
;; Also: CLD55 (BC64)
ToReportError = $E19E

;; In direct mode, the end of the load is the program's end: sets <VariablesStart>, prints READY. and relinks.
;; Also: CLD60 (BV20, BC64)
CheckDirect = $E1A1

;; In a program: goes back to the program's start and relinks it, keeping the variables.
;; Also: CLD70 (BV20, BC64)
InProgram = $E1B5

.endscope
.endscope

.scope Statements continued

;; `OPEN`: opens the file its parameters describe.
;; Errors: the kernal's, through <ReportKernalError>; those of <ParseOpenClose>
;; Also: COPEN (BV20, BC64)
Open = $E1BE

;; `CLOSE`: closes the logical file its parameter names.
;; Errors: the kernal's, through <ReportKernalError>, where RS-232's moved top of memory is taken as `CLR` takes
;;   it; those of <ParseOpenClose>
;; Entry:
;;   ToReportKernalError = jumps on to <ReportKernalError>
;; Also: CCLOS (BV20, BC64)
Close = $E1C7

.endscope

.scope Statements continued
.scope Close

;; Jumps on to <ReportKernalError>.
;; Also: JERXIT (BV20, BC64)
ToReportKernalError = $E1D1

.endscope
.endscope


;; Parses `LOAD`'s, `SAVE`'s and `VERIFY`'s parameters, an optional name, device and secondary address, and gives
;; them to the kernal: no name, the tape and secondary address 0 unless given.
;; Errors: SYNTAX for a comma with nothing after it, TYPE MISMATCH for a name that is not a string, ILLEGAL
;;   QUANTITY for a number outside 0-255
;; Also: PLSV (BV20, BC64)
ParseLoadSave = $E1D4

;; Reads a comma and the byte after it.
;; Out: X = the byte
;; Errors: SYNTAX without the comma or with nothing after it, ILLEGAL QUANTITY for a number outside 0-255
;; Also: PLSV7 (BV20, BC64)
ParseCommaByte = $E200

;; Returns from its caller, as well as itself, at the end of the statement, so that the parameters not given keep
;; their defaults.
;; Out: A = the current character, when it returns to its caller
;; Entry:
;;   Return = returns
;; Also: PAOC20 (BV20, BC64)
ReturnIfEnd = $E206

.scope ReturnIfEnd

;; Returns.
;; Also: PAOCX (BV20, BC64)
Return = $E20D

.endscope


;; Requires a comma followed by more of the statement.
;; Out: A = the character after the comma
;; Errors: SYNTAX without the comma or at the end of the statement
;; Entry:
;;   Value = requires more of the statement, without a comma
;; Also: PAOC30 (BV20, BC64)
RequireCommaAndValue = $E20E

.scope RequireCommaAndValue

;; Requires more of the statement.
;; Also: PAOC32 (BV20, BC64)
Value = $E211

;; Nothing follows: a syntax error.
;; Also: PAOC40 (BV20, BC64)
Fail = $E216

.endscope


;; Parses `OPEN`'s and `CLOSE`'s parameters, a logical file number, then an optional device, secondary address
;; and name, and gives them to the kernal: no name, the tape, and secondary address 0, or $FF for a device from the
;; screen up, unless given.
;; Out: FileParameter = the logical file number
;; Errors: SYNTAX for a missing file number or a comma with nothing after it, TYPE MISMATCH for a name that is not
;;   a string, ILLEGAL QUANTITY for a number outside 0-255
;; Entry:
;;   Name = evaluates a name and gives it to <KernalSetFileName>
;; Also: PAOC (BV20, BC64)
ParseOpenClose = $E219

.scope ParseOpenClose

;; Gives the file, the device and the default secondary address to the kernal.
;; Also: PAOC5 (BV20, BC64)
SetDevice = $E23F

;; The name, after a comma.
;; Also: PAOC7 (BV20, BC64)
CommaAndName = $E251

;; Evaluates a string and gives it to <KernalSetFileName>.
;; Also: PAOC15 (BV20, BC64)
Name = $E257

.endscope

.scope Functions continued

;; Computes cosine of <Fac> in radians by adding pi/2 and falling into <Functions::Sin>.
;; Also: COS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cos = $E264

;; Computes sine of <Fac> in radians.
;;
;; Division by 2*pi removes whole turns; quadrant identities reduce the remaining fraction for
;; <Float::SinePolynomial>. <TangentSign> records a quadrant change for <Functions::Tan>.
;; Entry:
;;   Reflect = Negates <Fac> (<Float::Negate>)
;; Also: SIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sin = $E26B

.endscope

.scope Functions continued
.scope Sin

;; Negates <Fac> (<Float::Negate>).
;; Also: SIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reflect = $E29D

;; Adds Quarter; restores a negative quadrant's sign.
;; Also: SIN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddQuarter = $E2A0

;; Points Y:A at <Float::SinePolynomial>.
;; Also: SIN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $E2AD

;; Evaluates the odd polynomial addressed by A and Y via <Float::EvaluateOddPolynomial>.
;; Also: GPOLYX (M6502)
ToEvaluateOddPolynomial = $E2B1

.endscope
.endscope

.scope Functions continued

;; Computes tangent of <Fac> in radians as sine divided by cosine.
;;
;; The sine is saved; the cosine is computed from the magnitude of the reduced argument <Functions::Sin> leaves in
;; <FloatTemporary1>, which replaces the input stored there first, and the quadrant sign.
;; Also: TAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Tan = $E2B4

.endscope

.scope Commodore continued

;; Inherit: <Functions::Tan::ToDividePacked>
;; Also: GFDIV (M6502)
ToDividePacked = $E2D9

.endscope

.scope Functions continued
.scope Tan

;; Divides the sine by the cosine through <Float::DividePacked>.
ToDividePacked = $E2D9

;; Continues the cosine calculation using the quadrant sign in A from <Functions::Tan>.
;; Also: COSC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cosine = $E2DC

.endscope
.endscope

.scope Float continued

;; Five-byte floating-point pi/2.
;; Also: PI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HalfPi = $E2E0

;; Five-byte floating-point 2*pi.
;; Also: TWOPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TwoPi = $E2E5

;; Five-byte floating-point one quarter.
;; Also: FR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Quarter = $E2EA

;; <Functions::Sin>'s odd-polynomial table: degree 5 for P and six five-byte coefficients for X * P(X squared).
;; Also: SINCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SinePolynomial = $E2EF

.endscope

.scope Functions continued

;; Computes arctangent of <Fac> in radians.
;;
;; It reduces the magnitude to at most one using atan(x) = pi/2 - atan(1/x), evaluates
;; <Float::ArctangentPolynomial>, then restores the original sign.
;; Also: ATN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Atn = $E30E

.endscope

.scope Functions continued
.scope Atn

;; Pushes the exponent; a magnitude of 1 or more takes the reciprocal (One / <Fac>).
;; Also: ATN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Positive = $E316

;; Evaluates <Float::ArctangentPolynomial> and subtracts from <Float::HalfPi> if the reciprocal was taken.
;; Also: ATN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $E324

;; Negates for a negative argument.
;; Also: ATN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreSign = $E337

;; The rts.
;; Also: ATN4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E33D

.endscope
.endscope

.scope Float continued

;; <Functions::Atn>'s odd-polynomial table: degree 11 for P and twelve five-byte coefficients for X * P(X squared).
;; Also: ATNCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArctangentPolynomial = $E33E

.endscope


;; Warm-starts BASIC, as STOP-RESTORE and BRK do: puts the channels back to the keyboard and screen, resets the
;; stack, turns interrupts on and prints READY.
;; See: <ReadyForCommand>
;; Also: PANIC (BV20, BC64)
WarmStart = $E37B

;; Goes to READY through <ErrorVector>, with X = $80 where an error would have its number, so that a
;; program's handler there sees READY as well as the errors. Commodore's listing of the 64's BASIC names this
;; READY, and the routine it reaches READYX.
;; See: <ReportErrorOrReady>
ReadyThroughErrorVector = $E386

;; The error vector's default: reports the error numbered X, or with bit 7 of X set goes to READY.
;; Commodore's listing of the 64's BASIC names this NERROR, and the error report it reaches NERROX.
;; In: X = the error's number, or <READY_CODE>
;; Errors: the error numbered X
;; See: <ReportError>, <ReadyForCommand>
ReportErrorOrReady = $E38B

.scope ReportErrorOrReady

;; Goes to READY.
;; Also: NREADY (BC64)
ToReady = $E391

.endscope


;; Cold-starts BASIC: sets the RAM vectors, the workspace and the character reader, prints the sign-on and the
;; free bytes, and enters <ReadyForCommand> with the stack reset (on the 64, through `ReadyThroughErrorVector`).
;; See: <InitializeVectors>, <InitializeWorkspace>, <PrintSignOn>
;; Also: INIT (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ColdStart = $E394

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
CharacterReaderTemplate = $E3A2

.scope CharacterReaderTemplate

;; Fetches the current character without first advancing the pointer; a space there is skipped, which does.
;; Also: CHZGOT (M6502)
GetCurrent = $E3A8

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::GetCurrent>
;; Also: CHDGOT (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderGetCurrent = $E3A8

.endscope

.scope CharacterReaderTemplate continued

;; Returns; a colon or anything above it branches here. The seed bytes follow.
;; Also: CHZRTS (M6502)
Done = $E3B9

.endscope

.scope Commodore continued

;; Inherit: <CharacterReaderTemplate::Done>
;; Also: CHDRTS (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CharacterReaderDone = $E3B9

.endscope


;; Sets up the workspace: the `USR` jump (at $00, or the 64's at $0310) and the function jump, the conversion
;; vectors, the character reader and the random seed, the flags, and the bottom and top of BASIC's RAM from the
;; kernal, with a zero before the first line.
;; Out: ProgramStart = the first line's address, one after the kernal's bottom of memory; MemoryTop and
;;   StringsBottom = the kernal's top of memory
;; Also: INITCZ (BV20, BC64)
InitializeWorkspace = $E3BF

.scope InitializeWorkspace

;; Copies the character reader and the random seed to page zero.
;; Also: MOVCHG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacterReader = $E3E2

;; Sets <MemoryTop> and <StringsBottom> from X and Y; nothing branches here, and the label is kept for its old
;; name.
;; Also: USEDEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMemoryTop = $E40E

;; Returns.
;; Also: INIT20 (BV20, BC64)
Return = $E421

.endscope


;; Prints the sign-on and the number of bytes free, and clears the program.
;; See: <EraseProgram>
;; Also: INITMS (BV20, BC64)
PrintSignOn = $E422

;; The RAM vectors' defaults, copied to <ErrorVector> and the five vectors after it: the ROM's own routines.
;; Also: BVTRS (BV20, BC64)
VectorDefaults = $E447

;; Points BASIC's RAM vectors at the ROM's routines.
;; Out: X = $FF
;; Keeps: Y
;; Also: INITV (BV20, BC64)
InitializeVectors = $E453

.scope InitializeVectors

;; Copies the defaults, from the last byte down.
;; Also: INITV1 (BV20, BC64)
CopyVector = $E455

.endscope


;; A byte left as 0: Commodore's listing names it CHKE0, as the VIC-20's does its kernal chip's checksum byte, but the
;; 64's checksum byte is <KernalRomChecksumAdjustment>, after the sign-on.
;; Also: CHKE0 (BC64)
UnusedChecksumByte = $E45F

;; The free-memory count's suffix.
;; Also: WORDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BytesFreeMessage = $E460

;; The sign-on, printed on a cleared screen before the free-memory count.
;; Also: FREMES (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
SignOnMessage = $E473

;; The kernal chip's checksum byte, which sets the 8-bit sum of the chip's bytes: added with each carry into the next
;; byte, 901227-01 and -02 come to $E0, their page; 901227-03 comes to $DF, or $E0 with the last carry added back.
;; Each revision differs, so the byte does; `REVISION` picks it. Commodore's listing has it as a zero.
KernalRomChecksumAdjustment = $E4AC

;; Makes a logical file the output channel through <KernalSelectOutput>, keeping A unless there is an error: the
;; patch Commodore's listing dates 2 July 1982, for `PRINT#`, which the kernal chips 901227-02 and -03 carry. `CMD` and
;; `PRINT#` go on into PRINT with A, the character after the channel's comma.
;; In: X = the logical file number
;; Out: carry = set for an error, with the kernal's error number in A and Y as the kernal's error exit leaves it
;;   (0, or after the message when the kernal's messages are on); without an error, A as it was; X is changed either way
;; Also: PPACH (BC64)
SelectOutputKeepingA = $E4AD

.scope SelectOutputKeepingA

;; Returns.
;; Also: PPACH0 (BC64)
Return = $E4B6

.endscope


;; RND(0) reads the VIA timer registers at offsets 0, 1, 4 and 5.
;; Also: CQHTIM (M6502), CHTIM (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), TIL (K4S79, HVK4)
RandomTimer = $E844

;; Sets which messages the kernal prints: bit 7 of A for the control messages, bit 6 for the errors.
;; Also: SETMSG (BV20, BC64)
KernalSetMessages = $FF90

;; Returns the top of the RAM for BASIC in X/Y, with carry set, or sets it from X/Y, with carry clear.
KernalMemoryTop = $FF99

;; Returns the bottom of the RAM for BASIC in X/Y, with carry set, or sets it from X/Y, with carry clear.
KernalMemoryBottom = $FF9C

;; Returns the status of the last input or output in A.
;; Also: READST (BV20, BC64)
KernalReadStatus = $FFB7

;; Sets the logical file number (A), the device (X) and the secondary address (Y) for OPEN, LOAD and SAVE.
KernalSetFile = $FFBA

;; Sets the file name for OPEN, LOAD and SAVE: A characters at X/Y.
KernalSetFileName = $FFBD

;; Opens the logical file that <KernalSetFile> and <KernalSetFileName> described; carry set on an error, code in A.
KernalOpen = $FFC0

;; Closes logical file A; carry set on an error, code in A.
KernalClose = $FFC3

;; Makes logical file X the input channel; carry set on an error, code in A.
KernalSelectInput = $FFC6

;; Makes logical file X the output channel; carry set on an error, code in A.
KernalSelectOutput = $FFC9

;; Puts input back to the keyboard and output to the screen.
;; Also: CQCCHN (M6502), CCCHN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R), CLSCHN (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20,
;;   BC64)
KernalResetChannels = $FFCC

;; Reads a character from the input channel into A; carry set on an error, code in A.
;; Also: CQINCH (M6502), CINCH (CBM4S79, HV1, HV1R, HV2, HV4, HV4R)
KernalCharacterIn = $FFCF

;; Writes the character in A to the output channel; carry set on an error, code in A.
KernalCharacterOut = $FFD2

;; Loads (A = 0) or verifies (A = 1) the file <KernalSetFile> and <KernalSetFileName> described, at X/Y when the
;; secondary address is 0; returns the end address in X/Y, or carry set on an error, code in A.
KernalLoad = $FFD5

;; Saves memory from the address in the zero-page pair at A up to X/Y; carry set on an error, code in A.
KernalSave = $FFD8

;; Sets the jiffy clock from A (the lowest byte), X and Y (the highest).
;; Also: SETTIM (BV20, BC64)
KernalSetClock = $FFDB

;; Reads the jiffy clock into A (the lowest byte), X and Y (the highest).
;; Also: RDTIM (BV20, BC64)
KernalReadClock = $FFDE

;; Tests the STOP key: zero set while it is down. BASIC calls it through <CheckStop>.
KernalTestStopKey = $FFE1

;; Gets a character from the input channel without waiting, 0 when there is none; carry set on an error, code in A.
;; BASIC calls it through <GetCharacter>.
KernalGetInput = $FFE4

;; Forgets every open file and resets the channels.
;; Also: CQCALL (M6502), CCALL (CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KernalCloseAll = $FFE7

;; Reads the cursor's row and column into X and Y, with carry set, or moves the cursor there, with carry clear.
;; Also: PLOT (BV20, BC64)
KernalPlot = $FFF0

;; Returns the address of the I/O in X/Y: the VIC-20's first VIA, or the 64's CIA 1.
;; Also: RDBAS (BV20, BC64)
KernalIoBase = $FFF3

