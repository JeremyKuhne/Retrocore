; retrocore: style=strict
;; Constants and names of SANE, tool set 10.

; SANE.

.if ROM_VERSION = 3
;; The version of SANE: 3.0.
SANE_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of SANE: 1.0.
SANE_VERSION = $0100
.else
;; The version of SANE: 2.0.
SANE_VERSION = $0200
.endif

;; SANE's number, for <SetWAP>.
SANE_TOOLS = 10

;; The high byte of an opword for each format: extended, 80 bits.
FORMAT_EXTENDED = 0

;; The format of a double, 64 bits.
FORMAT_DOUBLE = 1

;; The format of a single, 32 bits.
FORMAT_SINGLE = 2

;; The format of a long integer, 32 bits.
FORMAT_LONG = 3

;; The format of an integer, 16 bits.
FORMAT_INTEGER = 4

;; The format of a comp, a 64-bit integer.
FORMAT_COMP = 5

;; A format for work in the ROM only, with 96 bits of significand.
FORMAT_LONG_WORK = 7

;; The operation of an addition.
OPERATION_ADD = $00

;; The operation of a subtraction.
OPERATION_SUBTRACT = $02

;; The operation of a multiplication.
OPERATION_MULTIPLY = $04

;; The operation of a division.
OPERATION_DIVIDE = $06

;; The operation of a comparison that takes NaNs.
OPERATION_COMPARE = $08

;; The operation of a comparison for which a NaN is invalid.
OPERATION_COMPARE_ORDERED = $0A

;; The operation of a remainder.
OPERATION_REMAINDER = $0C

;; The operation of a conversion to an extended number.
OPERATION_TO_EXTENDED = $0E

;; The operation of a conversion from an extended number.
OPERATION_FROM_EXTENDED = $10

;; The operation that rounds to an integer.
OPERATION_ROUND = $14

;; The operation that multiplies by a power of two.
OPERATION_SCALE = $18

;; The operation that finds the exponent of a number.
OPERATION_LOGB = $1A

;; The operation that finds the class of a number.
OPERATION_CLASSIFY = $1C

;; The operation that finds the next number of a format.
OPERATION_NEXT_AFTER = $1E

;; The operation that sets the environment.
OPERATION_SET_ENVIRONMENT = $01

;; The operation that gets the environment.
OPERATION_GET_ENVIRONMENT = $03

;; The operation that changes a number's sign.
OPERATION_NEGATE = $0D

;; The operation that makes a number positive.
OPERATION_ABSOLUTE = $0F

;; The operation that sets exceptions.
OPERATION_SET_EXCEPTION = $15

;; The operation that keeps the environment and starts with the default one.
OPERATION_PROCEDURE_ENTRY = $17

;; The operation that restores the environment.
OPERATION_PROCEDURE_EXIT = $19

;; The operation that tests exceptions.
OPERATION_TEST_EXCEPTION = $1B

;; The exception of an invalid operation.
EXCEPTION_INVALID = %00000001

;; The exception of a result too small for its format.
EXCEPTION_UNDERFLOW = %00000010

;; The exception of a result too large for its format.
EXCEPTION_OVERFLOW = %00000100

;; The exception of a division by zero.
EXCEPTION_DIVIDE_BY_ZERO = %00001000

;; The exception of a rounded result.
EXCEPTION_INEXACT = %00010000

;; All the exceptions.
ALL_EXCEPTIONS = %00011111

;; The bits of <Environment> for the rounding direction. 0 rounds to the nearest number.
ROUNDING_DIRECTION = $C000

;; The rounding direction toward minus infinity.
ROUNDING_DOWNWARD = $8000

;; The rounding direction toward 0.
ROUNDING_TOWARD_ZERO = $C000

;; The bits of <Environment> for the rounding precision.
ROUNDING_PRECISION = $00C0

;; The kind of an unpacked zero.
KIND_ZERO = $FFFF

