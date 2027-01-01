; rom: $1AE7-$4764 sha256=d78241792551e8828ab67e7f83a2496b9db8ade91104ac2996de403839e6d3a2
; bank: $FC
; a16: $1B4E-$28B5
; a16: $29AF-$2A3F
; a16: $2BC0-$317B
; a16: $3836-$3838
; a16: $38BF-$38C5
; a16: $39D4-$39D6
; a16: $3CBF-$3CCE
; a16: $3DFC-$3E0B
; a16: $4167-$4169
; i16: $1B2C-$27AA
; i16: $29FB-$29FD
; i16: $2C2B-$31C5
; i16: $3462-$347E
; i16: $392A-$3956
; i16: $39BF-$39C1
; i16: $3A52-$3A54
; i16: $3AC0-$3AC2
; i16: $3F94-$3F96
; data: $1AE7-$1B16
; data: $1B61-$1BE6
; data: $1CB8-$1CF7
; data: $2CDD-$2D86
; data: $3751-$375A
; data: $3814-$3824
; data: $38D6-$38F7
; data: $4188-$44ED
;; The names of the Apple IIgs's Sane, ROM 03, $1AE7-$4764
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The style of a decform record for one digit before the point, and an exponent.
DECFORM_FLOATING = 0

;; The high byte of an opword for each format: extended, 80 bits.
FORMAT_EXTENDED = 0

;; The style of a decform record for a count of digits after the point.
DECFORM_FIXED = 1

;; What it returns for equal numbers.
RELATION_EQUAL = 2

;; The most characters in the string of <FormatDecimal>.
MOST_CHARACTERS = 80

;; The argument flag of a function with two arguments.
TWO_ARGUMENTS = 128

;; The argument flags of a function with three arguments.
THREE_ARGUMENTS = 192

;; Inherit: <Apple2gsToolbox:TOOL_SET_WAP>
TOOL_SET_WAP = 3329

;; Inherit: <Apple2gsToolbox:EXTENDED_EXPONENT_BIAS>
EXTENDED_EXPONENT_BIAS = 16383

;; What a comparison returns in X for a source greater than the destination.
RELATION_GREATER = 16448

;; What it returns for a source less than the destination.
RELATION_LESS = 32896

;; The kind of an unpacked zero.
KIND_ZERO = 65535

;; The bank that the code runs in, for the addresses that need it.
FIRMWARE_BANK = 16515072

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

.scope BinaryToDecimal

;; The offset after the last digit in the record; the bits of a word before that; the power of ten for
;; <ScaleByTen>.
LastPlace = $24

.endscope

.scope CompareNumbers

;; The destination's rank; then the last word of the longer number.
Rank = $24

.endscope

.scope DecimalToBinary

;; The offset of a digit in the record; the power of ten for <ScaleByTen>.
DigitPlace = $24

.endscope

.scope DivideNumbers

;; The last 16 bits of the quotient.
QuotientBits = $24

.endscope

.scope FindRemainder

;; The last bits of the quotient, with one for the rounding.
QuotientBits = $24

.endscope

.scope FindSquareRoot

;; The bit of the root in work.
RootBit = $24

.endscope

.scope GetPowerOfTen

;; The power, times 2.
TwicePower = $24

.endscope

.scope GuessExponent

;; Log10(2).
Factor = $24

.endscope

.scope MultiplyNumbers

;; A word of the source.
SourceWord = $24

.endscope

.scope RoundResult

;; Not 0 for a rest of a half or more.
HalfBit = $24

.endscope

.scope RoundToInteger

;; Not 0 for a fraction of a half or more.
HalfBit = $24

.endscope

.scope ScaleByTen

;; The power of ten, with its sign.
Power = $24

.endscope


;; A word that means something else in each routine.
Scratch0 = $24

.scope AddNumbers

;; The offset of the last word to keep of the smaller number.
LastWord = $26

.endscope

.scope BinaryToDecimal continued

;; The bits still to do.
BitsLeft = $26

.endscope

.scope DecimalToBinary continued

;; The offset of the last digit.
LastDigit = $26

.endscope

.scope DivideNumbers continued

;; The whole words of the quotient still to find.
WordsLeft = $26

.endscope

.scope GuessExponent continued

;; The exponent for the base 2, and a copy for its sign.
BinaryExponent = $26

.endscope

.scope MultiplyNumbers continued

;; Half the offset of the product's last word.
LongestShift = $26

