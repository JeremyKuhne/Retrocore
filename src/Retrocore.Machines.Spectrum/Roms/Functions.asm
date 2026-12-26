; retrocore: style=strict

;; The functions that the calculator makes from its other operations.

;; The calculator's `MODULUS`: divides two numbers, for a quotient that isn't negative.
;;
;; <WholePart> uses memory 0 for a negative one, so m would be lost.
;; In: CalculatorStack = n, m
;; Out: CalculatorStack = the remainder and the quotient, a whole number
;; Also: N_MOD_M (SPECROM)
.proc Modulus
    RST $28
    .byte CalcOp::STORE+0               ; n, m; memory 0 = m
    .byte CalcOp::DELETE                ; n
    .byte CalcOp::DUPLICATE
    .byte CalcOp::RECALL+0
    .byte CalcOp::DIVIDE
    .byte CalcOp::INT                   ; n, q = int(n/m)
    .byte CalcOp::RECALL+0
    .byte CalcOp::EXCHANGE
    .byte CalcOp::STORE+0               ; n, m, q; memory 0 = q
    .byte CalcOp::MULTIPLY
    .byte CalcOp::SUBTRACT              ; n-mq
    .byte CalcOp::RECALL+0
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `INT`: the largest whole number that isn't above a number.
;; Also: INT (SPECROM)
.proc WholePart
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue Negative
    .byte CalcOp::TRUNCATE
    .byte CalcOp::END
    RET
    ;; Also: X_NEG (SPECROM)
    Negative:
    .byte CalcOp::DUPLICATE
    .byte CalcOp::TRUNCATE
    .byte CalcOp::STORE+0               ; memory 0 = the number without its fraction
    .byte CalcOp::SUBTRACT              ; its fraction
    .byte CalcOp::RECALL+0
    .byte CalcOp::EXCHANGE
    .byte CalcOp::NOT
    CalcJumpTrue Done
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; one less, if there was a fraction
    ;; Also: EXIT (SPECROM)
    Done:
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `EXP`: 2 to the power of x/ln 2. The whole part of that goes to the exponent, and a series does the
;; rest.
;; Errors: Number too big
;; Also: EXP (SPECROM)
.proc Exponential
    RST $28
    .byte CalcOp::FULL_FORM
    .byte CalcOp::NUMBER,$F1,$38,$AA,$3B,$29 ; 1.442695041 is 1/ln 2
    .byte CalcOp::MULTIPLY
    .byte CalcOp::DUPLICATE
    .byte CalcOp::INT
    .byte CalcOp::STORE+3               ; memory 3 = the whole part, n
    .byte CalcOp::SUBTRACT
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; twice the rest, less 1: from -1 to 1
    .byte CalcOp::SERIES+8
    .byte $13,$36                       ; 1.324224286e-09
    .byte $58,$65,$66                   ; 5.341098586e-08
    .byte $9D,$78,$65,$40               ; 1.850690751e-06
    .byte $A2,$60,$32,$C9               ; 5.345305908e-05
    .byte $E7,$21,$F7,$AF,$24           ; 0.001235714082
    .byte $EB,$2F,$B0,$B0,$14           ; 0.021446556
    .byte $EE,$7E,$BB,$94,$58           ; 0.2487624339
    .byte $F1,$3A,$7E,$F8,$CF           ; 1.456999875
    .byte CalcOp::RECALL+3
    .byte CalcOp::END
    CALL GetDigitsOfPower::PopByte      ; n
    JR NZ,Negative
    JR C,NumberTooBig
    ADD A,[HL]                          ; adds n to the exponent
    JR NC,StoreExponent
    NumberTooBig:
    RST $08
    .byte ErrorCode::NUMBER_TOO_BIG
    ;; Also: N_NEGTV (SPECROM)
    Negative:
    JR C,Zero
    SUB [HL]
    JR NC,Zero
    NEG
    ;; Also: RESULT_OK (SPECROM)
    StoreExponent:
    LD [HL],A
    RET
    ;; Also: RSLT_ZERO (SPECROM)
    Zero:
    RST $28
    .byte CalcOp::DELETE
    .byte CalcOp::ZERO
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `LN`: a number is m times 2 to the power of n. The logarithm is that of m, by a series, and n ln 2.
;; Errors: Invalid argument
;; Also: LN (SPECROM)
.proc Logarithm
    RST $28
    .byte CalcOp::FULL_FORM
    .byte CalcOp::DUPLICATE
    .byte CalcOp::GREATER_ZERO
    CalcJumpTrue Valid
    .byte CalcOp::END
    RST $08
    .byte ErrorCode::INVALID_ARGUMENT
    ;; Also: VALID (SPECROM)
    Valid:
    .byte CalcOp::ZERO
    .byte CalcOp::DELETE                ; HL = the number
    .byte CalcOp::END
    LD A,[HL]
    LD [HL],$80                         ; m, from 1/2 to 1
    CALL PushDigit::PushA
    RST $28
    .byte CalcOp::NUMBER,$38,$00        ; 128
    .byte CalcOp::SUBTRACT              ; m, n
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::NUMBER,$F0,$4C,$CC,$CC,$CD ; 0.8
    .byte CalcOp::SUBTRACT
    .byte CalcOp::GREATER_ZERO
    CalcJumpTrue GetSeries
    .byte CalcOp::EXCHANGE
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT
    .byte CalcOp::EXCHANGE              ; n-1, m
    .byte CalcOp::END
    INC [HL]                            ; twice m, if it wasn't above 0.8
    RST $28
    ;; Also: GRE_8 (SPECROM)
    GetSeries:
    .byte CalcOp::EXCHANGE
    .byte CalcOp::NUMBER,$F0,$31,$72,$17,$F8 ; 0.6931471806 is ln 2
    .byte CalcOp::MULTIPLY              ; m, n ln 2
    .byte CalcOp::EXCHANGE
    .byte CalcOp::HALF
    .byte CalcOp::SUBTRACT
    .byte CalcOp::HALF
    .byte CalcOp::SUBTRACT              ; n ln 2, m-1
    .byte CalcOp::DUPLICATE
    .byte CalcOp::NUMBER,$32,$20        ; 2.5
    .byte CalcOp::MULTIPLY
    .byte CalcOp::HALF
    .byte CalcOp::SUBTRACT              ; n ln 2, m-1, 2.5(m-1)-0.5
    .byte CalcOp::SERIES+12
    .byte $11,$AC                       ; -3.128661774e-10
    .byte $14,$09                       ; 1.993612386e-09
    .byte $56,$DA,$A5                   ; -1.272678674e-08
    .byte $59,$30,$C5                   ; 8.231472748e-08
    .byte $5C,$90,$AA                   ; -5.389156286e-07
    .byte $9E,$70,$6F,$61               ; 3.582761792e-06
    .byte $A1,$CB,$DA,$96               ; -2.430127279e-05
    .byte $A4,$31,$9F,$B4               ; 0.0001693952945
    .byte $E7,$A0,$FE,$5C,$FC           ; -0.00122828374
    .byte $EA,$1B,$43,$CA,$36           ; 0.009476611587
    .byte $ED,$A7,$9C,$7E,$5E           ; -0.08184145665
    .byte $F0,$6E,$23,$80,$93           ; 0.9302292212
    .byte CalcOp::MULTIPLY              ; times m-1
    .byte CalcOp::ADD
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `GET_ARGUMENT`: brings an angle to a range from -1 to 1, whose sine is that of 90 degrees times it.
;; Out: CalculatorCells = in 0, 1 if the angle was in the left half circle, or 0
;; Also: GET_ARGT (SPECROM)
.proc GetArgument
    RST $28
    .byte CalcOp::FULL_FORM
    .byte CalcOp::NUMBER,$EE,$22,$F9,$83,$6E ; 0.1591549431 is 1/(2 pi)
    .byte CalcOp::MULTIPLY
    .byte CalcOp::DUPLICATE
    .byte CalcOp::HALF
    .byte CalcOp::ADD
    .byte CalcOp::INT
    .byte CalcOp::SUBTRACT              ; the circles, from -1/2 to 1/2
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD                   ; v: the right angles, from -2 to 2
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ABS
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; v, |v|-1
    .byte CalcOp::DUPLICATE
    .byte CalcOp::GREATER_ZERO
    .byte CalcOp::STORE+0
    CalcJumpTrue LeftHalf               ; it is in the left half
    .byte CalcOp::DELETE                ; v
    .byte CalcOp::END
    RET
    ;; Also: ZPLUS (SPECROM)
    LeftHalf:
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; v, |v|-2
    .byte CalcOp::EXCHANGE
    .byte CalcOp::LESS_ZERO
    CalcJumpTrue Done
    .byte CalcOp::NEGATE
    ;; Also: YNEG (SPECROM)
    Done:
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `COS`.
;; Also: COS (SPECROM)
.proc Cosine
    RST $28
    .byte CalcOp::GET_ARGUMENT
    .byte CalcOp::ABS
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; |v|-1
    .byte CalcOp::RECALL+0
    CalcJumpTrue Sine::FromArgument     ; it was in the left half
    .byte CalcOp::NEGATE
    CalcJump Sine::FromArgument
