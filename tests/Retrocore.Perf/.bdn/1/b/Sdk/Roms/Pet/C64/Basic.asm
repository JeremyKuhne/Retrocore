; retrocore: style=strict
;; COMMODORE 64 BASIC 2
;;
;; The 64's BASIC is the VIC-20's moved to $A000. It fills the BASIC chip, 901226-01 at $A000-$BFFF, and, since
;; $C000-$CFFF is RAM and the I/O and the character ROM share $D000-$DFFF, goes on at $E000 in the first 1197 bytes of
;; the kernal chip, to $E4AC, or with the kernal chips 901227-02 and -03 to $E4B6. The chip ends inside `EXP`, which
;; jumps to its rest at $E000. Against the VIC-20's BASIC it:
;;
;; - has 40 columns and 10-column `PRINT` zones;
;; - keeps the `USR` jump at $0310, since the 6510's port is at $00 and $01 (<USR_JUMP_IN_PAGE_THREE>);
;; - goes to READY through the error vector at $0300, with X = $80, whose default sends errors on and an X with bit 7
;;   set to READY (<READY_THROUGH_ERROR_VECTOR>);
;; - starts the " ERROR" after an error's name with a space, not a carriage return (<SPACED_ERROR_SUFFIX>);
;; - relinks a program `LOAD` read while a program ran in `LOAD` itself (<INLINE_LOAD_RELINK>), and has `VERIFY`
;;   share `LOAD`'s jump to the error (<SHARED_LOAD_ERROR_JUMP>);
;; - and, from the kernal chip 901227-02 on, selects `PRINT#`'s and `CMD`'s output channel through a patch that keeps
;;   A (<PRINT_CHANNEL_PATCH>), so that its part of the kernal chip depends on the chip's revision.
;;
;; Its shared Microsoft and Commodore modules are emitted in ROM address order, as in the VIC-20's root. The names
;; follow the BASIC conversion's (docs/conversions/Basic.md); Commodore's names from its listing of the 64's BASIC
;; (BC64) are kept in `Also:` on the 64's own definitions and on those of the shared ones it changed
;; (docs/conversions/C64.md).
;;
;; It assembles byte-identically to 901226-01 and to the first part of the kernal chip, of 901227-01 with
;; REVISION = 1, -02 with REVISION = 2, or -03 with REVISION = 3.

.cpu Mos6502

; The build switches the BASIC conversion renamed (decision X15). A switch predefined by its old name would be
; ignored, since an .ifndef default is not reached through Also:, so it is an error.
.assert .not .defined(BUFPAG), "Predefine INPUT_BUFFER_PAGE, not BUFPAG."
.assert .not .defined(BUFLEN), "Predefine INPUT_BUFFER_LENGTH, not BUFLEN."
.assert .not .defined(NULCMD), "Predefine NULL_COMMAND, not NULCMD."
.assert .not .defined(NUMLEV), "Predefine STACK_LEVELS, not NUMLEV."
.assert .not .defined(STKEND), "Predefine STACK_END, not STKEND."
.assert .not .defined(LOCAL_TRMPOS), "Predefine LOCAL_TERMINAL_POSITION, not LOCAL_TRMPOS."
.assert .not .defined(VARTXT_IN_LINNUM), "Predefine VARIABLE_LIST_IN_LINE_NUMBER, not VARTXT_IN_LINNUM."
.assert .not .defined(INTPRC), "Predefine INTEGER_VARIABLES, not INTPRC."
.assert .not .defined(ADDPRC), "Predefine ADDITIONAL_PRECISION, not ADDPRC."
.assert .not .defined(LNGERR), "Predefine LONG_ERRORS, not LNGERR."
.assert .not .defined(SHORT_FMUL_ZERO), "Predefine SHORT_MULTIPLY_ZERO, not SHORT_FMUL_ZERO."
.assert .not .defined(EARLY_FIN_LIMIT), "Predefine EARLY_INPUT_EXPONENT_LIMIT, not EARLY_FIN_LIMIT."
.assert .not .defined(PRECISE_FOUT_LIMIT), "Predefine PRECISE_OUTPUT_LIMIT, not PRECISE_FOUT_LIMIT."
.assert .not .defined(ZERO_AT_FHALF), "Predefine ZERO_IN_HALF_CONSTANT, not ZERO_AT_FHALF."

.ifndef REVISION
;; The kernal chip whose first part BASIC fills: 1, 2 or 3 for 901227-01, -02 or -03. The chips' checksum bytes differ,
;; and -02 and -03 have the patch <SelectOutputKeepingA>.
REVISION = 3
.endif
.assert REVISION >= 1 && REVISION <= 3, "REVISION is 1, 2 or 3."