;; The kind of an unpacked infinity.
KIND_INFINITY = $FFFE

;; The kind of an unpacked quiet NaN.
KIND_NAN = $FFFD

;; The class of a zero, as a byte.
CLASS_ZERO = KIND_ZERO & $FF

;; The class of an infinity, as a byte.
CLASS_INFINITY = KIND_INFINITY & $FF

;; The class of a number with a full significand.
CLASS_NORMAL = 0

;; The class of a number too small for a full significand.
CLASS_DENORMALIZED = 1

;; The bit of a NaN's first word that makes it quiet.
QUIET_NAN = $4000

;; The highest word of a NaN for an invalid square root.
NAN_SQUARE_ROOT = QUIET_NAN | 1

;; The highest word of a NaN for an invalid addition.
NAN_ADD = QUIET_NAN | 2

;; The highest word of a NaN for an invalid division.
NAN_DIVIDE = QUIET_NAN | 4

;; The highest word of a NaN for an invalid multiplication.
NAN_MULTIPLY = QUIET_NAN | 8

;; The highest word of a NaN for an invalid remainder.
NAN_REMAINDER = QUIET_NAN | 9

;; The highest word of a NaN for decimal digits that do not fit.
NAN_DECIMAL = QUIET_NAN | 17

.if ROM_VERSION = 3
;; The highest word of the NaN that comes from a comp's.
NAN_COMP = QUIET_NAN | 20
.else
;; The highest word of the NaN that comes from a comp's. The Apple Numerics Manual has the code 20 for it.
NAN_COMP = QUIET_NAN | 22
.endif

.if ROM_VERSION = 3
;; The highest word of the NaN for a NaN with the code 0.
NAN_ZERO_CODE = QUIET_NAN | 21
.else
;; The highest word of the NaN for a NaN with the code 0. The Apple Numerics Manual has the code 21 for it.
NAN_ZERO_CODE = QUIET_NAN | 23
.endif

;; The NaN code of an invalid argument of a trigonometric function.
NAN_CODE_TRIGONOMETRIC = $21

;; The NaN code of an invalid argument of a logarithm.
NAN_CODE_LOGARITHM = $24

;; The NaN code of invalid arguments of a power.
NAN_CODE_POWER = $25

;; The NaN code of invalid arguments of <Compound> and <Annuity>.
NAN_CODE_FINANCIAL = $26

;; The exponent of an infinity and of a NaN in an extended number.
EXTENDED_GREATEST_EXPONENT = $7FFF

;; What a comparison returns in X for a source greater than the destination.
RELATION_GREATER = $4040

;; What it returns for a source less than the destination.
RELATION_LESS = $8080

;; What it returns for equal numbers.
RELATION_EQUAL = $0002

;; What it returns for a NaN.
RELATION_UNORDERED = $0101

;; The style of a decform record for one digit before the point, and an exponent.
DECFORM_FLOATING = 0

;; The style of a decform record for a count of digits after the point.
DECFORM_FIXED = 1

;; The offset of the exponent in a decimal record. The sign is at 0.
DECIMAL_EXPONENT = 2

;; The offset of the count of digits in a decimal record. The digits follow.
DECIMAL_LENGTH = 4

;; The most digits in a decimal record.
DECIMAL_MOST_DIGITS = 28

;; The most characters in the string of <FormatDecimal>.
MOST_CHARACTERS = 80

;; The bit of a letter that is clear in upper case.
LOWER_CASE_BIT = %00100000

;; Log10 of 2, with 17 bits of fraction.
LOG_10_OF_2 = $9A1F

;; The argument flag of a function with two arguments.
TWO_ARGUMENTS = $80

;; The argument flags of a function with three arguments.
THREE_ARGUMENTS = $C0

;; The function that raises to an integer power, for <FunctionIndex>.
FUNCTION_INTEGER_POWER = $08

