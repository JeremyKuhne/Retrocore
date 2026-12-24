; retrocore: style=strict
;; SANE, tool set 10, Apple's arithmetic for floating point: its table, its start and its end, and the start of an
;; operation ($D2BB-$D4C8). The Apple Numerics Manual describes the calls.

;; The functions of the SANE Tool Set: the count of entries with this one, and each function's address less one.
SaneFunctions:
    .dword (SaneFunctionsEnd - SaneFunctions) / 4
.if ROM_VERSION = 3
    .dword Return0 - 1
.elseif ROM_VERSION = 0
    .dword FIRMWARE_BANK + SANEBootInit - 1
.else
    .dword FIRMWARE_BANK + Return0 - 1
.endif
    .dword FIRMWARE_BANK + SANEStartUp - 1
    .dword FIRMWARE_BANK + SANEShutDown - 1
    .dword FIRMWARE_BANK + SANEVersion - 1
.if ROM_VERSION = 3
    .dword Return0 - 1
.elseif ROM_VERSION = 1
    .dword FIRMWARE_BANK + Return0 - 1
.endif
.if ROM_VERSION = 0
    .dword FIRMWARE_BANK + SANEReset - 1
.else
    .dword FIRMWARE_BANK + SANEStatus - 1
.endif
.if ROM_VERSION = 3
    .dword Return0 - 1
    .dword Return0 - 1
.elseif ROM_VERSION = 0
    .dword FIRMWARE_BANK + IgnoreSaneCall - 1
    .dword FIRMWARE_BANK + IgnoreSaneCall - 1
    .dword FIRMWARE_BANK + IgnoreSaneCall - 1
.else
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
.endif
    .dword FIRMWARE_BANK + SANEFP816 - 1
    .dword FIRMWARE_BANK + SANEDecStr816 - 1
    .dword FIRMWARE_BANK + SANEElems816 - 1

;; The byte after <SaneFunctions>.
SaneFunctionsEnd:

.if ROM_VERSION = 0
;; SANEBootInit: does nothing.
;; Out: A = 0, carry = clear
.proc SANEBootInit
    jmp Return0
.endproc
.endif

;; SANEStartUp: starts SANE with the program's direct page: the default environment, and no halts.
;; Out: A = 0, carry = clear
.proc SANEStartUp
    lda 7,s
    phd
    tcd
    stz HaltVector
    stz HaltVector + 2
    stz Environment
    pld
    pea 0
    pea SANE_TOOLS
    pea 0
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
.if ROM_VERSION = 3
    jml Return2
.else
    jmp Return2
.endif
.endproc

;; SANEShutDown: forgets the direct page.
;; Out: A = 0, carry = clear
.proc SANEShutDown
    pea 0
    pea SANE_TOOLS
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
.if ROM_VERSION = 3
    jml Return0
.else
    jmp Return0
.endif
.endproc

;; SANEVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
.proc SANEVersion
    lda #SANE_VERSION

    ;; Puts A in the caller's result.
    PutResult:
    sta 7,s
.if ROM_VERSION = 3
    jml Return0
.else
    jmp Return0
.endif
.endproc

.if ROM_VERSION = 0
;; SANEReset: does nothing. This set does not have SANEStatus.
;; Out: A = 0, carry = clear
.proc SANEReset
    jmp Return0
.endproc
.else
;; SANEStatus: puts "true" in the caller's result when SANE has a direct page.
;;
;; In: A = the direct page's address or 0
;; Out: A = 0, carry = clear
.proc SANEStatus
    cmp #0
    beq SANEVersion::PutResult
    lda #$FFFF
    bra SANEVersion::PutResult
.endproc
.endif

.if ROM_VERSION = 0
;; Ends a function that the set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
.proc IgnoreSaneCall
    ldx #$FFFF
    jmp Return0::WithError
.endproc
.endif

