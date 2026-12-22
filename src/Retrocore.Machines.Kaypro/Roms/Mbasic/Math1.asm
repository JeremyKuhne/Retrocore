; retrocore: style=strict
;; MBASIC 5.21: RANDOMIZE, THE LOOP SCANS AND THE MATH PACKAGE, PART 1
;;
;; The end of the interpreter's statements, then the start of Microsoft's math package: single-precision
;; arithmetic, the floating accumulator's moves and tests, and the conversions between the numeric types. In order:
;;
;; - <RandomizeStatement> sets the seed RND starts from, asking for it with <SeedPrompt> when the statement gives none.
;; - <FindNext> and <FindWend> scan ahead from a FOR or WHILE for the NEXT or WEND that matches it, counting nested
;;   loops, so that a loop that runs no times can be skipped.
;; - <SaveOverflowState> and <ClearOverflowState> keep and clear <OverflowPrint>, which says whether an overflow's
;;   message has been printed.
;; - <AddSingle>, <SubtractSingle> and their entries <AddHalf>, <AddSingleAtHl> and <SubtractFromSingleAtHl> add and
;;   subtract single-precision numbers. They share <Normalize>, which normalizes a result and rounds it
;;   (<RoundSingle>) into the accumulator, and <ShiftMantissaRight>, which aligns a mantissa.
;; - <LogFunction> takes the natural logarithm through <LogBase2>, a rational approximation of the base-2 logarithm.
;; - <MultiplySingle>, <DivideSingle>, <MultiplyByTen> and <DivideByTen> multiply and divide, with <CombineExponents>
;;   combining the exponents.
;; - <GetSingleSign> and <GetSign> give the sign of the accumulator, for <AbsFunction> and <SgnFunction>, and
;;   <GetIntegerSign> that of HL; <NegateNumber> and <NegateFloat> negate the accumulator.
;; - <PushSingle>, <LoadSingle>, <LoadSingleFromBcde>, <CopySingleToBcde>, <LoadBcde> and <StoreSingle>, and
;;   <LoadNumber>, <StoreNumberAtHl>, <LoadFromArg>, <StoreInArg> and <CopyNumber>, sized by <ValueType>, move
;;   numbers between the accumulator, BCDE, the stack, <Argument> and memory. <UnpackSigns> restores a mantissa's
;;   hidden bit.
;; - <CompareSingle>, <CompareIntegers> and <CompareDoubleAtDe> compare single-precision, integer and double-precision
;;   numbers.
;; - <CintFunction>, <CsngFunction> and <CdblFunction> convert between the numeric types, with <SingleToInteger>,
;;   <DoubleToSingle>, <IntegerToSingle>, <SingleToDouble> and <TruncateToInteger> doing the work, and
;;   <SingleToInteger::StoreInteger>, <SingleToInteger::SetInteger>, <SetSingle> and <SingleToDouble::SetDouble>
;;   setting <ValueType>.
;;
;; Numbers are in Microsoft's binary format. A single-precision number is four bytes: the low, middle and high bytes of
;; the mantissa, then the exponent. The mantissa is a fraction from 0.5 to 1 whose top bit, always set, holds the sign
;; instead (set for negative); the exponent is the power of two plus $80, and an exponent of zero is the number zero. A
;; double-precision number has four more mantissa bytes below. The accumulator is <AccumulatorDoubleLow> (a double's low
;; four bytes), <AccumulatorLow>, <AccumulatorHigh> (the high byte and sign) and FAC (the exponent); <ResultSign> holds
;; the result's sign, complemented, while arithmetic runs. An integer is in <AccumulatorLow>. <Argument>, the second
;; double-precision operand, is <ArgumentLow> to <Argument>.
;;
;; Unlike Level II BASIC's, MBASIC's overflow and division by zero are not errors: they go to the handlers in
;; Math2.asm (<ReportProductOverflow>, <ReportOverflow>, <PopAndReportUnpackedOverflow>, <ReportUnpackedOverflow> and
;; <ReportDivisionByZero>), which print a message and go on with the largest number. The multiply and divide keep
;; their operands in their own instructions, which they patch, and keep a sticky bit for rounding. LOG uses Hart's
;; approximation 2524, as GW-BASIC's does, rather than Level II's series.
;;
;; GW-BASIC's GWMAIN.ASM ends with RANDOM, the scans and the overflow flag routines. Its 8086 math package (MATH1.ASM
;; and MATH2.ASM) is that code rewritten, so the names it doesn't have come from Level II BASIC (Level2.asm), the same
;; Z80 code. Runs at $2487-$2A6C. The main entry points are <AddSingle>, <SubtractSingle>, <MultiplySingle>,
;; <DivideSingle>, <CompareSingle>, <CompareIntegers>, <CintFunction>, <CsngFunction>, <CdblFunction> and
;; <SingleToInteger>; the double-precision arithmetic, <TruncateSingle> and the conversions to and from text are in
;; Math2.asm.

;; Sets the random number seed (the RANDOMIZE statement).
;;
;; With no argument, it prints <SeedPrompt> and reads a number from the keyboard, asking again until the line holds
;; only a number. The seed is the number as an integer, stored in the middle bytes of the seed at <LastRandomMiddle>.
;;
;; In:    HL = the text after RANDOMIZE, zero = set at the end of the statement
;; Out:   HL = the text after the statement
;; Errors: ?OV ERROR for a seed outside -32768 to 32767; Control-C at the prompt stops the program
;; Also: RANDOM (GWBAS)
.proc RandomizeStatement
    JP Z,AskForSeed                 ; no argument: ask for one
    CALL EvaluateExpression
    PUSH HL
    CALL CintFunction
    JP StoreSeed
    ;; Also: INPRG (GWBAS)
    AskForSeed:
    PUSH HL                         ; keep the text pointer
    ;; Also: INPRAG (GWBAS)
    Ask:
    LD HL,SeedPrompt                ; ask for a seed
    CALL PrintText
    CALL PromptAndReadLine          ; read a line
    POP DE                          ; DE = the text pointer
    JP C,StopWithBreak              ; Control-C: stop
    PUSH DE
    INC HL                          ; past InputComma to the line typed
    LD A,[HL]                       ; ParseNumber wants the first character in A
    CALL ParseNumber                ; read a number
    LD A,[HL]
    OR A                            ; anything after it: ask again
    JP NZ,Ask
    CALL CintFunction
    ;; Also: STRNDS (GWBAS)
    StoreSeed:
    LD [LastRandomMiddle],HL        ; the seed's middle bytes
    CALL NextRandomNumber           ; start the sequence again
    POP HL
    RET
.endproc

;; The prompt RANDOMIZE prints when it has no argument.
;; Also: RANMES (GWBAS)
SeedPrompt:
    .byte "Random number seed (-32768 to 32767)", 0

;; Scans ahead from a WHILE for the WEND that matches it.
;;
;; In:    HL = the text after WHILE
;; Out:   HL = the text at the WEND, NextScanLine = the WEND's line number
;; Errors: WHILE without WEND (29) when the program ends first
;; See:   <FindNext>
;; Also: WNDSCN (GWBAS)
.proc FindWend
    LD C,$1D                        ; WHILE without WEND
    JP FindNext::ScanForError
.endproc