;; The function that finds the base-2 logarithm, as an opword.
FUNCTION_LOG_2 = $02

;; The function that finds the base-2 logarithm of 1 + x, as an opword.
FUNCTION_LOG_2_PLUS_1 = $06

;; The function that raises 2 to a power, as an opword.
FUNCTION_EXP_2 = $0A

;; The function that raises e to a power less 1, as an opword.
FUNCTION_EXP_LESS_1 = $0C

;; The function that raises 2 to a power less 1, as an opword.
FUNCTION_EXP_2_LESS_1 = $0E

;; The numbers that name an operand for the calls of <ElementaryCalls>, as offsets into <OperandPlaces>.
;; The result and first argument, <ArgumentX>.
OPERAND_X = $00

;; The operand number of the second argument, <ArgumentY>.
OPERAND_Y = $02

;; The operand number of the third argument or the copy of the first, <ArgumentRate>.
OPERAND_RATE = $04

;; The operand number of the integer <IntegerPower>.
OPERAND_INTEGER = $06

;; The operand number of the word <PolynomialPlace>.
OPERAND_POLYNOMIAL = $08

;; The operand number of the integer <ScalePower>.
OPERAND_SCALE = $0A

;; The operand number of the number <Term1>.
OPERAND_TERM_1 = $0C

;; The operand number of the number <Term2>.
OPERAND_TERM_2 = $0E

;; The operand number of the number <Term3>.
OPERAND_TERM_3 = $10

;; The operand number of the number <Term4>.
OPERAND_TERM_4 = $12

;; The operand number of a constant: the numerator for log2(1 + x).
OPERAND_LOG_NUMERATOR = $14

;; The operand number of a constant: the denominator for log2(1 + x).
OPERAND_LOG_DENOMINATOR = $16

;; The operand number of a constant: the numerator for 2^x - 1.
OPERAND_EXP_NUMERATOR = $18

;; The operand number of a constant: the denominator for 2^x - 1.
OPERAND_EXP_DENOMINATOR = $1A

;; The operand number of the constant 1.
OPERAND_ONE = $1C

;; The operand number of the constant -1.
OPERAND_MINUS_ONE = $1E

;; The operand number of the constant 2.
OPERAND_TWO = $20

;; The operand number of the constant 3.
OPERAND_THREE = $22

;; The operand number of the constant 32,767.
OPERAND_GREATEST_SCALE = $24

;; The operand number of a constant: the square root of 2.
OPERAND_ROOT_2 = $26

;; The operand number of the constant 1/2.
OPERAND_HALF = $28

;; The operand number of a constant: the square root of 1/2.
OPERAND_ROOT_HALF = $2A

;; The operand number of the constant 1/4.
OPERAND_QUARTER = $2C

;; The operand number of the constant 3/4.
OPERAND_THREE_QUARTERS = $2E

;; The operand number of the constant 7/8.
OPERAND_SEVEN_EIGHTHS = $30

;; The operand number of a constant: pi/2.
OPERAND_HALF_PI = $32

;; The operand number of a constant: pi/4.
OPERAND_QUARTER_PI = $34

;; The operand number of a constant: the base of natural logarithms.
OPERAND_E = $36

;; The operand number of a constant: the natural logarithm of 2.
OPERAND_LN_2 = $38

;; The operand number of the constant 0.
OPERAND_ZERO = $3A

;; The operand number of the constant -0.
OPERAND_MINUS_ZERO = $3C

;; The operand number of a constant: infinity.
OPERAND_INFINITY = $3E

;; The operand number of a constant: minus infinity.
OPERAND_MINUS_INFINITY = $40

;; The operand number of a constant: the denominator for the sine.
OPERAND_SINE_DENOMINATOR = $42

;; The operand number of a constant: the numerator for the sine.
OPERAND_SINE_NUMERATOR = $44

;; The operand number of a constant: the denominator for the cosine.
OPERAND_COSINE_DENOMINATOR = $46

