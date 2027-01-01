; rom: $D800-$DFFF sha256=b1f7774bad07e02e03ef53ece3c29a5b7546fe967a42a73d0a4f65ce6248bde7
; data: $DE4D-$DE94
; data: $DF66-$DFFF
; location: CIX, DIGRT, EEXP, ESIGN
; location: FCHRFLG, FLPTR, FPTR2, FR0
; location: FR1, FR2, FRE, FRX
; location: INBUFF, LBPR2, LBUFF, NSIGN
; location: ZTEMP1, ZTEMP3, ZTEMP4
;; The names of the Atari 400's and 800's floating point package, $D800-$DFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.include "../OsEquates.asm"

;; Reads a number from text, the OS User's Manual's ASCII to floating point conversion.
;;
;; Spaces before the number are skipped. The number is an optional sign, digits with at most one decimal point,
;; and an optional exponent: E, an optional sign and one or two digits. AFP stops at the first character that can't
;; continue the number. Only the first nine significant digits count; later ones are dropped, not rounded. An E that
;; no exponent follows isn't part of the number.
;;
;; The manual doesn't say so, but CIX isn't restored when the text doesn't start a number: it's left past the characters
;; tried. And when the exponent comes to zero once the dropped digits are counted (as in 1E0), CIX is left on the E,
;; though the number is right.
;; In: INBUFF = the text, CIX = the index in it of the number's first character, or of spaces before it
;; Out: FR0 = the number, CIX = the index of the first character after the number, carry = clear
;; Errors: carry = set if the text after the spaces doesn't start a number, or the number is too large
;; Uses: A, X, Y, FRE, FRX, EEXP, NSIGN, ESIGN, FCHRFLG, DIGRT
;; See: <FASC>, <IFP>
AFP = $D800

AFP_NEXT_CHARACTER = $D818

AFP_FIRST_CHARACTER = $D81C

AFP_EXTRA_DIGIT = $D837

AFP_EXTRA_DONE = $D83E

AFP_NOT_NUMBER = $D841

AFP_NOT_DIGIT = $D842

AFP_SIGN = $D856

AFP_POINT = $D85A

AFP_EXPONENT = $D863

AFP_EXPONENT_DIGITS = $D86C

AFP_EXPONENT_SIGN = $D88E

AFP_ADD_EXPONENT = $D89B

AFP_EXPONENT_SIGN_CHARACTER = $D8A3

AFP_EXPONENT_AFTER_SIGN = $D8AD

AFP_NO_EXPONENT = $D8B2

AFP_END = $D8B6

AFP_HALVE_EXPONENT = $D8C3

AFP_SET_EXPONENT = $D8CE

AFP_POSITIVE = $D8E4

AFP_DONE = $D8E5

;; Writes FR0 as text in LBUFF, the OS User's Manual's floating point to ASCII conversion.
;;
;; Numbers from 0.01 up to below 10^10 are written plainly (123.45, 0.05); others in E notation with a sign and two
;; exponent digits (1.5E+12, 2.5E-05). Trailing zeros after the point, and the point when nothing follows it, are
;; left out, except that E notation keeps a point and a zero after a single digit that was the first byte's tens
;; digit, at an odd power of ten (2.0E-05, but 1E-06). A negative number starts with a minus sign, and zero is a
;; single 0. The text can start just before LBUFF, at LBPR1 or LBPR2.
;; In: FR0 = the number
;; Out: INBUFF = the text's first character, its last character having bit 7 set (no end of line follows)
;; Uses: A, X, Y, CIX, EEXP, ZTEMP4, LBPR1, LBPR2, LBUFF
;; Keeps: FR0
;; See: <AFP>
FASC = $D8E6

FASC_FRACTION = $D914

FASC_ZERO = $D91A

FASC_E_NOTATION = $D920

FASC_NEXT_POWER = $D94C

FASC_WRITE_EXPONENT = $D94F

FASC_PLUS = $D969

FASC_EXPONENT_SIGN = $D96B

FASC_TENS = $D972

