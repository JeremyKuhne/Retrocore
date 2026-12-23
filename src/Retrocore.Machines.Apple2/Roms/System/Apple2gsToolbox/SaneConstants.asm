; retrocore: style=strict
;; The polynomials and the constants of SANE's elementary functions ($F942-$FCA7). A number is an extended one: its
;; significand from the lowest byte up, and the word with the exponent and the sign.

;; The polynomial above the line for the logarithm to the base 2 of 1 + x, of degree 5. Its coefficients are about
;; 0.00282706, 0.0181828, 0.107711, 1.24702, -6.41941, 5.64106.
LogNumerator:
    .word 5
    .byte $FF, $3B, $CE, $F6, $AF, $46, $46, $B9, $F6, $3F
    .byte $EB, $FB, $61, $4D, $21, $32, $F4, $94, $F9, $3F
    .byte $93, $78, $44, $D9, $03, $89, $97, $DC, $FB, $3F
    .byte $05, $1D, $CA, $57, $46, $39, $9E, $9F, $FF, $3F
    .byte $9A, $DC, $EC, $46, $3A, $C5, $6B, $CD, $01, $C0
    .byte $E0, $FC, $E6, $BA, $E7, $97, $83, $B4, $01, $40

;; The polynomial below the line for the logarithm to the base 2 of 1 + x, of degree 2. Its coefficients are about 1,
;; -2.87648, 1.95504.
LogDenominator:
    .word 2
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F
    .byte $1D, $5E, $0A, $CE, $C3, $35, $18, $B8, $00, $C0
    .byte $96, $1A, $F4, $DD, $0E, $DF, $3E, $FA, $FF, $3F

;; The polynomial above the line for 2^x - 1, of degree 3. Its coefficients are about -1.5231e-05, 0.0266554, 18.9784,
;; 1372.2.
ExpNumerator:
    .word 3
    .byte $79, $9B, $20, $1B, $C8, $90, $88, $FF, $EE, $BF
    .byte $2F, $27, $13, $B8, $EF, $84, $5C, $DA, $F9, $3F
    .byte $45, $FD, $0F, $F8, $EA, $BA, $D3, $97, $03, $40
    .byte $0C, $FF, $BE, $95, $A1, $71, $86, $AB, $09, $40

;; The polynomial below the line for 2^x - 1, of degree 2. Its coefficients are about 1, 213.283, 3959.34.
ExpDenominator:
    .word 2
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F
    .byte $B4, $5A, $4B, $98, $02, $70, $48, $D5, $06, $40
    .byte $80, $07, $B7, $96, $2E, $61, $75, $F7, $0A, $40

;; 1.
NumberOne:
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F

;; -1.
MinusOne:
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $BF

;; 2.
NumberTwo:
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $00, $40

;; 3.
NumberThree:
    .byte $00, $00, $00, $00, $00, $00, $00, $C0, $00, $40

;; 32,767.
GreatestScale:
    .byte $00, $00, $00, $00, $00, $00, $FE, $FF, $0D, $40

;; The square root of 2.
Root2:
    .byte $84, $64, $DE, $F9, $33, $F3, $04, $B5, $FF, $3F

;; 1/2.
NumberHalf:
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FE, $3F

;; The square root of 1/2.
RootHalf:
    .byte $84, $64, $DE, $F9, $33, $F3, $04, $B5, $FE, $3F

;; 1/4.
NumberQuarter:
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FD, $3F

;; 3/4.
NumberThreeQuarters:
    .byte $00, $00, $00, $00, $00, $00, $00, $C0, $FE, $3F

;; 7/8.
SevenEighths:
    .byte $00, $00, $00, $00, $00, $00, $00, $E0, $FE, $3F

;; Pi/2.
HalfPi:
    .byte $35, $C2, $68, $21, $A2, $DA, $0F, $C9, $FF, $3F

;; Pi/4.
QuarterPi:
    .byte $35, $C2, $68, $21, $A2, $DA, $0F, $C9, $FE, $3F

;; The base of natural logarithms, 2.71828....
NumberE:
    .byte $9B, $4A, $BB, $A2, $58, $54, $F8, $AD, $00, $40

;; The natural logarithm of 2, 0.693147....
Ln2:
    .byte $AC, $79, $CF, $D1, $F7, $17, $72, $B1, $FE, $3F

;; 0.
NumberZero:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; -0.
MinusZero:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $80

;; Infinity.
NumberInfinity:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $FF, $7F

;; Minus infinity.
MinusInfinity:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $FF, $FF

;; 32,767 as an integer, and a word that nothing reads.
GreatestPower:
    .word $7FFF, $FFFF

;; The polynomial below the line for the sine, of degree 3. Its coefficients are about 1, 273.693, 35349.5,
;; 2.05344e+06.
SineDenominator:
    .word 3
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F
    .byte $30, $5A, $A8, $A6, $44, $B8, $D8, $88, $07, $40
    .byte $20, $23, $79, $09, $49, $8A, $15, $8A, $0E, $40
    .byte $2B, $F2, $63, $FE, $26, $FE, $A9, $FA, $13, $40

;; The polynomial above the line for the sine, of degree 3. Its coefficients are about -0.759041, 158.465, -11220.4,
;; 342240.
SineNumerator:
    .word 3
    .byte $F5, $CB, $F5, $43, $AE, $86, $50, $C2, $FE, $BF
    .byte $A2, $6B, $E7, $BE, $66, $EC, $76, $9E, $06, $40
    .byte $01, $AA, $C4, $C4, $D6, $A1, $51, $AF, $0C, $C0
    .byte $CE, $F6, $97, $A9, $C4, $FE, $1B, $A7, $11, $40