.endscope

.scope RoundResult continued

;; Not 0 for an odd last bit.
OddBit = $26

.endscope

.scope RoundToInteger continued

;; Not 0 for an odd integer.
OddBit = $26

.endscope


;; Another.
Scratch1 = $26

.scope ShiftResultDown

;; The offset of the last word to keep.
LastWord = $26

.endscope

.scope BinaryToDecimal continued

;; The words of the decimal number, less one.
LastPair = $28

.endscope

.scope DecimalToBinary continued

;; Bit 15 is 1 when a word has its four digits.
NanBits = $28

.endscope

.scope DivideNumbers continued

;; The bits of the last word.
BitsLeft = $28

.endscope

.scope RoundResult continued

;; Not 0 for bits below the half.
LowRest = $28

.endscope


;; Another.
Scratch2 = $28

.scope ShiftResultDown continued

;; The bits that go into the highest word.
HighWord = $28

.endscope

.scope BinaryToDecimal continued

;; The bits of the last word, less one.
LastBits = $2A

.endscope

.scope FindRemainder continued

;; The last bits of the rounded quotient.
Quotient = $2A

.endscope

.scope GuessExponent continued

;; The highest word of the significand.
Fraction = $2A

.endscope

.scope RoundResult continued

;; The offset of the format's last word.
NewLast = $2A

.endscope

.scope RoundToInteger continued

;; The bit of the units in its word.
UnitBit = $2A

.endscope


;; Another.
Scratch3 = $2A

.scope ShiftResultDown continued

;; Not 0 for bits that went out with a word.
Rest = $2A

.endscope

.scope BinaryToDecimal continued

;; The words of the integer still to do.
WordsLeft = $2C

.endscope

.scope ScaleByTen continued

;; The power with the other sign.
OtherPower = $2C

.endscope


;; Another.
Scratch4 = $2C

;; The format of the number in work, times 2: <FORMAT_EXTENDED> and the others.
Format = $2E

;; The format of the destination, times 2.
DestinationFormat = $30

;; The source's format during a start, and the format that sets the precision during rounding.
KeptFormat = $32

.scope RoundResult continued

;; The format that sets the precision, times 2.
PrecisionFormat = $32

.endscope

.scope ScaleByTen continued

;; The rounding direction and the signs of the power and of the number, times 2.
Direction = $32

.endscope


;; The offset of the last word that an addition or a multiplication may keep.
LongestLast = $34

.scope NextAfter

;; The rounding direction.
KeptDirection = $34

.endscope

.scope TruncateOperation

;; The rounding direction.
KeptDirection = $34

.endscope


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

.scope BinaryToDecimal continued

;; The decimal number, two digits a byte, lowest first.
DecimalPairs = $58

.endscope


;; The destination's significand.
DestinationSignificand = $58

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

;; The source's significand.
SourceSignificand = $72

.scope EvaluatePolynomial

;; The address of the variable.
Variable = $7C

.endscope


;; The address of a number, for a call. The low byte also holds an operation.
ValuePlace = $7C

.scope EvaluatePolynomial continued

;; The address of the next coefficient.
Coefficient = $7F

.endscope


;; The address of another number, or of a polynomial.
OtherPlace = $7F

.scope FormatDecimal

;; The decform record's style, in its low byte: 0 is the floating one. The return address passes through here
;; first.
Style = $80

.endscope

.scope ScanDecimal

;; The address of the flag for a string that is a number, or the start of one.
ValidAddress = $80

.endscope

.scope FormatDecimal continued

;; The digits that the decform record asks for.
Digits = $81

.endscope


;; The first argument, and the result.
ArgumentX = $82

.scope FormatDecimal continued

;; The address of the string.
StringAddress = $82

.endscope

.scope ScanDecimal continued

;; The address of the decimal record.
RecordAddress = $84

.endscope

.scope FormatDecimal continued

;; The address of the decimal record; later that of the digits, less one. The exponent as a decimal number uses it
;; last.
RecordAddress = $86

.endscope

.scope ScanDecimal continued

;; The address of the index.
IndexAddress = $88

.endscope

.scope FormatDecimal continued

;; The address of the decform record, before the record's copy.
DecformAddress = $8A

;; The record's sign.
RecordSign = $8A

;; Negative while zeros at the front of an exponent are left out.
ZerosSkipped = $8B

;; The record's exponent.
RecordExponent = $8C

.endscope


