; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the package for elementary functions ($41CF26-$41DF8B and $41B11A-$41C17F)
;;
;; The resource 'PACK' 5, version 1: logarithms, powers, interest, the trigonometric functions and a random number, for
;; numbers of 80 bits (<Extended>). <Elems68K> goes to <ElementaryPackage>. All the arithmetic is done by
;; <FloatingPointPackage>.
;;
;; A result replaces an operand, but for interest, where X only takes the result. The package keeps to the rules of the
;; arithmetic: a result that isn't a number has a code that says which function it is from, and the flags of
;; <FloatState> say what went wrong. Flags from steps on the way are taken back.
;;
;; In all routines A4 is the address of the number that becomes the result, called X here; D1 and D2 are the kinds of
;; the operands from <ElementaryPackage::ClassOf>, less <NumberClass::INFINITE>: 0 for infinity, 1 for zero, 2 for other
;; numbers, 3 for the smallest ones, and bit 15 for a minus.

;; The functions of <ElementaryPackage>. Bit 15 is set for those with two operands, and bit 14 for those with three.
.enum ElementaryFunction
    ;; X becomes its natural logarithm: <TakeLogarithm>.
    ;; Also: FOLNX (INSIDEMAC2)
    NATURAL_LOGARITHM = 0
    ;; X becomes its logarithm to base 2: <TakeLogarithm>.
    ;; Also: FOLOG2X (INSIDEMAC2)
    LOGARITHM_2 = 2
    ;; X becomes the natural logarithm of 1 + X: <TakeLogarithm>.
    ;; Also: FOLN1X (INSIDEMAC2)
    NATURAL_LOGARITHM_NEAR_1 = 4
    ;; X becomes the logarithm to base 2 of 1 + X: <TakeLogarithm>.
    ;; Also: FOLOG21X (INSIDEMAC2)
    LOGARITHM_2_NEAR_1 = 6
    ;; X becomes e to the power X: <RaiseBase>.
    ;; Also: FOEXPX (INSIDEMAC2)
    NATURAL_POWER = 8
    ;; X becomes 2 to the power X: <RaiseBase>.
    ;; Also: FOEXP2X (INSIDEMAC2)
    POWER_OF_2 = 10
    ;; X becomes e to the power X, less 1: <RaiseBaseLessOne>.
    ;; Also: FOEXP1X (INSIDEMAC2)
    NATURAL_POWER_LESS_1 = 12
    ;; X becomes 2 to the power X, less 1: <RaiseBaseLessOne>.
    ;; Also: FOEXP21X (INSIDEMAC2)
    POWER_OF_2_LESS_1 = 14
    ;; X becomes X to the power of a word: <WholePower>.
    ;; Also: FOXPWRI (INSIDEMAC2)
    WHOLE_POWER = $8010
    ;; X becomes X to a power: <AnyPower>.
    ;; Also: FOXPWRY (INSIDEMAC2)
    ANY_POWER = $8012
    ;; X becomes what 1 grows to with compound interest: <CompoundInterest>.
    ;; Also: FOCOMPOUNDX (INSIDEMAC2)
    COMPOUND_INTEREST = $C014
    ;; X becomes what payments of 1 are worth now: <AnnuityValue>.
    ;; Also: FOANNUITYX (INSIDEMAC2)
    ANNUITY = $C016
    ;; X becomes its sine: <TakeSine>.
    ;; Also: FOSINX (INSIDEMAC2)
    SINE = $18
    ;; X becomes its cosine: <TakeCosine>.
    ;; Also: FOCOSX (INSIDEMAC2)
    COSINE = $1A
    ;; X becomes its tangent: <TakeTangent>.
    ;; Also: FOTANX (INSIDEMAC2)
    TANGENT = $1C
    ;; X becomes the angle that has it as the tangent: <TakeArcTangent>.
    ;; Also: FOATANX (INSIDEMAC2)
    ARC_TANGENT = $1E
    ;; X becomes the next random number: <NextRandom>.
    ;; Also: FORANDOMX (INSIDEMAC2)
    RANDOM = $20
.endenum

;; The bit of the function's word for a third operand.
THREE_OPERANDS_BIT = 14

;; The bits of the function's number for one to base 2, and for a logarithm of 1 + X.
BASE_2_BIT = 1
NEAR_1_BIT = 2

;; The stack of <ElementaryPackage>, as offsets from A6: numbers on the way, and the parameters.
.enum ElementaryCall
    ;; The first byte of the package's master pointer, to give back its lock at the end.
    PACKAGE_STATE = -48
    LOCALS = -48
    ;; Four <Extended> numbers. <ElementaryCall::WORK_1> is mostly the whole part or the square.
    WORK_4 = -46
    WORK_3 = -36
    WORK_2 = -26
    WORK_1 = -16
    ;; A whole number, for <ScaleByNumber>, or the <FloatState>.
    SCALE = -6
    ;; A number's class, or a power as a word.
    CLASS = -4
    ;; The caller's <FloatState>.
    STATE = -2
    ;; Where the caller goes on. At the end the number of bytes to take off is here.
    RETURN = 4
    ;; One of <ElementaryFunction>, a word.
    FUNCTION = 8
    ;; X's address.
    RESULT = 10
    ;; The second operand's address, and the third's.
    SECOND = 14
    THIRD = 18
.endenum

;; The codes of a result that isn't a number, by the function that gives it.
.enum ElementaryNan
    ANGLE = 33 ;; The sine, cosine or tangent of infinity.
    LOGARITHM = 36 ;; A logarithm of a number below 0.
    POWER = 37 ;; A power of a number below 0 that isn't whole, or one like 0 to the power 0.
    INTEREST = 38 ;; Interest with a rate below -1, or one like none for ever.
.endenum

;; The largest power for which <WholePower> and <AnyPower> multiply, rather than use logarithms.
MOST_MULTIPLIED = 255

;; The first word of an <Extended> for 2 to the powers -128, 8 and 128. As a signed word, one with a minus is lower than
;; all.
TINY_RATE = $3F7F
LARGE_POWER = $4007
LARGE_RATE = $407F

;; An <Extended> number.
;; Parameters:
;;   first = the sign and exponent
;;   high = the high long of the digits
;;   low = the low long
.macro FloatNumber first, high, low
    .dbyt first
    Long high
    Long low
.endmacro

;; An entry of <ElementaryRoutines>.
;; Parameters:
;;   routine = the routine
.macro ElementaryRoutine routine
    .dbyt routine - ElementaryPackage::Dispatch
.endmacro

    .if SE_ROM
    RomBlock 0, ElementaryPackage, FloatingPointPackage
    .else
    RomBlock 9, ElementaryPackage, FloatingPointPackage
    .endif

