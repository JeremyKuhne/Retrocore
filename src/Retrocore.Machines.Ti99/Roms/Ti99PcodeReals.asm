; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: real numbers.

;; REALOPS: reads and writes reals, and has the functions such as SIN and LN.
.scope RealOpsCode

.using RealOpsSegments

;; Where <RealOpsCode> starts.
SegmentStart:
    SegmentHeader "REALOPS ", SegmentStart, 0, 0

;; The variables of <FromReal>, which procedures inside it use too.
.scope FromRealFrame

;; REAL: the real, in this word and the three after it
Number = 32

;; INTEGER: the characters
Width = 31

;; INTEGER: the decimal places, or below 0 for as many as there are
Places = 30

;; ^STRING[30]: gets the text
Text = 29

;; INTEGER: the digits before the point for which there is room
WholeDigits = 1

;; CHAR: '0'
Zero = 2

;; INTEGER: the point's place
PointPlace = 3

;; INTEGER: the text's length
Length = 4

;; INTEGER: the power of ten of the first digit
Exponent = 5

;; REAL: the real, rounded up
Rounded = 6

;; REAL: 10, not used
Ten = 10

;; REAL: half of the last place
Half = 14

;; STRING[21]: the text with a power of ten
Digits = 18

.endscope

;; SQRT.
.proc SquareRoot
    ; FUNCTION SquareRoot(Number: REAL): REAL
    Number = 10   ; REAL: the number, in this word and the three after it
    Result = 14   ; REAL: the root
    Exponent = 1  ; INTEGER: its power of 100
    Root = 2      ; REAL: the root
    Part = 6      ; REAL: the number, from 0.01 to 1

    ProcedureHeader Exit, 9

    ; IF Number <= 0.0 THEN
    LLA   Number
    LDRL
    LDCRL Real_0
    LEREAL
    FJPL  EndNumber2

    ; IF Number = 0.0 THEN
    LLA   Number
    LDRL
    LDCRL Real_0B
    EQREAL
    FJPL  EndNumber

    ; Result := Number
    LLA   Result
    LLA   Number
    LDRL
    STRL

    ; EXIT
    UJPL  Exit
    .byte $8B, $02, $00                ; a jump that nothing reaches

    EndNumber:
    ; HALT
    CXG   KERNEL, Kernel::HALT

    EndNumber2:
    ; Part := Number
    LLA   Part
    LLA   Number
    LDRL
    STRL

    ; Exponent := Part.EXPONENT - 63
    LLA   Part
    LDCI  7
    LDCI  8
    LDP
    LDCI  63
    SBI
    STL   Exponent

    ; Part.EXPONENT := 63
    LLA   Part
    LDCI  7
    LDCI  8
    LDCI  63
    STP

    ; IF Part >= 0.1 THEN
    LLA   Part
    LDRL
    LDCRL Real_0_1
    GEREAL
    FJPL  ElsePart

    ; Root := (0.818376 * Part) + 0.259016
    LLA   Root
    LDCRL Real_0_818376
    LLA   Part
    LDRL
    MPR
    LDCRL Real_0_259016
    ADR
    STRL
    UJPL  EndPart

    ElsePart:
    ; Root := (2.59016 * Part) + 0.0818376
    LLA   Root
    LDCRL Real_2_59016
    LLA   Part
    LDRL
    MPR
    LDCRL Real_0_0818376
    ADR
    STRL

    EndPart:
    ; Root := Root + (Part / Root)
    LLA   Root
    LLA   Root
    LDRL
    LLA   Part
    LDRL
    LLA   Root
    LDRL
    DVR
    ADR
    STRL

    ; Root := (0.25 * Root) + (Part / Root)
    LLA   Root
    LDCRL Real_0_25
    LLA   Root
    LDRL
    MPR
    LLA   Part
    LDRL
    LLA   Root
    LDRL
    DVR
    ADR
    STRL

    ; Root := 0.5 * (Root + (Part / Root))
    LLA   Root
    LDCRL Real_0_5
    LLA   Root
    LDRL
    LLA   Part
    LDRL
    LLA   Root
    LDRL
    DVR
    ADR
    MPR
    STRL

    ; Root := Root + (0.5 * ((Part / Root) - Root))
    LLA   Root
    LLA   Root
    LDRL
    LDCRL Real_0_5B
    LLA   Part
    LDRL
    LLA   Root
    LDRL
    DVR
    LLA   Root
    LDRL
    SBR
    MPR
    ADR
    STRL

    ; IF ODD(Exponent) THEN
    LDL   Exponent
    FJPL  EndExponent

    ; Exponent := Exponent - 1
    LDL   Exponent
    DECI
    STL   Exponent

    ; Root := Root * 10.0
    LLA   Root
    LLA   Root
    LDRL
    LDCRL Real_10
    MPR
    STRL

    EndExponent:
    ; Root.EXPONENT := Root.EXPONENT + (Exponent DIV 2)
    LLA   Root
    LDCI  7
    LDCI  8
    LLA   Root
    LDCI  7
    LDCI  8
    LDP
    LDL   Exponent
    LDCI  2
    DVI
    ADI
    STP

    ; Result := Root
    LLA   Result
    LLA   Root
    LDRL
    STRL

    Exit:
    RPU   13
.endproc

;; The work for <Sine> and <Cosine>.
.proc SineOrCosine
    ; FUNCTION SineOrCosine(Angle: REAL; IsSine: BOOLEAN): REAL
    Angle = 19   ; REAL: the angle, in this word and the three after it
    IsSine = 18  ; BOOLEAN: whether it is the sine
    Result = 23  ; REAL: the result
    Turns = 1    ; INTEGER: the half turns that were taken away
    Square = 2   ; REAL: the square of Part
    Value = 6    ; REAL: Turns, less a half for the cosine, then the result
    Part = 10    ; REAL: the angle without them
    Unused = 14  ; REAL: not used

    ProcedureHeader Exit, 17

    ; Part := ABS(Angle)
    LLA   Part
    LLA   Angle
    LDRL
    ABR
    STRL

    ; IF Part >= 102940.0 THEN
    LLA   Part
    LDRL
    LDCRL Real_102940
    GEREAL
    FJPL  EndPart

    ; HALT
    CXG   KERNEL, Kernel::HALT

    EndPart:
    ; IF IsSine THEN
    LDL   IsSine
    FJPL  ElseIsSine

    ; IF Part <= 1.570796326795 THEN
    LLA   Part
    LDRL
    LDCRL Real_1_570796326795
    LEREAL
    FJPL  ElsePart

    ; Turns := 0
    LDCI  0
    STL   Turns
    UJPL  EndPart2

    ElsePart:
    ; Turns := ROUND(Part * 0.31830988618379)
    LLA   Part
    LDRL
    LDCRL Real_0_31830988618379
    MPR
    ROUND
    STL   Turns

    EndPart2:
    ; Value := Turns
    LLA   Value
    LDL   Turns
    FLT
    STRL
    UJPL  EndIsSine

    ElseIsSine:
    ; Turns := ROUND((Part + 1.570796326795) * 0.31830988618379)
    LLA   Part
    LDRL
    LDCRL Real_1_570796326795B
    ADR
    LDCRL Real_0_31830988618379B
    MPR
    ROUND
    STL   Turns

    ; Value := Turns - 0.5
    LLA   Value
    LDL   Turns
    FLT
    LDCRL Real_0_5C
    SBR
    STRL

    EndIsSine:
    ; Part := (Part - (Value * 3.141592)) - (Value * 0.0000006535897932385)
    LLA   Part
    LLA   Part
    LDRL
    LLA   Value
    LDRL
    LDCRL Real_3_141592
    MPR
    SBR
    LLA   Value
    LDRL
    LDCRL Real_0_0000006535897932385
    MPR
    SBR
    STRL

    ; IF ABS(Part) <= 1.0E-9 THEN
    LLA   Part
    LDRL
    ABR
    LDCRL Real_1_0EMinus9
    LEREAL
    FJPL  ElseAbs

    ; Value := Part
    LLA   Value
    LLA   Part
    LDRL
    STRL
    UJPL  EndAbs

    ElseAbs:
    ; Square := Part * Part
    LLA   Square
    LLA   Part
    LDRL
    DUPR
    MPR
    STRL

    ; Value := Part + (Part * (((((((((((((((2.720479095789E-15 * Square) + (-7.642917806891E-13)) * Square) +
    ;   1.605893649037E-10) * Square) + (-0.00000002505210679828)) * Square) + 0.000002755731921015) * Square) +
    ;   (-0.000198412698412)) * Square) + 0.008333333333333) * Square) + (-0.16666666666667)) * Square))
    LLA   Value
    LLA   Part
    LDRL
    LLA   Part
    LDRL
    LDCRL Real_2_720479095789EMinus15
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus7_642917806891EMinus13
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_1_605893649037EMinus10
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus0_00000002505210679828
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_0_000002755731921015
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus0_000198412698412
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_0_008333333333333
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus0_16666666666667
    ADR
    LLA   Square
    LDRL
    MPR
    MPR
    ADR
    STRL

    EndAbs:
    ; IF IsSine THEN
    LDL   IsSine
    FJPL  EndIsSine2

    ; IF Angle < 0.0 THEN
    LLA   Angle
    LDRL
    LDCRL Real_0C
    GEREAL
    FJP   ThenIsSine
    UJPL  EndIsSine2

    ThenIsSine:
    ; Value := -Value
    LLA   Value
    LLA   Value
    LDRL
    NGR
    STRL

    EndIsSine2:
    ; IF ODD(Turns) THEN
    LDL   Turns
    FJPL  ElseTurns

    ; Result := -Value
    LLA   Result
    LLA   Value
    LDRL
    NGR
    STRL
    UJPL  Exit

    ElseTurns:
    ; Result := Value
    LLA   Result
    LLA   Value
    LDRL
    STRL

    Exit:
    RPU   22
.endproc

    .byte $01                  ; not used