;; The result's significand.
ResultSignificand = $8C

.scope ScanDecimal continued

;; The address of the string.
StringAddress = $8C

.endscope

.scope FormatDecimal continued

;; The count of the record's digits still to do.
RecordLength = $8E

;; The record's first digit.
FirstDigit = $8F

.endscope

.scope ScanDecimal continued

;; The address of the count of digits in the record.
LengthAddress = $90

.endscope


;; The second argument.
ArgumentY = $96

;; The rate of <Compound> and <Annuity>. For the others a copy of the first argument.
ArgumentRate = $A0

.scope ScanDecimal continued

;; The index of the next character.
ScanIndex = $A0

;; The index of the last place where a number ended, or $FFFF while every place is good.
GoodIndex = $A2

;; The length of a Pascal string.
StringLength = $A4

;; The code of a NaN.
CodeRead = $A5

.endscope


;; The count of decimal digits.
DigitCount = $A6

.scope ScanDecimal continued

;; Not 0 after a digit.
HaveDigit = $A6

;; 1 when the string ended before anything wrong.
IsValid = $A7

.endscope


;; The guess at a number's exponent for the base 10.
DecimalExponent = $A8

.scope ScanDecimal continued

;; Not 0 for a negative exponent.
ExponentIsNegative = $A8

;; The bytes of return addresses to take off at the string's end.
BytesToDrop = $A9

.endscope


;; The address of the first argument in the program, where the result goes.
ArgumentAddress = $AA

;; The power of ten that a number needs.
PowerOfTen = $AA

.scope ScanDecimal continued

;; The count of digits in the record.
DigitsKept = $AA

;; The exponent in the string.
ExponentRead = $AB

.endscope


;; The style of the decform record: <DECFORM_FLOATING> or <DECFORM_FIXED>.
DecformStyle = $AC

;; The address of another argument.
OtherAddress = $AD

.scope ScanDecimal continued

;; What the place of the point and the digits left out add to the exponent.
PointMoves = $AD

.endscope


;; The digits that the decform record asks for.
DecformDigits = $AE

.scope ScanDecimal continued

;; A part of a number in work.
ReadPart = $AF

.endscope


;; The bytes from <ClassOfY> to <SignOfX> as they were before the call.
KeptClasses = $B0

;; The number of a decimal conversion, while a power of ten is made: its kind.
KeptKind = $B0

.scope ScanDecimal continued

;; Not 0 for a Pascal string.
IsPascalString = $B0

.endscope


;; Its sign.
KeptSign = $B2

;; Its exponent.
KeptExponent = $B4

;; The logarithm or the power inside another function.
PowerPart = $B4

;; The offset of its last word.
KeptLast = $B8

;; The power of ten as far as it goes: its kind.
PowerKind = $BA

;; Its sign.
PowerSign = $BC

.scope AddNumbers continued

;; The exponent of the greater number less that of the smaller one.
ExponentDifference = $BE

.endscope


;; Its exponent. Shifts use this for their count.
PowerExponent = $BE

.scope RoundToInteger continued

;; The offset of the word with the units; before that the exponent.
UnitWord = $BE

.endscope

.scope ShiftResultDown continued

;; The count of bits.
ShiftCount = $BE

.endscope

.scope RoundToInteger continued

;; The high word of the exponent: negative for a number less than 1.
LargeExponent = $C0

.endscope

.scope BinaryToDecimal continued

;; The offset of the next word of the integer.
NextOffset = $C2

.endscope


;; The offset of its last word.
PowerLast = $C2

;; The operand number of a polynomial, or the environment.
PolynomialPlace = $C3

;; The significand of the number.
KeptSignificand = $C4

;; A power of two, for a scale.
ScalePower = $C5

;; A number in work.
Term1 = $C7

;; Another.
Term2 = $D1

;; Another.
Term3 = $DB

;; The significand of the power.
PowerSignificand = $DE

;; Another.
Term4 = $E5

;; The address of the number that a polynomial or a scale works on. <SANEElems816> has the return addresses here
;; before.
ChangedPlace = $EF

.scope EvaluatePolynomial continued

;; The address of the value.
Value = $EF

.endscope

.scope FinishFunction

;; The lowest word of the return addresses.
ReturnLowest = $EF

.endscope

.scope SANEElems816

;; The highest word of the return addresses.
ReturnHigh = $EF

;; The word below.
ReturnMiddleWord = $F1

.endscope

