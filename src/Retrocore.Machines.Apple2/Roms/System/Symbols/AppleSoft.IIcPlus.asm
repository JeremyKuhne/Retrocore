; rom: $D000-$F7FF sha256=21313058e2b54474376eb418b1cf08fa4d0f65f49d0c111d870597af332e8141
; rom: $D000-$F7FF sha256=6d4635182d5e6e4269a0b93a11983f859b8cbd7eb26d96fdb71c18b8fc6707ea
; rom: $D000-$F7FF sha256=6d4635182d5e6e4269a0b93a11983f859b8cbd7eb26d96fdb71c18b8fc6707ea
; rom: $D000-$F7FF sha256=6d4635182d5e6e4269a0b93a11983f859b8cbd7eb26d96fdb71c18b8fc6707ea
; rom: $D000-$F7FF sha256=772afb62b6a0398128ab0ac93668154b70b7470f96bda310ceed9fa59883cb85
; data: $D000-$D364
; data: $D90F-$D911
; data: $D97B-$D97B
; data: $D9A5-$D9A5
; data: $DB59-$DB59
; data: $DBE8-$DBE8
; data: $DCDF-$DCF8
; data: $DD6B-$DD6B
; data: $DD85-$DD85
; data: $DE9E-$DE9E
; data: $DEBA-$DEBA
; data: $DEBD-$DEBD
; data: $DF5F-$DF5F
; data: $E006-$E006
; data: $E09A-$E09B
; data: $E0FE-$E101
; data: $E198-$E198
; data: $E30D-$E30D
; data: $E913-$E940
; data: $EA1A-$EA1A
; data: $EA50-$EA54
; data: $EB20-$EB20
; data: $ED0A-$ED18
; data: $EE64-$EE8C
; data: $EEDB-$EF08
; data: $EFA6-$EFAD
; data: $F066-$F09D
; data: $F0CE-$F10A
; data: $F123-$F127
; data: $F231-$F231
; data: $F24E-$F24E
; data: $F26E-$F26E
; data: $F504-$F504
; data: $F5B2-$F5CA
; data: $F6F6-$F6FD
; data: $F7D1-$F7D1
;; The names of the Apple IIc's AppleSoft II, ROM version 5 (the IIc Plus) and 4 and 3 and 0 and 255, $D000-$F7FF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../IIeEquates.asm"

;; <InputMode> for `INPUT`: the values come from the line the user types.
INPUT_MODE_INPUT = 0

;; The ASCII code of Control-C, which <HandleBreak> compares A with for the shared STOP code, and <Statements::Input>
;; tests an input line's first character for.
CONTROL_C = 3

;; The number of `HCOLOR=` colors.
HIGH_RES_COLORS = 8

;; The column at or past which PRINT's comma starts a new line instead of moving to the next zone.
COMMA_NEWLINE_COLUMN = 24

;; The first high-resolution page's high byte.
HIGH_RES_PAGE1 = 32

;; The 40-column limit <CompareCommaColumn> compares the column with: 40 less 7.
COMMA_LIMIT_40 = 33

;; Low-resolution columns; a column must be below it, but in double low resolution.
LOW_RES_COLUMNS = 40

;; <InverseMask> for inverse text: bits 6 and 7 cleared.
INVERSE_MASK_INVERSE = 63

;; <FlashMask> for flashing text: bit 6 set on printable characters.
FLASH_MASK_FLASH = 64

;; The second high-resolution page's high byte.
HIGH_RES_PAGE2 = 64

;; <InputMode> for `GET`: bit 6 set, one character from the keyboard.
INPUT_MODE_GET = 64

;; The 80-column limit <CompareCommaColumn> compares the column with: 80 less 7.
COMMA_LIMIT_80 = 73

;; Double low-resolution columns, on the IIc and the Apple IIgs.
DOUBLE_LOW_RES_COLUMNS = 80

;; What a first coordinate must be below: it may be a double low-resolution column.
FIRST_COORDINATE_LIMIT = 80

;; What a second coordinate must be below. The IIc takes a column there too, the second end of an `HLIN`. `HLIN` and
;; `VLIN` check their rows after that, but `PLOT` and `SCRN(` let the IIc's rows through up to 79.
SECOND_COORDINATE_LIMIT = 80

;; <InverseMask> for flashing text: bit 7 cleared.
INVERSE_MASK_FLASH = 127

;; The token of `END`, the first statement token.
;; Also: ENDTK (M6502)
TOKEN_END = 128

;; <InputMode> for `READ`: bit 7 set, the values come from `DATA` statements.
;;
;; It is also the opcode of `TYA`. Where the input buffer is in page zero, `READ` ends in an `LDA` immediate opcode
;; that takes <AssignInputList>'s `TYA` as its operand, so `READ` loads this mode and the `TYA` never runs for it.
INPUT_MODE_READ = 152

;; The token of `REM`.
;; Also: REMTK (M6502)
TOKEN_REM = 178

;; High-resolution rows; a row must be below it.
HIGH_RES_ROWS = 192

;; The token of `THEN`.
;; Also: THENTK (M6502)
TOKEN_THEN = 196

;; The longest line AppleSoft keeps from the Monitor's input: the buffer, less the zero that ends the line.
INPUT_LINE_LIMIT = 239

;; <InverseMask> for normal text: every bit kept.
INVERSE_MASK_NORMAL = 255

;; High-resolution columns; a column must be below it.
HIGH_RES_COLUMNS = 280

;; Where a program starts: the zero before its first line; the first line follows it at $0801. The RAM probe starts
;; on the page after it.
PROGRAM_ORIGIN = 2048

;; Microsoft build's RAM origin.
;; Also: RAMLOC (M6502)
RAM_ORIGIN = 10752

;; Microsoft build's ROM origin.
;; Also: ROMLOC (M6502)
ROM_ORIGIN = 53248

;; Page-zero restart jump, initialized to `MAIN`.
;; Also: START (M6502, ASTIL)
RestartJump = $00

;; Page-zero jump initialized to <PrintText>.
;; Also: RDYJSR (M6502, ASTIL)
PrintStringJump = $03

;; Page-zero vector for floating-point to signed-integer conversion.
;; Also: ADRAYI (M6502, ASTIL)
FloatToIntegerVector = $06

;; Page-zero vector for signed-integer to floating-point conversion.
;; Also: ADRGAY (M6502, ASTIL)
IntegerToFloatVector = $08

;; Writable jump vector used by `USR`.
;; Also: USRPOK (M6502, ASTIL)
UserVector = $0A

;; Delimiter character, shared with <SmallInteger>.
;; Also: CHARAC (M6502, ASTIL)
Delimiter = $0D

;; One-byte integer result, sharing <Delimiter>.
;; Also: INTEGR (M6502)
SmallInteger = $0D

;; Second delimiter character.
;; Also: ENDCHR (M6502, ASTIL)
EndDelimiter = $0E

;; General counter.
;; Also: COUNT (M6502, ASTIL)
Counter = $0F

;; Array-dimensioning flag: set while `DIM` is defining arrays.
;; Also: DIMFLG (M6502, ASTIL), KIMY (M6502)
Dimensioning = $10

;; Value-type flag, negative for a string and clear for a number.
;; Also: VALTYP (M6502, ASTIL)
ValueType = $11

;; Integer-variable type flag.
;; Also: INTFLG (M6502, ASTIL)
IntegerType = $12

;; String allocation and garbage-collection flag, sharing <TokenizeState>.
;; Also: GARBFL (M6502, ASTIL)
CollectionState = $13

;; Tokenizer flag suppressing reserved-word recognition in `DATA`, shared with <CollectionState>.
;; Also: DORES (M6502)
TokenizeState = $13

;; Flag suppressing subscripted-variable recognition for `FOR` and user functions.
;; Also: SUBFLG (M6502, ASTIL)
SubscriptMode = $14

;; Distinguishes `INPUT` from `READ`.
;; Also: INPFLG (M6502, ASTIL)
InputMode = $15

;; Relation-operation mask, sharing <TangentSign>.
;; Also: DOMASK (M6502)
RelationMask = $16

;; Tangent sign scratch, shared with <RelationMask>.
;; Also: TANSGN (M6502, ASTIL)
TangentSign = $16

;; Low byte of the shape or hi-res clear pointer.
;; Also: SHAPEL (UNKN), SHAPE (ASTIL)
ShapePointer = $1A

;; High byte of <ShapePointer>.
;; Also: SHAPEH (UNKN)
ShapePointerHigh = $1B

;; Hi-res color byte being drawn.
;; Also: HCOLR2 (UNKN), HCOLOR1 (ASTIL)
HighResColorByte = $1C

;; Hi-res line step count.
;; Also: HCOUNT (UNKN), COUNTH (ASTIL)
HighResLineCount = $1D

;; The aliases for Apple's, Microsoft's and the overlay's names. Code uses the definitions' own names; these exist for
;; the old names.
.scope AppleSoft

;; Inherit: <::WindowWidth>
;; Also: WNDWDT (UNKN)
WindowWidth = $21

.endscope


;; BASIC's name for the Monitor's cursor column, <CursorColumn>.
;; Also: TRMPOS (M6502)
TerminalPosition = $24

;; Inherit: <Monitor:CV>
CV = $25

.scope HighRes

;; The address of the screen byte the cursor is in: the Monitor's <::LowResBase>, which the engine borrows.
;; Also: HBAS (ASTIL)
ByteAddress = $26

;; The address's high byte: the Monitor's <::LowResBaseHigh>.
ByteAddressHigh = $27

;; The pixel mask: the Monitor's <::PlotColor>, which the engine borrows for the bit of the pixel in its byte.
PixelMask = $30

.endscope

.scope AppleSoft continued

;; Inherit: <::PromptCharacter>
;; Also: CQPRMP (M6502)
PromptCharacter = $33

.endscope


;; Two-byte line number during input, shared with <PokeAddress>.
;; Also: LINNUM (M6502, ASTIL)
LineNumber = $50

;; Two-byte `POKE` address scratch, sharing <LineNumber>.
;; Also: POKER (M6502)
PokeAddress = $50

;; Page-zero pointer to the next free temporary string descriptor.
;; Also: TEMPPT (M6502)
NextTemporary = $52

;; Two-byte pointer to the last-used temporary descriptor.
;; Also: LASTPT (M6502, ASTIL)
LastTemporary = $53

;; Three consecutive three-byte temporary string descriptors.
;; Also: TEMPST (M6502, ASTIL)
TemporaryDescriptors = $55

;; Two-byte index scratch.
;; Also: INDEX1 (M6502), INDEX (M6502, ASTIL)
Pointer1 = $5E

;; Second two-byte index scratch.
;; Also: INDEX2 (M6502, ASTIL)
Pointer2 = $60

;; High byte of multiplication or division result scratch.
;; Also: RESHO (M6502), RESULT (AS82), RES (ASTIL)
Result1 = $62

;; Next byte of multiplication or division result scratch.
;; Also: RESMOH (M6502)
Result2 = $63

;; Multiplication addend scratch, sharing <Result3>.
;; Also: ADDEND (M6502)
Addend = $64

;; Middle byte of result scratch, shared with <Addend>.
;; Also: RESMO (M6502)
Result3 = $64

;; Low byte of multiplication or division result scratch.
;; Also: RESLO (M6502)
Result4 = $65

;; Two-byte pointer to the first program line.
;; Also: TXTTAB (M6502), TEXTAB (ASTIL)
ProgramStart = $67

;; Two-byte pointer to the simple variables after the program.
;; Also: VARTAB (M6502, ASTIL)
VariablesStart = $69

;; Two-byte pointer to the first array after the simple variables.
;; Also: ARYTAB (M6502, ASTIL)
ArraysStart = $6B

;; Two-byte pointer to the end of array and simple-variable storage.
;; Also: STREND (M6502, ASTIL)
ArraysEnd = $6D

;; Two-byte pointer to the bottom of allocated string space.
;; Also: FRETOP (M6502, ASTIL)
StringsBottom = $6F

;; Two-byte pointer to a newly allocated string.
;; Also: FRESPC (M6502, ASTIL)
NewString = $71

;; Two-byte upper limit of BASIC's string storage.
;; Also: MEMSIZ (M6502, ASTIL)
MemoryTop = $73

;; Two-byte current line number; its high byte is $FF for direct execution.
;; Also: CURLIN (M6502, ASTIL, AS82)
CurrentLine = $75

;; Two-byte saved line number for `CONT`.
;; Also: OLDLIN (M6502, ASTIL)
StoppedLine = $77

;; Two-byte saved text pointer for `CONT`.
;; Also: OLDTXT (M6502, ASTIL)
StoppedText = $79

;; Two-byte line number of the current `DATA` statement.
;; Also: DATLIN (M6502, ASTIL)
DataLine = $7B

;; Two-byte pointer into `DATA` for `READ`.
;; Also: DATPTR (M6502, ASTIL, AS82)
DataPointer = $7D

;; Two-byte pointer into input for `INPUT` or `READ`.
;; Also: INPPTR (M6502, ASTIL)
InputPointer = $7F

;; Two-byte encoded variable name.
;; Also: VARNAM (M6502, ASTIL)
VariableName = $81

;; Power-of-ten table pointer for numeric output, sharing <VariablePointer>.
;; Also: FDECPT (M6502)
PowerTablePointer = $83

;; Two-byte pointer to a variable's value, shared with <PowerTablePointer>.
;; Also: VARPNT (M6502, ASTIL)
VariablePointer = $83

;; Two-byte `FOR` or assignment variable pointer, shared with <ListOffset> and `WAIT` masks.
;; Also: FORPNT (M6502, ASTIL, AS82)
AssignedVariable = $85

;; `LIST`'s saved index into the line it is listing, sharing <AssignedVariable>.
;; Also: LSTPNT (M6502)
ListOffset = $85

;; `WAIT` AND mask, sharing the first byte of <AssignedVariable>.
;; Also: ANDMSK (M6502)
WaitAndMask = $85

;; `WAIT` exclusive-OR mask, sharing the second byte of <AssignedVariable>.
;; Also: EORMSK (M6502)
WaitXorMask = $86

;; Two-byte pointer to an <OperatorTable> entry, shared with <VariableListPointer>.
;; Also: OPPTR (M6502, ASTIL), LASTOP (AS82)
OperatorPointer = $87

;; Two-byte variable-text pointer, sharing <OperatorPointer>.
;; Also: VARTXT (M6502)
VariableListPointer = $87

;; Current relational-operator mask.
;; Also: OPMASK (M6502, ASTIL)
OperatorMask = $89

;; Two-byte garbage-collection pointer, sharing <FunctionPointer>.
;; Also: GRBPNT (M6502)
CollectorPointer = $8A

;; Packed floating-point temporary, sharing <FunctionPointer>.
;; Also: TEMPF3 (M6502)
FloatTemporary3 = $8A

;; Two-byte function-definition pointer, shared with <CollectorPointer> and <FloatTemporary3>.
;; Also: DEFPNT (M6502, ASTIL), TEMP3 (ASTIL)
FunctionPointer = $8A

;; Two-byte pointer to a string descriptor.
;; Also: DSCPNT (M6502, ASTIL), DSCPTR (AS82)
DescriptorPointer = $8C

;; Garbage collector's descriptor size scratch, sharing <OutputSuppressed>.
;; Also: FOUR6 (M6502, ASTIL)
CollectorStep = $8F

;; Output-suppression flag in the Microsoft source, sharing <CollectorStep>.
;; Also: CNTWFL (M6502)
OutputSuppressed = $8F

;; Writable page-zero jump instruction; the function dispatcher stores its target in the next two bytes.
;; Also: JMPER (M6502, ASTIL), JMPADRS (AS82)
FunctionJump = $90

;; The string collector's descriptor-offset scratch, sharing the first operand byte of <FunctionJump>.
;; Also: SIZE (M6502)
CollectorOffset = $91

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
UnshiftedExtension = $92

.endscope


;; The second operand byte of <FunctionJump>, which the floating-point code borrows: while adding, the extension
;; (rounding) byte of the operand that is not shifted, the shifted one's being in <FacExtension>; `EXP` keeps its
;; rounding byte here.
;; Also: OLDOV (M6502), EXTRASY (AS82)
FunctionJumpHigh = $92

;; The handlers of BASIC's functions, each named for its keyword, which the function table dispatches to.
.scope Functions
.scope Exp

;; Where <Functions::Exp> keeps the product's rounding byte while it splits off the integer part. The byte is
;; <FunctionJumpHigh>, which Microsoft's source names OLDOV here too.
RoundingByte = $92

.endscope
.endscope


;; Packed floating-point temporary overlapping transfer scratch.
;; Also: TEMPF1 (M6502, ASTIL), TEMP1 (ASTIL)
FloatTemporary1 = $93

;; Two-byte array-building pointer, sharing <DestinationEnd>.
;; Also: ARYPNT (M6502)
ArrayPointer = $94

;; Two-byte end of the destination block for <MoveRangeUp>, shared with <ArrayPointer>.
;; Also: HIGHDS (M6502, ASTIL, AS82), ARRYPT (ASTIL)
DestinationEnd = $94

;; Two-byte end of the source block for <MoveRangeUp>.
;; Also: HIGHTR (M6502, ASTIL)
SourceEnd = $96

;; Packed floating-point temporary overlapping transfer scratch.
;; Also: TEMPF2 (M6502, ASTIL), TEMP2 (ASTIL)
FloatTemporary2 = $98

;; Transfer scratch, shared with decimal-conversion scratch <DigitCount>.
;; Also: LOWDS (M6502, ASTIL)
DestinationStart = $99

;; Decimal digit-count scratch, sharing <DestinationStart>.
;; Also: DECCNT (M6502)
DigitCount = $99

;; Decimal exponent scratch, sharing <DestinationStart>+1.
;; Also: TENEXP (M6502)
DecimalExponent = $9A

;; Two-byte garbage-collection pointer, sharing <SourceStart>.
;; Also: GRBTOP (M6502)
CollectorTop = $9B

;; Decimal-point flag, sharing <SourceStart>.
;; Also: DPTFLG (M6502)
DecimalPointSeen = $9B

;; Two-byte start of the source block for <MoveRangeUp>, shared with <CollectorTop>.
;; Also: LOWTR (M6502, ASTIL)
SourceStart = $9B

;; Decimal exponent sign flag, sharing <SourceStart>+1.
;; Also: EXPSGN (M6502, AS82)
ExponentSign = $9C

;; Floating-point accumulator, also descriptor scratch <NewDescriptor>.
;; Also: FAC (M6502, ASTIL)
Fac = $9D

;; Floating-point accumulator exponent.
;; Also: FACEXP (M6502)
FacExponent = $9D

;; Temporary string descriptor built in <Fac>.
;; Also: DSCTMP (M6502, ASTIL)
NewDescriptor = $9D

;; High mantissa byte of <Fac>.
;; Also: FACHO (M6502)
FacMantissa1 = $9E

;; Second mantissa byte of <Fac>.
;; Also: FACMOH (M6502)
FacMantissa2 = $9F

;; Integer conversion scratch, sharing <FacMantissa3>.
;; Also: INDICE (M6502)
ArrayIndex = $A0

;; Third mantissa byte of <Fac>, shared with <ArrayIndex>.
;; Also: FACMO (M6502)
FacMantissa3 = $A0

;; Low mantissa byte of <Fac>.
;; Also: FACLO (M6502)
FacMantissa4 = $A1

;; Unpacked sign of <Fac>.
;; Also: FACSGN (M6502, AS82)
FacSign = $A2

;; The sign of the number being read: set by a leading minus, tested to negate it at the end. Shared with
;; <PolynomialDegree>.
;; Also: SGNFLG (M6502), SNGFLG (ASTIL)
InputSign = $A3

;; Polynomial degree counter, sharing <InputSign>.
;; Also: DEGREE (M6502)
PolynomialDegree = $A3

;; The fill byte for whole-byte right shifts: 0, or $FF to extend a sign.
;; Also: BITS (M6502, ASTIL)
ShiftFill = $A4

;; Floating-point argument exponent.
;; Also: ARGEXP (M6502), ARG (ASTIL)
ArgExponent = $A5

;; High mantissa byte of the floating-point argument.
;; Also: ARGHO (M6502)
ArgMantissa1 = $A6

;; Second mantissa byte of the floating-point argument.
;; Also: ARGMOH (M6502)
ArgMantissa2 = $A7

;; Third mantissa byte of the floating-point argument.
;; Also: ARGMO (M6502)
ArgMantissa3 = $A8

;; Low mantissa byte of the floating-point argument.
;; Also: ARGLO (M6502)
ArgMantissa4 = $A9

;; Unpacked sign of the floating-point argument.
;; Also: ARGSGN (M6502)
ArgSign = $AA

;; Arithmetic result-sign scratch, shared with <StringPointer>.
;; Also: ARISGN (M6502)
ResultSign = $AB

;; Two-byte string or descriptor pointer, sharing <ResultSign>.
;; Also: STRNG1 (M6502, ASTIL)
StringPointer = $AB

;; Floating-point accumulator overflow byte.
;; Also: FACOV (M6502)
FacExtension = $AC

;; Two-byte linear array index, sharing <NumberBufferPointer>.
;; Also: CURTOL (M6502)
LinearIndex = $AD

;; Two-byte pointer into the numeric output buffer, shared with <TokenizePointer>, <SecondStringPointer>,
;; <PolynomialPointer> and <LinearIndex>.
;; Also: FBUFPT (M6502, ASTIL)
NumberBufferPointer = $AD

;; Two-byte polynomial-coefficient pointer, sharing <NumberBufferPointer>.
;; Also: POLYPT (M6502)
PolynomialPointer = $AD

;; Two-byte string or descriptor pointer, sharing <NumberBufferPointer>.
;; Also: STRNG2 (M6502)
SecondStringPointer = $AD

;; Two-byte tokenizer buffer pointer, sharing <NumberBufferPointer>.
;; Also: BUFPTR (M6502)
TokenizePointer = $AD

;; Two-byte saved program end.
;; Also: PRGEND (ASTIL, AS82)
ProgramEnd = $AF

;; Page-zero character-fetch entry copied from <CharacterReaderTemplate>.
;; Also: CHRGET (M6502, ASTIL, ASRM78)
GetNextCharacter = $B1

;; Page-zero entry to fetch the current character without first incrementing <TextPointer>; it skips spaces.
;; Also: CHRGOT (M6502, ASTIL)
GetCurrentCharacter = $B7

;; Two-byte operand of the load in <GetCurrentCharacter>, the current text pointer.
;; Also: TXTPTR (M6502)
TextPointer = $B8

;; Character classification entry in the page-zero <GetNextCharacter> code.
;; Also: QNUM (M6502)
ClassifyCharacter = $BE

;; Return in the page-zero <GetNextCharacter> code.
;; Also: CHRRTS (M6502)
CharacterReaderReturn = $C8

;; Five-byte floating-point random-number state.
;; Also: RNDX (M6502, ASTIL)
RandomValue = $C9

;; Two-byte hi-res line X distance.
;; Also: HGRDX (UNKN), DX (ASTIL)
HighResDeltaX = $D0

;; Hi-res line Y distance.
;; Also: HGRDY (UNKN), DY (ASTIL)
HighResDeltaY = $D2

;; Hi-res line quadrant.
;; Also: HGRQUA (UNKN), QDRNT (ASTIL)
HighResQuadrant = $D3

;; Hi-res line error term.
;; Also: HGRE (UNKN)
HighResError = $D4

;; Run-only flag; bit 7 prevents listing and editing.
;; Also: LOCK (UNKN), RNONLY (ASTIL)
RunOnly = $D6

;; `ONERR` flag; bit 7 indicates an active handler.
;; Also: ERRFLG (ASTIL, AS82)
OnErrorActive = $D8

;; Two-byte line number of the last error.
;; Also: ERRLIN (ASTIL, AS82)
ErrorLine = $DA

;; Two-byte text pointer at the last error.
;; Also: ERRPOS (ASTIL, AS82)
ErrorText = $DC

;; Last error code.
;; Also: ERRNUM (ASTIL, AS82)
ErrorCode = $DE

;; Stack pointer at the last error.
;; Also: ERRSTK (ASTIL), NXDIM (AS82)
ErrorStack = $DF

;; Two-byte current hi-res X coordinate.
;; Also: HGRX (UNKN), XO (ASTIL)
HighResX = $E0

;; Current hi-res Y coordinate.
;; Also: HGRY (UNKN), YO (ASTIL)
HighResY = $E2

;; Hi-res color byte.
;; Also: HCOLR1 (UNKN)
HighResColor = $E4

;; Hi-res byte index in the row.
;; Also: HNDX (ASTIL)
HighResByteIndex = $E5

;; Hi-res page high byte, $20 or $40.
;; Also: HPAG (ASTIL)
HighResPage = $E6

;; Shape scale.
;; Also: HSCALE (UNKN)
ShapeScale = $E7

;; Two-byte shape-table address.
;; Also: SHPTBL (UNKN), SHAPX (ASTIL)
ShapeTable = $E8

;; Shape collision count.
;; Also: COLCNT (UNKN), COLLSN (ASTIL)
CollisionCount = $EA

;; Lo-res plotting scratch.
;; Also: FIRST (ASTIL)
LowResFirst = $F0

;; Output delay, represented as 256 minus `SPEED`.
;; Also: SPEEDZ (UNKN), SPDBYT (ASTIL)
OutputDelay = $F1

;; `TRACE` flag, enabled when bit 7 is set.
;; Also: TRCFLG (UNKN), TRFLAG (ASTIL)
TraceMode = $F2

;; Flashing text mask.
;; Also: FLASHB (UNKN), ORMASK (ASTIL)
FlashMask = $F3

;; Two-byte text pointer saved for `RESUME`.
;; Also: TXTPSV (UNKN), ERRTO (ASTIL)
OnErrorText = $F4

;; Two-byte line number saved for `RESUME`.
;; Also: CURLSV (UNKN)
OnErrorLine = $F6

;; Stack pointer saved before a statement.
;; Also: REMSTK (ASTIL)
StatementStack = $F8

;; Shape rotation.
;; Also: HROT (UNKN), ROTBYT (ASTIL)
ShapeRotation = $F9

;; Low byte immediately preceding <NumberBuffer> at the page boundary.
;; Also: LOFBUF (M6502)
NumberBufferPrefix = $FF

;; Numeric output buffer in page one, below the stack.
;; Also: FBUFFR (M6502, ASTIL)
NumberBuffer = $0100

;; The 6502's stack, page one.
Stack = $0100

.scope AppleSoft continued

;; Inherit: <::InputBuffer>
;; Also: BUF (M6502, ASTIL)
InputBuffer = $0200

.endscope


;; Writable jump vector for the & statement.
;; Also: AMPERV (UNKN)
AmpersandJump = $03F5

;; The 80-column firmware's state that AppleSoft reads.
.scope EightyColumns