;; Scans ahead from a FOR for the NEXT that matches it, so a loop that runs no times can be skipped.
;;
;; Statements are skipped one at a time, the scan stepping into the statement after a THEN or ELSE, and the
;; nesting is counted in B: each FOR (or WHILE) adds one and each NEXT (or WEND) takes one off. The variables
;; of a NEXT are skipped one by one, since NEXT J,I closes two loops. While it looks at a NEXT, <CurrentLine> is set
;; to the NEXT's line, so an error in its variables is reported there.
;;
;; In:    HL = the text after the FOR statement
;; Out:   HL = the text at the matching NEXT, about to read its variable, NextScanLine = the NEXT's line number
;; Errors: FOR without NEXT (26) when the program ends first
;; Entry: ScanForError = scans for the error number in C, FOR without NEXT or WHILE without WEND
;; Also: NXTSCN (GWBAS)
.proc FindNext
    LD C,$1A                        ; FOR without NEXT
    ;; Also: SCNCNT (GWBAS)
    ScanForError:
    LD B,$00                        ; B counts the loops open
    EX DE,HL
    LD HL,[CurrentLine]             ; the NEXT may be on this line
    LD [NextScanLine],HL
    EX DE,HL
    ;; Also: FORINC (GWBAS)
    OpenLoop:
    INC B                           ; one more loop open
    ;; Also: FNLOP (GWBAS)
    SkipStatement:
    DEC HL
    ;; Also: SCANWF (GWBAS)
    NextCharacter:
    CALL GetNextCharacter           ; skip to the end of the statement
    JP Z,EndOfStatement
    CP TOKEN_ELSE                   ; ELSE
    JP Z,CheckKeyword
    CP TOKEN_THEN                   ; THEN
    JP NZ,NextCharacter
    ;; Also: FORTRM (GWBAS)
    EndOfStatement:
    OR A                            ; a colon: look at the next statement
    JP NZ,CheckKeyword
    INC HL                          ; the end of a line: is it the program's end?
    LD A,[HL]
    INC HL
    OR [HL]                         ; a link of zero
    LD E,C                          ; E = the error, if it is
    JP Z,ReportError
    INC HL                          ; DE = the next line's number
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [NextScanLine],HL
    EX DE,HL
    ;; Also: FNNWST (GWBAS)
    CheckKeyword:
    CALL GetNextCharacter           ; the statement's keyword
    LD A,C
    CP $1A                          ; scanning for NEXT or for WEND?
    LD A,[HL]
    JP Z,CheckForNext
    CP TOKEN_WHILE                  ; WHILE: one more open
    JP Z,OpenLoop
    CP TOKEN_WEND                   ; WEND
    JP NZ,SkipStatement
    DEC B                           ; it closes a loop: the last one?
    JP NZ,SkipStatement
    RET
    ;; Also: NXTLOK (GWBAS)
    CheckForNext:
    CP TOKEN_FOR                    ; FOR: one more open
    JP Z,OpenLoop
    CP TOKEN_NEXT                   ; NEXT
    JP NZ,SkipStatement
    ;; Also: DECNXT (GWBAS)
    CloseLoop:
    DEC B                           ; it closes a loop: the last one?
    RET Z
    CALL GetNextCharacter           ; does the NEXT name a variable?
    JP Z,EndOfStatement             ; no: it closes only this loop
    EX DE,HL
    LD HL,[CurrentLine]             ; keep CurrentLine
    PUSH HL
    LD HL,[NextScanLine]            ; errors in the variable come from the NEXT's line
    LD [CurrentLine],HL
    EX DE,HL
    PUSH BC
    CALL FindVariable               ; skip the variable's name
    POP BC
    DEC HL
    CALL GetNextCharacter
    LD DE,EndOfStatement            ; the end of the NEXT: go on scanning
    JP Z,RestoreLine
    CALL CheckCharacter
    .byte ','
    DEC HL                          ; another variable: it closes another loop
    LD DE,CloseLoop
    ;; Also: TRMNXT (GWBAS)
    RestoreLine:
    EX [SP],HL                      ; restore CurrentLine, keeping the text pointer
    LD [CurrentLine],HL
    POP HL
    PUSH DE                         ; go on at DE
    RET
.endproc

;; Copies <OverflowPrint> to <OverflowSaved>, then clears <OverflowPrint>, so a caller can tell whether <ParseNumber>
;; overflowed.
;;
;; <OverflowPrint> is zero normally, when every overflow prints its message. Function calls, <ParseNumber> and
;; exponentiation set it to 1, and after one overflow it becomes 2, so a calculation prints the message only once.
;;
;; Keeps: AF, BC, DE, HL
;; Also: FINOVC (GWBAS)
.proc SaveOverflowState
    PUSH AF
    LD A,[OverflowPrint]
    LD [OverflowSaved],A
    POP AF
.endproc

;; Clears <OverflowPrint>, so every overflow prints its message again.
;;
;; Keeps: AF, BC, DE, HL
;; Also: CLROVC (GWBAS)
.proc ClearOverflowState
    PUSH AF
    XOR A
    LD [OverflowPrint],A
    POP AF
    RET
.endproc

;; Adds one half to the single-precision accumulator.
;; Also: FADDH (L2BAS)
.proc AddHalf
    LD HL,SingleHalf
.endproc

;; Adds the single-precision number at HL to the accumulator.
;;
;; In:    HL = the number
;; Also: FADDS (GWBAS)
.proc AddSingleAtHl
    CALL LoadBcde
    JP AddSingle
.endproc

;; Subtracts the accumulator from the single-precision number at HL, leaving the difference in the accumulator.
;;
;; In:    HL = the number
;; Also: FSUBS (L2BAS)
.proc SubtractFromSingleAtHl
    CALL LoadBcde
.endproc

;; Subtracts the single-precision accumulator from BCDE, leaving the difference in the accumulator.
;;
;; In:    BC/DE = the number
;; Also: FSUB (GWBAS)
.proc SubtractSingle
    CALL NegateFloat
.endproc

;; Adds BCDE to the single-precision accumulator, leaving the sum in the accumulator.
;;
;; The smaller number is shifted right to line up with the larger, and the mantissas are added or, if the signs
;; differ, subtracted; <Normalize> then normalizes and rounds the result.
;;
;; In:    BC/DE = the number
;; Also: FADD (GWBAS)
.proc AddSingle
    LD A,B
    OR A                            ; BCDE is zero: the accumulator is the sum
    RET Z
    LD A,[Fac]
    OR A
    JP Z,LoadSingleFromBcde         ; the accumulator is zero: the sum is BCDE
    SUB B                           ; the difference of the exponents
    JP NC,AddAligned                ; the accumulator is the larger already
    CPL                             ; make the difference positive
    INC A
    EX DE,HL                        ; swap the two, so BCDE is the smaller
    CALL PushSingle
    EX DE,HL
    CALL LoadSingleFromBcde
    POP BC
    POP DE
.endproc

;; Adds the smaller number BCDE to the accumulator, A bits apart, for <AddSingle>.
;;
;; In:    BC/DE = the smaller number, A = the difference of the exponents
;; Also: FADD1 (L2BAS)
.proc AddAligned
    CP $19                          ; 25 or more bits apart: BCDE adds nothing
    RET NC
    PUSH AF                         ; keep the shift
    CALL UnpackSigns                ; restore the hidden bits, A = the signs compared
    LD H,A                          ; keep the comparison
    POP AF
    CALL ShiftMantissaRight         ; line BCDE up with the accumulator
    LD A,H
    OR A
    LD HL,AccumulatorLow
    JP P,SubtractMantissa           ; the signs differ: subtract
    CALL AddMantissa                ; the same sign: add the mantissas
    JP NC,RoundSingle               ; no carry out: round it
    INC HL
    INC [HL]                        ; a carry out raises the exponent
    JP Z,ReportUnpackedOverflow     ; too large: overflow
    LD L,$01                        ; take the carry in with a one-bit shift
    CALL ShiftMantissaRight::RotateIn
    JP RoundSingle
.endproc