.scope EvaluatePolynomial continued

;; The count of the terms still to add.
TermsLeft = $F2

.endscope


;; The bits of an integer power still to do.
PowerLeft = $F2

.scope FinishFunction continued

;; The highest word.
ReturnHighest = $F3

.endscope

.scope SANEElems816 continued

;; The lowest word.
ReturnLow = $F3

.endscope


;; The quarter turns of an angle, or what an arctangent still has to do.
TurnQuarter = $F4

;; Inherit: <Apple2gsToolbox:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; The functions of the SANE Tool Set: the count of entries with this one, and each function's address less one.
SaneFunctions = $FC1AE7

;; SANEStartUp: starts SANE with the program's direct page: the default environment, and no halts.
;; Out: A = 0, carry = clear
SANEStartUp = $FC1B17

;; The byte after <SaneFunctions>.
SaneFunctionsEnd = $FC1B17

;; SANEShutDown: forgets the direct page.
;; Out: A = 0, carry = clear
SANEShutDown = $FC1B37

;; SANEVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
SANEVersion = $FC1B4E

;; SANEStatus: puts "true" in the caller's result when SANE has a direct page.
;;
;; In: A = the direct page's address or 0
;; Out: A = 0, carry = clear
SANEStatus = $FC1B57

;; The offset of each format's highest word: extended, double, single, long, integer, comp, and the ROM's own two with
;; 192 and 96 bits of significand. The tables of formats have a word for each.
FormatTops = $FC1B61

;; The offset of the last word of a significand for each format.
FormatLasts = $FC1B71

;; The offset of the last word of a significand to keep before the rounding for each format, with a word below the
;; format's own, but for a double and a single, whose last word has room.
FormatRoom = $FC1B81

;; The bits of significand in the highest word of a double and of a single.
FractionShifts = $FC1B91

;; The difference between the exponents of an extended number and of a double and a single.
ExponentChanges = $FC1B95

;; The exponent of an infinity in a double and a single. The first word is not used.
ExponentTops = $FC1B99

;; The least exponent of each format, as an extended number's. The integers have that of their lowest bit at the
;; significand's end.
LeastExponents = $FC1B9F

;; The bits of significand of each format and two more, for a division, a square root and a shift. For the format with
;; 192 bits it has 96.
FormatBits = $FC1BAD

;; The exponent of an infinity in each format, as an extended number's. The integers have that of their highest bit.
GreatestExponents = $FC1BBD

;; The first character of the digits in a decimal record for a zero, an infinity, and both kinds of NaN.
KindLetters = $FC1BCB

;; The changes of <Environment> for the rounding of a power of ten: four words for each rounding direction but the
;; nearest, by the signs of the power and of the number. The number itself is rounded only once then, in the direction
;; asked for.
DirectionChanges = $FC1BCF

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
SANEFP816 = $FC1BE7

;; The even operations, from 0 up: each routine's address less one.
EvenOperations = $FC1CB8

;; Two returns for the operations: to pack the result, and to end without one.
FinishReturns = $FC1CD8

;; The odd operations, from 1 up: each routine's address less one. There is no operation $13.
OddOperations = $FC1CDC

;; Compares the source with the destination. Neither is a NaN.
;;
;; Each number has a rank by its sign and its kind first: 0, 1 for a number, and 2 for an infinity. Only equal ranks
;; of numbers need the significands.
;; Out: X = <RELATION_GREATER>, <RELATION_LESS> or <RELATION_EQUAL>, also in <PendingX>
CompareNumbers = $FC1CF8

;; Converts a number of any format to an extended number.
ToExtended = $FC1D8E

;; Converts an extended number to one of any format.
FromExtended = $FC1D9D

;; Replaces an extended number by its square root.
SquareRoot = $FC1DB8

;; Multiplies an extended number by 2 to the power of an integer, which is on the stack.
ScaleNumber = $FC1DCD

;; Rounds an extended number to an integer in the rounding direction.
RoundOperation = $FC1DFA

;; Rounds an extended number to an integer toward 0.
TruncateOperation = $FC1E12

;; Replaces an extended number by its exponent, as an extended number. Zero gives minus infinity and a division by
;; zero, and an infinity gives infinity.
FindLogb = $FC1E43

;; Finds the class and the sign of a number of any format.
ClassifyNumber = $FC1EA9

;; Replaces the destination by the next number of its format in the direction of the source.
;;
;; It adds a number too small to count, with the rounding toward the source, and drops the exceptions that do not
;; belong.
NextAfter = $FC1EBA

