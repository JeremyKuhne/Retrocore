; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the package for floating-point numbers ($41DF8C-$41F14B and $41C180-$41D33F)
;;
;; The resource 'PACK' 4, version 2: the arithmetic of the IEEE's standard P754, draft 10.0, for the 68000. <FP68K> goes
;; to <FloatingPointPackage> with an operation on the stack, and the addresses of its operands. All results are worked
;; out as <Extended> numbers, then rounded to what was asked for. Numbers can also be in the shorter forms of
;; <FloatFormat>.
;;
;; While an operation goes on, the registers hold:
;; - D4 and D5: the digits of the source, and then of the result, with the point after the first bit. A normal number
;;   has bit 31 of D4 set.
;; - A4: its exponent, plus <EXPONENT_BIAS>. It is 0 for zero, and <NO_EXPONENT> for infinity and for what is not a
;;   number.
;; - A1, A2 and A3: the same for the destination, when that is an operand too.
;; - D6: in its high word the operation with the bits of <OperationWords>, in the byte below the <FloatFlag> flags that
;;   it raises, and in the low byte the signs.
;; - D7: at first the operation, then in the low word the bits that come after D5's. Those in its low byte only say if
;;   there was any. At the end the high word is what goes to the CPU's flags.
;; - D2: 2 if the source is not a number, 4 if the destination is not, 6 if neither is.
;; - D3: the source's kind, 0 for a number, 2 for zero, 4 for infinity, plus 3 times the destination's. Bit 31 is set if
;;   a number was too small to be normal.
;; - A0: the address of <FloatingState>.

;; The operations of <FloatingPointPackage>. A <FloatFormat> is added to those for which it says so. The destination is
;; always <Extended> otherwise.
.enum FloatOperation
    ;; Adds the source to the destination: <AddNumbers>. The source has a format.
    ;; Also: FOADD (INSIDEMAC2)
    ADD = 0
    ;; Subtracts the source from the destination: <SubtractNumbers>. The source has a format.
    ;; Also: FOSUB (INSIDEMAC2)
    SUBTRACT = 2
    ;; Multiplies the destination by the source: <MultiplyNumbers>. The source has a format.
    ;; Also: FOMUL (INSIDEMAC2)
    MULTIPLY = 4
    ;; Divides the destination by the source: <DivideNumbers>. The source has a format.
    ;; Also: FODIV (INSIDEMAC2)
    DIVIDE = 6
    ;; Compares the destination with the source: <CompareNumbers>. The source has a format.
    ;; Also: FOCMP (INSIDEMAC2)
    COMPARE = 8
    ;; Compares them, and raises <FloatFlag::INVALID> if there is no order. The source has a format.
    ;; Also: FOCPX (INSIDEMAC2)
    COMPARE_ORDERED = 10
    ;; Leaves the remainder of the destination divided by the source: <TakeRemainder>. The source has a format.
    ;; Also: FOREM (INSIDEMAC2)
    REMAINDER = 12
    ;; Converts the source to <Extended>: <ConvertToExtended>. The source has a format.
    ;; Also: FOZ2X (INSIDEMAC2)
    TO_EXTENDED = 14
    ;; Converts the source, an <Extended>: <ConvertFromExtended>. The destination has a format.
    ;; Also: FOX2Z (INSIDEMAC2)
    FROM_EXTENDED = 16
    ;; Replaces a number by its square root: <TakeSquareRoot>.
    ;; Also: FOSQRT (INSIDEMAC2)
    SQUARE_ROOT = 18
    ;; Rounds a number to a whole one, in the way that <FloatState> says: <RoundToWhole>.
    ;; Also: FORTI (INSIDEMAC2)
    ROUND_TO_WHOLE = 20
    ;; Drops what a number has after its point: <DropFraction>.
    ;; Also: FOTTI (INSIDEMAC2)
    DROP_FRACTION = 22
    ;; Multiplies the destination by 2 to the power of the source, a word: <ScaleNumber>.
    ;; Also: FOSCALB (INSIDEMAC2)
    SCALE = 24
    ;; Replaces a number by its exponent: <TakeExponent>.
    ;; Also: FOLOGB (INSIDEMAC2)
    GET_EXPONENT = 26
    ;; Says which <NumberClass> the source is, as a word: <ClassifyNumber>. The source has a format.
    ;; Also: FOCLASS (INSIDEMAC2)
    CLASSIFY = 28
    ;; Sets <FloatState> from a word.
    ;; Also: FOSETENV (INSIDEMAC2)
    SET_STATE = 1
    ;; Gives <FloatState> as a word.
    ;; Also: FOGETENV (INSIDEMAC2)
    GET_STATE = 3
    ;; Sets the address of the routine for a halt.
    ;; Also: FOSETTV (INSIDEMAC2)
    SET_HALT = 5
    ;; Gives that address.
    ;; Also: FOGETTV (INSIDEMAC2)
    GET_HALT = 7
    ;; Converts a <Decimal>: <ConvertFromDecimal>. The destination has a format.
    ;; Also: FOD2B (INSIDEMAC2)
    FROM_DECIMAL = 9
    ;; Converts to a <Decimal>, as a <DecimalForm> says: <ConvertToDecimal>. The source has a format.
    ;; Also: FOB2D (INSIDEMAC2)
    TO_DECIMAL = 11
    ;; Changes a number's sign.
    ;; Also: FONEG (INSIDEMAC2)
    NEGATE = 13
    ;; Takes a number's minus away.
    ;; Also: FOABS (INSIDEMAC2)
    ABSOLUTE = 15
    ;; Gives the source the destination's sign.
    ;; Also: FOCPYSGNX (INSIDEMAC2)
    COPY_SIGN = 17
    ;; Replaces the source by the next number on the way to the destination: <TakeNextNumber>. Both have a format.
    ;; Also: FONEXT (INSIDEMAC2)
    NEXT_NUMBER = 19
    ;; Raises the <FloatFlag> that a word gives: <RaiseGivenFlag>.
    ;; Also: FOSETXCP (INSIDEMAC2)
    RAISE = 21
    ;; Keeps <FloatState> in a word, and sets it to 0.
    ;; Also: FOPROCENTRY (INSIDEMAC2)
    ENTER = 23
    ;; Puts <FloatState> back, and raises the flags that were raised since: <LeaveProcedure>.
    ;; Also: FOPROCEXIT (INSIDEMAC2)
    LEAVE = 25
    ;; Finds if the <FloatFlag> that a word gives is raised. The word's high byte becomes 1 if it is, else 0.
    ;; Also: FOTESTXCP (INSIDEMAC2)
    TEST_FLAG = 27
.endenum

;; The form of an operand, which is added to a <FloatOperation>.
.enum FloatFormat
    ;; An <Extended>.
    ;; Also: FFEXT (INSIDEMAC2)
    EXTENDED = 0
    ;; 64 bits: a sign, 11 for the exponent, and 52 for the digits after the point.
    ;; Also: FFDBL (INSIDEMAC2)
    DOUBLE = $0800
    ;; 32 bits: a sign, 8 for the exponent, and 23 for the digits after the point.
    ;; Also: FFSGL (INSIDEMAC2)
    SINGLE = $1000
    ;; A word, with its sign.
    ;; Also: FFINT (INSIDEMAC2)
    INTEGER = $2000
    ;; A long, with its sign.
    ;; Also: FFLNG (INSIDEMAC2)
    LONG = $2800
    ;; A whole number of 64 bits, with its sign. Only its highest bit set says that it is not a number.
    ;; Also: FFCOMP (INSIDEMAC2)
    LONG_LONG = $3000
.endenum

;; A number of 80 bits: the form that all arithmetic is done in.
.enum Extended
    EXPONENT = 0 ;; The sign in bit 15, and the exponent plus <EXPONENT_BIAS>: a word.
    FRACTION = 2 ;; The digits, two longs. The point is after the first bit, which is set in a normal number.
    FRACTION_LOW = 6 ;; The low long.
.endenum

;; The length of an <Extended>.
EXTENDED_BYTES = 10

;; What an exponent has added, in each form.
EXPONENT_BIAS = $3FFF
SINGLE_BIAS = 127
DOUBLE_BIAS = 1023

;; The exponent of infinity and of what is not a number.
NO_EXPONENT = $7FFF

;; The lowest and the highest exponent of a single and of a double number, as <Extended> has them.
SINGLE_LOWEST = EXPONENT_BIAS - SINGLE_BIAS + 1
SINGLE_HIGHEST = EXPONENT_BIAS + SINGLE_BIAS
DOUBLE_LOWEST = EXPONENT_BIAS - DOUBLE_BIAS + 1
DOUBLE_HIGHEST = EXPONENT_BIAS + DOUBLE_BIAS

;; The bits of a double number's lowest long that an <Extended> has more.
DOUBLE_ROUND_MASK = $07FF

;; How many digits after the first bit each form has.
SINGLE_DIGITS = 23
DOUBLE_DIGITS = 52
EXTENDED_DIGITS = 63

;; What can go wrong: the number of a flag. It is a bit of the high byte of <FloatState>.
.enum FloatFlag
    ;; There is no sensible result.
    ;; Also: FBINVALID (INSIDEMAC2)
    INVALID = 0
    ;; The result is too small.
    ;; Also: FBUFLOW (INSIDEMAC2)
    UNDERFLOW = 1
    ;; The result is too large.
    ;; Also: FBOFLOW (INSIDEMAC2)
    OVERFLOW = 2
    ;; A number was divided by 0.
    ;; Also: FBDIVZER (INSIDEMAC2)
    DIVISION_BY_ZERO = 3
    ;; The result was rounded.
    ;; Also: FBINEXACT (INSIDEMAC2)
    INEXACT = 4
.endenum

;; All of them, as bits.
ALL_FLAGS = (1 << (FloatFlag::INEXACT + 1)) - 1

;; The state of the arithmetic, a word at <FloatingState>. The flags are bits 8 to 12, by <FloatFlag>, and the ones that
;; call the routine for a halt are bits 0 to 4. The members are the values of the others.
.enum FloatState
    ROUND_UPWARD = $2000 ;; Rounds to the higher number, rather than to the nearest.
    ROUND_DOWNWARD = $4000 ;; Rounds to the lower number.
    ROUND_TO_ZERO = $6000 ;; Drops the digits that don't fit.
    ROUNDED_AWAY = $0080 ;; The last result was rounded away from 0.
    DOUBLE_RESULTS = $0020 ;; Rounds all results as double numbers are.
    SINGLE_RESULTS = $0040 ;; Rounds all results as single numbers are.
.endenum

;; The parts of <FloatingState>.
.enum FloatArea
    MODES = 0 ;; <FloatState>: this byte has the way to round, and the flags.
    HALTS = 1 ;; This one has <FloatState>'s other bits.
    ;; The address of the routine for a halt. It is called with what the package was called with, then a flag's details.
    HALT_ROUTINE = 2
.endenum

;; The bits of <FloatArea::MODES> for the way to round, as single bits and together.
;; Also: FBRNDLO (INSIDEMAC2), FBRNDHI (INSIDEMAC2)
UPWARD_BIT = 5
DOWNWARD_BIT = 6
ROUND_MASK = FloatState::ROUND_TO_ZERO >> 8
UPWARD = FloatState::ROUND_UPWARD >> 8
DOWNWARD = FloatState::ROUND_DOWNWARD >> 8

;; The bit of <FloatArea::HALTS> for a number that was rounded away from 0.
;; Also: FBLSTRND (INSIDEMAC2)
ROUNDED_AWAY_BIT = 7

;; What <FloatArea::HALTS> has for the size of results.
RESULTS_MASK = FloatState::DOUBLE_RESULTS | FloatState::SINGLE_RESULTS

;; What a number is. For one with a minus, it is negative.
.enum NumberClass
    ;; Not a number, and it raises <FloatFlag::INVALID> when it is used.
    ;; Also: FCSNAN (INSIDEMAC2)
    SIGNALING_NAN = 1
    ;; Not a number.
    ;; Also: FCQNAN (INSIDEMAC2)
    QUIET_NAN = 2
    ;; Infinity.
    ;; Also: FCINF (INSIDEMAC2)
    INFINITE = 3
    ;; Zero.
    ;; Also: FCZERO (INSIDEMAC2)
    ZERO = 4
    ;; A normal number.
    ;; Also: FCNORM (INSIDEMAC2)
    NORMAL = 5
    ;; One that is so small that its first bit isn't set.
    ;; Also: FCDENORM (INSIDEMAC2)
    DENORMAL = 6
.endenum

;; The first long of the digits of what is not a number, without its code, which is in bits 16 to 23.
NAN_DIGITS = $40000000

;; An <Extended>'s first two words for what is not a number, as a long without its code.
NOT_A_NUMBER = NO_EXPONENT << 16 | NAN_DIGITS >> 16

;; The bit of the digits that says that this one doesn't raise <FloatFlag::INVALID>.
QUIET_BIT = 30