;; Replaces a number by a function of it, or of two others, and takes the parameters off the stack.
;; In: 4(a7) = the function, one of <ElementaryFunction>, a word; 6(a7) = the address of X, an <Extended>; 10(a7) = for
;;   a function with two operands, the address of the second; for one with three, the address of the second at 10(a7)
;;   and the third at 14(a7)
;; Keeps: d0-d7, a0-a6
;; Also: Pack5 (INSIDEMAC2)
.proc ElementaryPackage
    bra Begin
    .dbyt 0
    .byte "PACK"
    .dbyt 5, 1
    Begin:
    link a6,#ElementaryCall::LOCALS
    movem.l d0-d7/a0-a4,-[a7]
    .if SE_ROM
    moveq #0,d3
    .else
    clr.l d3
    .endif

    ; Locks the package.
    movea.l [PackageHandles + 4 * 5].w,a0
    move.b [a0],[ElementaryCall::PACKAGE_STATE,a6]
    bset #7,[a0]

    ; The return address goes to the last parameter's place, and its own place gets how much there is to skip.
    lea [ElementaryCall::RETURN,a6],a3
    lea [ElementaryCall::FUNCTION,a6],a0
    move.w [a0]+,d3
    bpl OneOperand
    movea.l [a0]+,a4
    move.l [a0],d4
    btst #THREE_OPERANDS_BIT,d3
    bne ThreeOperands
    move.l [a3],[a0]
    move.w #ElementaryCall::SECOND - ElementaryCall::RETURN,[a3]
    move.l a4,d5
    moveq #15,d2
    cmpi.w #ElementaryFunction::WHOLE_POWER,d3
    beq HaveSecond ; A word has no class.
    TwoOperands:
    movea.l d4,a0
    bsr ClassOf
    move.w d0,d2
    HaveSecond:
    bra HaveOperands
    ThreeOperands:
    addq.l #4,a0
    move.l [a0],d5
    move.l [a3],[a0]
    move.w #ElementaryCall::THIRD - ElementaryCall::RETURN,[a3]
    bra TwoOperands

    ; Gives D0 the class of the number at A0, of <NumberClass>, with bit 15 for a minus.
    ClassOf:
    pea [a0]
    pea [ElementaryCall::CLASS,a6]
    move.w #FloatOperation::CLASSIFY,-[a7]
    Trap FP68K
    move.w [ElementaryCall::CLASS,a6],d0
    bpl ClassFound
    neg.w d0
    ori.w #$8000,d0
    ClassFound:
    rts
    OneOperand:
    moveq #15,d2
    movea.l [a0],a4
    move.l [a3],[a0]
    move.w #ElementaryCall::RESULT - ElementaryCall::RETURN,[a3]
    move.l a4,d5
    HaveOperands:
    movea.l d5,a0
    bsr ClassOf
    move.w d0,d1
    pea [ElementaryCall::STATE,a6]
    move.w #FloatOperation::ENTER,-[a7]
    Trap FP68K

    ; An operand that isn't a number is the result.
    subq.b #NumberClass::INFINITE,d2
    bge SecondIsNumber
    movea.l d5,a0
    movea.l a4,a1
    bsr CopyExtended
    move.l d4,-[a7]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    bra NotNumber
    SecondIsNumber:
    subq.b #NumberClass::INFINITE,d1
    bge Dispatch
    move.l d5,-[a7]
    pea [a4]
    move.w #FloatOperation::TO_EXTENDED,-[a7]
    Trap FP68K
    NotNumber:
    bra.w EndFunction
    Dispatch:
    move.w d3,d0
    andi.w #$FE,d0
    move.w [ElementaryRoutines,pc,d0.w],d0
    jmp [Dispatch,pc,d0.w]
.endproc

;; The routines for <ElementaryFunction>, as offsets from <ElementaryPackage::Dispatch>.
ElementaryRoutines:
    ElementaryRoutine TakeLogarithm
    ElementaryRoutine TakeLogarithm
    ElementaryRoutine TakeLogarithm
    ElementaryRoutine TakeLogarithm
    ElementaryRoutine RaiseBase
    ElementaryRoutine RaiseBase
    ElementaryRoutine RaiseBaseLessOne
    ElementaryRoutine RaiseBaseLessOne
    ElementaryRoutine WholePower
    ElementaryRoutine AnyPower
    ElementaryRoutine CompoundInterest
    ElementaryRoutine AnnuityValue
    ElementaryRoutine TakeSine
    ElementaryRoutine TakeCosine
    ElementaryRoutine TakeTangent
    ElementaryRoutine TakeArcTangent
    ElementaryRoutine NextRandom

;; Copies an <Extended>.
;; In: a0 = the number, a1 = where to put it
;; Out: a0 = 8 more
;; Keeps: d0-d7, a1-a6
.proc CopyExtended
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.w [a0],[a1]
    subq.l #8,a1
    rts
.endproc

;; Works out a polynomial.
;; In: a0 = where to put the result, an <Extended>; a1 = the polynomial: the highest power, a word, and the factors as
;;   <Extended> numbers from that of the highest power to the last; a2 = the address of the variable, an <Extended>
;; Out: d0 = 0, a word, a1 = after the polynomial
;; Keeps: d1-d7, a0, a2-a6
.proc SolvePolynomial
    move.w [a1]+,d0
    pea [a1]
    pea [a0]
    move.w #FloatOperation::TO_EXTENDED,-[a7]
    Trap FP68K
    NextFactor:
    pea [a2]
    pea [a0]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    addq.l #8,a1
    addq.l #2,a1
    pea [a1]
    pea [a0]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    subq.w #1,d0
    bgt NextFactor
    addq.l #8,a1
    addq.l #2,a1
    rts
.endproc

;; Takes back the flag <FloatFlag::UNDERFLOW>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc ClearUnderflow
    moveq #FloatFlag::UNDERFLOW,d0
    bra ClearFlag
.endproc

;; Takes back the flag <FloatFlag::OVERFLOW>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc ClearOverflow
    moveq #FloatFlag::OVERFLOW,d0
    bra ClearFlag
.endproc

;; Takes back the flag <FloatFlag::INVALID>.
;; Out: d0 = the flag's number, 0; zero = true
;; Keeps: d1-d7, a0-a6
.proc ClearInvalid
    moveq #FloatFlag::INVALID,d0
    bra ClearFlag
.endproc

;; Takes back the flag <FloatFlag::INEXACT>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc ClearInexact
    moveq #FloatFlag::INEXACT,d0
.endproc

;; Takes back a flag of the arithmetic.
;; In: d0 = one of <FloatFlag>
;; Out: zero = set if d0.b is 0
;; Keeps: d0-d7, a0-a6
.proc ClearFlag
    subq.l #2,a7
    pea [a7]
    move.w #FloatOperation::GET_STATE,-[a7]
    Trap FP68K
    bclr d0,[a7]
    pea [a7]
    move.w #FloatOperation::SET_STATE,-[a7]
    Trap FP68K
    TestAndReturn:
    addq.l #2,a7
    tst.b d0
    rts
.endproc

;; Raises the flag <FloatFlag::OVERFLOW>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc RaiseOverflow
    moveq #FloatFlag::OVERFLOW,d0
    bra RaiseFlag
.endproc

;; Raises the flag <FloatFlag::UNDERFLOW>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc RaiseUnderflow
    moveq #FloatFlag::UNDERFLOW,d0
    bra RaiseFlag
.endproc

;; Raises the flag <FloatFlag::DIVISION_BY_ZERO>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc RaiseDivision
    moveq #FloatFlag::DIVISION_BY_ZERO,d0
    bra RaiseFlag
.endproc

;; Raises the flag <FloatFlag::INVALID>.
;; Out: d0 = the flag's number, 0; zero = true
;; Keeps: d1-d7, a0-a6
.proc RaiseInvalid
    moveq #FloatFlag::INVALID,d0
    bra RaiseFlag
.endproc

;; Raises the flag <FloatFlag::INEXACT>.
;; Out: d0 = the flag's number, zero = false
;; Keeps: d1-d7, a0-a6
.proc RaiseInexact
    moveq #FloatFlag::INEXACT,d0
.endproc

;; Raises a flag of the arithmetic.
;; In: d0 = one of <FloatFlag>, a word
;; Out: zero = set if d0.b is 0
;; Keeps: d0-d7, a0-a6
.proc RaiseFlag
    move.w d0,-[a7]
    pea [a7]
    move.w #FloatOperation::RAISE,-[a7]
    Trap FP68K
    bra ClearFlag::TestAndReturn
.endproc

;; Finds if the flag <FloatFlag::DIVISION_BY_ZERO> is raised.
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestDivision
    moveq #FloatFlag::DIVISION_BY_ZERO,d0
    bra TestFlag
.endproc

;; Finds if the flag <FloatFlag::UNDERFLOW> is raised.
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestUnderflow
    moveq #FloatFlag::UNDERFLOW,d0
    bra TestFlag
.endproc

;; Finds if the flag <FloatFlag::OVERFLOW> is raised.
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestOverflow
    moveq #FloatFlag::OVERFLOW,d0
    bra TestFlag
.endproc

;; Finds if the flag <FloatFlag::INVALID> is raised.
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestInvalid
    moveq #FloatFlag::INVALID,d0
    bra TestFlag
.endproc

;; Finds if the flag <FloatFlag::INEXACT> is raised.
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestInexact
    moveq #FloatFlag::INEXACT,d0