;; COS.
.proc Cosine
    ; FUNCTION Cosine(Angle: REAL): REAL
    Angle = 1   ; REAL: the angle, in this word and the three after it
    Result = 5  ; REAL: the cosine

    ProcedureHeader Exit, 0

    ; Result := SineOrCosine(Angle, FALSE)
    LLA   Result
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LLA   Angle
    LDRL
    LDCI  0
    CGP   RealOps::SINE_OR_COSINE
    STRL

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; SIN.
.proc Sine
    ; FUNCTION Sine(Angle: REAL): REAL
    Angle = 1   ; REAL: the angle, in this word and the three after it
    Result = 5  ; REAL: the sine

    ProcedureHeader Exit, 0

    ; Result := SineOrCosine(Angle, TRUE)
    LLA   Result
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LLA   Angle
    LDRL
    LDCI  1
    CGP   RealOps::SINE_OR_COSINE
    STRL

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; LOG: the logarithm to the base 10.
.proc DecimalLogarithm
    ; FUNCTION DecimalLogarithm(Number: REAL): REAL
    Number = 26    ; REAL: the number, in this word and the three after it
    Result = 30    ; REAL: the logarithm
    Exponent = 1   ; INTEGER: its power of 100
    Part = 2       ; REAL: the number, from 0.01 to 1
    Square = 6     ; REAL: the square of Quotient
    Whole = 10     ; REAL: the logarithm of the power of ten
    Rest = 14      ; REAL: the logarithm of the rest
    Unused = 18    ; REAL: not used
    Quotient = 22  ; REAL: the difference from the power of ten over the sum

    ProcedureHeader Exit, 25

    ; IF Number <= 0.0 THEN
    LLA   Number
    LDRL
    LDCRL Real_0D
    LEREAL
    FJPL  EndNumber

    ; HALT
    CXG   KERNEL, Kernel::HALT

    EndNumber:
    ; Part := Number
    LLA   Part
    LLA   Number
    LDRL
    STRL

    ; Exponent := Part.EXPONENT - 63
    LLA   Part
    LDCI  7
    LDCI  8
    LDP
    LDCI  63
    SBI
    STL   Exponent

    ; Part.EXPONENT := 63
    LLA   Part
    LDCI  7
    LDCI  8
    LDCI  63
    STP

    ; IF Part < 0.03162277660168 THEN
    LLA   Part
    LDRL
    LDCRL Real_0_03162277660168
    GEREAL
    FJP   ThenPart
    UJPL  ElsePart

    ThenPart:
    ; Quotient := (Part - 0.01) / (Part + 0.01)
    LLA   Quotient
    LLA   Part
    LDRL
    LDCRL Real_0_01
    SBR
    LLA   Part
    LDRL
    LDCRL Real_0_01B
    ADR
    DVR
    STRL

    ; Whole := (2 * Exponent) - 2
    LLA   Whole
    LDCI  2
    LDL   Exponent
    MPI
    LDCI  2
    SBI
    FLT
    STRL
    UJPL  EndPart

    ElsePart:
    ; IF Part < 0.31622776601684 THEN
    LLA   Part
    LDRL
    LDCRL Real_0_31622776601684
    GEREAL
    FJP   ThenPart2
    UJPL  ElsePart2

    ThenPart2:
    ; Quotient := (Part - 0.1) / (Part + 0.1)
    LLA   Quotient
    LLA   Part
    LDRL
    LDCRL Real_0_1B
    SBR
    LLA   Part
    LDRL
    LDCRL Real_0_1C
    ADR
    DVR
    STRL

    ; Whole := (2 * Exponent) - 1
    LLA   Whole
    LDCI  2
    LDL   Exponent
    MPI
    DECI
    FLT
    STRL
    UJPL  EndPart

    ElsePart2:
    ; Quotient := ((Part - 0.5) - 0.5) / (Part + 1.0)
    LLA   Quotient
    LLA   Part
    LDRL
    LDCRL Real_0_5D
    SBR
    LDCRL Real_0_5E
    SBR
    LLA   Part
    LDRL
    LDCRL Real_1
    ADR
    DVR
    STRL

    ; Whole := 2 * Exponent
    LLA   Whole
    LDCI  2
    LDL   Exponent
    MPI
    FLT
    STRL

    EndPart:
    ; IF ABS(Quotient) <= 1.0E-9 THEN
    LLA   Quotient
    LDRL
    ABR
    LDCRL Real_1_0EMinus9B
    LEREAL
    FJPL  ElseAbs

    ; Rest := Quotient * 0.8685889638065
    LLA   Rest
    LLA   Quotient
    LDRL
    LDCRL Real_0_8685889638065
    MPR
    STRL
    UJPL  EndAbs

    ElseAbs:
    ; Square := Quotient * Quotient
    LLA   Square
    LLA   Quotient
    LDRL
    DUPR
    MPR
    STRL

    ; Rest := Quotient * (0.8685889638065 + ((Square * (((((((-0.71433382153226) * Square) + 6.250365112791) * Square) +
    ;   (-13.6823702415)) * Square) + 8.516731987239)) / (((((((Square + (-13.21047835016)) * Square) + 47.92525604387)
    ;   * Square) + (-64.90668274094)) * Square) + 29.41575017232)))
    LLA   Rest
    LLA   Quotient
    LDRL
    LDCRL Real_0_8685889638065B
    LLA   Square
    LDRL
    LDCRL Real_Minus0_71433382153226
    LLA   Square
    LDRL
    MPR
    LDCRL Real_6_250365112791
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus13_6823702415
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_8_516731987239
    ADR
    MPR
    LLA   Square
    LDRL
    LDCRL Real_Minus13_21047835016
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_47_92525604387
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus64_90668274094
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_29_41575017232
    ADR
    DVR
    ADR
    MPR
    STRL

    EndAbs:
    ; Result := Whole + Rest
    LLA   Result
    LLA   Whole
    LDRL
    LLA   Rest
    LDRL
    ADR
    STRL

    Exit:
    RPU   29
.endproc

    .byte $00, $03             ; not used

;; EXP: a power of e.
.proc Exponential
    ; FUNCTION Exponential(Number: REAL): REAL
    Number = 22  ; REAL: the exponent, in this word and the three after it
    Result = 26  ; REAL: the power
    Power = 1    ; INTEGER: how many times the square root of 10
    Value = 2    ; REAL: the power
    Top = 6      ; REAL: the numerator
    Whole = 10   ; REAL: the same as Power
    Square = 14  ; REAL: the square of Rest
    Rest = 18    ; REAL: the exponent without them

    ProcedureHeader Exit, 21

    ; IF ABS(Number) > 0.57564627324851 THEN
    LLA   Number
    LDRL
    ABR
    LDCRL Real_0_57564627324851
    LEREAL
    FJP   ThenAbs
    UJPL  ElseAbs

    ThenAbs:
    ; IF Number > 290.12572 THEN
    LLA   Number
    LDRL
    LDCRL Real_290_12572
    LEREAL
    FJP   ThenNumber
    UJPL  ElseNumber

    ThenNumber:
    ; HALT
    CXG   KERNEL, Kernel::HALT
    UJPL  EndNumber

    ElseNumber:
    ; IF Number < (-290.12572) THEN
    LLA   Number
    LDRL
    LDCRL Real_Minus290_12572
    GEREAL
    FJP   ThenNumber2
    UJPL  ElseNumber2

    ThenNumber2:
    ; HALT
    CXG   KERNEL, Kernel::HALT
    UJPL  EndNumber

    ElseNumber2:
    ; Power := ROUND(Number * 0.8685889638065)
    LLA   Number
    LDRL
    LDCRL Real_0_8685889638065C
    MPR
    ROUND
    STL   Power

    ; Whole := Power
    LLA   Whole
    LDL   Power
    FLT
    STRL

    ; Rest := (Number - (Whole * 1.1512)) - (Whole * 0.000092546497022842)
    LLA   Rest
    LLA   Number
    LDRL
    LLA   Whole
    LDRL
    LDCRL Real_1_1512
    MPR
    SBR
    LLA   Whole
    LDRL
    LDCRL Real_0_000092546497022842
    MPR
    SBR
    STRL

    EndNumber:
    UJPL  EndAbs

    ElseAbs:
    ; Rest := Number
    LLA   Rest
    LLA   Number
    LDRL
    STRL

    ; Power := 0
    LDCI  0
    STL   Power

    EndAbs:
    ; IF ABS(Rest) <= 1.0E-16 THEN
    LLA   Rest
    LDRL
    ABR
    LDCRL Real_1_0EMinus16
    LEREAL
    FJPL  ElseAbs2

    ; Value := 0.5
    LLA   Value
    LDCRL Real_0_5F
    STRL
    UJPL  EndAbs2

    ElseAbs2:
    ; Square := Rest * Rest
    LLA   Square
    LLA   Rest
    LDRL
    DUPR
    MPR
    STRL

    ; Top := Rest * ((((0.03328736465164 * Square) + 14.00829975628) * Square) + 504.4648895059)
    LLA   Top
    LLA   Rest
    LDRL
    LDCRL Real_0_03328736465164
    LLA   Square
    LDRL
    MPR
    LDCRL Real_14_00829975628
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_504_4648895059
    ADR
    MPR
    STRL

    ; Value := 0.5 + (Top / ((((Square + 112.0940810966) * Square) + 1008.9297790117) - Top))
    LLA   Value
    LDCRL Real_0_5G
    LLA   Top
    LDRL
    LLA   Square
    LDRL
    LDCRL Real_112_0940810966
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_1008_9297790117
    ADR
    LLA   Top
    LDRL
    SBR
    DVR
    ADR
    STRL

    EndAbs2:
    LDL   Power
    LDCI  1000
    ADI
    LDCI  4
    MODI
    UJPL  SelectPower

    Case0:
    ; Value := 2.0 * Value
    LLA   Value
    LDCRL Real_2
    LLA   Value
    LDRL
    MPR
    STRL
    UJPL  EndSelectPower

    Case1:
    ; Power := Power - 1
    LDL   Power
    DECI
    STL   Power

    ; Value := 6.324555320337 * Value
    LLA   Value
    LDCRL Real_6_324555320337
    LLA   Value
    LDRL
    MPR
    STRL
    UJPL  EndSelectPower

    Case2:
    ; Power := Power - 2
    LDL   Power
    LDCI  2
    SBI
    STL   Power

    ; Value := 20.0 * Value
    LLA   Value
    LDCRL Real_20
    LLA   Value
    LDRL
    MPR
    STRL
    UJPL  EndSelectPower

    Case3:
    ; Power := Power - 3
    LDL   Power
    LDCI  3
    SBI
    STL   Power

    ; Value := 63.24555320337 * Value
    LLA   Value
    LDCRL Real_63_24555320337
    LLA   Value
    LDRL
    MPR
    STRL
    UJPL  EndSelectPower

    SelectPower:
    ; CASE (Power + 1000) MOD 4 OF
    XJP   ExponentialCases

    EndSelectPower:
    ; Value.EXPONENT := Value.EXPONENT + (Power DIV 4)
    LLA   Value
    LDCI  7
    LDCI  8
    LLA   Value
    LDCI  7
    LDCI  8
    LDP
    LDL   Power
    LDCI  4
    DVI
    ADI
    STP

    ; Result := Value
    LLA   Result
    LLA   Value
    LDRL
    STRL

    Exit:
    RPU   25
.endproc

    .byte $00, $05             ; not used