FASC_UNITS = $D97A

FASC_SKIP_ZERO = $D988

FASC_SIGN = $D99C

FASC_DONE = $D9A9

;; Turns an unsigned 16-bit integer into a number, the OS User's Manual's integer to floating point conversion.
;;
;; The integer's bits are shifted, high bit first, into a BCD integer in FR0+1..FR0+3 that doubles at each bit.
;; In: FR0/FR0+1 = the integer, 0-65535
;; Out: FR0 = the number, carry = clear
;; Uses: A, X, Y, FRE, ZTEMP4
;; See: <FPI>, <AFP>
IFP = $D9AA

IFP_BIT = $D9B8

IFP_DOUBLE = $D9BE

;; Rounds a number to an unsigned 16-bit integer, the OS User's Manual's floating point to integer conversion.
;;
;; The digits before the point are gathered one by one into ZTEMP4, high byte first, and the first digit after them
;; rounds. Two cases differ from the manual: 65535.5 up to below 65536 gives 0 without an error, since the
;; rounding's carry is lost; and a number below 0.01 rounds by its first digit, so 0.005 gives 1.
;; In: FR0 = the number
;; Out: FR0/FR0+1 = the integer, carry = clear
;; Errors: carry = set if the number is negative or 65536 or more
;; Uses: A, X, Y, FR0, FRX, ZTEMP1, ZTEMP3, ZTEMP4
;; See: <IFP>, <FASC>
FPI = $D9D2

FPI_DIGIT = $D9EA

FPI_ROUND = $DA24

FPI_RESULT = $DA38

FPI_ERROR = $DA42

;; Clears FR0, making it zero.
;;
;; It loads FR0's address and falls into <ZF1>.
;; Out: FR0 = 0, A = 0, X = FR0+6, Y = 0, zero = set
;; Keeps: carry
;; See: <ZF1>
ZFR0 = $DA44

;; Clears the floating point number at X in zero page, making it zero.
;; In: X = the number's address in zero page
;; Out: the six bytes at X = 0, A = 0, X = past the number, Y = 0, zero = set
;; Keeps: carry
;; See: <ZFR0>, <FP_CLEAR_BYTES>
ZF1 = $DA46

;; Clears a run of bytes in zero page.
;; In: X = the first byte's address, Y = how many bytes (1-256, 0 for 256)
;; Out: the bytes = 0, A = 0, X = past the last byte, Y = 0, zero = set
;; Keeps: carry
FP_CLEAR_BYTES = $DA48

FP_CLEAR_BYTES_LOOP = $DA4A

;; Points INBUFF at LBUFF, where FASC writes its text.
;; Out: INBUFF = LBUFF
;; Uses: A
;; Keeps: X, Y
FP_SET_INBUFF_LBUFF = $DA51

;; Doubles the 16-bit number in ZTEMP4, stored high byte first, for FPI.
;; In: ZTEMP4 = the high byte, ZTEMP4+1 = the low byte
;; Out: ZTEMP4 = doubled, carry = set when it overflowed
;; Keeps: A, X, Y
FP_DOUBLE_ZTEMP4 = $DA5A

;; Subtracts FR1 from FR0.
;;
;; It turns FR1's sign over and falls into <FADD>.
;; In: FR0 = the number to subtract from, FR1 = the number to subtract
;; Out: FR0 = FR0 - FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range (1E98 or more)
;; Uses: A, X, Y, FR1, FRE, ZTEMP3, ZTEMP4
;; See: <FADD>
FSUB = $DA60