.endproc

;; The calculator's `SIN`: a series times v.
;; Also: SIN (SPECROM)
.proc Sine
    RST $28
    .byte CalcOp::GET_ARGUMENT
    ;; Also: C_ENT (SPECROM)
    FromArgument:
    .byte CalcOp::DUPLICATE
    .byte CalcOp::DUPLICATE             ; v, v, v
    .byte CalcOp::MULTIPLY
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; v, 2 v^2-1
    .byte CalcOp::SERIES+6
    .byte $14,$E6                       ; -3.346940503e-09
    .byte $5C,$1F,$0B                   ; 5.924812285e-07
    .byte $A3,$8F,$38,$EE               ; -6.829375343e-05
    .byte $E9,$15,$63,$BB,$23           ; 0.004559008003
    .byte $EE,$92,$0D,$CD,$ED           ; -0.1426307846
    .byte $F1,$23,$5D,$1B,$EA           ; 1.276278962
    .byte CalcOp::MULTIPLY
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `TAN`: SIN/COS.
;; Errors: Number too big
;; Also: TAN (SPECROM)
.proc Tangent
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::SIN
    .byte CalcOp::EXCHANGE
    .byte CalcOp::COS
    .byte CalcOp::DIVIDE
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `ATN`: a series times x, or of -1/x if x is 1 or more, or -1 or less.
;; Also: ATN (SPECROM)
.proc ArcTangent
    CALL MakeFull
    LD A,[HL]
    CP EXPONENT_OF_1
    JR C,Small
    RST $28
    .byte CalcOp::ONE
    .byte CalcOp::NEGATE
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; -1/x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::LESS_ZERO
    .byte CalcOp::HALF_PI
    .byte CalcOp::EXCHANGE              ; -1/x, pi/2, whether -1/x is negative
    CalcJumpTrue GetSeries
    .byte CalcOp::NEGATE
    CalcJump GetSeries
    ;; Also: SMALL (SPECROM)
    Small:
    RST $28
    .byte CalcOp::ZERO                  ; x, 0
    ;; Also: CASES (SPECROM)
    GetSeries:
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::MULTIPLY
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT              ; the 0 or pi/2, y, 2 y^2-1
    .byte CalcOp::SERIES+12
    .byte $10,$B2                       ; -1.618900569e-10
    .byte $13,$0E                       ; 1.033185981e-09
    .byte $55,$E4,$8D                   ; -6.651703188e-09
    .byte $58,$39,$BC                   ; 4.324465408e-08
    .byte $5B,$98,$FD                   ; -2.8496288e-07
    .byte $9E,$00,$36,$75               ; 1.910518449e-06
    .byte $A0,$DB,$E8,$B4               ; -1.310759762e-05
    .byte $63,$42,$C4                   ; 9.287148714e-05
    .byte $E6,$B5,$09,$36,$BE           ; -0.0006905975019
    .byte $E9,$36,$73,$1B,$5D           ; 0.005567921029
    .byte $EC,$D8,$DE,$63,$BE           ; -0.05294646227
    .byte $F0,$61,$A1,$B3,$0C           ; 0.8813735871
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ADD
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `ASN`: twice ATN (x/(1+SQR (1-x*x))).
;; Errors: Invalid argument
;; Also: ASN (SPECROM)
.proc ArcSine
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ONE
    .byte CalcOp::SUBTRACT
    .byte CalcOp::NEGATE
    .byte CalcOp::SQR
    .byte CalcOp::ONE
    .byte CalcOp::ADD
    .byte CalcOp::DIVIDE
    .byte CalcOp::ATN
    .byte CalcOp::DUPLICATE
    .byte CalcOp::ADD
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `ACS`: pi/2-ASN x.
;; Errors: Invalid argument
;; Also: ACS (SPECROM)
.proc ArcCosine
    RST $28
    .byte CalcOp::ASN
    .byte CalcOp::HALF_PI
    .byte CalcOp::SUBTRACT
    .byte CalcOp::NEGATE
    .byte CalcOp::END
    RET
