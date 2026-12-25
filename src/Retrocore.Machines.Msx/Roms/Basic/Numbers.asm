; retrocore: style=strict

;; Reads the number at HL into the <Accumulator>, choosing the type from the number (Microsoft's <ParseNumber>).
;;
;; It starts as an integer while it fits, becomes single precision past 32767, at a point or at an E exponent, and
;; double at a seventh digit, an E exponent on a double, a D exponent or a # suffix; % makes it an integer and !
;; single. The digits go into the <Accumulator>'s mantissa as they come, up to 15 of them, and <FinishNumber> sets the
;; exponent from their count, the point and the E or D part. As the number is read, D counts the digits, B those after
;; the point, C is $FF before the point and 0 after, and E holds the exponent.
;;
;; In: HL = the text, at the number
;; Out: Accumulator = the number, ValueType = its type, HL = the text after it
;; Errors: Overflow
;; Also: FIN (MSX2TH)
.proc ParseNumber
    EX DE,HL
    LD BC,$00FF
    LD H,B
    LD L,B
    CALL CintFunction::StoreInteger     ; Accumulator = 0, an integer; HL = 0
    EX DE,HL
    LD A,[HL]                           ; first character of the number
    CP '&'                              ; an octal or hex constant
    JP Z,ReadRadixConstant
    CP '-'                              ; leading minus sign?
    PUSH AF                             ; zero flag kept, to negate at the end
    JR Z,NextCharacter
    CP '+'                              ; a leading plus is skipped too
    JR Z,NextCharacter
    DEC HL                              ; no sign, so reread the first character
    NextCharacter:
    RST $10                             ; next character, carry set for a digit
    JP C,AddNumberDigit
    CP '.'                              ; decimal point
    JP Z,ParsePoint
    CP 'e'                              ; an exponent, lowercase or capital
    JR Z,CheckExponent
    CP 'E'
    CheckExponent:
    JR NZ,CheckSuffix
    PUSH HL                             ; an E: does ELSE or EQV start here?
    RST $10                             ; GetNextCharacter
    CP 'l'
    JR Z,EndWordCheck
    CP 'L'
    JR Z,EndWordCheck
    CP 'q'
    JR Z,EndWordCheck
    CP 'Q'
    EndWordCheck:
    POP HL
    JR Z,KeywordFollows
    RST $28                             ; TestValueType
    JR NC,ParseExponent                 ; a double stays double
    XOR A
    JR ParseExponent::Convert
    KeywordFollows:
    LD A,[HL]                           ; A = the E again, which ends the number
    CheckSuffix:
    CP '%'                              ; % suffix makes it an integer
    JP Z,ParseSuffixInteger
    CP '#'                              ; # suffix makes it double
    JP Z,ParseDoubleSuffix
    CP '!'                              ; ! suffix makes it single
    JP Z,ParseDoubleSuffix::ForSingle
    CP 'd'                              ; D: exponent, double precision
    JR Z,ParseExponent
    CP 'D'
    JR NZ,FinishNumber
.endproc

;; Reads an exponent after its E or D, and goes on to scale the number by it.
;;
;; In: A = nonzero for double precision, zero for single, HL = the text, at the E or D, SP = at the
;;   sign flags, over <SaveOverflowState>
;; Entry: NextDigit = reads the next exponent digit, with D $FF for a negative exponent and E the exponent so far
.proc ParseExponent
    OR A                                ; zero flag picks single precision, nonzero double
    Convert:
    CALL ConvertToFloat                 ; make the Accumulator single or double
    RST $10                             ; GetNextCharacter
    PUSH DE
    LD D,0
    CALL ReadExponentSign               ; D = $FF for a minus
    LD C,D                              ; C = the exponent's sign
    POP DE
.endproc

;; Adds the exponent's digits into E, then ends the number at <FinishNumber>.
;;
;; An exponent that would reach 120 or more is made 128.
;;
;; In: C = $FF for a minus sign, E = the exponent so far, HL = the text
.proc EndExponent
    RST $10                             ; GetNextCharacter
    JR NC,EndExponentDigits             ; not a digit: the end
    LD A,E
    CP $0C                              ; E of 12 or more?
    JR NC,ScaleNumber
    RLCA                                ; A = exponent times 4
    RLCA
    ADD A,E                             ; A = exponent times 5
    RLCA                                ; A = exponent times 10
    ADD A,[HL]
    SUB '0'                             ; remove the ASCII bias from the digit just added
    LD E,A
    JR EndExponent
.endproc

.proc ScaleNumber
    TooLarge:
    LD E,$80                            ; cap it at 128
    JR EndExponent
.endproc

;; Negates the exponent if a minus came before it.
.proc EndExponentDigits
    INC C                               ; a minus?
    JR NZ,FinishNumber
    XOR A
    SUB E
    LD E,A                              ; negate it
.endproc

;; Ends the number: sets the <Accumulator>'s exponent, applies its sign, rounds a double, and makes -32768 an integer.
;;
;; The exponent is $40 plus the digits kept, less those after the point, plus E.
;;
;; In: D = the digits, B = those after the point, E = the exponent, HL = the text after the number, SP = at the sign
;;   flags <ParseNumber> pushed
;; Out: Accumulator = the number
;; Errors: Overflow
.proc FinishNumber
    RST $28                             ; TestValueType
    JP M,ApplySign                      ; an integer has no exponent
    LD A,[Accumulator]
    OR A
    JR Z,ApplySign                      ; zero has none
    LD A,D
    SUB B
    ADD A,E
    ADD A,$40
    LD [Accumulator],A                  ; the exponent
    OR A
    CALL M,ReportOverflow               ; out of range
    ApplySign:
    POP AF
    PUSH HL
    CALL Z,NegateNumber                 ; a leading minus
    RST $28                             ; TestValueType
    JR NC,ParseDecimalPoint             ; a double: round it
    POP HL
    RET PE                              ; not single precision, so not -32768
    PUSH HL
    LD HL,PopHlAndReturn                ; restores the text pointer either way
    PUSH HL
    CALL CheckLowestInteger             ; becomes integer -32768 if that is the value
    RET
.endproc

;; Handles a decimal point while parsing a number, ending the number at a second one.
;;
;; In: C = $FF before the first point, HL = the text, at the point
.proc ParseDecimalPoint
    CALL RoundNumber
    POP HL
    RET
.endproc

;; Reports an overflow.
.proc ReportOverflow
    JP OverflowError
.endproc

;; Takes a decimal point: the first makes an integer single precision; a second ends the number.
;;
;; In: C = $FF before the first point, HL = the text, at the point
.proc ParsePoint
    RST $28                             ; TestValueType
    INC C                               ; C goes $FF to 0 on the first decimal point
    JR NZ,FinishNumber
    JR NC,ParseIntegerSuffix::NextCharacter
.endproc

;; Ends a number with a % suffix, making it an integer.
;;
;; In: HL = the text, at the %, SP = at the sign flags, over <SaveOverflowState>
.proc ParseIntegerSuffix
    CALL ConvertToFloat
    LD A,[Accumulator]
    OR A
    JR NZ,NextCharacter
    LD D,A                              ; still zero: no digits kept
    NextCharacter:
    JP ParseNumber::NextCharacter
.endproc

;; Ends a number with a % suffix, making it an integer (<CintFunction>).
;;
;; In: HL = the text, at the %, SP = at the sign flags <ParseNumber> pushed
.proc ParseSuffixInteger
    RST $10                             ; GetNextCharacter
    POP AF                              ; the sign flags
    PUSH HL
    LD HL,PopHlAndReturn                ; last, restore the text pointer
    PUSH HL
    LD HL,CintFunction                  ; before that, make it an integer
    PUSH HL
    PUSH AF                             ; the sign flags back for FinishNumber
    JR FinishNumber
.endproc

;; Ends a number with a # (<ParseDoubleSuffix>) or ! (<ParseDoubleSuffix::ForSingle>) suffix, making it double or
;; single precision.
;;
;; In: HL = the text, at the suffix, A = '#'
;; Entry: ForSingle = zero = set for single precision, clear for double
.proc ParseDoubleSuffix
    OR A                                ; nonzero picks double precision for the # suffix
    ForSingle:
    CALL ConvertToFloat
    RST $10                             ; GetNextCharacter
    JR FinishNumber
.endproc

;; Forces the <Accumulator> to single (zero set) or double (zero clear) precision.
;;
;; In: zero = set for single precision, clear for double
;; Keeps: BC, DE, HL
.proc ConvertToFloat
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL Z,CsngFunction                 ; zero from the caller selects single precision
    POP AF
    CALL NZ,CdblFunction                ; nonzero selects double precision instead
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Takes the digit at HL into the number being read.
;;
;; A leading zero before the point is skipped. An integer is multiplied by 10 and the digit added while it fits
;; (FINDGE), and goes to single precision when it would not (FINDG1, FINDG2). In a single or double the digit is put
;; in the mantissa (<AddDigitToMantissa>); a zero before any other digit counts only for the point.
;;
;; In: A = the digit's character, HL = the text, at the digit, D, B, C = as <ParseNumber> keeps them
.proc AddNumberDigit
    SUB $30
    JP NZ,KeepDigit                     ; not a zero
    OR C
    JP Z,KeepDigit                      ; after the point it counts
    AND D
    JP Z,ParseNumber::NextCharacter     ; a leading zero: skip it
    KeepDigit:
    INC D                               ; one more digit kept
    LD A,D
    CP 7
    JR NZ,ParseDigit
    OR A
    CALL ConvertToFloat
.endproc

;; Adds the digit at HL into the number being parsed, as an integer while it fits, else as a single or
;; double.
;;
;; In: HL = the text, at the digit, carry = set, B = the digits after the point, C = $FF before the
;;   point and 0 after
;; Out: B = the digits after the point, this one included if it follows the point (going on at
;;   <ParseNumber::NextCharacter>)
.proc ParseDigit
    PUSH DE
    LD A,B                              ; C is $FF before the point and 0 after, carry is set for a digit
    ADD A,C
    INC A
    LD B,A                              ; B counts this digit only if it follows the decimal point
    PUSH BC
    PUSH HL
    LD A,[HL]
    SUB '0'                             ; A = the digit's value 0 to 9
    PUSH AF
    RST $28                             ; TestValueType
    JP P,AddDigitToFloat
    LD HL,[Accumulator+2]
    LD DE,$0CCD                         ; 3277: from here, ten times the value overflows an integer
    RST $20                             ; CompareHlDe
    JR NC,ToSingle
    LD D,H
    LD E,L
    ADD HL,HL                           ; HL = value times 4
    ADD HL,HL
    ADD HL,DE                           ; HL = value times 5
    ADD HL,HL                           ; HL = value times 10
    POP AF
    LD C,A                              ; BC = digit, B is 0 since an integer has no decimal point
    ADD HL,BC
    LD A,H
    OR A
    JP M,PushDigit                      ; sign bit set means 32767 was exceeded
    LD [Accumulator+2],HL
    Finish:
    POP HL
    POP BC
    POP DE
    JP ParseNumber::NextCharacter
    PushDigit:
    LD A,C                              ; put the digit back on the stack for the single-precision path
    PUSH AF
    ToSingle:
    CALL IntegerToSingle                ; the integer to single precision
.endproc

.proc AddDigitToFloat
    POP AF
    POP HL
    POP BC
    POP DE
    JR NZ,AddDigitToMantissa            ; not a zero
    LD A,[Accumulator]
    OR A
    LD A,0
    JR NZ,AddDigitToMantissa            ; the number has digits
    LD D,A                              ; a zero before any other digit
    JP ParseNumber::NextCharacter
.endproc

;; Puts the digit in A into the <Accumulator>'s mantissa as digit D; past the fifteenth it is dropped.
;;
;; In: A = the digit, D = its place, from 1
.proc AddDigitToMantissa
    PUSH DE
    PUSH BC
    PUSH HL
    PUSH AF
    LD HL,Accumulator
    LD [HL],1                           ; a nonzero exponent until FinishNumber
    LD A,D
    CP $10
    JR C,HaveRoom                       ; fewer than 16
    POP AF
    JR ParseDigit::Finish               ; drop it
    HaveRoom:
    INC A
    OR A
    RRA
    LD B,0
    LD C,A
    ADD HL,BC                           ; HL = its byte
    POP AF
    LD C,A
    LD A,D
    RRA
    LD A,C
    JR NC,AddDigit                      ; even: the second digit
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    AddDigit:
    OR [HL]
    LD [HL],A
    JR ParseDigit::Finish
.endproc

;; MBASIC 5.21: MATH PACKAGE, PART 3: NUMBER OUTPUT AND THE TRANSCENDENTAL FUNCTIONS
;;
;; The end of the math package: turning numbers into text, then the power operator and the functions built on
;; polynomials. GW-BASIC's MATH1.ASM and MATH2.ASM hold the same routines rewritten for the 8086 ($FOUT, $PUFOT,
;; $FOUTH, $SIN and the rest), with BIPRTU.ASM's `PRINT USING` driving the formatted output. The code itself is
;; Microsoft's Z80 math package as in the TRS-80's Level II BASIC (Level2.asm), routine for routine, so most of the
;; old names are Level II's; MBASIC adds octal and hex output, the overflow handling of ^, a new EXP, SIN and RND, and
;; fixed notation for small numbers.
;;
;; - Number output. <FormatNumber> converts the floating accumulator, of any numeric type, into text in <NumberBuffer>
;;   and returns HL at it; <PrintInteger> prints a line number with it, and <PrintInLineNumber>, which falls into it,
;;   prints " in " first. <FormatWithFlags> is the `PRINT USING` entry (Console.asm), taking the format's flags in A and
;;   its field sizes in BC: <FormatField> lays out a fixed field and <FitField> makes the number fit, marking with %
;;   one that does not. <ScaleToDigits> scales a single or double value into the 6 or 16 digit range by powers of ten,
;;   <WriteFloatDigits>, <WriteSingleDigits> and <WriteIntegerDigits> write the digits by subtracting powers of ten
;;   from <DoublePowersOfTen>, <SinglePowersOfTen> and <IntegerPowersOfTen>, and <PunctuateDigit> inserts the decimal
;;   point and the commas as they fall due. <FormatShortest> is MBASIC's: it prints a small number such as 1E-06 as
;;   .000001 when that needs no more than 7 places, or 15 in double precision.
;; - <FormatOctal> and <FormatHex> convert an integer into octal or hex digits for `OCT$` and `HEX$` (Strings.asm).
;; - The power operator (<RaiseToPower>, whose address <PushPowerOperand> stacks) and SQR raise a number to a power as
;;   EXP(power * LOG(base)). EXP, SIN, COS, TAN and ATN reduce their argument and evaluate a polynomial with
;;   <EvaluatePolynomial> or <EvaluateOddPolynomial>, whose coefficient tables follow each function. RND steps a seed
;;   through tables of multipliers and addends.
;;
;; $3112-$397C. Its main entry points are <PrintInteger>, <FormatNumber>, <FormatWithFlags>, <FormatOctal>,
;; <FormatHex>, the functions in <FunctionTable> (Tables.asm), <RaiseToPower>, <RandomWithoutArgument> for RND
;; without an argument (Evaluator.asm) and <EvaluatePolynomial>, which LOG uses (Math1.asm).
;; Prints " in " and then the line number in HL, as in "Break in 100".
;;
;; In: HL = the line number
;; Also: INPRT (GWBAS)
.proc PrintInLineNumber
    PUSH HL
    LD HL,InText
    CALL PrintText
    POP HL