;; Inherit: <Firmware:EightyColumns::CursorColumn>
;; Also: OURCH (IIEROM82, IIETRM85)
CursorColumn = $057B

.endscope

.scope AppleSoft continued

;; Inherit: <::InternalCxRomOff>
;; Also: SETSLO (UNKN)
InternalCxRomOff = $C006

;; Inherit: <::InternalCxRomOn>
;; Also: SETINT (UNKN)
InternalCxRomOn = $C007

;; Inherit: <::Columns80State>
;; Also: RD80VI (UNKN)
Columns80State = $C01F

.endscope


;; Bit 7 is 0 while double high resolution, or double low resolution, is on. The IIc answers at every odd address from
;; $C079 to $C07F, of which the Technical Reference Manual gives $C07F, RdDHiRes. A read also clears the vertical
;; blank's interrupt and starts the paddle timers.
DoubleHighResState = $C079

;; Handler addresses minus one for the 64 statements, indexed by token $80-$BF.
;;
;; <DispatchStatement> pushes the high and low bytes and returns through <GetNextCharacter>; the RTS increments the
;; stacked address before entering the handler. `HOME` enters the Monitor and & enters the RAM vector <AmpersandJump>.
;; Also: STMDSP (M6502)
StatementTable = $D000

;; Addresses of the functions in token order, from `SGN` through `MID$`.
;;
;; Unlike <StatementTable>, these words are the actual entry addresses. The SCRN( entry goes to <ReportError>; its
;; special handling is elsewhere in expression evaluation. `USR` enters the writable <UserVector> vector.
;; Also: FUNDSP (M6502)
FunctionTable = $D080

;; Operator precedence bytes and handler addresses, in the order of tokens + through OR.
;;
;; Each entry is one precedence byte followed by a little-endian handler address minus one. The evaluator
;; stacks that address for RTS dispatch. Higher precedence binds more tightly; the following entries provide
;; unary negation, NOT and the shared relational handler.
;; Also: OPTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OperatorTable = $D0B2

.scope OperatorTable

;; Precedence and handler address minus one for unary negation.
;; Also: NEGTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negation = $D0C7

;; Precedence and handler address minus one for NOT.
;; Also: NOTTAB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Not = $D0CA

;; Precedence and handler address minus one for relational comparisons.
;; Also: PTDORL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Relation = $D0CD

.endscope


;; Reserved-word spellings in token order, starting at $80 and ending with a zero byte.
;;
;; Each spelling has bit 7 set on its last character; the preceding characters have bit 7 clear. The token
;; is $80 plus the spelling's index, not its offset in this variable-length table. Ordering matters when one
;; spelling is a prefix of another. `REM`, `DATA` and quoted text have special treatment during tokenization.
;;
;; Microsoft's source counts the token values here, and the error offsets below, with an assembly-time variable,
;; Q; this table writes each token's value and computes each offset.
;; Also: RESLST (M6502)
ReservedWords = $D0D0

;; Error messages addressed by the ERROR_* constants' byte offsets.
;;
;; Each message ends in a character with bit 7 set. <ReportError> prints until that byte, then appends <ErrorSuffix>;
;; all offsets fit in one byte.
;; Also: ERRTAB (M6502)
ErrorMessages = $D260

;; Error suffix: a space, `ERROR`, a bell and a zero terminator.
;; Also: ERR (M6502)
ErrorSuffix = $D350

;; Line-number introduction: a space, IN, a space and a zero terminator.
;; Also: INTXT (M6502)
LineNumberPrefix = $D358

;; Break message: carriage return, `BREAK`, a bell and a zero terminator.
;; Also: BRKTXT (M6502)
BreakMessage = $D35D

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
FindForFrame = $D365

.scope FindForFrame

;; Stops at a frame not marked `TOKEN_FOR`; a zero <AssignedVariable> high byte adopts this frame's variable.
;; Also: FFLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextFrame = $D36A

;; Compares the frame's variable pointer with <AssignedVariable>.
;; Also: CMPFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $D37F

;; Adds `FOR_FRAME_SIZE` to X, modulo 256, and loops unless X is then exactly 0.
;; Also: ADDFRS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipFrame = $D38B

;; Returns.
;; Also: FFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D392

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
MoveRangeUp = $D393

.scope MoveRangeUp

;; Copies without the space check or updating <ArraysEnd>.
;; Also: BLTUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unchecked = $D39A

;; Lowers <DestinationEnd> by the partial-page length.
;; Also: BLT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDestination = $D3B7

;; (<SourceEnd>),y to (<DestinationEnd>),y.
;; Also: BLTLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyByte = $D3C3

;; Dey; loop; then copies offset 0.
;; Also: MOREN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $D3C7

;; Steps both high bytes down a page; X pages.
;; Also: DECBLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $D3CE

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
CheckStack = $D3D6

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
CheckFreeMemory = $D3E3

.scope CheckFreeMemory

;; Pushes A, Y and nine scratch bytes, calls <Strings::CollectGarbage>.
;; Also: TRYMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $D3ED

;; Pushes <FloatTemporary1>+x for x = 9 down to 1.
;; Also: REASAV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveScratch = $D3F1

;; Pulls the nine bytes back after collection.
;; Also: REASTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreScratch = $D3FC

;; Returns.
;; Also: REARTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D40F

.endscope


;; Reports an `OUT OF MEMORY` error: loads its offset and falls into <ReportError>.
;; Also: OMERR (M6502)
ReportOutOfMemory = $D410

;; Passes the error to an active `ONERR` handler, or prints it and returns to the command loop.
;;
;; The high bit marks the last character of each message in <ErrorMessages>. After the message, <ResetStack> clears
;; execution state and the line number is printed unless the error occurred in direct mode.
;; In: X = the message's offset in <ErrorMessages>
;; Also: ERROR (M6502, ASTIL)
ReportError = $D412

.scope ReportError

;; No `ONERR` handler is active: starts a new line and prints the question mark.
;; Also: ERROR1 (UNKN), DOERRMSG (AS82)
PrintMessage = $D419

;; Prints the message's characters until the one with bit 7 set, then falls into <ReportError::AddErrorSuffix>.
;; Also: GETERR (M6502)
NextCharacter = $D41F

;; Resets execution state and loads the address of <ErrorSuffix>, then falls into <ReportMessage>; the message loop
;; falls here at the message's last character.
;; Also: TYPERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4)
AddErrorSuffix = $D42A

.endscope


;; Prints the message at A/Y and the current line number unless execution is direct, then falls into the vendor's
;; <ReadyForCommand>.
;; In: A = message address low byte, Y = message address high byte
;; See: <ReportError>, <Statements::Stop>, <PrintText>, <Float::PrintInLineNumber>, <ReadyForCommand>
;; Also: ERRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReportMessage = $D431

;; Prompts for a command, then runs a direct statement or inserts, replaces or deletes a numbered line.
;;
;; Editing an existing line first closes the gap. A replacement opens space with <MoveRangeUp>, then the program is
;; relinked and variables and execution state are reset. An empty numbered line deletes the old line.
;; See: <InputLine::WithPrompt>, <Tokenize>, <FindLine>, <LinkProgram>
;; Also: MAIN (M6502)
CommandLoop = $D43C

;; Where errors, `END` and `STOP` return: AppleSoft prints no READY message, so this is <CommandLoop>'s own address.
;; Also: READY (M6502)
ReadyForCommand = $D43C

.scope CommandLoop

;; A numbered line: resets <VariablesStart> from <ProgramEnd>, then deletes any old line of that number.
;; Also: READY1 (UNKN)
EditProgram = $D45C

;; Finds the numbered input line and removes its old version when present, by moving the rest of the program down.
;;
;; No matching line leaves <SourceStart> at the insertion position.
;; See: <ReadLineNumber>, <Tokenize>, <FindLine>
;; Also: MAIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EditLine = $D464

;; Both borrow paths join here to add the low offset into the move's source pointer.
;; Also: QDECT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetMoveSource = $D49F

;; Copies a page at a time, X pages, from the source to <Pointer2>, closing the old line's gap.
;; Also: MLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MoveDown = $D4A7

;; After any deletion: an empty line relinks; otherwise opens space at the insertion point with <MoveRangeUp>.
;; Also: NODEL (M6502)
InsertLine = $D4B5

;; Stores the high byte of the move's end and opens the gap with <MoveRangeUp>.
;; Also: NODELC (M6502)
OpenGap = $D4D1

;; Copies the tokenized line from the input buffer into the program.
;; Also: NODEL1 (UNKN)
CopyLine = $D4EA

.endscope


;; Clears execution state and relinks the program after editing or loading it, falling into <LinkProgram>.
;; See: <ResetProgramState>
;; Also: FINI (M6502)
ClearAndRelink = $D4F2

;; Rebuilds the linked program's line addresses, then records <VariablesStart> as <ProgramEnd> and returns to
;; <CommandLoop>.
;;
;; Each line ends in zero; the next line starts immediately after it. A zero link marks the end of the program.
;; Also: LNKPRG (M6502)
LinkProgram = $D4F5

.scope LinkProgram

;; Tests a line's link high byte; zero ends the program.
;; Also: CHEAD (M6502), NXLINK (AS82)
NextLine = $D4FE

;; Scans the line to its zero and stores the next line's address as its link.
;; Also: CHEAD1 (UNKN)
StoreLink = $D50F

;; Steps Y to the line's zero, then stores the next line's address, just past it, as the line's link.
;; Also: CZLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScanLine = $D511

.endscope


;; Reads a line through the Monitor without printing a prompt character.
;;
;; The terminating byte is replaced with zero, the input is limited to <INPUT_LINE_LIMIT> characters, and bit 7 is
;; cleared from each character.
;; Out: A = 0, X = the low byte of the address before <InputBuffer>, Y = its high byte
;; Entry:
;;   WithPrompt = uses X as the Monitor's prompt character; <CommandLoop> enters here with `]`
;; See: <GetLine>, <InputCharacter>
;; Also: INLIN (M6502, ASTIL)
InputLine = $D52C

.scope InputLine

;; Uses X as the Monitor's prompt character.
;; Also: INLIN1 (UNKN)
WithPrompt = $D52E

;; Stores the zero after the last character.
;; Also: GDBUFS (M6502, ASTIL)
Terminate = $D539

;; Clears bit 7 of each input character.
;; Also: LOPBHT (M6502)
ClearHighBits = $D541

;; Returns A = 0 and X/Y = the address before <InputBuffer>.
;; Also: NOCHR (M6502)
Finish = $D54C

.endscope


;; Reads a key through the Monitor and clears its high bit.
;; Out: A = the character, with bit 7 clear
;; Also: INCHR (M6502, ASTIL)
InputCharacter = $D553

.scope InputCharacter

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: INCRTS (M6502)
Return = $D558

.endscope


;; Tokenizes the line in <InputBuffer> in place, replacing reserved words by their single-byte tokens from
;; <ReservedWords>.
;;
;; Spaces outside literals and `DATA` are discarded. Quoted strings, `DATA` fields and `REM` text are copied without
;; tokenization; `?` abbreviates `PRINT`. The enhanced IIe folds case outside quoted strings, `DATA` and `REM`. `AT` is
;; not matched when followed by `N` or `O`, so that `ATN` and `TO` are recognized. Where the program is run-only
;; (<RunOnly>), it discards its caller and runs the program instead.
;; In: TextPointer = the first character's address, whose low byte is its offset in <InputBuffer>'s page
;; Out: TextPointer = the address before the tokenized line, Y = the encoded line's length, header included
;; See: <Statements::List>
;; Also: CRUNCH (M6502)
Tokenize = $D559

.scope Tokenize

;; Steps to the next input character.
;; Also: CRUNC1 (UNKN)
Advance = $D56C

;; Reads the next input character, folding its case on the enhanced IIe, for tokenizing.
;; Also: KLOOP (M6502)
NextCharacter = $D56D

;; Skips a space outside `DATA`.
;; Also: CMPSPC (M6502)
CheckSpace = $D574

;; Records the character as the end delimiter, and starts a quoted copy at a quote.
;; Also: CMPSP1 (UNKN)
CheckQuote = $D578

;; Copies digits, `:` and `;` unchanged.
;; Also: KLOOP1 (M6502)
CheckDigit = $D588

;; Sets up the walk of <ReservedWords> from the current input position.
;; Also: MUSTCR (M6502)
SearchWords = $D590

;; A character matched: advances in the table, with the page carry, and in the input.
;; Also: RESER (M6502)
CharacterMatched = $D5A2

;; Advances the input index, skipping spaces.
;; Also: RESPUL (M6502)
AdvanceInput = $D5A7

;; Compares the input character with the table's.
;; Also: RESPU1 (UNKN)
CompareCharacter = $D5A8

;; Reloads Y from <TokenizePointer> and stores the token in A; the keyword matcher's exit.
;; Also: GETBPT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreToken = $D5CB

;; Stores A at the output position and ends at a zero; after a colon or `DATA` sets <TokenizeState>, and after `REM`
;; copies the rest of the line.
;; Also: STUFFH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreByte = $D5CD

;; Stores the colon's (0) or `DATA`'s (nonzero) difference in <TokenizeState>.
;; Also: COLIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTokenizeState = $D5E0

;; Not `REM`: goes back to the keyword loop; `REM`: clears <EndDelimiter> and copies the rest of the line.
;; Also: NODATT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRem = $D5E2