;; The codes of a result that is not a number.
.enum FloatNan
    ROOT = 1 ;; The square root of a number below 0.
    ADD = 2 ;; Infinity, less infinity.
    DIVIDE = 4 ;; Zero by zero, or infinity by infinity.
    MULTIPLY = 8 ;; Zero times infinity.
    REMAINDER = 9 ;; The remainder of infinity, or of a division by zero.
    LONG_LONG = 20 ;; From a <FloatFormat::LONG_LONG> that says so.
    NO_CODE = 21 ;; One without a code.
.endenum

;; What a comparison leaves in the CPU's flags: extend, negative and carry for less, zero for equal, none for greater,
;; and overflow when there is no order.
.enum FloatOrder
    GREATER = 0
    UNORDERED = 2
    EQUAL = 4
    LESS = $19
.endenum

;; A decimal number: the value of its digits as a whole number, times 10 to the power of its exponent. Of 20 digits the
;; last doesn't count: it only says that there are more than the first 19.
.enum Decimal
    SIGN = 0 ;; 1 for a minus, else 0: a byte, and one that isn't used.
    EXPONENT = 2 ;; The exponent, a word.
    ;; The digits, a string of up to 20 characters: "0" for zero, "I" for infinity, "N" and a code for what is not a
    ;; number, "?" for no room.
    DIGITS = 4
.endenum

;; How to write a number in digits.
.enum DecimalForm
    ;; 0 for a number of digits in all, 1 for a number of digits after the point: a byte, and one that isn't used.
    STYLE = 0
    DIGITS = 2 ;; That number, a word.
.endenum

;; The most digits that a <Decimal> gets from a number.
MOST_DIGITS = 19

;; The stack of <FloatingPointPackage>, as offsets from A6: the parameters. <CallFloat> can also be called from inside.
.enum FloatCall
    LOCALS = -2
    COUNT = -2 ;; How many bytes to take off the stack at the end: a word.
    RETURN = 4 ;; Where the caller goes on.
    OPERATION = 8 ;; The <FloatOperation> and the <FloatFormat>, a word.
    DESTINATION = 10 ;; The destination's address.
    SOURCE = 14 ;; The source's address, for an operation with two.
    FORM = 18 ;; The <DecimalForm>'s address, for <FloatOperation::TO_DECIMAL>.
.endenum

;; The parts of the <FloatOperation> and the <FloatFormat>.
OPERATION_MASK = $1E
FORMAT_MASK = $3800

;; The bits of a word of <OperationWords>. The bits between are the operation, and the <FloatFormat> of the source.
;; Three bits like those in the high byte are the destination's.
.enum OperationWord
    SINGLE_RESULT = $8000 ;; The result is rounded as a single number is.
    DOUBLE_RESULT = $4000 ;; The result is rounded as a double number is.
    RESULT_HAS_FORMAT = $0100 ;; The format is the destination's: in a word of the table only.
    READS_DESTINATION = $0080 ;; The destination is an operand.
    READS_SOURCE = $0040 ;; The source is an operand.
    WRITES_NUMBER = $0020 ;; The result is a number, for the destination.
    TWO_ADDRESSES = $0001 ;; There are two addresses on the stack.
.endenum

;; What parts of <OperationWords> have in common: operations on one number, conversions, and arithmetic with two
;; operands.
ONE_NUMBER = OperationWord::READS_DESTINATION | OperationWord::WRITES_NUMBER
CONVERSION = OperationWord::READS_SOURCE | OperationWord::WRITES_NUMBER | OperationWord::TWO_ADDRESSES
ARITHMETIC = ONE_NUMBER | OperationWord::READS_SOURCE | OperationWord::TWO_ADDRESSES

;; The same bits in D6, and those of the destination's format: a whole number, a long, a long of 64 bits.
;; <NOT_COMPARISON_BIT> and <NEEDS_ORDER_BIT> are bits of the operation.
SINGLE_RESULT_BIT = 31
DOUBLE_RESULT_BIT = 30
WHOLE_RESULT_BIT = 26
LONG_LONG_RESULT_BIT = 25
LONG_RESULT_BIT = 24
READS_DESTINATION_BIT = 23
READS_SOURCE_BIT = 22
WRITES_NUMBER_BIT = 21
NOT_COMPARISON_BIT = 20
NEEDS_ORDER_BIT = 17
TWO_ADDRESSES_BIT = 16

;; The first of the bits of D6 for the flags that an operation raises.
RAISED_BIT = 8

;; The signs in D6: the source's, which is also the result's, the destination's, and if they differ.
SIGN_BIT = 7
DESTINATION_SIGN_BIT = 6
SIGNS_DIFFER_BIT = 5
MINUS = 1 << SIGN_BIT
TURN_SIGN = MINUS | 1 << SIGNS_DIFFER_BIT

;; The bit of D3 for a number that was too small to be normal.
DENORMAL_BIT = 31

;; The most that digits are shifted: what is left then is below half of the last digit, so more makes no difference.
MOST_SHIFT = 66

;; The largest power of ten that a number is scaled by, how many powers <TensTable> has, and the first that <SmallTens>
;; doesn't.
HIGHEST_TEN = 5000
TENS_COUNT = 9
FIRST_LARGE_TEN = 15

;; The largest exponent of a <Decimal> that <ConvertFromDecimal> has not to make less.
EXACT_TEN = 27

;; The logarithm of 2 to base 10, times 65536, and the fraction of that.
LOG_OF_2 = $4D104D42

;; Ten to the 19th power, in two longs.
TEN_TO_19_HIGH = $8AC72304
TEN_TO_19_LOW = $89E80000

;; Numbers that <TakeNextNumber> has on the stack, as offsets from A4, and how long they are.
.enum NextNumberWork
    OTHER = 0 ;; Zero, then the number to go to.
    NUMBER = 10 ;; The number that changes.
    CLASS = 20 ;; The result's <NumberClass>.
.endenum
NEXT_NUMBER_BYTES = 22

;; Numbers that the conversions of a <Decimal> have on the stack, as offsets from A3, and how long they are.
.enum DecimalWork
    NUMBER = 0 ;; The number that is scaled.
    TENS = 10 ;; A power of ten.
    ORIGINAL = 20 ;; The number before it was scaled: for <ConvertToDecimal> only.
.endenum
FROM_DECIMAL_BYTES = 20
TO_DECIMAL_BYTES = 30

;; A power of ten in <TensTable>, as offsets from its start.
.enum TenEntry
    POWER = 0 ;; The power, a word.
    ROUNDED = 2 ;; 0 if the number is exact, 1 if it is a little too large, -1 if it is too small.
    NUMBER = 4 ;; The number, an <Extended>.
.endenum

;; An entry of <TensTable>, a <TenEntry>.
;; Parameters:
;;   power = the power
;;   rounded = how the number was rounded
;;   first = the number's sign and exponent
;;   high = the high long of its digits
;;   low = the low long
.macro TenPower power, rounded, first, high, low
    .dbyt power, rounded
    FloatNumber first, high, low
.endmacro

;; An entry of a table of routines, as an offset.
;; Parameters:
;;   base = the place that the offset is from
;;   routine = the routine
.macro FloatRoutine base, routine
    .dbyt (routine - base) & $FFFF
.endmacro

    .if SE_ROM
    RomBlock 1, FloatingPointPackage, DecimalPackage
    .else
    RomBlock 10, FloatingPointPackage, CrossCursor
    .endif

;; Does an operation on floating-point numbers.
;; In: 4(a7) = the <FloatOperation> plus a <FloatFormat>, a word; 6(a7) = the destination's address; 10(a7) = the
;;   source's, for an operation with two; 14(a7) = the address of a <DecimalForm>, for <FloatOperation::TO_DECIMAL>
;; Out: d0 = for <FloatOperation::REMAINDER> the low seven bits of the quotient, with its sign, else unchanged, a word;
;;   the flags = for a comparison one of <FloatOrder>; the parameters are off the stack
;; Keeps: d1-d7, a0-a6
;; Also: Pack4 (INSIDEMAC2)
.proc FloatingPointPackage
    bra Begin
    .dbyt 0
    .byte "PACK"
    .dbyt 4, 2
    Begin:
    link a6,#FloatCall::LOCALS
    movem.l d0-d7/a0-a4,-[a7]
    movea.w #FloatingState,a0
    bra CallFloat::Decode
.endproc

;; What each <FloatOperation> with an even number needs: the bits of <OperationWord>.
OperationWords:
    .dbyt ARITHMETIC, ARITHMETIC, ARITHMETIC, ARITHMETIC
    .dbyt OperationWord::READS_DESTINATION | OperationWord::READS_SOURCE | OperationWord::TWO_ADDRESSES
    .dbyt OperationWord::READS_DESTINATION | OperationWord::READS_SOURCE | OperationWord::TWO_ADDRESSES
    .dbyt ARITHMETIC
    .dbyt CONVERSION
    .dbyt OperationWord::RESULT_HAS_FORMAT | CONVERSION
    .dbyt ONE_NUMBER, ONE_NUMBER, ONE_NUMBER
    .dbyt ONE_NUMBER | OperationWord::TWO_ADDRESSES
    .dbyt ONE_NUMBER
    .dbyt OperationWord::READS_SOURCE | OperationWord::TWO_ADDRESSES

;; Does an operation as <FloatingPointPackage> does, for the package itself.
;; In: a0 = the address of <FloatingState> or of one like it; 4(a7) and up = as for <FloatingPointPackage>
;; Out: d0 = as <FloatingPointPackage> gives it, with the flags; the parameters are off the stack
;; Keeps: d1-d7, a0-a6
.proc CallFloat
    link a6,#FloatCall::LOCALS
    movem.l d0-d7/a0-a4,-[a7]
    Decode:
    move.w [FloatCall::OPERATION,a6],d6
    moveq #OPERATION_MASK,d7
    and.w d6,d7
    bclr #0,d6 ; The odd ones aren't arithmetic.
    bne.w OtherOperations
    bclr #ROUNDED_AWAY_BIT,[FloatArea::HALTS,a0]
    or.w [OperationWords,pc,d7.w],d6
    moveq #RESULTS_MASK,d0
    and.b [FloatArea::HALTS,a0],d0
    ror.w #7,d0
    or.w d0,d6
    btst #8,d6
    beq Unpack

    ; Moves the format from the source's place to the destination's, and has the result rounded like that.
    move.w d6,d0
    andi.w #$FF,d6
    andi.w #FORMAT_MASK,d0
    move.w d0,d1
    lsl.w #3,d1
    ror.w #3,d0
    or.w d0,d6
    or.w d1,d6
    Unpack:
    swap d6
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    move.l d2,d3
    move.w d2,d6
    btst #READS_DESTINATION_BIT,d6
    beq NoDestination
    move.l d6,d0
    swap d0 ; The destination's format.
    ror.w #7,d0
    movea.l [FloatCall::DESTINATION,a6],a3
    bsr.w UnpackNumber
    NoDestination:
    btst #READS_SOURCE_BIT,d6
    beq SignsDiffer

    ; What was read is the destination.
    movea.l d4,a1
    movea.l d5,a2
    move.l a4,-[a7]
    ror.b #1,d6
    add.w d2,d2
    move.w d3,d0
    add.w d3,d3
    add.w d0,d3
    move.l d6,d0
    swap d0
    rol.w #6,d0
    movea.l [FloatCall::SOURCE,a6],a3
    bsr.w UnpackNumber
    movea.l [a7]+,a3
    SignsDiffer:
    asl.b #1,d6 ; Finds if the first two bits differ.
    bvc Dispatch
    bset #SIGNS_DIFFER_BIT + 1,d6
    Dispatch:
    roxr.b #1,d6
    move.w d7,d0
    .if SE_ROM
    moveq #0,d7
    .else
    clr.l d7
    .endif
    pea [EndOperation,pc] ; Where the operation's routine goes back to.
    tst.w d2
    bne.w ReturnNan
    Operate:
    move.w [FloatRoutines,pc,d0.w],d0
    jmp [Operate,pc,d0.w]
.endproc

;; The routines for the even <FloatOperation> numbers, as offsets from <CallFloat::Operate>.
FloatRoutines:
    FloatRoutine CallFloat::Operate, AddNumbers
    FloatRoutine CallFloat::Operate, SubtractNumbers
    FloatRoutine CallFloat::Operate, MultiplyNumbers
    FloatRoutine CallFloat::Operate, DivideNumbers
    FloatRoutine CallFloat::Operate, CompareNumbers
    FloatRoutine CallFloat::Operate, CompareNumbers
    FloatRoutine CallFloat::Operate, TakeRemainder
    FloatRoutine CallFloat::Operate, ConvertToExtended
    FloatRoutine CallFloat::Operate, ConvertFromExtended
    FloatRoutine CallFloat::Operate, TakeSquareRoot
    FloatRoutine CallFloat::Operate, RoundToWhole
    FloatRoutine CallFloat::Operate, DropFraction
    FloatRoutine CallFloat::Operate, ScaleNumber
    FloatRoutine CallFloat::Operate, TakeExponent
    FloatRoutine CallFloat::Operate, ClassifyNumber