.endproc

;; Prints the integer in HL as a decimal number, without a leading space.
;;
;; <PrintInLineNumber>, just above, prints " in " and falls in here.
;;
;; In: HL = the number, unsigned
;; Also: LINPRT (GWBAS)
.proc PrintInteger
    LD BC,PrintTextAfter                ; return through PrintTextAfter, which prints the text after the sign position
    PUSH BC
    CALL CintFunction::StoreInteger     ; the Accumulator = HL as an integer
    XOR A                               ; A = 0: free format
    LD [Scratch3],A                     ; no format flags
    LD HL,NumberBuffer+1
    LD [HL],$20
    OR [HL]                             ; force NZ so the value is not treated as zero
    JR FormatMagnitude
.endproc

;; Converts the floating accumulator to text in free format, returning its address in HL.
;;
;; A positive number starts with a space, a negative one with -. Single and double precision use E or D notation
;; when the number is too large or too small for its digits: see <FormatShortest>.
;;
;; In: Accumulator = the number, ValueType = its type
;; Out: HL = the text in <NumberBuffer>, its sign first, ending in a zero byte
;; Also: FOUT (GWBAS, MSX2TH)
.proc FormatNumber
    XOR A                               ; A = 0: no PRINT USING flags
.endproc

;; Converts the floating accumulator to text under `PRINT USING`'s format flags.
;;
;; In: 
;;   A       = the flags: bit 7 = a `PRINT USING` field, bit 6 = commas, bit 5 = leading asterisks, bit 4 = a
;;   leading $, bit 3 = a + on positive numbers, bit 2 = the sign after the number, bit 0 = exponential
;;   notation (^^^^)
;;   B       = the field's digits before the decimal point, C = the places after it, counting the point
;;   Accumulator = the number, ValueType = its type
;;
;; Out: HL = the text in <NumberBuffer>, ending in a zero byte
;; Also: PUFOUT (GWBAS, MSX2TH)
.proc FormatWithFlags
    CALL StartNumberText
    AND $08                             ; bit 3 asks for a + sign on positive numbers
    JR Z,StoreSign
    LD [HL],'+'                         ; the + replaces the leading space

    ;; Puts the sign in the sign position at HL and makes the accumulator positive, continuing at <FormatMagnitude>.
    StoreSign:
    EX DE,HL                            ; DE keeps the buffer pointer while the sign is tested
    CALL GetSign
    EX DE,HL
    JP P,FormatMagnitude
    LD [HL],'-'                         ; negative: put a - in the sign position
    PUSH BC
    PUSH HL
    CALL NegateNumber                   ; print the magnitude, the sign is already stored
    POP HL
    POP BC
    OR H                                ; force NZ so FormatMagnitude does not treat the value as zero