;; The angle of a point, from -pi to pi.
.proc AngleOf
    ; FUNCTION AngleOf(Across: REAL; Up: REAL): REAL
    Across = 30    ; REAL: its place to the right, in this word and the three after it
    Up = 26        ; REAL: its place upwards, in this word and the three after it
    Result = 34    ; REAL: the angle
    Case = 1       ; INTEGER: the difference of the powers of 100, then what was done to Quotient
    Small = 2      ; REAL: a quotient of numbers of very different sizes
    Height = 6     ; REAL: Up without its sign
    Side = 10      ; REAL: Across without its sign
    Quotient = 14  ; REAL: Height over Side, or the other way round
    Square = 18    ; REAL: its square
    Angle = 22     ; REAL: the angle

    ProcedureHeader Exit, 25

    ; Side := ABS(Across)
    LLA   Side
    LLA   Across
    LDRL
    ABR
    STRL

    ; Height := ABS(Up)
    LLA   Height
    LLA   Up
    LDRL
    ABR
    STRL

    ; IF Side = 0.0 THEN
    LLA   Side
    LDRL
    LDCRL Real_0E
    EQREAL
    FJPL  ElseSide

    ; IF Height = 0.0 THEN
    LLA   Height
    LDRL
    LDCRL Real_0F
    EQREAL
    FJPL  ElseHeight

    ; HALT
    CXG   KERNEL, Kernel::HALT
    UJPL  EndHeight

    ElseHeight:
    ; Angle := 1.570796326795
    LLA   Angle
    LDCRL Real_1_570796326795C
    STRL

    EndHeight:
    UJPL  EndSide

    ElseSide:
    ; IF Height = 0.0 THEN
    LLA   Height
    LDRL
    LDCRL Real_0G
    EQREAL
    FJPL  ElseHeight2

    ; Angle := 0.0
    LLA   Angle
    LDCRL Real_0H
    STRL
    UJPL  EndSide

    ElseHeight2:
    ; Case := Height.EXPONENT - Side.EXPONENT
    LLA   Height
    LDCI  7
    LDCI  8
    LDP
    LLA   Side
    LDCI  7
    LDCI  8
    LDP
    SBI
    STL   Case

    ; IF ABS(Case) >= (63 - 5) THEN
    LDL   Case
    ABI
    LDCI  63
    LDCI  5
    SBI
    GEQI
    FJPL  ElseAbs

    ; IF Case >= 0 THEN
    LDL   Case
    LDCI  0
    GEQI
    FJPL  ElseCase

    ; Angle := 1.570796326795
    LLA   Angle
    LDCRL Real_1_570796326795D
    STRL
    UJPL  EndCase

    ElseCase:
    ; Height.EXPONENT := 63
    LLA   Height
    LDCI  7
    LDCI  8
    LDCI  63
    STP

    ; Side.EXPONENT := 63
    LLA   Side
    LDCI  7
    LDCI  8
    LDCI  63
    STP

    ; Small := Height / Side
    LLA   Small
    LLA   Height
    LDRL
    LLA   Side
    LDRL
    DVR
    STRL

    ; IF (Small.EXPONENT + Case) > 0 THEN
    LLA   Small
    LDCI  7
    LDCI  8
    LDP
    LDL   Case
    ADI
    LDCI  0
    LEQI
    FJP   ThenExponent
    UJPL  ElseExponent

    ThenExponent:
    ; Small.EXPONENT := Small.EXPONENT + Case
    LLA   Small
    LDCI  7
    LDCI  8
    LLA   Small
    LDCI  7
    LDCI  8
    LDP
    LDL   Case
    ADI
    STP

    ; Angle := Small
    LLA   Angle
    LLA   Small
    LDRL
    STRL
    UJPL  EndCase

    ElseExponent:
    ; Angle := 0.0
    LLA   Angle
    LDCRL Real_0I
    STRL

    EndCase:
    UJPL  EndSide

    ElseAbs:
    ; Quotient := Height / Side
    LLA   Quotient
    LLA   Height
    LDRL
    LLA   Side
    LDRL
    DVR
    STRL

    ; Case := 0
    LDCI  0
    STL   Case

    ; IF Quotient > 1.0 THEN
    LLA   Quotient
    LDRL
    LDCRL Real_1B
    LEREAL
    FJP   ThenQuotient
    UJPL  EndQuotient

    ThenQuotient:
    ; Quotient := 1.0 / Quotient
    LLA   Quotient
    LDCRL Real_1C
    LLA   Quotient
    LDRL
    DVR
    STRL

    ; Case := 2
    LDCI  2
    STL   Case

    EndQuotient:
    ; IF Quotient > 0.26794919243112 THEN
    LLA   Quotient
    LDRL
    LDCRL Real_0_26794919243112
    LEREAL
    FJP   ThenQuotient2
    UJPL  EndQuotient2

    ThenQuotient2:
    ; Quotient := (((0.73205080756888 * Quotient) - 1.0) + Quotient) / (1.732050807569 + Quotient)
    LLA   Quotient
    LDCRL Real_0_73205080756888
    LLA   Quotient
    LDRL
    MPR
    LDCRL Real_1D
    SBR
    LLA   Quotient
    LDRL
    ADR
    LDCRL Real_1_732050807569
    LLA   Quotient
    LDRL
    ADR
    DVR
    STRL

    ; Case := Case + 1
    LDL   Case
    INCI
    STL   Case

    EndQuotient2:
    ; IF ABS(Quotient) <= 1.0E-9 THEN
    LLA   Quotient
    LDRL
    ABR
    LDCRL Real_1_0EMinus9C
    LEREAL
    FJPL  ElseAbs2

    ; Angle := Quotient
    LLA   Angle
    LLA   Quotient
    LDRL
    STRL
    UJPL  EndAbs

    ElseAbs2:
    ; Square := Quotient * Quotient
    LLA   Square
    LLA   Quotient
    LDRL
    DUPR
    MPR
    STRL

    ; Angle := Quotient + (((Quotient * Square) * (((((((-0.8375829936815) * Square) + (-8.494624035132)) * Square) +
    ;   (-20.50585519586)) * Square) + (-13.68876889419))) / (((((((Square + 15.02400116003) * Square) + 59.5784361426)
    ;   * Square) + 86.15734959713) * Square) + 41.06630668258))
    LLA   Angle
    LLA   Quotient
    LDRL
    LLA   Quotient
    LDRL
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus0_8375829936815
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus8_494624035132
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus20_50585519586
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_Minus13_68876889419
    ADR
    MPR
    LLA   Square
    LDRL
    LDCRL Real_15_02400116003
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_59_5784361426
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_86_15734959713
    ADR
    LLA   Square
    LDRL
    MPR
    LDCRL Real_41_06630668258
    ADR
    DVR
    ADR
    STRL

    EndAbs:
    LDL   Case
    UJPL  SelectCase

    Case0:
    UJPL  EndSide

    Case1:
    ; Angle := 0.5235987755983 + Angle
    LLA   Angle
    LDCRL Real_0_5235987755983
    LLA   Angle
    LDRL
    ADR
    STRL
    UJPL  EndSide

    Case2:
    ; Angle := 1.570796326795 - Angle
    LLA   Angle
    LDCRL Real_1_570796326795E
    LLA   Angle
    LDRL
    SBR
    STRL
    UJPL  EndSide

    Case3:
    ; Angle := 1.047197551197 - Angle
    LLA   Angle
    LDCRL Real_1_047197551197
    LLA   Angle
    LDRL
    SBR
    STRL
    UJPL  EndSide

    SelectCase:
    ; CASE Case OF
    XJP   AngleOfCases

    EndSide:
    ; IF Across < 0.0 THEN
    LLA   Across
    LDRL
    LDCRL Real_0J
    GEREAL
    FJP   ThenAcross
    UJPL  EndAcross

    ThenAcross:
    ; Angle := 3.14159265359 - Angle
    LLA   Angle
    LDCRL Real_3_14159265359
    LLA   Angle
    LDRL
    SBR
    STRL

    EndAcross:
    ; IF Up >= 0.0 THEN
    LLA   Up
    LDRL
    LDCRL Real_0K
    GEREAL
    FJPL  ElseUp

    ; Result := Angle
    LLA   Result
    LLA   Angle
    LDRL
    STRL
    UJPL  Exit

    ElseUp:
    ; Result := -Angle
    LLA   Result
    LLA   Angle
    LDRL
    NGR
    STRL

    Exit:
    RPU   33
.endproc

    .byte $00, $05             ; not used

;; ATAN: the angle for a tangent.
.proc ArcTangent
    ; FUNCTION ArcTangent(Number: REAL): REAL
    Number = 1  ; REAL: the tangent, in this word and the three after it
    Result = 5  ; REAL: the angle

    ProcedureHeader Exit, 0

    ; Result := AngleOf(1.0, Number)
    LLA   Result
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDCRL Real_1E
    LLA   Number
    LDRL
    CGP   RealOps::ANGLE_OF
    STRL

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; LN: the logarithm to the base e.
.proc NaturalLogarithm
    ; FUNCTION NaturalLogarithm(Number: REAL): REAL
    Number = 1  ; REAL: the number, in this word and the three after it
    Result = 5  ; REAL: the logarithm

    ProcedureHeader Exit, 0

    ; Result := 2.302585092994 * DecimalLogarithm(Number)
    LLA   Result
    LDCRL Real_2_302585092994
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LLA   Number
    LDRL
    CGP   RealOps::DECIMAL_LOGARITHM
    MPR
    STRL

    Exit:
    RPU   4
.endproc

;; FREADREAL: reads a real from a file.
.proc ReadReal
    ; PROCEDURE ReadReal(File: ^FileInformation; Number: ^REAL)
    File = 43    ; ^FileInformation: the file
    Number = 42  ; ^REAL: gets it
    Text = 1     ; STRING[80]: its text

    ProcedureHeader Exit, 41

    ; IF ReadText(File, Text) THEN
    LDCI  0
    LDL   File
    LLA   Text
    CGP   RealOps::READ_TEXT
    FJPL  Exit

    ; Number^ := ToReal(Text)
    LDL   Number
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LLA   Text
    LDCN
    CGP   RealOps::TO_REAL
    STRL

    Exit:
    RPU   43
.endproc

    .byte $00, $05             ; not used

;; FWRITEREAL: writes a real to a file.
.proc WriteReal
    ; PROCEDURE WriteReal(File: ^FileInformation; Number: REAL; Width: INTEGER; Places: INTEGER)
    File = 23    ; ^FileInformation: the file
    Number = 19  ; REAL: the real, in this word and the three after it
    Width = 18   ; INTEGER: the least characters
    Places = 17  ; INTEGER: the decimal places, or below 0 for as many as there are
    Text = 1     ; STRING[30]: its text

    ProcedureHeader Exit, 16

    ; FromReal(Number, Width, Places, Text)
    LLA   Number
    LDRL
    LDL   Width
    LDL   Places
    LLA   Text
    CGP   RealOps::FROM_REAL

    ; IF Width < LENGTH(Text) THEN
    LDL   Width
    LLA   Text
    LDCI  0
    LDB
    GEQI
    FJP   ThenWidth
    UJPL  EndWidth

    ThenWidth:
    ; Width := LENGTH(Text)
    LLA   Text
    LDCI  0
    LDB
    STL   Width

    EndWidth:
    ; WriteString(File, Text, Width)
    LDL   File
    LLA   Text
    LDCN
    LDL   Width
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   23
.endproc

    .byte $00, $07             ; not used