.endproc

;; The calculator's `SQR`: x to the power of 1/2.
;; Errors: Invalid argument
;; Also: SQR (SPECROM)
.proc SquareRoot
    RST $28
    .byte CalcOp::DUPLICATE
    .byte CalcOp::NOT
    CalcJumpTrue Power::Done
    .byte CalcOp::HALF
    .byte CalcOp::END
.endproc

;; The calculator's `POWER`: x to the power of y is EXP (y*LN x).
;; Errors: Invalid argument, Number too big
;; Also: TO_POWER (SPECROM)
.proc Power
    RST $28
    .byte CalcOp::EXCHANGE              ; y, x
    .byte CalcOp::DUPLICATE
    .byte CalcOp::NOT
    CalcJumpTrue ZeroBase
    .byte CalcOp::LN
    .byte CalcOp::MULTIPLY
    .byte CalcOp::END
    JP Exponential
    ;; Also: XISO (SPECROM)
    ZeroBase:
    .byte CalcOp::DELETE
    .byte CalcOp::DUPLICATE             ; y, y
    .byte CalcOp::NOT
    CalcJumpTrue IsOne                  ; 0 to the power of 0 is 1
    .byte CalcOp::ZERO
    .byte CalcOp::EXCHANGE
    .byte CalcOp::GREATER_ZERO
    CalcJumpTrue Done                   ; 0
    .byte CalcOp::ONE
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; 1/0: Number too big
    ;; Also: ONE (SPECROM)
    IsOne:
    .byte CalcOp::DELETE
    .byte CalcOp::ONE
    ;; Also: LAST (SPECROM)
    Done:
    .byte CalcOp::END
    RET
.endproc

;; The bytes from here to the font aren't used.
Unused:
    .res $3D00 - *, $FF