.endproc

;; Writes the accumulator's digits after the sign at HL, dispatching on the type and the format.
;;
;; In: HL = the sign position, zero = set if the value is zero
.proc FormatMagnitude
    INC HL
    LD [HL],'0'                         ; the text for zero is a single 0
    LD A,[Scratch3]                     ; A = the PRINT USING format flags
    LD D,A
    RLA                                 ; bit 7 set means a PRINT USING field
    LD A,[ValueType]                    ; A = the value's type: 2 integer, 4 single, 8 double
    JP C,FormatField                    ; PRINT USING: format into a fixed field
    JP Z,FormatFreeExponent::EndText    ; zero: the 0 already stored is the number
    CP 4
    JP NC,FormatFree                    ; single and double take the floating-point path
    LD BC,0                             ; B = 0 and C = 0: no decimal point and no commas
    CALL WriteIntegerDigits
.endproc

;; Blanks (or star-fills) the leading zeros and commas, adding $ and the sign as the format asks.
;;
;; In: NumberBuffer+1 = the formatted number, Work3 = the format flags
;; Out: HL = the number's first character, B = its sign character, zero = clear if the sign goes after
;;   the number (bit 2)
.proc TidyLeadingCharacters
    LD HL,NumberBuffer+1                ; the sign position
    LD B,[HL]                           ; B = the sign character, kept for later
    LD C,' '                            ; C = the fill for leading zeros, normally a space
    LD A,[Scratch3]
    LD E,A
    AND $20                             ; bit 5 asks for leading asterisks
    JR Z,BlankCharacter
    LD A,B
    CP C                                ; a space in the sign position means a positive number
    LD C,'*'                            ; fill with * instead of spaces
    JR NZ,BlankCharacter
    LD A,E
    AND $04                             ; a sign after the number stays a space
    JR NZ,BlankCharacter
    LD B,C                              ; a positive number gets a * in its sign position too
    BlankCharacter:
    LD [HL],C                           ; blank out the sign position or a leading zero
    RST $10                             ; GetNextCharacter
    JR Z,KeepZero
    CP 'E'                              ; an exponent marker: the number is all zeros, keep one 0
    JR Z,KeepZero
    CP 'D'
    JR Z,KeepZero
    CP '0'                              ; keep blanking leading zeros
    JR Z,BlankCharacter
    CP ','                              ; and leading commas
    JR Z,BlankCharacter
    CP '.'                              ; a decimal point: keep one 0 before it
    JR NZ,AddDollar
    KeepZero:
    DEC HL                              ; step back to the last blanked position
    LD [HL],'0'                         ; put a 0 there so the number is not empty
    AddDollar:
    LD A,E
    AND $10                             ; bit 4 asks for a leading $
    JR Z,AddSign
    DEC HL
    LD [HL],'$'                         ; the $ goes just before the first digit
    AddSign:
    LD A,E
    AND $04                             ; bit 2 puts the sign after the number
    RET NZ                              ; the caller appends it
    DEC HL
    LD [HL],B                           ; the sign goes just before the first digit
    RET