;; Makes the result a zero.
;; Out: ResultKind = the kind
MakeSpecial = $FC1F31

;; Sets the environment to the word on the stack.
SetEnvironment = $FC1F55

;; Returns the environment in X.
GetEnvironment = $FC1F5B

;; Sets the halt vector to the address on the stack.
SetHaltVector = $FC1F62

;; Returns the halt vector in X and Y.
GetHaltVector = $FC1F6B

;; Changes the sign of a number of any format in its place.
NegateNumber = $FC1F76

;; Makes a number of any format positive in its place.
AbsoluteValue = $FC1FA6

;; Copies the source's sign to the destination, each of any format.
;;
;; The manual has an extended number alone as the destination. For an integer there this compares the source's sign
;; with a word of the source, and negates the source.
CopySign = $FC1FC9

;; Makes the exceptions in the word on the stack happen.
;;
;; A bug of Apple's: they are not in <PendingExceptions>, so with a halt they are lost.
SetExceptions = $FC1FFF

;; Finds which of the exceptions in the word on the stack are set in the environment.
TestExceptions = $FC2005

;; Puts the environment at the address on the stack, and sets the default one.
ProcedureEntry = $FC200E

;; Sets the environment to the word on the stack, and makes the exceptions so far happen again there.
ProcedureExit = $FC201F

;; Ends an operation: rounds and packs the result, adds the exceptions to the environment, and calls the program's
;; halt handler if one of them has a halt.
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, X = <PendingX>, Y = the word a
;;   byte above it, carry = clear
FinishOperation = $FC202A

;; Makes the destination the result.
ResultFromDestination = $FC207D

;; Copies the source to the destination.
DestinationFromSource = $FC209C

;; Makes the source the result.
ResultFromSource = $FC20BB

;; Unpacks the number of the format <Format> whose address is on the stack below the return address.
;; Out: SourceKind = its kind, SourceSign = its sign, SourceSignificand = its significand, with its highest bit set
;;   for a number
UnpackNumber = $FC20DA

;; Rounds the result, and puts it at <DestinationAddress> in the format <Format>.
PackResult = $FC2227

;; Rounds the result to its format, or to the rounding precision if that is less, and finds an underflow, an overflow
;; and a rounded result.
RoundResult = $FC22F7

;; Subtracts the source from the destination: changes the source's sign, and adds.
;; Out: ResultSignificand = the sum, before the rounding
AddNumbers = $FC24D2

.scope AddNumbers continued

;; The signs differ.
Subtract = $FC25D4

.endscope


;; Divides the destination by the source.
;; Out: ResultSignificand = the quotient, before the rounding
DivideNumbers = $FC264B

;; Moves the destination and the source down by a bit, so that additions have room, and makes the destination as long
;; as the source.
;; Uses: A, X
MakeRoom = $FC2729

;; Replaces the destination by the remainder of its division by the source, for the quotient rounded to the nearest
;; integer, and to the even one from the middle.
;; Out: PendingX = the quotient's sign and its low 7 bits
FindRemainder = $FC2760

;; Makes the source's square root the result, a bit at a time.
FindSquareRoot = $FC2864

;; Converts a number of any format to a decimal record, as a decform record asks for.
;;
;; It multiplies the number by a power of ten, rounds it to an integer, and takes that apart into digits. A guess at
;; the exponent that was too small gives a digit too many, and it starts again.
BinaryToDecimal = $FC292E

;; Copies the source to the kept number.
KeepNumber = $FC2ABB

;; Copies the source to the power of ten.
PowerFromSource = $FC2ADA

;; Copies the result to the source.
SourceFromResult = $FC2AF9

;; Copies the result to the power of ten.
PowerFromResult = $FC2B18

;; Copies the kept number to the destination.
DestinationFromKept = $FC2B37

;; Copies the kept number to the source.
SourceFromKept = $FC2B56

;; Copies the power of ten to the destination.
DestinationFromPower = $FC2B75

;; Copies the power of ten to the source.
SourceFromPower = $FC2B94

;; Multiplies the kept number by a power of ten, in <PowerOfTen>. The source has the same number.
;;
;; In: A = the power with the other sign, Scratch0 = the power
;; Out: ResultSignificand = the product, before the rounding
ScaleByTen = $FC2BB3