;; Subtracts the mantissa CDEB from the accumulator's for <AddSingle>, then normalizes and rounds the difference.
;;
;; In:    HL = <AccumulatorLow>, C/DE/B = the mantissa to subtract
;; Also: FADD3 (L2BAS)
.proc SubtractMantissa
    XOR A                           ; B = 0 minus the extra low byte
    SUB B
    LD B,A
    LD A,[HL]                       ; subtract with borrow, a byte at a time
    SBC A,E
    LD E,A
    INC HL
    LD A,[HL]
    SBC A,D
    LD D,A
    INC HL
    LD A,[HL]
    SBC A,C
    LD C,A
.endproc

;; Negates the mantissa CDEB when carry is set, then normalizes and rounds it into the accumulator.
;;
;; In:    C/DE/B = the mantissa, carry = set to negate it
;; Also: FADFLT (GWBAS)
.proc NegateAndNormalize
    CALL C,NegateMantissa           ; a borrow: the result changed sign
.endproc

;; Normalizes the mantissa CDEB and rounds it into the single-precision accumulator.
;;
;; The mantissa is shifted left a byte at a time while its top byte is zero, then a bit at a time until its top
;; bit is set, and the exponent lowered to match. A mantissa of zero, or an exponent that falls below the
;; smallest, makes the accumulator zero.
;;
;; In:    C/DE/B = the mantissa, FAC = its exponent, ResultSign = its sign in bit 7, complemented
;; Also: NORMAL (L2BAS)
.proc Normalize
    LD L,B                          ; HL holds the low bytes while shifting
    LD H,E
    XOR A                           ; A = the shift so far, in bits
    ;; Also: NORM1 (L2BAS)
    ShiftByte:
    LD B,A
    LD A,C
    OR A                            ; the top byte is not zero: shift by bits
    JP NZ,NormalizeBits::CheckTopBit
    LD C,D                          ; shift the mantissa up a whole byte
    LD D,H
    LD H,L
    LD L,A
    LD A,B
    SUB $08                         ; eight more bits of shift
    CP $E0                          ; shifted 32 bits: the mantissa was zero
    JP NZ,ShiftByte
.endproc

;; Makes the single-precision accumulator zero by clearing its exponent.
;;
;; Out:   A = 0
;; Entry: StoreExponent = stores A as the exponent
;; Also: ZERO (GWBAS)
.proc SetZero
    XOR A
    ;; Also: ZERO0 (L2BAS)
    StoreExponent:
    LD [Fac],A
    RET
.endproc

;; Shifts <Normalize>'s mantissa left a bit at a time until its top bit is set, then lowers the exponent and rounds.
;;
;; When the lower bytes are zero, the top byte is shifted alone.
;;
;; In:    C, D, H, L = the mantissa, top byte first, B = the shift so far, negative
;; Entry: ShiftBit = shifts by a bit first, CheckTopBit = tests the top bit first, Finish = finishes with the shift in B
.proc NormalizeBits
    LD A,H
    OR L
    OR D                            ; are the lower bytes zero?
    JP NZ,ShiftBit
    LD A,C
    ShiftTopByte:
    DEC B                           ; one more bit of shift
    RLA
    JP NC,ShiftTopByte              ; until a one leaves the top
    INC B                           ; that shift was one too many
    RRA                             ; put the one back
    LD C,A
    JP Finish
    ;; Also: NORM2 (L2BAS)
    ShiftBit:
    DEC B                           ; one more bit of shift
    ADD HL,HL                       ; shift the mantissa left a bit
    LD A,D
    RLA
    LD D,A
    LD A,C
    ADC A,A
    LD C,A
    ;; Also: NORM3 (L2BAS)
    CheckTopBit:
    JP P,NormalizeBits              ; until the top bit is set
    Finish:
    LD A,B                          ; A = the total shift, negative
    LD E,H                          ; back into CDEB
    LD B,L
    OR A
    JP Z,RoundSingle                ; no shift: just round
    LD HL,Fac
    ADD A,[HL]                      ; lower the exponent by the shift
    LD [HL],A
    JP NC,SetZero                   ; below the smallest exponent: zero
    JP Z,SetZero
.endproc

;; Rounds the mantissa CDE by the top bit of B and stores the number in the accumulator with its sign.
;;
;; In:    C/DE = the mantissa, B = the bits below it, FAC = the exponent, ResultSign = the sign in bit 7, complemented
;; Entry: ByA = rounds by the top bit of A instead
;; Also: ROUND (GWBAS)
.proc RoundSingle
    LD A,B                          ; the top bit of B decides the rounding
    ;; Also: ROUNDB (L2BAS)
    ByA:
    LD HL,Fac
    OR A
    CALL M,IncrementMantissa        ; round up when it is $80 or more
    LD B,[HL]                       ; B = the exponent
    INC HL
    LD A,[HL]
    AND $80                         ; the result's sign
    XOR C                           ; in place of the mantissa's top bit
    LD C,A
    JP LoadSingleFromBcde
.endproc

;; Increments the mantissa CDE for rounding, raising the exponent at HL when it wraps.
;;
;; In:    C/DE = the mantissa, HL = FAC
;; Out:   C/DE = the mantissa plus one
;; Also: ROUNDA (L2BAS)
.proc IncrementMantissa
    INC E
    RET NZ
    INC D
    RET NZ
    INC C
    RET NZ
    LD C,$80                        ; the mantissa wrapped: make it $800000
    INC [HL]                        ; and raise the exponent
    RET NZ
    JP PopAndReportUnpackedOverflow ; the exponent overflowed
.endproc

;; Adds the mantissa at HL to CDE.
;;
;; In:    HL = the mantissa's low byte, C/DE = the mantissa to add to
;; Out:   C/DE = the sum, carry = set on a carry out, HL = the mantissa's high byte
;; Keeps: B
;; Also: FADDA (L2BAS)
.proc AddMantissa
    LD A,[HL]
    ADD A,E
    LD E,A
    INC HL
    LD A,[HL]
    ADC A,D
    LD D,A
    INC HL
    LD A,[HL]
    ADC A,C
    LD C,A
    RET
.endproc

;; Negates the mantissa CDEB and complements the result's sign in <ResultSign>.
;;
;; In:    C/DE/B = the mantissa
;; Out:   C/DE/B = its negation
;; Uses:  A, HL
;; Also: NEGR (GWBAS)
.proc NegateMantissa
    LD HL,ResultSign                ; the result's sign
    LD A,[HL]
    CPL                             ; flip it
    LD [HL],A
    XOR A                           ; A and L = 0, to subtract from
    LD L,A
    SUB B                           ; negate CDEB as one 32-bit number
    LD B,A
    LD A,L
    SBC A,E
    LD E,A
    LD A,L
    SBC A,D
    LD D,A
    LD A,L
    SBC A,C
    LD C,A
    RET
.endproc