.endproc

;; Formats the double-precision <Accumulator> in free format: fixed notation from 0.01 to below 10^14, else E notation
;; with one digit before the point.
;;
;; Out: HL = NumberBuffer, DE = the end of the text
.proc FormatFree
    PUSH HL
    CALL GetMantissaLength              ; B = 14 digits
    LD D,B
    INC D
    LD BC,$0300
    LD A,[Accumulator]
    SUB $3F                             ; A = the digits before the point, plus one
    JR C,WriteDigits                    ; below 0.01: E notation
    INC D
    CP D
    JR NC,WriteDigits
    Fixed:
    INC A                               ; fixed notation: B = the digits before the point, plus two
    LD B,A
    LD A,2                              ; so that the exponent computed next is zero
    WriteDigits:
    SUB 2                               ; A = the exponent to print, zero for fixed notation
    POP HL
    PUSH AF                             ; save the exponent for after the digits
    CALL PunctuateFirstDigit            ; the point and leading zeros of a number below 1 in fixed notation
    LD [HL],'0'                         ; a leading 0
    CALL Z,LoadBcde::IncrementHl        ; kept only when the decimal point comes first
    CALL WriteFloatDigits
.endproc

;; Strips the trailing zeros and a bare decimal point from the formatted number, then adds any exponent.
.proc StripTrailingZeros
    DEC HL                              ; back up over a trailing zero
    LD A,[HL]
    CP '0'
    JR Z,StripTrailingZeros
    CP '.'                              ; a bare trailing decimal point goes too
    CALL NZ,LoadBcde::IncrementHl
    POP AF                              ; A = the exponent to print
    JR Z,EndNumberText
.endproc

;; Writes an E exponent with its sign and two digits at HL, then ends the text.
;;
;; In: A = the power of ten, the flags set by it, HL = where it goes
;; Out: HL = NumberBuffer, DE = the end of the text
.proc FormatFreeExponent
    LD [HL],$45                         ; E
    INC HL
    LD [HL],'+'                         ; assume a positive exponent
    JP P,SplitDigits
    LD [HL],'-'
    CPL                                 ; make the exponent positive
    INC A
    SplitDigits:
    LD B,'0'-1
    CountTens:
    INC B                               ; B = the tens digit
    SUB $0A
    JR NC,CountTens
    ADD A,'0'+10                        ; undo the extra subtract: the units digit
    INC HL
    LD [HL],B
    INC HL
    LD [HL],A
    EndText:
    INC HL
.endproc

;; Ends the formatted text at HL with a zero byte and returns its start.
;;
;; In: HL = the end of the text
;; Out: HL = <NumberBuffer>+1, DE = the end of the text
.proc EndNumberText
    LD [HL],0
    EX DE,HL                            ; DE = the end of the text
    LD HL,NumberBuffer+1
    RET
.endproc

;; Formats the accumulator into a `PRINT USING` field.
;;
;; In: A = <ValueType>, D = the format flags (as <FormatWithFlags>), HL = <NumberBuffer>+2, BC = the field sizes
;;   (as <FormatWithFlags>)
;; Out: HL = the field in <NumberBuffer>, ending in a zero byte
.proc FormatField
    INC HL
    PUSH BC                             ; save the field sizes
    CP 4
    LD A,D                              ; A = the format flags
    JP NC,FormatFloatField              ; single and double precision
    RRA                                 ; bit 0 asks for exponential notation
    JP C,FormatIntegerExponential       ; an integer with ^^^^: convert it to single precision
    LD BC,$0603                         ; B = 5 digits plus one, C = 2 before the comma plus one, if commas are wanted
    CALL ClearCommaCount
    POP DE                              ; D = the digits wanted before the decimal point, E = the places after
    LD A,D
    SUB 5                               ; an integer has at most 5 digits
    CALL P,WriteZeros                   ; a wider field: pad with leading zeros
    CALL WriteIntegerDigits
.endproc

;; Writes the zeros after the decimal point of a fixed field, then finishes at <FinishField>.
;;
;; In: E = the places after the decimal point, counting the point, HL = the end of the digits
.proc PadDecimalPlaces
    LD A,E
    OR A
    CALL Z,DecrementA::DecrementHl      ; no places after the point: drop the decimal point
    DEC A                               ; one place is the point itself
    CALL P,WriteZeros                   ; an integer has no fraction: the rest are zeros
.endproc

;; Finishes a fixed field: adds a trailing sign, tidies the leading characters, and makes the number fit.
;;
;; In: D = the digits wanted before the decimal point, HL = the end of the text, Work2 = the decimal point
;; Out: HL = the field's start
.proc FinishField
    PUSH HL
    CALL TidyLeadingCharacters          ; blank the leading zeros, add $ and the sign
    POP HL
    JR Z,EndText
    LD [HL],B                           ; append the sign after the digits
    INC HL
    EndText:
    LD [HL],0                           ; end the text
    LD HL,NumberBuffer                  ; one byte early: FitField steps onto the start
.endproc

;; Drops leading zeros until the number fits the digits wanted before the point, or marks it with % if it can't.
;;
;; In: D = the digits wanted before the decimal point, HL = the character before the field
;; Out: HL = the field's start
.proc FitField
    INC HL
    CheckWidth:
    LD A,[Scratch2]                     ; A = the low byte of where the decimal point is
    SUB L
    SUB D                               ; zero when the digits exactly fill the space before the point
    RET Z
    LD A,[HL]
    CP ' '                              ; skip leading blanks to the first real character
    JR Z,FitField
    CP '*'                              ; leading asterisks are blanks too
    JR Z,FitField
    DEC HL                              ; HL = the start of the field
    PUSH HL

    ;; Saves each character before the zero to be dropped: the first tagged NZ, then a sign or $ tagged Z.
    SaveCharacter:
    PUSH AF
    LD BC,SaveCharacter                 ; a sign or $ returns here, to be saved as well
    PUSH BC
    RST $10                             ; GetNextCharacter
    CP '-'
    RET Z
    CP '+'
    RET Z
    CP '$'
    RET Z
    POP BC                              ; discard the return to SaveCharacter
    CP '0'                              ; only a leading 0 can be dropped to make room
    JR NZ,MarkOverflow
    INC HL                              ; look past the 0 and the character after it
    RST $10                             ; GetNextCharacter
    JR NC,MarkOverflow
    DEC HL
    JR PopCharacter

    ;; Moves the saved characters back one place over the dropped zero, then checks again at <FitField::CheckWidth>.
    DropZero:
    DEC HL
    LD [HL],A                           ; one saved character, one place to the right
    PopCharacter:
    POP AF                              ; zero tags the saved signs, NZ the first character
    JR Z,DropZero
    POP BC                              ; discard the saved field start
    JR CheckWidth

    ;; The number doesn't fit: drop the saved characters and put a % before the field.
    MarkOverflow:
    POP AF
    JR Z,MarkOverflow
    POP HL                              ; HL = the start of the field
    LD [HL],'%'
    RET