;; The operand number of a constant: the numerator for the cosine.
OPERAND_COSINE_NUMERATOR = $48

;; The operand number of a constant: the denominator for the tangent.
OPERAND_TANGENT_DENOMINATOR = $4A

;; The operand number of a constant: the numerator for the tangent.
OPERAND_TANGENT_NUMERATOR = $4C

;; The operand number of a constant: the denominator for the arctangent.
OPERAND_ARC_DENOMINATOR = $4E

;; The operand number of a constant: the numerator for the arctangent.
OPERAND_ARC_NUMERATOR = $50

;; The operand number of a constant: the tangent of 30 degrees.
OPERAND_TANGENT_30 = $52

;; The operand number of a constant: the tangent of 30 degrees less pi/6.
OPERAND_ARC_CORRECTION = $54

;; The operand number of a constant: the tangent of 15 degrees.
OPERAND_TANGENT_15 = $56

;; The operand number of the constant 16,807.
OPERAND_RANDOM_MULTIPLIER = $58

;; The operand number of the constant 2^31 - 1.
OPERAND_RANDOM_MODULUS = $5A

;; The operand number of the word <TestedExceptions>.
OPERAND_EXCEPTIONS = $5C

;; The operand number of the word <CallerEnvironment>.
OPERAND_CALLER_ENVIRONMENT = $5E

;; The operand number of the word <KeptEnvironment>.
OPERAND_KEPT_ENVIRONMENT = $60

;; The operand number of the number <PowerPart>.
OPERAND_POWER_PART = $62

;; The bit of <FunctionIndex> for a base of 2.
FUNCTION_BASE_2 = %00000001

;; The bit of <FunctionIndex> for the logarithms of 1 + x.
FUNCTION_PLUS_1 = %00000010

; SANE's direct page while an elementary function runs. The function calls the arithmetic for each step, and that
; uses $00-$61, $72-$7B and $8C-$95 for extended numbers.

;; The function: half its opword.
FunctionIndex = $62

;; <TWO_ARGUMENTS> and <THREE_ARGUMENTS>.
ArgumentFlags = $63

;; Exceptions for the calls that test and set them.
TestedExceptions = $64

;; The program's environment.
CallerEnvironment = $66

;; The place where the arithmetic keeps the program's environment.
KeptEnvironment = $68

;; The class of the second argument.
ClassOfY = $6A

;; Its sign, in bit 7.
SignOfY = $6B

;; The class of the first argument, or of the rate.
ClassOfX = $6C

;; Its sign, in bit 7.
SignOfX = $6D

;; The code of a NaN result.
NanCode = $6E

;; The sign of a NaN result: not 0 for minus.
NanSign = $6F

;; The integer power of <PowerOfInteger>.
IntegerPower = $70

;; The address of a number, for a call. The low byte also holds an operation.
ValuePlace = $7C

;; The address of another number, or of a polynomial.
OtherPlace = $7F

;; The first argument, and the result.
ArgumentX = $82

;; The second argument.
ArgumentY = $96

;; The rate of <Compound> and <Annuity>. For the others a copy of the first argument.
ArgumentRate = $A0

;; The address of the first argument in the program, where the result goes.
ArgumentAddress = $AA

;; The address of another argument.
OtherAddress = $AD

;; The bytes from <ClassOfY> to <SignOfX> as they were before the call.
KeptClasses = $B0

;; The logarithm or the power inside another function.
PowerPart = $B4

;; The operand number of a polynomial, or the environment.
PolynomialPlace = $C3

;; A power of two, for a scale.
ScalePower = $C5

;; A number in work.
Term1 = $C7

;; Another.
Term2 = $D1

;; Another.
Term3 = $DB

;; Another.
Term4 = $E5

;; The address of the number that a polynomial or a scale works on. <SANEElems816> has the return addresses here
;; before.
ChangedPlace = $EF

;; The bits of an integer power still to do.
PowerLeft = $F2