;; The polynomial below the line for the cosine, of degree 3. Its coefficients are about 1, 333.699, 51111.9,
;; 3.44771e+06.
CosineDenominator:
    .word 3
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F
    .byte $85, $96, $DF, $FB, $95, $6A, $D9, $A6, $07, $40
    .byte $6B, $15, $5D, $E8, $65, $EA, $A7, $C7, $0E, $40
    .byte $B2, $52, $17, $7B, $1C, $87, $6E, $D2, $14, $40

;; The polynomial above the line for the cosine, of degree 3. Its coefficients are about -0.104244, 28.4241, -2658.83,
;; 143655.
CosineNumerator:
    .word 3
    .byte $58, $D7, $F6, $A6, $D7, $18, $7E, $D5, $FB, $BF
    .byte $72, $D0, $B3, $32, $7E, $93, $64, $E3, $03, $40
    .byte $45, $C0, $6B, $58, $56, $40, $2D, $A6, $0A, $C0
    .byte $7A, $8C, $0F, $52, $68, $AF, $49, $8C, $10, $40

;; The polynomial below the line for the tangent, of degree 3. Its coefficients are about -1, 90.5371, -1679.99,
;; 3609.04.
TangentDenominator:
    .word 3
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $BF
    .byte $55, $09, $C0, $83, $24, $03, $13, $B5, $05, $40
    .byte $CF, $E0, $62, $57, $42, $B2, $FF, $D1, $09, $C0
    .byte $AB, $66, $76, $93, $09, $93, $90, $E1, $0A, $40

;; The polynomial above the line for the tangent, of degree 3. Its coefficients are about -3.31523e-07, 0.333232,
;; -29.2254, 481.205.
TangentNumerator:
    .word 3
    .byte $38, $28, $9B, $D7, $63, $33, $FC, $B1, $E9, $BF
    .byte $D1, $4C, $C7, $3E, $D8, $71, $9D, $AA, $FD, $3F
    .byte $BB, $7D, $65, $B9, $24, $8E, $CD, $E9, $03, $C0
    .byte $36, $18, $4B, $9D, $70, $36, $9A, $F0, $07, $40

;; The polynomial below the line for the arctangent, of degree 4. Its coefficients are about 1.19394, 17.9342,
;; 71.1092, 102.822, 49.0055.
ArcDenominator:
    .word 4
    .byte $AD, $5D, $FA, $2A, $AE, $1E, $D3, $98, $FF, $3F
    .byte $D9, $EF, $CD, $B3, $D8, $4C, $79, $8F, $03, $40
    .byte $68, $B3, $B8, $70, $85, $ED, $37, $8E, $05, $40
    .byte $B8, $F3, $59, $AC, $A1, $BE, $A4, $CD, $05, $40
    .byte $56, $C6, $F0, $4C, $55, $9C, $05, $C4, $04, $40

;; The polynomial above the line for the arctangent, of degree 4. Its coefficients are about 1, 10.1395, 24.4728,
;; 16.3352, 0.
ArcNumerator:
    .word 4
    .byte $00, $00, $00, $00, $00, $00, $00, $80, $FF, $3F
    .byte $30, $0E, $92, $1F, $13, $6C, $3B, $A2, $02, $40
    .byte $6F, $48, $3A, $FA, $3D, $59, $C8, $C3, $03, $40
    .byte $45, $D9, $F5, $DD, $38, $68, $AE, $82, $03, $40
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The tangent of 30 degrees, 0.577350....
Tangent30:
    .byte $6A, $E2, $98, $81, $2C, $3A, $CD, $93, $FE, $3F

;; The tangent of 30 degrees less pi/6, 0.0537515....
ArcCorrection:
    .byte $62, $64, $DB, $5F, $B1, $86, $2A, $DC, $FA, $3F

;; The tangent of 15 degrees, 0.267949....
Tangent15:
    .byte $8A, $B1, $6A, $F6, $F4, $A2, $30, $89, $FD, $3F

;; 16,807.
RandomMultiplier:
    .byte $00, $00, $00, $00, $00, $00, $4E, $83, $0D, $40

;; 2^31 - 1.
RandomModulus:
    .byte $00, $00, $00, $00, $FE, $FF, $FF, $FF, $1D, $40

;; The places of the operands: offsets in the direct page, and the addresses of the polynomials and the constants. The
;; last entry has no use.
OperandPlaces:
    .word ArgumentX, ArgumentY, ArgumentRate, IntegerPower
    .word PolynomialPlace, ScalePower, Term1, Term2
    .word Term3, Term4, LogNumerator, LogDenominator
    .word ExpNumerator, ExpDenominator, NumberOne, MinusOne
    .word NumberTwo, NumberThree, GreatestScale, Root2
    .word NumberHalf, RootHalf, NumberQuarter, NumberThreeQuarters
    .word SevenEighths, HalfPi, QuarterPi, NumberE
    .word Ln2, NumberZero, MinusZero, NumberInfinity
    .word MinusInfinity, SineDenominator, SineNumerator, CosineDenominator
    .word CosineNumerator, TangentDenominator, TangentNumerator, ArcDenominator
    .word ArcNumerator, Tangent30, ArcCorrection, Tangent15
    .word RandomMultiplier, RandomModulus, TestedExceptions, CallerEnvironment
    .word KeptEnvironment, PowerPart, GreatestPower