;; Ends an operation of <CallFloat>: writes the result, raises its flags, and takes the parameters off the stack.
;; In: d4-d7, a4 = the result; a0 = the address of <FloatingState>, a6 = the frame of <FloatCall>
.proc EndOperation
    btst #WRITES_NUMBER_BIT,d6
    beq RaiseFlags
    move.l d6,d0
    swap d0
    ror.w #7,d0 ; The destination's format.
    bsr.w PackNumber

    ; Adds the flags in D6 to the state. For one that has a halt, calls <FloatArea::HALT_ROUTINE> with the operation and
    ; its parameters, and the address of a record: the flags that halt, and the CPU's flags, two words. That routine
    ; takes only its parameters off.
    RaiseFlags:
    swap d7
    move.w [a0],d0
    clr.b d6
    or.w d6,d0
    move.w d0,[a0]+
    ror.w #8,d6
    and.w d6,d0
    beq CountAddresses
    move.w d7,-[a7]
    move.w d0,-[a7]
    pea [a7]
    movem.l [FloatCall::RETURN + 2,a6],d0-d3 ; The parameters, after the return address's low word.
    movem.l d0-d3,-[a7]
    addq.l #2,a7
    movea.l [a0],a0
    jsr [a0]
    move.l [a7]+,d7
    CountAddresses:
    btst #TWO_ADDRESSES_BIT,d6
    beq OneAddress
    TwoAddresses:
    moveq #FloatCall::FORM - FloatCall::COUNT - 4,d0
    moveq #FloatCall::SOURCE,d1
    bra Return
    OneAddress:
    moveq #FloatCall::SOURCE - FloatCall::COUNT - 4,d0
    moveq #FloatCall::DESTINATION,d1

    ; Moves the return address to the last parameter's place.
    Return:
    move.w d0,[FloatCall::COUNT,a6]
    move.l [FloatCall::RETURN,a6],[0,a6,d1.w]
    movea.l [a6],a6
    move d7,ccr
    movem.l [a7]+,d0-d7/a0-a4
    adda.w [a7],a7 ; Skips the parameters.
    rts
    ThreeAddresses:
    moveq #FloatCall::FORM - FloatCall::COUNT,d0
    moveq #FloatCall::FORM,d1
    bra Return
.endproc

;; Takes a number apart.
;; In: d0 = its <FloatFormat> divided by $400, other bits don't count; a3 = the number's address; d2, d3, d6 = as they
;;   are without this number
;; Out: d4-d5 = its digits, a4 = its exponent, d6 = with its sign, and <FloatFlag::INVALID> raised for a
;;   <NumberClass::SIGNALING_NAN>; d2 = 2 more for what is not a number, d3 = 2 more for zero and 4 more for infinity, a
;;   word, and bit 31 set for a number that wasn't normal; d0-d1 = changed
;; Keeps: d7, a0-a3, a5-a6
.proc UnpackNumber
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    andi.w #$E,d0
    move.w [Formats,pc,d0.w],d0
    jmp [UnpackNumber,pc,d0.w]
    Formats:
    .if SE_ROM
    FloatRoutine UnpackNumber, FromExtended
    FloatRoutine UnpackNumber, FromDouble
    .else
    FloatRoutine UnpackNumber, UnpackNumber::FromExtended
    FloatRoutine UnpackNumber, UnpackNumber::FromDouble
    .endif
    FloatRoutine UnpackNumber, UnpackNumber::FromSingle
    .if SE_ROM
    FloatRoutine UnpackNumber, FromExtended
    FloatRoutine UnpackNumber, FromInteger
    FloatRoutine UnpackNumber, FromLong
    FloatRoutine UnpackNumber, FromLongLong
    .else
    FloatRoutine UnpackNumber, UnpackNumber::FromExtended
    FloatRoutine UnpackNumber, UnpackNumber::FromInteger
    FloatRoutine UnpackNumber, UnpackNumber::FromLong
    FloatRoutine UnpackNumber, UnpackNumber::FromLongLong
    .endif
    FromInteger:
    moveq #15,d0
    move.w [a3],d4
    swap d4
    bra CheckWhole
    FromLong:
    moveq #31,d0
    move.l [a3],d4
    bra CheckWhole
    FromLongLong:
    moveq #63,d0
    move.l [a3],d4
    move.l [4,a3],d5
    beq LowIsZero
    tst.l d4
    bra CheckSign
    LowIsZero:
    cmpi.l #$80000000,d4
    bne CheckWhole
    movea.w #NO_EXPONENT,a4
    moveq #FloatNan::LONG_LONG,d4
    swap d4
    bset #QUIET_BIT,d4
    bra IsNan
    CheckWhole:
    tst.l d4
    beq IsZero
    CheckSign:
    bpl Positive
    bset #SIGN_BIT,d6
    neg.l d5
    negx.l d4
    Positive:
    addi.w #EXPONENT_BIAS,d0
    tst.l d4
    bmi HaveExponent
    bra Normalize
    FromExtended:
    move.w [a3],d0
    bpl SignTaken
    bset #SIGN_BIT,d6
    bclr #15,d0
    SignTaken:
    move.l [Extended::FRACTION,a3],d4
    move.l [Extended::FRACTION_LOW,a3],d5
    cmpi.w #NO_EXPONENT,d0
    beq Special
    tst.l d4
    bmi HaveExponent
    NotNormal:
    tst.l d4
    bne IsDenormal
    tst.l d5
    bne IsDenormal
    IsZero:
    suba.l a4,a4
    addq.w #2,d3
    rts
    IsDenormal:
    bset #DENORMAL_BIT,d3
    Normalize:
    subq.w #1,d0
    add.l d5,d5
    addx.l d4,d4
    bpl Normalize
    HaveExponent:
    ext.l d0
    movea.l d0,a4
    rts
    Special:
    movea.w #NO_EXPONENT,a4
    bclr #31,d4
    tst.l d4
    bne IsNan
    tst.l d5
    bne IsNan
    addq.w #4,d3
    rts
    IsNan:
    bset #QUIET_BIT,d4
    bne NanCounted
    bset #RAISED_BIT + FloatFlag::INVALID,d6
    NanCounted:
    addq.w #2,d2
    rts
    FromSingle:
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.l [a3],d4
    add.b d6,d6 ; Puts the sign in the first bit.
    add.l d4,d4
    roxr.b #1,d6
    rol.l #8,d4
    move.b d4,d0
    beq SmallSingle
    move.b #1,d4 ; The first bit, which this form doesn't have.
    ror.l #1,d4
    cmpi.b #$FF,d0
    beq Special
    addi.w #EXPONENT_BIAS - SINGLE_BIAS,d0
    bra HaveExponent
    SmallSingle:
    move.w #SINGLE_LOWEST,d0
    ror.l #1,d4
    bra NotNormal
    FromDouble:
    move.l [a3],d4
    bpl DoubleSignTaken
    bset #SIGN_BIT,d6

    ; Moves the digits to the place that they have in an <Extended>.
    DoubleSignTaken:
    move.l [4,a3],d5
    rol.l #8,d5
    rol.l #3,d5
    rol.l #8,d4
    rol.l #4,d4
    move.w d4,d0
    lsr.l #1,d4
    andi.w #$F800,d4
    move.w d5,d1
    andi.w #DOUBLE_ROUND_MASK,d1
    or.w d1,d4
    andi.w #$F800,d5
    andi.w #DOUBLE_ROUND_MASK,d0
    bne NormalDouble
    move.w #DOUBLE_LOWEST,d0
    bra.w NotNormal
    NormalDouble:
    cmpi.w #DOUBLE_ROUND_MASK,d0
    beq.w Special
    bset #31,d4
    addi.w #EXPONENT_BIAS - DOUBLE_BIAS,d0
    bra.w HaveExponent
.endproc

;; Gives what is not a number as the result, and raises <FloatFlag::INVALID>.
;; In: d0 = the code, one of <FloatNan>, a long; d6 = the operation
;; Out: d4-d6, a4 = as <FitNan> gives them, d0-d1, d3 = changed
.proc ReturnInvalid
    bset #RAISED_BIT + FloatFlag::INVALID,d6
    swap d0
    bset #QUIET_BIT,d0
    move.l d0,d4
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif
    movea.w #NO_EXPONENT,a4
    bra FitNan
.endproc

;; Gives the operand that is not a number as the result. When both are not, it is the one with the higher code, or the
;; source.
;; In: d2 = 2 for the source, 4 for the destination, 6 for both; d4-d6, a1-a4 = the operands
;; Out: d4-d6, a4 = as <FitNan> gives them, d0-d1, d3 = changed
.proc ReturnNan
    cmpi.w #2,d2
    beq FitNan
    cmpi.w #4,d2
    beq TakeDestination
    move.l #$00FF0000,d0
    move.l a1,d1
    and.l d0,d1
    and.l d4,d0
    cmp.l d0,d1
    ble FitNan
    TakeDestination:
    rol.b #1,d6
    movea.l a3,a4
    move.l a2,d5
    move.l a1,d4
.endproc

;; Makes what is not a number fit the form of the result: a whole number can only be the lowest one.
;; In: d4-d5 = the digits, d6 = the operation, a4 = <NO_EXPONENT>
;; Out: d4-d6, a4 = the result; d0-d1, d3 = changed. For a comparison and for <FloatOperation::CLASSIFY>, as
;;   <CompareNumbers::Answer> and <ClassifyNumber::Answer>
.proc FitNan
    btst #WHOLE_RESULT_BIT,d6
    beq NotWhole
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    moveq #1,d5
    ror.l #1,d5
    btst #LONG_RESULT_BIT,d6
    bne Lowest
    btst #LONG_LONG_RESULT_BIT,d6 ; This form has a value for what is not a number.
    bne LowestLongLong
    swap d5
    Lowest:
    bset #RAISED_BIT + FloatFlag::INVALID,d6
    rts
    LowestLongLong:
    exg d4,d5
    rts
    NotWhole:
    btst #WRITES_NUMBER_BIT,d6
    bne DropDigits
    btst #NOT_COMPARISON_BIT,d6
    bne Classify
    moveq #FloatOrder::UNORDERED,d0
    bra.w CompareNumbers::Answer
    Classify:
    moveq #NumberClass::SIGNALING_NAN,d0
    bclr #RAISED_BIT + FloatFlag::INVALID,d6
    bne ClassFound
    addq.w #1,d0
    ClassFound:
    bra.w ClassifyNumber::Answer
    DropDigits:
    btst #SINGLE_RESULT_BIT,d6
    beq NotSingle
    moveq #0,d5
    move.b d5,d4
    bra CheckCode
    NotSingle:
    btst #DOUBLE_RESULT_BIT,d6
    beq CheckCode
    andi.w #~DOUBLE_ROUND_MASK & $FFFF,d5
    CheckCode:
    move.l d4,d0
    bclr #QUIET_BIT,d0
    or.l d5,d0
    bne Done
    moveq #FloatNan::NO_CODE,d4
    swap d4
    bset #QUIET_BIT,d4
    Done:
    rts
.endproc

;; Gives the destination as the result.
;; In: d6 = the operation, with the signs, a1-a3 = the destination
;; Out: d4-d6, a4 = the result
.proc ReturnDestination
    add.b d6,d6
    SignIsRight:
    move.l a1,d4
    move.l a2,d5
    movea.l a3,a4
    SourceIsResult:
    rts
.endproc

;; Shifts digits right. What goes out of D7 at the right stays in its low byte as all ones.
;; In: d0 = by how many bits, unsigned and not 0, a word; d4-d5, d7 = the digits, a word
;; Out: d0 = 0, a word, d4-d5, d7 = shifted, a word, d1 = changed
;; Keeps: d2-d3, d6, a0-a6
.proc ShiftDigits
    cmpi.w #MOST_SHIFT,d0
    bls NextBit
    move.w #MOST_SHIFT,d0
    NextBit:
    lsr.l #1,d4
    roxr.l #1,d5
    roxr.w #1,d7
    scs d1
    or.b d1,d7
    subq.w #1,d0
    bne NextBit
    rts
.endproc

;; Brings a result to its form: shifts the digits left until the first bit is set, then rounds them with <FitNumber>.
;; In: d4-d5, d7 = the digits, a word, a4 = the exponent, d6 = the operation, a0 = the address of <FloatingState>
;; Out: d4-d6, a4 = the result; d0-d2, d7, a3 = changed
.proc FinishDigits
    tst.l d4
    bne NotZero
    tst.l d5
    bne NotZero
    tst.w d7
    bne NotZero
    suba.l a4,a4
    rts
    NotZero:
    tst.l d4
    bra CheckBit
    NextBit:
    subq.l #1,a4
    add.w d7,d7
    addx.l d5,d5
    addx.l d4,d4
    CheckBit:
    bpl NextBit
.endproc