;; Adds FR1 to FR0.
;;
;; The larger number goes to FR0 (the two swap when FR1's exponent is larger), and FR1's mantissa shifts right by
;; the difference in exponents to line its digits up; when they differ by five or more, FR1 is too small to matter
;; and FR0 is the result. Numbers of the same sign then add, a carry out shifting the sum a byte right; numbers of
;; different signs subtract, a borrow meaning FR1 was larger, so the difference is negated and its sign turned over.
;; <FP_NORMALIZE> then normalizes the result and checks its range. The digits shifted out of FR1 are dropped, not
;; rounded.
;; In: FR0, FR1 = the numbers to add
;; Out: FR0 = FR0 + FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range (1E98 or more)
;; Uses: A, X, Y, FR1 (shifted, or swapped with FR0), FRE, ZTEMP3, ZTEMP4
;; See: <FSUB>
FADD = $DA66

FADD_SWAP = $DA77

FADD_ALIGN = $DA85

FADD_ALIGNED = $DA8E

FADD_ADD = $DA98

FADD_NORMALIZE = $DAA4

FADD_CARRY = $DAA7

FADD_SUBTRACT = $DAB3

FADD_SUBTRACT_LOOP = $DAB6

FADD_NEGATE = $DAC5

FADD_NEGATE_LOOP = $DACE

;; Multiplies FR0 by FR1.
;;
;; The product builds up in the twelve bytes of FR0 and FRE, with FR0's mantissa in FRE: for each of its five bytes,
;; from the last, FR1 is added as many times as the byte's low digit and ten times FR1 (in FR2) as many times as its
;; high digit, then the twelve bytes shift a byte right, dropping the byte just used. <FP_NORMALIZE_FRE> then
;; normalizes the product, dropping the digits beyond ten.
;;
;; An exponent that does not fit in seven bits is an error even when the product is tiny, so a product below about
;; 1E-130 gives carry set rather than zero; one between that and 1E-98 becomes zero.
;; In: FR0, FR1 = the numbers to multiply
;; Out: FR0 = FR0 * FR1, carry = clear when the result is in range
;; Errors: carry = set when the result is out of range
;; Uses: A, X, Y, FR1 (its exponent byte cleared; on overflow only its sign bit), FR2, FRE, FRX, EEXP, NSIGN, ZTEMP1,
;;   ZTEMP4
;; See: <FDIV>
FMUL = $DADB

FMUL_BYTE = $DAF1

FMUL_LOW_DIGIT = $DAF7

FMUL_HIGH = $DB01

FMUL_HIGH_DIGIT = $DB09

FMUL_NEXT_BYTE = $DB13

FMUL_DONE = $DB1A

FMUL_ZERO = $DB21

FMUL_OK = $DB24

FMUL_ERROR = $DB26

;; Divides FR0 by FR1.
;;
;; The dividend's mantissa goes to FRE and the quotient builds up in FR0, a byte at a time in FR0+5: ten times the
;; divisor (in FR2) is subtracted from FRE until it borrows, counting the high digit, then the divisor itself,
;; counting the low digit, each borrow added back. FR0 and FRE then shift a byte left together for the next byte.
;; After six bytes <FP_NORMALIZE_FRE> normalizes the quotient, dropping the digits beyond ten.
;;
;; As in <FMUL>, an exponent that does not fit in seven bits is an error even when the quotient is tiny.
;; In: FR0 = the dividend, FR1 = the divisor
;; Out: FR0 = FR0 / FR1, carry = clear when the result is in range
;; Errors: carry = set when FR1 is zero or the result is out of range
;; Uses: A, X, Y, FR1 (its exponent byte cleared; on overflow only its sign bit), FR2, FRE, FRX, EEXP, NSIGN, ZTEMP1,
;;   ZTEMP4
;; See: <FMUL>
FDIV = $DB28

FDIV_NEXT_BYTE = $DB43

FDIV_SHIFT = $DB45

FDIV_HIGH_DIGIT = $DB4E

FDIV_SUBTRACT_FR2 = $DB52

FDIV_LOW = $DB65

FDIV_LOW_DIGIT = $DB70

FDIV_SUBTRACT_FR1 = $DB74

FDIV_BYTE_DONE = $DB87

;; Reads AFP's next character from INBUFF at CIX, as a digit's value when it is one.
;; In: INBUFF = the text, CIX = the character's index
;; Out: A = the digit's value (carry clear) or the character (carry set), CIX = Y = past the character
;; Entry: FP_READ_CHARACTER_ADVANCE = only advances CIX, to Y + 1
;; Keeps: X
FP_READ_CHARACTER = $DB94

FP_READ_CHARACTER_ADVANCE = $DB9D

;; Skips the spaces in INBUFF at CIX.
;; In: INBUFF = the text, CIX = where to start
;; Out: Y, CIX = the first character that is not a space
;; Uses: A
;; Keeps: X
FP_SKIP_SPACES = $DBA1

FP_SKIP_SPACES_LOOP = $DBA5

FP_SKIP_SPACES_DONE = $DBAC

;; Tells whether the character in INBUFF at CIX is a digit.
;; In: INBUFF = the text, CIX = the character's index
;; Out: carry = clear for a digit, A = the digit's value (when a digit), Y = CIX
;; Keeps: X
FP_TEST_DIGIT = $DBAF

;; Tells whether the text in INBUFF at CIX starts a number, for AFP.
;;
;; A number starts with a digit, a point and a digit, or a sign followed by either. When it does, CIX is put back;
;; when it doesn't, CIX is left past the characters looked at.
;; In: INBUFF = the text, CIX = where it starts
;; Out: carry = clear when a number starts there, CIX = unchanged when it does
;; Uses: A, Y
;; Keeps: X
FP_CHECK_NUMBER = $DBBB

FP_CHECK_NUMBER_NO = $DBCF

FP_CHECK_NUMBER_NOT_DIGIT = $DBD0

FP_CHECK_NUMBER_SIGN = $DBD2

FP_CHECK_NUMBER_POINT = $DBDB

FP_CHECK_NUMBER_YES = $DBE2

;; Shifts FR2's mantissa a digit left, for FR1 times ten in <FP_MUL_DIV_SETUP>.
;; In: FR2 = the number
;; Out: FR2+1..FR2+5 = shifted, a 0 coming in last, FRX = the digit shifted out in its low four bits
;; Uses: X, Y
;; Keeps: A
FP_SHIFT_FR2_DIGIT = $DBE7

;; Shifts FR0's mantissa a digit left.
;; In: FR0 = the number
;; Out: FR0+1..FR0+5 = shifted, a 0 coming in last, FRX = the digit shifted out in its low four bits
;; Entry: FP_SHIFT_DIGIT = shifts the five bytes at X
;; Uses: X, Y
;; Keeps: A
FP_SHIFT_FR0_DIGIT = $DBEB

FP_SHIFT_DIGIT = $DBED

FP_SHIFT_DIGIT_LOOP = $DBEF

;; Normalizes FR0 and checks its range: every operation's result passes through here.
;;
;; It clears FRE's first byte and joins <FP_NORMALIZE_FRE>. FADD's results come here, with no digits beyond FR0.
;; In: FR0 = the result
;; Out: FR0 = normalized, or 0, carry = clear when in range
;; Errors: carry = set when FR0 is 1E98 or more
;; Entry: FP_NORMALIZE_FRE = normalizes FR0 with FRE's first byte as its next two digits
;; Uses: A, X, Y, FRE
FP_NORMALIZE = $DC00

FP_NORMALIZE_FRE = $DC04

FP_NORMALIZE_BYTE = $DC0A

FP_NORMALIZE_SHIFT = $DC10

FP_NORMALIZE_RANGE = $DC28

FP_NORMALIZE_SMALL = $DC31

FP_NORMALIZE_OK = $DC38

;; Shifts FR0's mantissa right by whole bytes, raising its exponent to match.
;; In: A = how many bytes (1-255)
;; Out: FR0 = shifted, zeros coming in first, the bytes shifted out dropped
;; Uses: A, X, Y, ZTEMP3, ZTEMP4
;; See: <FP_SHIFT_FR1_RIGHT>
FP_SHIFT_FR0_RIGHT = $DC3A

;; Shifts FR1's mantissa right by whole bytes, raising its exponent to match, to line it up with FR0's in FADD.
;; In: A = how many bytes (1-255)
;; Out: FR1 = shifted, zeros coming in first, the bytes shifted out dropped
;; Entry: FP_SHIFT_RIGHT = shifts the number at X in zero page
;; Uses: A, X, Y, ZTEMP3, ZTEMP4
FP_SHIFT_FR1_RIGHT = $DC3E

FP_SHIFT_RIGHT = $DC40

FP_SHIFT_RIGHT_LOOP = $DC46

FP_SHIFT_RIGHT_BYTE = $DC48

;; Shifts the twelve bytes of FR0 and FRE a byte right, for FMUL and FDIV.
;; In: FR0, FRE = the product or quotient
;; Out: FR0..FRE+5 = shifted, FR0 = 0, the last byte of FRE dropped
;; Uses: A, X
;; Keeps: Y
FP_SHIFT_PRODUCT_RIGHT = $DC62

FP_SHIFT_PRODUCT_RIGHT_LOOP = $DC64

;; Writes FR0's ten digits to LBUFF as text, with a decimal point among them, for FASC.
;;
;; The digits are left unchanged: FASC trims and marks them afterwards. Once the point is written, ZTEMP4 counts on
;; down from the point's character code, so it is never written again.
;; In: FR0 = the number, A = how many mantissa bytes (digit pairs) come before the point (0-5)
;; Out: LBUFF = the ten digits and the point, Y = 11, X = 5
;; Uses: A, ZTEMP4
;; See: <FP_FIND_LAST_DIGIT>
FP_WRITE_DIGITS = $DC70

FP_WRITE_DIGITS_LOOP = $DC76

;; Writes the decimal point to LBUFF at Y when its time has come, for <FP_WRITE_DIGITS>.
;; In: ZTEMP4 = 0 when the point is due, Y = where to write it
;; Out: A = ZTEMP4, or the point when written, Y = past it when written
;; Keeps: X
FP_WRITE_POINT = $DC93

FP_WRITE_POINT_DONE = $DC9C

;; Writes a digit to LBUFF at Y as its character.
;; In: A = the digit (0-9), Y = where to write it
;; Out: Y = past it, A = the character
;; Keeps: X
FP_WRITE_DIGIT = $DC9D

;; Writes a character to LBUFF at Y.
;; In: A = the character, Y = where to write it
;; Out: Y = past it
;; Keeps: A, X
FP_WRITE_CHARACTER = $DC9F

;; Finds the last character of FASC's number in LBUFF, ignoring trailing zeros and a point with nothing after it.
;;
;; It looks back from index 10, the last of <FP_WRITE_DIGITS>' eleven characters. A point found first means every
;; digit after it was a zero, and the digit before it is the last.
;; In: LBUFF = the digits and point <FP_WRITE_DIGITS> wrote
;; Out: X = the last character's index, A = that character
;; Keeps: Y
FP_FIND_LAST_DIGIT = $DCA4

FP_FIND_LAST_DIGIT_LOOP = $DCA6

FP_FIND_LAST_DIGIT_POINT = $DCB4

FP_FIND_LAST_DIGIT_DONE = $DCB8

;; Takes FR0's first digit off, shifting the rest up a digit, for FPI to read the integer part a digit at a time.
;; In: FR0 = the number
;; Out: A = the digit taken, FR0+1..FR0+5 = shifted a digit left
;; Uses: X, Y, FRX
;; See: <FP_SHIFT_FR0_DIGIT>
FP_TAKE_FR0_DIGIT = $DCB9

;; Moves INBUFF back a byte, for FASC to put a character before its text.
;; In: INBUFF = the pointer
;; Out: INBUFF = one less
;; Uses: A
;; Keeps: X, Y
FP_DECREMENT_INBUFF = $DCC1

;; Works out the sign of FMUL's or FDIV's result and strips FR1's.
;; In: FR0, FR1 = the operands
;; Out: NSIGN = the result's sign in bit 7, FR1 = without its sign, A = FR0's exponent without its sign
;; Keeps: X, Y
FP_MUL_DIV_SIGN = $DCCF

;; Sets FMUL and FDIV up: the result's exponent, the operands' mantissas, and FR1 times ten.
;;
;; The mantissas become twelve-digit numbers in six bytes, their exponent bytes cleared, for the six-byte BCD
;; additions and subtractions: FR0's goes to FRE, FR1's stays, and ten times it goes to FR2.
;; In: A = the result's exponent without its sign, NSIGN = its sign, FR0, FR1 = the operands
;; Out: EEXP = the result's exponent byte, FRE = FR0's mantissa, FR1 = its mantissa, FR2 = ten times FR1,
;;   FR0 = 0, ZTEMP1 = 5
;; Uses: A, X, Y, FRX
FP_MUL_DIV_SETUP = $DCE0

;; Adds FR1 to FR0 as six-byte BCD numbers, for FMUL.
;; In: FR0, FR1 = the numbers
;; Out: FR0 = FR0 + FR1
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR1_TO_FR0 = $DD01

;; Adds FR2 to FR0 as six-byte BCD numbers, for FMUL.
;; In: FR0, FR2 = the numbers
;; Out: FR0 = FR0 + FR2
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR2_TO_FR0 = $DD05

;; Adds FR1 to FRE as six-byte BCD numbers, for FDIV.
;; In: FRE, FR1 = the numbers
;; Out: FRE = FRE + FR1
;; Entry: FP_ADD_FR1 = adds FR1 to the six bytes ending at X
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR1_TO_FRE = $DD09

FP_ADD_FR1 = $DD0B

;; Adds FR2 to FRE as six-byte BCD numbers, for FDIV.
;;
;; The addition runs in decimal mode, from the last byte to the first, and drops a carry out of the first.
;; In: FRE, FR2 = the numbers
;; Out: FRE = FRE + FR2
;; Entry: FP_ADD_FR2 = adds FR2 to the six bytes ending at X, FP_ADD_NUMBERS = adds the six bytes ending at Y to
;;   the six bytes ending at X
;; Uses: A, X, Y, ZTEMP4
FP_ADD_FR2_TO_FRE = $DD0F

FP_ADD_FR2 = $DD11

FP_ADD_NUMBERS = $DD13

FP_ADD_NUMBERS_LOOP = $DD19

;; Copies FR1 to FR2.
;; Out: FR2 = FR1, Y = $FF
;; Uses: A
;; Keeps: X
FP_COPY_FR1_TO_FR2 = $DD28

FP_COPY_FR1_TO_FR2_LOOP = $DD2A

;; Copies FR0 to FRE.
;; Out: FRE = FR0, Y = $FF
;; Uses: A
;; Keeps: X
FP_COPY_FR0_TO_FRE = $DD34

FP_COPY_FR0_TO_FRE_LOOP = $DD36

;; Evaluates a polynomial in FR0, from a table of coefficients highest power first.
;;
;; Works by Horner's rule, P(Z) = (...(A(n)*Z + A(n-1))*Z + ... + A(1))*Z + A(0), keeping Z in PLYARG and counting
;; the coefficients in ESIGN. It also uses whatever <FMUL> and <FADD> use. The manual's calling sequence; with one
;; coefficient it returns carry as it found it, and A = 0 counts as 256 coefficients.
;; In: FR0 = Z, X = the table's address, low byte, Y = its high byte, A = the number of coefficients
;; Out: FR0 = the polynomial's value, carry = set on overflow
;; Uses: A, X, Y, FR1, ESIGN, FPTR2, FLPTR, PLYARG
;; Errors: carry = set when a multiply or add is out of range
;; See: <FLD0R>, <FMUL>, <FADD>, <EXP_COEFFICIENTS>, <LOG_COEFFICIENTS>, <ATN_COEFFICIENTS>
PLYEVL = $DD40

PLYEVL_LOOP = $DD5B

PLYEVL_ADD = $DD6F

PLYEVL_DONE = $DD88

;; Loads FR0 from the floating point number at X/Y.
;; In: X = the number's address, low byte, Y = its high byte
;; Out: FR0 = the number, FLPTR = its address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FLD0P = takes the address from FLPTR
;; See: <FLD1R>, <FST0R>
FLD0R = $DD89

;; Loads FR0 from the floating point number FLPTR points to.
;; In: FLPTR = the number's address
;; Out: FR0 = the number, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FLD0R>
FLD0P = $DD8D

FLD0P_LOOP = $DD8F

;; Loads FR1 from the floating point number at X/Y.
;; In: X = the number's address, low byte, Y = its high byte
;; Out: FR1 = the number, FLPTR = its address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FLD1P = takes the address from FLPTR
;; See: <FLD0R>, <FMOVE>
FLD1R = $DD98

;; Loads FR1 from the floating point number FLPTR points to.
;; In: FLPTR = the number's address
;; Out: FR1 = the number, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FLD1R>
FLD1P = $DD9C

FLD1P_LOOP = $DD9E

;; Stores FR0 at X/Y.
;; In: FR0 = the number, X = where it goes, low byte, Y = the high byte
;; Out: FLPTR = the address, Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; Entry: FST0P = takes the address from FLPTR
;; See: <FLD0R>
FST0R = $DDA7

;; Stores FR0 where FLPTR points.
;; In: FR0 = the number, FLPTR = where it goes
;; Out: Y = $FF, negative = set
;; Uses: A
;; Keeps: X, carry
;; See: <FST0R>
FST0P = $DDAB

FST0P_LOOP = $DDAD

;; Copies FR0 to FR1.
;; In: FR0 = the number
;; Out: FR1 = the number, X = $FF, negative = set
;; Uses: A
;; Keeps: Y, carry, FR0
;; See: <FLD1R>
FMOVE = $DDB6

FMOVE_LOOP = $DDB8

;; Raises e to the power in FR0.
;;
;; Multiplies by log10(e) and goes on into <EXP10>, as e^X = 10^(X * log10(e)).
;; In: FR0 = the power, X
;; Out: FR0 = e^X, carry = set on overflow
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set when the result is out of range
;; See: <EXP10>, <LOG>
EXP = $DDC0

;; Raises 10 to the power in FR0.
;;
;; Splits |X| into an integer I, which <FPI> rounds to the nearest, and a fraction F = |X| - I (from -0.5 to 0.5),
;; or takes I = 0 and F = |X| when |X| is below 1. 10^F is the square of <EXP_COEFFICIENTS>' polynomial, which
;; approximates 10^(F/2); 10^I is a number made with I/2 as its power of 100 and a mantissa of 1 or 10. A negative X
;; then takes the reciprocal. It also uses whatever the arithmetic routines use.
;;
;; A result too large for the format, from X about 98 up, is reported as an overflow, and so is X from about -128
;; down, whose power of 100 overflows. A result too small, from X about -99 to -127, comes back as 0 without an
;; error, since the reciprocal is taken last; but from about -126 to -126.5 and -127 to -127.5, where 10^F * 10^I
;; overflows unchecked, it comes back as a wrong number below 1 (-126.2 gives 0.631). FPI's failure isn't checked
;; either: from 65536 up, a negative X can come back as a wrong, tiny number without an error (-65536 and -100000 do).
;; In: FR0 = the power, X
;; Out: FR0 = 10^X, carry = set on overflow
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set when the result is out of range
;; See: <EXP>, <LOG10>
EXP10 = $DDCC

EXP10_FRACTION = $DE03

EXP10_MANTISSA = $DE20

EXP10_CLEAR = $DE26

EXP10_SIGN = $DE39

EXP10_DONE = $DE4A

EXP10_OVERFLOW = $DE4B

;; The coefficients of 10^(F/2) for F from -0.5 to 1, highest power first, for <EXP10>, which squares the result.
;; See: <EXP10>, <PLYEVL>
EXP_COEFFICIENTS = $DE4D

;; log10(e), 0.4342944819, which turns a power of e into a power of 10 and a common logarithm into a natural one.
;; See: <EXP>, <LOG>
FP_LOG10_E = $DE89

;; 1.0, which <EXP10> divides to take a reciprocal.
;; See: <EXP10>
FP_ONE = $DE8F

;; Gives (x - c) / (x + c), for x in FR0 and the constant c at X/Y.
;;
;; <LOG> uses it with sqrt(10). Atari BASIC's ATN uses it with the last of <ATN_COEFFICIENTS>, 0.9999999999, for
;; about (x - 1) / (x + 1), which brings an arctangent's argument below 1, to go with <FP_PI_OVER_4>. The add's and
;; subtract's errors are not checked.
;; In: FR0 = x, X = c's address, low byte, Y = its high byte
;; Out: FR0 = (x - c) / (x + c), carry = set when the divide is out of range
;; Uses: A, X, Y, FR1, FPTR2, FLPTR, PLYARG, FPSCR
;; See: <LOG>
FP_DIFFERENCE_OVER_SUM = $DE95

;; Takes the natural logarithm of FR0.
;;
;; Takes the common logarithm, as <LOG10> describes, and divides it by log10(e).
;; In: FR0 = the number
;; Out: FR0 = its natural logarithm, carry = set for a negative number, and on the XL for 0
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set for a negative number, and on the XL for 0
;; See: <LOG10>, <EXP>
LOG = $DECD

;; Takes the common (base 10) logarithm of FR0.
;;
;; Divides the number Z by 10^Y, the largest power of 10 not above it, leaving F from 1 to 10. With t = (F - sqrt(10))
;; / (F + sqrt(10)), log10(F) = 0.5 + t * P(t^2), where P is <LOG_COEFFICIENTS>' polynomial, and log10(Z) = Y +
;; log10(F). It also uses whatever the arithmetic routines use.
;;
;; As the manual says, zero is no error: it gives about -129.5. In the XL's OS it is an error. Unlike the manual, the
;; code never reports an overflow; it returns carry clear for any number it takes, whatever the arithmetic reported.
;; In: FR0 = the number
;; Out: FR0 = its common logarithm, carry = set for a negative number, and on the XL for 0
;; Uses: A, X, Y, FR1, DIGRT, FCHRFLG, ESIGN, FPTR2, FLPTR, PLYARG, FPSCR
;; Errors: carry = set for a negative number, and on the XL for 0
;; See: <LOG>, <EXP10>
LOG10 = $DED1

LOG_COMMON = $DED3

LOG_POSITIVE = $DEDB

LOG_ODD_POWER = $DEEF

LOG_POWER_MANTISSA = $DEF3

LOG_CLEAR = $DEF9

LOG_POWER = $DF46

LOG_ADD_POWER = $DF53

LOG_DONE = $DF64

;; sqrt(10), 3.16227766, the middle of <LOG10>'s range of F, 1 to 10.
;; See: <LOG10>
FP_SQRT10 = $DF66

;; 0.5, log10(sqrt(10)), which <LOG10> adds to its polynomial's value.
;; See: <LOG10>
FP_HALF = $DF6C

;; The coefficients of P, where log10(F) = 0.5 + t * P(t^2) and t = (F - sqrt(10)) / (F + sqrt(10)), for F from 1 to
;; 10, highest power first.
;; See: <LOG10>, <PLYEVL>
LOG_COEFFICIENTS = $DF72

;; The coefficients of P, where atan(x) = x * P(x^2) for x from -1 to 1, highest power first.
;;
;; The package never reads them; Atari BASIC reads them by address for its ATN. The last is 0.9999999999, as in
;; <EXP_COEFFICIENTS>, and BASIC also uses it as the c of <FP_DIFFERENCE_OVER_SUM>, so an argument beyond 1 is
;; brought below it with (x - c) / (x + c), adding <FP_PI_OVER_4>.
;; See: <PLYEVL>, <FP_PI_OVER_4>, <FP_DIFFERENCE_OVER_SUM>
ATN_COEFFICIENTS = $DFAE

;; pi/4, 0.7853981634, atan(1), for an arctangent of an argument beyond 1; the package never reads it.
;; See: <ATN_COEFFICIENTS>
FP_PI_OVER_4 = $DFF0