;; The real that a text stands for.
.proc ToReal
    ; FUNCTION ToReal(TextPlace: WORD): REAL
    TextPlace = 52  ; WORD: the text
    TextRec = 51    ; WORD: its segment
    Result = 53     ; REAL: the real
    Last = 1        ; INTEGER: the text's length
    Exponent = 2    ; INTEGER: the power of ten in the text
    Scale = 3       ; INTEGER: the power of ten for the digits
    Place = 4       ; INTEGER: the place in the text
    IsNegative = 5  ; BOOLEAN: there was a minus sign
    Number = 6      ; REAL: the digits
    Text = 10       ; STRING[80]: the text

    ProcedureHeader Exit, 50

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   80

    ; Number := 0
    LLA   Number
    LDCI  0
    FLT
    STRL

    ; Scale := 0
    LDCI  0
    STL   Scale

    ; Exponent := 0
    LDCI  0
    STL   Exponent

    ; Last := LENGTH(Text)
    LLA   Text
    LDCI  0
    LDB
    STL   Last

    ; IF Last = 0 THEN
    LDL   Last
    LDCI  0
    NFJ   ThenLast
    UJPL  ElseLast

    ThenLast:
    ; Result := 0.0
    LLA   Result
    LDCRL Real_0L
    STRL
    UJPL  Exit

    ElseLast:
    ; IsNegative := Text[1] = '-'
    LLA   Text
    LDCI  1
    LDB
    LDCI  '-'
    EQUI
    STL   IsNegative

    ; IF IsNegative OR (Text[1] = '+') THEN
    LDL   IsNegative
    LLA   Text
    LDCI  1
    LDB
    LDCI  '+'
    EQUI
    LOR
    FJPL  ElseIsNegative

    ; Place := 2
    LDCI  2
    STL   Place
    UJPL  EndIsNegative

    ElseIsNegative:
    ; Place := 1
    LDCI  1
    STL   Place

    EndIsNegative:
    ; WHILE (Place <= Last) AND (Text[Place] IN Digits) DO
    LDL   Place
    LDL   Last
    LEQI
    LLA   Text
    LDL   Place
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    LAND
    FJPL  EndPlace

    ; Number := ((Number * 10) + Text[Place]) - 48
    LLA   Number
    LLA   Number
    LDRL
    LDCI  10
    FLT
    MPR
    LLA   Text
    LDL   Place
    LDB
    FLT
    ADR
    LDCI  48
    FLT
    SBR
    STRL

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndIsNegative

    EndPlace:
    ; IF (Text[Place] = '.') AND (Place < Last) THEN
    LLA   Text
    LDL   Place
    LDB
    LDCI  '.'
    EQUI
    LDL   Place
    LDL   Last
    GEQI
    BNOT
    LAND
    FJPL  EndText2

    RepeatPlace:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; IF Text[Place] IN Digits THEN
    LLA   Text
    LDL   Place
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    FJPL  EndText

    ; Scale := Scale - 1
    LDL   Scale
    DECI
    STL   Scale

    ; Number := (Number * 10) + (Text[Place] - '0')
    LLA   Number
    LLA   Number
    LDRL
    LDCI  10
    FLT
    MPR
    LLA   Text
    LDL   Place
    LDB
    LDCI  '0'
    SBI
    FLT
    ADR
    STRL

    EndText:
    ; UNTIL (Place >= Last) OR (NOT (Text[Place] IN Digits))
    LDL   Place
    LDL   Last
    GEQI
    LLA   Text
    LDL   Place
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    LNOT
    LOR
    FJPL  RepeatPlace

    EndText2:
    ; IF IsNegative THEN
    LDL   IsNegative
    FJPL  EndIsNegative2

    ; Number := -Number
    LLA   Number
    LLA   Number
    LDRL
    NGR
    STRL

    EndIsNegative2:
    ; IF ((Text[Place] = 'e') OR (Text[Place] = 'E')) AND (Place < Last) THEN
    LLA   Text
    LDL   Place
    LDB
    LDCI  'e'
    EQUI
    LLA   Text
    LDL   Place
    LDB
    LDCI  'E'
    EQUI
    LOR
    LDL   Place
    LDL   Last
    GEQI
    BNOT
    LAND
    FJPL  EndText3

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; IsNegative := Text[Place] = '-'
    LLA   Text
    LDL   Place
    LDB
    LDCI  '-'
    EQUI
    STL   IsNegative

    ; IF IsNegative OR (Text[Place] = '+') THEN
    LDL   IsNegative
    LLA   Text
    LDL   Place
    LDB
    LDCI  '+'
    EQUI
    LOR
    FJPL  EndIsNegative3

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    EndIsNegative3:
    ; WHILE (Place <= Last) AND (Text[Place] IN Digits) DO
    LDL   Place
    LDL   Last
    LEQI
    LLA   Text
    LDL   Place
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    LAND
    FJPL  EndPlace2

    ; Exponent := ((Exponent * 10) + Text[Place]) - 48
    LDL   Exponent
    LDCI  10
    MPI
    LLA   Text
    LDL   Place
    LDB
    ADI
    LDCI  48
    SBI
    STL   Exponent

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndIsNegative3

    EndPlace2:
    ; IF IsNegative THEN
    LDL   IsNegative
    FJPL  EndText3

    ; Exponent := -Exponent
    LDL   Exponent
    NGI
    STL   Exponent

    EndText3:
    ; Scale := Exponent + Scale
    LDL   Exponent
    LDL   Scale
    ADI
    STL   Scale

    ; IF Scale < 0 THEN
    LDL   Scale
    LDCI  0
    GEQI
    FJP   ThenScale
    UJPL  ElseScale

    ThenScale:
    ; Exponent := (-Scale) DIV 2
    LDL   Scale
    NGI
    LDCI  2
    DVI
    STL   Exponent

    ; Number := Number / POWEROFTEN(Exponent)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Exponent
    CXG   KERNEL, Kernel::POWEROFTEN
    DVR
    STRL

    ; Number := Number / POWEROFTEN((-Scale) - Exponent)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Scale
    NGI
    LDL   Exponent
    SBI
    CXG   KERNEL, Kernel::POWEROFTEN
    DVR
    STRL
    UJPL  EndScale

    ElseScale:
    ; Exponent := Scale DIV 2
    LDL   Scale
    LDCI  2
    DVI
    STL   Exponent

    ; Number := Number * POWEROFTEN(Exponent)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Exponent
    CXG   KERNEL, Kernel::POWEROFTEN
    MPR
    STRL

    ; Number := Number * POWEROFTEN(Scale - Exponent)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Scale
    LDL   Exponent
    SBI
    CXG   KERNEL, Kernel::POWEROFTEN
    MPR
    STRL

    EndScale:
    ; Result := Number
    LLA   Result
    LLA   Number
    LDRL
    STRL

    Exit:
    RPU   52
.endproc