;; Rounds a normal number to the form of the result, and raises the flags for that.
;; In: d4-d5, d7 = the digits, a word, a4 = the exponent, d6 = the operation, a0 = the address of <FloatingState>
;; Out: d4-d6, a4 = the result; d0-d2, d7, a3 = changed
.proc FitNumber
    tst.l d6
    bmi.w FitSingle
    btst #DOUBLE_RESULT_BIT,d6
    bne.w FitDouble
    suba.l a3,a3
    bsr RaiseExponent
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    moveq #1,d2
    btst #0,d5 ; An odd digit?
    bsr RoundDigits
    movea.w #NO_EXPONENT - 1,a3
    bsr CheckOverflow
    beq Done
    movea.l a3,a4
    moveq #-1,d4
    move.l d4,d5
    Done:
    rts
.endproc

;; For an exponent that is too low, shifts the digits right until it is not, and raises <FloatFlag::UNDERFLOW>.
;; In: a3 = the lowest exponent, a4 = the exponent, d4-d5, d7 = the digits, a word, d6 = the operation
;; Out: a4 = at least a3, d4-d7 = changed for that; d0-d1 = changed
;; Keeps: d2-d3, a0-a3, a5-a6
.proc RaiseExponent
    move.l a3,d0
    sub.l a4,d0
    bgt TooLow
    rts
    TooLow:
    bset #RAISED_BIT + FloatFlag::UNDERFLOW,d6
    movea.l a3,a4
    bra ShiftDigits
.endproc

;; Rounds digits, as the state says. <FloatFlag::INEXACT> is raised if there was something to round, else
;; <FloatFlag::UNDERFLOW> is taken back.
;; In: zero = set if the last digit is even, d1-d2 = the value of the last digit, d4-d5 = the digits, d7 = those after
;;   them, a word, d6 = the operation, a0 = the address of <FloatingState>, a4 = the exponent
;; Out: d4-d6, a4 = rounded, d0 = changed
;; Keeps: d1-d3, d7, a0-a3, a5-a6
.proc RoundDigits
    sne d0
    tst.w d7
    bne Inexact
    bclr #RAISED_BIT + FloatFlag::UNDERFLOW,d6
    rts
    Inexact:
    bset #RAISED_BIT + FloatFlag::INEXACT,d6
    btst #UPWARD_BIT,[a0]
    beq NotUpward
    btst #DOWNWARD_BIT,[a0]
    beq Upward
    rts
    Upward:
    tst.b d6
    bpl AwayFromZero
    rts
    NotUpward:
    btst #DOWNWARD_BIT,[a0]
    bne Downward

    ; To the nearest, and from halfway to the even one.
    cmpi.w #$8000,d7
    bcc HalfOrMore
    rts
    HalfOrMore:
    bhi AwayFromZero
    tst.b d0
    bne AwayFromZero
    rts
    Downward:
    tst.b d6
    bmi AwayFromZero
    rts
    AwayFromZero:
    bset #ROUNDED_AWAY_BIT,[FloatArea::HALTS,a0]
    add.l d2,d5
    addx.l d1,d4
    bcc Done
    roxr.l #1,d4
    addq.l #1,a4
    Done:
    rts
.endproc

;; For an exponent that is too high, gives infinity, or says that the result is the largest number. That goes by the way
;; to round.
;; In: a3 = the highest exponent, a4 = the exponent, d6 = the operation, a0 = the address of <FloatingState>
;; Out: zero = false if the largest number is the result; a4, d4-d5 = infinity if the exponent is too high; d6 = with
;;   <FloatFlag::OVERFLOW> and <FloatFlag::INEXACT> then; d0-d1 = changed
;; Keeps: d2-d3, d7, a0-a3, a5-a6
.proc CheckOverflow
    cmpa.l a4,a3
    blt TooHigh
    clr.w d0
    rts
    TooHigh:
    bset #RAISED_BIT + FloatFlag::OVERFLOW,d6
    bset #RAISED_BIT + FloatFlag::INEXACT,d6
    movea.w #NO_EXPONENT,a4
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    move.b [a0],d1
    andi.b #ROUND_MASK,d1
    bne NotNearest
    rts
    NotNearest:
    cmpi.b #ROUND_MASK,d1
    bne OneWay
    tst.b d1
    rts
    OneWay:
    tst.b d6
    bmi WithMinus
    cmpi.b #UPWARD,d1
    rts
    WithMinus:
    cmpi.b #DOWNWARD,d1
    rts
.endproc

;; Rounds a normal number to the digits and the exponents of <FloatFormat::SINGLE>.
;; In: d4-d5, d7 = the digits, a word, a4 = the exponent, d6 = the operation, a0 = the address of <FloatingState>
;; Out: d4-d6, a4 = the result; d0-d2, d7, a3 = changed
.proc FitSingle
    movea.w #SINGLE_LOWEST,a3
    bsr.w RaiseExponent

    ; The digits after the 24 go to D7.
    tst.l d5
    sne d0
    or.b d0,d7
    add.b d4,d4
    roxr.w #1,d7
    or.b d4,d7
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif
    clr.b d4
    move.l #1 << 8,d1
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    btst #8,d4
    bsr.w RoundDigits
    movea.w #SINGLE_HIGHEST,a3
    bsr CheckOverflow
    beq Done
    movea.l a3,a4
    moveq #-1,d4
    clr.b d4
    Done:
    rts
.endproc

;; Rounds a normal number to the digits and the exponents of <FloatFormat::DOUBLE>.
;; In: d4-d5, d7 = the digits, a word, a4 = the exponent, d6 = the operation, a0 = the address of <FloatingState>
;; Out: d4-d6, a4 = the result; d0-d2, d7, a3 = changed
.proc FitDouble
    movea.w #DOUBLE_LOWEST,a3
    bsr.w RaiseExponent

    ; The digits after the 53 go to D7.
    move.w #DOUBLE_ROUND_MASK,d0
    and.w d5,d0
    andi.w #~DOUBLE_ROUND_MASK & $FFFF,d5
    lsl.w #5,d0
    lsr.w #1,d7
    bcc LastBitKept
    bset #0,d7
    LastBitKept:
    or.w d0,d7
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    move.l #1 << 11,d2
    btst #11,d5
    bsr.w RoundDigits
    movea.w #DOUBLE_HIGHEST,a3
    bsr.w CheckOverflow
    beq Done
    movea.l a3,a4
    moveq #-1,d4
    move.l #~DOUBLE_ROUND_MASK,d5
    Done:
    rts
.endproc

;; Writes a number at the destination.
;; In: d0 = the <FloatFormat> divided by $400, other bits don't count; d4-d6, a4 = the number, a6 = the frame of
;;   <FloatCall>
;; Out: d0, d3-d6, a3 = changed
;; Keeps: d1-d2, d7, a0-a2, a4-a6
.proc PackNumber
    andi.w #$E,d0
    move.w [Formats,pc,d0.w],d0
    movea.l [FloatCall::DESTINATION,a6],a3
    move.w a4,d3
    cmpi.w #NO_EXPONENT,d3
    jmp [PackNumber,pc,d0.w]

    ; There is none for the fourth.
    Formats:
    .if SE_ROM
    FloatRoutine PackNumber, ToExtended
    FloatRoutine PackNumber, ToDouble
    FloatRoutine PackNumber, ToSingle
    .else
    FloatRoutine PackNumber, PackNumber::ToExtended
    FloatRoutine PackNumber, PackNumber::ToDouble
    FloatRoutine PackNumber, PackNumber::ToSingle
    .endif
    .dbyt 0
    .if SE_ROM
    FloatRoutine PackNumber, ToInteger
    FloatRoutine PackNumber, ToLong
    FloatRoutine PackNumber, ToLongLong
    .else
    FloatRoutine PackNumber, PackNumber::ToInteger
    FloatRoutine PackNumber, PackNumber::ToLong
    FloatRoutine PackNumber, PackNumber::ToLongLong
    .endif
    ToInteger:
    move.w d5,[a3]
    rts
    ToLong:
    move.l d5,[a3]
    rts
    ToLongLong:
    move.l d4,[a3]+
    move.l d5,[a3]
    rts

    ; A number that is too small for a shorter form can be a normal one here.
    ToExtended:
    btst #RAISED_BIT + FloatFlag::UNDERFLOW,d6
    beq AddSign
    tst.w d3
    beq AddSign
    tst.l d4
    bne CheckBit
    tst.l d5
    bne NextBit
    .if SE_ROM
    moveq #0,d3
    .else
    clr.l d3
    .endif
    bra AddSign
    NextBit:
    subq.w #1,d3
    add.l d5,d5
    addx.l d4,d4
    CheckBit:
    bpl NextBit
    AddSign:
    tst.b d6
    bpl Write
    addi.w #$8000,d3
    Write:
    move.w d3,[a3]+
    move.l d4,[a3]+
    move.l d5,[a3]
    rts
    ToSingle:
    bne SingleNumber
    move.w #SINGLE_HIGHEST + 2,d3
    bra SingleExponent
    SingleNumber:
    tst.w d3
    bne SingleExponent
    move.w #SINGLE_LOWEST,d3
    SingleExponent:
    subi.w #EXPONENT_BIAS - SINGLE_BIAS,d3
    add.l d4,d4 ; Drops the first bit, which this form doesn't have.
    bcs SingleParts
    subq.w #1,d3
    SingleParts:
    or.w d3,d4
    ror.l #8,d4
    add.b d6,d6
    roxr.l #1,d4
    move.l d4,[a3]
    rts
    ToDouble:
    bne DoubleNumber
    move.w #DOUBLE_HIGHEST + 2,d3
    bra DoubleExponent
    DoubleNumber:
    tst.w d3
    bne DoubleExponent
    move.w #DOUBLE_LOWEST,d3
    DoubleExponent:
    subi.w #EXPONENT_BIAS - DOUBLE_BIAS,d3
    tst.l d4
    bmi DoubleParts
    subq.w #1,d3
    DoubleParts:
    move.l #DOUBLE_ROUND_MASK,d0
    and.l d4,d0
    or.l d0,d5
    ror.l #8,d5
    ror.l #3,d5
    andi.w #~DOUBLE_ROUND_MASK & $FFFF,d4
    add.l d4,d4
    or.w d3,d4
    ror.l #8,d4
    ror.l #3,d4
    add.b d6,d6
    roxr.l #1,d4
    move.l d4,[a3]+
    move.l d5,[a3]
    rts
.endproc

;; Subtracts the source from the destination: adds it with its sign turned.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc SubtractNumbers
    eori.b #TURN_SIGN,d6
.endproc

;; Adds the source to the destination.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc AddNumbers
    move.w [Kinds,pc,d3.w],d3
    jmp [AddNumbers,pc,d3.w]

    ; By the source: a number, zero, infinity. The first three are for a destination that is a number, then for zero and
    ; for infinity.
    Kinds:
    .if SE_ROM
    FloatRoutine AddNumbers, BothNumbers
    FloatRoutine AddNumbers, ToDestination
    .else
    FloatRoutine AddNumbers, AddNumbers::BothNumbers
    FloatRoutine AddNumbers, AddNumbers::ToDestination
    .endif
    FloatRoutine AddNumbers, ReturnDestination::SourceIsResult
    .if SE_ROM
    FloatRoutine AddNumbers, ToSource
    FloatRoutine AddNumbers, BothZero
    .else
    FloatRoutine AddNumbers, AddNumbers::ToSource
    FloatRoutine AddNumbers, AddNumbers::BothZero
    .endif
    FloatRoutine AddNumbers, ReturnDestination::SourceIsResult
    FloatRoutine AddNumbers, ReturnDestination
    FloatRoutine AddNumbers, ReturnDestination
    .if SE_ROM
    FloatRoutine AddNumbers, BothInfinite
    .else
    FloatRoutine AddNumbers, AddNumbers::BothInfinite
    .endif

    ; The one with the lower exponent goes to D4 and D5, and the other to D3 and A2.
    BothNumbers:
    move.l d4,d3
    move.l a1,d4
    exg d5,a2
    move.w a4,d0
    sub.w a3,d0
    beq Aligned
    bgt Align

    ; The destination's exponent is the higher one.
    exg d5,a2
    exg d4,d3
    neg.w d0
    movea.l a3,a4
    add.b d6,d6 ; Takes the destination's sign, and leaves the bit for signs that differ.
    asr.b #1,d6
    Align:
    bsr.w ShiftDigits
    Aligned:
    btst #SIGNS_DIFFER_BIT,d6
    bne Subtract
    add.l a2,d5
    addx.l d3,d4
    bcc Fit
    roxr.l #1,d4
    roxr.l #1,d5
    roxr.w #1,d7
    addq.l #1,a4
    Fit:
    bra.w FitNumber

    ; The sign is that of the number with the higher exponent, unless the other one is larger.
    Subtract:
    not.b d6
    sub.l a2,d5
    subx.l d3,d4
    beq ZeroResult
    bcc Finish
    neg.w d7
    negx.l d5
    negx.l d4
    not.b d6
    Finish:
    bra.w FinishDigits::NotZero
    BothZero:
    btst #SIGNS_DIFFER_BIT,d6
    beq Done

    ; Numbers that cancel give 0, with a minus only when rounding downward.
    ZeroResult:
    suba.l a4,a4
    clr.b d6
    btst #DOWNWARD_BIT,[a0]
    beq Done
    btst #UPWARD_BIT,[a0]
    bne Done
    not.b d6
    Done:
    rts
    ToDestination:
    move.l a2,d5
    move.l a1,d4
    movea.l a3,a4
    add.b d6,d6
    ToSource:
    bra.w FitNumber
    BothInfinite:
    btst #SIGNS_DIFFER_BIT,d6
    bne Invalid
    rts
    Invalid:
    moveq #FloatNan::ADD,d0
    bra.w ReturnInvalid