;; Shifts the mantissa CDEB right by A bits, collecting the bits shifted out in B for rounding.
;;
;; Whole bytes go first. When only C has bits left, it is shifted alone until a one leaves it.
;;
;; In:    C/DE = the mantissa, A = the number of bits
;; Out:   C/DE/B = the mantissa shifted
;; Uses:  A, L
;; Keeps: H
;; Entry: RotateIn = rotates carry into C and shifts the rest, for L - 1 more bits
;; Also: SHIFTR (L2BAS)
.proc ShiftMantissaRight
    LD B,$00                        ; B collects the bits shifted out
    ;; Also: SHFTR1 (L2BAS)
    ShiftByte:
    SUB $08                         ; 8 or more bits still to shift?
    JP C,ShiftBits                  ; fewer: shift by bits
    LD B,E                          ; move the mantissa down a whole byte
    LD E,D
    LD D,C
    LD C,$00
    JP ShiftByte
    ;; Also: SHFTR2 (L2BAS)
    ShiftBits:
    ADD A,$09                       ; L = the bits still to shift, plus one
    LD L,A
    LD A,D
    OR E
    OR B                            ; only C has bits: shift it alone
    JP NZ,NextBit
    LD A,C
    ShiftHighByte:
    DEC L
    RET Z
    RRA
    LD C,A
    JP NC,ShiftHighByte             ; until a one leaves C
    JP RotateRest                   ; then carry it into the rest
    ;; Also: SHFTR3 (L2BAS)
    NextBit:
    XOR A                           ; clear carry, so a zero enters the top
    DEC L
    RET Z
    LD A,C
    ;; Also: SHRADD (L2BAS)
    RotateIn:
    RRA                             ; carry enters the top byte
    LD C,A
    RotateRest:
    LD A,D
    RRA
    LD D,A
    LD A,E
    RRA
    LD E,A
    LD A,B
    RRA
    LD B,A
    JP NextBit                      ; the next bit
.endproc

;; The single-precision constant 1.0.
;; Also: FONE (L2BAS)
SingleOne:
    .byte $00, $00, $00, $81

;; The numerator P of <LogBase2>'s approximation, Hart's 2524: a count of 4, then the coefficients, highest power
;; first.
;; Also: LOGP (GWBAS)
LogNumerator:
    .byte 4
    .byte $9A, $F7, $19, $83        ; 4.8114746
    .byte $24, $63, $43, $83        ; 6.105852
    .byte $75, $CD, $8D, $84        ; -8.86266
    .byte $A9, $7F, $83, $82        ; -2.054667

;; The denominator Q of <LogBase2>'s approximation: a count of 4, then the coefficients, highest power first.
;; Also: LOGQ (GWBAS)
LogDenominator:
    .byte 4
    .byte $00, $00, $00, $81        ; 1.0
    .byte $E2, $B0, $4D, $83        ; 6.427842
    .byte $0A, $72, $11, $83        ; 4.545171
    .byte $F4, $04, $35, $7F        ; 0.3535534

;; Replaces the single-precision accumulator with its natural logarithm (the LOG function).
;;
;; Errors: ?FC ERROR when the argument is zero or negative
;; Also: FN_LOG (L2BAS)
.proc LogFunction
    CALL GetSingleSign
    OR A                            ; parity even: zero or -1
    JP PE,IllegalFunctionCall       ; no logarithm of zero or less
    CALL LogBase2
    LD BC,$8031                     ; BCDE = ln 2, 0.6931472
    LD DE,$7218
    JP MultiplySingle
.endproc

;; Replaces the single-precision accumulator with its base-2 logarithm.
;;
;; The exponent is the logarithm's whole part. The mantissa, as a number x from 0.5 to 1, gives the rest as
;; P(x) / Q(x), from <LogNumerator> and <LogDenominator>.
;;
;; In:    FAC = the argument's exponent, not zero, AccumulatorHigh = its high byte, positive
.proc LogBase2
    CALL CopySingleToBcde           ; BCDE = the argument
    LD A,$80
    LD [Fac],A                      ; the accumulator = the mantissa, x
    XOR B                           ; A = the exponent, less the bias
    PUSH AF
    CALL PushSingle                 ; keep x
    LD HL,LogNumerator
    CALL EvaluatePolynomial         ; P(x)
    POP BC                          ; BC/HL = x
    POP HL
    CALL PushSingle                 ; keep P(x)
    EX DE,HL
    CALL LoadSingleFromBcde         ; the accumulator = x
    LD HL,LogDenominator
    CALL EvaluatePolynomial         ; Q(x)
    POP BC                          ; BCDE = P(x)
    POP DE
    CALL DivideSingle               ; P(x) / Q(x)
    POP AF
    CALL PushSingle
    CALL ByteToSingle               ; the exponent as a number
    POP BC
    POP DE
    JP AddSingle                    ; plus the fraction
.endproc

;; Multiplies BCDE by the single-precision accumulator, leaving the product in the accumulator.
;;
;; The multiplicand's mantissa is patched into <MultiplySingle::HighByte> and <MultiplySingle::LowBytes>.
;; <MultiplySingle::NextByte> runs once for each of the accumulator's three mantissa bytes, low byte first, through
;; the return addresses pushed, then <Normalize> rounds the product.
;;
;; In:    BC/DE = the multiplicand
;; Also: FMULT (GWBAS)
.proc MultiplySingle
    CALL GetSingleSign
    RET Z                           ; the accumulator is zero: so is the product
    LD L,$00                        ; L = 0: a multiply
    CALL CombineExponents
    LD A,C                          ; patch in the multiplicand's mantissa
    LD [HighByte],A
    EX DE,HL
    LD [LowBytes],HL
    LD BC,$0000                     ; the product, CDEB, starts at zero
    LD D,B
    LD E,B
    LD HL,Normalize                 ; after the last byte, normalize
    PUSH HL
    LD HL,NextByte                  ; and NextByte three times in all
    PUSH HL
    PUSH HL
    LD HL,AccumulatorLow            ; from the accumulator's low byte
    ;; Also: FMULT2 (L2BAS)
    NextByte:
    LD A,[HL]                       ; A = the next multiplier byte
    INC HL
    OR A
    JP Z,ShiftProductByte           ; zero: just shift the product a byte
    PUSH HL
    EX DE,HL                        ; the product in CHLB meanwhile
    LD E,$08                        ; E counts the bits
    ;; Also: FMULT4 (L2BAS)
    NextBit:
    RRA                             ; the next multiplier bit into carry
    LD D,A                          ; D = the bits still to test
    LD A,C
    JP NC,ShiftProduct              ; clear: only shift the product
    PUSH DE
    ;; the multiplicand's low and middle bytes, patched in by <MultiplySingle>
    ;; Also: FMLTT2 (L2BAS)
    LowBytes = * + 1
    LD DE,$0000                     ; add the multiplicand to the product
    ADD HL,DE
    POP DE
    ;; the multiplicand's high byte, patched in by <MultiplySingle>
    ;; Also: FMLTT1 (L2BAS)
    HighByte = * + 1
    ADC A,$00
    ;; Also: FMULT5 (L2BAS)
    ShiftProduct:
    RRA                             ; shift the product right, carry entering the top
    LD C,A
    LD A,H
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    LD A,B
    RRA
    LD B,A
    AND $10                         ; once a one reaches bit 4, keep bit 5 set: a sticky bit for rounding
    JP Z,CountBit
    LD A,B
    OR $20
    LD B,A
    CountBit:
    DEC E
    LD A,D                          ; A = the bits left
    JP NZ,NextBit
    EX DE,HL                        ; the product back in CDEB
.endproc

;; Pops HL and returns.
;; Also: POPHRT (GWBAS)
.proc PopHlAndReturn
    POP HL
    RET
.endproc

;; Shifts the product CDEB right a whole byte for <MultiplySingle>, for a multiplier byte of zero.
;;
;; In:    A = 0
;; Also: FMULT3 (L2BAS)
.proc ShiftProductByte
    LD B,E
    LD E,D
    LD D,C
    LD C,A
    RET
.endproc

;; Divides the single-precision accumulator by 10.
;;
;; Entry: DividePushed = divides the number on top of the stack, from <PushSingle>, by the accumulator
;; Also: DIV10 (L2BAS)
.proc DivideByTen
    CALL PushSingle                 ; push the dividend
    LD HL,SingleTen
    CALL LoadSingle                 ; the accumulator = 10
    ;; Also: FDIVT (GWBAS)
    DividePushed:
    POP BC                          ; BCDE = the dividend
    POP DE
.endproc