;; Start of the BASIC ROM.
;; Also: ROMLOC (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ROM_ORIGIN = $A000

; The workspace.
;; The input buffer's length, as the VIC-20's: two of the 64's 40-column lines and nine characters more.
;; Also: BUFLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
INPUT_BUFFER_LENGTH = 89

;; The screen's width.
;; Also: LINLEN (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
LINE_LENGTH = 40

;; `PRINT`'s comma zones: 10 columns, four to a line.
;; Also: CLMWID (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
ZONE_WIDTH = 10

;; No line-width bytes.
LINE_WIDTH_STORAGE = 0

;; No Control-O output suppression.
OUTPUT_SUPPRESSION_FLAG = 0

;; The float-to-integer and integer-to-float vectors at $03.
CONVERSION_VECTORS = 1

;; The cursor's column read through the kernal's <KernalPlot>.
CURSOR_COLUMN_FROM_PLOT = 1

;; The standard kernal's jump table, which the VIC-20 and the 64 share.
STANDARD_KERNAL = 1

;; The RAM vectors at $0300.
BASIC_RAM_VECTORS = 1

;; Errors numbered from 1.
NUMBERED_ERRORS = 1

;; The `USR` jump at $0310.
USR_JUMP_IN_PAGE_THREE = 1

;; READY through the error vector.
READY_THROUGH_ERROR_VECTOR = 1

;; A space before " ERROR".
SPACED_ERROR_SUFFIX = 1

;; `VERIFY`'s mismatch through `LOAD`'s jump to the error.
SHARED_LOAD_ERROR_JUMP = 1

;; `LOAD`'s relink in line.
INLINE_LOAD_RELINK = 1

;; `PRINT#`'s channel through the patch, from the kernal chip 901227-02 on.
PRINT_CHANNEL_PATCH = REVISION >= 2

; The floating-point package.
;; Use the later multiply-by-zero branch.
SHORT_MULTIPLY_ZERO = 0

;; Use the later decimal exponent limit.
EARLY_INPUT_EXPONENT_LIMIT = 0

;; Use the later decimal-output threshold.
PRECISE_OUTPUT_LIMIT = 0

;; Define <ZeroValue> within the half constant.
ZERO_IN_HALF_CONSTANT = 1

;; No hidden WAIT message.
WAIT_EASTER_EGG = 0

;; No BASIC 4 output patch space.
BASIC4_OUTPUT_PADDING = 0

;; The BASIC chip's checksum byte and patch space before `SQR`.
SQR_PATCH_SPACE = 1

;; The byte at $BF52 that makes the BASIC chip's checksum come out to $A0, its page, adding each carry into the next
;; byte.
BASIC_ROM_CHECKSUM = $EC

;; BASIC goes on at $E000, in the kernal chip, from the middle of `EXP`.
CONTINUATION_ORIGIN = $E000

;; Line numbers printed without a space before them.
UNSPACED_LINE_NUMBERS = 1

; Define the shared and platform macros before emitting the interpreter.
.include "../Basic/Commodore.InterpreterMacros.asm"
.include "../Basic/Commodore.SharedModules.asm"

; This root composes its I/O explicitly; the legacy values do not retarget it.
.assert TIME = 1, "The 64's BASIC requires TIME = 1."
.assert EXTIO = 1, "The 64's BASIC requires EXTIO = 1."
.assert DISKO = 1, "The 64's BASIC requires DISKO = 1."

.org ROM_ORIGIN

;; The kernal's start-up starts BASIC through this word: <ColdStart>'s address.
BasicColdStartVector:
    .word ColdStart

;; STOP-RESTORE and BRK start BASIC warm through this word: <WarmStart>'s address.
BasicWarmStartVector:
    .word WarmStart

;; The signature after the vectors, the ROM's name.
BasicSignature:
    .byte "CBMBASIC"

    ; Dispatch tables, errors, command input and program editing.
    CommodoreDispatchTables 1, 0, 0, 0
    MemoryManagement $3E
    CommodoreErrorReady 0
    CommodoreCommandLoop 1, 1, 1, 0
    CommodoreTerminalInput 0, 1
    CommodoreTokenize 0, 0
    SharedLineSearch

    ; Program control, statement dispatch and assignment.
    ProgramReset 0, 0, 1, 1
    ClearStatement ResetStack::Done
    ClearStorage 2, 0
    ExecutionReset 0, 0, $FA
    ListRange 0, FindLine::Done
    ListLines 1, 1, 0, Float::PrintDecimalAX, 0, ReadyThroughErrorVector
    ListTokens 0, 1, 1, 0, ListTokenVector
    SharedFor
    CommodoreStatementFetch 1, 0, 0, GetNextCharacter
    CommodoreStatementDispatch 0, 0
    RestoreStatement
    StopAndContinue 1, 0, KernalTestStopKey, ReadyThroughErrorVector
    RunStatement KernalSetMessages
    GosubAndGoto NextStatement, 1
    ReturnStatement 0, 0
    StatementScan 0, 0
    ConditionalStatements
    OnStatement
    SharedLineNumber
    AssignmentStart
    TimeStringAssignment 0
    StringAssignment 0, 0

    ; Terminal and channel output, then READ and input.
    CommodorePrintChannels
    PrintItems PrintTabOrSpace, 1, 0, 1
    CommodoreLineEnd INPUT_BUFFER_PAGE, 0, 2, 0
    CommodorePrintSpacing 0
    SharedStringOutput
    CommodoreCharacterOutput 0, 0, 0, 1
    CommodoreInputError 0
    CommodoreChannelInput INPUT_BUFFER_PAGE
    CommodoreInputStatement 0, 2, 0, 0, 0, 1
    VariableInput INPUT_BUFFER_PAGE, 0, 0, 0, 1, 0, 1
    VariableInputMessages 0, 0

    ; Expressions, variables, arrays and strings.
    NextEntries 0, NextStatement, 1
    ExpressionCore 0
    OperandEvaluation 1, 1, CallFunction, OperandVector, 1
    CommodoreKernalVariableValue
    FunctionDispatch
    LogicalOperators 1
    RelationalOperators $FF
    SharedDim
    VariableSearch 0, 0, 1, 0, 1, 0
    LetterTest
    SimpleVariableLookup 0, 0, 0, 1, 1, 0, 0, 0
    IntegerConversionBoundary 1
    IntegerConversion EvaluateExpression, 1, 1
    ArrayLookup 0, 1, 1
    SharedArrayMultiplication
    SimpleFunctions 0, KernalPlot
    UserFunctions 0
    StringFromNumber
    StringStorage INPUT_BUFFER_PAGE, 1
    StringAllocation 0
    StringGarbageCollection 1, 0, 0
    StringConcatenation 0
    StringFunctions 0, 0, 0, 1

    ; Memory access, the floating-point package with the kernal calls and I/O statements after RND, and start-up.
    AddressConversion 1
    PeekFunction 1, 1, 0, 0
    PokeStatement
    WaitStatement Statements::Wait::StoreMask
.include "../Basic/Commodore.FloatingPoint.asm"
    CommodoreKernalWarmStart
    CommodoreKernalColdStart
    CharacterReader $58
    CommodoreKernalWorkspace
    CommodoreKernalVectors

;; A byte left as 0: Commodore's listing names it CHKE0, as the VIC-20's does its kernal chip's checksum byte, but the
;; 64's checksum byte is <KernalRomChecksumAdjustment>, after the sign-on.
;; Also: CHKE0 (BC64)
UnusedChecksumByte:
    .byte $00

;; The free-memory count's suffix.
;; Also: WORDS (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, BV20, BC64)
BytesFreeMessage:
    .byte " BASIC BYTES FREE", CARRIAGE_RETURN, $00

;; The sign-on, printed on a cleared screen before the free-memory count.
;; Also: FREMES (M6502, CBM4S79, HV2, HV4, HV4R, BV20, BC64)
SignOnMessage:
    .byte CLEAR_SCREEN, CARRIAGE_RETURN, "    **** COMMODORE 64 BASIC V2 ****", CARRIAGE_RETURN, CARRIAGE_RETURN
    .byte " 64K RAM SYSTEM  ", $00

;; The kernal chip's checksum byte, which sets the 8-bit sum of the chip's bytes: added with each carry into the next
;; byte, 901227-01 and -02 come to $E0, their page; 901227-03 comes to $DF, or $E0 with the last carry added back.
;; Each revision differs, so the byte does; <REVISION> picks it. Commodore's listing has it as a zero.
KernalRomChecksumAdjustment:
.if REVISION = 1
    .byte $2B
.elseif REVISION = 2
    .byte $5C
.else
    .byte $81
.endif

.if PRINT_CHANNEL_PATCH
;; Makes a logical file the output channel through <KernalSelectOutput>, keeping A unless there is an error: the
;; patch Commodore's listing dates 2 July 1982, for `PRINT#`, which the kernal chips 901227-02 and -03 carry. `CMD` and
;; `PRINT#` go on into PRINT with A, the character after the channel's comma.
;; In: X = the logical file number
;; Out: carry = set for an error, with the kernal's error number in A and Y as the kernal's error exit leaves it
;;   (0, or after the message when the kernal's messages are on); without an error, A as it was; X is changed either way
;; Also: PPACH (BC64)
.proc SelectOutputKeepingA
    pha
    jsr KernalSelectOutput
    tax                             ; the error's number, if any
    pla
    bcc Return
    txa

    ;; Returns.
    ;; Also: PPACH0 (BC64)
    Return:
    rts
.endproc
.endif

; Commodore's names for shared definitions, after the start-up code, whose error-vector default guards two of them.
.include "../Basic/Commodore.HistoricalNames.asm"

;; The address after the interpreter's last byte, in the kernal chip, where the kernal's own code begins. `PEEK` has
;; no ROM guard, so nothing refers to it.
;; Also: LASTWR (M6502, CBM4S79, HV1, HV1R, HV2, HV4, HV4R, K4S79, HVK4)
InterpreterEnd:

.assert * = $E4AD + 10 * PRINT_CHANNEL_PATCH, "The 64's BASIC must end at $E4AC, or $E4B6 with the patch."