.endproc

;; Formats a single or double value into a `PRINT USING` field, choosing exponential or fixed-point layout.
;;
;; In: A = the format flags, zero = set if single precision, HL = the first digit's position,
;;   SP = at the field sizes
;; Out: HL = the field in <NumberBuffer>, ending in a zero byte
.proc FormatFloatField
    PUSH HL
    RRA                                 ; bit 0 asks for exponential notation
    JP C,FormatExponential
    CALL GetMantissaLength
    LD D,B
    LD A,[Accumulator]
    SUB $4F                             ; 10^14 or more?
    JR C,FormatFixedField
.endproc

;; Formats a value too large for fixed point in free format with <FormatNumber>, preceded by a %.
.proc MarkTooLarge
    POP HL
    POP BC                              ; discard the field sizes
    CALL FormatNumber
    LD HL,NumberBuffer
    LD [HL],'%'
    RET
.endproc

;; Formats a single or double value in fixed point with D significant digits, padding with zeros and
;; finishing at <PadDecimalPlaces>.
.proc FormatFixedField
    CALL GetFloatSign
    CALL NZ,GetFloatExponent            ; scale a nonzero value, A = the powers of ten applied
    POP HL
    POP BC
    JP M,FormatFraction                 ; scaled up: the value has digits after the point
    PUSH BC
    LD E,A                              ; E = the powers of ten divided out, trailing zeros to add
    LD A,B
    SUB D                               ; A = the leading zeros the field needs
    SUB E
    CALL P,WriteZeros
    CALL SetDigitCounters               ; set up the point and comma counters
    CALL WriteFloatDigits               ; write the significant digits
    OR E                                ; the powers of ten divided out come back as zeros
    CALL NZ,WritePunctuatedZeros::WriteZero
    OR E
    CALL NZ,PunctuateDigit
    POP DE                              ; D = the digits before the point, E = the places after
    JP PadDecimalPlaces
.endproc

;; Formats a fixed-point value that has digits after the decimal point, dropping the digits that don't fit.
.proc FormatFraction
    LD E,A                              ; E = the powers of ten multiplied in, a negative count
    LD A,C                              ; A = the places wanted after the decimal point
    OR A
    CALL NZ,DecrementA                  ; one of them is the point itself
    ADD A,E                             ; A = the digits that won't fit and must go
    JP M,SaveCount
    XOR A                               ; nothing to drop
    SaveCount:
    PUSH BC
    PUSH AF
    DropDigit:
    CALL M,CountTrailingDigits          ; divide by ten once per digit to drop
    POP BC
    LD A,E
    SUB B                               ; E = the scale left after the digits dropped
    POP BC
    LD E,A
    ADD A,D
    LD A,B
    JP M,NoWholeDigits                  ; negative: no digits before the decimal point
    SUB D                               ; A = the leading zeros the field needs
    SUB E
    CALL P,WriteZeros
    PUSH BC
    CALL SetDigitCounters
    JR WriteDigits

    ;; No digits before the point: zeros, the point, more zeros, then the digits.
    NoWholeDigits:
    CALL WriteZeros
    LD A,C                              ; A = the places wanted after the decimal point
    CALL WriteDecimalPoint
    LD C,A
    XOR A
    SUB D                               ; A = the zeros between the point and the first digit
    SUB E
    CALL WriteZeros
    PUSH BC
    LD B,A                              ; no more points or commas
    LD C,A
    WriteDigits:
    CALL WriteFloatDigits
    POP BC
    OR C                                ; any places wanted after the decimal point?
    JR NZ,PadPlaces
    LD HL,[Scratch2]                    ; none: end at the decimal point

    ;; Writes the trailing zeros the field still needs, then finishes at <FinishField>.
    PadPlaces:
    ADD A,E
    DEC A
    CALL P,WriteZeros
    LD D,B                              ; D = the digits before the point, for FinishField
    JP FinishField
.endproc

;; Formats an integer in `PRINT USING`'s exponential layout, by converting it to single precision first.
.proc FormatIntegerExponential
    PUSH HL
    PUSH DE                             ; keep the format flags in D
    CALL IntegerToSingle
    POP DE
.endproc

;; Formats a single or double value in PRINT USING's exponential form.
.proc FormatExponential
    CALL GetMantissaLength
    LD E,B
    CALL GetFloatSign                   ; GetFloatSign
    PUSH AF
    CALL NZ,GetFloatExponent            ; scale a nonzero value, A = the powers of ten applied
    POP AF
    POP HL
    POP BC
    PUSH AF                             ; save the scale and the zero-value carry
    LD A,C                              ; A = the places wanted after the decimal point
    OR A
    PUSH AF
    CALL NZ,DecrementA                  ; one of them is the point itself
    ADD A,B
    LD C,A                              ; C = the digit positions in the field
    LD A,D
    AND $04                             ; bit 2 set means the sign follows the number
    CP 1
    SBC A,A                             ; A = $FF if the sign leads the field, else 0
    LD D,A
    ADD A,C                             ; a leading sign takes one digit position
    LD C,A
    SUB E                               ; A = the digits beyond the precision, negative to drop
    PUSH AF
    JP P,FormatExponentialDigits
    CALL CountTrailingDigits            ; drop the digits that don't fit
    JR NZ,FormatExponentialDigits
    PUSH HL
    CALL ShiftRightOneDigit             ; rounding made another digit
    LD HL,Accumulator
    INC [HL]
    POP HL
.endproc

.proc FormatExponentialDigits
    POP AF
    PUSH BC
    PUSH AF
    JP M,CountDigits                    ; digits were dropped: count them as zeros to add
    XOR A
    CountDigits:
    CPL
    INC A
    ADD A,B
    INC A
    ADD A,D
    LD B,A                              ; B = the digits before the point, plus one
    LD C,0                              ; no commas in exponential notation
    CALL Z,PunctuateFirstDigit
    CALL WriteFloatDigits               ; write the digits
    POP AF
    CALL P,WritePunctuatedZeros         ; zeros for the places past the precision
    CALL PunctuateDigit                 ; the point may fall after the last digit
    POP BC
    POP AF
    JR NZ,AdjustExponent
    CALL DecrementA::DecrementHl        ; no places after the point: back up over the last character
    LD A,[HL]
    CP '.'
    CALL NZ,LoadBcde::IncrementHl       ; and keep it unless it is the point
    LD [Scratch2],HL                    ; where the point is, or would be
    AdjustExponent:
    POP AF
    LD A,[Accumulator]
    JR Z,FinishExponent                 ; no power of ten
    ADD A,E                             ; A = the exponent to print, adjusted for the field
    SUB B
    SUB D
    FinishExponent:
    PUSH BC
    CALL FormatFreeExponent             ; write the E or D exponent
    EX DE,HL                            ; HL = the end of the text
    POP DE                              ; D = the digits before the point, for FinishField
    JP FinishField