;; Guesses the exponent of the source for the base 10, from its exponent and the highest word of its significand. The
;; guess may be too small by one.
;; Out: DecimalExponent = the guess
GuessExponent = $FC2C11

;; Makes a power of ten with 96 bits of significand.
;;
;; In: PowerOfTen = the power, positive
;; Out: SourceSignificand = 10 to the power
MakePowerOfTen = $FC2C50

;; Gets 10 to the power in the low 4 bits of A from the table, as an unpacked number.
;;
;; In: A = the power
;; Out: SourceSignificand = the number
GetPowerOfTen = $FC2CA1

;; 10^0 to 10^16, as extended numbers.
PowersOfTen = $FC2CDD

;; Rounds the result, a number, to an integer in the rounding direction.
;; Out: ResultSignificand = the integer
RoundToInteger = $FC2D87

;; Converts a decimal record to a number of any format.
DecimalToBinary = $FC2E72

;; Makes the source longer by a word at the top with 1 in it, for a carry.
;;
;; A number that does not fit gives a NaN, but that is not possible with 28 digits.
;; Uses: A, X
AddWord = $FC2FFC

;; Multiplies the destination by the source.
;; Out: ResultSignificand = the product, before the rounding
MultiplyNumbers = $FC301C

;; Moves the result down by the bits in <PowerExponent>. The lowest bit stands for all that goes out.
;; Uses: A, X, Y
ShiftResultDown = $FC30D2

;; SANEDecStr816: converts a decimal record to a string, or a string to a decimal record. The parameters are on the
;; stack: the addresses, and the opword last. It has no exceptions.
;;
;; The opword is 0 for a Pascal string, 1 for the way to a string, and 2 or more for a C string. The Apple Numerics
;; Manual has 2, 3 and 4 for these, and with those numbers every call reads a C string.
;; In: A = the direct page's address
;; Out: carry = clear
SANEDecStr816 = $FC318D

;; Makes a Pascal string of a decimal record, in the style of a decform record. A number that does not fit in
;; <MOST_CHARACTERS> characters gives "?", and so does a record with bad digits.
FormatDecimal = $FC31BB

;; Reads a number at an index into a string, and makes a decimal record of it. The index goes behind the number, or
;; stays without one, but a Pascal string's loses its high byte when it is above 255.
;;
;; The routine for the next character takes return addresses off the stack at the string's end, and ends the scan.
ScanDecimal = $FC3462

;; The decimal record before a number is found: a NaN with the code of a bad text.
NanRecord = $FC3751

;; SANEElems816: replaces a number by one of the elementary functions of it. The parameters are on the stack: the
;; addresses, or an integer, and the opword last.
;;
;; It keeps the return addresses, and reads the arguments. A NaN among them is the result. The functions use the
;; arithmetic with the default environment, and all end in <FinishFunction>.
;; In: A = the direct page's address
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, carry = clear
SANEElems816 = $FC375B

;; The arguments of each function, for <ArgumentFlags>.
FunctionArguments = $FC3814

;; Finds the class and the sign of the number at <ValuePlace>.
;; Out: X = the class, A = the sign in bit 7
ClassifyPlace = $FC3825

;; Starts a function with one or two arguments, and all of them at <StartFunction::CheckNans>.
StartFunction = $FC383C

.scope StartFunction

;; Finds the class of the last argument, sets the default environment, and keeps on the stack what the end needs.
CheckNans = $FC3855

.endscope


;; Keeps the environment in <KeptEnvironment>, and sets the default one.
EnterProcedure = $FC38B8

;; Goes to the function's routine.
GoToFunction = $FC38C9

;; The elementary functions by their opwords, from 0 up: each routine's address less one.
ElementaryFunctions = $FC38D6

;; The calls of the arithmetic. The operand numbers in X and Y are offsets into <OperandPlaces>: the operand in X is
;; the source, and that in Y is the destination.
;;
;; This one multiplies the result by <Term2>.
;; Out: P = the flags from the arithmetic
ElementaryCalls = $FC38F8

;; Finds the value of the polynomial in Y for <Term2>, and puts it in the operand in X.
;;
;; Horner's rule: multiplies by the variable and adds the next coefficient. A polynomial has the count of its terms
;; after the first one in a word, and then the coefficients, that of the highest power first.
EvaluatePolynomial = $FC39C4

;; The calls for the exceptions. This one clears an underflow.
ExceptionCalls = $FC3A40