.endproc

;; Multiplies the destination by the source.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc MultiplyNumbers
    rol.b #2,d6 ; The result has a minus if the signs differ.
    moveq #FloatNan::MULTIPLY,d0
    move.w [Kinds,pc,d3.w],d3
    jmp [MultiplyNumbers,pc,d3.w]

    ; In the order of <AddNumbers::Kinds>.
    Kinds:
    .if SE_ROM
    FloatRoutine MultiplyNumbers, BothNumbers
    .else
    FloatRoutine MultiplyNumbers, MultiplyNumbers::BothNumbers
    .endif
    FloatRoutine MultiplyNumbers, ReturnDestination::SourceIsResult
    FloatRoutine MultiplyNumbers, ReturnDestination::SourceIsResult
    FloatRoutine MultiplyNumbers, ReturnDestination::SignIsRight
    FloatRoutine MultiplyNumbers, ReturnDestination::SourceIsResult
    FloatRoutine MultiplyNumbers, ReturnInvalid
    FloatRoutine MultiplyNumbers, ReturnDestination::SignIsRight
    FloatRoutine MultiplyNumbers, ReturnInvalid
    FloatRoutine MultiplyNumbers, ReturnDestination::SourceIsResult
    BothNumbers:
    adda.l a3,a4
    suba.w #EXPONENT_BIAS - 1,a4

    ; The product of four pairs of longs. Those with the source's low long are left out if that is 0.
    movem.l d5-d6/a0,-[a7]
    movea.l d4,a3 ; The source's high long. Its low one is at the stack's top.
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    movea.l d4,a0
    move.l [a7],d1
    bne LowLongs
    move.l a2,d0
    beq HighLongs
    bra MiddleLongs
    LowLongs:
    move.l a2,d0
    bsr MultiplyLongs
    tst.l d5 ; Of the lowest long, only if it isn't 0 matters.
    sne d7
    move.l d4,d5
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l [a7],d1
    move.l a1,d0
    bsr MultiplyLongs
    MiddleLongs:
    move.l a3,d1
    move.l a2,d0
    bsr MultiplyLongs
    tst.w d5
    sne d0
    or.b d0,d7
    swap d5
    or.w d5,d7
    move.l d4,d5
    move.l a0,d4
    HighLongs:
    move.l a3,d1
    move.l a1,d0
    bsr MultiplyLongs
    movem.l [a7]+,d0/d6/a0
    bra.w FinishDigits::NotZero
.endproc

;; Multiplies two longs, and adds the product to 96 bits.
;; In: d0 = a long, d1 = the other; a0, d4-d5 = what to add to
;; Out: a0, d4-d5 = the sum, d0-d3, d6 = changed
;; Keeps: d7, a1-a6
.proc MultiplyLongs
    move.w d1,d2
    move.w d1,d3
    mulu d0,d2
    move.w d0,d6
    swap d0
    swap d1
    mulu d1,d6
    mulu d0,d3
    mulu d0,d1
    swap d2
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.w d2,d0
    add.l d0,d3
    add.l d6,d3
    move.w d3,d2
    swap d2
    clr.w d3
    addx.w d3,d3
    swap d3
    add.l d3,d1
    add.l d2,d5
    addx.l d1,d4
    bcc Done
    addq.w #1,a0
    Done:
    rts
.endproc

;; Divides the destination by the source.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc DivideNumbers
    rol.b #2,d6 ; The result has a minus if the signs differ.
    moveq #FloatNan::DIVIDE,d0
    move.w [Kinds,pc,d3.w],d3
    jmp [DivideNumbers,pc,d3.w]

    ; In the order of <AddNumbers::Kinds>.
    Kinds:
    .if SE_ROM
    FloatRoutine DivideNumbers, BothNumbers
    FloatRoutine DivideNumbers, ByZero
    FloatRoutine DivideNumbers, ByInfinity
    .else
    FloatRoutine DivideNumbers, DivideNumbers::BothNumbers
    FloatRoutine DivideNumbers, DivideNumbers::ByZero
    FloatRoutine DivideNumbers, DivideNumbers::ByInfinity
    .endif
    FloatRoutine DivideNumbers, ReturnDestination::SignIsRight
    FloatRoutine DivideNumbers, ReturnInvalid
    FloatRoutine DivideNumbers, ReturnDestination::SignIsRight
    FloatRoutine DivideNumbers, ReturnDestination::SignIsRight
    FloatRoutine DivideNumbers, ReturnDestination::SignIsRight
    FloatRoutine DivideNumbers, ReturnInvalid
    ByZero:
    bset #RAISED_BIT + FloatFlag::DIVISION_BY_ZERO,d6
    movea.w #NO_EXPONENT,a4
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    rts
    ByInfinity:
    suba.l a4,a4
    move.l a4,d4
    move.l d4,d5
    rts
    BothNumbers:
    exg a3,a4
    suba.l a3,a4
    adda.w #EXPONENT_BIAS,a4
    moveq #65,d0 ; One bit more than the form has, or 33 for a single number.
    tst.l d6
    bpl Compare
    moveq #33,d0
    Compare:
    cmp.l a1,d4
    bne Compared
    cmp.l a2,d5

    ; When the destination's digits are lower, the first bit is a 0, so it takes one more.
    Compared:
    bls Work
    addq.w #1,d0
    subq.l #1,a4
    Work:
    move.l a1,d1
    move.l a2,d2
    move.l d4,d3
    movea.l d5,a2
    bsr DivideDigits
    tst.l d6
    bpl AddFirstBit
    move.l d5,d4
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif

    ; The quotient's first bit went out at the left. It comes back from the extend flag.
    AddFirstBit:
    move #$10,ccr
    roxr.l #1,d4
    roxr.l #1,d5
    roxr.w #1,d7
    or.l d2,d1
    sne d7
    bra.w FitNumber
.endproc

;; Divides digits bit by bit.
;; In: d0 = how many bits, a word, d1-d2 = what to divide, d3, a2 = the divisor, both with the high long first
;; Out: d4-d5 = the last 64 bits of the quotient, d1-d2 = what is left, d0 = 0, a word
;; Keeps: d3, d6-d7, a0-a6
.proc DivideDigits
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    bra FirstBit
    NextBit:
    add.l d5,d5
    addx.l d4,d4
    add.l d2,d2
    addx.l d1,d1
    bcs Take
    FirstBit:
    cmp.l d3,d1
    bne Compared
    cmp.l a2,d2
    Compared:
    bcs CheckEnd
    Take:
    addq.b #1,d5
    sub.l a2,d2
    subx.l d3,d1
    CheckEnd:
    subq.w #1,d0
    bne NextBit
    rts
.endproc

;; Divides the destination by the source, takes the nearest whole number as the quotient, and gives what is left as the
;; result. That can be below 0.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it; 6(a7) = the low word of the caller's D0
;; Out: d4-d6, a4 = the result; 6(a7) = the quotient's low seven bits, with its sign
.proc TakeRemainder
    clr.w [6,a7]
    add.b d6,d6 ; The result has the destination's sign, and the next bit says if the signs differ.
    moveq #FloatNan::REMAINDER,d0
    andi.l #(1 << DOUBLE_RESULT_BIT) - 1,d6
    move.w [Kinds,pc,d3.w],d3
    jmp [TakeRemainder,pc,d3.w]

    ; In the order of <AddNumbers::Kinds>.
    Kinds:
    .if SE_ROM
    FloatRoutine TakeRemainder, BothNumbers
    .else
    FloatRoutine TakeRemainder, TakeRemainder::BothNumbers
    .endif
    FloatRoutine TakeRemainder, ReturnInvalid
    .if SE_ROM
    FloatRoutine TakeRemainder, ByInfinity
    .else
    FloatRoutine TakeRemainder, TakeRemainder::ByInfinity
    .endif
    FloatRoutine TakeRemainder, ReturnDestination::SignIsRight
    FloatRoutine TakeRemainder, ReturnInvalid
    FloatRoutine TakeRemainder, ReturnDestination::SignIsRight
    FloatRoutine TakeRemainder, ReturnInvalid
    FloatRoutine TakeRemainder, ReturnInvalid
    FloatRoutine TakeRemainder, ReturnInvalid
    BothNumbers:
    move.l a3,d0
    addq.l #2,d0
    sub.l a4,d0
    bgt Work

    ; Nothing is taken off a number that is below half the source.
    ByInfinity:
    move.l a1,d4
    move.l a2,d5
    movea.l a3,a4
    bra Finish

    ; One bit more than the quotient has: its last bit says if what is left is half the source or more.
    Work:
    subq.l #1,a4
    move.l a1,d1
    move.l a2,d2
    move.l d4,d3
    movea.l d5,a2
    bsr DivideDigits
    btst #0,d5
    beq QuotientRounded
    tst.l d1
    bne RoundUp
    tst.l d2
    bne RoundUp
    btst #1,d5
    beq TakeAway
    RoundUp:
    bchg #SIGN_BIT,d6
    addq.w #2,d5
    TakeAway:
    exg d2,a2
    exg d1,d3
    sub.l a2,d2
    subx.l d3,d1
    QuotientRounded:
    lsr.b #1,d5
    btst #SIGNS_DIFFER_BIT + 1,d6
    beq WriteQuotient
    neg.b d5
    WriteQuotient:
    ext.w d5
    move.w d5,[6,a7]
    move.l d1,d4
    move.l d2,d5
    Finish:
    bra.w FinishDigits
.endproc

;; Compares the destination with the source.
;; In: d3-d7, a0-a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d7 = in the high word, one of <FloatOrder>; d6 = with <FloatFlag::INVALID> as <CompareNumbers::Answer> says
.proc CompareNumbers
    move.w [Kinds,pc,d3.w],d3
    jsr [CompareNumbers,pc,d3.w]

    ; Without an order, <FloatOperation::COMPARE_ORDERED> raises a flag.
    Answer:
    cmpi.w #FloatOrder::UNORDERED,d0
    bne SetOrder
    btst #NEEDS_ORDER_BIT,d6
    beq SetOrder
    bset #RAISED_BIT + FloatFlag::INVALID,d6
    SetOrder:
    move.w d0,d7
    swap d7
    rts

    ; In the order of <AddNumbers::Kinds>.
    Kinds:
    .if SE_ROM
    FloatRoutine CompareNumbers, BothNumbers
    FloatRoutine CompareNumbers, ByDestination
    FloatRoutine CompareNumbers, BySource
    FloatRoutine CompareNumbers, BySource
    FloatRoutine CompareNumbers, Equal
    FloatRoutine CompareNumbers, BySource
    FloatRoutine CompareNumbers, ByDestination
    FloatRoutine CompareNumbers, ByDestination
    FloatRoutine CompareNumbers, BothInfinite
    .else
    FloatRoutine CompareNumbers, CompareNumbers::BothNumbers
    FloatRoutine CompareNumbers, CompareNumbers::ByDestination
    FloatRoutine CompareNumbers, CompareNumbers::BySource
    FloatRoutine CompareNumbers, CompareNumbers::BySource
    FloatRoutine CompareNumbers, CompareNumbers::Equal
    FloatRoutine CompareNumbers, CompareNumbers::BySource
    FloatRoutine CompareNumbers, CompareNumbers::ByDestination
    FloatRoutine CompareNumbers, CompareNumbers::ByDestination
    FloatRoutine CompareNumbers, CompareNumbers::BothInfinite
    .endif

    ; The destination's sign decides.
    ByDestination:
    add.b d6,d6
    not.b d6

    ; The source's sign decides: the destination is greater if that has a minus.
    BySource:
    moveq #FloatOrder::GREATER,d0
    tst.b d6
    bmi SignDecided
    moveq #FloatOrder::LESS,d0
    SignDecided:
    rts
    BothInfinite:
    btst #SIGNS_DIFFER_BIT,d6
    bne BySource
    Equal:
    moveq #FloatOrder::EQUAL,d0
    rts
    BothNumbers:
    btst #SIGNS_DIFFER_BIT,d6
    bne BySource
    cmpa.l a4,a3
    bgt DestinationLarger
    blt SourceLarger
    cmpa.l d4,a1
    bhi DestinationLarger
    bcs SourceLarger
    cmpa.l d5,a2
    beq Equal
    bcs SourceLarger
    DestinationLarger:
    not.b d6
    SourceLarger:
    moveq #FloatOrder::LESS,d0
    tst.b d6
    bpl Decided
    moveq #FloatOrder::GREATER,d0
    Decided:
    rts
.endproc