;; The offset of each format's highest word: extended, double, single, long, integer, comp, and the ROM's own two with
;; 192 and 96 bits of significand. The tables of formats have a word for each.
FormatTops:
    .word 8, 6, 2, 2, 0, 6, 24, 12

;; The offset of the last word of a significand for each format.
FormatLasts:
    .word 6, 6, 2, 2, 0, 6, 22, 10

;; The offset of the last word of a significand to keep before the rounding for each format, with a word below the
;; format's own, but for a double and a single, whose last word has room.
FormatRoom:
    .word 8, 6, 2, 4, 2, 8, 24, 12

;; The bits of significand in the highest word of a double and of a single.
FractionShifts:
    .word 4, 7

;; The difference between the exponents of an extended number and of a double and a single.
ExponentChanges:
    .word EXTENDED_EXPONENT_BIAS - $03FF, EXTENDED_EXPONENT_BIAS - $7F

;; The exponent of an infinity in a double and a single. The first word is not used.
ExponentTops:
    .word $FFFF, $07FF, $00FF

;; The least exponent of each format, as an extended number's. The integers have that of their lowest bit at the
;; significand's end.
LeastExponents:
    .word 0, $3C01, $3F81, EXTENDED_EXPONENT_BIAS + 31, EXTENDED_EXPONENT_BIAS + 15, EXTENDED_EXPONENT_BIAS + 63, 0

;; The bits of significand of each format and two more, for a division, a square root and a shift. For the format with
;; 192 bits it has 96.
FormatBits:
    .word 64 + 2, 53 + 2, 24 + 2, 32 + 2, 16 + 2, 64 + 2, 96 + 2, 96 + 2

;; The exponent of an infinity in each format, as an extended number's. The integers have that of their highest bit.
GreatestExponents:
    .word $7FFF, $43FF, $407F, EXTENDED_EXPONENT_BIAS + 31, EXTENDED_EXPONENT_BIAS + 15, EXTENDED_EXPONENT_BIAS + 63
    .word $7FFF

;; The first character of the digits in a decimal record for a zero, an infinity, and both kinds of NaN.
KindLetters:
    .byte '0', 'I', 'N', 'N'

;; The changes of <Environment> for the rounding of a power of ten: four words for each rounding direction but the
;; nearest, by the signs of the power and of the number. The number itself is rounded only once then, in the direction
;; asked for.
DirectionChanges:
    .word 0, $C000, $C000, 0
    .word 0, $C000, $C000, 0
    .word $4000, $4000, $8000, $8000