.endproc

;; Writes A zeros at HL.
;;
;; In: A = the count, HL = where they go
;; Out: A = 0, HL = after the zeros
;; Keeps: BC, DE
.proc WriteZeros
    OR A
    NextZero:
    RET Z
    DEC A
    LD [HL],'0'
    INC HL
    JR NextZero
.endproc

;; Writes A zeros at HL with the decimal point or commas between them as they fall due, or nothing if zero is
;; set.
;;
;; In: A = the count, zero = set to write nothing, BC = the counters of <PunctuateDigit>, HL = where they go
;; Out: A = 0, HL = after the zeros
;; Entry: WriteZero = writes a zero before checking for the point
.proc WritePunctuatedZeros
    JR NZ,WriteZero
    CountZero:
    RET Z
    CALL PunctuateDigit                 ; the point or a comma, if one is due here
    WriteZero:
    LD [HL],'0'
    INC HL
    DEC A
    JR CountZero
.endproc

;; Sets B to the digits before the decimal point, plus one, and C to count down to the first comma.
;;
;; In: D = the significant digits, E = the powers of ten divided out, Work3 = the format flags
;; Out: B = E+D+1, C = the digits before the first comma, plus one, or 0 for no commas
;; Keeps: DE, HL
.proc SetDigitCounters
    LD A,E
    ADD A,D
    INC A
    LD B,A                              ; B = the digits before the decimal point, plus one
    INC A
    SubtractThree:
    SUB 3
    JR NC,SubtractThree
    ADD A,5                             ; C = the digits before the first comma, plus one
    LD C,A
.endproc

;; Clears the comma counter in C unless the format flags ask for commas.
;;
;; In: C = the comma counter, Work3 = the format flags
;; Out: C = unchanged, or 0 if bit 6 is clear
;; Keeps: B, DE, HL
.proc ClearCommaCount
    LD A,[Scratch3]
    AND $40                             ; bit 6 asks for commas
    RET NZ
    LD C,A                              ; A is 0 here: no commas
    RET
.endproc

;; Counts a digit off B like <PunctuateDigit>, but for a B of zero or less writes the decimal point and the zeros of a
;; number below 0.01 in fixed notation, all but the last, which <FormatFree> writes.
;;
;; MBASIC's: <FormatFree> calls it before the first digit, where Level II calls <PunctuateDigit>.
;;
;; In: B = the digits before the decimal point (negative for zeros after it), plus two, C = the comma counter,
;;   HL = where to write
;; Out: BC = counted down, HL = after anything written, Work2 = the decimal point's address,
;;   zero = set if the point or a comma was written
;; Keeps: A, DE
.proc PunctuateFirstDigit
    DEC B
    JP P,PunctuateDigit::CheckPoint     ; a digit before the point: as PunctuateDigit
    LD [Scratch2],HL
    LD [HL],'.'
    WriteZero:
    INC HL
    LD [HL],'0'                         ; a zero for each place before the first digit, less one
    INC B
    LD C,B
    JR NZ,WriteZero
    INC HL
    RET
.endproc

;; Counts a digit off B, writing the decimal point at HL when it is due, or a comma when C counts down.
;;
;; In: B = the digits left before the decimal point, plus one, C = those before the next comma, plus one, 0 for no
;;   commas, HL = where to write
;; Out: BC = counted down, HL = after anything written, Work2 = the decimal point's address,
;;   zero = set if the point or a comma was written
;; Keeps: A, DE
.proc PunctuateDigit
    DEC B
    CheckPoint:
    JR NZ,WriteDecimalPoint::CheckComma
.endproc

;; Writes the decimal point at HL and records its address in <Scratch2>.
;;
;; In: B = 0 when a digit brings it here, HL = where it goes
;; Out: C = B, 0 for no commas after the point (<FormatFraction> sets C itself), HL = after the point
;; Keeps: A, DE
.proc WriteDecimalPoint
    LD [HL],'.'
    LD [Scratch2],HL                    ; remember where the point went
    INC HL
    LD C,B                              ; C = 0: no commas after the decimal point
    RET

    ;; Counts C down to the next thousands separator, writing a comma every third digit.
    CheckComma:
    DEC C
    RET NZ
    LD [HL],','
    INC HL
    LD C,3                              ; the next comma three digits later
    RET
.endproc

;; Writes the integer value of a single or double accumulator at HL as decimal digits, rounding it first.
;;
;; In: Accumulator = a value scaled by <ScaleToDigits>, BC = the counters of <PunctuateDigit>, HL = where to write
;; Out: HL = after the digits, which end in a zero byte, A = 0
;; Keeps: DE
.proc WriteFloatDigits
    PUSH DE
    PUSH HL
    PUSH BC
    CALL GetMantissaLength
    LD A,B
    POP BC
    POP HL
    LD DE,Accumulator+1                 ; the first digits
    SCF                                 ; carry: the first digit of a byte
.endproc

.proc CopyDigits
    NextDigit:
    PUSH AF
    CALL PunctuateDigit
    LD A,[DE]
    JR NC,SecondDigit
    RRA
    RRA
    RRA
    RRA
    JR WriteDigit
    SecondDigit:
    INC DE
    WriteDigit:
    AND $0F
    ADD A,$30                           ; as a character
    LD [HL],A
    INC HL
    POP AF
    DEC A
    CCF                                 ; the other digit next
    JR NZ,CopyDigits
    JR FinishDigits
.endproc

;; Writes the integer in <Accumulator> as five decimal digits at HL, with the decimal point and commas as they fall
;; due.
;;
;; In: Accumulator = the integer, BC = the counters of <PunctuateDigit>, HL = where to write
;; Out: HL = after the digits, which end in a zero byte, A = 0
;; Keeps: DE
.proc WriteIntegerDigits
    PUSH DE
    LD DE,PowersOfTen                   ; 10000 down to 1
    LD A,5                              ; five digits for a full integer
.endproc

;; Writes A digits of <Accumulator> at HL using the 16-bit powers of ten at DE.
.proc WriteDigitsFromTable
    CALL PunctuateDigit
    PUSH BC
    PUSH AF
    PUSH HL
    EX DE,HL
    LD C,[HL]                           ; BC = this power of ten
    INC HL
    LD B,[HL]
    PUSH BC
    INC HL
    EX [SP],HL                          ; the stack keeps the next entry, HL = this power
    EX DE,HL                            ; DE = this power of ten
    LD HL,[Accumulator+2]               ; HL = the remaining value
    LD B,'0'-1
    SubtractPower:
    INC B
    LD A,L
    SUB E                               ; subtract this power of ten
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    JR NC,SubtractPower
    ADD HL,DE                           ; add back the last one subtracted
    LD [Accumulator+2],HL               ; the remainder goes on to the next digit
    POP DE
    POP HL
    LD [HL],B                           ; store the digit
    INC HL
    POP AF
    POP BC
    DEC A
    JR NZ,WriteDigitsFromTable