;; Copies the operand in X to the result.
;; Uses: A, X, Y
CopyToX = $FC3AA9

;; Changes the sign of <ScalePower>.
NegateScale = $FC3ACE

;; Multiplies the number at <ChangedPlace> by 2 to the power of the integral number at <OtherPlace>.
;;
;; A scale takes an integer. A power above 32,767 takes a scale by 32,767 and one by the rest. One above 65,534 takes
;; two by 32,767, and what is left cannot matter.
ScaleValue = $FC3ADC

;; Compares <Term3> with 32,767.
;; Out: negative = 32,767 is less, overflow = it is greater, zero = the two are equal
CompareWithGreatest = $FC3B4C

;; Ends a function with 0 as the result.
FinishWithConstant = $FC3B55

;; Ends a function: puts the result in its place, and goes to the arithmetic to restore the environment, which makes
;; the exceptions happen there too. That returns to the program.
FinishFunction = $FC3B9C

;; Calls an elementary function. The return addresses are as many as for a call of the tool set.
CallFunctionFar = $FC3BE5

;; Calls the arithmetic in the same way.
CallArithmeticFar = $FC3BEA

;; Finds a logarithm: to the base e or 2, of x or of 1 + x. A negative number gives a NaN, and 0 gives minus infinity
;; and a division by zero.
Logarithm = $FC3BEF

;; Raises e or 2 to a power.
;;
;; It splits the power into an integer, in <Term1>, and a rest of at most a half for 2 to a power less 1. The result
;; of a power out of range is an infinity or 0.
Exponential = $FC3D1C

;; Raises e or 2 to a power, and subtracts 1. It is exact for small powers too.
ExponentialLess1 = $FC3D99

;; Replaces the result by 2 to its power less 1, for a power from -1/2 to 1/2.
;;
;; It is 2 x P / (Q - x P), where P and Q are polynomials in the square of x.
Exp2Less1 = $FC3E15

;; Raises a number to an integer power. Any number to the power 0 is 1, 0 and an infinity too.
PowerOfInteger = $FC3E5A

;; Finds the class and the sign of the result.
;; Out: X = the class, Y = the sign in bit 7, negative = the sign
ClassifyX = $FC3EC5

;; Raises the result to the power in <PowerLeft>, of 8 bits, and divides 1 by it for a negative <IntegerPower>.
;;
;; If the power itself has an underflow or an overflow, it starts again with 1 divided by the number.
PowerByMultiplying = $FC3EDE

;; Raises the result to the power <ArgumentY>, by way of logarithms to the base 2.
PowerByLogarithm = $FC3F36

;; Raises a number to the power of another one. A negative number needs an integral power.
PowerOfNumber = $FC3F54

;; Finds what a sum of 1 grows to: 1 and the rate, to the power of the number of periods. A rate less than -1 is
;; invalid.
Compound = $FC4049

;; Finds the present value of payments of 1: (1 - (1 + rate) ^ -periods) / rate. A rate of 0 gives the number of
;; periods.
Annuity = $FC40B3

;; The polynomial above the line for the logarithm to the base 2 of 1 + x, of degree 5. Its coefficients are about
;; 0.00282706, 0.0181828, 0.107711, 1.24702, -6.41941, 5.64106.
LogNumerator = $FC4188

;; The polynomial below the line for the logarithm to the base 2 of 1 + x, of degree 2. Its coefficients are about 1,
;; -2.87648, 1.95504.
LogDenominator = $FC41C6

;; The polynomial above the line for 2^x - 1, of degree 3. Its coefficients are about -1.5231e-05, 0.0266554, 18.9784,
;; 1372.2.
ExpNumerator = $FC41E6

;; The polynomial below the line for 2^x - 1, of degree 2. Its coefficients are about 1, 213.283, 3959.34.
ExpDenominator = $FC4210

;; 1.
NumberOne = $FC4230

;; -1.
MinusOne = $FC423A

;; 2.
NumberTwo = $FC4244

;; 3.
NumberThree = $FC424E

;; 32,767.
GreatestScale = $FC4258

;; The square root of 2.
Root2 = $FC4262

;; 1/2.
NumberHalf = $FC426C

;; The square root of 1/2.
RootHalf = $FC4276

;; 1/4.
NumberQuarter = $FC4280

;; 3/4.
NumberThreeQuarters = $FC428A

;; 7/8.
SevenEighths = $FC4294

;; Pi/2.
HalfPi = $FC429E