;; Divides BCDE by the single-precision accumulator, leaving the quotient in the accumulator.
;;
;; The divisor's mantissa is patched into <DivideSingle::DivisorLow>, <DivideSingle::DivisorMiddle> and
;; <DivideSingle::DivisorHigh>. Each pass subtracts it from the remainder if it fits, giving one bit of the quotient,
;; until the quotient's top bit is set. The next bit then rounds it, with a sticky bit for any remainder.
;;
;; In:    BC/DE = the dividend
;; Also: FDIV (GWBAS)
.proc DivideSingle
    CALL GetSingleSign
    JP Z,ReportDivisionByZero       ; division by zero
    LD L,$FF                        ; L = $FF: a divide
    CALL CombineExponents
    INC [HL]                        ; the exponent plus 2, for the loop
    JP Z,ReportProductOverflow      ; overflow
    INC [HL]
    JP Z,ReportProductOverflow
    DEC HL                          ; patch in the divisor's mantissa
    LD A,[HL]
    LD [DivisorHigh],A
    DEC HL
    LD A,[HL]
    LD [DivisorMiddle],A
    DEC HL
    LD A,[HL]
    LD [DivisorLow],A
    LD B,C                          ; BHL = the dividend, the remainder so far
    EX DE,HL
    XOR A                           ; CDE collects the quotient
    LD C,A
    LD D,A
    LD E,A
    LD [RemainderTop],A             ; the remainder's extra byte
    ;; Also: FDIV1 (L2BAS)
    NextBit:
    PUSH HL                         ; keep the remainder, in case the divisor does not fit
    PUSH BC
    LD A,L
    ;; the divisor's low byte, patched in by <DivideSingle>
    ;; Also: FDIVC (L2BAS)
    DivisorLow = * + 1
    SUB $00                         ; subtract the divisor from the remainder
    LD L,A
    LD A,H
    ;; the divisor's middle byte, patched in by <DivideSingle>
    DivisorMiddle = * + 1
    SBC A,$00
    LD H,A
    LD A,B
    ;; the divisor's high byte, patched in by <DivideSingle>
    DivisorHigh = * + 1
    SBC A,$00
    LD B,A
    ;; the remainder's extra top byte, kept by <DivideSingle>
    RemainderTop = * + 1
    LD A,$00
    SBC A,$00
    CCF
    JP NC,DoesNotFit                ; a borrow: it did not fit
    LD [RemainderTop],A             ; it fitted: keep the new remainder
    POP AF                          ; drop the old one
    POP AF
    SCF                             ; this quotient bit is a one
    .byte $D2                       ; JP NC,nn: skips the POPs, as carry is set
    ;; Also: FDIV2 (L2BAS)
    DoesNotFit:
    POP BC                          ; restore the remainder
    POP HL
    LD A,C                          ; is the quotient's top bit set yet?
    INC A
    DEC A
    RRA                             ; the new bit aside, keeping the sign of C
    JP P,ShiftQuotient
    RLA                             ; the quotient is complete: the new bit rounds it
    LD A,[RemainderTop]
    RRA
    AND $C0                         ; the rounding bit, and the remainder's top bit
    PUSH AF
    LD A,B
    OR H
    OR L                            ; anything left over?
    JP Z,Round
    LD A,$20                        ; yes: the sticky bit
    Round:
    POP HL                          ; H = the rounding bits
    OR H
    JP RoundSingle::ByA
    ShiftQuotient:
    RLA                             ; carry = the new quotient bit
    LD A,E                          ; shift it into the quotient CDE
    RLA
    LD E,A
    LD A,D
    RLA
    LD D,A
    LD A,C
    RLA
    LD C,A
    ADD HL,HL                       ; shift the remainder left
    LD A,B
    RLA
    LD B,A
    LD A,[RemainderTop]
    RLA
    LD [RemainderTop],A
    LD A,C                          ; any quotient bit set yet?
    OR D
    OR E
    JP NZ,NextBit                   ; yes: go on dividing
    PUSH HL
    LD HL,Fac                       ; no, a leading zero: lower the exponent instead
    DEC [HL]
    POP HL
    JP NZ,NextBit
    JP SetZero                      ; it ran out: the quotient is zero
.endproc

;; Combines the exponents of <Argument> and the double-precision accumulator for a divide, as <CombineExponents> does.
;;
;; In:    Argument = the other operand's exponent, ArgumentHigh = its high byte and sign
;; Out:   HL = FAC, FAC = the quotient's exponent, ResultSign = its sign, complemented
;; Entry: ForMultiply = for a multiply
;; Also: MULDVS (L2BAS)
.proc CombineArgExponents
    LD A,$FF                        ; $FF: a divide
    .byte $2E                       ; LD L,n: skips the XOR A
    ;; Also: MULDVA (L2BAS)
    ForMultiply:
    XOR A                           ; 0: a multiply
    LD HL,ArgumentHigh              ; Argument's high byte and sign
    LD C,[HL]
    INC HL
    XOR [HL]                        ; B = Argument's exponent, complemented for a divide
    LD B,A
    LD L,$00                        ; the accumulator's exponent as it is
.endproc

;; Combines the exponents of BCDE and the accumulator for a multiply or divide.
;;
;; The sum of the exponents (the difference, for a divide) becomes the result's exponent, and <UnpackSigns> restores the
;; hidden bits and the result's sign. A result too small returns zero from the caller; one too large overflows.
;;
;; In:    BC/DE = the other operand, L = 0 to multiply or $FF to divide
;; Out:   HL = FAC, FAC = the result's exponent, ResultSign = its sign, complemented,
;;   C = BCDE's high byte, hidden bit set
;; Also: MULDIV (L2BAS)
.proc CombineExponents
    LD A,B                          ; BCDE is zero: so is the result
    OR A
    JP Z,ExponentOutOfRange::ByFlags
    LD A,L                          ; complement the accumulator's exponent for a divide
    LD HL,Fac
    XOR [HL]
    ADD A,B                         ; add the exponents
    LD B,A
    RRA                             ; the carry and the sign agree: out of range
    XOR B
    LD A,B
    JP P,ExponentOutOfRange
    ADD A,$80                       ; take away one bias
    LD [HL],A
    JP Z,PopHlAndReturn             ; an exponent of zero: return zero from the caller
    CALL UnpackSigns                ; A = the result's sign, complemented
    LD [HL],A
.endproc

;; Decrements HL and returns.
;; Also: DCXHRT (L2BAS)
.proc DecrementHlAndReturn
    DEC HL                          ; HL = FAC, the exponent
    RET

    ; Nothing calls this, Level II's MLDVEX: zero or overflow by the accumulator's sign.
    CALL GetSingleSign
    CPL
    POP HL
.endproc

;; Ends <CombineExponents>, or its caller, when the exponent is out of range: zero if A is positive, an overflow if
;; negative.
;;
;; In:    A = the exponent's sum, its sign bit saying which
;; Entry: ByFlags = decides by the flags as they are
;; Also: MULDV1 (L2BAS)
.proc ExponentOutOfRange
    OR A
    ;; Also: MULDV2 (L2BAS)
    ByFlags:
    POP HL                          ; return from the caller
    JP P,SetZero
    JP ReportProductOverflow        ; overflow
.endproc

;; Multiplies the single-precision accumulator by 10.
;; Also: MUL10 (L2BAS)
.proc MultiplyByTen
    CALL CopySingleToBcde           ; BCDE = the accumulator
    LD A,B
    OR A
    RET Z                           ; zero times 10 is zero
    ADD A,$02                       ; the copy times 4
    JP C,ReportOverflow             ; overflow
    LD B,A
    CALL AddSingle                  ; 5 times the accumulator
    LD HL,Fac
    INC [HL]                        ; doubled, 10 times
    RET NZ
    JP ReportOverflow               ; overflow