;; SANEFP816: does an operation of the arithmetic, a conversion, or a call for the environment and the halts. The
;; parameters are on the stack: the addresses, and the opword last. It goes on in the operation's own routine, and all
;; of them end in <FinishOperation>.
;;
;; The arithmetic and the comparisons read two numbers here. A NaN among them is the result of the arithmetic.
;;
;; A bug of Apple's: the end takes A from <Zero> after it has put the caller's direct page back, so A is not 0 there. In
;; ROM 00 A has the address of the caller's direct page.
;; In: A = the direct page's address
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, X = relation, class, sign and
;;   quotient, or half the halt vector, Y = the high byte of X, and the halt vector's bank, carry = clear, negative =
;;   the high bit of X, overflow = the next one, zero = set for a low byte alone
.proc SANEFP816
    jsl IncrementBusyVector
    phd
    tcd
    pla
    sta CallerDirectPage
    phb
    phb
    pla
    sta CallerDataBank
    phk
    plb
    bra TakeParameters

    ;; An elementary function comes here, with the direct page set.
    AnotherOperation:
    jsl IncrementBusyVector

    ;; Takes the return addresses, the opword and the formats.
    TakeParameters:
    pla
    sta SaneReturns
    pla
    sta SaneReturns + 2
    pla
    sta SaneReturns + 4
    stz Zero
    stz PendingExceptions
    stz ResultKind
    stz ResultSign
    pla
    sta Opword
    xba
    tay
    and #$0007
    asl a
    sta Format
    tax
    tya
    and #$0070
    beq HaveDestination
    lsr a
    lsr a
    lsr a

    ;; Finds the operation.
    HaveDestination:
    sta DestinationFormat
    lda Opword
    and #$001F
    sta Operation
    tay
    lsr a
    bcc FindOperands
    lda a:OddOperations - 1,y
    pha
    rts

    ;; The even operations: do they have two numbers?
    FindOperands:
    cmp #OPERATION_TO_EXTENDED / 2
    bcc ReadNumbers
    cmp #OPERATION_NEXT_AFTER / 2
    bne GoToOperation
    ldx Format
    stx DestinationFormat

    ;; Reads the destination and the source.
    ReadNumbers:
    stx KeptFormat
    ldx DestinationFormat
    stx Format
    jsr UnpackNumber
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    jsr DestinationFromSource
    ldx KeptFormat
    stx Format
    ldy a:FormatRoom,x
    cpy DestinationLast
    bpl HaveRoom
    ldy DestinationLast

    ;; Has the last word that the result may keep.
    HaveRoom:
    sty LongestLast
    jsr UnpackNumber
    lda DestinationSign
    eor SourceSign
    sta ResultSign
    lda DestinationFormat
    sta Format
    lda #KIND_NAN
    cmp DestinationKind
    bpl CheckBothNan
    cmp SourceKind
    bmi NoNan
    bpl TakeSource

    ;; The destination is a NaN. Is the source one?
    CheckBothNan:
    cmp SourceKind
    bmi TakeDestination

    ; Both are: the greater significand wins.
    lda DestinationSignificand
    cmp SourceSignificand
    bcc TakeSource

    ;; The destination is the result.
    TakeDestination:
    jsr ResultFromDestination
    sec
    bcs HaveNan

    ;; A NaN is invalid here.
    InvalidRelation:
    jsr MakeSpecial::Invalid

    ;; A NaN has no relation to any number.
    Unordered:
    ldx #RELATION_UNORDERED
    stx PendingX
    jmp FinishOperation::CheckHalts

    ;; The source is the result.
    TakeSource:
    jsr ResultFromSource

    ;; A comparison has a relation in place of a NaN.
    HaveNan:
    lda Operation
    cmp #OPERATION_COMPARE
    beq Unordered
    cmp #OPERATION_COMPARE_ORDERED
    beq InvalidRelation
    jmp FinishOperation

    ;; The result goes through <FinishOperation>.
    NoNan:
    lda a:FinishReturns
    pha

    ;; Goes to the operation's routine.
    GoToOperation:
    ldy Operation
    lda a:EvenOperations,y
    pha
    rts
.endproc

;; The even operations, from 0 up: each routine's address less one.
EvenOperations:
    .word AddNumbers::Add - 1, AddNumbers - 1, MultiplyNumbers - 1, DivideNumbers - 1
    .word CompareNumbers - 1, CompareNumbers - 1, FindRemainder - 1, ToExtended - 1
    .word FromExtended - 1, SquareRoot - 1, RoundOperation - 1, TruncateOperation - 1
    .word ScaleNumber - 1, FindLogb - 1, ClassifyNumber - 1, NextAfter - 1

;; Two returns for the operations: to pack the result, and to end without one.
FinishReturns:
    .word FinishOperation - 1, FinishOperation::Return - 1

;; The odd operations, from 1 up: each routine's address less one. There is no operation $13.
OddOperations:
    .word SetEnvironment - 1, GetEnvironment - 1, SetHaltVector - 1, GetHaltVector - 1
    .word DecimalToBinary - 1, BinaryToDecimal - 1, NegateNumber - 1, AbsoluteValue - 1
    .word CopySign - 1, 0, SetExceptions - 1, ProcedureEntry - 1
    .word ProcedureExit - 1, TestExceptions - 1