;; Pi/4.
QuarterPi = $FC42A8

;; The base of natural logarithms, 2.71828....
NumberE = $FC42B2

;; The natural logarithm of 2, 0.693147....
Ln2 = $FC42BC

;; 0.
NumberZero = $FC42C6

;; -0.
MinusZero = $FC42D0

;; Infinity.
NumberInfinity = $FC42DA

;; Minus infinity.
MinusInfinity = $FC42E4

;; 32,767 as an integer, and a word that nothing reads.
GreatestPower = $FC42EE

;; The polynomial below the line for the sine, of degree 3. Its coefficients are about 1, 273.693, 35349.5,
;; 2.05344e+06.
SineDenominator = $FC42F2

;; The polynomial above the line for the sine, of degree 3. Its coefficients are about -0.759041, 158.465, -11220.4,
;; 342240.
SineNumerator = $FC431C

;; The polynomial below the line for the cosine, of degree 3. Its coefficients are about 1, 333.699, 51111.9,
;; 3.44771e+06.
CosineDenominator = $FC4346

;; The polynomial above the line for the cosine, of degree 3. Its coefficients are about -0.104244, 28.4241, -2658.83,
;; 143655.
CosineNumerator = $FC4370

;; The polynomial below the line for the tangent, of degree 3. Its coefficients are about -1, 90.5371, -1679.99,
;; 3609.04.
TangentDenominator = $FC439A

;; The polynomial above the line for the tangent, of degree 3. Its coefficients are about -3.31523e-07, 0.333232,
;; -29.2254, 481.205.
TangentNumerator = $FC43C4

;; The polynomial below the line for the arctangent, of degree 4. Its coefficients are about 1.19394, 17.9342,
;; 71.1092, 102.822, 49.0055.
ArcDenominator = $FC43EE

;; The polynomial above the line for the arctangent, of degree 4. Its coefficients are about 1, 10.1395, 24.4728,
;; 16.3352, 0.
ArcNumerator = $FC4422

;; The tangent of 30 degrees, 0.577350....
Tangent30 = $FC4456

;; The tangent of 30 degrees less pi/6, 0.0537515....
ArcCorrection = $FC4460

;; The tangent of 15 degrees, 0.267949....
Tangent15 = $FC446A

;; 16,807.
RandomMultiplier = $FC4474

;; 2^31 - 1.
RandomModulus = $FC447E

;; The places of the operands: offsets in the direct page, and the addresses of the polynomials and the constants. The
;; last entry has no use.
OperandPlaces = $FC4488

;; Finds the sine of an angle in radians. An infinity gives a NaN.
Sine = $FC44EE

;; Prepares a NaN with the sign of the angle.
SetNanSign = $FC4538

;; Finds the cosine of an angle in radians, as the sine of a quarter turn more.
Cosine = $FC4541

;; Replaces the angle by its remainder for a quarter turn, and adds the count of the quarters to <TurnQuarter>.
TakeQuarters = $FC4554

;; Replaces the result by its sine, for an angle up to an eighth of a turn.
;;
;; It is x - x^3 P / Q, where P and Q are polynomials in the square of x.
SineOfX = $FC4575

.scope SineOfX

;; Puts the square of the result in <Term1>, its third power in <PowerPart>, and in <Term2> the quotient of two
;; polynomials for the square: the one after the operand in A by the operand in A.
FindQuotient = $FC4591

.endscope


;; Replaces the result by its cosine, for an angle up to an eighth of a turn. Large angles take another order of the
;; same sums, to keep their bits.
CosineOfX = $FC45BA

;; Finds the tangent of an angle in radians. An infinity gives a NaN.
Tangent = $FC4604

;; Replaces the result by its tangent, for an angle up to an eighth of a turn.
TangentOfX = $FC4638

;; Finds the arctangent of a number, in radians.
Arctangent = $FC468E

;; Replaces the result, a positive number, by its arctangent.
;;
;; A number above 1 takes that of 1 divided by it, and one above the tangent of 15 degrees takes 30 degrees off.
ArctangentOfX = $FC46B8

;; Replaces a number from 1 to 2^31 - 2 by the next one of a sequence: 16,807 times it, modulo 2^31 - 1.
NextRandom = $FC474E

;; Inherit: <Apple2gsToolbox:Return0>
Return0 = $FEFBDF

;; Inherit: <Apple2gsToolbox:Return2>
Return2 = $FEFBF7