.endproc

;; Puts the decimal point after the last digit if it falls there, and ends the text.
;; In: A = 0
.proc FinishDigits
    CALL PunctuateDigit                 ; the decimal point may fall after the last digit
    LD [HL],A                           ; A is 0: end the text
    POP DE
    RET
.endproc

;; 10,000 to 1, for <WriteIntegerDigits>.
PowersOfTen:
    .word 10000, 1000, 100, 10, 1

;; Writes the <Accumulator>'s number, -32768 to 65535, in binary, for `BIN$`.
;; Out: HL = the text in <NumberBuffer>, ending with a zero
;; Entry: WithBits = B bits a digit
;; Errors: Type mismatch, Overflow
;; Also: FOUTB (MSX2TH)
.proc FormatBinary
    LD B,1                              ; 1 bit a digit
    JR FormatHex::WithBits
.endproc

;; Writes the <Accumulator>'s number, -32768 to 65535, in octal, for `OCT$` and <ExpandConstant>.
;; Out: HL = the text in <NumberBuffer>, ending with a zero
;; Errors: Type mismatch, Overflow
;; Also: FOUTO (MSX2TH)
.proc FormatOctal
    LD B,3                              ; 3 bits
    JR FormatHex::WithBits
.endproc

;; Writes the <Accumulator>'s number, -32768 to 65535, in hexadecimal, for `HEX$` and <ExpandConstant>.
;; Out: HL = the text in <NumberBuffer>, ending with a zero
;; Errors: Type mismatch, Overflow
;; Also: FOUTH (MSX2TH)
.proc FormatHex
    LD B,4                              ; 4 bits
    WithBits:
    PUSH BC
    CALL ConvertToAddress
    LD DE,NumberBuffer+17
    XOR A
    LD [DE],A
    POP BC
    LD C,A

    ; Shift the digit's bits out of the number, lowest first, into C and A.
    NextDigit:
    PUSH BC
    DEC DE
    NextBit:
    AND A
    LD A,H
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    LD A,C
    RRA
    LD C,A
    DJNZ NextBit
    POP BC
    PUSH BC
    TurnBit:
    RLCA
    DJNZ TurnBit
    ADD A,'0'
    CP '9'+1
    JR C,StoreDigit
    ADD A,'A'-'9'-1

    ;; As a letter for 10 and above.
    StoreDigit:
    LD [DE],A
    POP BC
    LD A,L
    OR H
    JR NZ,NextDigit

    ; HL = the text's start.
    EX DE,HL
    RET
.endproc

;; Gives the last byte and the digits of the <Accumulator>'s mantissa for its type.
;;
;; Out: HL = <Accumulator>+7 and B = 14 for a double, with carry clear, else HL = <Accumulator>+3 and B = 6
;; Keeps: C, DE
.proc GetMantissaLength
    RST $28                             ; TestValueType
    LD HL,Accumulator+7
    LD B,$0E
    RET NC
    LD HL,Accumulator+3
    LD B,6
    RET
.endproc

;; Stores the format flags, makes the <Accumulator> double precision (<CdblFunction>), and puts a space, a positive
;; number's sign, at <NumberBuffer>+1.
;;
;; In: A = the format flags
;; Out: HL = NumberBuffer, Scratch3 = the flags
;; Errors: Type mismatch for a string
;; Keeps: A, BC, DE
.proc StartNumberText
    LD [Scratch3],A
    PUSH AF
    PUSH BC
    PUSH DE
    CALL CdblFunction                   ; double precision
    LD HL,DoubleZero
    LD A,[Accumulator]
    AND A
    CALL Z,LoadDouble                   ; a zero: all its bytes zero
    POP DE
    POP BC
    POP AF
    LD HL,NumberBuffer+1
    LD [HL],$20                         ; a space for the sign
    RET
.endproc

;; Shifts the <Accumulator>'s mantissa right by minus A digits and rounds it, for a fixed field's digits that don't
;; fit.
;;
;; The exponent stays, so the value is divided by that power of ten.
;;
;; In: A = minus the digits to drop, zero for none
;; Out: A = the digits left to the last nonzero one (<ScaleToDigits>), plus the A given; 1 for none dropped
;; Keeps: BC, DE, HL
.proc CountTrailingDigits
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CPL
    INC A
    LD E,A                              ; E = the digits to drop
    LD A,1
    JP Z,Finish
    CALL GetMantissaLength
    PUSH HL
    Loop:
    CALL ShiftRightOneDigit             ; one digit right
    DEC E
    JR NZ,Loop
    POP HL
    INC HL
    LD A,B
    RRCA
    LD B,A
    CALL RoundNumber::PropagateCarry    ; round on the byte after the last digit
    CALL ScaleToDigits                  ; A = the digits left
    Finish:
    POP BC
    ADD A,B
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Makes the <Accumulator>'s exponent byte the power of ten that its digits, taken as a whole number, need.
;;
;; MBASIC's <GetFloatExponent> scales the number by powers of ten to bring it into range; in BCD it is the exponent
;; alone.
;;
;; In: Accumulator = a positive number
;; Out: A = the exponent less $40 and the digits, the flags set by it
;; Keeps: BC, HL
.proc GetFloatExponent
    PUSH BC
    PUSH HL
    CALL GetMantissaLength
    LD A,[Accumulator]
    SUB $40
    SUB B
    LD [Accumulator],A                  ; the power of ten
    POP HL
    POP BC
    OR A
    RET
.endproc

;; Counts the <Accumulator>'s digits up to the last nonzero one.
;;
;; Out: A = the count, 0 for none
;; Keeps: BC, DE
.proc ScaleToDigits
    PUSH BC
    CALL GetMantissaLength
    Loop:
    LD A,[HL]
    AND $0F
    JR NZ,HaveCount
    DEC B
    LD A,[HL]
    OR A
    JR NZ,HaveCount
    DEC HL
    DJNZ Loop
    HaveCount:
    LD A,B
    POP BC
    RET
.endproc

;; Raises the single-precision BCDE to the power in the <Accumulator>, in double precision (<PowerDouble>), for the ^
;; operator.
;;
;; In: BC/DE = the base, Accumulator = the power
.proc PowerSingle
    CALL CopySingleToArgument           ; Argument = the base
    CALL SingleToDouble
    CALL PushArgument
    CALL SwapWithStack                  ; Accumulator = the base, the stack the power
    CALL PopArgument                    ; Argument = the power
.endproc