.endproc

;; Finds if a flag of the arithmetic is raised.
;; In: d0 = one of <FloatFlag>, a word
;; Out: d0 = 1 if it is, else 0, a byte; zero = false if it is
;; Keeps: d1-d7, a0-a6
.proc TestFlag
    move.w d0,-[a7]
    pea [a7]
    move.w #FloatOperation::TEST_FLAG,-[a7]
    Trap FP68K
    move.b [a7],d0
    bra ClearFlag::TestAndReturn
.endproc

;; Multiplies a number by a power of 2 that is given as an <Extended>. It goes in two steps when the power is above
;; <LargestScale>.
;; In: a0 = the number's address, a1 = the address of the power, a whole number; a6 = the frame of <ElementaryCall>
;; Out: a3 = <ElementaryCall::WORK_3>'s address
;; Keeps: d0-d7, a0-a2, a4-a6
.proc ScaleByNumber
    move.w #32767,[ElementaryCall::SCALE,a6]
    lea [ElementaryCall::WORK_2,a6],a3 ; The power without its sign goes below it.
    move.l [Extended::FRACTION_LOW,a1],-[a3]
    move.l [Extended::FRACTION,a1],-[a3]
    move.w [a1],-[a3]
    bclr #7,[a3]
    bsr CompareScale
    bge Rest
    pea [LargestScale,pc]
    pea [a3]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    tst.b [a1]
    bpl FirstStep
    neg.w [ElementaryCall::SCALE,a6]
    FirstStep:
    bsr Scale
    Rest:
    bsr CompareScale
    bge AllOfIt
    pea [LargestScale,pc]
    bra ToWord
    AllOfIt:
    pea [a3]
    ToWord:
    pea [ElementaryCall::SCALE,a6]
    move.w #FloatFormat::INTEGER | FloatOperation::FROM_EXTENDED,-[a7]
    Trap FP68K
    tst.b [a1]
    bpl Scale
    neg.w [ElementaryCall::SCALE,a6]
    Scale:
    pea [ElementaryCall::SCALE,a6]
    pea [a0]
    move.w #FloatFormat::INTEGER | FloatOperation::SCALE,-[a7]
    Trap FP68K
    rts
.endproc

;; Compares <LargestScale> with the power in <ElementaryCall::WORK_3>.
;; In: a6 = the frame of <ElementaryCall>
;; Out: carry, zero, negative, overflow = as <FloatOperation::COMPARE> sets them for <LargestScale> and the power
;; Keeps: d0-d7, a0-a6
.proc CompareScale
    pea [ElementaryCall::WORK_3,a6]
    pea [LargestScale,pc]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    rts
.endproc