.endproc

;; Returns the sign of the single-precision accumulator.
;;
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Keeps: BC, DE, HL
;; Entry: Opposite = gives the sign opposite to bit 7 of A, OfByte = gives the sign in bit 7 of A, OfCarry = gives
;;        $FF if carry is set, otherwise 1
;; Also: SIGN (GWBAS)
.proc GetSingleSign
    LD A,[Fac]
    OR A                            ; an exponent of zero is zero
    RET Z
    LD A,[AccumulatorHigh]          ; the sign is the high byte's top bit
    .byte $FE                       ; CP n: skips the CPL
    ;; Also: FCOMPS (L2BAS)
    Opposite:
    CPL
    ;; Also: ICOMPS (GWBAS)
    OfByte:
    RLA                             ; the sign into carry
    ;; Also: SIGNS (GWBAS)
    OfCarry:
    SBC A,A                         ; $FF if negative, else 0
    RET NZ
    INC A                           ; positive: 1
    RET
.endproc

;; Converts the signed byte in A to single precision in the accumulator.
;;
;; In:    A = the number
;; Entry: FromMantissa = normalizes the signed mantissa A, D, E with exponent B
;; Also: FLOAT (GWBAS)
.proc ByteToSingle
    LD B,$88                        ; the exponent of a byte
    LD DE,$0000
    ;; Also: FLOATR (GWBAS)
    FromMantissa:
    LD HL,Fac
    LD C,A                          ; C = the high byte, still signed
    LD [HL],B
    LD B,$00                        ; no bits below
    INC HL
    LD [HL],$80                     ; a positive sign, for NegateMantissa to flip
    RLA                             ; the sign into carry: NegateAndNormalize negates it
    JP NegateAndNormalize
.endproc

;; Replaces the accumulator with its absolute value, for any numeric type (the ABS function).
;;
;; Errors: ?TM ERROR for a string
;; Also: FN_ABS (L2BAS), ABSFN (GWBAS)
.proc AbsFunction
    CALL GetSign
    RET P                           ; already positive
.endproc

;; Negates the accumulator, whatever its numeric type.
;;
;; Errors: ?TM ERROR for a string
;; Also: VNEG (GWBAS)
.proc NegateNumber
    CALL TestValueType
    JP M,NegateInteger              ; an integer
    JP Z,TypeMismatchError
.endproc

;; Flips the sign of the single- or double-precision accumulator.
;;
;; Uses:  A, HL
;; Keeps: BC, DE
;; Also: NEG (GWBAS)
.proc NegateFloat
    LD HL,AccumulatorHigh
    LD A,[HL]
    XOR $80                         ; the sign bit
    LD [HL],A
    RET
.endproc

;; Replaces the accumulator with the integer -1, 0 or 1 by its sign (the SGN function).
;;
;; Errors: ?TM ERROR for a string
;; Also: FN_SGN (L2BAS)
.proc SgnFunction
    CALL GetSign
.endproc

;; Stores the signed byte in A as an integer in the accumulator.
;;
;; In:    A = the number
;; Out:   HL = the number
;; Also: CONIA (GWBAS)
.proc ByteToInteger
    LD L,A
    RLA                             ; the sign through all of H
    SBC A,A
    LD H,A
    JP SingleToInteger::StoreInteger
.endproc

;; Returns the sign of the accumulator, for any numeric type.
;;
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Errors: ?TM ERROR for a string
;; Keeps: BC, DE
;; Also: VSIGN (GWBAS)
.proc GetSign
    CALL TestValueType
    JP Z,TypeMismatchError          ; a string has no sign
    JP P,GetSingleSign              ; single and double precision alike
    LD HL,[AccumulatorLow]
.endproc

;; Returns the sign of the integer in HL.
;;
;; In:    HL = the integer
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Keeps: BC, DE, HL
;; Also: ISIGN (GWBAS)
.proc GetIntegerSign
    LD A,H
    OR L
    RET Z                           ; zero
    LD A,H                          ; H's top bit is the sign
    JP GetSingleSign::OfByte
.endproc

;; Pushes the single-precision accumulator under the return address.
;;
;; The exponent and high byte end on top, so POP BC and POP DE take the number back into BCDE.
;; Also: PUSHF (GWBAS)
.proc PushSingle
    EX DE,HL                        ; keep HL in DE
    LD HL,[AccumulatorLow]          ; the low bytes
    EX [SP],HL                      ; under the return address
    PUSH HL
    LD HL,[AccumulatorHigh]         ; the high byte and exponent
    EX [SP],HL
    PUSH HL
    EX DE,HL
    RET
.endproc

;; Loads the single-precision accumulator from the four bytes at HL.
;;
;; In:    HL = the number
;; Out:   BC = the number's high byte and exponent, DE = BC, HL = the address after the number
;; Also: MOVFM (GWBAS)
.proc LoadSingle
    CALL LoadBcde
.endproc

;; Copies BCDE into the single-precision accumulator.
;;
;; In:    BC/DE = the number
;; Out:   DE = BC
;; Keeps: A, BC, HL
;; Also: MOVFR (GWBAS)
.proc LoadSingleFromBcde
    EX DE,HL
    LD [AccumulatorLow],HL          ; the low bytes
    LD H,B
    LD L,C
    LD [AccumulatorHigh],HL         ; the high byte and exponent
    EX DE,HL
    RET
.endproc

;; Loads BCDE from the single-precision accumulator.
;;
;; Out:   BC/DE = the number, HL = <ResultSign>
;; Keeps: A
;; Also: MOVRF (GWBAS)
.proc CopySingleToBcde
    LD HL,AccumulatorLow
.endproc

;; Loads BCDE from the four bytes at HL.
;;
;; In:    HL = the number
;; Out:   BC/DE = the number, HL = the address after it
;; Keeps: A
;; Entry: LoadDcb = loads D, C and B from HL, IncrementHl = increments HL
;; Also: MOVRM (GWBAS)
.proc LoadBcde
    LD E,[HL]
    INC HL
    ;; Also: GETBCD (GWBAS)
    LoadDcb:
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    ;; Also: INXHRT (GWBAS)
    IncrementHl:
    INC HL
    RET
.endproc

;; Copies the single-precision accumulator to the four bytes at HL.
;;
;; In:    HL = where to copy it
;; Out:   HL = the address after it
;; Also: MOVMF (GWBAS)
.proc StoreSingle
    LD DE,AccumulatorLow
.endproc

;; Copies the four bytes at DE to HL.
;;
;; In:    DE = the source, HL = the destination
;; Out:   DE and HL = the addresses after them, B = 0
;; Keeps: C
;; Also: MOVE (GWBAS)
.proc CopyFourBytes
    LD B,$04
    JP CopyNumber::NextByte
.endproc

;; Copies a number sized by <ValueType> from HL to DE.
;;
;; In:    HL = the source, DE = the destination
;; Keeps: C
;; Also: MOVVFM (GWBAS)
.proc CopyNumberToDe
    EX DE,HL
.endproc

;; Copies a number sized by <ValueType> from DE to HL.
;;
;; In:    DE = the source, HL = the destination, ValueType = the type, which is the size: 2, 3, 4 or 8
;; Out:   DE and HL = the addresses after them, B = 0
;; Keeps: C
;; Entry: NextByte = copies B bytes
;; Also: VMOVE (GWBAS)
.proc CopyNumber
    LD A,[ValueType]                ; ValueType is the size
    LD B,A
    ;; Also: MOVE1 (GWBAS)
    NextByte:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC B
    JP NZ,NextByte
    RET
.endproc