;; Gives the source as the result, rounded to the form of the result.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc ConvertToExtended
    tst.w d3
    beq.w FitNumber
    rts
.endproc

;; Rounds a number to a whole one, as the state says.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc RoundToWhole
    tst.w d3
    beq IsNumber
    rts
    IsNumber:
    bsr AlignWhole
    movea.w [a0],a2
    bra DropFraction::RoundAndNormalize
.endproc

;; Drops what a number has after its point.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc DropFraction
    tst.w d3
    beq IsNumber
    rts
    IsNumber:
    bsr AlignWhole
    movea.w [a0],a2

    ; Rounds toward 0, just for this.
    bset #DOWNWARD_BIT,[a0]
    bset #UPWARD_BIT,[a0]
    RoundAndNormalize:
    bsr.w FitNumber
    move.w a2,[a0] ; The state as it was. <FloatState::ROUNDED_AWAY> isn't left from this either.
    tst.l d4
    bmi Done
    bne NextBit
    tst.l d5
    bne NextBit
    suba.l a4,a4
    bra Done
    NextBit:
    subq.l #1,a4
    add.l d5,d5
    addx.l d4,d4
    bpl NextBit
    Done:
    rts
.endproc

;; Shifts a number right so that its last whole digit is the last digit of the result's form.
;; In: d4-d6, d7, a4 = the number
;; Out: d4-d5, d7, a4 = shifted; d0-d1 = changed; zero, negative, overflow = as for "more than 0" if there was something
;;   to shift
;; Keeps: d2-d3, d6, a0-a3, a5-a6
.proc AlignWhole
    tst.l d6
    bmi Single
    btst #DOUBLE_RESULT_BIT,d6
    beq ToLastBit
    moveq #DOUBLE_DIGITS,d0
    bra.w ToDigit
    Single:
    moveq #SINGLE_DIGITS,d0
    bra.w ToDigit
    ToLastBit:
    moveq #EXTENDED_DIGITS,d0
    ToDigit:
    addi.w #EXPONENT_BIAS,d0
    move.w d0,d1
    sub.l a4,d0
    bgt TooLow
    rts
    TooLow:
    movea.w d1,a4
    bsr.w ShiftDigits
    move #0,ccr
    rts
.endproc

;; Gives the source as the result in a <FloatFormat>. A number that doesn't fit a whole number becomes the lowest one,
;; and raises <FloatFlag::INVALID>.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc ConvertFromExtended
    btst #WHOLE_RESULT_BIT,d6
    beq ConvertToExtended
    cmpi.w #2,d3
    bne NotZero
    rts
    NotZero:
    cmpi.w #4,d3
    bne IsNumber
    moveq #-1,d4
    bra CheckRange
    IsNumber:
    bsr AlignWhole::ToLastBit
    ble CheckRange
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    moveq #1,d2
    btst #0,d5
    bsr.w RoundDigits

    ; The lowest number of the format, without a sign: only one with a minus can be that.
    CheckRange:
    moveq #1,d1
    ror.l #1,d1
    btst #LONG_RESULT_BIT,d6
    bne CompareLow
    btst #LONG_LONG_RESULT_BIT,d6
    bne CheckLongLong
    swap d1
    CompareLow:
    tst.l d4
    bne TooLarge
    cmp.l d1,d5
    bhi TooLarge
    bcs Fits
    tst.b d6
    bpl TooLarge
    Fits:
    tst.b d6
    bpl Done
    neg.l d5
    negx.l d4
    Done:
    rts
    TooLarge:
    move.l d1,d5
    Invalid:
    bset #RAISED_BIT + FloatFlag::INVALID,d6
    bclr #RAISED_BIT + FloatFlag::INEXACT,d6
    rts
    CheckLongLong:
    tst.l d4
    bpl Fits
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif
    move.l d1,d4
    bra Invalid
.endproc

;; Gives the square root of a number. That of 0 with a minus is the same.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc TakeSquareRoot
    cmpi.w #2,d3
    bne NotZero
    rts
    NotZero:
    moveq #FloatNan::ROOT,d0
    tst.b d6
    bmi.w ReturnInvalid
    cmpi.w #4,d3
    bne IsNumber
    rts

    ; Half the exponent. An odd one leaves a bit to the digits.
    IsNumber:
    move.w a4,d0
    asr.w #1,d0
    move sr,d1
    bcc ExponentHalved
    addq.w #1,d0
    ExponentHalved:
    addi.w #EXPONENT_BIAS >> 1,d0
    movea.w d0,a4
    movea.l d6,a1 ; Two registers more.
    movea.l d7,a2
    move.l d5,d7
    move.l d4,d6
    .if SE_ROM
    moveq #0,d3
    .else
    clr.l d3
    .endif
    move.l d3,d2
    add.l d7,d7
    addx.l d6,d6
    addx.w d3,d3
    move d1,ccr
    bcs Work
    add.l d7,d7
    addx.l d6,d6
    addx.w d3,d3

    ; Two bits of the number give one of the root. D0, D4 and D5 are what is tried: twice the root and 1. D1 to D3 are
    ; what is left.
    Work:
    move.l d2,d0
    move.l d2,d4
    moveq #3,d5
    subq.w #1,d3
    moveq #65,d1
    movea.w d1,a3
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    NextBit:
    add.l d7,d7
    addx.l d6,d6
    addx.l d3,d3
    addx.l d2,d2
    addx.w d1,d1
    add.l d7,d7
    addx.l d6,d6
    addx.l d3,d3
    addx.l d2,d2
    addx.w d1,d1
    add.l d5,d5
    addx.l d4,d4
    addx.w d0,d0
    subq.w #1,d5
    sub.l d5,d3
    subx.l d4,d2
    subx.w d0,d1
    bcc Fits
    add.l d5,d3
    addx.l d4,d2
    addx.w d0,d1
    bra CheckEnd
    Fits:
    addq.w #2,d5
    CheckEnd:
    exg d0,a3
    subq.w #1,d0
    exg d0,a3
    bne NextBit
    move.l a1,d6
    move.l a2,d7
    or.l d2,d1
    or.l d3,d1
    bne Finish
    subq.w #1,d5

    ; Halves the root three times, and leaves the bits after its last digit in D7.
    Finish:
    moveq #3,d1
    ShiftRoot:
    lsr.w #1,d0
    roxr.l #1,d4
    roxr.l #1,d5
    roxr.w #1,d7
    subq.w #1,d1
    bne ShiftRoot
    bra.w FitNumber
.endproc

;; Gives a number's exponent, a whole number. That of 0 is negative infinity, with <FloatFlag::DIVISION_BY_ZERO>, and
;; that of infinity is infinity.
;; In: d3-d7, a0, a4 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc TakeExponent
    clr.b d6
    cmpi.w #2,d3
    bne NotZero
    ori.w #1 << (RAISED_BIT + FloatFlag::DIVISION_BY_ZERO) | MINUS,d6
    movea.w #NO_EXPONENT,a4
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    rts
    NotZero:
    cmpi.w #4,d3
    bne IsNumber
    rts
    IsNumber:
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif
    suba.w #EXPONENT_BIAS,a4
    move.l a4,d4
    bpl Positive
    ori.b #MINUS,d6
    neg.l d4
    Positive:
    movea.w #EXPONENT_BIAS + 31,a4
    bra.w FinishDigits
.endproc

;; Multiplies the destination by 2 to the power of a word, which is the source.
;; In: d3-d7, a0, a4, a6 = the operation, as <CallFloat> leaves it
;; Out: d4-d6, a4 = the result
.proc ScaleNumber
    tst.w d3
    beq IsNumber
    rts
    IsNumber:
    movea.l [FloatCall::SOURCE,a6],a3
    adda.w [a3],a4
    bra.w FitNumber
.endproc

;; Writes the source's <NumberClass> at the destination, a word, negative for a minus.
;; In: d3, d6, a6 = the operation, as <CallFloat> leaves it
;; Out: d0, a3 = changed
.proc ClassifyNumber
    moveq #NumberClass::NORMAL,d0
    tst.l d3
    bmi OneMore
    beq Answer
    subq.w #NumberClass::NORMAL - NumberClass::INFINITE,d0
    cmpi.w #4,d3
    beq Answer
    OneMore:
    addq.w #1,d0

    ; Writes the class in D0.
    Answer:
    tst.b d6
    beq Write
    neg.w d0
    Write:
    movea.l [FloatCall::DESTINATION,a6],a3
    move.w d0,[a3]
    rts
.endproc

;; Does the operations of <CallFloat> with an odd number, which don't work out a result.
;; In: d6 = the <FloatOperation> less 1 and a <FloatFormat>, a word; d7 = the <FloatOperation> less 1, a word, a0 = the
;;   address of <FloatingState>, a6 = the frame of <FloatCall>
.proc OtherOperations
    movem.l [FloatCall::DESTINATION,a6],a1-a2 ; The destination and the source, if there is one.
    move.w [Routines,pc,d7.w],d7
    jmp [OtherOperations,pc,d7.w]
    Routines:
    .if SE_ROM
    FloatRoutine OtherOperations, SetState
    FloatRoutine OtherOperations, GetState
    FloatRoutine OtherOperations, SetHalt
    FloatRoutine OtherOperations, GetHalt
    .else
    FloatRoutine OtherOperations, OtherOperations::SetState
    FloatRoutine OtherOperations, OtherOperations::GetState
    FloatRoutine OtherOperations, OtherOperations::SetHalt
    FloatRoutine OtherOperations, OtherOperations::GetHalt
    .endif
    FloatRoutine OtherOperations, ConvertFromDecimal
    FloatRoutine OtherOperations, ConvertToDecimal
    .if SE_ROM
    FloatRoutine OtherOperations, Negate
    FloatRoutine OtherOperations, Absolute
    FloatRoutine OtherOperations, CopySign
    .else
    FloatRoutine OtherOperations, OtherOperations::Negate
    FloatRoutine OtherOperations, OtherOperations::Absolute
    FloatRoutine OtherOperations, OtherOperations::CopySign
    .endif
    FloatRoutine OtherOperations, TakeNextNumber
    FloatRoutine OtherOperations, RaiseGivenFlag
    .if SE_ROM
    FloatRoutine OtherOperations, Enter
    .else
    FloatRoutine OtherOperations, OtherOperations::Enter
    .endif
    FloatRoutine OtherOperations, LeaveProcedure
    .if SE_ROM
    FloatRoutine OtherOperations, TestFlag
    .else
    FloatRoutine OtherOperations, OtherOperations::TestFlag
    .endif
    SetState:
    move.w [a1],[a0]
    bra Done
    Enter:
    move.w [a0],[a1]
    clr.w [a0]
    bra Done
    GetState:
    move.w [a0],[a1]
    bra Done
    SetHalt:
    move.l [a1],[FloatArea::HALT_ROUTINE,a0]
    bra Done
    GetHalt:
    move.l [FloatArea::HALT_ROUTINE,a0],[a1]
    bra Done
    Negate:
    bchg #7,[a1]
    bra Done
    Absolute:
    bclr #7,[a1]
    Done:
    bra.w EndOperation::OneAddress
    TestFlag:
    move.w [a1],d0
    btst d0,[a0]
    sne d0
    neg.b d0
    move.b d0,[a1]
    bra Done
    CopySign:
    btst #7,[a1]
    beq Positive
    bset #7,[a2]
    bra CopyDone
    Positive:
    bclr #7,[a2]
    CopyDone:
    bra.w EndOperation::TwoAddresses
.endproc