;; Raises the double-precision <Accumulator> to the power in <Argument>, for the ^ operator.
;;
;; A power of zero gives 1. A whole power from -32768 to 32767 is done by squaring and multiplying (<PowerInteger>'s
;; loop), as integers while both are whole numbers and the result fits, else in double precision with the base in
;; <NumberBuffer>; a negative one takes the reciprocal at the end. Any other power is EXP(power * LOG(base)).
;; <Scratch8> holds the power.
;;
;; In: Accumulator = the base, Argument = the power
;; Out: Accumulator = the result
;; Errors: Division by zero for zero to a negative power, Illegal function call for a negative base to a power that is
;;   not whole, Overflow
.proc PowerDouble
    LD A,[Argument]
    OR A
    JP Z,PowerIntegers::ToZero          ; a power of zero: 1
    LD H,A
    LD A,[Accumulator]
    OR A
    JP Z,PowerIntegers::ZeroBase        ; a base of zero
    CALL PushAccumulator
    CALL IsIntegerPower                 ; a whole power?
    JR C,NotWhole                       ; no: EXP and LOG
    EX DE,HL
    LD [Scratch8],HL                    ; Scratch8 = the power
    CALL SetDouble
    CALL PopArgument
    CALL IsIntegerPower                 ; a whole base too?
    CALL SetDouble
    LD HL,[Scratch8]
    JP NC,PowerIntegers::Whole          ; yes: as integers
    LD A,[Argument]
    PUSH AF
    PUSH HL
    CALL CopyFromArgument
    LD HL,NumberBuffer
    CALL StoreDouble                    ; NumberBuffer = the base
    LD HL,DoubleOne
    CALL LoadDouble                     ; Accumulator = 1
    POP HL
    LD A,H
    OR A
    PUSH AF
    JP P,HavePower
    XOR A
    LD C,A
    SUB L
    LD L,A
    LD A,C
    SBC A,H
    LD H,A
    HavePower:
    PUSH HL
    JP PowerIntegers::NextDoubleBit     ; the double loop
    NotWhole:
    CALL SetDouble
    CALL CopyFromArgument
    CALL SwapWithStack
    CALL LogFunction                    ; LOG of the base
    CALL PopArgument
    CALL MultiplyDouble
    JP ExpFunction                      ; EXP of it
.endproc

;; Raises the integer in DE to the integer power in HL, for the ^ operator.
;;
;; The result is an integer while it and the squares of the base stay so, and a double after that. Squares of the base
;; are multiplied together for the bits set in the power, and a negative power's result is turned into its reciprocal.
;;
;; In: DE = the base, HL = the power
;; Out: Accumulator = the result
;; Errors: Division by zero for a base of zero and a negative power, Overflow
.proc PowerIntegers
    LD A,H
    OR L
    JR NZ,CheckBase
    ToZero:
    LD HL,1                             ; a power of zero: 1
    JP Store
    CheckBase:
    LD A,D
    OR E
    JR NZ,Whole
    ZeroBase:
    LD A,H
    RLA
    JR NC,Zero                          ; zero to a positive power: 0
    JP DivisionByZeroError              ; to a negative power
    Zero:
    LD HL,0
    Store:
    JP CintFunction::StoreInteger
    Whole:
    LD [Scratch8],HL
    PUSH DE
    LD A,H
    OR A
    PUSH AF
    CALL M,NegateIntegerInHl            ; the power's magnitude
    LD B,H
    LD C,L
    LD HL,1                             ; HL = the result
    Loop:
    OR A
    LD A,B
    RRA
    LD B,A
    LD A,C
    RRA
    LD C,A
    JR NC,CheckBits                     ; the power's low bit
    CALL MultiplyPowers                 ; set: the result times the base
    JR NZ,LeaveIntegers                 ; too large: on in double precision
    CheckBits:
    LD A,B
    OR C
    JR Z,Finish                         ; no bits left
    PUSH HL
    LD H,D
    LD L,E
    CALL MultiplyPowers                 ; the base squared
    EX DE,HL
    POP HL
    JR Z,Loop                           ; still an integer
    PUSH BC
    PUSH HL
    LD HL,NumberBuffer
    CALL StoreDouble                    ; NumberBuffer = the base squared
    POP HL
    CALL IntegerToSingle::IntegerInHlToSingle
    CALL SingleToDouble
    NextDoubleBit:
    POP BC
    LD A,B
    OR A
    RRA
    LD B,A
    LD A,C
    RRA
    LD C,A
    JR NC,CheckDoubleBits               ; the power's low bit
    PUSH BC
    LD HL,NumberBuffer
    CALL MultiplyDoubleAt               ; set: the result times the base
    POP BC
    CheckDoubleBits:
    LD A,B
    OR C
    JR Z,Finish                         ; no bits left
    PUSH BC
    CALL PushAccumulator
    LD HL,NumberBuffer
    PUSH HL
    CALL LoadDouble
    POP HL
    PUSH HL
    CALL MultiplyDoubleAt               ; the base squared
    POP HL
    CALL StoreDouble
    CALL PopAccumulator
    JR NextDoubleBit
    LeaveIntegers:
    PUSH BC
    PUSH DE
    CALL CdblFunction
    CALL CopyToArgument
    POP HL
    CALL IntegerToSingle::IntegerInHlToSingle
    CALL SingleToDouble
    LD HL,NumberBuffer
    CALL StoreDouble
    CALL CopyFromArgument
    POP BC
    JR CheckDoubleBits
    Finish:
    POP AF
    POP BC
    RET P                               ; a positive power: done
    LD A,[ValueType]
    CP 2
    JR NZ,TakeReciprocal
    PUSH BC
    CALL IntegerToSingle::IntegerInHlToSingle
    CALL SingleToDouble
    POP BC
    TakeReciprocal:
    LD A,[Accumulator]
    OR A
    JR NZ,Divide                        ; a nonzero result
    LD HL,[Scratch8]
    OR H
    RET P
    LD A,L
    RRCA
    AND B
    JP OverflowError                    ; too small: its reciprocal would overflow
    Divide:
    CALL CopyToArgument
    LD HL,DoubleOne
    CALL LoadDouble                     ; Accumulator = 1
    JP DivideDouble                     ; over the result
.endproc

;; Multiplies the integers HL and DE by <MultiplyIntegers>, for the integer power.
;;
;; Out: zero = set if the product is still an integer, then in HL
;; Keeps: BC, DE
.proc MultiplyPowers
    PUSH BC
    PUSH DE
    CALL MultiplyIntegers
    LD A,[ValueType]
    CP 2
    POP DE
    POP BC
    RET
.endproc

;; Tells whether <Argument> is a whole number that fits an integer, for the power.
;;
;; Out: carry = clear if it is, with DE = it
.proc IsIntegerPower
    CALL CopyFromArgument
    CALL PushArgument
    CALL IntFunction                    ; its whole part
    CALL PopArgument
    CALL CompareWithArgument::CompareArgument ; the same?
    SCF
    RET NZ                              ; no
    JP ConvertFloatToInteger            ; yes: does it fit?
.endproc