;; The quarter turns of an angle, or what an arctangent still has to do.
TurnQuarter = $F4

; SANE's direct page while the arithmetic runs. The program sees it up to PendingY when a halt occurs. An unpacked
; number has a kind, a sign, an exponent, its significand from the highest word down, and the offset of the
; significand's last word that is not 0.

;; The return addresses of the call to the tool set, and of the program's.
SaneReturns = $00

;; The program's direct page.
CallerDirectPage = $06

;; The program's data bank, in both bytes.
CallerDataBank = $08

;; The opword of the call: the operation in the low byte, and formats in the high byte.
Opword = $0A

;; "C": the address of the number that the operation changes, or of the decform record.
DestinationAddress = $0C

;; "B": the address of the number that the operation reads.
SourceAddress = $10

;; "A": the address of the decimal record.
DecimalAddress = $14

;; The address of the program's halt handler, or 0.
HaltVector = $18

;; The environment word: the rounding direction, the exceptions so far, the rounding precision and the halts.
Environment = $1C

;; The exceptions of this call.
PendingExceptions = $1E

;; What the call returns in X. Its high byte is also the low byte of Y.
PendingX = $20

;; The high byte of what the call returns in Y.
PendingY = $22

;; A word that means something else in each routine.
Scratch0 = $24

;; Another.
Scratch1 = $26

;; Another.
Scratch2 = $28

;; Another.
Scratch3 = $2A

;; Another.
Scratch4 = $2C

;; The format of the number in work, times 2: <FORMAT_EXTENDED> and the others.
Format = $2E

;; The format of the destination, times 2.
DestinationFormat = $30

;; The source's format during a start, and the format that sets the precision during rounding.
KeptFormat = $32

;; The offset of the last word that an addition or a multiplication may keep.
LongestLast = $34

;; The operation: the low 5 bits of the opword.
Operation = $36

;; Always 0 here, for additions of a carry alone.
Zero = $38

;; The kind of the destination's number: <KIND_ZERO> and the others, or 0 or 1 for a number.
DestinationKind = $3A

;; Its sign: 1 for minus.
DestinationSign = $3C

;; Its exponent, with <EXTENDED_EXPONENT_BIAS> added.
DestinationExponent = $3E

;; The offset of its last word that is not 0, or a negative number.
DestinationLast = $42

;; The kind of the source's number.
SourceKind = $44

;; Its sign.
SourceSign = $46

;; Its exponent.
SourceExponent = $48

;; The offset of its last word that is not 0.
SourceLast = $4C

;; The kind of the result.
ResultKind = $4E

;; Its sign.
ResultSign = $50

;; Its exponent.
ResultExponent = $52

;; The offset of its last word that is not 0.
ResultLast = $56

;; The destination's significand.
DestinationSignificand = $58

;; The source's significand.
SourceSignificand = $72

;; The result's significand.
ResultSignificand = $8C

;; The count of decimal digits.
DigitCount = $A6

;; The guess at a number's exponent for the base 10.
DecimalExponent = $A8

;; The power of ten that a number needs.
PowerOfTen = $AA

;; The style of the decform record: <DECFORM_FLOATING> or <DECFORM_FIXED>.
DecformStyle = $AC

;; The digits that the decform record asks for.
DecformDigits = $AE

;; The number of a decimal conversion, while a power of ten is made: its kind.
KeptKind = $B0

;; Its sign.
KeptSign = $B2

;; Its exponent.
KeptExponent = $B4

;; The offset of its last word.
KeptLast = $B8

;; The power of ten as far as it goes: its kind.
PowerKind = $BA

;; Its sign.
PowerSign = $BC

;; Its exponent. Shifts use this for their count.
PowerExponent = $BE

;; The offset of its last word.
PowerLast = $C2

;; The significand of the number.
KeptSignificand = $C4

;; The significand of the power.
PowerSignificand = $DE