;; Replaces the source by the next number of its form, on the way to the destination. If that is infinity or not normal,
;; it raises flags.
;; In: a1 = the destination, a2 = the source, d6 = the <FloatOperation> less 1 and the <FloatFormat>, a0 = the address
;;   of <FloatingState>, a6 = the frame of <FloatCall>
.proc TakeNextNumber
    suba.w #NEXT_NUMBER_BYTES,a7
    movea.l a7,a4
    move.w d6,d5
    andi.w #FORMAT_MASK,d5
    addq.w #1,d6 ; There are two addresses.
    swap d6
    clr.w d6
    move.l a2,-[a7]
    pea [NextNumberWork::NUMBER,a4]
    moveq #FloatOperation::TO_EXTENDED,d0
    or.w d5,d0
    move.w d0,-[a7]
    bsr.w CallFloat
    clr.l [a4]
    clr.l [4,a4]
    clr.w [8,a4]

    ; Finds if the number is 0.
    pea [a4]
    pea [NextNumberWork::NUMBER,a4]
    move.w #FloatOperation::COMPARE,-[a7]
    bsr.w CallFloat
    sne d4
    move.l a1,-[a7] ; The number to go to.
    pea [a4]
    move.w d0,-[a7]
    bsr.w CallFloat
    pea [a4]
    pea [NextNumberWork::NUMBER,a4]
    move.w #FloatOperation::COMPARE,-[a7]
    bsr.w CallFloat
    bvc Ordered

    ; There is no order: multiplying gives the one that is not a number.
    pea [a4]
    pea [NextNumberWork::NUMBER,a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    bsr.w CallFloat
    pea [NextNumberWork::NUMBER,a4]
    move.l a2,-[a7]
    moveq #FloatOperation::FROM_EXTENDED,d0
    or.w d5,d0
    move.w d0,-[a7]
    bsr.w CallFloat
    bra.w Done
    Ordered:
    beq Done
    bcc GoDown
    btst #7,[a2]
    beq MoreDigits
    bra LessDigits
    GoDown:
    btst #7,[a2]
    beq LessDigits

    ; Away from 0: 1 more in the last digit.
    MoreDigits:
    btst #12,d5
    beq MoreNotSingle
    addq.l #1,[a2]
    bra CheckResult
    MoreNotSingle:
    btst #11,d5
    beq MoreOfExtended
    addq.l #1,[4,a2]
    bcc MoreDone
    addq.l #1,[a2]
    MoreDone:
    bra CheckResult
    MoreOfExtended:
    addq.l #1,[Extended::FRACTION_LOW,a2]
    bcc CheckResult
    addq.l #1,[Extended::FRACTION,a2]
    bcc CheckResult
    roxr [Extended::FRACTION,a2]
    addq.w #1,[a2]
    cmpi.w #NO_EXPONENT,[a2]
    beq IsInfinity
    cmpi.w #$8000 | NO_EXPONENT,[a2]
    bne CheckResult
    IsInfinity:
    bclr #7,[Extended::FRACTION,a2]

    ; Raises flags for infinity, and for one that isn't normal.
    CheckResult:
    move.l a2,-[a7]
    pea [NextNumberWork::CLASS,a4]
    moveq #FloatOperation::CLASSIFY,d0
    or.w d5,d0
    move.w d0,-[a7]
    bsr.w CallFloat
    move.w [NextNumberWork::CLASS,a4],d1
    bpl ClassFound
    neg.w d1
    ClassFound:
    cmpi.w #NumberClass::INFINITE,d1
    bne NotInfinite
    ori.w #1 << (RAISED_BIT + FloatFlag::OVERFLOW) | 1 << (RAISED_BIT + FloatFlag::INEXACT),d6
    bra Done
    NotInfinite:
    cmpi.w #NumberClass::NORMAL,d1
    beq Done
    ori.w #1 << (RAISED_BIT + FloatFlag::UNDERFLOW) | 1 << (RAISED_BIT + FloatFlag::INEXACT),d6
    Done:
    adda.w #NEXT_NUMBER_BYTES,a7
    bra.w EndOperation::RaiseFlags

    ; Toward 0: 1 less in the last digit. From 0 it goes to the smallest number with the other sign.
    LessDigits:
    btst #12,d5
    beq LessNotSingle
    tst.b d4
    bne LessOfSingle
    bchg #7,[a2]
    addq.l #1,[a2]
    bra CheckResult
    LessOfSingle:
    subq.l #1,[a2]
    bra CheckResult
    LessNotSingle:
    btst #11,d5
    beq LessOfExtended
    tst.b d4
    bne LessOfDouble
    bchg #7,[a2]
    addq.w #1,[6,a2]
    bra CheckResult
    LessOfDouble:
    subq.l #1,[4,a2]
    bcc LessDone
    subq.l #1,[a2]
    LessDone:
    bra CheckResult
    LessOfExtended:
    tst.b d4
    bne LessNotZero
    bchg #7,[a2]
    addq.w #1,[Extended::FRACTION_LOW + 2,a2]
    bra CheckResult
    LessNotZero:
    subq.l #1,[Extended::FRACTION_LOW,a2]
    bcc ToCheck
    subq.l #1,[Extended::FRACTION,a2]
    bmi FirstBitSet

    ; The first bit became 0: it is put back with a lower exponent, unless that is the lowest.
    tst.w [a2]
    beq ToCheck
    cmpi.w #$8000,[a2]
    beq ToCheck
    addi.w #$8000,[Extended::FRACTION,a2]
    bra LowerExponent
    FirstBitSet:
    bcc ToCheck
    LowerExponent:
    subq.w #1,[a2]
    ToCheck:
    bra.w CheckResult
.endproc

;; Raises the <FloatFlag> whose number is at the destination, a word.
;; In: a1 = the destination, d6 = the operation, a0 = the address of <FloatingState>, a6 = the frame of <FloatCall>
.proc RaiseGivenFlag
    swap d6
    clr.w d6
    move.w [a1],d0
    addq.w #RAISED_BIT,d0
    bset d0,d6
    bra LeaveProcedure::Raise
.endproc

;; Sets <FloatState> from the word at the destination, and raises the flags that were raised before.
;; In: a1 = the destination, d6 = the operation, a0 = the address of <FloatingState>, a6 = the frame of <FloatCall>
.proc LeaveProcedure
    swap d6
    move.w #$1F00,d6
    and.w [a0],d6
    move.w [a1],[a0]
    Raise:
    bra.w EndOperation::RaiseFlags
.endproc

;; Converts the <Decimal> at the source to the destination's form.
;; In: a2 = the <Decimal>, d6 = the <FloatFormat>, a0 = the address of <FloatingState>, a6 = the frame of <FloatCall>
.proc ConvertFromDecimal
    suba.w #FROM_DECIMAL_BYTES,a7
    movea.l a7,a3 ; The numbers of <DecimalWork>.
    lea [Decimal::DIGITS,a2],a4
    move.w [Decimal::EXPONENT,a2],d3
    swap d6
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    move.l d4,d5
    move.l d4,d7
    moveq #MOST_DIGITS,d2
    move.b [a4]+,d6
    beq IsZero
    move.b [a4],d0
    cmpi.b #INFINITY_LETTER,d0
    beq NoExponent
    cmpi.b #NOT_A_NUMBER_LETTER,d0
    bne NotLetter

    ; Not a number: up to 16 hexadecimal digits. With fewer than four, they are the last of the first four.
    move.b [-1,a4],d2
    addq.l #1,a4
    subq.b #1,d2
    moveq #8,d0
    cmpi.b #4,d2
    bge CodeStart
    subq.b #4,d0
    add.b d2,d0
    CodeStart:
    bsr CodeDigits
    move.l d5,d4
    .if SE_ROM
    moveq #0,d5
    .else
    clr.l d5
    .endif
    moveq #8,d0
    bsr CodeDigits
    bra CodeRead

    ; Reads D0 hexadecimal digits to D5, of the D2 that there are.
    CodeDigits:
    rol.l #4,d5
    subq.b #1,d2
    bmi CodeCheckEnd
    move.b [a4]+,d1
    cmpi.b #'9',d1
    ble CodeDigit
    addi.b #9,d1
    CodeDigit:
    andi.b #$F,d1
    or.b d1,d5
    CodeCheckEnd:
    subq.w #1,d0
    bne CodeDigits
    rts
    CodeRead:
    andi.l #(1 << 31) - 1,d4
    bne NoExponent
    moveq #FloatNan::NO_CODE,d4
    swap d4
    bset #QUIET_BIT,d4
    NoExponent:
    move.w #NO_EXPONENT,d0
    bra AddSign
    NotLetter:
    cmpi.b #'0',d0
    bne NextDigit
    IsZero:
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    AddSign:
    tst.b [a2]
    beq SignDone
    bset #15,d0
    SignDone:
    bsr.w StoreExtended
    bra.w Convert

    ; Ten times D4 and D5.
    TimesTen:
    add.l d5,d5
    addx.l d4,d4
    move.l d5,d1
    move.l d4,d0
    add.l d5,d5
    addx.l d4,d4
    add.l d5,d5
    addx.l d4,d4
    add.l d1,d5
    addx.l d0,d4
    rts
    NextDigit:
    bsr TimesTen
    moveq #$F,d0
    and.b [a4]+,d0
    add.l d0,d5
    clr.w d0
    addx.l d0,d4
    subq.b #1,d6
    beq CheckRoom
    subq.b #1,d2
    bne NextDigit
    move.b #$F,d7 ; The 20th only says if there were more.
    and.b [a4],d7
    bra Scale

    ; With room for more digits, takes a high exponent down to one whose power of ten is exact.
    LowerExponent:
    cmpi.w #EXACT_TEN,d3
    ble Scale
    bsr TimesTen
    subq.w #1,d3
    CheckRoom:
    subq.w #1,d2
    bne LowerExponent
    Scale:
    move.w #EXPONENT_BIAS + EXTENDED_DIGITS,d0
    tst.b [a2]
    beq Store
    bset #15,d0
    Store:
    bsr StoreExtended
    bsr ScaleByTens
    Convert:
    swap d6
    andi.w #FORMAT_MASK,d6
    ori.w #FloatOperation::FROM_EXTENDED,d6
    pea [a3]
    move.l [FloatCall::DESTINATION,a6],-[a7]
    move.w d6,-[a7]
    bsr.w CallFloat
    adda.w #FROM_DECIMAL_BYTES,a7
    bra.w EndOperation::TwoAddresses
.endproc

;; Writes an <Extended>.
;; In: a3 = where to, d0 = the exponent and the sign, a word, d4-d5 = the digits
;; Keeps: d0-d7, a0-a6
.proc StoreExtended
    move.w d0,[a3]+
    move.l d4,[a3]+
    move.l d5,[a3]
    subq.l #Extended::FRACTION_LOW,a3
    rts
.endproc

;; Multiplies a number by a power of ten, so that rounding it later gives the right number. The power is rounded the way
;; that makes the result fall on the right side, and what is lost leaves a mark in the last digit.
;; In: a3 = the number's address, with the power of ten's place after it, as in <DecimalWork>; d3 = the power, a word,
;;   d7 = 0 if the number has no digits more, a byte, a0 = the address of <FloatingState>
;; Out: d0-d2, d6-d7, a1-a2 = changed; the flags = as they were, and those that the multiplication or division raised,
;;   with <FloatFlag::INEXACT> if digits were lost
;; Keeps: d3-d5, a0, a3-a6
.proc ScaleByTens
    move.b [a0],d6
    move.b d6,-[a7]
    andi.b #ROUND_MASK,d6
    beq Nearest
    moveq #DOWNWARD,d1
    tst.b [a3]
    bpl Positive
    cmpi.b #DOWNWARD,d6
    beq OtherWay
    bra CheckDivision
    Nearest:
    move.b d6,[a0]
    bra Work
    Positive:
    cmpi.b #UPWARD,d6
    bne CheckDivision
    OtherWay:
    eori.b #ROUND_MASK,d1
    CheckDivision:
    tst.w d3
    bpl SetWay
    eori.b #ROUND_MASK,d1
    SetWay:
    move.b d1,[a0]
    Work:
    lea [DecimalWork::TENS,a3],a1
    bsr.w GetPowerOfTen
    ori.b #ROUND_MASK,[a0] ; Rounds toward 0.
    pea [DecimalWork::TENS,a3]
    pea [a3]
    moveq #FloatOperation::MULTIPLY,d0
    tst.w d3
    bpl Scale
    moveq #FloatOperation::DIVIDE,d0
    Scale:
    move.w d0,-[a7]
    bsr.w CallFloat
    btst #FloatFlag::INEXACT,[a0]
    sne d0
    tst.b d7
    sne d7
    or.b d7,d0
    move.b [a0],d1
    andi.b #$1F,d1
    or.b [a7]+,d1 ; The way to round and the flags from before.
    move.b d1,[a0]
    neg.b d0
    beq Done
    bset #FloatFlag::INEXACT,[a0]
    tst.b d6
    beq MarkLast
    cmpi.b #ROUND_MASK,d6
    beq Done

    ; Adds a very small number, for the caller's way to round.
    move.l #1,-[a7]
    clr.l -[a7]
    move.w [a3],-[a7]
    subq.w #1,[a7]
    bcs LowestExponent
    bvc AddSmall
    LowestExponent:
    addq.w #1,[a7]
    AddSmall:
    pea [a7]
    pea [a3]
    clr.w -[a7]
    bsr.w CallFloat
    adda.w #EXTENDED_BYTES,a7
    bra Done

    ; Sets the last bit, unless it is infinity.
    MarkLast:
    move.w [a3],d0
    addq.w #1,d0
    add.w d0,d0
    beq Done
    bset #0,[Extended::FRACTION_LOW + 3,a3]
    Done:
    rts
.endproc

;; The powers of ten that <GetPowerOfTen> uses for those that <SmallTens> doesn't have: each is a <TenEntry>.
TensTable:
    TenPower 14, 0, $402D, $B5E620F4, $80000000
    TenPower 27, 0, $4058, $CECB8F27, $F4200F3A
    TenPower 55, 1, $40B5, $D0CF4B50, $CFE20766
    TenPower 108, 1, $4165, $DA01EE64, $1A708DEA
    TenPower 206, $FFFF, $42AB, $9F79A169, $BD203E41
    TenPower 412, 1, $4557, $C6B0A096, $A95202BE
    TenPower 824, 1, $4AB0, $9A35B246, $41D05953
    TenPower 1648, 1, $5561, $B9C94B7F, $A8D76515
    TenPower 3296, 1, $6AC4, $86D48D66, $26C27EEC

;; Works out a power of ten as a product of those in <TensTable> and one of <SmallTens>.
;; In: d3 = the power, whose sign doesn't count, a word, a0 = the address of <FloatingState>, a1 = where to put it
;; Out: d0-d1, a2 = changed; the state = with <FloatFlag::INEXACT> if it isn't exact
;; Keeps: d2-d7, a0-a1, a3-a6
.proc GetPowerOfTen
    moveq #TENS_COUNT,d1
    move.w d3,d0
    bpl SignTaken
    neg.w d0
    SignTaken:
    cmpi.w #FIRST_LARGE_TEN,d0
    bcs Small
    cmpi.w #HIGHEST_TEN,d0
    bcs Large
    move.w #HIGHEST_TEN,d0
    Large:
    lea [TensTable + 8 * 14,pc],a2
    NextEntry:
    cmp.w [a2],d0
    bcs Lower
    sub.w [a2]+,d0

    ; A number that was rounded the other way than the state says gets its last digit changed.
    tst.w [a2]
    beq AsItIs
    bset #FloatFlag::INEXACT,[a0]
    btst #DOWNWARD_BIT,[a0]
    beq CheckUpward
    tst.w [a2]
    ble AsItIs
    bra ChangeLast
    CheckUpward:
    btst #UPWARD_BIT,[a0]
    beq AsItIs
    tst.w [a2]
    bge AsItIs
    ChangeLast:
    move.l a2,-[a7]
    move.w [TenEntry::NUMBER - TenEntry::ROUNDED + Extended::FRACTION_LOW + 2,a2],-[a7]
    tst.w [a2]+
    bpl TooHigh
    addq.w #1,[a7]
    bra PushRest
    TooHigh:
    subq.w #1,[a7]
    PushRest:
    move.l [4,a2],-[a7]
    move.l [a2],-[a7]
    movea.l a7,a2
    bsr Take
    addq.l #8,a7
    addq.l #2,a7
    movea.l [a7]+,a2
    addq.l #2,a2
    bra ToEntry
    AsItIs:
    addq.l #TenEntry::NUMBER - TenEntry::ROUNDED,a2
    bsr Take
    ToEntry:
    subq.l #TenEntry::NUMBER,a2
    Lower:
    suba.w #14,a2
    subq.w #1,d1
    bne NextEntry
    Small:
    mulu #EXTENDED_BYTES,d0
    lea [SmallTens,pc,d0.w],a2

    ; Multiplies the result by the number at A2. The first one is the result. Bit 31 of D1 says that there was one.
    Take:
    tst.l d1
    bpl First
    pea [a2]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    bsr.w CallFloat
    rts
    First:
    move.w [a2]+,[a1]+
    move.l [a2]+,[a1]+
    move.l [a2],[a1]
    subq.l #6,a1
    subq.l #6,a2
    bset #31,d1
    rts
.endproc

;; The powers of ten from 0 to 14, which are exact.
SmallTens:
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $4002, $A0000000, $00000000 ; 10
    FloatNumber $4005, $C8000000, $00000000 ; 100
    FloatNumber $4008, $FA000000, $00000000 ; 1000
    FloatNumber $400C, $9C400000, $00000000 ; 10000
    FloatNumber $400F, $C3500000, $00000000 ; 100000
    FloatNumber $4012, $F4240000, $00000000 ; 1000000
    FloatNumber $4016, $98968000, $00000000 ; 10000000
    FloatNumber $4019, $BEBC2000, $00000000 ; 100000000
    FloatNumber $401C, $EE6B2800, $00000000 ; 1000000000
    FloatNumber $4020, $9502F900, $00000000 ; 10000000000
    FloatNumber $4023, $BA43B740, $00000000 ; 100000000000
    FloatNumber $4026, $E8D4A510, $00000000 ; 1000000000000
    FloatNumber $402A, $9184E72A, $00000000 ; 10000000000000
    FloatNumber $402D, $B5E620F4, $80000000 ; 100000000000000

;; Converts the source to a <Decimal>, at the destination.
;;
;; It scales the number by a power of ten so that the wanted digits are before the point, and rounds it to a whole
;; number. The power is a guess from the logarithm, and it starts again when there is a digit too many.
;; In: a1 = the <Decimal>, a2 = the source, d6 = the <FloatFormat>, a0 = the address of <FloatingState>, a6 = the frame
;;   of <FloatCall>
.proc ConvertToDecimal
    move.w d6,d0 ; The source's format.
    rol.w #6,d0
    .if SE_ROM
    moveq #0,d2
    .else
    clr.l d2
    .endif
    move.l d2,d3
    move.l d2,d6
    move.l d2,d7
    movea.l a2,a3
    bsr.w UnpackNumber
    move.w a4,d0
    movea.l [FloatCall::FORM,a6],a4
    suba.w #TO_DECIMAL_BYTES,a7
    movea.l a7,a3 ; The numbers of <DecimalWork>.
    rol.b #1,d6
    move.b d6,[a1]
    move.b #1,[Decimal::DIGITS,a1]
    tst.w d2
    beq IsNumber

    ; Not a number: the letter, and all its digits in hexadecimal.
    addq.l #Decimal::DIGITS,a1
    move.b #17,[a1]+
    move.b #NOT_A_NUMBER_LETTER,[a1]+
    bsr CodeDigits
    move.l d5,d4
    bsr CodeDigits
    suba.w #Decimal::DIGITS + 2 + 16,a1
    bra.w Done

    ; Writes D4 as eight hexadecimal digits.
    CodeDigits:
    moveq #8,d0
    NextCodeDigit:
    rol.l #4,d4
    moveq #$F,d1
    and.b d4,d1
    ori.b #'0',d1
    cmpi.b #'9',d1
    ble CodeDigit
    addq.b #7,d1
    CodeDigit:
    move.b d1,[a1]+
    subq.w #1,d0
    bne NextCodeDigit
    rts
    IsNumber:
    tst.w d3
    beq NotZero
    moveq #'0',d0
    cmpi.w #2,d3
    beq OneLetter
    moveq #INFINITY_LETTER,d0
    OneLetter:
    move.b d0,[Decimal::DIGITS + 1,a1]
    bra.w Done

    ; D1 becomes the logarithm to base 2, with 16 bits after the point: the exponent, and the digits after the first.
    NotZero:
    move.l d4,d1
    move.w d0,d1
    subi.w #EXPONENT_BIAS,d1
    swap d1
    add.w d1,d1
    tst.w d0
    bpl Store
    TakeExponentUp:
    lsr.l #1,d4
    roxr.l #1,d5
    addq.w #1,d0
    bmi TakeExponentUp
    Store:
    ror.w #1,d6
    or.w d6,d0
    bsr.w StoreExtended
    .if SE_ROM
    moveq #0,d4
    .else
    clr.l d4
    .endif
    tst.b [a4]
    bne TryDigits

    ; For a number of digits: the logarithm to base 10, and 1. That is how many digits the number has before its point.
    move.l #LOG_OF_2,d0
    tst.l d1
    bpl TakeLogarithm
    addq.w #1,d0
    TakeLogarithm:
    move.l d0,d4
    swap d4
    mulu d1,d4
    clr.w d4
    swap d4
    swap d1
    move.w d1,d5
    muls d0,d5
    swap d5
    ext.l d5
    add.l d5,d4
    swap d0
    muls d1,d0
    add.l d0,d4
    swap d4
    addq.w #1,d4
    TryDigits:
    bsr.w CountDigits
    sub.w d4,d3
    movea.l [FloatCall::DESTINATION,a6],a1
    move.w d3,[Decimal::EXPONENT,a1]
    neg.w [Decimal::EXPONENT,a1]
    move.w [a3],[DecimalWork::ORIGINAL,a3]
    move.l [Extended::FRACTION,a3],[DecimalWork::ORIGINAL + Extended::FRACTION,a3]
    move.l [Extended::FRACTION_LOW,a3],[DecimalWork::ORIGINAL + Extended::FRACTION_LOW,a3]
    bsr.w ScaleByTens
    pea [a3]
    move.w #FloatOperation::ROUND_TO_WHOLE,-[a7]
    bsr.w CallFloat

    ; Compares it with the first number that has a digit too many.
    lea [DecimalWork::TENS,a3],a1
    tst.b [a4]
    bne AfterPoint
    bsr CountDigits
    bra CheckTooMany
    AfterPoint:
    moveq #MOST_DIGITS,d3
    CheckTooMany:
    bsr.w GetPowerOfTen
    move.w [a3],d0
    bclr #15,d0
    cmp.w [a1],d0
    bne TooManyCompared
    move.l [Extended::FRACTION,a3],d0
    cmp.l [Extended::FRACTION,a1],d0
    bne TooManyCompared
    move.l [Extended::FRACTION_LOW,a3],d0
    cmp.l [Extended::FRACTION_LOW,a1],d0
    TooManyCompared:
    bcs CheckTooFew
    tst.b [a4]
    bne NoRoom

    ; Starts again with one digit more before the point.
    addq.w #1,d4
    move.w [DecimalWork::ORIGINAL,a3],[a3]
    move.l [DecimalWork::ORIGINAL + Extended::FRACTION,a3],[Extended::FRACTION,a3]
    move.l [DecimalWork::ORIGINAL + Extended::FRACTION_LOW,a3],[Extended::FRACTION_LOW,a3]
    bra TryDigits
    NoRoom:
    movea.l [FloatCall::DESTINATION,a6],a1
    move.b #NO_ROOM_LETTER,[Decimal::DIGITS + 1,a1]
    bra.w Done

    ; Gives D3 the wanted number of digits. For a number of digits in all, it is from 1 to <MOST_DIGITS>.
    CountDigits:
    move.w [DecimalForm::DIGITS,a4],d3
    tst.b [a4]
    bne Counted
    tst.w d3
    ble AtLeastOne
    cmpi.w #MOST_DIGITS,d3
    ble Counted
    moveq #MOST_DIGITS,d3
    bra Counted
    AtLeastOne:
    moveq #1,d3
    Counted:
    rts

    ; With a digit too few, it becomes the lowest number that has enough.
    CheckTooFew:
    tst.b [a4]
    bne HaveNumber
    bsr CountDigits
    subq.w #1,d3
    bsr.w GetPowerOfTen
    move.w [a3],d0
    bclr #15,d0
    cmp.w [a1],d0
    bne TooFewCompared
    move.l [Extended::FRACTION,a3],d0
    cmp.l [Extended::FRACTION,a1],d0
    bne TooFewCompared
    move.l [Extended::FRACTION_LOW,a3],d0
    cmp.l [Extended::FRACTION_LOW,a1],d0
    TooFewCompared:
    bcc HaveNumber
    move.w [a1],[a3]
    move.l [Extended::FRACTION,a1],[Extended::FRACTION,a3]
    move.l [Extended::FRACTION_LOW,a1],[Extended::FRACTION_LOW,a3]
    nop
    HaveNumber:
    movea.l [FloatCall::DESTINATION,a6],a1
    move.w [a3],d3
    move.l [Extended::FRACTION,a3],d1
    bne WriteDigits
    move.b #'0',[Decimal::DIGITS + 1,a1]
    bra.w Done

    ; Makes the digits a whole number of 64 bits.
    WriteDigits:
    move.l [Extended::FRACTION_LOW,a3],d2
    bclr #15,d3
    subi.w #EXPONENT_BIAS + EXTENDED_DIGITS,d3
    beq DivideDigitsOut
    ShiftWhole:
    lsr.l #1,d1
    roxr.l #1,d2
    addq.w #1,d3
    bmi ShiftWhole

    ; Divided by 10 to the 19th power, it is a fraction. Each time that is multiplied by ten, a digit comes out, to D0.
    DivideDigitsOut:
    move.l #TEN_TO_19_HIGH,d3
    movea.l #TEN_TO_19_LOW,a2
    moveq #65,d0
    bsr.w DivideDigits
    addq.l #1,d5 ; A little more, so that no digit is one too low.
    addx.l d0,d4
    addq.l #Decimal::DIGITS,a1
    movea.l a1,a2
    clr.b [a2]+
    moveq #MOST_DIGITS,d6
    NextDigit:
    add.l d5,d5
    addx.l d4,d4
    addx.w d0,d0
    move.l d5,d3
    move.l d4,d2
    move.w d0,d1
    add.l d5,d5
    addx.l d4,d4
    addx.w d0,d0
    add.l d5,d5
    addx.l d4,d4
    addx.w d0,d0
    add.l d3,d5
    addx.l d2,d4
    addx.w d1,d0

    ; Zeros at the start are left out. After the first digit, bit 8 of D0 is set.
    tst.w d0
    beq CheckEnd
    ori.l #1 << 8 | '0',d0
    move.b d0,[a2]+
    clr.b d0
    addq.b #1,[a1]
    CheckEnd:
    subq.b #1,d6
    bne NextDigit
    Done:
    adda.w #TO_DECIMAL_BYTES,a7
    bra.w EndOperation::ThreeAddresses
.endproc