;; Restores the hidden bits of the accumulator and of C, keeping the accumulator's complemented sign in <ResultSign>.
;;
;; In:    C = BCDE's high byte, with its sign
;; Out:   A = bit 7 set when the two signs agree, HL = <ResultSign>, C = with the hidden bit set
;; Keeps: B, DE
;; Also: UNPACK (L2BAS)
.proc UnpackSigns
    LD HL,AccumulatorHigh           ; the high byte, which holds the sign
    LD A,[HL]
    RLCA                            ; the sign into carry
    SCF                             ; the hidden bit back
    RRA
    LD [HL],A
    CCF                             ; the sign complemented
    RRA                             ; into bit 7 of A
    INC HL
    INC HL
    LD [HL],A
    LD A,C                          ; the same for C
    RLCA
    SCF
    RRA
    LD C,A
    RRA                             ; A = BCDE's sign in bit 7
    XOR [HL]                        ; set when the signs agree, one being complemented
    RET
.endproc

;; Copies <Argument> into the accumulator, sized by <ValueType>.
;;
;; Keeps: C
;; Also: VMOVFA (GWBAS)
.proc LoadFromArg
    LD HL,ArgumentLow
.endproc

;; Copies the number at HL into the accumulator, sized by <ValueType>.
;;
;; In:    HL = the number
;; Keeps: C
;; Also: VMOVFM (GWBAS)
.proc LoadNumber
    LD DE,CopyNumberToDe
    JP CopyWithAccumulator
.endproc

;; Copies the accumulator into <Argument>, sized by <ValueType>.
;;
;; Keeps: C
;; Also: VMOVAF (GWBAS)
.proc StoreInArg
    LD HL,ArgumentLow
.endproc

;; Copies the accumulator to HL, sized by <ValueType>.
;;
;; In:    HL = where to copy it
;; Keeps: C
;; Also: VMOVMF (GWBAS)
.proc StoreNumberAtHl
    LD DE,CopyNumber
.endproc

;; Goes to the copy routine in DE with DE at the accumulator's first byte for its type.
;;
;; In:    DE = <CopyNumberToDe> or <CopyNumber>, HL = the other address
;; Keeps: C
;; Also: VMVVFM (GWBAS)
.proc CopyWithAccumulator
    PUSH DE                         ; the copy runs when this returns
    LD DE,AccumulatorLow            ; an integer, a string or a single starts here
    CALL TestValueType
    RET C
    LD DE,AccumulatorDoubleLow      ; a double precision number starts here
    RET
.endproc

;; Compares BCDE with the single-precision accumulator.
;;
;; In:    BC/DE = the number
;; Out:   A = 1, 0 or $FF (-1) as the accumulator is larger, equal or smaller, with the flags to match
;; Uses:  HL
;; Keeps: BC, DE
;; Also: FCOMP (GWBAS)
.proc CompareSingle
    LD A,B
    OR A
    JP Z,GetSingleSign              ; BCDE is zero: the accumulator's sign is the answer
    LD HL,GetSingleSign::Opposite   ; turns the answer round on return
    PUSH HL
    CALL GetSingleSign              ; is the accumulator zero?
    LD A,C                          ; A = BCDE's sign
    RET Z                           ; yes: BCDE's sign decides
    LD HL,AccumulatorHigh
    XOR [HL]                        ; compare the signs
    LD A,C
    RET M                           ; they differ: BCDE's sign decides
    CALL CompareMagnitudes          ; compare the magnitudes; back here only if they differ
    ;; Also: FCOMPD (L2BAS)
    UseSign:
    RRA                             ; carry says which is larger
    XOR C                           ; turned round when both are negative
    RET
.endproc

;; Compares the magnitudes of BCDE and the accumulator for <CompareSingle>, returning from <CompareSingle> when they
;; are equal.
;;
;; In:    BC/DE = the number, HL = <AccumulatorHigh>
;; Also: FCOMP2 (L2BAS)
.proc CompareMagnitudes
    INC HL                          ; the exponents first
    LD A,B
    CP [HL]
    RET NZ
    DEC HL
    LD A,C
    CP [HL]
    RET NZ
    DEC HL
    LD A,D
    CP [HL]
    RET NZ
    DEC HL
    LD A,E
    SUB [HL]                        ; A = 0 if they are equal
    RET NZ
    POP HL                          ; equal: drop the returns to UseSign and Opposite
    POP HL
    RET
.endproc

;; Compares the integers HL and DE.
;;
;; In:    HL = the first integer, DE = the second
;; Out:   A = 1, 0 or $FF (-1) as HL is larger, equal or smaller, with the flags to match
;; Keeps: BC, DE, HL
;; Also: ICOMP (GWBAS)
.proc CompareIntegers
    LD A,D                          ; do the signs differ?
    XOR H
    LD A,H                          ; yes: HL's sign decides
    JP M,GetSingleSign::OfByte
    CP D                            ; the high bytes
    JP NZ,ByCarry
    LD A,L                          ; then the low bytes
    SUB E
    RET Z                           ; equal
    ByCarry:
    JP GetSingleSign::OfCarry       ; the carry gives 1 or -1
.endproc

;; Copies the double-precision number at DE into <Argument> and compares it with the accumulator.
;;
;; In:    DE = the number
;; Out:   A = 1, 0 or $FF (-1) as the accumulator is larger, equal or smaller, with the flags to match
;; Entry: CompareArg = compares <Argument> with the accumulator
;; Also: DCOMPD (L2BAS)
.proc CompareDoubleAtDe
    LD HL,ArgumentLow
    CALL CopyNumber
    ;; Also: XDCOMP (L2BAS)
    CompareArg:
    LD DE,Argument                  ; Argument's exponent
    LD A,[DE]
    OR A
    JP Z,GetSingleSign              ; Argument is zero: the accumulator's sign is the answer
    LD HL,GetSingleSign::Opposite   ; turns the answer round on return
    PUSH HL
    CALL GetSingleSign              ; is the accumulator zero?
    DEC DE
    LD A,[DE]                       ; C = Argument's sign
    LD C,A
    RET Z                           ; yes: Argument's sign decides
    LD HL,AccumulatorHigh
    XOR [HL]                        ; compare the signs
    LD A,C
    RET M                           ; they differ: Argument's sign decides
    INC DE                          ; from the exponents down, 8 bytes
    INC HL
    LD B,$08
    ;; Also: DCOMP1 (L2BAS)
    NextByte:
    LD A,[DE]
    SUB [HL]
    JP NZ,CompareSingle::UseSign    ; the first that differs decides
    DEC DE
    DEC HL
    DEC B
    JP NZ,NextByte
    POP BC                          ; equal: drop the return to GetSingleSign::Opposite, A = 0
    RET
.endproc

;; Compares the double-precision accumulator with <Argument>, for the relational operators (<DoubleOperators>,
;; Tables.asm).
;;
;; <CompareDoubleAtDe::CompareArg> with the answer turned round, as Level II's DCOMP is.
;;
;; Out:   A = 1, 0 or $FF (-1) as the accumulator is smaller, equal or larger, with the flags to match
;; Also: DCOMP (GWBAS)
.proc CompareDouble
    CALL CompareDoubleAtDe::CompareArg
    JP NZ,GetSingleSign::Opposite
    RET
.endproc