;; Reads a real's characters.
.proc ReadText
    ; FUNCTION ReadText(File: ^FileInformation; Text: ^STRING[80]): BOOLEAN
    File = 56          ; ^FileInformation: the file
    Text = 55          ; ^STRING[80]: gets them
    Result = 57        ; BOOLEAN: whether there is a real
    Place = 1          ; INTEGER: the place in the text
    Room = 2           ; INTEGER: for <ScreenOpsCode::CheckCharacter>, not set here
    ExponentPlace = 3  ; INTEGER: the place after the E, or 0
    PointPlace = 4     ; INTEGER: the place after the point, or 0
    IsGood = 5         ; BOOLEAN: the character belongs to it
    Letter = 6         ; CHAR: the character
    Allowed = 7        ; SET OF CHAR: the characters that can come
    Letters = 14       ; STRING[80]: the text

    ProcedureHeader Exit, 54

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; WAIT(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    WAIT

    ; IF File^.STATE = NEEDS_CHARACTER THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    NFJ   ThenState
    UJPL  EndState

    ThenState:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT

    EndState:
    ; WHILE File^.WINDOW^[0] = ' ' DO
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    LDCI  ' '
    NFJ   ThenWindow
    UJPL  EndWindow

    ThenWindow:
    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT
    UJPL  EndState

    EndWindow:
    ; Place := 1
    LDCI  1
    STL   Place

    ; ExponentPlace := 0
    LDCI  0
    STL   ExponentPlace

    ; PointPlace := 0
    LDCI  0
    STL   PointPlace

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    RepeatIsGood:
    ; Letters[Place] := File^.WINDOW^[0]
    LLA   Letters
    LDL   Place
    LDL   File
    IND   FileInformation::WINDOW
    LDCI  0
    LDB
    STB

    ; GOTO NextLetter
    LLA   Letters
    LDL   Place
    LDB
    UJPL  NextLetter

    NextGrom $ED61

    NextLetter:
    ; Letter := Letters[Place]
    STL   Letter

    ; IF File^.UNIT <> 1 THEN
    LDL   File
    IND   FileInformation::UNIT
    LDCI  1
    EFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  EndUnit

    ElseUnit:
    ; IF CheckCharacter(Letters, Place, Room) THEN
    LDCI  0
    LLA   Letters
    LLA   Place
    LLA   Room
    CXG   SCREENOP, ScreenOps::CHECK_CHARACTER
    FJPL  EndUnit

    ; IF ExponentPlace <> 0 THEN
    LDL   ExponentPlace
    LDCI  0
    EFJ   ThenExponentPlace
    UJPL  EndExponentPlace

    ThenExponentPlace:
    ; IF Place < ExponentPlace THEN
    LDL   Place
    LDL   ExponentPlace
    GEQI
    FJP   ThenExponentPlace2
    UJPL  EndExponentPlace

    ThenExponentPlace2:
    ; ExponentPlace := 0
    LDCI  0
    STL   ExponentPlace

    EndExponentPlace:
    ; IF PointPlace <> 0 THEN
    LDL   PointPlace
    LDCI  0
    EFJ   ThenPointPlace
    UJPL  EndPointPlace

    ThenPointPlace:
    ; IF Place < PointPlace THEN
    LDL   Place
    LDL   PointPlace
    GEQI
    FJP   ThenPointPlace2
    UJPL  EndPointPlace

    ThenPointPlace2:
    ; PointPlace := 0
    LDCI  0
    STL   PointPlace

    EndPointPlace:
    ; Letter := '0'
    LDCI  '0'
    STL   Letter

    EndUnit:
    ; Allowed := Digits
    LLA   Allowed
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    ADJ   7
    STM   7

    ; IF ExponentPlace = 0 THEN
    LDL   ExponentPlace
    LDCI  0
    NFJ   ThenExponentPlace3
    UJPL  ElseExponentPlace

    ThenExponentPlace3:
    ; Allowed := Allowed + ['E', 'e']
    LLA   Allowed
    LLA   Allowed
    LDM   7
    LDCI  7
    LDC   ReadTextSet, 7
    LDCI  7
    UNI
    ADJ   7
    STM   7

    ; IF Place = 2 THEN
    LDL   Place
    LDCI  2
    NFJ   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; Allowed := Allowed + ['+', '-']
    LLA   Allowed
    LLA   Allowed
    LDM   7
    LDCI  7
    LDC   ReadTextSet2, 3
    LDCI  3
    UNI
    ADJ   7
    STM   7

    EndPlace:
    ; IF PointPlace = 0 THEN
    LDL   PointPlace
    LDCI  0
    NFJ   ThenPointPlace3
    UJPL  EndPointPlace2

    ThenPointPlace3:
    ; Allowed := Allowed + ['.']
    LLA   Allowed
    LLA   Allowed
    LDM   7
    LDCI  7
    LDC   ReadTextSet3, 3
    LDCI  3
    UNI
    ADJ   7
    STM   7

    EndPointPlace2:
    UJPL  EndExponentPlace2

    ElseExponentPlace:
    ; IF Place = (ExponentPlace + 1) THEN
    LDL   Place
    LDL   ExponentPlace
    INCI
    NFJ   ThenExponentPlace4
    UJPL  EndExponentPlace2

    ThenExponentPlace4:
    ; Allowed := Allowed + ['+', '-']
    LLA   Allowed
    LLA   Allowed
    LDM   7
    LDCI  7
    LDC   ReadTextSet4, 3
    LDCI  3
    UNI
    ADJ   7
    STM   7

    EndExponentPlace2:
    ; IF (Letter = 'e') OR (Letter = 'E') THEN
    LDL   Letter
    LDCI  'e'
    EQUI
    LDL   Letter
    LDCI  'E'
    EQUI
    LOR
    FJPL  EndLetter

    ; IF ExponentPlace = 0 THEN
    LDL   ExponentPlace
    LDCI  0
    NFJ   ThenExponentPlace5
    UJPL  ElseExponentPlace2

    ThenExponentPlace5:
    ; ExponentPlace := Place
    LDL   Place
    STL   ExponentPlace
    UJPL  EndExponentPlace3

    ElseExponentPlace2:
    ; Allowed := []
    LLA   Allowed
    LDCI  0
    ADJ   7
    STM   7

    EndExponentPlace3:
    ; GOTO EndLetter
    UJPL  EndLetter

    EndLetter:
    ; IF Letter = '.' THEN
    LDL   Letter
    LDCI  '.'
    NFJ   ThenLetter
    UJPL  EndLetter2

    ThenLetter:
    ; IF (PointPlace = 0) AND (ExponentPlace = 0) THEN
    LDL   PointPlace
    LDCI  0
    EQUI
    LDL   ExponentPlace
    LDCI  0
    EQUI
    LAND
    FJPL  ElsePointPlace

    ; PointPlace := Place
    LDL   Place
    STL   PointPlace
    UJPL  EndPointPlace3

    ElsePointPlace:
    ; Allowed := []
    LLA   Allowed
    LDCI  0
    ADJ   7
    STM   7

    EndPointPlace3:
    ; GOTO EndLetter2
    UJPL  EndLetter2

    EndLetter2:
    ; IsGood := Letter IN Allowed
    LDL   Letter
    LLA   Allowed
    LDM   7
    LDCI  7
    INN
    STL   IsGood

    ; IF IsGood THEN
    LDL   IsGood
    FJPL  EndIsGood

    ; GetElement(File)
    LDL   File
    CXG   PASCALIO, PascalIo::GET_ELEMENT

    EndIsGood:
    ; UNTIL NOT IsGood
    LDL   IsGood
    LNOT
    FJPL  RepeatIsGood

    ; IF File^.STATE = NEEDS_CHARACTER THEN
    LDL   File
    IND   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    NFJ   ThenState2
    UJPL  EndState2

    ThenState2:
    ; File^.STATE := HAS_CHARACTER
    LDL   File
    INC   FileInformation::STATE
    LDCI  FileState::HAS_CHARACTER
    STO

    EndState2:
    ; SIGNAL(File^.LOCK)
    LDL   File
    INC   FileInformation::LOCK
    SIGNAL

    ; IF ((Place = 3) AND (Letters[1] IN Digits)) OR ((Place > 3) AND (NOT (Letters[Place - 2] IN ['+', '-', 'E',
    ;   'e']))) THEN
    LDL   Place
    LDCI  3
    EQUI
    LLA   Letters
    LDCI  1
    LDB
    LAE   KERNEL, KernelData::Digits
    LDM   4
    LDCI  4
    INN
    LAND
    LDL   Place
    LDCI  3
    LEQI
    BNOT
    LLA   Letters
    LDL   Place
    LDCI  2
    SBI
    LDB
    LDC   ReadTextSet5, 7
    LDCI  7
    INN
    LNOT
    LAND
    LOR
    FJPL  ElsePlace

    ; LENGTH(Letters) := Place - 2
    LLA   Letters
    LDCI  0
    LDL   Place
    LDCI  2
    SBI
    STB

    ; Text^ := Letters
    LDL   Text
    LLA   Letters
    ASTR  0, 80

    ; Result := TRUE
    LDCI  1
    STL   Result
    UJPL  Exit

    ElsePlace:
    ; IF Shared^.IO_RESULT = NO_ERROR THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::IO_RESULT
    LDCI  IoResult::NO_ERROR
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; Shared^.IO_RESULT := BAD_FORMAT
    LDE   KERNEL, KernelData::Shared
    LDCI  IoResult::BAD_FORMAT
    STO

    Exit:
    RPU   56
.endproc

    .byte $E6                  ; not used

;; Makes a real's text with a power of ten: a sign, 13 or 14 digits, and three digits for the power.
.proc ToDigits
    ; PROCEDURE ToDigits(Number: REAL; Exponent: ^INTEGER; Text: ^STRING[21])
    Number = 13    ; REAL: the real, in this word and the three after it
    Exponent = 12  ; ^INTEGER: gets the power of ten
    Text = 11      ; ^STRING[21]: gets the text
    Shift = 1      ; INTEGER: 1 or -1 when the first two digits have a digit before the point
    Place = 2      ; INTEGER: the place in the text, or a digit
    Index = 3      ; INTEGER: a byte of the real, or the power of ten
    HasTens = 4    ; BOOLEAN: the first digit isn't 0
    Parts = 5      ; RealWord: the real
    Unused = 9     ; WORD: not used

    ProcedureHeader Exit, 10

    ; LENGTH(Text^) := 21
    LDL   Text
    LDCI  0
    LDCI  21
    STB

    ; Parts := Number
    LLA   Parts
    LLA   Number
    LDRL
    STRL

    ; IF Parts.FIRST[0] = 0 THEN
    LLA   Parts
    LDCI  0
    IXA   1
    IND   0
    LDCI  0
    NFJ   ThenFirst
    UJPL  EndFirst

    ThenFirst:
    ; FILLCHAR(Parts.FIRST[1], 0, 6, 0)
    LLA   Parts
    LDCI  1
    IXA   1
    LDCI  0
    LDCI  6
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndFirst:
    ; IF Parts >= 0 THEN
    LLA   Parts
    LDRL
    LDCI  0
    FLT
    GEREAL
    FJPL  ElseParts

    ; Text^[1] := '+'
    LDL   Text
    LDCI  1
    LDCI  '+'
    STB
    UJPL  EndParts

    ElseParts:
    ; Text^[1] := '-'
    LDL   Text
    LDCI  1
    LDCI  '-'
    STB

    ; Parts.FIRST[0] := ABS(Parts.FIRST[0])
    LLA   Parts
    LDCI  0
    IXA   1
    LLA   Parts
    LDCI  0
    IXA   1
    IND   0
    ABI
    STO

    EndParts:
    ; Place := 2
    LDCI  2
    STL   Place

    ; FOR Index := 1 TO 7 DO
    LDCI  1
    LDCI  7
    STL   10
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   10
    LEQI
    FJPL  EndIndex

    ; Text^[Place] := (Parts[Index] DIV 10) + Zero
    LDL   Text
    LDL   Place
    LLA   Parts
    LDL   Index
    LDB
    LDCI  10
    DVI
    LOD   1, FromRealFrame::Zero
    ADI
    STB

    ; Text^[Place + 1] := (Parts[Index] MOD 10) + Zero
    LDL   Text
    LDL   Place
    INCI
    LLA   Parts
    LDL   Index
    LDB
    LDCI  10
    MODI
    LOD   1, FromRealFrame::Zero
    ADI
    STB

    ; Place := Place + 2
    LDL   Place
    LDCI  2
    ADI
    STL   Place

    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; Text^[17] := 'e'
    LDL   Text
    LDCI  17
    LDCI  'e'
    STB

    ; Shift := 0
    LDCI  0
    STL   Shift

    ; Index := ABS(Parts.EXPONENT - 64)
    LLA   Parts
    LDCI  RealWordBits::EXPONENT_WIDTH
    LDCI  RealWordBits::EXPONENT_BIT
    LDP
    LDCI  64
    SBI
    ABI
    STL   Index

    ; HasTens := Text^[2] <> '0'
    LDL   Text
    LDCI  2
    LDB
    LDCI  '0'
    NEQI
    STL   HasTens

    ; IF Parts.EXPONENT >= 64 THEN
    LLA   Parts
    LDCI  RealWordBits::EXPONENT_WIDTH
    LDCI  RealWordBits::EXPONENT_BIT
    LDP
    LDCI  64
    GEQI
    FJPL  ElseExponent

    ; Text^[18] := '+'
    LDL   Text
    LDCI  18
    LDCI  '+'
    STB

    ; IF HasTens THEN
    LDL   HasTens
    FJPL  EndHasTens

    ; Shift := 1
    LDCI  1
    STL   Shift

    EndHasTens:
    UJPL  EndExponent

    ElseExponent:
    ; Text^[18] := '-'
    LDL   Text
    LDCI  18
    LDCI  '-'
    STB

    ; IF HasTens THEN
    LDL   HasTens
    FJPL  EndExponent

    ; Shift := -1
    LDCI  1
    NGI
    STL   Shift

    EndExponent:
    ; IF HasTens THEN
    LDL   HasTens
    FJPL  ElseHasTens

    ; MOVERIGHT(Text, 3, Text, 4, 13)
    LDL   Text
    LDCI  3
    LDL   Text
    LDCI  4
    LDCI  13
    CXG   KERNEL, Kernel::MOVERIGHT
    UJPL  EndHasTens2

    ElseHasTens:
    ; Text^[16] := '0'
    LDL   Text
    LDCI  16
    LDCI  '0'
    STB

    ; Text^[2] := Text^[3]
    LDL   Text
    LDCI  2
    LDL   Text
    LDCI  3
    LDB
    STB

    EndHasTens2:
    ; Text^[3] := '.'
    LDL   Text
    LDCI  3
    LDCI  '.'
    STB

    ; Index := (Index * 2) + Shift
    LDL   Index
    LDCI  2
    MPI
    LDL   Shift
    ADI
    STL   Index

    ; IF Index = 128 THEN
    LDL   Index
    LDCI  128
    NFJ   ThenIndex
    UJPL  EndIndex2

    ThenIndex:
    ; Text^[18] := '+'
    LDL   Text
    LDCI  18
    LDCI  '+'
    STB

    ; Index := 0
    LDCI  0
    STL   Index

    EndIndex2:
    ; IF Parts.EXPONENT >= 64 THEN
    LLA   Parts
    LDCI  RealWordBits::EXPONENT_WIDTH
    LDCI  RealWordBits::EXPONENT_BIT
    LDP
    LDCI  64
    GEQI
    FJPL  ElseExponent2

    ; Exponent^ := Index
    LDL   Exponent
    LDL   Index
    STO
    UJPL  EndExponent2

    ElseExponent2:
    ; Exponent^ := -Index
    LDL   Exponent
    LDL   Index
    NGI
    STO

    EndExponent2:
    ; Place := Index DIV 100
    LDL   Index
    LDCI  100
    DVI
    STL   Place

    ; Text^[19] := Place + Zero
    LDL   Text
    LDCI  19
    LDL   Place
    LOD   1, FromRealFrame::Zero
    ADI
    STB

    ; Index := Index - (Place * 100)
    LDL   Index
    LDL   Place
    LDCI  100
    MPI
    SBI
    STL   Index

    ; Text^[20] := (Index DIV 10) + Zero
    LDL   Text
    LDCI  20
    LDL   Index
    LDCI  10
    DVI
    LOD   1, FromRealFrame::Zero
    ADI
    STB

    ; Text^[21] := (Index MOD 10) + Zero
    LDL   Text
    LDCI  21
    LDL   Index
    LDCI  10
    MODI
    LOD   1, FromRealFrame::Zero
    ADI
    STB

    Exit:
    RPU   16
.endproc

;; Puts a blank before a text that starts without one, and ends <FromReal>.
.proc Finish
    ; PROCEDURE Finish

    ProcedureHeader Exit, 0

    ; IF Text^[1] <> ' ' THEN
    LOD   1, FromRealFrame::Text
    LDCI  1
    LDB
    LDCI  ' '
    EFJ   ThenText
    UJPL  EndText

    ThenText:
    ; MOVERIGHT(Text, 1, Text, 2, LENGTH(Text^))
    LOD   1, FromRealFrame::Text
    LDCI  1
    LOD   1, FromRealFrame::Text
    LDCI  2
    LOD   1, FromRealFrame::Text
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVERIGHT

    ; Text^[1] := ' '
    LOD   1, FromRealFrame::Text
    LDCI  1
    LDCI  ' '
    STB

    ; LENGTH(Text^) := LENGTH(Text^) + 1
    LOD   1, FromRealFrame::Text
    LDCI  0
    LOD   1, FromRealFrame::Text
    LDCI  0
    LDB
    INCI
    STB

    EndText:
    ; Exit(RealOps::FromReal)
    LDCI  REALOPS
    LDCI  RealOps::FROM_REAL
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    Exit:
    RPU   0
.endproc

    .byte $0A                  ; not used

;; Makes a real's text: with a fixed point if there is room, otherwise with a power of ten.
.proc FromReal
    ; PROCEDURE FromReal(Number: REAL; Width: INTEGER; Places: INTEGER; Text: ^STRING[30])
    .using FromRealFrame

    ProcedureHeader Exit, 28

    ; Zero := '0'
    LDCI  '0'
    STL   Zero

    ; Ten := POWEROFTEN(1)
    LLA   Ten
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  1
    CXG   KERNEL, Kernel::POWEROFTEN
    STRL

    ; IF Places > 13 THEN
    LDL   Places
    LDCI  13
    LEQI
    FJP   ThenPlaces
    UJPL  EndPlaces

    ThenPlaces:
    ; Places := 13
    LDCI  13
    STL   Places

    EndPlaces:
    ; ToDigits(Number, Exponent, Text)
    LLA   Number
    LDRL
    LLA   Exponent
    LDL   Text
    CLP   RealOps::TO_DIGITS

    ; IF (((Width = 0) OR (Width = 1)) OR (Exponent > 13)) OR ((Width > 1) AND ((Exponent + 1) >= Width)) THEN
    LDL   Width
    LDCI  0
    EQUI
    LDL   Width
    LDCI  1
    EQUI
    LOR
    LDL   Exponent
    LDCI  13
    LEQI
    BNOT
    LOR
    LDL   Width
    LDCI  1
    LEQI
    BNOT
    LDL   Exponent
    INCI
    LDL   Width
    GEQI
    LAND
    LOR
    FJPL  EndWidth

    ; Finish
    CLP   RealOps::FINISH

    EndWidth:
    ; IF (Width < 0) OR ((Width - 1) > 13) THEN
    LDL   Width
    LDCI  0
    GEQI
    BNOT
    LDL   Width
    DECI
    LDCI  13
    LEQI
    BNOT
    LOR
    FJPL  ElseWidth

    ; WholeDigits := 13
    LDCI  13
    STL   WholeDigits
    UJPL  EndWidth2

    ElseWidth:
    ; WholeDigits := Width - 1
    LDL   Width
    DECI
    STL   WholeDigits

    EndWidth2:
    ; IF Places > 0 THEN
    LDL   Places
    LDCI  0
    LEQI
    FJP   ThenPlaces2
    UJPL  EndPlaces2

    ThenPlaces2:
    ; WholeDigits := (WholeDigits - Places) - 1
    LDL   WholeDigits
    LDL   Places
    SBI
    DECI
    STL   WholeDigits

    EndPlaces2:
    ; IF WholeDigits <= Exponent THEN
    LDL   WholeDigits
    LDL   Exponent
    LEQI
    FJPL  EndWholeDigits

    ; Finish
    CLP   RealOps::FINISH

    EndWholeDigits:
    ; IF (Places >= 0) AND (Places <= 13) THEN
    LDL   Places
    LDCI  0
    GEQI
    LDL   Places
    LDCI  13
    LEQI
    LAND
    FJPL  ElsePlaces

    ; Half := 5 / POWEROFTEN(1 + Places)
    LLA   Half
    LDCI  5
    FLT
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  1
    LDL   Places
    ADI
    CXG   KERNEL, Kernel::POWEROFTEN
    DVR
    STRL
    UJPL  EndPlaces3

    ElsePlaces:
    ; Half := 0
    LLA   Half
    LDCI  0
    FLT
    STRL

    EndPlaces3:
    ; Rounded := ABS(Number) + Half
    LLA   Rounded
    LLA   Number
    LDRL
    ABR
    LLA   Half
    LDRL
    ADR
    STRL

    ; ToDigits(Rounded, Exponent, Digits)
    LLA   Rounded
    LDRL
    LLA   Exponent
    LLA   Digits
    CLP   RealOps::TO_DIGITS

    ; IF ((((Exponent + 1) >= Width) AND (Width > 1)) OR (WholeDigits <= Exponent)) OR (Exponent > 13) THEN
    LDL   Exponent
    INCI
    LDL   Width
    GEQI
    LDL   Width
    LDCI  1
    LEQI
    BNOT
    LAND
    LDL   WholeDigits
    LDL   Exponent
    LEQI
    LOR
    LDL   Exponent
    LDCI  13
    LEQI
    BNOT
    LOR
    FJPL  EndExponent

    ; Finish
    CLP   RealOps::FINISH

    EndExponent:
    ; Text^ := Digits
    LDL   Text
    LLA   Digits
    ASTR  0, 80

    ; IF Number < 0 THEN
    LLA   Number
    LDRL
    LDCI  0
    FLT
    GEREAL
    FJP   ThenNumber
    UJPL  ElseNumber

    ThenNumber:
    ; Text^[1] := '-'
    LDL   Text
    LDCI  1
    LDCI  '-'
    STB
    UJPL  EndNumber

    ElseNumber:
    ; Text^[1] := ' '
    LDL   Text
    LDCI  1
    LDCI  ' '
    STB

    EndNumber:
    ; MOVELEFT(Text, 4, Text, 3, 13)
    LDL   Text
    LDCI  4
    LDL   Text
    LDCI  3
    LDCI  13
    CXG   KERNEL, Kernel::MOVELEFT

    ; IF Exponent >= 0 THEN
    LDL   Exponent
    LDCI  0
    GEQI
    FJPL  ElseExponent

    ; MOVERIGHT(Text, Exponent + 3, Text, Exponent + 4, (13 - Exponent) - 1)
    LDL   Text
    LDL   Exponent
    LDCI  3
    ADI
    LDL   Text
    LDL   Exponent
    LDCI  4
    ADI
    LDCI  13
    LDL   Exponent
    SBI
    DECI
    CXG   KERNEL, Kernel::MOVERIGHT

    ; PointPlace := Exponent + 3
    LDL   Exponent
    LDCI  3
    ADI
    STL   PointPlace
    UJPL  EndExponent2

    ElseExponent:
    ; MOVERIGHT(Text, 2, Text, 3 - Exponent, 13)
    LDL   Text
    LDCI  2
    LDL   Text
    LDCI  3
    LDL   Exponent
    SBI
    LDCI  13
    CXG   KERNEL, Kernel::MOVERIGHT

    ; FILLCHAR(Text, 2, 1 - Exponent, 48)
    LDL   Text
    LDCI  2
    LDCI  1
    LDL   Exponent
    SBI
    LDCI  48
    CXG   KERNEL, Kernel::FILLCHAR

    ; PointPlace := 3
    LDCI  3
    STL   PointPlace

    EndExponent2:
    ; Text^[PointPlace] := '.'
    LDL   Text
    LDL   PointPlace
    LDCI  '.'
    STB

    ; IF Places < 0 THEN
    LDL   Places
    LDCI  0
    GEQI
    FJP   ThenPlaces3
    UJPL  ElsePlaces2

    ThenPlaces3:
    ; Length := 13 + 2
    LDCI  13
    LDCI  2
    ADI
    STL   Length

    WhileLength:
    ; WHILE (Length > (PointPlace + 1)) AND (Text^[Length] = '0') DO
    LDL   Length
    LDL   PointPlace
    INCI
    LEQI
    BNOT
    LDL   Text
    LDL   Length
    LDB
    LDCI  '0'
    EQUI
    LAND
    FJPL  EndLength

    ; Length := Length - 1
    LDL   Length
    DECI
    STL   Length
    UJPL  WhileLength

    EndLength:
    UJPL  EndPlaces4

    ElsePlaces2:
    ; IF Places = 0 THEN
    LDL   Places
    LDCI  0
    NFJ   ThenPlaces4
    UJPL  ElsePlaces3

    ThenPlaces4:
    ; Length := PointPlace - 1
    LDL   PointPlace
    DECI
    STL   Length
    UJPL  EndPlaces4

    ElsePlaces3:
    ; Length := PointPlace + Places
    LDL   PointPlace
    LDL   Places
    ADI
    STL   Length

    EndPlaces4:
    ; LENGTH(Text^) := Length
    LDL   Text
    LDCI  0
    LDL   Length
    STB

    ; Finish
    CLP   RealOps::FINISH

    Exit:
    RPU   35
.endproc

    .byte $0C                  ; not used

;; Changes a segment's real constants from the form that is the same for all machines to this one's.
.proc ConvertReals
    ; PROCEDURE ConvertReals(Info: ^Sib)
    Info = 18      ; ^Sib: the segment
    Place = 1      ; ^ARRAY[1] OF INTEGER: the constant
    IsDone = 2     ; BOOLEAN: its last word was reached
    Own = 3        ; ^Mscw: this procedure's record
    Offset = 4     ; INTEGER: the place of the reals in the constants
    Constants = 5  ; INTEGER: the place of the constants
    Half = 6       ; INTEGER: half of the power of ten
    Count = 7      ; INTEGER: the reals still to do
    Word = 8       ; INTEGER: the word of the constant
    Scale = 9      ; REAL: 10000: a word has four digits
    Number = 13    ; REAL: the real
    Base = 17      ; ^ARRAY[1] OF INTEGER: the segment

    ProcedureHeader Exit, 17

    ; Base := Info^.BASE
    LLA   Base
    LDL   Info
    MOV   0, 1

    ; Constants := Base^[7]
    LDL   Base
    LDCI  7
    IXA   1
    IND   0
    STL   Constants

    ; IF Constants <> 0 THEN
    LDL   Constants
    LDCI  0
    NEQI
    FJPL  Exit

    ; Offset := Base^[Constants]
    LDL   Base
    LDL   Constants
    IXA   1
    IND   0
    STL   Offset

    ; IF Offset <> 0 THEN
    LDL   Offset
    LDCI  0
    NEQI
    FJPL  Exit

    ; Count := Base^[Constants + Offset]
    LDL   Base
    LDL   Constants
    LDL   Offset
    ADI
    IXA   1
    IND   0
    STL   Count

    ; IF Count <> 0 THEN
    LDL   Count
    LDCI  0
    NEQI
    FJPL  Exit

    ; IF Base^[8] = 4 THEN
    LDL   Base
    LDCI  8
    IXA   1
    IND   0
    LDCI  4
    EQUI
    FJPL  ElseBase

    ; Place := Above(Base, (Constants + Offset) + 1)
    LDCI  0
    LLA   Base
    LDL   Constants
    LDL   Offset
    ADI
    INCI
    CXG   KERNEL, Kernel::ABOVE
    STL   Place

    ; Scale := POWEROFTEN(4)
    LLA   Scale
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  4
    CXG   KERNEL, Kernel::POWEROFTEN
    STRL

    WhileCount:
    ; WHILE Count > 0 DO
    LDL   Count
    LDCI  0
    LEQI
    BNOT
    FJPL  EndCount

    ; Number := Place^[1]
    LLA   Number
    LDL   Place
    LDCI  1
    IXA   1
    IND   0
    FLT
    STRL

    ; Word := 2
    LDCI  2
    STL   Word

    ; IsDone := FALSE
    LDCI  0
    STL   IsDone

    RepeatWord:
    ; IF Place^[Word] >= 0 THEN
    LDL   Place
    LDL   Word
    IXA   1
    IND   0
    LDCI  0
    GEQI
    FJPL  ElsePlace

    ; Number := Number * Scale
    LLA   Number
    LLA   Number
    LDRL
    LLA   Scale
    LDRL
    MPR
    STRL

    ; Half := Half + 4
    LDL   Half
    LDCI  4
    ADI
    STL   Half

    ; IF Number < 0 THEN
    LLA   Number
    LDRL
    LDCI  0
    FLT
    GEREAL
    FJP   ThenNumber
    UJPL  ElseNumber

    ThenNumber:
    ; Number := Number - Place^[Word]
    LLA   Number
    LLA   Number
    LDRL
    LDL   Place
    LDL   Word
    IXA   1
    IND   0
    FLT
    SBR
    STRL
    UJPL  EndNumber

    ElseNumber:
    ; Number := Number + Place^[Word]
    LLA   Number
    LLA   Number
    LDRL
    LDL   Place
    LDL   Word
    IXA   1
    IND   0
    FLT
    ADR
    STRL

    EndNumber:
    UJPL  EndPlace

    ElsePlace:
    ; IsDone := TRUE
    LDCI  1
    STL   IsDone

    EndPlace:
    ; Word := Word + 1
    LDL   Word
    INCI
    STL   Word

    ; UNTIL (Word = 6) OR IsDone
    LDL   Word
    LDCI  6
    EQUI
    LDL   IsDone
    LOR
    FJPL  RepeatWord

    ; IF Place^[0] < 0 THEN
    LDL   Place
    LDCI  0
    IXA   1
    IND   0
    LDCI  0
    GEQI
    FJP   ThenPlace
    UJPL  ElsePlace2

    ThenPlace:
    ; Half := (-Place^[0]) DIV 2
    LDL   Place
    LDCI  0
    IXA   1
    IND   0
    NGI
    LDCI  2
    DVI
    STL   Half

    ; Number := Number / POWEROFTEN(Half)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Half
    CXG   KERNEL, Kernel::POWEROFTEN
    DVR
    STRL

    ; Number := Number / POWEROFTEN((-Place^[0]) - Half)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Place
    LDCI  0
    IXA   1
    IND   0
    NGI
    LDL   Half
    SBI
    CXG   KERNEL, Kernel::POWEROFTEN
    DVR
    STRL
    UJPL  EndPlace2

    ElsePlace2:
    ; Half := Place^[0] DIV 2
    LDL   Place
    LDCI  0
    IXA   1
    IND   0
    LDCI  2
    DVI
    STL   Half

    ; Number := Number * POWEROFTEN(Half)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Half
    CXG   KERNEL, Kernel::POWEROFTEN
    MPR
    STRL

    ; Number := Number * POWEROFTEN(Place^[0] - Half)
    LLA   Number
    LLA   Number
    LDRL
    LDCI  0
    LDCI  0
    LDCI  0
    LDCI  0
    LDL   Place
    LDCI  0
    IXA   1
    IND   0
    LDL   Half
    SBI
    CXG   KERNEL, Kernel::POWEROFTEN
    MPR
    STRL

    EndPlace2:
    ; Place^ := Number
    LDL   Place
    LLA   Number
    LDRL
    STRL

    ; IF Word < 4 THEN
    LDL   Word
    LDCI  4
    GEQI
    FJP   ThenWord
    UJPL  EndWord

    ThenWord:
    ; Word := 4
    LDCI  4
    STL   Word

    EndWord:
    ; Place := Above(Place, Word)
    LDCI  0
    LLA   Place
    LDL   Word
    CXG   KERNEL, Kernel::ABOVE
    STL   Place

    ; Count := Count - 1
    LDL   Count
    DECI
    STL   Count
    UJPL  WhileCount

    EndCount:
    UJPL  Exit

    ElseBase:
    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; ExecError(Own^.DYNAMIC_LINK^.REC, 0, REAL_SIZE)
    LDL   Own
    IND   Mscw::DYNAMIC_LINK
    IND   Mscw::REC
    LDCI  0
    LDCI  ExecutionError::REAL_SIZE
    CXG   KERNEL, Kernel::EXEC_ERROR

    Exit:
    RPU   18
.endproc

    .byte $0C                  ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <RealOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; 0.0.
Real_0:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.0.
Real_0B:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.1.
Real_0_1:
    .byte $3F, $0A, $00, $00, $00, $00, $00, $00

;; 0.818376.
Real_0_818376:
    .byte $3F, $51, $53, $4C, $00, $00, $00, $00

;; 0.259016.
Real_0_259016:
    .byte $3F, $19, $5A, $10, $00, $00, $00, $00

;; 2.59016.
Real_2_59016:
    .byte $40, $02, $3B, $01, $3C, $00, $00, $00

;; 0.0818376.
Real_0_0818376:
    .byte $3F, $08, $12, $25, $3C, $00, $00, $00

;; 0.25.
Real_0_25:
    .byte $3F, $19, $00, $00, $00, $00, $00, $00

;; 0.5.
Real_0_5:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 0.5.
Real_0_5B:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 10.0.
Real_10:
    .byte $40, $0A, $00, $00, $00, $00, $00, $00

;; 102940.0.
Real_102940:
    .byte $42, $0A, $1D, $28, $00, $00, $00, $00

;; 1.570796326795.
Real_1_570796326795:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $1320, $1830 ; not used

;; 0.31830988618379.
Real_0_31830988618379:
    .byte $3F, $1F, $53, $09, $58, $3D, $53, $4F
    .dbyt $1EE2, $1BF1 ; not used

;; 1.570796326795.
Real_1_570796326795B:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $1320, $1830 ; not used

;; 0.31830988618379.
Real_0_31830988618379B:
    .byte $3F, $1F, $53, $09, $58, $3D, $53, $4F
    .dbyt $1EE2, $1BF1 ; not used

;; 0.5.
Real_0_5C:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 3.141592.
Real_3_141592:
    .byte $40, $03, $0E, $0F, $5C, $00, $00, $00

;; 0.0000006535897932385.
Real_0_0000006535897932385:
    .byte $3C, $41, $23, $59, $4F, $20, $26, $32
    .dbyt $11F8, $FFFF ; not used

;; 1.0E-9.
Real_1_0EMinus9:
    .byte $3B, $0A, $00, $00, $00, $00, $00, $00

;; 2.720479095789E-15.
Real_2_720479095789EMinus15:
    .byte $38, $1B, $14, $2F, $5A, $5F, $4E, $5A
    .dbyt $22B4, $181F ; not used

;; -7.642917806891E-13.
Real_Minus7_642917806891EMinus13:
    .byte $C6, $B4, $2A, $5B, $4E, $06, $59, $0A
    .dbyt $0416, $1E36 ; not used

;; 1.605893649037E-10.
Real_1_605893649037EMinus10:
    .byte $3B, $01, $3C, $3A, $5D, $40, $5A, $25
    .dbyt $1BF6, $239A ; not used

;; -0.00000002505210679828.
Real_Minus0_00000002505210679828:
    .byte $C3, $FE, $32, $34, $0A, $43, $62, $1C
    .dbyt $1D22, $11C0 ; not used

;; 0.000002755731921015.
Real_0_000002755731921015:
    .byte $3D, $02, $4B, $39, $1F, $5C, $0A, $0F
    .dbyt $149B, $17E7 ; not used

;; -0.000198412698412.
Real_Minus0_000198412698412:
    .byte $C1, $FF, $62, $29, $1A, $62, $29, $14
    .dbyt $00B8, $01C9 ; not used

;; 0.008333333333333.
Real_0_008333333333333:
    .byte $3E, $53, $21, $21, $21, $21, $21, $1E
    .dbyt $0C5D, $013A ; not used

;; -0.16666666666667.
Real_Minus0_16666666666667:
    .byte $C0, $F0, $42, $42, $42, $42, $42, $43
    .dbyt $1A0A, $13BC ; not used

;; 0.0.
Real_0C:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.0.
Real_0D:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.03162277660168.
Real_0_03162277660168:
    .byte $3F, $03, $10, $16, $4D, $42, $01, $44
    .dbyt $20BB, $0CF8 ; not used

;; 0.01.
Real_0_01:
    .byte $3F, $01, $00, $00, $00, $00, $00, $00

;; 0.01.
Real_0_01B:
    .byte $3F, $01, $00, $00, $00, $00, $00, $00

;; 0.31622776601684.
Real_0_31622776601684:
    .byte $3F, $1F, $3E, $1B, $4C, $3C, $10, $54
    .dbyt $20BB, $0CF8 ; not used

;; 0.1.
Real_0_1B:
    .byte $3F, $0A, $00, $00, $00, $00, $00, $00

;; 0.1.
Real_0_1C:
    .byte $3F, $0A, $00, $00, $00, $00, $00, $00

;; 0.5.
Real_0_5D:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 0.5.
Real_0_5E:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 1.0.
Real_1:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; 1.0E-9.
Real_1_0EMinus9B:
    .byte $3B, $0A, $00, $00, $00, $00, $00, $00

;; 0.8685889638065.
Real_0_8685889638065:
    .byte $3F, $56, $55, $58, $60, $26, $06, $32
    .dbyt $13AC, $159A ; not used

;; 0.8685889638065.
Real_0_8685889638065B:
    .byte $3F, $56, $55, $58, $60, $26, $06, $32
    .dbyt $13AC, $159A ; not used

;; -0.71433382153226.
Real_Minus0_71433382153226:
    .byte $C0, $B9, $2B, $21, $52, $0F, $20, $1A
    .dbyt $0A52, $1C84 ; not used

;; 6.250365112791.
Real_6_250365112791:
    .byte $40, $06, $19, $03, $41, $0B, $1B, $5B
    .dbyt $0345, $0C1C ; not used

;; -13.6823702415.
Real_Minus13_6823702415:
    .byte $BF, $F3, $44, $17, $46, $18, $0F, $00
    .dbyt $010C, $2580 ; not used

;; 8.516731987239.
Real_8_516731987239:
    .byte $40, $08, $33, $43, $1F, $62, $48, $27
    .dbyt $2296, $012C ; not used

;; -13.21047835016.
Real_Minus13_21047835016:
    .byte $BF, $F3, $15, $04, $4E, $23, $01, $3C
    .dbyt $15FC, $06A4 ; not used

;; 47.92525604387.
Real_47_92525604387:
    .byte $40, $2F, $5C, $34, $38, $04, $26, $46
    .dbyt $1CAB, $1A90 ; not used

;; -64.90668274094.
Real_Minus64_90668274094:
    .byte $BF, $C0, $5A, $42, $52, $4A, $09, $28
    .dbyt $10BC, $206C ; not used

;; 29.41575017232.
Real_29_41575017232:
    .byte $40, $1D, $29, $39, $32, $11, $17, $14
    .dbyt $08D5, $1C84 ; not used

;; 0.57564627324851.
Real_0_57564627324851:
    .byte $3F, $39, $38, $2E, $1B, $20, $30, $33
    .dbyt $13FA, $0834 ; not used

;; 290.12572.
Real_290_12572:
    .byte $41, $02, $5A, $0C, $39, $14, $00, $00

;; -290.12572.
Real_Minus290_12572:
    .byte $BE, $FE, $5A, $0C, $39, $14, $00, $00

;; 0.8685889638065.
Real_0_8685889638065C:
    .byte $3F, $56, $55, $58, $60, $26, $06, $32
    .dbyt $13AC, $159A ; not used

;; 1.1512.
Real_1_1512:
    .byte $40, $01, $0F, $0C, $00, $00, $00, $00

;; 0.000092546497022842.
Real_0_000092546497022842:
    .byte $3D, $5C, $36, $40, $61, $02, $1C, $2A
    .dbyt $1068, $2328 ; not used

;; 1.0E-16.
Real_1_0EMinus16:
    .byte $38, $01, $00, $00, $00, $00, $00, $00

;; 0.5.
Real_0_5F:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 0.03328736465164.
Real_0_03328736465164:
    .byte $3F, $03, $20, $57, $24, $2E, $33, $40
    .dbyt $1007, $FFFF ; not used

;; 14.00829975628.
Real_14_00829975628:
    .byte $40, $0E, $00, $52, $63, $4B, $3E, $50
    .dbyt $2004, $FFFF ; not used

;; 504.4648895059.
Real_504_4648895059:
    .byte $41, $05, $04, $2E, $30, $59, $32, $3B
    .dbyt $21F9, $FFFF ; not used

;; 0.5.
Real_0_5G:
    .byte $3F, $32, $00, $00, $00, $00, $00, $00

;; 112.0940810966.
Real_112_0940810966:
    .byte $41, $01, $0C, $09, $28, $51, $09, $42
    .dbyt $1810, $FFFF ; not used

;; 1008.9297790117.
Real_1008_9297790117:
    .byte $41, $0A, $08, $5C, $61, $4F, $01, $11
    .dbyt $06D0, $FFFF ; not used

;; 2.0.
Real_2:
    .byte $40, $02, $00, $00, $00, $00, $00, $00

;; 6.324555320337.
Real_6_324555320337:
    .byte $40, $06, $20, $2D, $37, $20, $03, $25
    .dbyt $1A67, $0CA8 ; not used

;; 20.0.
Real_20:
    .byte $40, $14, $00, $00, $00, $00, $00, $00

;; 63.24555320337.
Real_63_24555320337:
    .byte $40, $3F, $18, $37, $35, $14, $21, $46
    .dbyt $1A67, $0CA8 ; not used

;; 0.0.
Real_0E:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.0.
Real_0F:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 1.570796326795.
Real_1_570796326795C:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $1320, $1830 ; not used

;; 0.0.
Real_0G:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 0.0.
Real_0H:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 1.570796326795.
Real_1_570796326795D:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $1320, $1830 ; not used

;; 0.0.
Real_0I:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 1.0.
Real_1B:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; 1.0.
Real_1C:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; 0.26794919243112.
Real_0_26794919243112:
    .byte $3F, $1A, $4F, $31, $13, $18, $1F, $0C
    .dbyt $04CB, $0287 ; not used

;; 0.73205080756888.
Real_0_73205080756888:
    .byte $3F, $49, $14, $32, $50, $4B, $44, $58
    .dbyt $2244, $2489 ; not used

;; 1.0.
Real_1D:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; 1.732050807569.
Real_1_732050807569:
    .byte $40, $01, $49, $14, $32, $50, $4B, $45
    .dbyt $22AD, $0B77 ; not used

;; 1.0E-9.
Real_1_0EMinus9C:
    .byte $3B, $0A, $00, $00, $00, $00, $00, $00

;; -0.8375829936815.
Real_Minus0_8375829936815:
    .byte $C0, $AD, $4B, $52, $63, $24, $51, $32
    .dbyt $138D, $243A ; not used

;; -8.494624035132.
Real_Minus8_494624035132:
    .byte $BF, $F8, $31, $2E, $18, $03, $33, $20
    .dbyt $0814, $0DCE ; not used

;; -20.50585519586.
Real_Minus20_50585519586:
    .byte $BF, $EC, $32, $3A, $37, $13, $3A, $3C
    .dbyt $1815, $07BD ; not used

;; -13.68876889419.
Real_Minus13_68876889419:
    .byte $BF, $F3, $44, $57, $44, $59, $29, $5A
    .dbyt $23E8, $1B11 ; not used

;; 15.02400116003.
Real_15_02400116003:
    .byte $40, $0F, $02, $28, $01, $10, $00, $1E
    .dbyt $0B29, $17E9 ; not used

;; 59.5784361426.
Real_59_5784361426:
    .byte $40, $3B, $39, $54, $24, $0E, $1A, $00
    .dbyt $2606, $1171 ; not used

;; 86.15734959713.
Real_86_15734959713:
    .byte $40, $56, $0F, $49, $31, $3B, $47, $1E
    .dbyt $0BD0, $09D3 ; not used

;; 41.06630668258.
Real_41_06630668258:
    .byte $40, $29, $06, $3F, $06, $44, $19, $50
    .dbyt $1D9A, $04EF ; not used

;; 0.5235987755983.
Real_0_5235987755983:
    .byte $3F, $34, $23, $62, $4D, $37, $62, $1E
    .dbyt $0BAC, $1C8C ; not used

;; 1.570796326795.
Real_1_570796326795E:
    .byte $40, $01, $39, $07, $60, $20, $43, $5F
    .dbyt $1320, $1830 ; not used

;; 1.047197551197.
Real_1_047197551197:
    .byte $40, $01, $04, $47, $61, $37, $0B, $61
    .dbyt $19C5, $1D25 ; not used

;; 0.0.
Real_0J:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 3.14159265359.
Real_3_14159265359:
    .byte $40, $03, $0E, $0F, $5C, $41, $23, $5A
    .dbyt $2641, $0950 ; not used

;; 0.0.
Real_0K:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; 1.0.
Real_1E:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; 2.302585092994.
Real_2_302585092994:
    .byte $40, $02, $1E, $19, $55, $09, $1D, $5E
    .dbyt $0FCD, $1AB8 ; not used

;; 0.0.
Real_0L:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; The parts of a CASE of <Exponential>, from the first value to the last one.
ExponentialCases:
    .dbyt 0, 3
    CaseEntry Exponential::Case0, Exponential::EndSelectPower ; 0
    CaseEntry Exponential::Case1, Exponential::EndSelectPower ; 1
    CaseEntry Exponential::Case2, Exponential::EndSelectPower ; 2
    CaseEntry Exponential::Case3, Exponential::EndSelectPower ; 3

;; The parts of a CASE of <AngleOf>, from the first value to the last one.
AngleOfCases:
    .dbyt 0, 3
    CaseEntry AngleOf::Case0, AngleOf::EndSide               ; 0
    CaseEntry AngleOf::Case1, AngleOf::EndSide               ; 1
    CaseEntry AngleOf::Case2, AngleOf::EndSide               ; 2
    CaseEntry AngleOf::Case3, AngleOf::EndSide               ; 3

;; A set of <ReadText>.
ReadTextSet:
    .dbyt $0000, $0000, $0000, $0000, $0020, $0000, $0020

;; A set of <ReadText>.
ReadTextSet2:
    .dbyt $0000, $0000, $2800

;; A set of <ReadText>.
ReadTextSet3:
    .dbyt $0000, $0000, $4000

;; A set of <ReadText>.
ReadTextSet4:
    .dbyt $0000, $0000, $2800

;; A set of <ReadText>.
ReadTextSet5:
    .dbyt $0000, $0000, $2800, $0000, $0020, $0000, $0020

;; The procedure dictionary of <RealOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (Finish + 2 - SegmentStart) / 2    ; 18
    .dbyt (ToDigits + 2 - SegmentStart) / 2  ; 17
    .dbyt (AngleOf + 2 - SegmentStart) / 2   ; 16
    .dbyt (SineOrCosine + 2 - SegmentStart) / 2 ; 15
    .dbyt (ConvertReals + 2 - SegmentStart) / 2 ; 14
    .dbyt (FromReal + 2 - SegmentStart) / 2  ; 13
    .dbyt (ReadText + 2 - SegmentStart) / 2  ; 12
    .dbyt (ToReal + 2 - SegmentStart) / 2    ; 11
    .dbyt (WriteReal + 2 - SegmentStart) / 2 ; 10
    .dbyt (ReadReal + 2 - SegmentStart) / 2  ; 9
    .dbyt (SquareRoot + 2 - SegmentStart) / 2 ; 8
    .dbyt (Exponential + 2 - SegmentStart) / 2 ; 7
    .dbyt (ArcTangent + 2 - SegmentStart) / 2 ; 6
    .dbyt (NaturalLogarithm + 2 - SegmentStart) / 2 ; 5
    .dbyt (DecimalLogarithm + 2 - SegmentStart) / 2 ; 4
    .dbyt (Cosine + 2 - SegmentStart) / 2    ; 3
    .dbyt (Sine + 2 - SegmentStart) / 2      ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 18

;; Where <RealOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <RealOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "SCREENOP", 5, 0
    SegmentReference "PASCALIO", 4, 0
    SegmentReference "EXTRAIO ", 3, 0
    SegmentReference "        ", 0, 0

.endscope