;; Works out a logarithm for <ElementaryPackage>, which it ends.
;;
;; It takes X apart, as 2 to a whole power times a number from the root of 1/2 to the root of 2, whose logarithm is
;; worked out by <LogarithmNearOne>. The whole power is the rest. Infinity's is infinity, and 0's is negative infinity.
;; In: d1 = X's kind, d3 = the function, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc TakeLogarithm
    subq.b #1,d1
    bpl Finite
    tst.w d1
    bpl.w ReturnInfinity
    OutOfRange:
    moveq #ElementaryNan::LOGARITHM,d0
    bra.w EndWithNan
    Finite:
    btst #NEAR_1_BIT,d3
    bne OneMore
    tst.b d1
    beq OfZero
    tst.w d1
    bmi OutOfRange
    bra TakeApart

    ; 1 + X. X has to be above -1.
    OneMore:
    tst.b d1
    beq.w EndFunction
    pea [a4]
    pea [NumberMinusOne,pc]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bhi OutOfRange
    bcs AboveMinusOne
    OfZero:
    bra.w ReturnMinusDivided
    AboveMinusOne:
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [NumberOne,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K

    ; When 1 + X is near 1, <LogarithmNearOne> takes X itself, which has more of its digits.
    pea [RootOfHalf,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    ble TakeApart
    pea [a4]
    pea [RootOfTwo,pc]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bls TakeApart
    movea.l a1,a0
    movea.l a4,a1
    bsr.w CopyExtended
    bsr.w LogarithmNearOne
    bra.w ToBase

    ; The whole power, to <ElementaryCall::WORK_1>, and what is left, from 1 to 2.
    TakeApart:
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::GET_EXPONENT,-[a7]
    Trap FP68K
    bchg #7,[a1]
    movea.l a4,a0
    bsr.w ScaleByNumber
    bchg #7,[a1]
    pea [RootOfTwo,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    ble.w LeftPart
    pea [NumberOne,pc]
    pea [ElementaryCall::WORK_1,a6]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [NumberTwo,pc]
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    LeftPart:
    pea [NumberOne,pc]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    bsr.w LogarithmNearOne
    pea [ElementaryCall::WORK_1,a6]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    ToBase:
    btst #BASE_2_BIT,d3
    bne Done
    pea [LogarithmOfTwo,pc]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    Done:
    bra.w EndFunction
.endproc

;; Works out the logarithm to base 2 of 1 + X, for an X near 0: with Z as X / (X + 2), it is Z times one polynomial of Z
;; squared, divided by another.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = changed, a0-a2 = changed if X isn't 0
;; Keeps: d1-d7, a3-a6
.proc LogarithmNearOne
    pea [a4]
    pea [ElementaryCall::SCALE,a6]
    move.w #FloatOperation::CLASSIFY,-[a7]
    Trap FP68K
    move.w [ElementaryCall::SCALE,a6],d0
    bpl CheckClass
    neg.w d0
    CheckClass:
    subq.w #NumberClass::ZERO,d0
    bne NotZero
    rts
    NotZero:
    subq.w #1,d0
    beq Normal

    ; Of the smallest numbers: X, divided by the natural logarithm of 2.
    pea [LogarithmOfTwo,pc]
    bsr.w RaiseUnderflow
    bra Divide
    Normal:
    movea.l a4,a0
    lea [ElementaryCall::WORK_2,a6],a1
    bsr.w CopyExtended
    pea [NumberTwo,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [a4]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    movea.l a1,a0
    pea [a1]
    pea [a1]
    lea [ElementaryCall::WORK_3,a6],a1
    bsr.w CopyExtended
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    movea.l a4,a0
    lea [LogarithmAbove,pc],a1
    lea [ElementaryCall::WORK_2,a6],a2
    bsr.w SolvePolynomial
    pea [ElementaryCall::WORK_3,a6]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    lea [ElementaryCall::WORK_3,a6],a0
    lea [LogarithmBelow,pc],a1
    lea [ElementaryCall::WORK_2,a6],a2
    bsr.w SolvePolynomial
    bsr.w ClearUnderflow
    pea [ElementaryCall::WORK_3,a6]
    Divide:
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    bsr.w RaiseInexact
    rts
.endproc

;; Ends <ElementaryPackage> with 0.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnZero
    lea [NumberZero,pc],a0
    bra ReturnNumber
.endproc

;; Ends <ElementaryPackage> with 0 with a minus.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnMinusZero
    lea [NumberMinusZero,pc],a0
    bra ReturnNumber
.endproc

;; Ends <ElementaryPackage> with 1.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnOne
    lea [NumberOne,pc],a0
    bra ReturnNumber
.endproc

;; Ends <ElementaryPackage> with -1.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnMinusOne
    lea [NumberMinusOne,pc],a0
    bra ReturnNumber
.endproc

;; Ends <ElementaryPackage> with infinity, for a division by 0.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnDivided
    bsr.w RaiseDivision
.endproc

;; Ends <ElementaryPackage> with infinity.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnInfinity
    lea [PlusInfinity,pc],a0
    bra ReturnNumber
.endproc

;; Ends <ElementaryPackage> with negative infinity, for a division by 0.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnMinusDivided
    bsr.w RaiseDivision
.endproc

;; Ends <ElementaryPackage> with negative infinity.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnMinusInfinity
    lea [MinusInfinity,pc],a0
.endproc

;; Ends <ElementaryPackage> with a number.
;; In: a0 = the number, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc ReturnNumber
    movea.l a4,a1
    bsr.w CopyExtended
    bra EndFunction
.endproc

;; Ends <ElementaryPackage> with what is not a number.
;; In: d0 = the code, one of <ElementaryNan>; a4 = X's address, a6 = the frame of <ElementaryCall>
.proc EndWithNan
    ori.l #NOT_A_NUMBER,d0
    move.l d0,[a4]+
    clr.l [a4]+
    clr.w [a4]
    subq.l #8,a4
    bsr.w RaiseInvalid
.endproc

;; Ends <ElementaryPackage>: puts back the caller's <FloatState> with the flags that this function raised, the package's
;; lock and all registers, and takes the parameters off the stack.
;; In: a6 = the frame of <ElementaryCall>
.proc EndFunction
    pea [ElementaryCall::STATE,a6]
    move.w #FloatOperation::LEAVE,-[a7]
    Trap FP68K
    movea.l [PackageHandles + 4 * 5].w,a0
    move.b [ElementaryCall::PACKAGE_STATE,a6],[a0]
    movem.l [a7]+,d0-d7/a0-a4
    unlk a6
    adda.w [a7],a7 ; Skips the parameters.
    rts
.endproc

;; Raises e or 2 to the power X for <ElementaryPackage>, which it ends. X becomes a whole number and a part from -1/2 to
;; 1/2, to base 2: <PowerLessOne> does the part, and the whole number is a scale.
;; In: d1 = X's kind, d3 = the function, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc RaiseBase
    subq.b #1,d1
    beq ReturnOne
    bgt Finite
    tst.w d1
    bmi ReturnZero
    bra EndFunction
    Finite:
    btst #BASE_2_BIT,d3
    beq Natural
    bsr SplitNumber
    bra Combine
    Natural:
    bsr.w SplitNaturalPower
    bsr.w TestOverflow
    beq Combine
    bsr.w RaiseInexact
    tst.w d1
    bpl ReturnInfinity
    bsr.w ClearOverflow
    bsr.w RaiseUnderflow
    bra.w ReturnZero
    Combine:
    bsr.w PowerLessOne
    pea [NumberOne,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w ScaleByNumber
    bra EndFunction
.endproc

;; Takes X apart in a whole number and a part from -1/2 to 1/2.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = <FloatFlag::INEXACT>, a0 = changed, a1 = the address of the whole number, <ElementaryCall::WORK_1>; X = the
;;   part
;; Keeps: d1-d7, a2-a6
.proc SplitNumber
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::ROUND_TO_WHOLE,-[a7]
    Trap FP68K
    bsr.w ClearInexact
    pea [a1]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    rts
.endproc

;; Takes X apart as <SplitNumber> does, after it is divided by the natural logarithm of 2. The part comes from a
;; remainder, so no digits are lost.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = <FloatFlag::INEXACT>, a0 = changed, a1 = the address of the whole number, <ElementaryCall::WORK_1>; X = the
;;   part
;; Keeps: d1-d7, a2-a6
.proc SplitNaturalPower
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [LogarithmOfTwo,pc] ; Three times: for each division.
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    pea [a4]
    move.w #FloatOperation::REMAINDER,-[a7]
    Trap FP68K
    pea [a4]
    pea [a1]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [a1]
    move.w #FloatOperation::ROUND_TO_WHOLE,-[a7]
    Trap FP68K
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    bra.w ClearInexact
.endproc

;; Raises e or 2 to the power X and takes 1 away, for <ElementaryPackage>, which it ends. For an X near 0 this has more
;; digits than <RaiseBase> less 1.
;; In: d1 = X's kind, d3 = the function, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc RaiseBaseLessOne
    subq.b #1,d1
    bgt Finite
    beq.w Same
    tst.w d1
    bmi.w ReturnMinusOne
    Same:
    bra.w EndFunction
    Finite:
    subq.b #1,d1
    btst #BASE_2_BIT,d3
    beq Natural
    tst.b d1
    beq OfTwo

    ; The smallest numbers: X, or X times the natural logarithm of 2.
    pea [LogarithmOfTwo,pc]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    Smallest:
    bsr.w RaiseUnderflow
    bsr.w RaiseInexact
    bra Done
    OfTwo:
    bsr.w SplitNumber
    bra Combine
    Natural:
    tst.b d1
    bne Smallest
    bsr SplitNaturalPower
    bsr.w TestOverflow
    beq Combine
    bsr.w RaiseInexact
    tst.w d1
    bpl.w ReturnInfinity
    bsr.w ClearOverflow
    bra.w ReturnMinusOne
    Combine:
    bsr.w PowerLessOne

    ; Without a whole number, <PowerLessOne> has it all.
    pea [NumberZero,pc]
    pea [ElementaryCall::WORK_1,a6]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    beq Done
    pea [NumberOne,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w ScaleByNumber
    pea [NumberOne,pc]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    bsr.w ClearUnderflow
    Done:
    bra.w EndFunction
.endproc

;; Raises 2 to the power X and takes 1 away, for an X from -1/2 to 1/2: with P as X times a polynomial of X squared, and
;; Q as another one, it is 2 P / (Q - P).
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = <FloatFlag::UNDERFLOW>, a0-a2 = changed, unless X is 0
;; Keeps: d1-d7, a3-a6
.proc PowerLessOne
    pea [NumberZero,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bne NotZero
    rts
    NotZero:
    lea [ElementaryCall::WORK_3,a6],a1
    movea.l a4,a0
    bsr.w CopyExtended
    pea [a1]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    lea [ElementaryCall::WORK_2,a6],a0
    lea [PowerOdd,pc],a1
    lea [ElementaryCall::WORK_3,a6],a2
    bsr.w SolvePolynomial
    pea [ElementaryCall::WORK_2,a6]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    lea [ElementaryCall::WORK_2,a6],a0
    lea [PowerEven,pc],a1
    lea [ElementaryCall::WORK_3,a6],a2
    bsr.w SolvePolynomial
    pea [a4]
    pea [ElementaryCall::WORK_2,a6]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    pea [NumberTwo,pc]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [ElementaryCall::WORK_2,a6]
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    bsr.w RaiseInexact
    bra.w ClearUnderflow
.endproc

;; Raises X to a power that is a word, for <ElementaryPackage>, which it ends. The power 0 gives 1 for all X.
;; In: d1 = X's kind, d4 = the address of the power, a word; a4 = X's address, a6 = the frame of <ElementaryCall>
.proc WholePower
    movea.l d4,a0
    move.w [a0],d2
    beq.w ReturnOne
    subq.b #1,d1
    bgt Finite
    asr.w #1,d2 ; Carry and extend are set for an odd power.
    bcs SignTaken
    bclr #7,[a4]
    SignTaken:
    addx.w d2,d2
    bpl.w EndFunction
    tst.b d1
    bpl OfZero
    tst.b [a4]
    bpl.w ReturnZero
    bra.w ReturnMinusZero
    OfZero:
    tst.b [a4]
    bpl.w ReturnDivided
    bra.w ReturnMinusDivided
    Finite:
    move.w d2,d0
    bpl CheckSize
    neg.w d0
    CheckSize:
    cmpi.w #MOST_MULTIPLIED,d0
    bhi LargePower
    bsr MultiplyPower
    bra.w EndFunction

    ; By a logarithm, for X without its sign.
    LargePower:
    move.w [a4],-[a7]
    bclr #7,[a4]
    move.l d4,-[a7]
    pea [ElementaryCall::WORK_1,a6] ; The power as an <Extended> goes here.
    move.l [a7],d4
    move.w #FloatFormat::INTEGER | FloatOperation::TO_EXTENDED,-[a7]
    Trap FP68K
    bsr.w LogarithmPower
    move.w [a7]+,d0
    bpl Done
    asr.w #1,d2
    bcc Done
    bset #7,[a4]
    Done:
    bra.w EndFunction
.endproc

;; Raises X to a whole power by multiplying. For a negative one it divides 1 by the result; if that went out of range,
;; it starts again with 1 / X.
;; In: d0 = the power without its sign, a word, d2 = the power, a word, a4 = X's address, a6 = the frame of
;;   <ElementaryCall>
;; Out: d0 = changed, a0-a1 = changed
;; Keeps: d1-d7, a2-a6
.proc MultiplyPower
    movea.l a4,a0
    lea [ElementaryCall::WORK_2,a6],a1
    bsr.w CopyExtended
    bsr Multiply
    tst.w d2
    bmi Negative
    ToResult:
    movea.l a1,a0
    movea.l a4,a1
    bra.w CopyExtended
    Negative:
    lea [NumberOne,pc],a0
    lea [a4],a1
    bsr.w CopyExtended
    bsr.w TestUnderflow
    bne StartAgain
    bsr.w TestOverflow
    bne StartAgain
    pea [ElementaryCall::WORK_1,a6]
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    rts
    StartAgain:
    bsr.w ClearOverflow
    bsr.w ClearUnderflow
    pea [ElementaryCall::WORK_2,a6]
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    move.w d2,d0
    bpl SecondTry
    neg.w d0
    SecondTry:
    bsr Multiply
    bra ToResult

    ; Puts X to the power D0 in <ElementaryCall::WORK_1>, whose address is then in A1. X changes.
    Multiply:
    lea [NumberOne,pc],a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    bra NextBit
    NextSquare:
    pea [a4]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    NextBit:
    lsr.w #1,d0
    bcc CheckEnd
    pea [a4]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    CheckEnd:
    tst.w d0
    bne NextSquare
    rts
.endproc

;; Raises X, which is above 0, to a power: as 2 to the power of its logarithm times that power.
;; In: d4 = the address of the power, an <Extended>; a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: a0-a1 = changed
;; Keeps: d0-d7, a2-a6
.proc LogarithmPower
    movea.l a4,a0
    lea [ElementaryCall::WORK_2,a6],a1
    bsr.w CopyExtended
    pea [a1]
    move.w #ElementaryFunction::LOGARITHM_2,-[a7]
    bsr.w ElementaryPackage
    move.l d4,-[a7]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    move.w #ElementaryFunction::POWER_OF_2,-[a7]
    bsr.w ElementaryPackage
    movea.l a1,a0
    movea.l a4,a1
    bra.w CopyExtended
.endproc

;; Raises X to a power that is an <Extended>, for <ElementaryPackage>, which it ends. An X below 0 needs a whole number
;; as the power.
;; In: d1 = X's kind, d2 = the power's kind, d4 = the power's address, a4 = X's address, a6 = the frame of
;;   <ElementaryCall>
.proc AnyPower
    tst.w d1
    bmi BelowZero
    bsr.w PositivePower
    bra.w EndFunction

    ; This comes from <PositivePower>, whose return address goes.
    NoPowerInCall:
    addq.l #4,a7
    NoPower:
    bsr.w ClearInexact
    moveq #ElementaryNan::POWER,d0
    bra.w EndWithNan
    BelowZero:
    tst.b d2
    beq NoPower
    movea.l d4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::ROUND_TO_WHOLE,-[a7]
    Trap FP68K
    bsr.w TestInexact
    bne NoPower

    ; Half of the power isn't whole for an odd one, which gives the result a minus.
    pea [NumberTwo,pc]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [a1]
    move.w #FloatOperation::ROUND_TO_WHOLE,-[a7]
    Trap FP68K
    pea [ElementaryCall::SCALE,a6]
    move.w #FloatOperation::GET_STATE,-[a7]
    Trap FP68K
    bsr.w ClearInexact
    bclr #7,[a4]
    bsr.w PositivePower
    btst #FloatFlag::INEXACT,[ElementaryCall::SCALE,a6]
    beq Done
    bchg #7,[a4]
    Done:
    bra.w EndFunction
.endproc

;; Raises X, which isn't below 0, to a power. For 0 to the power 0, infinity to the power 0 and 1 to the power of
;; infinity, it goes to <AnyPower::NoPowerInCall>, and doesn't come back.
;; In: d1 = X's kind, d2 = the power's kind, d4 = the power's address, a4 = X's address, a6 = the frame of
;;   <ElementaryCall>
;; Out: d0-d2, d6-d7, a0-a1 = changed
;; Keeps: d3-d5, a2-a6
.proc PositivePower
    subq.b #1,d1
    bne NotZero
    subq.b #1,d2
    beq AnyPower::NoPowerInCall
    tst.w d2
    bpl ZeroResult
    bsr.w RaiseDivision
    lea [PlusInfinity,pc],a0
    bra ToResult
    ZeroResult:
    lea [NumberZero,pc],a0
    ToResult:
    movea.l a4,a1
    bra.w CopyExtended
    NotZero:
    bpl Finite
    subq.b #1,d2
    bne Work
    bra.w AnyPower::NoPowerInCall
    Finite:
    subq.b #1,d2
    bpl Work
    pea [NumberOne,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    beq.w AnyPower::NoPowerInCall

    ; A power that is a small whole number goes to <MultiplyPower>. So does -32768, as the comparison is a signed one.
    Work:
    move.w d2,d6
    move.l d4,-[a7]
    pea [ElementaryCall::CLASS,a6]
    move.w #FloatFormat::INTEGER | FloatOperation::FROM_EXTENDED,-[a7]
    Trap FP68K
    bsr.w TestInvalid
    sne d7
    bsr.w ClearInvalid
    bsr.w TestInexact
    sne d1
    or.b d1,d7
    bne ByLogarithm
    move.w [ElementaryCall::CLASS,a6],d2
    move.w d2,d0
    bpl CheckSize
    neg.w d0
    CheckSize:
    cmpi.w #MOST_MULTIPLIED,d0
    ble.w MultiplyPower
    ByLogarithm:
    bsr.w ClearInexact
    bsr.w LogarithmPower
    tst.b d6
    bmi.w ClearInexact
    rts
.endproc

;; Raises 1 + a rate to a power, the number of periods, for <ElementaryPackage>, which it ends. This is what 1 grows to
;; with compound interest.
;; In: d1 = the rate's kind, d2 = the periods' kind, d4 = the address of the number of periods, d5 = the rate's address,
;;   a4 = X's address, a6 = the frame of <ElementaryCall>
;; Also: Compound (INSIDEMAC2)
.proc CompoundInterest
    pea [NumberMinusOne,pc]
    move.l d5,-[a7]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    blt.w NoInterest
    bgt.w RateInRange
    subq.b #1,d2
    bne NotOne
    ToOne:
    bra.w ReturnOne
    NotOne:
    movea.l d4,a0
    tst.b [a0]
    bmi.w ReturnDivided
    ToZero:
    bra.w ReturnZero
    RateInRange:
    subq.b #1,d2
    beq ToOne
    bgt Work

    ; For ever: there is no result without a rate.
    subq.b #1,d1
    beq NoInterest
    eor.w d2,d1
    bmi ToZero
    bra.w ReturnInfinity
    Work:
    lea [ElementaryCall::WORK_2,a6],a1
    movea.l d5,a0
    bsr.w CopyExtended
    move.w [a1],d0
    bclr #15,d0
    cmpi.w #TINY_RATE,d0
    blt TinyRate

    ; By the logarithm of 1 + the rate.
    pea [a1]
    move.w #ElementaryFunction::LOGARITHM_2_NEAR_1,-[a7]
    bsr.w ElementaryPackage ; Gives <ElementaryFunction::LOGARITHM_2_NEAR_1>.
    move.l d4,-[a7]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    move.w #ElementaryFunction::POWER_OF_2,-[a7]
    bra Finish

    ; The logarithm of 1 + a tiny rate is the rate.
    TinyRate:
    move.l d4,-[a7]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    move.w #ElementaryFunction::NATURAL_POWER,-[a7]
    Finish:
    bsr.w ClearUnderflow
    bsr.w ElementaryPackage
    movea.l a1,a0
    movea.l a4,a1
    bsr.w CopyExtended
    bra.w EndFunction
    NoInterest:
    moveq #ElementaryNan::INTEREST,d0
    bra.w EndWithNan
.endproc

;; Works out what payments of 1 in each period are worth now, for <ElementaryPackage>, which it ends: 1 less 1 + the
;; rate to the power of the negative number of periods, divided by the rate.
;; In: d1 = the rate's kind, d2 = the periods' kind, d4 = the address of the number of periods, d5 = the rate's address,
;;   a4 = X's address, a6 = the frame of <ElementaryCall>
;; Also: Annuity (INSIDEMAC2)
.proc AnnuityValue
    pea [NumberMinusOne,pc]
    move.l d5,-[a7]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    blt CompoundInterest::NoInterest
    bne RateAbove
    subq.b #1,d2
    beq ToZero
    tst.w d2
    bpl.w ReturnDivided
    ToMinusOne:
    bra.w ReturnMinusOne
    RateAbove:
    subq.b #1,d2
    bne HasPeriods
    ToZero:
    bra.w ReturnZero
    HasPeriods:
    subq.b #1,d1
    bgt FiniteRate
    blt InfiniteRate

    ; The result is the number of periods: without a rate, or endless ones.
    ToPeriods:
    movea.l a4,a1
    movea.l d4,a0
    bsr.w CopyExtended
    bra.w EndFunction
    InfiniteRate:
    tst.w d2
    bpl ToZero
    pea [NumberMinusOne,pc]
    move.l d4,-[a7]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    beq ToMinusOne
    bgt.w ReturnMinusZero
    bra.w ReturnMinusInfinity
    FiniteRate:
    tst.b d2
    bpl Work
    eor.w d2,d1
    bmi ToPeriods

    ; For ever: 1 divided by the rate.
    movea.l d5,a0
    lea [ElementaryCall::WORK_2,a6],a1
    bsr.w CopyExtended
    pea [a1]
    movea.l a4,a1
    lea [NumberOne,pc],a0
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    bra.w EndFunction
    Work:
    lea [ElementaryCall::WORK_2,a6],a1
    movea.l d5,a0
    bsr.w CopyExtended
    move.w [a1],d0
    bclr #15,d0
    cmpi.w #TINY_RATE,d0
    blt TinyRate
    pea [a1]
    move.w #ElementaryFunction::LOGARITHM_2_NEAR_1,-[a7]
    bsr.w ElementaryPackage ; The logarithm to base 2 of 1 + the rate.
    move.l d4,-[a7]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    bchg #7,[a1]
    cmpi.w #LARGE_POWER,[a1]
    blt Smaller
    movea.l d5,a0
    cmpi.w #LARGE_RATE,[a0]
    bge LargeRate
    Smaller:
    pea [a1]
    move.w #ElementaryFunction::POWER_OF_2_LESS_1,-[a7]
    bra DivideByRate
    TinyRate:
    move.l d4,-[a7]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    bchg #7,[a1]
    pea [a1]
    move.w #ElementaryFunction::NATURAL_POWER_LESS_1,-[a7]
    DivideByRate:
    bsr.w ElementaryPackage
    bchg #7,[a1]
    move.l d5,-[a7]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K

    ; The flags for the range are the result's.
    Finish:
    bsr.w ClearUnderflow
    bsr.w ClearOverflow
    movea.l a1,a0
    bsr.w ElementaryPackage::ClassOf
    subq.b #NumberClass::INFINITE,d0
    bne NotInfinite
    bsr.w RaiseOverflow
    bra ToResult
    NotInfinite:
    subq.b #NumberClass::NORMAL - NumberClass::INFINITE,d0
    beq ToResult
    bsr.w RaiseUnderflow
    ToResult:
    lea [ElementaryCall::WORK_2,a6],a0
    movea.l a4,a1
    bsr.w CopyExtended
    bra.w EndFunction

    ; With so large a rate, 1 more is nothing: it is the rate to the power of the negative number of periods less 1,
    ; with a minus.
    LargeRate:
    movea.l d5,a0
    bsr.w CopyExtended
    pea [a1]
    move.w #ElementaryFunction::LOGARITHM_2,-[a7]
    bsr.w ElementaryPackage
    lea [ElementaryCall::WORK_3,a6],a1
    movea.l d4,a0
    bsr.w CopyExtended
    pea [NumberOne,pc]
    pea [a1]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [a1]
    lea [ElementaryCall::WORK_2,a6],a1
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    bchg #7,[a1]
    pea [a1]
    move.w #ElementaryFunction::POWER_OF_2,-[a7]
    bsr.w ElementaryPackage
    bchg #7,[a1]
    bra Finish
.endproc

;; Works out X's sine for <ElementaryPackage>, which it ends. X is an angle in radians. D2 counts the right angles that
;; are taken off.
;; In: d1 = X's kind, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc TakeSine
    moveq #ElementaryNan::ANGLE,d0
    moveq #0,d2
    subq.b #1,d1
    beq.w EndFunction
    OfAngle:
    bmi.w EndWithNan
    bsr TakeRightAngles
    btst #0,d2
    bne OddQuarter
    bsr SineOfPart
    bra CheckHalf
    OddQuarter:
    bsr.w CosineOfPart
    CheckHalf:
    andi.w #3,d2
    subq.w #2,d2
    bmi Finish
    bchg #7,[a4]
    Finish:
    bsr.w ClearUnderflow
    bsr.w RaiseInexact
    pea [a4]
    pea [ElementaryCall::CLASS,a6]
    move.w #FloatOperation::CLASSIFY,-[a7]
    Trap FP68K
    move.w [ElementaryCall::CLASS,a6],d0
    bpl CheckClass
    neg.w d0
    CheckClass:
    subq.w #NumberClass::DENORMAL,d0
    bne Done
    bsr.w RaiseUnderflow
    Done:
    bra.w EndFunction
.endproc

;; Works out X's cosine for <ElementaryPackage>, which it ends: the sine of a right angle more.
;; In: d1 = X's kind, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc TakeCosine
    moveq #ElementaryNan::ANGLE,d0
    moveq #1,d2
    subq.b #1,d1
    bne TakeSine::OfAngle
    bra.w ReturnOne
.endproc

;; Takes right angles off X, so that it is from -1/4 to 1/4 of pi.
;; In: d2 = a number of right angles, a4 = X's address
;; Out: d0 = how many it took off, as the remainder gives them, a word; d2 = with those added
;; Keeps: d1, d3-d7, a0-a6
.proc TakeRightAngles
    pea [HalfPi,pc]
    pea [a4]
    move.w #FloatOperation::REMAINDER,-[a7]
    Trap FP68K
    add.w d0,d2
    rts
.endproc

;; Works out the sine of an X from -1/4 to 1/4 of pi: X less X cubed times a ratio of polynomials.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = 0, a word, a0-a2 = changed
;; Keeps: d1-d7, a3-a6
.proc SineOfPart
    lea [SinePolynomials,pc],a2
    bsr PolynomialRatio
    pea [a4]
    pea [a2]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a2]
    pea [a0]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a0]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    rts
.endproc

;; Multiplies what <PolynomialRatio> gives by X squared.
;; In: a2 = the two polynomials, a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = 0, a word, a0 = the result's address, <ElementaryCall::WORK_2>; a1 = after the polynomials, a2 = the
;;   address of X squared, <ElementaryCall::WORK_1>
;; Keeps: d1-d7, a3-a6
.proc RatioTimesSquare
    bsr PolynomialRatio
    pea [a2]
    pea [a0]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    rts
.endproc

;; Works out two polynomials of X squared, and divides the second by the first.
;; In: a2 = the two polynomials, a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = 0, a word, a0 = the result's address, <ElementaryCall::WORK_2>; a1 = after the polynomials, a2 = the
;;   address of X squared, <ElementaryCall::WORK_1>
;; Keeps: d1-d7, a3-a6
.proc PolynomialRatio
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    exg a1,a2
    lea [ElementaryCall::WORK_3,a6],a0
    bsr.w SolvePolynomial
    pea [a0]
    lea [ElementaryCall::WORK_2,a6],a0
    bsr.w SolvePolynomial
    pea [a0]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    rts
.endproc

;; Works out the cosine of an X from -1/4 to 1/4 of pi: 1, less half of X squared, and the fourth power of X times a
;; ratio of polynomials.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = 0, a word, a0-a2 = changed
;; Keeps: d1-d7, a3-a6
.proc CosineOfPart
    lea [CosinePolynomials,pc],a2
    bsr RatioTimesSquare
    pea [a2]
    pea [a0]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [OneQuarter,pc]
    pea [a2]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bgt Large
    pea [OneHalf,pc]
    pea [a2]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a2]
    pea [a0]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    movea.l a4,a1
    bsr.w CopyExtended
    pea [NumberOne,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    rts

    ; With an X above 1/2, that loses digits. With T as X less 1/2, half of X squared is T / 2 + T squared / 2 + 1/8.
    Large:
    bclr #7,[a4]
    pea [OneHalf,pc]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    pea [a0]
    movea.l a4,a0
    movea.l a2,a1
    bsr.w CopyExtended
    pea [OneHalf,pc]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    pea [a1]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    bchg #7,[a4]
    pea [SevenEighths,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    rts
.endproc

;; Works out X's tangent for <ElementaryPackage>, which it ends.
;; In: d1 = X's kind, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc TakeTangent
    moveq #ElementaryNan::ANGLE,d0
    moveq #0,d2
    subq.b #1,d1
    bmi.w EndWithNan
    beq.w EndFunction
    bsr.w TakeRightAngles
    bsr TangentOfPart
    ror.w #1,d2
    bcc Done

    ; In an odd quarter it is -1, divided by the tangent of the part.
    bchg #7,[a4]
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    lea [NumberOne,pc],a0
    movea.l a4,a1
    bsr.w CopyExtended
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    bsr.w TestDivision
    beq Done
    bchg #7,[a4]
    Done:
    bra.w TakeSine::Finish
.endproc

;; Works out the tangent of an X from -1/4 to 1/4 of pi: X, a third of X cubed, and the fifth power of X times a ratio
;; of polynomials.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0 = 0, a word, a0-a2 = changed
;; Keeps: d1-d7, a3-a6
.proc TangentOfPart
    lea [TangentPolynomials,pc],a2
    bsr.w RatioTimesSquare
    movea.l a4,a0
    lea [ElementaryCall::WORK_4,a6],a1
    bsr.w CopyExtended
    pea [a2]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    lea [ElementaryCall::WORK_2,a6],a0
    pea [a0]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [OneQuarter,pc]
    pea [a2]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bgt Large
    pea [NumberThree,pc]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [a1]
    pea [a0]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    bra AddToX

    ; With an X above 1/2 or below -1/2, X cubed is taken as X squared times X less 3/4, and 3/4 of X squared.
    Large:
    pea [a0]
    movea.l a4,a0
    lea [ElementaryCall::WORK_3,a6],a1
    bsr.w CopyExtended
    pea [ThreeQuarters,pc]
    pea [a1]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    pea [NumberThree,pc]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [a2]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [OneQuarter,pc]
    pea [a2]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a2]
    pea [a1]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    movea.l a1,a0
    AddToX:
    pea [a0]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    rts
.endproc

;; Works out the angle that has X as its tangent, for <ElementaryPackage>, which it ends.
;; In: d1 = X's kind, a4 = X's address, a6 = the frame of <ElementaryCall>
.proc TakeArcTangent
    subq.b #1,d1
    bge NotInfinite
    lea [HalfPi,pc],a0
    movea.l a4,a1
    bsr.w CopyExtended
    clr.b d1 ; Leaves the sign.
    or.w d1,[a4]
    bra Done
    NotInfinite:
    bne Finite
    Done:
    bra.w EndFunction
    Finite:
    bclr #7,[a4]
    bsr ArcTangentOfPart
    clr.b d1
    or.w d1,[a4]
    bra.w TakeSine::Finish
.endproc

;; Works out the angle that has X, which is above 0, as its tangent. For an X above 1 it works with 1 / X, and takes
;; that angle from a right one. A tangent above that of 15 degrees is turned back by 30 degrees first.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
;; Out: d0, d2 = changed, a0-a2 = changed
;; Keeps: d1, d3-d7, a3-a6
.proc ArcTangentOfPart
    moveq #0,d2
    pea [NumberOne,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bls AtMostOne
    moveq #-1,d2
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [a1]
    lea [NumberOne,pc],a0
    movea.l a4,a1
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    AtMostOne:
    move.l [a4]+,-[a7] ; Keeps this tangent on the stack.
    move.l [a4]+,-[a7]
    move.w [a4],-[a7]
    subq.l #8,a4
    pea [FifteenDegrees,pc]
    pea [a4]
    move.w #FloatOperation::COMPARE,-[a7]
    Trap FP68K
    bgt Turn

    ; What the angle is less than its tangent: the tangent times a ratio of polynomials.
    lea [ArcTangentPolynomials,pc],a2
    bsr.w PolynomialRatio
    pea [a0]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    bra.w TakeFromTangent
    Turn:
    movea.l a4,a0
    lea [ElementaryCall::WORK_1,a6],a1
    bsr.w CopyExtended
    pea [RootOfThird,pc]
    pea [a1]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [a1]
    lea [NumberOne,pc],a0
    lea [ElementaryCall::WORK_3,a6],a1
    bsr.w CopyExtended
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [NumberOne,pc]
    pea [a1]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [NumberOne,pc]
    pea [ElementaryCall::WORK_1,a6]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [RootOfThird,pc]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K
    movea.l a4,a0
    lea [ElementaryCall::WORK_4,a6],a1
    bsr.w CopyExtended
    pea [ElementaryCall::WORK_1,a6]
    pea [a4]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    pea [ElementaryCall::WORK_3,a6]
    pea [a1]
    move.w #FloatOperation::DIVIDE,-[a7]
    Trap FP68K
    lea [ArcTangentPolynomials,pc],a2
    bsr.w PolynomialRatio
    pea [a0]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [ThirtyDegreesLess,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    pea [ElementaryCall::WORK_4,a6]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    TakeFromTangent:
    lea [ElementaryCall::WORK_1 + Extended::FRACTION_LOW + 2,a6],a1
    move.w [a7]+,[a1]
    move.l [a7]+,-[a1]
    move.l [a7]+,-[a1]
    pea [a1]
    pea [a4]
    move.w #FloatOperation::SUBTRACT,-[a7]
    Trap FP68K

    ; The angle with a minus is there: it is right for a right angle less it.
    tst.w d2
    bne FromRightAngle
    bchg #7,[a4]
    rts
    FromRightAngle:
    pea [HalfPi,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    rts
.endproc

;; Works out the next random number for <ElementaryPackage>, which it ends: X times <RandomFactor>, divided by
;; <RandomModulus>, of which the remainder is the result. X is a whole number from 1 to that divisor less 1.
;; In: a4 = X's address, a6 = the frame of <ElementaryCall>
.proc NextRandom
    pea [RandomFactor,pc]
    pea [a4]
    move.w #FloatOperation::MULTIPLY,-[a7]
    Trap FP68K
    pea [RandomModulus,pc]
    pea [a4]
    move.w #FloatOperation::REMAINDER,-[a7]
    Trap FP68K
    tst.b [a4]
    bpl Done
    pea [RandomModulus,pc]
    pea [a4]
    clr.w -[a7] ; <FloatOperation::ADD>
    Trap FP68K
    Done:
    bra.w EndFunction
.endproc

;; The upper polynomial of <LogarithmNearOne>, for <SolvePolynomial>.
LogarithmAbove:
    .dbyt 5
    FloatNumber $3FF6, $B94646AF, $F6CE3BFF ; 0.00282706475988024
    FloatNumber $3FF9, $94F43221, $4D61FBEB ; 0.018182847891165
    FloatNumber $3FFB, $DC978903, $D9447893 ; 0.107710905485108
    FloatNumber $3FFF, $9F9E3946, $57CA1D05 ; 1.24701610502923
    FloatNumber $C001, $CD6BC53A, $46ECDC9A ; -6.41940556890713
    FloatNumber $4001, $B48397E7, $BAE6FCE0 ; 5.64106364497931

;; The lower polynomial of <LogarithmNearOne>.
LogarithmBelow:
    .dbyt 2
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $C000, $B81835C3, $CE0A5E1D ; -2.87647766229217
    FloatNumber $3FFF, $FA3EDF0E, $DDF41A96 ; 1.95504368043831

;; The polynomial of <PowerLessOne> for the part's odd powers, without one of the part's factors.
PowerOdd:
    .dbyt 3
    FloatNumber $BFEE, $FF8890C8, $1B209B79 ; -1.52309810634178e-05
    FloatNumber $3FF9, $DA5C84EF, $B813272F ; 0.0266554447569
    FloatNumber $4003, $97D3BAEA, $F80FFD45 ; 18.9783838612511
    FloatNumber $4009, $AB8671A1, $95BEFF0C ; 1372.20137099502

;; The polynomial of <PowerLessOne> for the part's even powers.
PowerEven:
    .dbyt 2
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $4006, $D5487002, $984B5AB4 ; 213.282959139043
    FloatNumber $400A, $F775612E, $96B70780 ; 3959.3362260711

;; The number 1.
NumberOne:
    FloatNumber $3FFF, $80000000, $00000000 ; 1

;; The number -1.
NumberMinusOne:
    FloatNumber $BFFF, $80000000, $00000000 ; -1

;; The number 0.
NumberZero:
    FloatNumber $0000, $00000000, $00000000 ; 0

;; The number 0 with a minus.
NumberMinusZero:
    FloatNumber $8000, $00000000, $00000000 ; negative 0

;; The number 2.
NumberTwo:
    FloatNumber $4000, $80000000, $00000000 ; 2

;; The largest power of two that <FloatOperation::SCALE> takes: 32767.
LargestScale:
    FloatNumber $400D, $FFFE0000, $00000000 ; 32767

;; Infinity.
PlusInfinity:
    FloatNumber $7FFF, $00000000, $00000000 ; infinity

;; Infinity with a minus.
MinusInfinity:
    FloatNumber $FFFF, $00000000, $00000000 ; negative infinity

;; The number 3.
NumberThree:
    FloatNumber $4000, $C0000000, $00000000 ; 3

;; A quarter.
OneQuarter:
    FloatNumber $3FFD, $80000000, $00000000 ; 0.25

;; A half.
OneHalf:
    FloatNumber $3FFE, $80000000, $00000000 ; 0.5

;; Three quarters.
ThreeQuarters:
    FloatNumber $3FFE, $C0000000, $00000000 ; 0.75

;; Seven eighths.
SevenEighths:
    FloatNumber $3FFE, $E0000000, $00000000 ; 0.875

;; Half of pi.
HalfPi:
    FloatNumber $3FFF, $C90FDAA2, $2168C235 ; 1.5707963267949

;; A quarter of pi. Nothing uses it.
QuarterPi:
    FloatNumber $3FFE, $C90FDAA2, $2168C235 ; 0.785398163397448

;; What <NextRandom> multiplies by: 16807, 7 to the fifth power.
RandomFactor:
    FloatNumber $400D, $834E0000, $00000000 ; 16807

;; What <NextRandom> divides by: 2 to the 31st power, less 1.
RandomModulus:
    FloatNumber $401D, $FFFFFFFE, $00000000 ; 2147483647

;; The square root of 2.
RootOfTwo:
    FloatNumber $3FFF, $B504F333, $F9DE6484 ; 1.4142135623731

;; The square root of 1/2.
RootOfHalf:
    FloatNumber $3FFE, $B504F333, $F9DE6484 ; 0.707106781186548

;; e, the base of natural logarithms. Nothing uses it.
NaturalBase:
    FloatNumber $4000, $ADF85458, $A2BB4A9B ; 2.71828182845905

;; The natural logarithm of 2.
LogarithmOfTwo:
    FloatNumber $3FFE, $B17217F7, $D1CF79AC ; 0.693147180559945

;; The tangent of 30 degrees: the square root of 1/3.
RootOfThird:
    FloatNumber $3FFE, $93CD3A2C, $8198E26A ; 0.577350269189626

;; The tangent of 30 degrees, less the angle: what <ArcTangentOfPart> takes for that angle.
ThirtyDegreesLess:
    FloatNumber $3FFA, $DC2A86B1, $5FDB6462 ; 0.0537514935913269

;; The tangent of 15 degrees.
FifteenDegrees:
    FloatNumber $3FFD, $8930A2F4, $F66AB18A ; 0.267949192431123

;; The two polynomials of <SineOfPart>, for <PolynomialRatio>: first the one below, then the one above.
SinePolynomials:
    .dbyt 3
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $4007, $88D8B844, $A6A85A30 ; 273.693123418213
    FloatNumber $400E, $8A158A49, $09792320 ; 35349.5401769562
    FloatNumber $4013, $FAA9FE26, $FE63F22B ; 2053439.7690399
    .dbyt 3
    FloatNumber $BFFE, $C25086AE, $43F5CBF5 ; -0.759041230721741
    FloatNumber $4006, $9E76EC66, $BEE76BA2 ; 158.464544698341
    FloatNumber $C00C, $AF51A1D6, $C4C4AA01 ; -11220.4080458398
    FloatNumber $4011, $A71BFEC4, $A997F6CE ; 342239.96150665

;; The two polynomials of <CosineOfPart>.
CosinePolynomials:
    .dbyt 3
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $4007, $A6D96A95, $FBDF9685 ; 333.698565242753
    FloatNumber $400E, $C7A7EA65, $E85D156B ; 51111.9156174876
    FloatNumber $4014, $D26E871C, $7B1752B2 ; 3447713.77781331
    .dbyt 3
    FloatNumber $BFFB, $D57E18D7, $A6F6D758 ; -0.104244417267974
    FloatNumber $4003, $E364937E, $32B3D072 ; 28.4241094454978
    FloatNumber $C00A, $A62D4056, $586BC045 ; -2658.82820734538
    FloatNumber $4010, $8C49AF68, $520F8C7A ; 143654.740742221

;; The two polynomials of <TangentOfPart>.
TangentPolynomials:
    .dbyt 3
    FloatNumber $BFFF, $80000000, $00000000 ; -1
    FloatNumber $4005, $B5130324, $83C00955 ; 90.5371333514049
    FloatNumber $C009, $D1FFB242, $5762E0CF ; -1679.99051014965
    FloatNumber $400A, $E1909309, $937666AB ; 3609.03589780428
    .dbyt 3
    FloatNumber $BFE9, $B1FC3363, $D79B2838 ; -3.31523193324547e-07
    FloatNumber $3FFD, $AA9D71D8, $3EC74CD1 ; 0.333232457778094
    FloatNumber $C003, $E9CD8E24, $B9657DBB ; -29.2253687733725
    FloatNumber $4007, $F09A3670, $9D4B1836 ; 481.204786373905

;; The two polynomials of <ArcTangentOfPart>.
ArcTangentPolynomials:
    .dbyt 4
    FloatNumber $3FFF, $98D31EAE, $2AFA5DAD ; 1.1939428663663
    FloatNumber $4003, $8F794CD8, $B3CDEFD9 ; 17.9342286043045
    FloatNumber $4005, $8E37ED85, $70B8B368 ; 71.1092340183353
    FloatNumber $4005, $CDA4BEA1, $AC59F3B8 ; 102.821766903199
    FloatNumber $4004, $C4059C55, $4CF0C656 ; 49.0054791763507
    .dbyt 4
    FloatNumber $3FFF, $80000000, $00000000 ; 1
    FloatNumber $4002, $A23B6C13, $1F920E30 ; 10.1395073649411
    FloatNumber $4003, $C3C8593D, $FA3A486F ; 24.4728264657963
    FloatNumber $4003, $82AE6838, $DDF5D945 ; 16.3351597254502
    FloatNumber $0000, $00000000, $00000000 ; 0