;; Reads the next input character, or folds its case, and stops at a zero or <EndDelimiter>.
;; Also: STR1 (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
CopyLiteral = $D5E9

;; Stores the literal character and continues copying; the vendor's tokenizer enters here at a quote.
;; Also: STRNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreLiteral = $D5F2

;; A mismatch: restores the input index, counts the word and skips to its end.
;; Also: NTHIS (M6502)
NextWord = $D5F9

;; Reads table bytes until the word's last character.
;; Also: NTHIS2 (UNKN)
SkipWord = $D5FD

;; Advances the table index; nothing branches here, and the label is kept for its old name.
;; Also: NTHIS1 (M6502)
AdvanceTable = $D5FF

;; Tests bit 7 of the table byte after any page carry.
;; Also: NTHIS3 (UNKN)
TestWordEnd = $D604

;; Stores the line's end and sets <TextPointer> to the byte before <InputBuffer>.
;; Also: CRDONE (M6502)
Finish = $D610

;; Returns; nothing branches here, and the label is kept for its old name.
;; Also: LISTRT (M6502)
Return = $D619

.endscope


;; Finds the stored program line equal to or immediately after <LineNumber>.
;; In: LineNumber = line number to find
;; Out: SourceStart = link field of the matching or following line or the end marker, carry = set for an exact match
;; Entry:
;;   FromAddress = searches from the line at A (low) and X (high)
;;   Done = returns; <Statements::New> and List's range parsing branch here for a syntax error return
;; Also: FNDLIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLine = $D61A

.scope FindLine

;; Searches from the line at A (low) and X (high).
;; Also: FNDLNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromAddress = $D61E

;; High bytes equal: compares the low bytes.
;; Also: FNDLO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareLow = $D635

;; Loads the link into A/X and loops.
;; Also: AFFRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $D63E

;; Zero link (end of program): clears carry.
;; Also: FLINRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotFound = $D647

;; Returns; <Statements::New> and List's range parsing branch here for a syntax error return.
;; Also: FLNRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D648

.endscope

.scope AppleSoft continued

;; Inherit: <Statements::New>
;; Also: NEW (ASTIL, AS82)
New = $D649

.endscope

;; The handlers of BASIC's statements and commands, each named for its keyword, which the statement table dispatches
;; to, with the entries they share.
.scope Statements

;; Discards the program and falls into the variable and stack reset; with text after the statement, returns.
;; In: zero = set at the end of the statement, carry = as <EraseProgram> takes it
;; See: <ClearVariables>, <EraseProgram>
;; Also: SCRATH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
New = $D649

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
EraseProgram = $D64B

;; Positions the text pointer before the program and clears variables and execution state.
;;
;; It clears them by falling into the next entry the build emits: in BASIC 1 <ClearVariables>, elsewhere
;; <Statements::Clear>, which returns unless zero is set, so those builds pass `runSetsZero` = 1 to load zero
;; first.
;; See: <RewindTextPointer>, <ClearVariables>
;; Also: RUNC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetProgramState = $D665

.scope Statements continued

;; Discards variables and execution state, retaining the program text; with text after the statement, returns.
;; In: zero = set at the end of the statement
;; See: <ClearVariables>
;; Also: CLEAR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Clear = $D66A

.endscope


;; Resets string, variable and array storage, then falls into the DATA and stack reset.
;;
;; Where `closeFiles` is 2 (the VIC-20 and the 64), it closes the files first, and `AfterClose` resets the storage
;; without closing them.
;; See: <ResetStack>, <Statements::Restore>
;; Also: CLEARC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearVariables = $D66C

.scope ClearVariables

;; Calls <Statements::Restore>, then falls into <ResetStack>.
;; Also: FLOAD (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RestoreData = $D680

.endscope


;; Discards FOR and GOSUB frames while preserving the return address and freeing string temporaries.
;;
;; <SubscriptMode> is cleared and CONT is disabled. The early stack sequence stores the return address before
;; moving the stack pointer; an interrupt in between can overwrite it.
;; Entry:
;;   Done = returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error
;; See: <FindForFrame>, <Statements::Cont>
;; Also: STKINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResetStack = $D683

.scope ResetStack

;; Returns; LIST, and CLEAR except in BASIC 1, return through it for a syntax error.
;; Also: STKRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D696

.endscope


;; Sets <TextPointer> to one byte before <ProgramStart>.
;; Also: STXTPT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
RewindTextPointer = $D697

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
List = $D6A5

.endscope

.scope Statements continued
.scope List

;; <ReadLineNumber>, <FindLine>, then checks for the end, minus (or comma).
;; Also: GOLST (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFirstBound = $D6B1

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::List::ReadSecondBound>
;; Also: GOLST1 (UNKN)
SecondListBound = $D6C4

.endscope

.scope Statements continued
.scope List continued

;; AppleSoft: after minus or comma, reads the upper bound.
ReadSecondBound = $D6C4

;; Drops the statement loop's return; a zero upper bound becomes $FFFF; falls into <Statements::List::NextLine>.
;; Also: LSTEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StartListing = $D6CC

;; Displays linked lines through the inclusive upper bound.
;;
;; The stop check and newline precede the upper-bound comparison. A zero high byte in the next link
;; ends the listing. With `trackQuotes`, each line starts with <TokenizeState> = 1, complemented for each quote.
;; In: SourceStart = link field of the first line, LineNumber = inclusive upper bound
;; See: <CheckStop>, <Statements::List::CheckToken>
;; Also: LIST4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextLine = $D6DA

;; Carry set (line above the bound) finishes.
;; Also: TSTDUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPastEnd = $D6F5

;; Saves the offset in <ListOffset>, prints the line number, then a space.
;; Also: TYPLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListLine = $D6F7

;; Reloads the line offset, clears bit 7 of A, falls into <Statements::List::ListCharacter>.
;; Also: PRIT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ResumeLine = $D6FE

;; Outputs A; with columnMode wraps at the column and indents to 5.
;; Also: PLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListCharacter = $D702

;; Next byte: nonzero to <Statements::List::CheckToken>; zero follows the link to the next line.
;; Also: PLOOP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $D712

;; Optional carriage return, then jmp to the resume entry.
;; Also: GRODY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $D724

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::List::NextTableByte>
;; Also: GRODY1 (UNKN)
NextListTableByte = $D72C

.endscope

.scope Statements continued
.scope List continued

;; Advances the table offset, carrying into its pointer on wrap, and reads the byte.
;; In: Fac = two-byte table pointer, Y = offset before the next byte
;; Out: A = table byte, Y = advanced offset, FacMantissa1 = incremented when Y wraps,
;;   zero = set for a zero byte, negative = bit 7 of the byte
;; Keeps: X, carry
NextTableByte = $D72C

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::List::ReadTableByte>
;; Also: GRODY2 (UNKN)
ReadListTableByte = $D731

.endscope

.scope Statements continued
.scope List continued

;; Reads (<Fac>),y and returns.
ReadTableByte = $D731

;; Prints a stored character or expands a token using <ReservedWords>.
;;
;; The high bit marks the last byte of each reserved word. In table mode 0 Y wraps after 256 table bytes; the two
;; indirect modes can walk farther. Tokens are not checked against the end of the table. Where the build passes `vector`
;; (the VIC-20 and the 64), it jumps through it first, to `CheckTokenDefault` unless a program has changed it.
;; In: A = nonzero stored byte, Y = offset in the current line, negative = bit 7 of A
;; See: <Statements::List::NextLine>, <PrintCharacter>
;; Also: QPLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckToken = $D734

;; Dex per keyword; reaching the token's count prints that word.
;; Also: RESRCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindWord = $D746

;; Reads table bytes until one with bit 7 set (a word's last byte).
;; Also: RESCR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipWord = $D749

;; Prints the keyword's bytes up to the one with bit 7 set.
;; Also: PRIT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListWord = $D750

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::List::ListWordCharacter>
;; Also: PRIT31 (UNKN)
ListKeywordCharacter = $D755

.endscope

.scope Statements continued
.scope List continued

;; AppleSoft: reads and prints the next keyword byte.
ListWordCharacter = $D755

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::List::ListLastCharacter>
;; Also: PRIT32 (UNKN)
ListLastKeywordCharacter = $D75F

.endscope

.scope Statements continued
.scope List continued

;; AppleSoft: prints the last keyword byte and a space, back to <Statements::List::ResumeLine>.
ListLastCharacter = $D75F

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
For = $D766

.endscope

.scope Statements continued
.scope For

;; Drops the statement loop's return address (where an earlier frame for the variable was found, the stack pointer
;; already left it behind, and this drops the old frame's last two bytes), makes sure the stack has room for nine
;; more two-byte entries (<CheckStack>), and pushes the text pointer after the statement and <CurrentLine>. Then it
;; requires `TO`, evaluates the limit, puts its sign into the mantissa's top bit, and has
;; <EvaluateExpression::PushFac> push it and continue at <ReadStep>.
;; Also: NOTOL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BuildFrame = $D777

;; Loads the default step of one, or evaluates the expression after STEP, and completes the FOR frame.
;; Also: LDFONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadStep = $D7AF

;; Pushes the step through <EvaluateExpression::PushSignedFac>, its sign first (from <Float::GetSign>), then
;; <AssignedVariable>.
;; Also: ONEON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStep = $D7C3

;; Pushes the `FOR` token, which completes the frame, and falls into the vendor's statement loop.
;; Also: NXTCON (M6502)
PushToken = $D7CF

.endscope
.endscope


;; Saves the stack pointer in <StatementStack>, the level `ONERR` resumes at, and falls into <NextStatement>.
;;
;; It is the next-statement target AppleSoft's GOTO, NEXT, LIST and the run-only path of <Tokenize> pass, where the
;; PET's GOTO and NEXT pass <NextStatement> and its LIST <ReadyForCommand>. ASTIL and AS82 call this address NEWSTT,
;; the name <NextStatement> has.
;; Also: NXTCO1 (UNKN)
NextStatementSavingStack = $D7D2

;; Runs the next statement or advances to the next linked line, checking for Control-C first.
;;
;; Saves the current text position in <StoppedText>, for CONT, while running a program. Trace mode prints each line
;; number.
;; Entry:
;;   TraceLine = prints `#` and the line number when `TRACE` is on and a program is running, then falls into
;;     <ExecuteStatement>; <CommandLoop> jumps here for a direct statement and <CheckStatementSeparator> after a colon
;; See: <ExecuteStatement>, <CheckStop>, <Statements::Cont>
;; Also: NEWSTT (M6502)
NextStatement = $D7D5

.scope NextStatement

;; Reads the byte at <TextPointer>: a nonzero byte goes to <CheckStatementSeparator>, and a zero one reads the next
;; line's link and number.
;; Also: DIRCON (M6502)
TestSeparator = $D7E5

;; Prints `#` and the line number when `TRACE` is on and a program is running, then falls into <ExecuteStatement>.
;; Also: TRCLIN (UNKN)
TraceLine = $D805

.endscope


;; Advances past the separator and dispatches a statement with <DispatchStatement>, then goes on to the next one.
;; Entry:
;;   ToEndOfProgram = goes on to <Statements::StopOrEnd::Finish>, the end of the program; <NextStatement> branches
;;     here, for range, at a zero link
;; See: <NextStatement>, <Statements::Let>
;; Also: GONE (M6502)
ExecuteStatement = $D81D

.scope ExecuteStatement

;; Goes on to <Statements::StopOrEnd::Finish>, the end of the program.
;; Also: GONE1 (UNKN)
ToEndOfProgram = $D826

.endscope


;; Returns at the end of a statement; otherwise dispatches a statement token through <StatementTable>. A character
;; below <TOKEN_END> is <Statements::Let>, and any other token is a syntax error.
;; In: A = the statement's first character, zero = set at the end of the statement, carry = set unless it is a digit
;;   (as <GetNextCharacter> leaves it)
;; Entry:
;;   WithToken = subtracts <TOKEN_END> from A (carry set) and dispatches; the shared `ON` enters here with a token
;; Also: GONE3 (M6502)
DispatchStatement = $D828

.scope DispatchStatement

;; Subtracts <TOKEN_END> and dispatches. <GetNextCharacter> leaves carry clear for a digit, so the subtraction
;; borrows and the digit goes to `ToLet`, where LET reports the syntax error.
;; Also: GONE2 (M6502)
WithToken = $D82A

;; Jumps on to <Statements::Let> for a character below <TOKEN_END>.
;; Also: GLET (M6502)
ToLet = $D83F

.endscope


;; Takes a colon back to <NextStatement::TraceLine> for the next statement; anything else is a syntax error.
;; In: A = the nonzero byte at <TextPointer>
;; Entry:
;;   ToSyntaxError = jumps to <SyntaxError>; <DispatchStatement> branches here for a token beyond the statements
;; Also: MORSTS (M6502)
CheckStatementSeparator = $D842

.scope CheckStatementSeparator

;; Jumps on to <SyntaxError>.
;; Also: SNERR1 (M6502)
ToSyntaxError = $D846

.endscope

.scope Statements continued

;; Positions the DATA reader before the first program line.
;; Entry:
;;   SetDataPointer = Stores A/Y in <DataPointer>; `READ`'s finish enters here
;;   Done = returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement
;; See: <Statements::Read>, <DataPointer>
;; Also: RESTOR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Restore = $D849

.endscope

.scope Statements continued
.scope Restore

;; Stores A/Y in <DataPointer>; `READ`'s finish enters here.
;; Also: RESFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDataPointer = $D853

;; Returns; the statement dispatcher, except BASIC 1's early one, returns through it at end of statement.
;; Also: ISCRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D857

.endscope
.endscope


;; Checks the keyboard for Control-C without consuming any other key: returns at once unless the keyboard holds it,
;; and otherwise reads the key and falls into <HandleBreak>.
;; Out: A = the keyboard byte, when it is not Control-C
;; See: <HandleBreak>, <Statements::Stop>
;; Also: ISCNTC (M6502, ASTIL)
CheckStop = $D858

.scope CheckStop

;; Consumes the Control-C key through <InputCharacter>.
;; Also: ISCCAP (M6502)
ConsumeKey = $D860

.endscope


;; Handles a break: gives error code $FF to an active `ONERR` handler, and otherwise compares A with <CONTROL_C> and
;; falls into the shared STOP code, which reports BREAK when they match.
;; In: A = the key read, or the first character of an INPUT line (Control-C)
;; Also: ISCCA1 (UNKN)
HandleBreak = $D863

.scope HandleBreak

;; No `ONERR` handler is active: sets the flags for the shared STOP code from A.
;; Also: ISCCA2 (UNKN)
NoHandler = $D86C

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
Stop = $D86E

;; Ends the program without a message: clears carry and falls into <Statements::StopOrEnd>.
;; In: zero = set at the end of the statement
;; Also: END (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
End = $D870

;; Stops the program. With text after the statement it returns, and the dispatcher reports the syntax error. In a
;; program it saves <TextPointer> and <CurrentLine> in <StoppedText> and <StoppedLine> for `CONT`. Then it drops
;; the statement loop's return address and reports BREAK, with carry set, or goes to <ReadyForCommand>.
;; In: carry = set for BREAK, zero = set at the end of the statement
;; Entry:
;;   SaveLine = saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here
;;   Finish = reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers
;;     enter here at the end of the program
;; Also: STOPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StopOrEnd = $D871

.endscope

.scope Statements continued
.scope StopOrEnd

;; Saves <CurrentLine> in <StoppedLine>; the PET's `INPUT` stop paths enter here.
;; Also: STPEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveLine = $D880

;; Drops the statement loop's return address.
;; Also: DIRIS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DiscardReturn = $D888

;; Reports BREAK through <ReportMessage> with carry set, or goes to <ReadyForCommand>; the dispatchers enter
;; here at the end of the program.
;; Also: ENDCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $D88A

;; Jumps to <ReadyForCommand>, or to the macro's `ready` where it gives one.
;; Also: GORDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReady = $D893

.endscope
.endscope

.scope Statements continued

;; Resumes at the saved line and text position, or reports CAN'T CONTINUE.
;; Entry:
;;   Done = returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early
;;     dispatcher return through it
;; See: <Statements::Stop>, <ResetStack>
;; Also: CONT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cont = $D896

.endscope

.scope Statements continued
.scope Cont

;; Returns; STOP and END (through <Statements::StopOrEnd>), NULL, BASIC 1's CLEAR and its early dispatcher
;; return through it.
;; Also: CONTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D8AF

.endscope
.endscope


;; Reads the input character after the current one, uppercased, for the tokenizer's `AT` check; with bit 7 set it
;; falls into <UppercaseInput> instead, which returns the current one. That case is likely unreachable.
;; In: X = the current character's offset in <InputBuffer>
;; Also: UPNXT (UNKN)
UppercaseNextCharacter = $D8B0

;; Returns the input character, uppercased unless the tokenizer is copying `REM` text (<EndDelimiter> zero), a quoted
;; string or a `DATA` field.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPCASE (UNKN)
UppercaseInput = $D8B5

;; Loads the input character and falls into <UppercaseCharacter>.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPBUF (UNKN)
UppercaseBufferCharacter = $D8C3

;; Clears bits 5 and 7 of A when it is `a` or above, keeping the flags of the load before it: it uppercases a
;; lowercase letter, also folds $7B-$7F to $5B-$5F, and clears bit 7 of any character from $80 up.
;; In: A = the character
;; Out: A = the character, uppercased
;; Also: UPBUF1 (UNKN)
UppercaseCharacter = $D8C6

.scope UppercaseCharacter

;; Restores the flags and returns.
;; Also: UPBUF4 (UNKN)
RestoreFlags = $D8CD

.endscope


;; Loads the input character unchanged and returns.
;; In: X = the character's offset in <InputBuffer>
;; Also: UPBUF5 (UNKN)
ReadBufferCharacter = $D8CF

;; Prints a space, then the line number in A and X through <Float::PrintDecimalAX>; the lister calls it.
;; Also: SPCLIN (UNKN)
PrintSpaceAndLineNumber = $D8D3

;; Compares the output column with the last comma column: <TerminalPosition> with <COMMA_LIMIT_40>, or, with 80 columns
;; (<Columns80State>), <EightyColumns::CursorColumn> with <COMMA_LIMIT_80>. <PrintComma> uses only its negative flag,
;; and compares A with <COMMA_NEWLINE_COLUMN> itself, so the carry has no effect on PRINT.
;; Out: A = the column; carry = set at or past the limit; negative = with 80 columns, set below the limit, and with
;;   40 columns clear (from <Columns80State>)
;; Also: CHKCOL (UNKN)
CompareCommaColumn = $D8DD

.scope CompareCommaColumn

;; Returns.
;; Also: CHKCO1 (UNKN)
Done = $D8EB

.endscope


;; Shows and clears the low-resolution screen of the mode the switches are in, and sets the text window to the four
;; lines under it through the Monitor's <SetWindow>; `GR` ends here.
ShowLowRes = $D8EC

;; Clears the rows of the low-resolution screen above the mixed screen's text, from the right edge to the left: 40
;; columns, or 80 in double low resolution.
;; Out: PlotColor = 0, VerticalLineEnd = 39, Y = $FF
;; Keeps: X
ClearLowRes = $D8F7

.scope Statements continued

;; RUN's dispatch entry: decrements <CurrentLine>'s high byte, keeping the incoming flags, and falls into the shared
;; <Statements::Run>.
;; Also: RUNSTM (UNKN)
PrepareRun = $D912

;; Clears variables and runs from the beginning or the specified line.
;; In: zero = set at the end of the statement; any other text, even one that is not a line number, goes to the
;;   line <ReadLineNumber> reads there (line 0 when it reads no digits) after clearing the variables
;; Errors: UNDEF'D STATEMENT if the program lacks that line, line 0 included
;; See: <ResetProgramState>, <ClearVariables>, <Statements::GoSub::Transfer>
;; Also: RUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Run = $D916

;; Saves the caller and transfers to its target line.
;;
;; From low to high addresses the five-byte stack frame holds `TOKEN_GOSUB`, the current line number and the text
;; pointer at the target's line number, on its first digit. <Statements::Return> later skips the saved number.
;; Entry:
;;   Transfer = <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here
;; See: <Statements::GoTo>, <CheckStack>
;; Also: GOSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GoSub = $D921

.endscope

.scope Statements continued
.scope GoSub

;; <GetCurrentCharacter>, <Statements::GoTo>, jmp to the statement loop; RUN with a line enters here.
;; Also: RUNC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Transfer = $D935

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
GoTo = $D93E

.endscope

.scope Statements continued
.scope GoTo

;; A/X = <ProgramStart>.
;; Also: LUK4IT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFromStart = $D955

;; <FindLine::FromAddress>.
;; Also: LUKALL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Search = $D959

;; Not found: `UNDEF'D STATEMENT`.
;; Also: QFOUND (M6502)
CheckFound = $D95C

;; Returns; RETURN with trailing text returns through it.
;; Also: GORTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D96A

.endscope
.endscope

.scope Statements continued

;; POP: discards the innermost GOSUB frame, and the FOR frames above it, without transferring control. It is also
;; RETURN's dispatch entry: the shared <Statements::Return> that follows tells the two apart by Y.
;; In: zero = set at the end of the statement, Y = the statement token's offset in the dispatch table
;; Also: POP (UNKN)
Pop = $D96B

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
Return = $D96B

.endscope

.scope Statements continued
.scope Return

;; Reports `UNDEF'D STATEMENT` through <ReportError> (RETURN's error skips its load); <Statements::GoTo> enters
;; here.
;; Also: USERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UndefinedStatement = $D97C

;; Jumps to <SyntaxError>; <Statements::On> enters here.
;; Also: SNERR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $D981

;; Pops the frame into <CurrentLine> and <TextPointer> (POP: to AppleSoft's POP finish), falls into
;; <Statements::Data> to skip the rest.
;; Also: RETU1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreCaller = $D984

.endscope
.endscope

.scope Statements continued

;; Skips DATA fields up to an unquoted colon or end of line.
;; See: <FindStatementEnd>, <Statements::Read>
;; Also: DATA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Data = $D995

.endscope


;; Advances <TextPointer> by Y, to the terminator found by <FindStatementEnd> or <FindLineEnd>.
;; In: Y = offset of the terminator
;; Entry:
;;   Done = returns; <FindLineEnd>'s terminator branches return through it
;; Also: ADDON (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdvanceTextPointer = $D998

.scope AdvanceTextPointer

;; Returns; <FindLineEnd>'s terminator branches return through it.
;; Also: REMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $D9A2

.endscope


;; Scans from <TextPointer> to an unquoted colon or a zero byte.
;; Out: Y = terminator offset, A = the terminator, zero = set
;; See: <Statements::Data>, <AssignVariableList::SearchData>, <FindLineEnd>
;; Also: DATAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindStatementEnd = $D9A3

;; Scans from <TextPointer> to the end-of-line zero.
;; Out: Y = terminator offset, A = 0, zero = set
;; Also: REMN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FindLineEnd = $D9A6

.scope FindLineEnd

;; Exchanges <Delimiter> and <EndDelimiter> (on entry and at each quote).
;; Also: EXCHQT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapDelimiters = $D9AE

;; Zero or <EndDelimiter> ends; a quote swaps.
;; Also: REMER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $D9B6

.endscope

.scope AppleSoft continued

;; Inherit: <Statements::PopFinish>
;; Also: REMER1 (UNKN)
PopFinish = $D9C5

.endscope

.scope Statements continued

;; AppleSoft: pulls the three GOSUB frame bytes left and returns, for POP.
PopFinish = $D9C5

;; Evaluates the condition; false skips the line, true executes the THEN statement or jumps to a line.
;; See: <Statements::Rem>, <Statements::GoTo>, <DispatchStatement>
;; Also: IF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
If = $D9C9

.endscope

.scope Statements continued
.scope If

;; <FacExponent> nonzero: true.
;; Also: OKGOTO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $D9D8

.endscope
.endscope

.scope Statements continued

;; Skips the rest of the line.
;; Also: REM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Rem = $D9DC

;; A digit after `THEN` goes to its line through <Statements::GoTo>; anything else, `GOTO` included, runs as a
;; statement through <DispatchStatement>.
;; Also: DOCOND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IfTrue = $D9E1

.endscope

.scope Statements continued
.scope IfTrue

;; Jumps to <DispatchStatement>.
;; Also: DOCO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToExecuteStatement = $D9E9

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Statements::On>
;; Also: ON (UNKN)
On = $D9EC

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
On = $D9EC

.endscope

.scope Statements continued
.scope On

;; Requires `TOKEN_GOTO` in A, else a syntax error. <ReadLineNumber> branches here for a line number that is too
;; large, with its high byte in A, so a high byte equal to the token continues into the loop below.
;; Also: SNERR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireGoto = $D9F4

;; Decrements the selector; zero: dispatches the GOTO/GOSUB.
;; Also: ONGLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextEntry = $D9F8

;; Reads a line number; a comma continues.
;; Also: ONGLP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipEntry = $DA00

;; Returns; <ReadLineNumber> exits through it at a non-digit.
;; Also: ONGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DA0B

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
ReadLineNumber = $DA0C

.scope ReadLineNumber

;; A non-digit exits through <Statements::On::Done>; otherwise multiplies by 10 and adds the digit.
;; Also: MORLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDigit = $DA12

;; <GetNextCharacter> and loop.
;; Also: NXTLGC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $DA40

.endscope

.scope Statements continued

;; Evaluates an expression and assigns it to a numeric or string variable.
;; See: <FindVariable>, <StoreNumber>, <AssignString>
;; Also: LET (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Let = $DA46

.endscope

.scope Statements continued
.scope Let

;; Numeric result: pulls the saved <IntegerType> into A and falls into <StoreNumber>.
;; Also: COPNUM (M6502)
Number = $DA62

.endscope
.endscope


;; Stores numeric <Fac> in the variable at <AssignedVariable>, choosing integer or floating-point storage.
;; The integer is rounded and stored high byte first; a float is packed.
;; In: A = negative for an integer variable (as <IntegerType>), Fac = the value
;; Also: QINTGR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreNumber = $DA63

.scope StoreNumber

;; Jumps to <Float::StoreFacInVariable>, which packs <Fac> into the variable.
;; Also: COPFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPackFac = $DA77

.endscope

.scope Statements continued

;; LET's string path: drops the saved flag and falls into <AssignString>.
;; Also: COPSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LetString = $DA7A

.endscope


;; Assigns the string result of `LET`, `INPUT` or `READ` to the variable at <AssignedVariable>.
;;
;; The time-string implementation, when present, precedes <StoreString>.
;; Also: INPCOM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignString = $DA7B

;; Copies a string's descriptor to <AssignedVariable>, copying the characters first if necessary.
;;
;; In AppleSoft, Apple Computer, in The Apple Orchard (March/April 1980, p. 15), calls the <StoreDescriptor> entry
;; `COPY`, which is distinct from Microsoft's <StoreString::CopyCharacters> entry.
;;
;; In: FacMantissa3 = the descriptor's address (low byte), FacMantissa4 = its high byte,
;;   AssignedVariable = the destination variable
;; See: <Strings::AllocateForFac>, <Strings::ReleaseTemporary>
;; Also: GETSPT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreString = $DA7B

.scope StoreString

;; String is in string space: copies it only if its descriptor lies at or above <VariablesStart> (a variable's).
;; Also: QVARIA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDescriptor = $DA8C

;; Uses the source descriptor as it is and jumps to <StoreDescriptor>.
;; Also: DNTCPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepCharacters = $DA9A

;; Allocates the length, copies the characters with <Strings::CopyString> and stores <NewDescriptor>.
;; Also: COPY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyCharacters = $DAA1

.endscope


;; Releases the descriptor addressed by Y:A if it is the latest temporary and copies it to <AssignedVariable>:
;; the classic collector's copy (BASIC 4's is its own, in its vendor's file).
;; In: A = descriptor address (low byte), Y = its high byte, AssignedVariable = the destination variable
;; Also: COPYZC (M6502)
StoreDescriptor = $DAB7

.scope Statements continued

;; Prints a string expression and continues the PRINT statement.
;; In: FacMantissa3 = string descriptor address low byte, FacMantissa4 = its high byte
;; Also: STRDON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintStringItem = $DACF

;; Continues PRINT at the current character.
;; Also: NEWCHR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintNextItem = $DAD2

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
Print = $DAD5

.endscope

.scope Statements continued
.scope Print

;; Continues PRINT without adding a newline if the statement ends.
;; In: A = current character, zero = set at the end of the statement
;; Also: PRINTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Item = $DAD7

.endscope
.endscope


;; Prints a carriage return, then complements A for the callers that test the result.
;; Entry:
;;   Finish = complements A; the shared <PrintString> enters here after printing a return from a string
;;   Return = returns; the shared PRINT and <PrintString> branch here to end
;; Also: CRDO (M6502, ASTIL)
PrintNewline = $DAFB

.scope PrintNewline

;; Complements A.
;; Also: CRFIN (M6502)
Finish = $DB00

;; Returns.
;; Also: PRTRTS (M6502)
Return = $DB02

.endscope


;; PRINT's comma: starts a new line at or past <COMMA_NEWLINE_COLUMN>, and otherwise moves to the next 16-column
;; zone. The enhanced IIe reads the column through its `CompareCommaColumn`, which in 80 columns skips the new line
;; below column 73, and prints spaces to the zone through <PrintTabOrSpace>; the II Plus and IIe only store the zone's
;; column in <TerminalPosition>.
;; Also: COMPRT (M6502)
PrintComma = $DB03

.scope PrintComma

;; Rounds the column up to the next zone and goes on to set it. The overlay's LINCHK is here; Microsoft's is the
;; PET's PRINT number item, `Statements::Print::NumberItem`, which AppleSoft does not have.
;; Also: LINCHK (UNKN)
NextZone = $DB11

.endscope


;; `TAB(` or `SPC(`: reads the byte argument and the `)`, then prints spaces to the column (`TAB`) or the count (`SPC`),
;; and continues PRINT. The enhanced IIe's <PrintComma> enters at `MoveToColumn` to set the column.
;; In: carry = set for `TAB`, clear for `SPC`
PrintTabOrSpace = $DB19

.scope PrintTabOrSpace

;; Saves the carry and reads the argument.
;; Also: TABER (M6502)
ReadArgument = $DB19

;; After the `)`: `SPC` prints X spaces; `TAB` subtracts the column.
;; Also: TABER1 (UNKN)
ClosedParenthesis = $DB21

;; Computes the spaces to the target column through <DistanceToColumn>; the enhanced IIe's <PrintComma> enters here.
;; Also: TABER2 (UNKN)
MoveToColumn = $DB25

.endscope


;; Prints A spaces, then continues PRINT; <PrintTabOrSpace> falls into it with the count for `TAB`.
;; Entry:
;;   CountInX = prints X spaces (zero prints none); <PrintTabOrSpace>'s `SPC` enters here
;;   ContinuePrint = reads the next character and continues PRINT at <Statements::Print::Item> without a newline;
;;     the shared PRINT, <PrintComma> and <PrintTabOrSpace> branch here
;; Also: ASPAC (M6502)
PrintSpaces = $DB2A

.scope PrintSpaces

;; Prints X spaces; zero prints none.
;; Also: XSPAC (M6502)
CountInX = $DB2B

;; Counts down; zero goes on to `ContinuePrint`.
;; Also: XSPAC2 (M6502)
Next = $DB2C

;; Reads the next character and continues PRINT without a newline.
;; Also: NOTABR (M6502)
ContinuePrint = $DB2F

;; Prints one space and loops.
;; Also: XSPAC1 (M6502)
One = $DB35

.endscope


;; Prints text up to a quotation mark or zero.
;; In: A = low string address, Y = high string address
;; See: <Strings::FromText>, <PrintString>
;; Also: STROUT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintText = $DB3A

;; Prints the string whose descriptor is addressed by <FacMantissa3>, releasing the temporary if applicable.
;;
;; Each carriage return it prints is followed by the vendor's <PrintNewline::Finish>. It ends at
;; <PrintNewline::Return>, Print's return.
;; In: FacMantissa3 = string descriptor address (low byte), FacMantissa4 = its high byte
;; See: <Strings::ReleaseFac>, <PrintCharacter>
;; Also: STRPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintString = $DB3D

.scope PrintString

;; Prints the next character until the count runs out.
;; Also: STRPR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $DB44

.endscope


;; Prints a space: loads it and skips <PrintQuestionMark>'s load, into <PrintCharacter>.
;; Also: OUTSPC (M6502, ASTIL)
PrintSpace = $DB57

;; Prints a question mark.
;; Also: OUTQST (M6502, ASTIL)
PrintQuestionMark = $DB5A

;; Sends a character to the Monitor's output routine and applies the configured output delay.
;;
;; Printable characters also receive <FlashMask>; output is passed with bit 7 set.
;; In: A = character
;; Out: A = the character returned by the Monitor, with bit 7 cleared
;; See: <CharacterOut>, <Delay>, <OutputDelay>
;; Also: OUTDO (M6502, ASTIL)
PrintCharacter = $DB5C

.scope PrintCharacter

;; Sends the character through <CharacterOut> and applies the output delay.
;; Also: OUTLOC (M6502), TRYOUT (M6502)
Send = $DB64

;; Returns; nothing in AppleSoft branches here, and the label is kept for its old name.
;; Also: GETRTS (M6502)
Return = $DB70

.endscope


;; Handles a malformed input value: retries INPUT, or reports a syntax error for READ or GET.
;;
;; For READ the reported line is the DATA line; GET is reported as direct. An active `ONERR` handler receives
;; error code $FE for the INPUT retry path.
;; In: InputMode = the statement's mode (<INPUT_MODE_INPUT>, <INPUT_MODE_GET> or <INPUT_MODE_READ>)
;; Entry:
;;   ToSyntaxError = jumps to <SyntaxError>; the enhanced IIe's <PrintTabOrSpace> branches here
;; See: <RetryInput>, <DataLine>, <SyntaxError>
;; Also: TRMNOK (M6502)
HandleBadInput = $DB71

.scope HandleBadInput

;; READ: takes <DataLine> as the error's line.
;; Also: GETDTL (M6502)
UseDataLine = $DB7B

;; Stores the error's line in <CurrentLine>.
;; Also: STCURL (M6502)
SetLine = $DB7F

;; Jumps on to <SyntaxError>.
;; Also: SNERR4 (M6502)
ToSyntaxError = $DB83

.endscope


;; Drops a stacked byte and falls into <RetryInput>; the shared INPUT code enters here.
;; Also: SNERR6 (UNKN)
DiscardAndRetryInput = $DB86

;; Prints ?REENTER and restores the current statement's text pointer from <StoppedText>, unless `ONERR` intercepts the
;; retry with error code $FE.
;; Also: DOAGIN (M6502), TRMNO1 (M6502)
RetryInput = $DB87

.scope RetryInput

;; No `ONERR` handler is active: prints the retry message and restores <TextPointer> from <StoppedText>.
;; Also: TRMNO2 (UNKN)
PrintRetry = $DB90

.endscope

.scope Statements continued

;; GET: reads individual keyboard characters into the variables in its list.
;; Errors: ILLEGAL DIRECT when used in direct mode
;; See: <AssignVariableList>, <ReadKey>
;; Also: GET (M6502)
Get = $DBA0

.endscope

.scope Statements continued
.scope Get

;; Sets up an empty buffer and enters the shared input code in GET mode; <Statements::Get> falls into it, and
;; nothing branches here.
;; Also: GETTTY (M6502)
ReadCharacters = $DBA3

.endscope
.endscope

.scope Statements continued

;; INPUT: prints an optional quoted prompt and reads values for its variable list.
;;
;; A literal prompt must be followed by a semicolon. Without one INPUT prints a question mark. A line that starts with
;; Control-C stops the program as the statement loop does, through <HandleBreak>.
;; Errors: ILLEGAL DIRECT when used in direct mode; SYNTAX when a quoted prompt is not followed by a semicolon
;; See: <InputLine>, <AssignVariableList::NextVariable>
;; Also: INPUT (M6502)
Input = $DBB2

.endscope

.scope Statements continued
.scope Input

;; No quoted prompt: prints a question mark.
;; Also: INPUT1 (UNKN)
NoPrompt = $DBC4

;; Rejects direct mode and puts a comma before the buffer.
;; Also: NOTQTI (M6502)
CheckDirect = $DBC7

;; Reads the line; one that starts with Control-C goes to <HandleBreak>. Nothing branches here, and the label is
;; kept for its old name.
;; Also: GETAGN (M6502)
ReadLine = $DBCF

.endscope
.endscope


;; Prints a question mark and reads another input line.
;; Also: QINLIN (M6502)
PromptAndInputLine = $DBDC

.scope PromptAndInputLine

;; Jumps on to <InputLine>; <PromptAndInputLine> falls into it, and nothing branches here.
;; Also: GINLIN (M6502)
ToInputLine = $DBDF

.endscope

.scope Statements continued

;; Reads values for a variable list from `DATA`, starting at the saved <DataPointer>.
;; In: decimal = clear
;; See: <AssignVariableList>, <AssignVariableList::SearchData>, <Statements::Restore>
;; Also: READ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Read = $DBE2

.endscope


;; Starts an `INPUT` variable list with X/Y pointing to its input buffer.
;;
;; It sets A to <INPUT_MODE_INPUT>: with `LDA` where the buffer is outside page zero, or from Y where it is in page
;; zero.
;; In: X = cursor low byte, Y = cursor high byte (zero for a page-zero buffer)
;; Also: INPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignInputList = $DBE9

;; Assigns a `GET`, `INPUT` or `READ` value to each variable in the statement's list.
;;
;; <InputPointer> tracks the input cursor while <VariableListPointer> saves the variable-list position. `GET`
;; obtains one character when its sentinel is reached; `READ` searches subsequent `DATA` statements. A comma in the
;; variable list continues the loop. BASIC 1 uses its `BeginGetString` patch; AppleSoft masks `GET` characters and
;; retries an empty terminal numeric `INPUT`. On the PET, a selected file channel suppresses terminal prompts and
;; warnings.
;; In: A = <INPUT_MODE_GET>, <INPUT_MODE_INPUT> or <INPUT_MODE_READ>, X = cursor low byte, Y = cursor high byte,
;;   decimal = clear
;; Errors: OUT OF DATA when `READ` finds no more `DATA`, and the vendor's handling of a malformed value
;;   (<HandleBadInput>)
;; Entry:
;;   StringAtCursor = clears carry so the string starts at the current character; BASIC 1's `ResumeGetString`
;;     patch jumps back here
;; See: <FindVariable>, <AssignString>, <StoreNumber>, <AssignVariableList::SearchData>
;; Also: INPCO1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AssignVariableList = $DBEB

.scope AssignVariableList

;; Resolves the next variable, then switches from the variable list to the saved input cursor.
;; Also: INLOOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextVariable = $DBF1

;; Continues `READ` at the next `DATA` statement or obtains another `INPUT` line.
;; Also: QDATA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SourceEmpty = $DC1F

;; Reads a line with <PromptAndInputLine>.
;; Also: GETNTH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAnotherLine = $DC24

;; Sets <TextPointer> to X/Y.
;; Also: DATBK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetCursor = $DC27

;; Starts conversion of the next string or numeric value at the input cursor.
;; Also: DATBK1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $DC2B

;; Sets quote delimiters, or colon and comma delimiters for an unquoted string.
;; Also: SETQUT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetDelimiters = $DC3F

;; Uses the current text position as the start of an unquoted or single-character `GET` string.
;; In: A = ending delimiter, TextPointer = first character
;; Also: RESETC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StringAtCursor = $DC4B

;; Builds and assigns a string from the input cursor.
;;
;; Carry set skips an opening quote; carry clear starts at the current character. <Strings::FromTextUntil> makes
;; the descriptor, <SetTextPointer> advances the input cursor, and <AssignString> assigns the result.
;; In: A = ending delimiter, TextPointer = text position, carry = set to skip a quote, decimal = clear
;; Also: NOWGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MakeString = $DC4C

;; Text address in A/Y: makes and assigns the string.
;; Also: NOWGE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $DC57

.endscope

.scope AppleSoft continued

;; Inherit: <AssignVariableList::CheckEmptyLine>
;; Also: NOWGE2 (UNKN)
CheckEmptyInputLine = $DC63

.endscope

.scope AssignVariableList continued

;; Saves the numeric character while checking whether the input line is empty.
CheckEmptyLine = $DC63

.endscope

.scope AppleSoft continued

;; Inherit: <AssignVariableList::RestoreCharacter>
;; Also: NOWGE3 (UNKN)
RestoreInputCharacter = $DC69

.endscope

.scope AssignVariableList continued

;; Pulls the saved character back.
RestoreCharacter = $DC69

;; Converts and assigns a numeric value, including integer variables.
;; Also: NUMINS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertNumber = $DC6A

;; Validates the input terminator and restores the variable-list cursor.
;;
;; A zero or colon is accepted by <GetCurrentCharacter>'s zero flag; a comma is also accepted. Otherwise the
;; platform's malformed-input handler decides whether to retry or report an error.
;; Also: STRDN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckTerminator = $DC72

;; Saves the input cursor, returns to the variable list and continues after a comma.
;; Also: TRMOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TerminatorOk = $DC7E

.endscope

.scope AppleSoft continued

;; Inherit: <AssignVariableList::EmptyNumber>
;; Also: TRMOK1 (UNKN)
EmptyInputNumber = $DC99

.endscope

.scope AssignVariableList continued

;; Retries an empty numeric `INPUT`, or restores the saved character for `READ` and `GET`.
;; See: <DiscardAndRetryInput>, <AssignVariableList::RestoreCharacter>
EmptyNumber = $DC99

;; Searches forward for a `DATA` statement, remembering each new line number in <DataLine>.
;;
;; <FindStatementEnd> skips statements, including quoted colons. A zero high byte in the next line link reports
;; OUT OF DATA.
;; See: <AssignVariableList::NextValue>
;; Also: DATLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchData = $DCA0

;; Reads the statement's first token and loops until it is `DATA`.
;; Also: NOWLIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatement = $DCB9

;; Saves `READ`'s cursor or warns about extra terminal `INPUT` characters.
;;
;; Channel input suppresses the warning. A zero at the input cursor needs no warning.
;; Also: VAREND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ListDone = $DCC6

;; Prints EXTRA IGNORED when input remains, except on a PET's input channel.
;; Also: VARY0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckExtra = $DCD1

;; Returns.
;; Also: INPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DCDE

.endscope


;; Zero-terminated warning for extra terminal `INPUT` values.
;; Also: EXIGNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtraIgnoredMessage = $DCDF

;; Zero-terminated prompt for retrying malformed terminal `INPUT`.
;; Also: TRYAGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RetryMessage = $DCEF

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
Next = $DCF9

.endscope

.scope Statements continued
.scope Next

;; NEXT names a variable: <FindVariable>; the comma path jsr's here for the next variable.
;; Also: GETFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithVariable = $DCFF

;; <AssignedVariable> = A/Y (Y = 0: any), <FindForFrame>; no frame: NEXT WITHOUT FOR.
;; Also: STXFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SearchFrame = $DD02

;; With zero set, relays to <RequireType::ToError>, as for NEXT WITHOUT FOR (offset 0) and for `READ`'s input
;; path (<AssignVariableList>), which branches here with `beq`; with zero clear, falls into <AddStep>. Where the
;; build passes `jumpToError` (the VIC-20 and the 64), only those paths come here, and it jumps to
;; <ReportError>.
;; Also: ERRGO5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $DD0D

;; Sets the stack to the frame, adds `ForFrame::STEP` to the variable, stores, compares with `ForFrame::LIMIT`
;; signed by STEP_SIGN.
;; Also: HAVFOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddStep = $DD0F

;; Jumps to the continuation.
;; Also: NEWSGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNextStatement = $DD52

;; Removes the frame (adds `FOR_FRAME_SIZE`); a comma continues with the next variable.
;; Also: LOOPDN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndLoop = $DD55

.endscope
.endscope


;; Evaluates an expression and requires its result to be numeric.
;; In: TextPointer = first character of the expression
;; Out: Fac = numeric result, TextPointer = terminating character
;; Errors: TYPE MISMATCH for a string
;; Also: FRMNUM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateNumber = $DD67

;; Requires the current expression result to be numeric.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a string
;; Also: CHKNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireNumber = $DD6A

;; Requires the current expression result to be a string.
;; In: ValueType = result type
;; Errors: TYPE MISMATCH for a number
;; Also: CHKSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireString = $DD6C

;; Checks the result type selected by carry without changing <ValueType>.
;; In: carry = set for string or clear for numeric, ValueType = result type
;; Out: carry = selected type on success
;; Errors: TYPE MISMATCH if the types differ
;; Entry:
;;   ToError = jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its
;;     `jumpToError` (the VIC-20 and the 64)
;; Also: CHKVAL (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RequireType = $DD6D

.scope RequireType

;; Returns.
;; Also: CHKOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $DD73

;; A string result: succeeds only with carry set.
;; Also: DOCSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsString = $DD74

.endscope

.scope AppleSoft continued

;; Inherit: <RequireType::Mismatch>
;; Also: MISMTCH (AS82)
Mismatch = $DD76

.endscope

.scope RequireType continued

;; Reports `TYPE MISMATCH`: loads its error offset into X and jumps on to the error handler.
;; Also: CHKERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Mismatch = $DD76

;; Jumps to <ReportError>; <Statements::Next::ToError> relays here unless the build passes its `jumpToError`
;; (the VIC-20 and the 64).
;; Also: ERRGO4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $DD78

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
EvaluateExpression = $DD7B

.scope EvaluateExpression

;; Decrements <TextPointer>'s low byte so the first operand's character is reread; starts with precedence 0.
;; Also: FRMEV1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BackUpLow = $DD81

;; Pushes the precedence and mask, checks stack room and evaluates the next operand.
;; Also: LPOPER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperand = $DD86

;; Rereads the character after an operand; <Strings::Concatenate> jumps back here.
;; Also: TSTOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextOperator = $DD95

;; Accumulates the less-than, equal and greater-than signs into <OperatorMask>; a repeated one is a syntax
;; error.
;; Also: LOPREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextRelation = $DD98

;; No more relations: finishes a relation, ends without an operator, or picks the arithmetic operator (`+` on
;; strings jumps to <Strings::Concatenate>).
;; Also: ENDREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndRelations = $DDB4

;; Compares the pending precedence with the new operator's in <OperatorTable>.
;; Also: QPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComparePrecedence = $DDCD

;; The new operator binds tighter: keeps the pending precedence on the stack.
;; Also: DOPREC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DeferOperator = $DDD6

;; Pushes the operation at Y and evaluates its operand; <ApplyPrefixOperator> jumps here for unary minus and
;; NOT.
;; Also: NEGPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Prefix = $DDD7

;; Combines the relation mask with the operand type and backs up <TextPointer>.
;; Also: FINREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FinishRelation = $DDE4

;; Decrements <TextPointer>'s low byte and selects the relational operator's table entry.
;; Also: FINRE2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RelationBackUpLow = $DDEE

;; After an operation's handler returns: compares precedence with the operator at <OperatorPointer>.
;; Also: QPREC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAfterPrefix = $DDF6

;; Pushes the operator's dispatch address and <Fac> with its precedence, then evaluates the next operand.
;; Also: DOPRE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperation = $DDFD

;; Jumps to <SyntaxError>.
;; Also: SNERR5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $DE0D

;; Saves the current <Fac> and operator precedence for a pending operation.
;; Also: PUSHF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushOperand = $DE10

;; Saves the sign in A and rounded <Fac> on the stack, then returns through <Pointer1>.
;;
;; Where `carryReturn` is 0 (AppleSoft, BASIC 1 and 2), only the return address's low byte is incremented, so a
;; call whose return address ends in $FF returns a page early; where it is 1 (BASIC 4), the increment carries.
;; Also: PUSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushSignedFac = $DE15

;; Saves the rounded <Fac> on the stack without pushing its sign, then jumps through <Pointer1>.
;;
;; `FOR` sets <Pointer1> to its continuation before entering here; <PushSignedFac> takes it from the return
;; address.
;; Also: FORPSH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushFac = $DE20

;; End of the expression: sets Y to $FF and pulls the pending precedence.
;; Also: QOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoOperator = $DE35

;; Precedence 0 means no pending operation: returns the result.
;; Also: QOPGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckDone = $DE38

;; A relation's precedence skips the numeric check, so strings compare; others require a number.
;; Also: QCHNUM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckOperands = $DE3A

;; Saves Y in <OperatorPointer>.
;; Also: UNPSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveOperator = $DE41

;; Pulls the mask into <RelationMask> and the stacked operand into the argument register, setting <ResultSign>.
;; Also: PULSTK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopOperand = $DE43

;; Loads <FacExponent> (sets the flags) before the RTS that dispatches to the operator or returns.
;; Also: QOPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $DE5D

;; Returns into the operator routine whose address was pushed, or to the caller.
;; Also: UNPRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Return = $DE5F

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
EvaluateOperand = $DE60

.scope EvaluateOperand

;; Reads the next character; a unary plus comes back here.
;; Also: EVAL0 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $DE64

;; Jumps to <Float::ReadNumber> for a digit or decimal point.
;; Also: EVAL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToParseNumber = $DE69

;; Not a digit: a letter goes to the vendor's variable operand, <EvaluateVariable>, and where `piToken` is 1 the
;; `PI` token loads pi.
;; Also: EVAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotDigit = $DE6C

;; Checks for a decimal point, the minus and plus tokens and a quote.
;; Also: QDOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $DE71

.endscope


;; Builds a descriptor for the quoted literal at <TextPointer> and advances past it.
;; In: TextPointer = the opening quote, carry = set (as the comparison that found the quote leaves it), so that
;;   adding it skips the quote
;; Also: STRTXT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadQuotedString = $DE81

.scope ReadQuotedString

;; Text address in A/Y (carry from the quote added): makes the string and sets <TextPointer>.
;; Also: STRTX2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveAddress = $DE8A

.endscope


;; An operand starting with a token: `NOT` goes to <ApplyPrefixOperator> with its table entry, others to
;; <EvaluateFunctionOperand>.
;; In: A = the token
;; Also: EVAL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateTokenOperand = $DE90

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
Not = $DE98

.endscope

.scope AppleSoft continued

;; Inherit: <Operators::Not::LoadFalse>
;; Also: NOTOP1 (UNKN)
NotLoadFalse = $DE9F

.endscope

.scope Operators continued
.scope Not

;; A nonzero operand: returns 0.
LoadFalse = $DE9F

.endscope
.endscope


;; An operand starting with a token other than `NOT`: `FN` goes to <Functions::Fn>, a function token to
;; `functionEntry`, and any other token to <EvaluateParenthesized>, which requires a parenthesis.
;; In: A = the token
;; Also: EVAL4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateFunctionOperand = $DEA4

;; Requires an opening parenthesis, evaluates an expression, and requires the closing parenthesis.
;; Out: Fac = the value, ValueType = its type, A = the character after the parenthesis
;; Errors: SYNTAX for a missing parenthesis, and those of <EvaluateExpression>
;; Also: PARCHK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateParenthesized = $DEB2

;; Requires and consumes a closing parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `)`
;; Also: CHKCLS (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCloseParenthesis = $DEB8

;; Requires and consumes an opening parenthesis.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not `(`
;; Also: CHKOPN (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckOpenParenthesis = $DEBB

;; Requires and consumes a comma.
;; Out: A = the next character, as <GetNextCharacter> returns it
;; Errors: SYNTAX if the character is not a comma
;; Also: CHKCOM (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckComma = $DEBE

;; Requires the character in A at <TextPointer>, then advances to the next character.
;; In: A = the character required
;; Out: A = the next character, as <GetNextCharacter> returns it, with its carry and zero
;; Errors: SYNTAX if the character does not match
;; Also: SYNCHR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
CheckCharacter = $DEC0

.scope CheckCharacter

;; Jumps to <GetNextCharacter> after a match.
;; Also: CHRGO5 (M6502)
ToGetNextCharacter = $DEC6

.endscope


;; Reports a syntax error.
;; Errors: SYNTAX
;; Also: SNERR (M6502, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
SyntaxError = $DEC9

;; Selects the unary-minus entry of <OperatorTable> and falls into <ApplyPrefixOperator>.
;; Also: DOMIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMinus = $DECE

;; Drops <EvaluateOperand>'s return address and jumps to <EvaluateExpression::Prefix> with Y = the operator's table
;; offset.
;; Also: GONPRC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyPrefixOperator = $DED0

;; Looks up the variable operand with <FindVariable> and falls into <LoadVariableValue>.
;; Also: ISVAR (M6502)
EvaluateVariable = $DED5

;; Leaves a string variable's descriptor address in <FacMantissa3> and <FacMantissa4>, and loads a numeric
;; variable's value into <Fac>.
;; In: A = the value's address (low byte), Y = its high byte, ValueType = the variable's type, IntegerType = negative
;;   for an integer variable
;; Out: FacMantissa3 = the value's address (low byte), FacMantissa4 = its high byte; for a number, Fac = its value
;; Also: ISVRET (M6502)
LoadVariableValue = $DED8

.scope LoadVariableValue

;; Returns with a string's descriptor address in <FacMantissa3> and <FacMantissa4>; nothing in AppleSoft branches
;; here, and the label is kept for its old name.
;; Also: STRRTS (M6502)
Return = $DEE4

;; Loads an integer variable through <FacMantissa3> and converts it to floating point.
;; For a real variable it returns nothing: the code after it, in the vendor's file, loads the value.
;; In: IntegerType = negative for an integer variable, FacMantissa3 = the value's address (low byte),
;;   FacMantissa4 = its high byte
;; Out: Fac = numeric value for an integer variable
;; Also: GOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadNumericVariable = $DEE5

;; A real variable: moves it into <Fac>. AppleSoft has no ST variable to test here, where Microsoft's source does.
;; Also: QSTATV (M6502)
LoadFloat = $DEF6

.endscope

.scope LoadVariableValue continued
.scope LoadNumericVariable

;; A real variable: goes on into the vendor's code that loads it.
;; Also: GOOOOO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NotInteger = $DEF6

.endscope
.endscope

.scope Functions continued

;; `SCRN(`: evaluates the coordinates and returns the low-resolution color there as a number: the Monitor's, or on the
;; IIc and the Apple IIgs that of `ReadLowResColor`, for either width.
;; Also: QSTAT1 (UNKN)
Scrn = $DEF9

.endscope


;; The evaluator's function entry: `SCRN(` goes to <Functions::Scrn>, and the other functions fall into the shared
;; function dispatch.
;; In: A = the function's token
;; Also: QSTAT2 (UNKN)
CheckScrnFunction = $DF0C

;; Parses a built-in function's arguments and dispatches through <FunctionTable>.
;;
;; The string slicing functions take a string and a byte argument; their descriptors and arguments are
;; stacked for the callee. Ordinary functions take one parenthesized expression.
;; Also: ISFUN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CallFunction = $DF10

.scope CallFunction

;; Ordinary function: evaluates the parenthesized argument.
;; Also: OKNORM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OneArgument = $DF3A

;; Stores the routine's address from <FunctionTable> in <FunctionJump>, calls it, then requires a numeric
;; result.
;; Also: FINGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dispatch = $DF3F

.endscope

.scope AppleSoft continued

;; Inherit: <Operators::Or>
;; Also: ANDOP (UNKN)
OrOperator = $DF4F

.endscope

.scope Operators continued

;; Computes Boolean OR on the numeric argument and <Fac>.
;; Out: Fac = zero or one
;; Also: OROP (M6502)
Or = $DF4F

.endscope

.scope AppleSoft continued

;; Inherit: <Operators::And>
;; Also: OROP1 (UNKN)
AndOperator = $DF55

.endscope

.scope Operators continued

;; Computes Boolean AND on the numeric argument and <Fac>.
;; Out: Fac = zero or one
;; Entry:
;;   LoadTrue = returns 1; <Operators::Or> branches here when either operand is nonzero
And = $DF55

.endscope

.scope AppleSoft continued

;; Inherit: <Operators::And::LoadFalse>
;; Also: OROP11 (UNKN)
AndLoadFalse = $DF5D

.endscope

.scope Operators continued
.scope And

;; A zero operand: returns 0.
LoadFalse = $DF5D

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Operators::And::LoadTrue>
;; Also: OROP12 (UNKN)
AndLoadTrue = $DF60

.endscope

.scope Operators continued
.scope And continued

;; Returns 1; <Operators::Or> branches here when either operand is nonzero.
LoadTrue = $DF60

.endscope
.endscope


;; Compares numeric or string operands and applies the relation mask.
;; In: carry = set for an argument string or clear for a number, ValueType = accumulator type,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Errors: TYPE MISMATCH if the operand types differ
;; See: <ApplyRelation::CompareStrings>, <Float::Compare>
;; Also: DOREL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyRelation = $DF65

.scope ApplyRelation

;; Compares bytes up to the shorter string's length, then compares lengths if needed.
;; In: ArgMantissa3 = the low byte of the argument's descriptor address, ArgMantissa4 = its high byte,
;;   FacMantissa3 = the low byte of the accumulator's descriptor address, FacMantissa4 = its high byte,
;;   RelationMask = relation mask
;; Out: Fac = zero or the variant's true value
;; Also: STRCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareStrings = $DF7D

;; Stores the length order (0, 1, $FF) for equal prefixes.
;; Also: STASGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLengthOrder = $DFA5

;; Counts down the shorter length; at its end uses the length order.
;; Also: NXTCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextByte = $DFAA

;; Turns the order in X into the carry form <ApplyRelation::ApplyMask> expects.
;; Also: QCOMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NumberResult = $DFB0

;; Compares one byte of each string.
;; Also: GETCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareByte = $DFB5

;; Maps the order to a relation bit and masks it with <RelationMask>.
;; Also: DOCMP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplyMask = $DFC1

;; Jumps on to <Float::ConvertSignedByte> with the result.
;; Also: GOFLOT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToConvertSignedByte = $DFCA

.endscope

.scope Functions continued

;; `PDL`: reads the numbered paddle through the Monitor and returns its value.
;; Also: PDL (UNKN)
Pdl = $DFCD

.endscope

.scope Statements continued

;; Consumes the comma between arrays in a `DIM` statement, then dimensions the next array.
;; Errors: SYNTAX if no comma follows
;; Also: DIM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DimNextArray = $DFD6

;; Dimensions each array in a comma-separated `DIM` statement.
;;
;; The nonzero character in X becomes <Dimensioning>, which tells the variable search to create arrays with the
;; supplied bounds and to reject an array that already exists.
;; In: A = the first character of the array's name
;; Also: DIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Dim = $DFD9

.endscope

.scope Statements continued
.scope Dim

;; Calls <FindVariable::WithDimensionFlag>, which creates the array.
;; Also: DIM1 (M6502)
DefineArray = $DFDA

;; Rereads the current character; a non-terminator goes back to <Statements::DimNextArray>.
;; Also: DIMCON (M6502)
CheckMore = $DFDD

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
FindVariable = $DFE3

.scope FindVariable

;; Starts with A = first character and X = dimension flag.
;; Also: PTRGT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
WithDimensionFlag = $DFE8

;; Starts with A = first character, retaining the current dimension flag.
;; Also: PTRGT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
KeepDimensionFlag = $DFEA

;; Jumps to <SyntaxError> for a bad first character or a forbidden `%`.
;; Also: INTERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSyntaxError = $DFF4

;; Clears <ValueType> and <IntegerType> and reads the second character.
;; Also: PTRGT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValidFirst = $DFF7

.endscope

.scope AppleSoft continued

;; Inherit: <FindVariable::AfterVectors>
;; Also: PTRGT4 (UNKN)
AfterVectors = $E007

.endscope

.scope FindVariable continued

;; The code after AppleSoft's fixed jumps at $E000 (to <ColdStart> and <CommandLoop>) and its model byte.
AfterVectors = $E007

;; Keeps a letter or digit as the second name character.
;; Also: ISSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SecondCharacter = $E011

;; Consumes further letters and digits.
;; Also: EATEM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipRest = $E012

;; `$` makes a string: sets <ValueType> and the second byte's bit 7.
;; Also: NOSEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSuffix = $E01C

;; `%` makes an integer (a syntax error where subscripts are not allowed) and sets both bytes' bit 7.
;; Also: NOTSTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckInteger = $E026

;; Sets bit 7 of the second name byte and consumes the suffix.
;; Also: TURNON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MarkSecond = $E036

;; Stores the second byte and compares the next character, ORed with <SubscriptMode>, with `(`.
;; Also: STRNAM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSubscript = $E03D

.endscope

.scope AppleSoft continued

;; Inherit: <FindVariable::ToChooseArrayLookup>
;; Also: STRNA1 (UNKN)
ToChooseArrayLookup = $E046

.endscope

.scope FindVariable continued

;; Jumps to <Variables::ChooseArrayLookup>.
ToChooseArrayLookup = $E046

.endscope

.scope AppleSoft continued

;; Inherit: <FindVariable::NoParenthesis>
;; Also: STRNA2 (UNKN)
NoParenthesis = $E049

.endscope

.scope FindVariable continued

;; No `(`: bit 7 of <SubscriptMode> searches the scalars, bit 6 goes to the existing-array lookup, and a
;; zero <SubscriptMode> falls into <SearchScalars>.
NoParenthesis = $E049

.endscope

.scope AppleSoft continued

;; Inherit: <FindVariable::SearchScalars>
;; Also: STRNA3 (UNKN)
SearchScalars = $E04F

.endscope

.scope FindVariable continued

;; Clears <SubscriptMode> and starts at <VariablesStart>.
SearchScalars = $E04F

;; Stores the entry pointer's high byte (start, and on a page crossing).
;; Also: STXFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEntryHigh = $E059

;; Stores the low byte; at <ArraysStart> the name is not found.
;; Also: LOPFND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $E05B

;; Compares both name bytes with <VariableName>.
;; Also: LOPFN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $E065

;; Steps past an entry and loops.
;;
;; Only a table that wrapped past $FFFF would fall out of the routine, into the code after it.
;; Also: NOTIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $E073

.endscope


;; Tests whether A holds an uppercase letter, $41 through $5A.
;;
;; The two subtractions take $5B and then $A5 from the character, $100 in all, so A comes back unchanged.
;; In: A = character, decimal = clear
;; Out: carry = set for A through Z, clear otherwise
;; Keeps: A, X, Y
;; Also: ISLETC (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IsLetter = $E07D

.scope IsLetter

;; Returns; a character below `A` branches here.
;; Also: ISLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E086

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
NotFound = $E087

;; Returns the address of the shared zero without allocating a variable.
;;
;; BASIC 1 and AppleSoft place two zero bytes here. BASIC 2 and 4 use bytes within <Float::Half> instead.
;; Out: A = low address, Y = high address
;; Also: LDZR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnZero = $E095

.endscope

.scope AppleSoft continued

;; Inherit: <ZeroVariable>
;; Also: SIMZER (UNKN)
SimpleZero = $E09A

.endscope


;; Two zero bytes that an absent scalar reads: AppleSoft's own, rather than <ZeroValue>.
ZeroVariable = $E09A

.scope Variables continued

;; Rejects the names the PET reserves, and returns the zero for `TI$`; other names fall into <Create>.
;;
;; Where `clockNames` is 1 (the PET), `TI` is rejected with a syntax error and `TI$` gets the zero; where
;; `statusName` is 1 (the PET), `ST`; where `diskNames` is 1 (BASIC 4), `DS` and `DS$`. In AppleSoft it is empty.
;; In: VariableName = encoded name, Y = 0
;; Errors: SYNTAX for a reserved name
;; Also: NOTEVL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckReservedName = $E09C

.endscope

.scope Variables continued
.scope CheckReservedName

;; Checks for `ST`.
;; Also: QSTAVR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckStatus = $E09C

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
Create = $E09C

.endscope

.scope Variables continued
.scope Create

;; Stores the arrays' new end and moves them.
;; Also: NOTEVE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetNewEnd = $E0B2

.endscope
.endscope

.scope Variables continued

;; Returns the value address two bytes after the scalar entry at <SourceStart>.
;; In: SourceStart = scalar entry address, decimal = clear
;; Out: A = low value address, Y = high value address, VariablePointer = value address
;; Also: FINPTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ValueAddress = $E0DE

.endscope

.scope Variables continued
.scope ValueAddress

;; Stores <VariablePointer> and returns.
;; Also: FINNOW (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $E0E8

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
ElementsStart = $E0ED

.endscope

.scope AppleSoft continued

;; Inherit: <Variables::ElementsStart::FromCount>
;; Also: FMAPT1 (UNKN)
ElementsStartFromCount = $E0EF

.endscope

.scope Variables continued
.scope ElementsStart

;; Computes the start of array values with the dimension count already in A.
FromCount = $E0EF

;; Stores <ArrayPointer> and returns.
;; Also: JSRGM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $E0F9

.endscope
.endscope


;; The packed -32768 that <FacToInteger> compares with <Fac>: a four-byte prefix, or all five bytes where the build
;; passes `fifthByte` (the VIC-20 and the 64).
;;
;; <Float::Compare> reads five bytes: without `fifthByte` the fifth is the $20 JSR opcode at <EvaluateSubscript>, not a
;; zero byte; `fifthByte` gives it a zero of its own.
;; Also: N32768 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinimumInteger = $E0FE

;; Evaluates the next subscript and converts it to a nonnegative integer.
;;
;; <GetNextCharacter> advances to the expression before the selected evaluator is called.
;; In: TextPointer = character immediately before the expression
;; Out: ArrayIndex = integer subscript, high byte first in <FacMantissa3>/<FacMantissa4>
;; Errors: TYPE MISMATCH if the selected evaluator or <FacToNonnegativeInteger> checks the type and the result is a
;;   string, ILLEGAL QUANTITY if <FacToNonnegativeInteger> rejects the value
;; See: <FacToNonnegativeInteger>
;; Also: INTIDX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateSubscript = $E102

;; Converts a nonnegative <Fac> to an integer.
;;
;; When selected, the type check runs before the sign check. Otherwise the caller must supply a numeric result.
;; A set sign bit is rejected even when the exponent is zero.
;; In: Fac = numeric result, ValueType = result type when the type check is selected
;; Out: FacMantissa3 = the integer's high byte, FacMantissa4 = its low byte
;; Errors: TYPE MISMATCH if the selected type check rejects a string, ILLEGAL QUANTITY if negative or too large
;; See: <FacToInteger>
;; Also: POSINT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FacToNonnegativeInteger = $E108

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
FacToInteger = $E10C

.scope FacToInteger

;; A nonzero result (Compare unequal, or <FacSign> negative) goes to ILLEGAL QUANTITY.
;; Also: NONONO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FailUnlessEqual = $E119

;; Converts <Fac> without checking its type, sign or range.
;; See: <Float::ToLongInteger>
;; Also: QINTGO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToLongInteger = $E11B

.endscope

.scope AppleSoft continued

;; Inherit: <Variables::ChooseArrayLookup>
;; Also: QINTG1 (UNKN)
ChooseArrayLookup = $E11E

.endscope

.scope Variables continued

;; Enters array parsing, or skips the subscripts for an existing-array lookup.
;; In: SubscriptMode = 0 for ordinary subscripts, nonzero for the existing-array path
;; See: <Variables::FindArray>, <Variables::FindArray::Search>
ChooseArrayLookup = $E11E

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
FindArray = $E122

.endscope

.scope Variables continued
.scope FindArray

;; Evaluates one subscript and swaps it under the saved flags on the stack; loops while a comma follows.
;; Also: INDLOP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $E12C

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Variables::FindArray::Search>
;; Also: INDLO1 (UNKN)
FindArraySearch = $E169

.endscope

.scope Variables continued
.scope FindArray continued

;; Starts the table search at <ArraysStart>; <Variables::ChooseArrayLookup> enters here to skip the
;; subscripts.
Search = $E169

;; Points <SourceStart> at the next array header and stops at <ArraysEnd>.
;; Also: LOPFDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckEnd = $E16D

;; Compares the header's two name bytes with <VariableName>.
;; Also: LOPFDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareName = $E179

;; Adds the header's length to <SourceStart>; on an address carry falls into <BadSubscriptError>, which a table
;; that ends below $FFFF never reaches.
;; Also: NMARY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextArray = $E188

.endscope
.endscope


;; Reports a bad subscript.
;;
;; It loads the error and skips <IllegalQuantityError>'s load with a `BIT`.
;; Errors: BAD SUBSCRIPT
;; Also: BSERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BadSubscriptError = $E196

;; Reports ILLEGAL QUANTITY.
;; Errors: ILLEGAL QUANTITY
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with
;;   `REDIM'D ARRAY`
;; Also: FCERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IllegalQuantityError = $E199

.scope IllegalQuantityError

;; Jumps to <ReportError> with the error in X; <Variables::ArrayFound> branches here with `REDIM'D ARRAY`.
;; Also: ERRGO3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $E19B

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
ArrayFound = $E19E

.endscope

.scope AppleSoft continued

;; Inherit: <Variables::ArrayFound::CheckDimensions>
;; Also: GOTAR1 (UNKN)
ArrayFoundCheckDimensions = $E1AA

.endscope

.scope Variables continued
.scope ArrayFound

;; An ordinary reference: sets <ArrayPointer> and compares the number of subscripts with the header's.
CheckDimensions = $E1AA

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Variables::ArrayMissing>
;; Also: GOTAR2 (UNKN)
ArrayMissing = $E1B8

.endscope

.scope Variables continued

;; Goes on to create a missing array, or reports OUT OF DATA for the existing-array lookup (AppleSoft).
;; In: SubscriptMode = zero for an ordinary reference
;; Errors: OUT OF DATA for the existing-array lookup
ArrayMissing = $E1B8

;; Builds an array descriptor and clears its values after checking that the allocation fits.
;;
;; <Statements::Dim> supplies each upper bound; implicit arrays use 11 elements per dimension. <MultiplyByBound>
;; checks for overflow while multiplying the dimensions by the element size. <Statements::Dim> returns after
;; allocation; a normal reference continues into <ElementAddress> to find the requested element.
;; In: SourceStart = where the header goes (<ArraysEnd>), Counter = the number of subscripts on the stack
;; Errors: OUT OF MEMORY when the array does not fit; for an element reference, then BAD SUBSCRIPT for a
;;   subscript out of bounds
;; Also: NOTFDD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CreateArray = $E1C1

.endscope

.scope Variables continued
.scope CreateArray

;; Element size so far: 5, minus 1 if the first name byte has bit 7 set; now tests the second byte.
;; Also: NOTFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $E1D5

;; Saves the element size (5, 3 or 2) in <LinearIndex> and writes the dimension count.
;; Also: STOMLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSize = $E1DE

;; Takes the next bound: 11 by default, or the stacked DIM subscript plus one.
;; Also: LOPPTA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextDimension = $E1E7

;; Writes the bound high byte first and multiplies it into the running size.
;; Also: NOTDIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreBound = $E1F7

;; Checks the new <ArraysEnd> with <CheckFreeMemory> and stores it, then clears the values page by page.
;; Also: GREASE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRoom = $E21A

;; Zeroes the bytes of one page of values downward.
;; Also: ZERITA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $E229

;; Moves <ArrayPointer> down a page and counts pages, then writes the header's length.
;; Also: DECCUR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextPage = $E22E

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
ElementAddress = $E24B

.endscope

.scope Variables continued
.scope ElementAddress

;; Pops the next subscript into <ArrayIndex> and compares it with the bound, high byte first.
;; Also: INLPNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextSubscript = $E253

;; Jumps to <BadSubscriptError> for a subscript at or above its bound.
;; Also: BSERR7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToBadSubscriptError = $E269

;; Jumps to <ReportOutOfMemory>; <CreateArray> and <MultiplyUnsigned> branch here on overflow.
;; Also: OMERR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOutOfMemoryError = $E26C

;; High byte below the bound: skips the bound's low byte.
;; Also: INLPN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipLow = $E26F

;; Multiplies the index so far by this dimension's bound and adds the subscript's low byte.
;; Also: INLPN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
InBounds = $E270

;; Adds the subscript's high byte and counts down the dimensions.
;; Also: ADDIND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSubscript = $E281

;; Element size so far from the first name byte; now tests the second.
;; Also: NOTFL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckSecond = $E292

;; Multiplies the linear index by the element size and adds <ArrayPointer> to give <VariablePointer>.
;; Also: STOML1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleBySize = $E298

;; Returns; <CreateArray> (for DIM) and <RejectDirectMode> branch here as the nearest `RTS`.
;; Also: DIMRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E2AC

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
MultiplyByBound = $E2AD

;; Multiplies <LinearIndex> by A:<Addend>, with A holding the high byte.
;;
;; This entry likewise consumes <LinearIndex>, leaving it zero on successful return.
;; In: A = high multiplier byte, Addend = low multiplier byte, LinearIndex = multiplicand
;; Out: X = low product byte, A = high product byte, Y = high product byte
;; Errors: OUT OF MEMORY on 16-bit overflow
;; Uses: Addend, DigitCount, LinearIndex
;; Also: UMULTD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUnsigned = $E2B6

.endscope

.scope Variables continued
.scope MultiplyUnsigned

;; Doubles the partial product in X/Y and adds the multiplier when the bit shifted out of <LinearIndex> is set.
;; Also: UMULTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $E2C0

;; Counts down <DigitCount>, once for each of the 16 bits, and loops to <NextBit>.
;; Also: UMLCNT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountBit = $E2D9

;; The routine's RTS; nothing branches here, and the label is kept for its old name.
;; Also: UMLRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E2DD

.endscope
.endscope

.scope Functions continued

;; Collects unused strings and returns free space between <ArraysEnd> and <StringsBottom> in <Fac>.
;;
;; If the argument is a string, its temporary descriptor is released before collection. The 16-bit
;; difference is converted as a signed integer, so free space of 32768 bytes or more appears negative.
;; Also: FRE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fre = $E2DE

.endscope

.scope Functions continued
.scope Fre

;; Collects garbage and subtracts.
;; Also: NOFREF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Collect = $E2E5

.endscope
.endscope


;; Converts the signed 16-bit value in A:Y to floating point in <Fac>.
;; In: A = high byte, Y = low byte
;; Out: Fac = numeric result, ValueType = numeric
;; Also: GIVAYF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnSignedWord = $E2F2

.scope Functions continued

;; Returns the current text output column in <Fac>.
;; Also: POS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Pos = $E2FF

.endscope


;; Converts the unsigned byte in Y to floating point in <Fac>.
;; In: Y = value
;; Out: Fac = numeric result, ValueType = numeric
;; Also: SNGFLT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnByte = $E301

;; Rejects a statement in direct mode.
;;
;; Where the undefined-function check tests the argument's high byte, `UndefinedFunction` follows inside the
;; routine: `FN` enters there to report UNDEF'D FUNCTION, and the direct-mode path's `BIT` skips its load.
;; Errors: ILLEGAL DIRECT when no program line is executing
;; Entry:
;;   ToError = jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN`
;;     enters here
;; Also: ERRDIR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RejectDirectMode = $E306

.scope RejectDirectMode

;; Reports a call to a function with no definition.
;; Also: ERRGUF (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
UndefinedFunction = $E30E

;; Jumps to <ReportError> with the error in X; where `earlyCheck` is 1 (BASIC 1 by default), `FN` enters here.
;; Also: ERRGO1 (M6502, HV1, HV1R)
ToError = $E310

.endscope

.scope Statements continued

;; Defines a single-argument numeric function from the rest of the current program statement.
;;
;; The function entry records the expression's text pointer and the argument variable's value pointer.
;; The formula is evaluated when called, not when defined.
;; Errors: ILLEGAL DIRECT in direct mode, TYPE MISMATCH for a string name or argument
;; Also: DEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Def = $E313

.endscope


;; Parses FN and its name, finding or creating the function's scalar entry.
;; Out: FunctionPointer = function entry value address
;; Also: GETFNM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadFunctionName = $E341

.scope Functions continued

;; Calls a user-defined function with a numeric argument.
;;
;; The argument variable's old value and the caller's text pointer are saved on the stack. The function
;; expression is evaluated with the new argument, then both are restored. An undefined function is an error.
;; The early check tests the low byte of the argument variable's address for none, so it also takes a function
;; whose argument variable's address ends in $00 as undefined.
;; Out: Fac = function result
;; Also: FNDOER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fn = $E354

.endscope

.scope Functions continued
.scope Fn

;; Pushes the argument variable's five bytes.
;; Also: DEFSTF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveArgument = $E378

.endscope
.endscope


;; Copies five stacked bytes into the destination at <FunctionPointer>.
;;
;; DEF uses this to install its text and argument pointers; <Functions::Fn> uses it to restore the argument value.
;; Also: DEFFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PopToFunctionPointer = $E3AF

.scope PopToFunctionPointer

;; Returns.
;; Also: DEFRTS (M6502)
Done = $E3C4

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
Str = $E3C5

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
FromNumberBuffer = $E3CF

;; Allocates space for a result string, saving the current descriptor pointer in <DescriptorPointer>.
;; In: A = string length, FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte
;; Out: DescriptorPointer = original descriptor address, NewDescriptor = length and character address
;; Also: STRINI (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AllocateForFac = $E3D5

;; Allocates space and builds a temporary descriptor without saving the previous descriptor.
;;
;; With the linked allocator, a zero-length descriptor has low address byte zero and the entry's Y as its
;; unused high byte. When reached through <Strings::AllocateForFac>, Y is the original <FacMantissa4>.
;; In: A = string length
;; Out: NewDescriptor = length and character address, A = the length, X = the address's low byte, Y = its high byte
;; Errors: OUT OF MEMORY if the string does not fit after collection
;; Also: STRSPA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Allocate = $E3DD

;; Builds a temporary string from text beginning at A:Y, stopping at a quote or zero.
;;
;; For a quoted literal the leading quote has already been consumed; a closing quote is skipped.
;; See: <Strings::FromTextUntil>
;; In: A = low text address, Y = high text address
;; Out: FacMantissa3 = temporary descriptor pointer (low byte), FacMantissa4 = 0,
;;   SecondStringPointer = position after a quote or at zero
;; Errors: FORMULA TOO COMPLEX if no temporary descriptor is available, or OUT OF MEMORY while copying
;; Also: STRLIT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromText = $E3E7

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
FromTextUntil = $E3ED

.endscope

.scope Strings continued
.scope FromTextUntil

;; Reads characters until a terminator.
;; Also: STRGET (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scan = $E3F7

;; Sets carry to skip a closing quote.
;; Also: STRFIN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtDelimiter = $E404

;; Clears carry: the terminator is not skipped.
;; Also: STRFI1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AtZero = $E408

;; Stores the length and the end position in <SecondStringPointer>.
;; Also: STRFI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetLength = $E409

;; Chooses copying by the text's page.
;; Also: STRST2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPage = $E415

;; Allocates and copies the text into string space.
;; Also: STRCP (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
CopyText = $E41F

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
PushTemporary = $E42A

.endscope

.scope Strings continued
.scope PushTemporary

;; Jumps to <ReportError> with the error in X; both allocators branch here with `OUT OF MEMORY`.
;; Also: ERRGO2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToError = $E432

;; Stores the descriptor and advances <NextTemporary> and <LastTemporary>.
;; Also: PUTNW1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Store = $E435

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
ReserveSpace = $E452

.endscope

.scope Strings continued
.scope ReserveSpace

;; Computes <StringsBottom> minus the length.
;; Also: TRYAG2 (M6502, HV1, HV1R, HV2, BV20, BC64)
Try = $E454

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::ReserveSpace::CheckRoom>
;; Also: TRYAG3 (M6502)
UnlinkedCheckRoom = $E45F

.endscope

.scope Strings continued
.scope ReserveSpace continued

;; Compares the new bottom with <ArraysEnd> (equality fits). Its old name is another step's in BASIC 4, so each
;; vendor's historical names give it (Basic.md E4).
CheckRoom = $E45F

;; Sets <StringsBottom> and <NewString> to the new bottom; returns X/Y = address, A = length.
;; Also: STRFRE (M6502, HV1, HV1R, HV2, BV20, BC64)
Take = $E469

;; Collects once (`OUT OF MEMORY` if already collected) and retries a nonempty request.
;; Also: GARBAG (M6502, HV1, HV1R, HV2, BV20, BC64)
Collect = $E474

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
CollectGarbage = $E484

.endscope

.scope Strings continued
.scope CollectGarbage

;; Sets <StringsBottom> to the top of the collected strings, clears the best candidate and starts at the
;; temporaries.
;; Also: FNDVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
NextPass = $E488

;; Considers each temporary descriptor up to <NextTemporary>.
;; Also: TVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanTemporaries = $E4A0

;; Sets the step to a scalar entry's size and starts at <VariablesStart>.
;; Also: SVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
StartScalars = $E4A9

;; Stops at <ArraysStart>.
;; Also: SVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanScalars = $E4B5

;; Considers one scalar if it is a string variable.
;; Also: SVARGO (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckScalar = $E4BD

;; Sets <ArrayPointer> to the arrays and the step to a descriptor's size.
;; Also: ARYVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
StartArrays = $E4C2

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::NextArray>
;; Also: ARYVA2 (M6502)
CollectorNextArray = $E4CA

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads the next array's address.
NextArray = $E4CA

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::CheckArraysEnd>
;; Also: ARYVA3 (M6502)
CollectorCheckArraysEnd = $E4CE

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; At <ArraysEnd> the scan is over: moves the best string.
CheckArraysEnd = $E4CE

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::ReadArray>
;; Also: ARYVGO (M6502)
CollectorReadArray = $E4D9

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Advances <ArrayPointer> past this array and, for a string array, points <Pointer1> at its first element.
ReadArray = $E4D9

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::ElementsReady>
;; Also: ARYGET (M6502)
CollectorElementsReady = $E50A

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Loads <Pointer1>'s high byte for the element loop.
ElementsReady = $E50A

;; Stops at the array's end (<ArrayPointer>).
;; Also: ARYSTR (M6502, HV1, HV1R, HV2, BV20, BC64)
ScanElements = $E50C

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::CheckElement>
;; Also: GOGO (M6502)
CollectorCheckElement = $E514

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Considers one element's descriptor.
CheckElement = $E514

;; Considers a scalar string descriptor during garbage collection, skipping other scalar types.
;; Also: DVARS (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderScalar = $E519

;; Considers the descriptor at <Pointer1> for the current garbage-collection pass.
;;
;; <CollectorStep> is the descriptor stride, either three bytes for a temporary or array element or seven for
;; a scalar variable. Empty strings need no storage moved.
;; Also: DVAR (M6502, HV1, HV1R, HV2, BV20, BC64)
ConsiderDescriptor = $E523

;; Compares the string's address with <CollectorTop> (the best so far).
;; Also: DVAR2 (M6502, HV1, HV1R, HV2, BV20, BC64)
CheckBest = $E538

;; Records the string's address in <CollectorTop>, the descriptor in <CollectorPointer> and the step in
;; <CollectorOffset>.
;; Also: DVAR3 (M6502, HV1, HV1R, HV2, BV20, BC64)
NewBest = $E542

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Strings::CollectGarbage::Advance>
;; Also: DVARTS (M6502)
CollectorAdvance = $E552

.endscope

.scope Strings continued
.scope CollectGarbage continued

;; Adds the step (<CollectorStep>) to <Pointer1>.
Advance = $E552

;; Returns with X = <Pointer1>'s high byte and Y = 0 (also the collector's exit when nothing is left to move).
;; Also: GRBRTS (M6502, HV1, HV1R, HV2, BV20, BC64)
Return = $E55D

;; Moves the string chosen by the completed scan and rewrites its descriptor.
;; Also: GRBPAS (M6502, HV1, HV1R, HV2, BV20, BC64)
MoveBest = $E562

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
Concatenate = $E597

.endscope

.scope Strings continued
.scope Concatenate

;; Allocates the combined string and copies the two strings into it.
;; Also: SIZEOK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LengthOk = $E5B7

.endscope
.endscope

.scope Strings continued

;; Copies the characters described by <StringPointer> to <NewString>, from the last character to the first.
;; In: StringPointer = descriptor address, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, X = source low byte, Y = 0
;; See: <Strings::CopyFrom>, <Strings::CopyBytes>
;; Also: MOVINS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyString = $E5D4

;; Copies A bytes from X:Y to <NewString> and advances the destination pointer.
;; In: A = length, X = source low byte, Y = source high byte, NewString = destination, decimal = clear
;; Out: NewString = destination after the copy, Pointer1 = source address, Y = 0
;; Keeps: X
;; See: <Strings::CopyBytes>
;; Also: MOVSTR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFrom = $E5E2

;; Copies A bytes from <Pointer1> to <NewString> and advances the destination pointer.
;;
;; Bytes are copied in descending offset order, including across page boundaries. If the ranges overlap,
;; the destination must not start below the source. A zero length reads and writes no characters.
;; In: A = length, Pointer1 = source address, NewString = destination, decimal = clear
;; Out: A = destination low byte after the copy, Y = 0, NewString = destination after the copy
;; Keeps: X
;; Also: MOVDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyBytes = $E5E6

.endscope

.scope Strings continued
.scope CopyBytes

;; Copies one byte downward.
;; Also: MOVLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $E5EA

;; Loops while bytes remain.
;; Also: QMOVE (M6502)
CheckMore = $E5EF

;; Adds the length to <NewString>.
;; Also: MVDONE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Advance = $E5F3

;; Returns.
;; Also: MVSTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E5FC

.endscope
.endscope

.scope Strings continued

;; Checks the <Fac> type, then releases its descriptor if it is the latest temporary.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; See: <Strings::ReleaseFac>, <Strings::ReleaseDescriptor>
;; Also: FRESTR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ReleaseFacString = $E5FD

;; Releases the <Fac> string without checking its type.
;; In: FacMantissa3 = descriptor address (low byte), FacMantissa4 = its high byte, decimal = clear
;; Out: A = length, X = character address low byte, Y = character address high byte, Pointer1 = character address
;; See: <Strings::ReleaseDescriptor>
;; Also: FREFAC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseFac = $E600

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
ReleaseDescriptor = $E604

.endscope

.scope Strings continued
.scope ReleaseDescriptor

;; Pulls the length back into A.
;; Also: FREPLA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreLength = $E62F

;; Stores the address in <Pointer1> and returns.
;; Also: FRETRT (M6502, HV1, HV1R, HV2, BV20, BC64)
StoreAddress = $E630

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
ReleaseTemporary = $E635

.endscope

.scope Strings continued
.scope ReleaseTemporary

;; Returns; where `linkedRelease` is 1 (BASIC 4), <Strings::ReleaseDescriptor> branches here.
;; Also: FRERTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E645

.endscope
.endscope

.scope Functions continued

;; Returns `CHR$(n)`, a one-byte string containing the value of n.
;;
;; It discards the function dispatcher's return, so that <CallFunction> does not check for a number.
;; Errors: ILLEGAL QUANTITY if the argument cannot be converted to a byte
;; Also: CHR (M6502)
Chr = $E646

.endscope

.scope Functions continued
.scope Chr

;; Jumps to <Strings::PushTemporary>.
;; Also: RLZRET (M6502)
ToPushTemporary = $E657

.endscope
.endscope

.scope Functions continued

;; Returns the leftmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: LEFT (M6502)
Left = $E65A

;; Shared by `LEFT$`, `RIGHT$` and `MID$`: allocates the slice, releases the source and copies from its start
;; offset, then pushes the result as a temporary.
;; In: A = the start offset, X = the count, carry = clear to use them, set to take the whole string from offset
;;   0, DescriptorPointer = the source descriptor, Y = 0
;; Entry:
;;   CountInX = takes the count from X; <Mid> branches here
;;   CountInA = pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here
;; Also: RLEFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Slice = $E660

.endscope

.scope Functions continued
.scope Slice

;; Pushes the start offset.
;; Also: RLEFT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PushStart = $E666

;; Takes the count from X; <Mid> branches here.
;; Also: RLEFT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInX = $E667

;; Pushes the count in A, allocates it and releases the source descriptor; <Mid> branches here.
;; Also: RLEFT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CountInA = $E668

;; Copies the characters and pushes the result.
;; Also: PULMOR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Copy = $E67F

.endscope
.endscope

.scope Functions continued

;; Returns the rightmost requested characters, or the whole string if the count exceeds its length.
;;
;; Errors: ILLEGAL QUANTITY for a zero count where `rejectZeroSlices` is 1
;; Also: RIGHT (M6502)
Right = $E686

;; Returns `MID$(string, start [, length])`, with a one-based start and an optional length.
;;
;; A start beyond the end produces an empty string; a length extending past the end is shortened.
;;
;; Errors: ILLEGAL QUANTITY for a zero start
;; Also: MID (M6502)
Mid = $E691

.endscope

.scope Functions continued
.scope Mid

;; Gets the descriptor and start with <Functions::SliceArguments>.
;; Also: MID2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HaveLength = $E6A2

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
SliceArguments = $E6B9

;; Returns the length of a string in <Fac>.
;;
;; Where `sharedLenJump` is 1 (BASIC 1), <Asc> jumps to this routine's `ToFloat`, the jump to <ReturnByte>.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Len = $E6D6

;; Checks and releases a string, returning its length and character address for string functions.
;; Out: A = length, Y = length, zero = set for an empty string, X = 0, Pointer1 = character address,
;;   ValueType = numeric
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: LEN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReleaseArgument = $E6DC

;; Returns the first character's byte value in <Fac>.
;; Errors: TYPE MISMATCH if <Fac> is not a string, ILLEGAL QUANTITY for an empty string
;; Also: ASC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Asc = $E6E5

;; Jumps to <IllegalQuantityError>, shared by the string functions, <ConvertToByte> and the memory statements.
;; Also: GOFUC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantityError = $E6F2

.endscope


;; Advances past the current character and reads a byte-valued numeric expression.
;; Also: GTBYTC (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SkipAndEvaluateByte = $E6F5

;; Reads a byte-valued numeric expression.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it, TextPointer = terminating
;;   character
;; Errors: TYPE MISMATCH for a string, ILLEGAL QUANTITY if the value is outside the byte range
;; Also: GETBYT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
EvaluateByte = $E6F8

;; Converts <Fac> to a nonnegative byte and refreshes the current text character.
;; Out: X = value, A = the current character, as <GetCurrentCharacter> returns it
;; Errors: ILLEGAL QUANTITY if the value is outside the byte range
;; Also: CONINT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertToByte = $E6FB

.scope ConvertToByte

;; Jumps to <GetCurrentCharacter>.
;; Also: CHRGO2 (M6502)
ToGetCurrentCharacter = $E704

.endscope

.scope Functions continued

;; Converts the numeric prefix of a string to <Fac>; an empty string yields zero.
;;
;; The byte immediately after the counted characters must be writable. It is saved and replaced with zero for
;; <Float::ReadNumber>; on success, that byte and the caller's <TextPointer> are restored. An error from
;; <Float::ReadNumber> bypasses restoration.
;; Errors: TYPE MISMATCH if <Fac> is not a string
;; Also: VAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Val = $E707

.endscope

.scope Functions continued
.scope Val

;; Saves the byte after the string, writes a terminator and parses the number.
;; Also: VAL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetEnd = $E727

.endscope
.endscope


;; Sets <TextPointer> from <SecondStringPointer>.
;;
;; After <Strings::FromTextUntil> that moves past the scanned text; after <Functions::Val> it restores the caller's
;; position.
;; Also: ST2TXT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetTextPointer = $E73D

.scope SetTextPointer

;; Returns.
;; Also: VALRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E745

.endscope


;; Reads an address expression followed by a comma and a byte expression.
;;
;; The address is placed in <PokeAddress> before the byte is evaluated. A nested <Functions::Peek> can change it
;; when that entry is configured not to preserve <PokeAddress>.
;; Out: X = byte value, TextPointer = terminating character
;; See: <EvaluateNumber>, <ConvertToAddress>, <ReadCommaAndByte>
;; Also: GETNUM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadAddressAndByte = $E746

.scope AppleSoft continued

;; Inherit: <::ReadCommaAndByte>
;; Also: COMBYTE (ASTIL, AS82)
ReadCommaAndByte = $E74C

.endscope


;; Requires a comma and reads the following byte expression.
;;
;; Out: X = byte value, TextPointer = terminating character
;; See: <CheckComma>, <EvaluateByte>
;; Also: COMBYT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReadCommaAndByte = $E74C

;; Converts <Fac> to a 16-bit address in <PokeAddress>.
;;
;; An exponent of $91 or more is rejected. When the sign check is selected, a set sign bit in <FacSign> is also
;; rejected; otherwise negative values are rounded down by <Float::ToLongInteger> and their low 16 bits wrap as an
;; address.
;; Out: PokeAddress = address, A = high byte, Y = low byte
;; Errors: ILLEGAL QUANTITY for an exponent or sign rejected by this configuration
;; Also: GETADR (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
ConvertToAddress = $E752

.scope Functions continued

;; Returns the byte at the address in <Fac> as a floating-point number.
;;
;; Configurations either restore the previous <PokeAddress> or leave the read address there. With the optional ROM
;; guard, addresses whose high byte is at least the high byte of `ROMLOC` and less than that of `LASTWR` return
;; zero without reading memory; the page containing `LASTWR` itself remains readable.
;; Errors: ILLEGAL QUANTITY if <ConvertToAddress> rejects the address
;; Also: PEEK (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Peek = $E764

.endscope

.scope Functions continued
.scope Peek

;; Reads the byte at <PokeAddress> into A and Y.
;; Also: GETCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Fetch = $E76F

;; Restores <PokeAddress> where selected, then jumps to <ReturnByte>; the ROM guard branches here with Y = 0.
;; Also: DOSGFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToReturnByte = $E772

.endscope
.endscope

.scope Statements continued

;; Stores the byte from a POKE statement at its specified address.
;;
;; The byte expression may call <Functions::Peek>; its address-preservation configuration determines whether that
;; nested call leaves the original destination in <PokeAddress>.
;; See: <ReadAddressAndByte>
;; Also: POKE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poke = $E77B

.endscope

.scope AppleSoft continued

;; `WAIT`'s handler, under AppleSoft's own label for it.
;; Inherit: <Statements::Wait>
;; Also: WAIT (UNKN)
Wait = $E784

.endscope

.scope Statements continued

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
Wait = $E784

.endscope

.scope Statements continued
.scope Wait

;; Stores X as <WaitXorMask>; the hidden-message extension (BASIC 2's, and BASIC 1's when `WAIT_EASTER_EGG` is
;; 1) continues here.
;; Also: STORDO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreMask = $E793

;; The polling loop.
;; Also: WAITER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Poll = $E797

;; Returns; <Float::AlignAndAdd> branches here as its own return.
;; Also: ZERRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E79F

.endscope
.endscope

.scope Float continued

;; Adds one half to <Fac>.
;; See: <Float::AddPacked>, <Float::Half>
;; Also: FADDH (M6502, ASTIL, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddHalf = $E7A0

;; Subtracts <Fac> from a packed number, leaving the result in <Fac>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Also: FSUB (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromPacked = $E7A7

;; Subtracts <Fac> from the unpacked argument accumulator.
;; Also: FSUBT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SubtractFromArg = $E7AA

;; Shifts the smaller operand right through <Float::ShiftRight> (eight bits or more), then joins
;; <Float::AlignAndAdd::Combine>.
;; Also: FADD5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftAndAdd = $E7B9

;; Adds a packed number to <Fac>, leaving the result in <Fac>.
;;
;; The smaller mantissa is shifted to align exponents; equal signs add and opposite signs subtract. The result
;; is normalized, with low shifted bits retained in <FacExtension>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::LoadArg>, <Float::Normalize>
;; Also: FADD (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPacked = $E7BE

;; Adds the unpacked argument accumulator to <Fac>, with zero set from <FacExponent> and <ResultSign> already set.
;; Also: FADDT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddArg = $E7C1

;; Aligns and adds <Fac> and the argument accumulator using A as the exponent of the second operand.
;;
;; <Float::MultiplyByTen> uses this entry after setting up the operands and their common sign.
;; Entry:
;;   Combine = Tests <ResultSign>: equal signs go to <Float::AddMantissas>, opposite signs subtract
;; Also: FADDC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AlignAndAdd = $E7CE

.endscope

.scope Float continued
.scope AlignAndAdd

;; <ArgExponent> is smaller than <FacExponent>: clears <FacExtension>, so the argument mantissa's shifted-out
;; bits, returned in A, are its only low bits.
;; Also: FADDA (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArgSmaller = $E7EA

;; A shift of 8 to 135 bits goes to <Float::ShiftAndAdd>; any other shifts the operand at X bit by bit through
;; <Float::ShiftRight::ShiftLow>, because `bmi` tests bit 7 of A - $F9, which wraps for the larger counts.
;; Also: FADD1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Align = $E7EE

;; Adds or subtracts aligned mantissas according to <ResultSign>.
;; Also: FADD4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Combine = $E7FA

;; Picks Y as the operand that was not shifted, so the shifted one (X) is subtracted from it.
;; Also: FADD3 (M6502)
OppositeSigns = $E7FE

;; Subtracts the operand at X from the one at Y, guard bytes first, into <Fac>'s mantissa; falls into
;; <Float::NormalizeSigned>.
;; Also: SUBIT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $E806

.endscope
.endscope

.scope Float continued

;; Normalizes <Fac>, negating its mantissa and sign first if carry is clear.
;; In: carry = clear to negate <Fac> before normalization
;; See: <Float::Normalize>, <Float::Complement>
;; Also: FADFLT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeSigned = $E829

;; Normalizes <Fac> after addition, multiplication or division.
;;
;; Whole zero bytes are shifted first, then individual bits. An exponent underflow produces zero. A carry out of
;; addition is handled where <Float::AddMantissas> joins at <Float::NormalizeBits::CheckCarry>.
;; See: <Float::SetZero>, <Float::ShiftInCarry>
;; Also: NORMAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Normalize = $E82E

.endscope

.scope Float continued
.scope Normalize

;; While the top mantissa byte is zero, moves each byte up one and counts 8 in A; four zero bytes fall into
;; <Float::SetZero>.
;; Also: NORM3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftBytes = $E832

.endscope
.endscope

.scope Float continued

;; Sets the <Fac> exponent and sign to zero; its mantissa need not be cleared.
;; Also: ZEROFC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetZero = $E84E

;; Stores A in the exponent and sign.
;; Also: ZEROF1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponentAndSign = $E850

;; Stores A in the sign only.
;; Also: ZEROML (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetSign = $E852

;; Equal signs: adds the argument accumulator's mantissa and the saved guard byte to <Fac>'s, then goes to
;; <Float::NormalizeBits::CheckCarry>.
;; Also: FADD2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddMantissas = $E855

;; The bit loop: adds 1 to the shift count and shifts <Fac> (and <FacExtension>) left one bit.
;; Entry:
;;   Test = Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;;     <Float::SetZero>
;;   CheckCarry = A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns
;; Also: NORM2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeBits = $E874

.endscope

.scope Float continued
.scope NormalizeBits

;; Loops until <Fac>'s top bit is set, then subtracts the count from <FacExponent>; underflow goes to
;; <Float::SetZero>.
;; Also: NORM1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Test = $E880

;; A carry out of the addition (carry set) falls into <Float::ShiftInCarry>; none returns.
;; Also: SQUEEZ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckCarry = $E88D

.endscope
.endscope

.scope Float continued

;; Shifts <Fac> right after a mantissa carry and increments its exponent.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Entry:
;;   Done = The shared rts
;; Also: RNDSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftInCarry = $E88F

.endscope

.scope Float continued
.scope ShiftInCarry

;; The shared rts.
;; Also: RNDRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E89D

.endscope
.endscope

.scope Float continued

;; Complements the <Fac> sign and negates its mantissa and rounding byte.
;; Also: NEGFAC (M6502, AS82, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Complement = $E89E

;; Negates only the mantissa and rounding byte.
;; Also: NEGFCH (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ComplementMantissa = $E8A4

;; Increments the <Fac> mantissa, propagating a carry from its low byte.
;; Entry:
;;   Done = The shared rts
;; See: <Float::Round>
;; Also: INCFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
IncrementMantissa = $E8C6

.endscope

.scope Float continued
.scope IncrementMantissa

;; The shared rts.
;; Also: INCFRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E8D4

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Float::OverflowError>
;; Also: OVERFLOW (AS82)
OverflowError = $E8D5

.endscope

.scope Float continued

;; Reports the floating-point overflow error through <ReportError>.
;; Also: OVERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OverflowError = $E8D5

;; Shifts the multiplication result right by a byte, then continues through <Float::ShiftRight>.
;;
;; With A = 0 and carry set, <Float::ShiftRight> returns after the byte; with carry clear it shifts one bit more.
;; <Float::MultiplyByte>'s zero path passes on whatever carry it was given: set after a nonzero multiplier byte,
;; clear after a zero one. So a second zero byte in a row shifts <Result1> through <Result4> nine bits, halving
;; the partial product so far; the bit shift leaves <FacExtension> alone.
;; In: A = 0
;; Also: MULSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftProductByte = $E8DA

;; Moves the four bytes at X+1..X+4 down a byte, the low one into <FacExtension>, filling the top from
;; <ShiftFill>; falls into <Float::ShiftRight>.
;; Also: SHFTR2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRightByte = $E8DC

;; Shifts the four bytes at X+1 through X+4 right by the negative count in A.
;;
;; Whole-byte shifts fill from <ShiftFill>; bit shifts preserve the high byte's sign and shift low bits into A.
;; In: X = byte before the high byte, A = negative shift count, carry = clear
;; Out: A = shifted-out low bits, carry = clear
;; Entry:
;;   ShiftLow = rotates the lower three bytes and A with the carry supplied by the caller
;; Also: SHIFTR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftRight = $E8F0

.endscope

.scope Float continued
.scope ShiftRight

;; Copies the top byte's bit 7 into carry so the rotate keeps the sign.
;; Also: SHFTR3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $E8FD

;; Rotates the top byte right twice, the first to place the copied sign bit, the second to shift.
;; Also: SHFTR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftHigh = $E903

;; Rotates the lower three bytes and A with the carry supplied by the caller.
;; Also: ROLSHF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftLow = $E907

;; Counts one bit up toward zero and loops while bits remain.
;; Also: SHFTR7 (M6502)
Count = $E90E

;; Clears carry and returns.
;; Also: SHFTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E911

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant 1.
;; Also: FONE (M6502, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
One = $E913

.endscope

.scope AppleSoft continued

;; Inherit: <Float::LogPolynomial>
;; Also: LOGSER (AS82)
LogPolynomial = $E918

.endscope

.scope Float continued

;; Logarithm polynomial: degree 3, followed by four packed coefficients.
;; Also: LOGCN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogPolynomial = $E918

;; Packed approximation to the square root of one half.
;; Also: SQRHLF (M6502)
SquareRootOfHalf = $E92D

;; Packed approximation to the square root of two.
;; Also: SQRTWO (M6502)
SquareRootOfTwo = $E932

;; Packed floating-point constant minus one half.
;; Also: NEGHLF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MinusHalf = $E937

;; Packed approximation to the natural logarithm of two.
;; Also: LOG2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogOfTwo = $E93C

.endscope

.scope Functions continued

;; Computes the natural logarithm of <Fac>.
;;
;; It reduces <Fac> to a fractional range, evaluates a polynomial, adds the binary exponent, and multiplies by
;; ln(2).
;; Errors: illegal argument = jumps to <IllegalQuantityError> for zero or a negative argument
;; See: <Float::LogPolynomial>, <Float::EvaluateOddPolynomial>
;; Also: LOG (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Log = $E941

.endscope

.scope Functions continued
.scope Log

;; Jumps on to the ILLEGAL QUANTITY error for zero or a negative argument.
;; Also: LOGERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToIllegalQuantity = $E948

;; Saves the unbiased exponent and sets <Fac>'s exponent to $80.
;; Also: LOG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $E94B

.endscope
.endscope

.scope Float continued

;; Multiplies <Fac> by a packed number and leaves the product in <Fac>.
;;
;; Each multiplier byte is shifted through the result, adding the argument accumulator when a multiplier bit is set.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; See: <Float::CombineExponents>, <Float::NormalizeResult>
;; Also: FMULT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyPacked = $E97F

;; Multiplies the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FMULTT (M6502, ASTIL, HV1, HV1R, HV2, HV4, HV4R, CBM4S79, BV20, BC64)
MultiplyArg = $E982

;; Accumulates one byte of the multiplier, shifting the partial product right.
;; In: A = multiplier byte
;; Entry:
;;   NonZero = skips the zero test, for a byte that is never zero
;;   Done = The shared rts
;; Also: MLTPLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByte = $E9B0

.endscope

.scope Float continued
.scope MultiplyByte

;; Shifts the first multiplier bit into carry and sets bit 7 as a marker, which ends the loop when it shifts
;; out.
;; Also: MLTPL1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonZero = $E9B5

;; Carry set: adds the argument accumulator's mantissa to <Result1> through <Result4>.
;; Also: MLTPL2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextBit = $E9B8

;; Rotates <Result1> through <Result4> and <FacExtension> right; loops until only the marker bit has gone.
;; Also: MLTPL3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $E9D4

;; The shared rts.
;; Also: MULTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $E9E2

.endscope
.endscope

.scope Float continued

;; Unpacks a five-byte memory operand into the argument accumulator and sets the relative sign in <ResultSign>.
;; In: A = low byte of packed operand address, Y = high byte of packed operand address
;; Out: A = exponent of <Fac>, zero = set when <Fac> is zero
;; See: <Float::LoadFac>
;; Also: CONUPK (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadArg = $E9E3

;; Combines the exponents and signs for multiplication or division.
;;
;; A zero operand or a combined exponent below the range discards the caller's return address and returns zero
;; from the arithmetic operation. A sum that rebiases to exactly zero stores a zero exponent, clears the sign and
;; returns to the caller. Overflow goes to <Float::OverflowError>.
;; Also: MULDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CombineExponents = $EA0E

;; Uses the exponent already in A.
;; Also: MLDEXP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddExponent = $EA10

.endscope

.scope Float continued
.scope AddExponent

;; No carry from the add: a sum under $80 underflows; otherwise rebiases and stores the exponent, clearing the
;; sign when it is zero.
;; Also: TRYOFF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NoCarry = $EA1B

.endscope
.endscope

.scope Float continued

;; Handles an exceptional exponent in <Functions::Exp>, choosing overflow or zero from the sign of <Fac>.
;; Also: MLDVEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentOutOfRange = $EA2B

;; Drops the caller's return address and sets <Fac> to zero, so the caller's caller gets zero.
;; Also: ZEREMV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Underflow = $EA31

;; Jumps on to <Float::OverflowError>.
;; Also: GOOVER (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToOverflowError = $EA36

;; Multiplies <Fac> by ten, using an addition and exponent adjustments.
;; Errors: overflow = jumps to <Float::OverflowError> if the exponent wraps
;; Also: MUL10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyByTen = $EA39

;; Adds the argument accumulator, scaled by A as its exponent, to <Fac> through <Float::AlignAndAdd> with
;; <ResultSign> cleared, then doubles the sum (exponent + 1); overflow is an error. From <Float::MultiplyByTen>,
;; A is the copy's exponent plus 2, so the sum is five times <Fac> and the result ten times.
;; In: A = the exponent to give the argument accumulator's mantissa
;; Entry:
;;   Done = The shared rts
;; Also: FINML6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddScaledArgAndDouble = $EA44

.endscope

.scope Float continued
.scope AddScaledArgAndDouble

;; The shared rts.
;; Also: MUL10R (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EA4F

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant ten.
;; Also: TENZC (M6502)
Ten = $EA50

;; Divides <Fac> by ten.
;; See: <Float::DivideArgByPacked>, <Float::Ten>
;; Also: DIV10 (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideByTen = $EA55

;; Divides the unpacked argument accumulator by the packed number at Y:A.
;; In: A = low byte of divisor address, Y = high byte of divisor address, X = relative sign
;; Also: FDIVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArgByPacked = $EA5E

;; Divides a packed number by <Fac> and leaves the quotient in <Fac>.
;;
;; The divisor is rounded, then repeated comparisons and subtractions build the quotient a bit at a time.
;; In: A = low byte of packed dividend address, Y = high byte of packed dividend address
;; Errors: divide by zero = jumps to <ReportError>, overflow = jumps to <Float::OverflowError>
;; Also: FDIV (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DividePacked = $EA66

.endscope

.scope AppleSoft continued

;; Inherit: <Float::DivideArg>
;; Also: FIDVT (ASTIL)
DivideArg = $EA69

.endscope

.scope Float continued

;; Divides the unpacked argument accumulator by <Fac>, with zero set from <FacExponent> and <ResultSign> already
;; set.
;; Also: FDIVT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideArg = $EA69

.endscope

.scope Float continued
.scope DivideArg

;; Builds quotient bits by comparing and subtracting the divisor from the argument accumulator.
;; Also: DIVIDE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Compare = $EA80

;; Rotates the comparison's carry into the quotient byte; each full byte is stored in <Result1> through
;; <Result4>. After the fourth it goes on to <Float::DivideArg::LastBits>, and the partial fifth to
;; <Float::DivideArg::Finish>.
;; Also: SAVQUO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SaveBit = $EA96

;; Restores the comparison's flags: subtracts when the argument accumulator is at least <Fac>.
;; Also: QSHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestSubtract = $EAA3

;; Shifts the argument accumulator left one bit. A carry out gives quotient bit 1 and a clear top bit gives 0,
;; both without comparing; otherwise it compares again.
;; Also: SHFARG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShiftDividend = $EAA6

;; Subtracts <Fac>'s mantissa from the argument accumulator's, then shifts.
;; Also: DIVSUB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Subtract = $EAB4

;; After four quotient bytes, sets A to $40 to collect two more bits.
;; Also: LD100 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LastBits = $EAD1

;; Moves the two extra bits to the top of <FacExtension> and normalizes the quotient (<Float::NormalizeResult>).
;; Also: DIVNRM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Finish = $EAD5

;; Reports division by zero through <ReportError>.
;; Also: DV0ERR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivisionByZero = $EAE1

.endscope
.endscope

.scope Float continued

;; Moves the four-byte arithmetic result to <Fac> and normalizes it.
;; See: <Float::Normalize>
;; Also: MOVFR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeResult = $EAE6

;; Unpacks a five-byte memory value into <Fac> and clears <FacExtension>.
;; In: A = low byte of packed value address, Y = high byte of packed value address
;; Out: A = exponent of <Fac>, zero = set when the exponent is zero
;; Also: MOVFM (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LoadFac = $EAF9

;; Rounds and packs <Fac> into the temporary at <FloatTemporary2>.
;; See: <Float::StoreFac>
;; Also: MOV2F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary2 = $EB1E

;; Rounds and packs <Fac> into the temporary at <FloatTemporary1>.
;; See: <Float::StoreFac>
;; Also: MOV1F (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInTemporary1 = $EB21

.endscope

.scope Float continued
.scope StoreFacInTemporary1

;; Sets Y = 0 and branches to <Float::StoreFac>: stores <Fac> at the page-zero address in X.
;; Also: MOVML (M6502, ASTIL)
InPageZero = $EB23

.endscope
.endscope

.scope Float continued

;; Rounds and packs <Fac> into the variable addressed by <AssignedVariable>.
;; See: <Float::StoreFac>
;; Also: MOVVF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFacInVariable = $EB27

;; Rounds and packs <Fac> into five bytes at Y:X.
;; In: X = low byte of destination address, Y = high byte of destination address
;; Out: Y = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVMF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreFac = $EB2B

;; Copies the unpacked argument accumulator to <Fac>, clearing <FacExtension>.
;; Also: MOVFA (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFac = $EB53

;; Uses A as the <Fac> sign instead of <ArgSign>.
;; Also: MOVFA1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyArgToFacWithSign = $EB55

.endscope

.scope Float continued
.scope CopyArgToFacWithSign

;; Copies one byte, from the top down.
;; Also: MOVFAL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $EB59

.endscope
.endscope

.scope Float continued

;; Rounds <Fac> and copies it into the argument accumulator.
;; Out: A = exponent of <Fac>, X = 0, FacExtension = 0
;; See: <Float::Round>
;; Also: MOVAF (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArg = $EB63

;; Copies <Fac>, sign included, without first rounding it, and clears <FacExtension>.
;; Out: A = exponent of <Fac>, X = 0
;; Entry:
;;   Done = The shared rts
;; Also: MOVEF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CopyFacToArgUnrounded = $EB66

.endscope

.scope Float continued
.scope CopyFacToArgUnrounded

;; Copies one byte, from the top down.
;; Also: MOVAFL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Loop = $EB68

;; The shared rts.
;; Also: MOVRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EB71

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
Round = $EB72

.endscope

.scope Float continued
.scope Round

;; <Float::IncrementMantissa>; a mantissa that wrapped to zero goes to <Float::ShiftInCarry>.
;; Also: INCRND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Increment = $EB7A

.endscope
.endscope

.scope Float continued

;; Returns the sign of <Fac> as -1, 0 or 1 in A.
;; Out: A = $FF for negative, 0 for zero or 1 for positive
;; Entry:
;;   FromSignByte = Takes the sign from <FacSign> without testing the exponent
;;   FromBit7 = Returns $FF if bit 7 of A is set, else 1
;; Also: SIGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
GetSign = $EB82

.endscope

.scope Float continued
.scope GetSign

;; Takes the sign from <FacSign> without testing the exponent.
;; Also: FCSIGN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromSignByte = $EB86

;; Returns $FF if bit 7 of A is set, else 1.
;; Also: FCOMPS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FromBit7 = $EB88

;; The shared rts.
;; Also: SIGNRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EB8F

.endscope
.endscope

.scope Functions continued

;; Replaces <Fac> with its sign as a floating-point number.
;; See: <Float::GetSign>, <Float::ConvertSignedByte>
;; Also: SGN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sgn = $EB90

.endscope

.scope Float continued

;; Converts the signed byte in A to floating point in <Fac>.
;; In: A = signed byte
;; See: <Float::ConvertSignedWord>
;; Also: FLOAT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedByte = $EB93

;; Converts the signed 16-bit integer in <FacMantissa1> and <FacMantissa2> to floating point.
;;
;; The lower two mantissa bytes are cleared and the signed value is normalized using X as the initial exponent.
;; In: FacMantissa1 = high byte of integer, FacMantissa2 = low byte of integer, X = initial biased exponent
;; Also: FLOATS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertSignedWord = $EB9B

;; Takes the sign complement in carry.
;; Also: FLOATC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertWord = $EBA0

;; Uses A for the sign and rounding byte.
;; Also: FLOATB (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertMantissa = $EBA6

.endscope

.scope Functions continued

;; Makes <Fac> nonnegative by clearing the high bit of its sign byte.
;; Also: ABS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Abs = $EBAF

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
Compare = $EBB2

;; As <Float::Compare>, with the low byte of the packed operand's address already in <Pointer2> and its high byte
;; in Y.
;; Also: FCOMPN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CompareAtPointer2 = $EBB4

.endscope

.scope Float continued
.scope CompareAtPointer2

;; Signs agree: compares exponents, then mantissa bytes, the last against <FacMantissa4> and <FacExtension>'s
;; bit 7.
;; Also: FOUTCP (M6502)
SameSign = $EBC4

;; Turns the carry of the unequal byte and <FacSign> into the order: inverts <FacSign> when the operand's
;; magnitude is the larger, so a positive <Fac> is the lesser.
;; Also: FCOMPC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Unequal = $EBE9

;; Jumps on to <Float::GetSign::FromBit7>.
;; Also: FCOMPD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToSignFromBit7 = $EBEF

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
ToLongInteger = $EBF2

.endscope

.scope Float continued
.scope ToLongInteger

;; A long shift goes through <Float::ShiftRight>, then clears <ShiftFill> with the zero it returns in Y.
;; Also: QISHFT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Shift = $EC06

;; The shared rts.
;; Also: QINTRT (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EC11

;; Fewer than eight bits: shifts the top byte right one place, filling bit 7 from <FacSign> (sign extension),
;; then rotates the displaced bit through the lower bytes with <Float::ShiftRight::ShiftLow>.
;; Also: QINT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ShortShift = $EC12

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
Int = $EC23

.endscope

.scope Float continued

;; Clears the <Fac> mantissa and Y when the exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: CLRFAC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearMantissa = $EC40

.endscope

.scope Float continued
.scope ClearMantissa

;; The shared rts.
;; Also: INTRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EC49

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
ReadNumber = $EC4A

.endscope

.scope Float continued
.scope ReadNumber

;; Zeroes the eleven work bytes from <DigitCount> up without touching carry.
;; Also: FINZLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClearLoop = $EC4E

;; Skips a leading plus sign.
;; Also: QPLUS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPlus = $EC5D

;; Reads the next character (<GetNextCharacter>).
;; Also: FINC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextCharacter = $EC61

;; A digit (carry clear) goes to <Float::ReadNumber::Digit>.
;; Also: FINDGQ (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestDigit = $EC64

;; Tests for '.' and 'E'; after E reads the exponent's sign, as a character or a sign token.
;; Also: FIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckPoint = $EC66

;; Sets <ExponentSign>'s bit 7 for a minus sign after E.
;; Also: FINEC1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NegativeExponent = $EC85

;; Reads the next exponent character.
;; Also: FINEC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextExponentCharacter = $EC87

;; A digit goes to <Float::AccumulateExponentDigit>.
;; Also: FNEDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TestExponentDigit = $EC8A

;; Negates <DecimalExponent> if <ExponentSign> is set, then scales.
;; Also: FINEC2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentDone = $EC8C

;; Rotates carry into <DecimalPointSeen>; a second point (bit 6 then set) ends the number.
;; Also: FINDP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DecimalPoint = $EC98

;; Loads <DecimalExponent> to scale.
;; Also: FINE (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EndOfNumber = $EC9E

;; Subtracts the digits counted after the point from <DecimalExponent> and picks the scaling loop.
;; Also: FINE1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AdjustExponent = $ECA0

;; <Float::DivideByTen> until <DecimalExponent> is zero.
;; Also: FINDIV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideLoop = $ECA9

;; <Float::MultiplyByTen> until <DecimalExponent> is zero.
;; Also: FINMUL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyLoop = $ECB2

;; Negates the result if <InputSign> is negative.
;; Also: FINQNG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ApplySign = $ECB9

;; Jumps on to <Float::Negate>.
;; Also: NEGXQS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToNegate = $ECBE

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Float::ReadNumber::Digit>
;; Also: INSRTDIG (AS82)
ReadNumberDigit = $ECC1

.endscope

.scope Float continued
.scope ReadNumber continued

;; Counts a digit after the point, then multiplies <Fac> by ten.
;; Also: FINDIG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Digit = $ECC1

;; <Float::MultiplyByTen>, then adds the digit's value (<Float::AddSignedByte>).
;; Also: FINDG1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddDigit = $ECC8

.endscope
.endscope

.scope Float continued

;; Adds the signed byte in A to <Fac>, converting it to floating point first.
;; In: A = signed byte
;; Also: FINLOG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddSignedByte = $ECD5

;; Accumulates a decimal exponent digit into <DecimalExponent>.
;;
;; With the later limit, a further digit after an accumulated exponent of ten or more signals overflow when
;; positive and makes it 100 when negative. With the earlier limit, a further digit after twelve or more signals
;; overflow when positive; when negative, the arithmetic uses eleven for the first term but still adds the old
;; <DecimalExponent>. The resulting exponent is (88 + twice the old exponent + the next digit), modulo 256.
;; Also: FINEDG (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AccumulateExponentDigit = $ECE8

.endscope

.scope Float continued
.scope AccumulateExponentDigit

;; Computes (4 * A + <DecimalExponent>) * 2 + the digit at <TextPointer>: ten times <DecimalExponent> plus the
;; digit, except on the earlier build's clamp path, where A is 11.
;; Also: MLEX10 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TimesTen = $ECF7

;; Negative exponent over the limit: earlier build continues with 11, later build stores 100.
;; Also: MLEXMI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ClampNegative = $ED05

.endscope
.endscope

.scope Float continued

;; Packed lower scaling threshold, 99,999,999.90625.
;; Also: NZ0999 (M6502)
LowerOutputLimit = $ED0A

;; Packed upper scaling threshold, selected by the macro's preciseUpper parameter.
;; Also: NZ9999 (M6502)
UpperOutputLimit = $ED0F

.endscope

.scope AppleSoft continued

;; Inherit: <Float::Billion>
;; Also: BILLION (AS82)
Billion = $ED14

.endscope

.scope Float continued

;; Packed floating-point constant one billion, used to scale small output values.
;; Also: NZMIL (M6502)
Billion = $ED14

;; Prints the line-number prefix and the current line number.
;; See: <Float::PrintDecimalAX>, <LineNumberPrefix>
;; Also: INPRT (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PrintInLineNumber = $ED19

;; Prints the unsigned line number in A:X.
;; In: A = high byte of line number, X = low byte of line number
;; See: <Float::FormatFac>, <Float::FormatFacAtOffset>, <PrintText>
;; Also: LINPRT (M6502, ASTIL, CBM4S79, K4S79, HV1, HV1R, HV2, HV4, HV4R, HVK4, BV20, BC64)
PrintDecimalAX = $ED24

.endscope

.scope AppleSoft continued

;; Inherit: <Float::PrintFac>
;; Also: PRNTFAC (ASTIL)
PrintFac = $ED2E

.endscope

.scope Float continued

;; Prints <Fac> as a decimal number through <Float::FormatFac> and <PrintText>; where the build passes `keepY` (the
;; VIC-20 and the 64), through <Float::FormatFacAtOffset> with the caller's Y instead of <Float::FormatFac>.
;; Entry:
;;   ToPrintString = Jumps on to <PrintText>, printing the string at Y:A
PrintFac = $ED2E

.endscope

.scope Float continued
.scope PrintFac

;; Prints the string addressed by Y:A through <PrintText>.
;; Also: STROU2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToPrintString = $ED31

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
FormatFac = $ED34

;; Uses the caller's Y to select the initial output position.
;; Entry:
;;   ExtractDigits = With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits; the PET's TI$
;;     conversion enters here with Y at a time divisor
;; Also: FOUTC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FormatFacAtOffset = $ED36

.endscope

.scope Float continued
.scope FormatFacAtOffset

;; Stores the minus sign; a positive number skips this store, since this build omits the leading space.
;; Also: FOUT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreSign = $ED3E

.endscope
.endscope

.scope AppleSoft continued

;; Inherit: <Float::FormatFacAtOffset::SignDone>
;; Also: FOUT13 (UNKN)
SignDone = $ED41

.endscope

.scope Float continued
.scope FormatFacAtOffset continued

;; A positive number in the omitted-space build stores no sign character.
SignDone = $ED41

;; <Fac> below 1: multiplies by <Float::Billion> and starts the decimal scale at -9.
;; Also: FOUT37 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ScaleUpSmall = $ED57

;; Stores the starting decimal scale in <DigitCount>.
;; Also: FOUT7 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetScale = $ED60

;; Compares with <Float::UpperOutputLimit>: equal goes straight to <Float::FormatFacAtOffset::ConvertInteger>,
;; larger divides.
;; Also: FOUT4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckUpper = $ED62

;; Compares with <Float::LowerOutputLimit>: larger rounds.
;; Also: FOUT3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckLower = $ED6D

;; <Float::MultiplyByTen> and lowers the scale.
;; Also: FOUT38 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
MultiplyUp = $ED78

;; <Float::DivideByTen> and raises the scale.
;; Also: FOUT9 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DivideDown = $ED7F

;; Adds 1/2 (<Float::AddHalf>) to round.
;; Also: FOUT5 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RoundHalf = $ED86

;; <Float::ToLongInteger>, then decides between fixed point and an E exponent from the scale.
;; Also: BIGGES (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ConvertInteger = $ED89

;; Sets carry for the subtraction that follows: branched to when the decimal scale is below -10 (the value,
;; rounded to nine digits, is below .01), or fallen into with A = 2, which makes the printed exponent zero
;; (fixed point). A large value goes on to <Float::FormatFacAtOffset::SetExponent> with carry already set.
;; Also: FOUTPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
UseExponent = $ED9E

;; Stores the printed exponent in <DecimalExponent> (0 means fixed point) and the digits before the point.
;; Also: FOUT6 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetExponent = $ED9F

;; No digits before the point: writes '.' and, if needed, '0'.
;; Also: FOUT39 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LeadingPoint = $EDAA

;; Saves the buffer position.
;; Also: FOUT16 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePosition = $EDBB

;; Starts at the first power of ten.
;; Also: FOUT8 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
FirstPower = $EDBD

;; With Y at a power of ten: sets X's bit 7 for the first pass and extracts digits. The PET's TI$ conversion
;; enters here with Y at a time divisor.
;; Also: FOUTIM (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExtractDigits = $EDBF

;; Extracts one decimal digit by repeated addition of an alternating signed power of ten.
;; Also: FOUT2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddPower = $EDC1

;; A carry with a negative power: keep adding.
;; Also: FOUT41 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Carried = $EDE5

;; Turns the count into the digit (complemented for a positive power).
;; Also: FOUT40 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitFound = $EDE7

;; Makes the count a digit character, stores it and writes '.' when the digits before the point are done.
;; Also: FOUTYP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreDigit = $EDEE

;; Saves the buffer position and reloads the table offset.
;; Also: STXBUF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SavePointer = $EE09

;; Flips X's bit 7 for the next power's sign; loops until the table (or the TI$ divisors) ends.
;; Also: FOUTCM (M6502)
NextPower = $EE0D

;; Reloads the buffer position.
;; Also: FOULDY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
DigitsDone = $EE17

;; Removes trailing fractional zeroes and an unnecessary decimal point before emitting any exponent.
;; Also: FOUT11 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TrimZeros = $EE19

;; Writes no exponent for fixed point; otherwise picks its sign.
;; Also: FOUT12 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exponent = $EE26

;; Writes 'E' and the exponent's sign.
;; Also: FOUT14 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreExponentSign = $EE36

;; Counts the exponent's tens, then writes its two digits and the terminator.
;; Also: FOUT15 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentTens = $EE42

;; <Fac> is zero: writes '0'.
;; Also: FOUT19 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
StoreZero = $EE57

;; Writes the zero terminator.
;; Also: FOUT17 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Terminate = $EE5A

;; Returns Y:A = <NumberBuffer>.
;; Also: FOUT20 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ReturnBuffer = $EE5F

;; The rts.
;; Also: FPWRRT (M6502)
Return = $EE63

.endscope
.endscope

.scope Float continued

;; Packed floating-point constant one half.
;; Also: FHALF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Half = $EE64

.endscope


;; Three zero bytes shared by <Float::Half> and other constants.
;; Also: ZERO (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZeroValue = $EE66

.scope Float continued

;; Nine signed, big-endian powers of ten, alternating from -100,000,000 to -1.
;;
;; Repeated addition of these values extracts the nine output digits.
;; Also: FOUTBL (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTen = $EE69

;; End of the decimal powers in <Float::PowersOfTen>.
;; Also: FDCEND (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
PowersOfTenEnd = $EE8D

.endscope

.scope Functions continued

;; Takes the square root of <Fac> by raising it to one half.
;; Errors: <Functions::Log> reports an illegal quantity for a negative argument
;; Also: SQR (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sqr = $EE8D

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
RaiseArg = $EE97

.endscope

.scope Float continued
.scope RaiseArg

;; Saves the power in <FloatTemporary3>; for a negative base checks the power is whole and takes its parity.
;; Also: FPWRT1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NonzeroBase = $EEA0

;; Copies the argument accumulator to <Fac>, taking its sign from A: positive for a negative base's whole power,
;; so the parity negates the result, and negative for a fractional power, which <Functions::Log> rejects.
;; Then EXP(power * LOG(base)), negated for an
;; odd power.
;; Also: FPWR1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TakeLog = $EEBA

.endscope
.endscope

.scope Float continued

;; Negates <Fac> unless its exponent is zero.
;; Entry:
;;   Done = The shared rts
;; Also: NEGOP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Negate = $EED0

.endscope

.scope Float continued
.scope Negate

;; Returns without changing the result.
;; Also: NEGRTS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $EEDA

.endscope
.endscope

.scope Float continued

;; The five-byte floating-point constant log base 2 of e.
;; Also: LOGEB2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LogBase2OfE = $EEDB

;; <Functions::Exp>'s polynomial: degree 7, followed by eight five-byte coefficients in evaluation order.
;; Also: EXPCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ExponentialPolynomial = $EEE0

.endscope

.scope Functions continued

;; Computes e raised to <Fac>, returning the result in <Fac>.
;;
;; It multiplies by log2(e), keeps the integer part for scaling and evaluates <Float::ExponentialPolynomial> on the
;; reduced argument. A sufficiently negative argument underflows to zero.
;; Errors: floating-point overflow when the result is too large
;; Also: EXP (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Exp = $EF09

.endscope

.scope Functions continued
.scope Exp continued

;; Saves the rounding byte, copies <Fac> to the argument accumulator; exponent $88 or more is out of range.
;; Also: STOLD (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
CheckRange = $EF19

;; <Float::ExponentOutOfRange>: the `ERROR_OVERFLOW` error for a large positive argument, zero for a large
;; negative one.
;; Also: GOMLDV (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
OutOfRange = $EF24

;; Takes the integer part (<Functions::Int>) for the power of two and keeps the fraction.
;; Also: EXP1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reduce = $EF27

;; Exchanges <Fac> and the argument accumulator byte by byte.
;; Also: SWAPLP (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SwapLoop = $EF37

.endscope
.endscope

.scope Float continued

;; Evaluates X * P(X squared) for X in <Fac>.
;; In: A = low byte of coefficient table, Y = high byte of coefficient table
;; Out: Fac = polynomial result
;; See: <Float::EvaluatePolynomial>
;; Also: POLYX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateOddPolynomial = $EF5C

;; Evaluates a polynomial at <Fac> using Horner's method.
;;
;; The table starts with the degree (the number of coefficients minus one), followed by five-byte coefficients
;; from highest power to constant.
;; In: A = low byte of table, Y = high byte of table
;; Out: Fac = polynomial result
;; Also: POLY (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluatePolynomial = $EF72

;; Uses the table already saved in <PolynomialPointer>.
;; Entry:
;;   Done = The shared rts
;; Also: POLY1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
EvaluateStoredPolynomial = $EF76

.endscope

.scope Float continued
.scope EvaluateStoredPolynomial

;; Stores the first coefficient's address.
;; Also: POLY3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SetPointer = $EF85

;; Multiplies by the coefficient at Y:A on the first pass, and by x (<FloatTemporary2>) on later ones, and steps
;; to the next coefficient.
;; Also: POLY2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextTerm = $EF89

;; Adds the coefficient; loops <PolynomialDegree> times.
;; Also: POLY4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddTerm = $EF96

;; Returns the current floating-point result.
;; Also: RANDRT (M6502)
Done = $EFA5

.endscope
.endscope

.scope Float continued

;; Multiplier for <Functions::Rnd>, stored as four bytes followed by the first byte of <Float::RandomAddend>.
;;
;; The five-byte operands intentionally overlap; <Float::RandomAddend>'s fifth byte is the opcode at <Functions::Rnd>.
;; Also: RMULZC (M6502)
RandomMultiplier = $EFA6

;; Addend for <Functions::Rnd>: four bytes followed by the first instruction byte at <Functions::Rnd>.
;; Also: RADDZC (M6502)
RandomAddend = $EFAA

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
Rnd = $EFAE

.endscope

.scope Functions continued
.scope Rnd

;; Loads <RandomValue>. Without timers, a zero argument returns it unchanged through
;; <Float::EvaluateStoredPolynomial::Done>; otherwise it is multiplied by <Float::RandomMultiplier> and
;; <Float::RandomAddend> is added.
;; Also: QSETNR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NextValue = $EFB4

;; Swaps the top and bottom mantissa bytes (and the middle two, timer build).
;; Also: RND1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Scramble = $EFCC

;; Normalizes and saves the current mantissa.
;; Also: STRNEX (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
NormalizeAndSave = $EFD4

;; Stores <Fac> in the floating-point variable addressed by X and Y via <Float::StoreFac>.
;; Also: GMOVMF (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ToStoreFac = $EFE7

.endscope
.endscope

.scope Functions continued

;; Computes cosine of <Fac> in radians by adding pi/2 and falling into <Functions::Sin>.
;; Also: COS (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cos = $EFEA

;; Computes sine of <Fac> in radians.
;;
;; Division by 2*pi removes whole turns; quadrant identities reduce the remaining fraction for
;; <Float::SinePolynomial>. <TangentSign> records a quadrant change for <Functions::Tan>.
;; Entry:
;;   Reflect = Negates <Fac> (<Float::Negate>)
;; Also: SIN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Sin = $EFF1

.endscope

.scope Functions continued
.scope Sin

;; Negates <Fac> (<Float::Negate>).
;; Also: SIN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Reflect = $F023

;; Adds Quarter; restores a negative quadrant's sign.
;; Also: SIN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
AddQuarter = $F026

;; Points Y:A at <Float::SinePolynomial>.
;; Also: SIN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $F033

;; Evaluates the odd polynomial addressed by A and Y via <Float::EvaluateOddPolynomial>.
;; Also: GPOLYX (M6502)
ToEvaluateOddPolynomial = $F037

.endscope
.endscope

.scope Functions continued

;; Computes tangent of <Fac> in radians as sine divided by cosine.
;;
;; The sine is saved; the cosine is computed from the magnitude of the reduced argument <Functions::Sin> leaves in
;; <FloatTemporary1>, which replaces the input stored there first, and the quadrant sign.
;; Also: TAN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Tan = $F03A

.endscope

.scope Functions continued
.scope Tan

;; Continues the cosine calculation using the quadrant sign in A from <Functions::Tan>.
;; Also: COSC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Cosine = $F062

.endscope
.endscope

.scope Float continued

;; Five-byte floating-point pi/2.
;; Also: PI2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
HalfPi = $F066

;; Five-byte floating-point 2*pi.
;; Also: TWOPI (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
TwoPi = $F06B

;; Five-byte floating-point one quarter.
;; Also: FR4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Quarter = $F070

;; <Functions::Sin>'s odd-polynomial table: degree 5 for P and six five-byte coefficients for X * P(X squared).
;; Also: SINCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
SinePolynomial = $F075

.endscope

.scope Functions continued

;; Computes arctangent of <Fac> in radians.
;;
;; It reduces the magnitude to at most one using atan(x) = pi/2 - atan(1/x), evaluates
;; <Float::ArctangentPolynomial>, then restores the original sign.
;; Also: ATN (M6502, ASTIL, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Atn = $F09E

.endscope

.scope Functions continued
.scope Atn

;; Pushes the exponent; a magnitude of 1 or more takes the reciprocal (One / <Fac>).
;; Also: ATN1 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Positive = $F0A6

;; Evaluates <Float::ArctangentPolynomial> and subtracts from <Float::HalfPi> if the reciprocal was taken.
;; Also: ATN2 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Approximate = $F0B4

;; Negates for a negative argument.
;; Also: ATN3 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
RestoreSign = $F0C7

;; The rts.
;; Also: ATN4 (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
Done = $F0CD

.endscope
.endscope

.scope Float continued

;; <Functions::Atn>'s odd-polynomial table: degree 11 for P and twelve five-byte coefficients for X * P(X squared).
;; Also: ATNCON (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ArctangentPolynomial = $F0CE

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
CharacterReaderTemplate = $F10B

.scope CharacterReaderTemplate

;; Fetches the current character without first advancing the pointer; a space there is skipped, which does.
;; Also: CHZGOT (M6502)
GetCurrent = $F111

;; Returns; a colon or anything above it branches here. The seed bytes follow.
;; Also: CHZRTS (M6502)
Done = $F122

.endscope


;; Cold-starts AppleSoft, initializes its workspace and enters <CommandLoop>.
;;
;; It installs the restart and `USR` vectors, copies <CharacterReaderTemplate> and four bytes of the initial random
;; value to page zero, leaving <OutputDelay> 1, probes RAM by complementing and restoring a byte on each page, rounds
;; the upper limit down to a 4 KB boundary, initializes the program at <PROGRAM_ORIGIN> and resets the interpreter.
;; The probe stops at the first location that fails either test.
;; Also: INIT (M6502)
ColdStart = $F128

.scope ColdStart

;; Copies the character reader and the random seed to page zero.
;; Also: MOVCHG (M6502)
CopyCharacterReader = $F152

;; Complements and restores a byte on each page until one fails.
;; Also: LOOPMM (M6502)
ProbeMemory = $F181

;; Rounds the failing page down to 4 KB and sets <MemoryTop> and <StringsBottom>, then starts the program at $0801.
;; Also: USEDEC (M6502)
FoundMemoryTop = $F195

;; Checks room for the program, clears it and points the restart vector at <CommandLoop>.
;; Also: QROOM (M6502)
CheckRoom = $F1B8

.endscope

.scope Statements continued

;; `CALL`: evaluates an address into <LineNumber> and jumps through it; the called code's `rts` returns to the
;; statement loop.
;; Also: CALL (UNKN)
Call = $F1D5

;; `IN#`: reads a byte and selects that slot for input through the Monitor's <SetInput>.
;; Also: INNUM (UNKN)
InNumber = $F1DE

;; `PR#`: reads a byte and selects that slot for output through the Monitor's <SetOutput>.
;; Also: PRNUM (UNKN)
PrNumber = $F1E5

.endscope


;; Reads two comma-separated low-resolution coordinates, the first below <FIRST_COORDINATE_LIMIT> and the second below
;; <SECOND_COORDINATE_LIMIT>.
;; Out: LowResFirst = the first coordinate, X = the second, HorizontalLineEnd = VerticalLineEnd = the second
;; Errors: ILLEGAL QUANTITY for a coordinate of 48 or more; on the IIc for one of 80 or more; on the Apple IIgs for a
;;   first one of 80 or more or a second one of 48 or more
;; Also: PLOTFN (UNKN), PLOTFNS (ASTIL)
ReadLowResCoordinates = $F1EC

;; Jumps on to <IllegalQuantityError>; the low-resolution and cursor argument checks branch here, and
;; <RejectHighResArgument> jumps here for the high-resolution ones.
;; Also: PLOTF1 (UNKN)
ToIllegalQuantity = $F206

.scope Statements continued

;; Reads a low-resolution line's two endpoints, ordering them, then `AT` and its coordinate.
;; Out: LowResFirst = the lower endpoint, HorizontalLineEnd = VerticalLineEnd = the higher, X = the `AT` coordinate
;; Errors: ILLEGAL QUANTITY for a coordinate of 48 or more; on the IIc for one of 80 or more; on the Apple IIgs for a
;;   first endpoint or an `AT` coordinate of 80 or more or a second endpoint of 48 or more
;; Entry:
;;   Order = orders two endpoints already read, X and <LowResFirst>; the Apple IIgs's Monitor jumps here
;; Also: LINFNS (UNKN)
ReadLowResLine = $F209

.endscope

.scope Statements continued
.scope ReadLowResLine

;; Orders the two endpoints.
Order = $F20C

;; Requires the `AT` token and reads the line's row or column, below <FIRST_COORDINATE_LIMIT>, into X.
;; Also: LINFN1 (UNKN)
ReadAt = $F218

.endscope
.endscope

.scope Statements continued

;; `PLOT`: reads the coordinates, checks the column against the mode's width, and plots through <PlotLowRes>.
;; Errors: ILLEGAL QUANTITY for a column past the mode's last or a row not below <SECOND_COORDINATE_LIMIT>: the IIc
;;   takes rows 48 to 79, which the screen does not have
;; Also: PLOT (UNKN)
Plot = $F225

;; `HLIN`: reads the line, on the Apple IIgs through its Monitor's `LowRes::ReadHorizontalLine`, checks its right end
;; against the mode's width and its row, and draws it through <DrawHorizontalLine>.
;; Errors: ILLEGAL QUANTITY for an endpoint past the mode's last column or a row of 48 or more
;; Also: HLIN (UNKN)
HLin = $F232

;; `VLIN`: reads the line, checks the `AT` column against the mode's width, and draws it through <DrawVerticalLine>,
;; which checks its bottom row.
;; Errors: ILLEGAL QUANTITY for a row of 48 or more or a column past the mode's last
;; Also: VLIN (UNKN)
VLin = $F241

;; `COLOR=`: reads a byte and passes it to the Monitor's <LowRes::SetColor>.
;; Also: COLSTM (UNKN)
Color = $F24F

;; `VTAB`: reads a row from 1 to 24 and moves the cursor there through the Monitor's <VerticalTabTo>.
;; Errors: ILLEGAL QUANTITY for a row of 0 or more than 24
;; Also: VTAB (UNKN)
VTab = $F256

;; `SPEED=`: reads a byte and stores its negation, its two's complement, in <OutputDelay>.
;; Also: SPEED (UNKN)
Speed = $F262

;; `TRACE`: sets carry and skips <Statements::NoTrace>'s `clc`, so its `ror` sets bit 7 of <TraceMode>.
;; Also: TRACE (UNKN)
Trace = $F26D

;; `NOTRACE`: clears carry and rotates it into bit 7 of <TraceMode>, turning tracing off.
;; Also: NOTRAC (UNKN)
NoTrace = $F26F

;; `NORMAL`: sets <InverseMask> to <INVERSE_MASK_NORMAL> and clears <FlashMask> through <Statements::SetInverseMask>.
;; The cold start calls it too.
;; Also: NRMSTM (UNKN)
Normal = $F273

;; `INVERSE`: loads <INVERSE_MASK_INVERSE> and falls into <Statements::SetInverseMask>.
;; Also: INVERS (UNKN)
Inverse = $F277

;; Clears X, for no flashing, and falls into <Statements::SetTextMasks>.
;; In: A = the inverse mask
;; Also: INVER1 (UNKN)
SetInverseMask = $F279

;; Stores the masks output applies to text.
;; In: A = the inverse mask, for <InverseMask>; X = the flash mask, for <FlashMask>
;; Also: INVER2 (UNKN)
SetTextMasks = $F27B

;; `FLASH`: sets <InverseMask> to <INVERSE_MASK_FLASH> and <FlashMask> to <FLASH_MASK_FLASH> through
;; <Statements::SetTextMasks>.
;; Also: FLASH (UNKN)
Flash = $F280

;; `HIMEM:`: evaluates an address and, unless it is below <ArraysEnd>, sets <MemoryTop> and <StringsBottom> to it. It
;; does not move strings already above the new top.
;; Errors: OUT OF MEMORY for an address below <ArraysEnd>
;; Entry:
;;   ToOutOfMemory = jumps on to <ReportOutOfMemory>; <Statements::LoMem> branches here
;; Also: HIMEM (UNKN)
HiMem = $F286

.endscope

.scope Statements continued
.scope HiMem

;; Jumps on to <ReportOutOfMemory>.
;; Also: HIMEM1 (UNKN)
ToOutOfMemory = $F296

;; Stores <LineNumber> in <MemoryTop> and <StringsBottom>.
;; Also: HIMEM2 (UNKN)
SetMemoryTop = $F299

.endscope
.endscope

.scope Statements continued

;; `LOMEM:`: evaluates an address and, if it is below <MemoryTop> and not below <VariablesStart>, sets
;; <VariablesStart> to it and clears the variables.
;; Errors: OUT OF MEMORY for an address at or above <MemoryTop> or below <VariablesStart>
;; Also: LOMEM (UNKN)
LoMem = $F2A6

;; `ONERR GOTO`: requires `GOTO`, saves <TextPointer> in <OnErrorText> and <CurrentLine> in <OnErrorLine>, sets bit 7
;; of <OnErrorActive>, then skips the rest of the line.
;; Also: ONERR (UNKN)
OnErr = $F2CB

.endscope


;; Gives a trapped error to the `ONERR` handler.
;;
;; It saves the error code, <StatementStack>, <CurrentLine> and <StoppedText> for `RESUME`, restores the handler's
;; position and line, and runs its `GOTO`.
;; In: X = the error code
;; Also: HANDLE (UNKN), HANDLERR (ASTIL)
TrapError = $F2E9

.scope Statements continued

;; `RESUME`: restores <CurrentLine>, <TextPointer> and the stack pointer saved at the error, then goes on to
;; <NextStatementSavingStack>. Apple's Technical Information Library gives RESUME as $F317, the dispatch table's
;; value, one less than this address, so it is not cited here.
;; Also: RESUME (UNKN)
Resume = $F318

;; Jumps on to <SyntaxError>; <Statements::Del> branches here when its argument does not start with a digit.
;; Also: RESUM1 (UNKN)
ToSyntaxError = $F32E

;; `DEL`: finds the first line and the line after the second number, moves the rest of the program down over them,
;; sets <VariablesStart> and relinks the program through <ClearAndRelink>.
;; In: carry = clear for a digit, as <GetNextCharacter> leaves it
;; Also: DEL (UNKN)
Del = $F331

.endscope

.scope Statements continued
.scope Del

;; Finds the first line at or after the upper bound plus one, and returns if it is before the first line's position.
;; Also: DEL1 (UNKN)
FindEnd = $F357

;; Starts the move with Y = 0.
;; Also: DEL11 (UNKN)
Move = $F365

;; Copies a byte from <SourceStart> to <Pointer2> and advances <SourceStart>.
;; Also: DEL111 (UNKN)
MoveByte = $F367

;; Advances <Pointer2>.
;; Also: DEL112 (UNKN)
StepDestination = $F371

;; Loops while <SourceStart> has not passed <VariablesStart>.
;; Also: DEL113 (UNKN)
TestEnd = $F377

;; Sets <VariablesStart> to <Pointer2> less one and relinks the program.
;; Also: DEL114 (UNKN)
SetVariablesStart = $F388

.endscope
.endscope

.scope Statements continued

;; `GR`: reads <HiResOff> and <MixedOn>, then the Monitor's <SetGraphics> shows and clears the low-resolution screen; on
;; the IIc and the Apple IIgs `ShowLowRes` does, for either width.
;; Also: GR (UNKN)
Gr = $F390

;; `TEXT`: reads <Page2Off>, then the Monitor's <SetText> selects full-screen text.
;; Also: TEXT (UNKN)
Text = $F399

.endscope


;; Plots one block in low or double low resolution, in the current color.
;; In: A = the row (0-47, though the IIc's <Statements::Plot> passes up to 79), Y = the column, PlotColor = the color in
;;   both nibbles
;; Out: carry = clear, LowResBase/LowResBaseHigh = the base address of the row's text line, PlotMask = the row's nibble
;;   of a byte
;; Keeps: X, Y
;; Entry:
;;   SameRow = plots a block in the row the last <PlotLowRes> set up, at another column
PlotLowRes = $F39F

.scope PlotLowRes

;; Plots a block in the row the last <PlotLowRes> set up, at another column. In auxiliary memory the color goes in
;; rotated right one bit, as double low resolution shows it.
SameRow = $F3AD

.endscope


;; Tests for double low resolution: double high resolution on (annunciator 3 off, on the Apple IIgs), 80STORE on and
;; 80 columns on.
;; Out: carry = set in double low resolution
;; Keeps: X, Y
TestDoubleLowRes = $F3CB

.scope Statements continued

;; `HGR2`: shows page 2 full screen and selects drawing page <HIGH_RES_PAGE2> through <HighRes::SelectPage>.
;; Also: HGR2 (ASTIL)
HGr2 = $F3D8

;; `HGR`: shows page 1 mixed with text and falls into <HighRes::SelectPage> with page <HIGH_RES_PAGE1>.
;; Also: HGR (ASTIL)
HGr = $F3E2

.endscope

.scope HighRes continued

;; Stores the page's high byte in <HighResPage>, switches to high-resolution graphics, and falls into
;; <HighRes::Clear>.
;; In: A = the page's high byte
;; Also: HGR1 (UNKN)
SelectPage = $F3EA

;; Sets <HighResColorByte> to black and falls into <HighRes::Fill>.
;; Also: HCLR (ASTIL)
Clear = $F3F2

;; Fills the page <HighResPage> names with <HighResColorByte>, flipping its colored patterns for each byte's phase
;; through <HighRes::StepHorizontal::AdjustColor>.
;; Also: BKGND (ASTIL)
Fill = $F3F6

.endscope

.scope HighRes continued
.scope Fill

;; Stores the pattern, adjusts it for the next byte, and loops to the page's end.
;; Also: BKGND1 (UNKN)
NextByte = $F3FE

.endscope
.endscope

.scope HighRes continued

;; Positions the cursor at a pixel: sets <ByteAddress> and <ByteAddressHigh> to its row's address, <HighResByteIndex> to
;; its byte, and <PixelMask> to its pixel mask, and puts <HighResColor> in phase for that byte in <HighResColorByte>.
;; In: A = the row, X = the column's low byte, Y = its high byte
;; Out: HighResX = the column, HighResY = the row, HighResByteIndex = the byte, Y = the byte
;; Also: HPOSN (ASTIL)
Position = $F411

.endscope

.scope HighRes continued
.scope Position

;; Counts one more byte in Y while dividing the column by seven.
;; Also: HPOSN1 (UNKN)
CountByte = $F441

;; Subtracts seven until it borrows; the remainder indexes <HighRes::PixelMasks>.
;; Also: HPOSN2 (UNKN)
Divide = $F442

.endscope
.endscope

.scope HighRes continued

;; Positions the cursor and sets the pixel to <HighResColorByte> under the mask in <PixelMask>. Apple's Technical
;; Information Library calls this entry HPLOT, the name the statement has.
;; In: A = the row, X = the column's low byte, Y = its high byte
;; Also: HPLOT0 (UNKN)
Plot = $F457

;; Moves the pixel mask in <PixelMask> one pixel left (negative set) or right, changing <HighResByteIndex> and wrapping
;; within the row (0 to 39) rather than stopping at its edge.
;; In: negative = set to step left, as the caller's load or shift of the direction leaves it, Y = <HighResByteIndex>
;; Entry:
;;   AdjustColor = flips <HighResColorByte>'s color bits when the pattern alternates, so the color stays in phase in
;;     the next byte; <HighRes::Fill> calls it and <HighRes::Position> branches to it
;; Also: LFTRT (UNKN)
StepHorizontal = $F465

.endscope

.scope HighRes continued
.scope StepHorizontal

;; Stores the new mask in <PixelMask> and returns.
;; Also: LFTRT1 (UNKN)
SetMask = $F46E

;; Steps <HighResByteIndex> back a byte, from 0 to 39.
;; Also: LFTRT2 (UNKN)
PreviousByte = $F471

;; Loads the mask for the byte's last pixel.
;; Also: LFTRT3 (UNKN)
LastPixel = $F476

;; Stores the mask and <HighResByteIndex> for the new byte, and falls into `AdjustColor` with <HighResColorByte>.
;; Also: LFTRT4 (UNKN)
NewByte = $F478

;; Flips <HighResColorByte>'s color bits when the pattern alternates.
;; Also: LFTRT5 (UNKN)
AdjustColor = $F47E

;; Returns.
;; Also: LFTRT6 (UNKN)
Done = $F489

;; Moves the mask right; past the byte's last pixel, takes the next byte's first, from 39 to 0.
;; Also: LFTRT7 (UNKN)
Right = $F48A

.endscope
.endscope

.scope HighRes continued

;; <HighRes::XorDrawShape>'s step: where the vector's plot bit is set, toggles the pixel, counting it in
;; <CollisionCount> where it was clear, then moves along the vector through <HighRes::PlotStep::Move>. The overlay's
;; DRWPNT is this XDRAW step, and its XDRPNT the DRAW step: the names are the wrong way round for this code.
;; In: HighResDeltaX+1 = the shape byte, its vector in the low three bits
;; Entry:
;;   Across = the same with carry set, so the move is a quarter turn from the vector; <HighRes::XorDrawShape> calls
;;     it
;; Also: DRWPNT (UNKN)
XorStep = $F49C

.endscope

.scope HighRes continued
.scope XorStep

;; The same with carry set.
;; Also: DRWPN1 (UNKN)
Across = $F49D

.endscope
.endscope

.scope HighRes continued

;; <HighRes::DrawShape>'s step: where the plot bit is set, sets the pixel to <HighResColorByte>, counting it in
;; <CollisionCount> where it already matched, then moves along the vector and falls into <HighRes::StepVertical> for a
;; vertical move.
;; In: HighResDeltaX+1 = the shape byte, its vector in the low three bits
;; Entry:
;;   Across = the same with carry set, so the move is a quarter turn from the vector; <HighRes::DrawShape> calls it
;;   WritePixel = writes the masked change into the screen byte; <HighRes::XorStep> branches here
;;   Move = adds <HighResQuadrant> and carry to the vector's direction and steps horizontally or vertically;
;;     <HighRes::XorStep> branches here
;; Also: XDRPNT (UNKN)
PlotStep = $F4B3

.endscope

.scope HighRes continued
.scope PlotStep

;; The same with carry set.
;; Also: XDRPN1 (UNKN)
Across = $F4B4

;; Writes the masked change into the screen byte.
;; Also: XDRPN2 (UNKN)
WritePixel = $F4C4

;; Adds <HighResQuadrant> and carry to the vector's direction and steps horizontally or, falling through,
;; vertically.
;; Also: XDRPN3 (UNKN)
Move = $F4C8

;; The `and`'s operand, 3, which <HighRes::StepVertical>'s `bit` also reads to test the high byte's bits 0 and 1.
;; Also: MASK03 (UNKN)
LowTwoBitsMask = $F4CD

.endscope
.endscope

.scope HighRes continued

;; Moves the cursor's <ByteAddress> and <ByteAddressHigh> one row up (negative clear) or down through the interleaved
;; screen layout.
;;
;; The 10 bytes after its last `bcc` are unreachable: that branch is always taken, since the `asl` clears bit 0 of
;; <ByteAddress> and the `ror` moves it into carry. They would zero <HighResX> and <HighResY> and fall into
;; <HighRes::Line>, drawing a line from (0,0).
;; In: negative = set to step down, as the caller's load or shift of the direction leaves it
;; Also: UPDWN (UNKN)
StepVertical = $F4D3

.endscope

.scope HighRes continued
.scope StepVertical

;; Moving up out of a third of the screen: adjusts the high byte and moves <ByteAddress> back across the third.
;; Also: UPDWN1 (UNKN)
UpThird = $F4EB

;; Stores the adjusted <ByteAddress>.
;; Also: UPDWN2 (UNKN)
UpThirdStore = $F4F6

;; Moving up into the previous group of eight rows, where the group bit was set.
;; Also: UPDWN3 (UNKN)
UpGroup = $F4FB

;; Rotates the group bit back into <ByteAddress>.
;; Also: UPDWN4 (UNKN)
UpRotate = $F4FD

;; Subtracts 4 from the high byte: the previous row in the group.
;; Also: UPDWN5 (UNKN)
UpRow = $F4FF

;; Stores the high byte and returns.
;; Also: UPDWN6 (UNKN)
StoreHigh = $F501

;; Moving down: adds 4 to the high byte, the next row in the group, crossing groups and thirds when it overflows.
;; Also: UPDWN7 (UNKN)
Down = $F505

;; The `adc`'s operand, 4, which the later `bit BitTwoMask` also reads to test bit 2 of the high byte.
;; Also: MASK04 (UNKN)
BitTwoMask = $F508

;; Stores <ByteAddress> for the next third, or the page's top, and reloads <HighResPage>.
;; Also: UPDWN8 (UNKN)
DownThirdStore = $F524

;; Moving down into the next group, where the group bit was clear.
;; Also: UPDWN9 (UNKN)
DownGroup = $F52A

;; Rotates the group bit back into <ByteAddress>, then returns through `StoreHigh`.
;; Also: UPDW10 (UNKN)
DownRotate = $F52C

.endscope
.endscope

.scope HighRes continued

;; Draws a line from the cursor to the point, stepping by the error term, and leaves the cursor there. Apple's
;; Technical Information Library calls this entry HLIN, the name the low-resolution statement has.
;; In: A = the column's low byte, X = its high byte, Y = the row
;; Out: HighResX = the column, HighResY = the row
;; Also: HGLIN (UNKN)
Line = $F53A

.endscope

.scope HighRes continued
.scope Line

;; Stores the column distance in <HighResDeltaX> and the error term in <HighResError>.
;; Also: HGLIN1 (UNKN)
SetDeltaX = $F550

;; Stores the row distance, negative, in <HighResDeltaY>, the new row, the directions in <HighResQuadrant>, and the
;; step count.
;; Also: HGLIN2 (UNKN)
SetDeltaY = $F568

;; Steps horizontally through <HighRes::StepHorizontal>.
;; Also: HGLIN3 (UNKN)
Horizontal = $F57C

;; Adds <HighResDeltaY> to the error term.
;; Also: HGLIN4 (UNKN)
AddDeltaY = $F581

;; Sets the pixel to <HighResColorByte> and counts the step, ending through <HighRes::FindCoordinates::Done>.
;; Also: HGLIN5 (UNKN)
PlotPoint = $F58B

;; Steps horizontally on carry, else vertically, then adds <HighResDeltaX> to the error term.
;; Also: HGLIN6 (UNKN)
ChooseStep = $F59E

.endscope
.endscope

.scope HighRes continued

;; The seven pixel masks of a screen byte, each with bit 7, the color-phase bit, set; <HighRes::Position> indexes it
;; from PixelMasks - $F9.
;; Also: MSKTBL (UNKN)
PixelMasks = $F5B2

;; The byte <HighRes::StepVertical>'s `bit` tests: the high byte's bits for the row within its group of eight.
;; Also: MASK1C (UNKN)
RowInGroupMask = $F5B9

;; Sixteen fractions, the cosine at 0 to 84 degrees in steps of 90/16, that scale a rotated shape vector along and
;; across it, and a 17th byte, $FF, read as CosineTable+1,x for rotation 0, so that its `iny` makes the sine 0.
;; Also: COSTBL (UNKN)
CosineTable = $F5BA

;; Rebuilds <HighResX> and <HighResY> from <ByteAddress> and <ByteAddressHigh>, <HighResByteIndex> and <PixelMask>.
;; Out: HighResX = the column, HighResY = the row
;; Entry:
;;   Done = returns; <HighRes::Line> branches here
;; Also: HFIND (ASTIL)
FindCoordinates = $F5CB

.endscope

.scope HighRes continued
.scope FindCoordinates

;; Counts pixels in the column until the mask shifts out.
;; Also: HFIND1 (UNKN)
CountPixel = $F5F0

;; Stores the column's low byte in <HighResX>.
;; Also: HFIND2 (UNKN)
StoreColumn = $F5FE

;; Returns.
;; Also: HFIND3 (UNKN)
Done = $F600

.endscope
.endscope

.scope HighRes continued

;; Stores the shape's address in <ShapePointer> and <ShapePointerHigh> and falls into <HighRes::DrawShape>. Apple's
;; Technical Information Library calls this entry DRAW, the name the statement has.
;; In: A = the rotation, X = the shape's address (low byte), Y = its high byte
;; Also: DRAW0 (UNKN)
Draw = $F601

;; Draws the shape at <ShapePointer> with rotation A, <ShapeScale> steps per vector (256 for 0), through
;; <HighRes::PlotStep>; <CollisionCount> counts pixels that already had the color.
;;
;; Each shape byte holds vectors three bits at a time, low bits first; a zero byte ends the shape. The two error terms
;; step along and across a rotated vector by <HighRes::CosineTable>.
;; In: A = the rotation
;; Also: DRAW1 (UNKN)
DrawShape = $F605

.endscope

.scope HighRes continued
.scope DrawShape

;; Takes the next three-bit vector and starts its error terms and scale count.
;; Also: DRAW11 (UNKN)
NextVector = $F626

;; Adds the cosine to the first error term and steps along the vector on carry.
;; Also: DRAW12 (UNKN)
AlongStep = $F630

;; Adds the sine to the second error term and steps across the vector on carry.
;; Also: DRAW13 (UNKN)
AcrossStep = $F63D

;; Repeats for the scale, then shifts to the byte's next vector.
;; Also: DRAW14 (UNKN)
CountScale = $F648

;; Reads the next shape byte; zero ends the shape.
;; Also: DRAW15 (UNKN)
NextByte = $F658

.endscope
.endscope

.scope HighRes continued

;; Stores the shape's address in <ShapePointer> and <ShapePointerHigh> and falls into <HighRes::XorDrawShape>.
;; Apple's Technical Information Library calls this entry XDRAW, the name the statement has.
;; In: A = the rotation, X = the shape's address (low byte), Y = its high byte
;; Also: XDRAW0 (UNKN)
XorDraw = $F65D

;; Toggles the shape at <ShapePointer> with rotation A, <ShapeScale> steps per vector (256 for 0), through
;; <HighRes::XorStep>; <CollisionCount> counts pixels that were clear before it toggled them.
;; In: A = the rotation
;; Also: XDRAW1 (UNKN)
XorDrawShape = $F661

.endscope

.scope HighRes continued
.scope XorDrawShape

;; Takes the next three-bit vector and starts its error terms and scale count.
;; Also: XDRAW2 (UNKN)
NextVector = $F682

;; Adds the cosine to the first error term and steps along the vector on carry.
;; Also: XDRAW3 (UNKN)
AlongStep = $F68C

;; Adds the sine to the second error term and steps across the vector on carry.
;; Also: XDRAW4 (UNKN)
AcrossStep = $F699

;; Repeats for the scale, then shifts to the byte's next vector.
;; Also: XDRAW5 (UNKN)
CountScale = $F6A4

;; Reads the next shape byte; zero ends the shape.
;; Also: XDRAW6 (UNKN)
NextByte = $F6B4

.endscope
.endscope


;; Reads a column below <HIGH_RES_COLUMNS> and, after a comma, a row below <HIGH_RES_ROWS>. The Technical Information
;; Library gives Y as the row's most significant byte; it is the column's high byte.
;; Out: X = the column's low byte, Y = its high byte, A = the row
;; Errors: ILLEGAL QUANTITY for a column above 279 or a row above 191
;; Also: HFNS (ASTIL)
ReadHighResCoordinates = $F6B9

.scope ReadHighResCoordinates

;; Saves the column, requires a comma and reads the row.
;; Also: HFNS1 (UNKN)
ReadRow = $F6CD

.endscope


;; Jumps on to <ToIllegalQuantity>, for out-of-range coordinates, colors and shape numbers.
;; Also: HFNS11 (UNKN)
RejectHighResArgument = $F6E6

.scope Statements continued

;; `HCOLOR=`: reads the color and falls into <HighRes::SetColor>.
;; Also: HCOLOR (AS82)
HColor = $F6E9

.endscope

.scope HighRes continued

;; Stores the pattern of the color, below <HIGH_RES_COLORS>, from <HighRes::ColorPatterns> in <HighResColor>.
;; In: X = the color
;; Errors: ILLEGAL QUANTITY for a color of 8 or more
;; Entry:
;;   Done = returns; <Statements::HPlot> branches here
;; Also: SETHCOL (ASTIL)
SetColor = $F6EC

.endscope

.scope HighRes continued
.scope SetColor

;; Returns.
;; Also: HCOLO1 (UNKN)
Done = $F6F5

.endscope
.endscope

.scope HighRes continued

;; The byte patterns of the eight colors, by `HCOLOR=` number.
;; Also: COLTBL (UNKN)
ColorPatterns = $F6F6

.endscope

.scope Statements continued

;; `HPLOT`: plots the first point unless the statement starts with `TO`, then draws a line to each `TO` point. The
;; Technical Information Library's HPLOT is <HighRes::Plot>.
;; Also: HPLOT (UNKN)
HPlot = $F6FE

.endscope

.scope Statements continued
.scope HPlot

;; Returns unless the next token is `TO`.
;; Also: HPLOT1 (UNKN)
NextTo = $F708

;; Skips `TO`, reads the point and draws <HighRes::Line> to it.
;; Also: HPLOT2 (UNKN)
LineTo = $F70F

.endscope
.endscope

.scope Statements continued

;; `ROT=`: reads a byte into <ShapeRotation>, the shapes' rotation.
;; Also: ROT (AS82)
Rot = $F721

;; `SCALE=`: reads a byte into <ShapeScale>, the shapes' scale.
;; Also: SCALE (UNKN)
Scale = $F727

;; Reads a shape number no larger than the table's count, points <ShapePointer> at that shape, positions the cursor
;; at an optional `AT` point, and returns the rotation. Shape number 0 is accepted: it reads the table's count byte
;; and the unused byte after it as an offset.
;; Out: A = <ShapeRotation>
;; Errors: ILLEGAL QUANTITY for a shape number above the table's count, or an `AT` point outside the screen
;; Entry:
;;   Reject = with carry set, reports ILLEGAL QUANTITY; the double low-resolution checks, too far from
;;     <RejectHighResArgument> to branch to it, branch here
;; Also: SHNUM (UNKN)
ReadShapeNumber = $F72D

.endscope

.scope Statements continued
.scope ReadShapeNumber

;; Goes on to <RejectHighResArgument> when carry is set, as it is above the table's count.
Reject = $F73F

;; Doubles the number for the offset's index, carrying into <ShapePointerHigh>.
;; Also: SHNUM1 (UNKN)
Index = $F741

;; Adds the shape's offset to the table's address, then positions at `AT` if it is there.
;; Also: SHNUM2 (UNKN)
AddOffset = $F747

;; Loads <ShapeRotation> and returns.
;; Also: SHNUM3 (UNKN)
Rotation = $F766

.endscope
.endscope

.scope Statements continued

;; `DRAW`: reads the shape number and draws it through <HighRes::DrawShape>. The Technical Information Library's DRAW
;; is <HighRes::Draw>.
;; Also: DRAW (UNKN)
Draw = $F769

;; `XDRAW`: reads the shape number and toggles it through <HighRes::XorDrawShape>. The Technical Information
;; Library's XDRAW is <HighRes::XorDraw>.
;; Also: XDRAW (UNKN)
XDraw = $F76F

.endscope


;; Checks a low-resolution column against the width of the mode the switches are in: <DOUBLE_LOW_RES_COLUMNS>, or
;; <LOW_RES_COLUMNS> outside double low resolution.
;; In: Y = the column
;; Keeps: X, Y
;; Errors: ILLEGAL QUANTITY for a column past the mode's last
CheckLowResColumn = $F775

;; Checks a vertical line's bottom row, which <ReadLowResCoordinates> lets through up to 79 as the first coordinate, or
;; on the IIc as either, and falls into <DrawLowResColumn>.
;; In: A = the top row, Y = the column, VerticalLineEnd = the bottom row
;; Errors: ILLEGAL QUANTITY for a bottom row of 48 or more
DrawVerticalLine = $F783

;; Draws a vertical line in low or double low resolution, a block at a time.
;; In: A = the top row, Y = the column, VerticalLineEnd = the bottom row, PlotColor = the color in both nibbles
;; Out: A = the row after the last, carry = set
;; Keeps: X, Y
;; Entry:
;;   Done = returns; <DrawHorizontalLine> branches here
DrawLowResColumn = $F78B

.scope DrawLowResColumn

;; Returns.
Done = $F795

.endscope


;; Draws a horizontal line in low or double low resolution, a block at a time.
;; In: X = the row, LowResFirst = the leftmost column, HorizontalLineEnd = the rightmost, PlotColor = the color in both
;;   nibbles
;; Out: Y = HorizontalLineEnd, carry = set
DrawHorizontalLine = $F796

;; Reads the color of a block in low or double low resolution.
;;
;; An even column of double low resolution is in auxiliary memory, where a color is rotated right one bit. The rotation
;; back is a shift, which loses bit 3 of the nibble, so an odd color there reads as the even color below it: Apple's
;; `cmp` puts that bit in the carry, but the `asl` after it does not take it in.
;; In: A = the row, Y = the column
;; Out: A = the color
ReadLowResColor = $F7A6

;; Finds the byte column of a low-resolution column, and in double low resolution the memory it is in: for an even
;; column, reads <Page2On>, which with 80STORE on puts the screen's auxiliary memory at its addresses.
;; In: Y = the column
;; Out: Y = the byte's column in the text line, carry = set when the byte is in auxiliary memory, which the caller then
;;   switches out with <Page2Off>
;; Keeps: X
SelectLowResColumn = $F7BB

;; Returns X less the output column: <TerminalPosition>, subtracted with carry set, or, with 80 columns
;; (<Columns80State>), <EightyColumns::CursorColumn>, subtracted with the caller's carry.
;; In: X = the target column
;; Out: A = X less the column; carry = set where there is no borrow
;; Entry:
;;   SetPosition = stores A in <TerminalPosition>, then returns X less it; <Statements::HTab> calls it
;;   Done = returns; <Statements::HTab> branches here
;; Also: TRMSET (UNKN)
DistanceToColumn = $F7CB

.scope DistanceToColumn

;; Stores A in <TerminalPosition>, then returns X less it.
;; Also: TRMSE1 (UNKN)
SetPosition = $F7D2

;; Returns.
;; Also: TRMSE2 (UNKN)
Done = $F7D8

.endscope

.scope Statements continued

;; Finds the array named in the text, with <SubscriptMode> nonzero for the existing-array lookup. Nothing in the ROM
;; calls it, since `STORE` and `RECALL` go to <AmpersandJump>; it keeps the address it has in the other models.
;; Out: SourceStart = the array's header
;; Also: GETARY (UNKN), GETARYPT (ASTIL)
FindCassetteArray = $F7D9

.endscope


;; Subtracts <EightyColumns::CursorColumn> with the caller's carry; <DistanceToColumn> branches here with 80 columns.
;; In: A = the target column
;; Out: A = A less the column; carry = set where there is no borrow
;; Also: TRMSE3 (UNKN)
UseFirmwareColumn = $F7E3

.scope Statements continued

;; `HTAB`: reads a one-based column and sets <TerminalPosition>, printing a return for each line width it passes;
;; the width is the wider of 40 and <WindowWidth>.
;; Also: HTAB (UNKN)
HTab = $F7E7

.endscope

.scope Statements continued
.scope HTab

;; Starts a line: picks the width, the wider of 40 and <WindowWidth>.
;; Also: HTAB1 (UNKN)
NextLine = $F7EB

;; Sets <TerminalPosition> to the column if it fits; otherwise subtracts the width and prints a return.
;; Also: HTAB12 (UNKN)
CompareWidth = $F7F3

.endscope
.endscope

;; The Monitor's low-resolution graphics routines, in its <Monitor:LowRes> family, that the graphics statements call.
.scope LowRes

;; Inherit: <Monitor:LowRes::Plot>
;; Also: MPLOT (UNKN)
Plot = $F800

;; Inherit: <Monitor:LowRes::Plot::SameRow>
;; Also: PLOT1 (A2RM78, A2RM79, IIEROM82)
PlotSameRow = $F80E

;; Inherit: <Monitor:LowRes::HorizontalLine>
;; Also: HLINE (A2RM78, A2RM79, IIEROM82, IIETRM85)
HorizontalLine = $F819

;; Inherit: <Monitor:LowRes::VerticalLine>
;; Also: VLINE (A2RM78, A2RM79, IIEROM82, IIETRM85)
VerticalLine = $F828

;; Inherit: <Monitor:LowRes::RowAddress>
;; Also: GBASCALC (A2RM78, A2RM79, IIEROM82, IIETRM85)
RowAddress = $F847

;; Inherit: <Monitor:LowRes::SetColor>
;; Also: SETCOL (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetColor = $F864

;; Inherit: <Monitor:LowRes::ReadColor>
;; Also: SCRN (A2RM78, A2RM79, IIEROM82, IIETRM85), MSCRN (UNKN)
ReadColor = $F871

.endscope


;; Inherit: <Monitor:ReadPaddle>
;; Also: PREAD (A2RM78, A2RM79, IIEROM82, IIETRM85)
ReadPaddle = $FB1E

;; Inherit: <Monitor:SetText>
;; Also: SETTXT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetText = $FB39

;; Inherit: <Monitor:SetGraphics>
;; Also: SETGR (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetGraphics = $FB40

;; Inherit: <Monitor:SetWindow>
;; Also: SETWND (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetWindow = $FB4B

;; Inherit: <Monitor:VerticalTabTo>
;; Also: TABV (A2RM78, A2RM79, IIEROM82, IIETRM85)
VerticalTabTo = $FB5B

;; Inherit: <Monitor:Home>
;; Also: HOME (A2RM78, A2RM79, IIEROM82, IIETRM85)
Home = $FC58

;; Inherit: <Monitor:Delay>
;; Also: MWAIT (UNKN)
Delay = $FCA8

;; Monitor character-input entry used by `GET`.
;; Also: CZGETL (M6502)
GetCharacter = $FD0C

;; Inherit: <Monitor:ReadKey>
;; Also: RDKEY (A2RM78, A2RM79, IIEROM82, IIETRM85), CQINCH (M6502)
ReadKey = $FD0C

;; Inherit: <Monitor:GetLineAfterReturn>
;; Also: GETLNZ (A2RM78, A2RM79, IIEROM82, IIETRM85), CQINLN (M6502)
GetLineAfterReturn = $FD67

;; Inherit: <Monitor:GetLine>
;; Also: GETLN (A2RM78, A2RM79, IIEROM82, IIETRM85)
GetLine = $FD6A

;; Inherit: <Monitor:CharacterOut>
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85), OUTCH (M6502)
CharacterOut = $FDED

;; Inherit: <Monitor:SetInput>
;; Also: INPORT (A2RM78, A2RM79, IIEROM82, IIETRM85)
SetInput = $FE8B

;; Inherit: <Monitor:SetOutput>
;; Also: OUTPORT (A2RM78, A2RM79, IIEROM82, IIETRM85), OUTPOR (UNKN)
SetOutput = $FE95