;; Converts the accumulator to an integer in HL, rounding to the nearest (the CINT function).
;;
;; One half is added, and the sum's magnitude truncated; a negative sum gives the complement of that, so halves
;; round away from zero.
;;
;; Out:   HL = the integer, AccumulatorLow = the integer, ValueType = 2
;; Errors: ?TM ERROR for a string, ?OV ERROR outside -32768 to 32767
;; Also: FRCINT (GWBAS)
.proc CintFunction
    CALL TestValueType
    LD HL,[AccumulatorLow]          ; the integer, if it is one
    RET M                           ; an integer already
    JP Z,TypeMismatchError          ; a string
    JP PO,Single                    ; single precision
    CALL StoreInArg                 ; double: Argument = the number
    LD HL,DoubleHalf
    CALL LoadNumber                 ; the accumulator = 0.5
    CALL AddDouble                  ; the number plus 0.5
    CALL DoubleToSingle             ; to single precision
    JP Truncate
    Single:
    CALL AddHalf                    ; the number plus 0.5
    Truncate:
    LD A,[AccumulatorHigh]
    OR A
    PUSH AF                         ; keep the sign
    AND $7F                         ; take the magnitude
    LD [AccumulatorHigh],A
    LD A,[Fac]
    CP $90                          ; 32768 or more: overflow
    JP NC,OverflowError
    CALL TruncateToInteger          ; DE = the whole part
    LD A,[Fac]
    OR A
    JP NZ,NotZero
    POP AF                          ; the sum was zero, from -0.5: -1
    EX DE,HL
    JP Complement
    NotZero:
    POP AF
    EX DE,HL
    JP P,Done                       ; positive: the whole part
    Complement:
    LD A,H                          ; negative: its complement, one less
    CPL
    LD H,A
    LD A,L
    CPL
    LD L,A
    Done:
    JP SingleToInteger::StoreInteger

    ; Nothing jumps here: Level II's FRCINT pushed OverflowError here as SingleToInteger's return.
    LD HL,OverflowError
    PUSH HL
.endproc

;; Truncates the single-precision accumulator to an integer, returning from the caller if it fits.
;;
;; The caller's return address must be under this routine's on the stack: if the number fits, <SingleToInteger>
;; returns to the caller's caller, with the integer in HL and <AccumulatorLow>; if not, it returns to the caller.
;;
;; Out:   HL = the integer, if it fits
;; Entry: Fits = with the integer already in HL, StoreInteger = stores HL as an integer, SetInteger = sets <ValueType>
;;   to integer, SetType = sets <ValueType> to A
;; Also: CONIS (L2BAS)
.proc SingleToInteger
    LD A,[Fac]                      ; A = the exponent
    CP $90                          ; 32768 or more
    JP NC,CheckLowestInteger        ; too large, unless it is -32768
    CALL TruncateToInteger          ; DE = the integer
    EX DE,HL
    ;; Also: CONIS1 (L2BAS)
    Fits:
    POP DE                          ; drop the caller's return: it fitted
    ;; Also: MAKINT (GWBAS)
    StoreInteger:
    LD [AccumulatorLow],HL
    ;; Also: VALINT (GWBAS)
    SetInteger:
    LD A,$02                        ; 2: integer
    ;; Also: CONISD (L2BAS)
    SetType:
    LD [ValueType],A
    RET
.endproc

;; Accepts -32768 for <SingleToInteger>, the one number of 32768 or more in magnitude that fits an integer.
;;
;; If it is, <SingleToInteger> goes on with HL = $8000; if not, it returns to <SingleToInteger>'s caller.
;; Also: CONIS2 (L2BAS)
.proc CheckLowestInteger
    LD BC,$9080                     ; BCDE = -32768
    LD DE,$0000
    CALL CompareSingle
    RET NZ                          ; not -32768: return to the caller
    LD H,C                          ; HL = $8000
    LD L,D
    JP SingleToInteger::Fits
.endproc

;; Converts the accumulator to single precision (the CSNG function).
;;
;; Errors: ?TM ERROR for a string
;; Also: FRCSNG (GWBAS)
.proc CsngFunction
    CALL TestValueType
    RET PO                          ; single precision already
    JP M,IntegerToSingle            ; an integer
    JP Z,TypeMismatchError          ; a string
.endproc

;; Converts the double-precision accumulator to single precision, rounding.
;; Also: CONSD (L2BAS)
.proc DoubleToSingle
    CALL CopySingleToBcde           ; BCDE = the high four bytes
    CALL SetSingle
    LD A,B
    OR A
    RET Z                           ; zero needs no rounding
    CALL UnpackSigns
    LD HL,AccumulatorLow-1          ; the byte below rounds it
    LD B,[HL]
    JP RoundSingle
.endproc

;; Converts the integer accumulator to single precision.
;;
;; Entry: FromHl = converts the integer in HL
;; Also: CONSI (L2BAS)
.proc IntegerToSingle
    LD HL,[AccumulatorLow]
    ;; Also: CONSIH (GWBAS)
    FromHl:
    CALL SetSingle
    LD A,H                          ; ADE = the integer as a mantissa
    LD D,L
    LD E,$00
    LD B,$90                        ; the exponent of a 16-bit integer
    JP ByteToSingle::FromMantissa
.endproc

;; Converts the accumulator to double precision (the CDBL function).
;;
;; Errors: ?TM ERROR for a string
;; Also: FRCDBL (GWBAS)
.proc CdblFunction
    CALL TestValueType
    RET NC                          ; double precision already
    JP Z,TypeMismatchError          ; a string
    CALL M,IntegerToSingle          ; an integer: to single precision first
.endproc

;; Converts the single-precision accumulator to double precision, clearing the low bytes.
;;
;; Entry: SetDouble = sets <ValueType> to double precision, using BC
;; Also: CONDS (L2BAS)
.proc SingleToDouble
    LD HL,$0000
    LD [AccumulatorDoubleLow],HL    ; a double's low four bytes
    LD [AccumulatorMiddle],HL
    ;; Also: VALDBL (L2BAS)
    SetDouble:
    LD A,$08                        ; 8: double precision
    .byte $01                       ; LD BC,nn: skips the next instruction
.endproc

;; Sets <ValueType> to single precision.
;;
;; Keeps: BC, DE, HL
;; Also: VALSNG (GWBAS)
.proc SetSingle
    LD A,$04                        ; 4: single precision
    JP SingleToInteger::SetType
.endproc

;; Returns if the accumulator holds a string.
;;
;; Errors: ?TM ERROR if it is a number
;; Keeps: BC, DE, HL
;; Also: CHKSTR (GWBAS)
.proc CheckString
    CALL TestValueType
    RET Z
    JP TypeMismatchError
.endproc

;; Truncates the single-precision accumulator to a signed integer in CDE, toward minus infinity.
;;
;; In:    A = the accumulator's exponent
;; Out:   C/DE = the integer
;; Keeps: HL
;; Also: QINT (GWBAS)
.proc TruncateToInteger
    LD B,A                          ; zero gives zero
    LD C,A
    LD D,A
    LD E,A
    OR A
    RET Z
    PUSH HL
    CALL CopySingleToBcde
    CALL UnpackSigns
    XOR [HL]                        ; A's top bit = the sign
    LD H,A
    CALL M,DecrementMantissa        ; negative: one less, to round toward minus infinity
    LD A,$98                        ; the exponent of a 24-bit integer
    SUB B                           ; A = the bits of fraction to shift out
    CALL ShiftMantissaRight
    LD A,H
    RLA                             ; the sign into carry
    CALL C,IncrementMantissa        ; negative: add the one back
    LD B,$00                        ; drop the fraction
    CALL C,NegateMantissa           ; negative: two's complement
    POP HL
    RET
.endproc

;; Decrements the mantissa CDE, for <TruncateToInteger>.
;;
;; Entry: DecrementBc = decrements BC
;; Also: QINTA (L2BAS)
.proc DecrementMantissa
    DEC DE
    LD A,D                          ; a borrow out of DE leaves both $FF
    AND E
    INC A
    RET NZ
    ;; Also: DCXBRT (GWBAS)
    DecrementBc:
    DEC BC
    RET
.endproc
