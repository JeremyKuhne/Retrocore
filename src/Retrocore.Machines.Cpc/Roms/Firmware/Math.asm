; retrocore: style=strict

;; The arithmetic that BASIC uses, with real numbers of five bytes and, on the 464, with integers.
;;
;; A real number is a mantissa of 32 bits, low byte first, and an exponent byte. The mantissa is from 0.5 up to 1, so
;; its highest bit is always 1, and that bit's place holds the sign instead: 1 for a negative number. The exponent is
;; that of 2, plus <REAL_BIAS>. If it is 0 then the number is 0, whatever its mantissa is. A calculation keeps eight
;; more bits below the mantissa, and rounds with them at the end.
;;
;; The routines get the addresses of real numbers, in HL and DE, and put the result where HL points to.

.scope Math continued

.if MODEL != 464

;; Gives the number pi.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: A, BC, HL, IX, IY
.proc SetPi
    LD DE,Pi
    JR Copy
.endproc

;; The number pi.
Pi:
    .byte $A2, $DA, $0F, $49, $82       ; 3.141592653

;; Gives the number 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: A, BC, HL, IX, IY
.proc SetOne
    LD DE,One
    JR Copy
.endproc

;; The number 1.
One:
    .byte $00, $00, $00, $00, $81       ; 1

;; Copies a number to <Factor>.
;; In: HL = the number
;; Out: HL = <Factor>; DE = the number
;; Keeps: A, BC, IX, IY
.proc CopyToFactor
    EX DE,HL
    ; Falls into CopyDeToFactor.
.endproc

;; Copies a number to <Factor>.
;; In: DE = the number
;; Out: HL = <Factor>
;; Keeps: A, BC, DE, IX, IY
.proc CopyDeToFactor
    LD HL,Factor
    JR Copy
.endproc

;; Copies a number to <SavedNumber>.
;; In: HL = the number
;; Out: HL = <SavedNumber>; DE = the number
;; Keeps: A, BC, IX, IY
.proc SaveNumber
    LD DE,SavedNumber
    ; Falls into CopyFromHl.
.endproc

;; Copies a number the other way round than <Copy>.
;; In: HL = the number; DE = the copy's address
;; Out: HL = the copy; DE = the number
;; Keeps: A, BC, IX, IY
.proc CopyFromHl
    EX DE,HL
    ; Falls into Copy.
.endproc

.endif

.if MODEL = 464

;; Copies a real number.
;; In: DE = the number; HL = the copy's address
;; Out: carry = set; A = the exponent byte
;; Keeps: BC, DE, HL, IX, IY
.proc Copy
    PUSH HL
    PUSH DE
    PUSH BC
    EX DE,HL
    LD BC,.sizeof(Real)
    LDIR
    EX DE,HL
    DEC HL                              ; the copy's exponent
    LD A,[HL]
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

.else

;; Copies a real number.
;; In: DE = the number; HL = the copy's address
;; Out: carry = set
;; Keeps: A, BC, DE, HL, IX, IY
.proc Copy
    PUSH HL
    PUSH DE
    PUSH BC
    EX DE,HL
    LD BC,.sizeof(Real)
    LDIR
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

.endif

;; Makes a real number of an integer.
;; In: HL = the integer without a sign; A = the sign in bit 7; DE = the result's address
;; Out: HL = the result
;; Keeps: BC, IX, IY
.proc FromInteger
    PUSH DE
    PUSH BC
    OR $7F                              ; B = the sign, and ones to keep the other bits with
    LD B,A
    XOR A
    LD [DE],A
    INC DE
    LD [DE],A
    INC DE
    LD C,REAL_BIAS+16
.if MODEL = 464
    LD A,H
    OR A
    JR NZ,TestHighest
    LD C,A                              ; the exponent of 0
    LD H,L
    LD L,A
    OR H
    JR Z,Store
    LD C,REAL_BIAS+8                    ; the high byte is 0: start with the low one
    TestHighest:
    JP M,SetSign
    Shift:
    ADD HL,HL
    DEC C
    OR H
    JP P,Shift
    LD A,H
    SetSign:
.else
    OR H
    JR NZ,TestHighest
    LD C,A                              ; the exponent of 0
    OR L
    JR Z,Store
    LD L,H
    LD C,REAL_BIAS+8                    ; the high byte is 0: start with the low one
    JR TestHighest
    Shift:
    DEC C
    SLA L
    ADC A,A
    TestHighest:
    JP P,Shift
.endif
    AND B                               ; the sign takes the place of the highest bit
    Store:
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],A
    INC HL
    LD [HL],C
    POP BC
    POP HL
    RET
.endproc

;; Makes a real number of an integer of four bytes, in its place.
;; In: HL = the integer without a sign, low byte first; A = the sign in bit 7
;; Out: carry = set
;; Keeps: BC, DE, HL, IY
.proc FromLong
    PUSH BC
    LD BC,(REAL_BIAS+32)<<8
    CALL FromMantissaKeepingDe
    POP BC
    RET
.endproc

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
;; In: HL = the higher four bytes of the integer without a sign; C = its lowest byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL, IY
.proc FromFiveBytes
    LD B,REAL_BIAS+40
    ; Falls into FromMantissaKeepingDe.
.endproc

;; <FromMantissa>, which keeps DE.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: DE, HL (but not always on a 464 when the result is too large), IY
.proc FromMantissaKeepingDe
    PUSH DE
    CALL FromMantissa
    POP DE
    RET
.endproc

;; Makes an integer of a real number, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it is less than 65536; then HL = the integer without a sign, and A = the sign in bit 7
;; Keeps: BC, DE, IY
.proc ToInteger
    PUSH HL
    POP IX
    XOR A
    SUB [IX+Real::EXPONENT]
    JR Z,Zero                           ; the number is 0
    ADD A,REAL_BIAS+16
    RET NC                              ; it is 65536 or more
    PUSH DE
    PUSH BC
    ADD A,$10                           ; how many places it goes to the right, to end in the low 16 bits
    CALL LoadShifted
    SLA C                               ; carry = the first bit of the fraction
    ADC HL,DE                           ; DE = 0, so this only rounds
    JR Z,IsZero
    LD A,[IX+Real::SIGN]
    OR A
    Done:
    CCF
    POP BC
    POP DE
    RET
    IsZero:
    SBC A,A                             ; carry = set if the rounding gave 65536
    JR Done
    Zero:
    LD L,A
    LD H,A
    SCF
    RET
.endproc

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
.proc Round
    CALL Truncate
    RET NC
    RET P                               ; the fraction is less than a half
    ; Falls into AddOne.
.endproc

;; Adds 1 to an integer.
;; In: HL = the integer; C = how many bytes it needs
;; Out: carry = set; C = how many bytes it needs now
;; Keeps: B, DE, HL, IX, IY
.proc AddOne
    PUSH HL
    LD A,C
    NextByte:
    INC [HL]
    JR NZ,Done
    INC HL
    DEC A
    JR NZ,NextByte
    INC [HL]
    INC C
    Done:
    POP HL
    SCF
    RET
.endproc

.if MODEL = 464

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: DE, HL, IY
.proc Truncate
    PUSH HL
    PUSH DE
    PUSH HL
    POP IX
    CALL TruncateAtIx
    POP DE
    POP HL
    RET
.endproc

.else

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: DE, HL, IY
.proc Truncate
    PUSH HL
    PUSH DE
    PUSH HL
    POP IX
    XOR A
    SUB [IX+Real::EXPONENT]
    JR NZ,NotZero
    LD B,4
    ClearByte:
    LD [HL],A
    INC HL
    DJNZ ClearByte
    LD C,1
    JR Fits
    NotZero:
    ADD A,REAL_BIAS+32
    JR NC,Done                          ; it needs more than 32 bits
    PUSH HL
    CALL LoadShifted
    XOR A
    CP B                                ; carry = set if there may be ones below C
    ADC A,A
    OR C                                ; A = the fraction: its first bit in bit 7, and not 0 if there is any
    LD C,L
    LD B,H
    POP HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD E,A
    LD A,[HL]
    LD [HL],D
    AND $80
    LD B,A

    ; Count the bytes, from the highest one that isn't 0.
    LD C,4
    XOR A
    CountBytes:
    OR [HL]
    JR NZ,TestFraction
    DEC HL
    DEC C
    JR NZ,CountBytes
    INC C
    TestFraction:
    LD A,E
    OR A
    Fits:
    SCF
    Done:
    POP DE
    POP HL
    RET
.endproc

.endif

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is negative.
;; In: HL = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7
;; Keeps: DE, HL, IY
.proc Floor
    CALL Truncate
    RET NC
    RET Z
    BIT 7,B
    RET Z
    JR AddOne
.endproc

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
;; In: HL = the number
;; Out: HL = the address of the integer's highest byte; C = how many bytes it needs; B = the sign in bit 7; E = the
;;   exponent of 10 that the integer is to be multiplied with
.proc ToDecimal
    CALL GetSign
    LD B,A
    JR Z,Zero
    CALL M,NegateAtIx
    PUSH HL
    LD A,[IX+Real::EXPONENT]
    SUB REAL_BIAS
    LD E,A
    SBC A,A
    LD D,A

    ; HL is the exponent times 77, and 77/256 is about the logarithm of 2 to the base 10. So H is about the number's
    ; exponent of 10.
    LD L,E
    LD H,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    LD A,H
    SUB 9                               ; nine digits before the decimal point
.if MODEL = 464
    LD E,A
    POP HL
    PUSH BC                             ; the sign
    PUSH DE                             ; the exponent is E; it changes below
    CALL NZ,DivideByPowerOfTen
    TestSmall:
    LD IY,LeastForPrinting
    CALL CompareAtIx
    JR Z,ToWhole
    JR NC,TestLarge
    CALL MultiplyByTen
.else
    LD C,A
    POP HL
    PUSH BC
    CALL NZ,DivideByPowerOfTen
    TestSmall:
    LD DE,LeastForPrinting
    CALL CompareAtIx
    JR NC,TestLarge
    LD DE,PowersOfTen
    CALL Multiply
.endif
    POP DE
    DEC E
    PUSH DE
    JR TestSmall
    TestLarge:
.if MODEL = 464
    LD IY,MostForPrinting
    CALL CompareAtIx
    JR C,ToWhole
    CALL DivideByTen
.else
    LD DE,MostForPrinting
    CALL CompareAtIx
    JR C,ToWhole
    LD DE,PowersOfTen
    CALL Divide
.endif
    POP DE
    INC E
    PUSH DE
    JR TestLarge
    ToWhole:
    CALL Round
    LD A,C                              ; the number of bytes
.if MODEL = 464
    POP DE                              ; E = the exponent
    POP BC                              ; B = the sign
    LD C,A
.else
    POP DE                              ; D = the sign; E = the exponent
    LD B,D
.endif
    DEC A
    ADD A,L
    LD L,A
    RET NC
    INC H
    RET
    Zero:
    LD E,A
    LD [HL],A
    LD C,1
    RET
.endproc

;; Numbers below this are multiplied by 10 before they are printed: 3125000 less a little.
LeastForPrinting:
    .byte $F0, $1F, $BC, $3E, $96       ; 3124999.984

;; Numbers from this on are divided by 10 before they are printed: they would be rounded to ten digits.
MostForPrinting:
    .byte $FE, $27, $6B, $6E, $9E       ; 999999999.5

;; Multiplies a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is over 13
.proc MultiplyByPowerOfTen
    CPL
    INC A
    ; Falls into DivideByPowerOfTen.
.endproc

;; Divides a real number by a power of ten.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits, but on a 464 perhaps also if it doesn't and the exponent is below -13
.proc DivideByPowerOfTen
    OR A
    SCF
    RET Z
    LD C,A                              ; C = the exponent, for its sign
    JP P,NextPart
    CPL
    INC A
    NextPart:
.if MODEL = 464
    CALL FindPowerOfTen
    JR Z,Calculate
.else
    LD DE,TenTo13
    SUB 13
    JR Z,Calculate
    JR C,FindPower
.endif

    ; More than 13: do 13 now, and then the rest.
    PUSH BC
    PUSH AF
    CALL Calculate
    POP AF
    POP BC
    JR NextPart
.if MODEL != 464
    ; DE becomes the address of 10 to the power A+13. A is negative here.
    FindPower:
    LD B,A
    ADD A,A
    ADD A,A
    ADD A,B
    ADD A,E
    LD E,A
    LD A,$FF
    ADC A,D
    LD D,A
.endif

    Calculate:
    LD A,C
    OR A
    JP P,Divide
    JP Multiply
.endproc

.if MODEL = 464

;; Finds a power of ten.
;; In: A = the exponent, 1 or more
;; Out: DE = the power's address, 10 to the power 13 if the exponent is more than that; A = the exponent that is left;
;;   zero = set if none is
;; Keeps: BC, HL, IX, IY
.proc FindPowerOfTen
    LD DE,TenTo13
    SUB 13
    RET NC
    ADD A,13-1
    LD E,A
    ADD A,A
    ADD A,A
    ADD A,E
    ADD A,<PowersOfTen
    LD E,A
    ADC A,>PowersOfTen
    SUB E
    LD D,A
    XOR A
    RET
.endproc

.endif

;; The powers of ten, from the first one on.
PowersOfTen:
    .byte $00, $00, $00, $20, $84       ; 10
    .byte $00, $00, $00, $48, $87       ; 100
    .byte $00, $00, $00, $7A, $8A       ; 1000
    .byte $00, $00, $40, $1C, $8E       ; 10000
    .byte $00, $00, $50, $43, $91       ; 100000
    .byte $00, $00, $24, $74, $94       ; 1000000
    .byte $00, $80, $96, $18, $98       ; 10000000
    .byte $00, $20, $BC, $3E, $9B       ; 100000000
    .byte $00, $28, $6B, $6E, $9E       ; 1000000000
    .byte $00, $F9, $02, $15, $A2       ; 1e+10
    .byte $40, $B7, $43, $3A, $A5       ; 1e+11
    .byte $10, $A5, $D4, $68, $A8       ; 1e+12

;; The last of the powers of ten.
TenTo13:
    .byte $2A, $E7, $84, $11, $AC       ; 1e+13

;; Starts the random numbers from their first one again.
;; Keeps: A, F, BC, DE, IX, IY
.proc ResetRandom
    LD HL,FIRST_SEED>>16
    LD [SeedHigh],HL
    LD HL,FIRST_SEED&$FFFF
    LD [Seed],HL
    RET
.endproc

;; Starts the random numbers from a given number.
;; In: HL = the number; 0 is the same as <ResetRandom>
;; Keeps: C, IY
.proc SeedRandom
    EX DE,HL
    CALL ResetRandom
    EX DE,HL
    CALL GetSign
    RET Z
    LD DE,Seed
    LD B,4
    MixByte:
    LD A,[DE]
    XOR [HL]
    LD [DE],A
    INC DE
    INC HL
    DJNZ MixByte
    RET
.endproc

;; Gives the next random number, from 0 up to 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
.proc Random
    PUSH HL

    ; The low half of the seed becomes that of the seed times <RANDOM_FACTOR> plus <RANDOM_FACTOR>. The high half
    ; gets the seed's high half times $6C07 where a multiplication would take the low half times $6C07.
    LD HL,[SeedHigh]
    LD BC,RANDOM_FACTOR>>16
    CALL MultiplyWords
    PUSH HL
    LD HL,[Seed]
    LD BC,RANDOM_FACTOR&$FFFF
    CALL MultiplyWords
    PUSH DE
    PUSH HL
    LD HL,[SeedHigh]
    CALL MultiplyWords
    EX [SP],HL
    ADD HL,BC                           ; BC is still the factor's low half
    LD [Seed],HL
    POP HL
    LD BC,RANDOM_FACTOR>>16
    ADC HL,BC                           ; with the carry from the low half
    POP BC
    ADD HL,BC
    POP BC
    ADD HL,BC                           ; the first of the three products
    LD [SeedHigh],HL
    POP HL
    ; Falls into LastRandom.
.endproc

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Gives the last random number again.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: HL, IY
.proc LastRandom
    PUSH HL
    POP IX
    LD HL,[Seed]
    LD DE,[SeedHigh]
    LD BC,0                             ; the sign, and no bits below the mantissa
    LD [IX+Real::EXPONENT],REAL_BIAS
    JP NormalizeAndStore
.endproc

;; Multiplies two numbers of 16 bits.
;; In: HL = one; BC = the other
;; Out: DE, HL = the product, with the high half in DE; A = 0
;; Keeps: BC, IX, IY
.proc MultiplyWords
    EX DE,HL
    LD HL,0
    LD A,17
    NextBit:
    DEC A
    RET Z
    ADD HL,HL
    RL E
    RL D
    JR NC,NextBit
    ADD HL,BC
    JR NC,NextBit
    INC DE
    JR NextBit
.endproc

;; Gives the logarithm to the base 10.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
.proc Log10
    LD DE,Log10Of2
    JR Log::Start
.endproc

;; Gives the natural logarithm.
;; In: HL = the number
;; Out: carry = set; clear if the number isn't more than 0
;; Keeps: HL
.proc Log
    LD DE,LogOf2

    ; The number x becomes m * 2^n, with m from the square root of 0.5 up to the square root of 2. With y = (m - 1)
    ; / (m + 1) the logarithm of m to the base 2 is a series in the odd powers of y. To it comes n, and the sum is
    ; multiplied by the logarithm of 2 to the other base.
    Start:
    CALL GetSign
    DEC A                               ; 1 gives 0, and the others more
    CP 1
    RET NC
    PUSH DE
    CALL GetExponent
    PUSH AF
    LD [IX+Real::EXPONENT],REAL_BIAS    ; m is from 0.5 up to 1
    LD DE,RootOfHalf
    CALL Compare
    JR NC,HasMantissa
    INC [IX+Real::EXPONENT]             ; twice as much, and n is one less
    POP AF
    DEC A
    PUSH AF
    HasMantissa:
    CALL CopyToFactor
    PUSH DE
    LD DE,One
.if MODEL = 464
    CALL Add                            ; m + 1
    EX DE,HL
    POP HL
    PUSH DE
    LD DE,One
.else
    PUSH DE
    CALL Add                            ; m + 1
    POP DE
    EX [SP],HL
.endif
    CALL Subtract                       ; m - 1
    POP DE
    CALL Divide
    CALL SumOddSeries
    .byte 4                             ; the odd powers from the seventh one down
    .byte $4C, $4B, $57, $5E, $7F       ; 0.4342597513
    .byte $0D, $08, $9B, $13, $80       ; 0.5765843422
    .byte $23, $93, $38, $76, $80       ; 0.9618007622
    .byte $20, $3B, $AA, $38, $82       ; 2.885390073
    PUSH DE                             ; y
    CALL Multiply
    POP DE
    EX [SP],HL                          ; H = n; the sum's address goes to the stack
    LD A,H
    OR A
    JP P,AddExponent
    CPL
    INC A
    AddExponent:
    LD L,A
    LD A,H
    LD H,0                              ; HL = n without its sign
    CALL FromInteger
    EX DE,HL
    POP HL
    CALL Add
    POP DE
    JP Multiply
.endproc

;; The square root of 0.5.
RootOfHalf:
    .byte $34, $F3, $04, $35, $80       ; 0.7071067812

;; The natural logarithm of 2.
LogOf2:
    .byte $F8, $17, $72, $31, $80       ; 0.6931471806

;; The logarithm of 2 to the base 10.
Log10Of2:
    .byte $85, $9A, $20, $1A, $7F       ; 0.3010299957

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Gives e to the power of a number.
;; In: HL = the number
;; Out: carry = set; clear if the result is too large, and then it is the largest number
;; Keeps: HL
.proc Exp
    ; The number becomes (n + f) * log(2), with n an integer and f from -0.5 to 0.5. With p and q as the sums of two
    ; series in f^2, the result is 2^(n+1) * (0.5 + f*q / (p - f*q)).
    LD B,<-31                           ; it is almost 0, and the result is 1
    CALL TestSize
    JP NC,SetOne
    LD DE,LargestForExp
    CALL Compare
    JP P,StoreLargestPositive
    LD DE,LeastForExp
    CALL Compare
    JP M,StoreZero                      ; the result is almost 0
    LD DE,LogOfEToBase2
    CALL Reduce
    LD A,E
    JP P,HasExponent
    NEG
    HasExponent:
    PUSH AF                             ; n
    CALL Square                         ; f^2, and f to <Argument>
    CALL SaveNumber                     ; f^2 to <SavedNumber>
    PUSH DE
    CALL SumSeries
    .byte 3                             ; this series is p
    .byte $F4, $32, $EB, $0F, $73       ; 6.862580597e-05
    .byte $08, $B8, $D5, $52, $7B       ; 0.02573667472

    ;; The number 0.5, which is also the last number of the series before it.
    Half:
    .byte $00, $00, $00, $00, $80       ; 0.5
    EX [SP],HL                          ; HL = f^2 again; p's address goes to the stack
    CALL SumSeries
    .byte 2                             ; this series is q
    .byte $09, $60, $DE, $01, $78       ; 0.00198163838
    .byte $F8, $17, $72, $31, $7E       ; 0.1732867952
    CALL Multiply                       ; f*q
    POP DE
    PUSH HL
    EX DE,HL
    CALL Subtract                       ; p - f*q
    EX DE,HL
    POP HL
    CALL Divide
    LD DE,Half
    CALL Add
.if MODEL = 464
    INC [IX+Real::EXPONENT]             ; n + 1
    POP AF
    JP ScaleAtIx
.else
    POP AF
    SCF                                 ; n, and one more for the 2^1
    ADC A,[IX+Real::EXPONENT]
    LD [IX+Real::EXPONENT],A
    SCF
    RET
.endif
.endproc

;; The logarithm of e to the base 2: 1 divided by the natural logarithm of 2.
LogOfEToBase2:
    .byte $29, $3B, $AA, $38, $81       ; 1.442695041

;; The natural logarithm of the largest number, 2^127.
LargestForExp:
    .byte $C7, $33, $0F, $30, $87       ; 88.0296919

;; The natural logarithm of 2^-128.
LeastForExp:
    .byte $F8, $17, $72, $B1, $87       ; -88.72283912

;; Gives the square root of a number, as its power of 0.5.
;; In: HL = the number
;; Out: carry = set; clear if the number is negative
;; Keeps: HL
.proc SquareRoot
    LD DE,Exp::Half
    ; Falls into Power.
.endproc

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Raises a number to a power.
;; In: HL = the number; DE = the exponent
;; Out: carry = set if it could be done; otherwise zero = set if 0 was to be raised to a negative power, or a number
;;   so small that its power without the exponent's sign is 0; negative = set if the result is too large otherwise; and
;;   neither if the number is negative and the exponent isn't an integer of up to four bytes; on a 464 a negative
;;   number to the power 1 loses its sign
;; Keeps: HL (but not always on a 464 when the result is too large)
.proc Power
    EX DE,HL
    CALL GetSign
    EX DE,HL
    JP Z,SetOne                         ; anything to the power 0 is 1
    PUSH AF                             ; the sign of the exponent
    CALL GetSign
    JR Z,ZeroBase
    LD B,A                              ; B = the number's sign, 1 or -1
    CALL M,NegateAtIx
    PUSH HL
    CALL ExamineExponent
    POP HL
    JR C,ShortPower
    EX [SP],HL                          ; drop AF from the stack, with the flags kept
    POP HL
    JP M,Impossible                     ; the number is negative, and the exponent isn't a short integer
    PUSH BC                             ; B = the result's sign
    PUSH DE

    ; e to the power (exponent * log(number))
    CALL Log
    POP DE
    CALL C,Multiply
    CALL C,Exp
    SetSign:
    POP BC
    RET NC
    LD A,B
    OR A
.if MODEL = 464
    CALL M,NegateAtIx
.else
    CALL M,Negate
.endif
    SCF
    RET
    ZeroBase:
    POP AF
    SCF
    RET P                               ; 0 to a positive power is 0
    CALL StoreLargestPositive
    XOR A
    RET
    Impossible:
    XOR A
    INC A
    RET

    ; The exponent is an integer below 39: multiply. Its bits come out of A from the highest one on, with a 1 after
    ; the last.
    ShortPower:
    LD C,A
    POP AF
    PUSH BC
    PUSH AF
    LD A,C
    SCF
    FindFirstBit:
    ADC A,A
    JR NC,FindFirstBit
    LD B,A
    CALL SaveNumber                     ; the number to <SavedNumber>
    EX DE,HL
    LD A,B
    NextBit:
    ADD A,A
    JR Z,BitsDone
    PUSH AF
    CALL Square                         ; square the result so far
    JR NC,TooLarge
    POP AF
    JR NC,NextBit
    PUSH AF
    LD DE,SavedNumber
    CALL Multiply                       ; multiply it by the number
    JR NC,TooLarge
    POP AF
    JR NextBit
    BitsDone:
    POP AF
    SCF
    CALL M,Reciprocal                   ; the exponent is negative
    JR SetSign
    TooLarge:
    POP AF
    POP AF
    POP BC
    JP M,StoreZero                      ; a negative exponent: one divided by it is 0
    JP StoreLargest
.endproc

;; Finds out how to raise a number to a power.
;; In: DE = the exponent; B = the sign of the number, 1 or -1
;; Out: carry = set if the exponent is an integer below 39, without its sign; then A = that integer; otherwise negative
;;   = set if the exponent isn't an integer, or is one of more than four bytes, and the number is negative; B = the sign
;;   of the result if the exponent is an integer
;; Keeps: DE, IY
.proc ExamineExponent
    PUSH BC
    CALL CopyDeToFactor
    CALL Truncate
    LD A,C
    POP BC
    JR NC,NotInteger
    JR Z,IsInteger
    NotInteger:
    LD A,B
    OR A
    RET
    IsInteger:
    LD C,A                              ; C = the number of bytes
    LD A,[HL]
    RRA
    SBC A,A
    AND B                               ; an odd exponent keeps the number's sign, and an even one drops it
    LD B,A
    LD A,C
    CP 2                                ; more than one byte?
    SBC A,A
    RET NC
    LD A,[HL]
    CP 39
    RET C
    XOR A
    RET
.endproc

.if MODEL = 464

;; Gives the number pi.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: BC, HL, IX, IY
.proc SetPi
    LD DE,Pi
    JP Copy
.endproc

;; The number pi.
Pi:
    .byte $A2, $DA, $0F, $49, $82       ; 3.141592653

.endif

;; Sets the unit for the angles.
;; In: A = 0 for radians, another number for degrees
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc SetAngleUnit
    LD [AngleUnit],A
    RET
.endproc

;; Gives the cosine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
.proc Cosine
    CALL GetSign
    CALL M,NegateAtIx
    OR 1                                ; the cosine of x is the sine of x + pi / 2
    JR Sine::Start
.endproc

;; Gives the sine of an angle.
;; In: HL = the angle
;; Out: carry = set; clear if the angle is too large
.proc Sine
    XOR A

    ; The angle becomes (n + f) * pi, with n an integer and f from -0.5 to 0.5. The result is the sine of f * pi,
    ; negated if n is odd. A series in the odd powers of 2 * f gives it.
    Start:
    PUSH AF
    LD DE,OneByPi
    LD B,<-16
    LD A,[AngleUnit]
    OR A
    JR Z,TestAngle
    LD DE,OneBy180
    LD B,<-10
    TestAngle:
    CALL TestSize
    JR NC,Tiny
    POP AF
    CALL ReduceAndShift                 ; with A not 0 this adds 0.5
    RET NC
    LD A,E                              ; is n odd?
    RRA
    CALL C,NegateAtIx
    LD B,<-24
    CALL TestSize
    JP NC,StoreZero                     ; f is almost 0
    INC [IX+Real::EXPONENT]             ; 2 * f
    CALL SumOddSeries
    .byte 6
    .byte $1B, $2D, $1A, $E6, $6E       ; -3.42879073e-06
    .byte $F8, $FB, $07, $28, $74       ; 0.0001602470288
    .byte $01, $89, $68, $99, $79       ; -0.004681651017
    .byte $E1, $DF, $35, $23, $7D       ; 0.07969260126
    .byte $28, $E7, $5D, $A5, $80       ; -0.6459640954

    ;; Half of pi, which is also the last number of the series before it.
    HalfPi:
    .byte $A2, $DA, $0F, $49, $81       ; 1.570796327
    JP Multiply
    Tiny:
    POP AF
    JP NZ,SetOne                        ; the cosine of almost 0 is 1
    LD A,[AngleUnit]
    CP 1
    RET C                               ; the sine is the angle in radians
    LD DE,Degree
    JP Multiply
.endproc

;; 1 divided by pi.
OneByPi:
    .byte $6E, $83, $F9, $22, $7F       ; 0.3183098861

;; 1 divided by 180.
OneBy180:
    .byte $B6, $60, $0B, $36, $79       ; 0.005555555555

;; A degree in radians.
Degree:
    .byte $13, $35, $FA, $0E, $7B       ; 0.01745329252

;; A radian in degrees.
Radian:
    .byte $D3, $E0, $2E, $65, $86       ; 57.29577951

;; Gives the tangent of an angle, as the sine divided by the cosine.
;; In: HL = the angle
;; Out: carry = set; clear if the angle or the result is too large
.proc Tangent
    CALL SaveNumber
    PUSH DE                             ; the number's address, for the sine
    CALL Cosine
    EX [SP],HL                          ; the cosine's address goes to the stack
    CALL C,Sine
    POP DE
    JP C,Divide
    RET
.endproc

;; Gives the angle for a tangent.
;; In: HL = the tangent
;; Out: carry = set
.proc Arctangent
    CALL GetSign
    PUSH AF                             ; the sign
    CALL M,NegateAtIx
    LD B,<-16                           ; the angle in radians is almost the tangent
    CALL TestSize
    JR NC,SetUnit
    DEC A
    PUSH AF
    CALL P,Reciprocal                   ; for 1 or more, take 1 divided by it
    CALL SumOddSeries
    .byte $0B
    .byte $FF, $C1, $03, $0F, $77       ; 0.001091115409
    .byte $83, $FC, $E8, $EB, $79       ; -0.007199404999
    .byte $6F, $CA, $78, $36, $7B       ; 0.0222743944
    .byte $D5, $3E, $B0, $B5, $7C       ; -0.04435753387
    .byte $B0, $C1, $8B, $09, $7D       ; 0.06716109579
    .byte $AF, $E8, $32, $B4, $7D       ; -0.08798772606
    .byte $74, $6C, $65, $62, $7D       ; 0.1105450128
    .byte $D1, $F5, $37, $92, $7E       ; -0.1427915963
    .byte $7A, $C3, $CB, $4C, $7E       ; 0.1999960464
    .byte $83, $A7, $AA, $AA, $7F       ; -0.3333332393
    .byte $FE, $FF, $FF, $7F, $80       ; 0.9999999995
    CALL Multiply
    POP AF
    LD DE,Sine::HalfPi
    CALL P,SubtractFrom                 ; and then the angle from pi / 2
    SetUnit:
    LD A,[AngleUnit]
    OR A
    LD DE,Radian
    CALL NZ,Multiply
    POP AF
    CALL M,NegateAtIx
    SCF
    RET
.endproc

;; Adds up a series in the odd powers of a number x, but for the last factor x. The series follows the call as for
;; <SumSeries>.
;; In: HL = the number x
;; Out: HL = the sum's address, the same; DE = <Argument>, which is x
.proc SumOddSeries
    CALL Square
    ; Falls into SumSeries.
.endproc

;; Adds up a series in the powers of a number: a, times the number, plus b, times the number, plus c, and so on. The
;; count of a, b, c and so on is in the byte after the call, and they follow it. The routine returns to what is after
;; them.
;; In: HL = the number
;; Out: HL = the sum's address, the same; DE = <Argument>
.proc SumSeries
    CALL CopyToFactor
.if MODEL = 464
    EX DE,HL
    POP DE                              ; the address after the call
    LD A,[DE]
    INC DE
    LD B,A
    CALL Copy                           ; the sum starts as the first of them
.else
    POP HL                              ; the address after the call
    LD B,[HL]
    INC HL
    CALL CopyFromHl                     ; the sum starts as the first of them
.endif
    Next:
    INC DE
    INC DE
    INC DE
    INC DE
    INC DE
    PUSH DE                             ; where the routine returns to, if this was the last one
    LD DE,Argument
    DEC B
    RET Z
    PUSH BC
    LD DE,Factor
    CALL Multiply
    POP BC
    POP DE
    PUSH DE
    PUSH BC
    CALL Add
    POP BC
    POP DE
    JR Next
.endproc

;; Multiplies a number, and takes the nearest integer from the product.
;; In: HL = the number; DE = the factor
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
.proc Reduce
    XOR A
    ; Falls into ReduceAndShift.
.endproc

;; The same as <Reduce>, but adds 0.5 to the product first if zero is clear.
;; In: HL = the number; DE = the factor; zero = clear to add 0.5
;; Out: carry = set if the integer is less than 65536; then DE = the integer without its sign, and negative = set if it
;;   is negative; HL = the address of what is left, the same
.proc ReduceAndShift
    PUSH AF
    CALL Multiply
    POP AF
    LD DE,Exp::Half
    CALL NZ,Add
    PUSH HL
    CALL ToInteger
    JR NC,TooLarge
    POP DE
    PUSH HL                             ; the integer
    PUSH AF
    PUSH DE
    LD DE,Argument
    CALL FromInteger
    EX DE,HL
    POP HL
    CALL Subtract
    POP AF
    POP DE                              ; DE = the integer
    SCF
    RET
    TooLarge:
    POP HL
    XOR A
    INC A
    RET
.endproc

.if MODEL != 464

;; Tests whether a number is so close to 0 that a function's result is simple.
;; In: HL = the number; B = an exponent of 2, less than 0
;; Out: carry = set if the number is 2^B or more, without regard to the sign; then A = its exponent
;; Keeps: BC, DE, HL, IY
.proc TestSize
    CALL GetExponent
    RET P                               ; 0.5 or more, with carry = set, or 0
    CP B
    RET Z
    CCF
    RET
.endproc

;; Subtracts a real number from another.
;; In: HL = the number; DE = what is subtracted
;; Out: carry = set if the result fits
;; Keeps: HL
.proc Subtract
    LD A,1
    JR AddWithSigns
.endproc

;; Subtracts the other way round.
;; In: HL = what is subtracted, and the result's place; DE = the number to subtract from
;; Out: carry = set if the result fits
;; Keeps: HL
.proc SubtractFrom
    LD A,$80
    JR AddWithSigns
.endproc

;; Adds two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
.proc Add
    XOR A
    ; Falls into AddWithSigns.
.endproc

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Adds two real numbers, one of them with the other sign if wanted.
;; In: HL = one, and the result's place; DE = the other; A = 0 for no change, 1 to change the sign of the one at DE, and
;;   $80 to change that of the one at HL
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
.proc AddWithSigns
    PUSH HL
    POP IX
    PUSH DE
    POP IY
    LD B,[IX+Real::SIGN]                ; B = the sign of the one at HL; C = the other's
    LD C,[IY+Real::SIGN]
    OR A
    JR Z,HasSigns
    JP M,ChangeFirst
    RRCA                                ; 1 to $80
    XOR C
    LD C,A
    JR HasSigns
    ChangeFirst:
    XOR B
    LD B,A
    HasSigns:
    LD A,[IX+Real::EXPONENT]
    CP [IY+Real::EXPONENT]
    JR NC,FirstIsLarger

    ; The one at DE is larger, or at least its exponent is. Its sign and exponent go to the result.
    LD D,B
    LD B,C
    LD C,D
    OR A
    LD D,A
    LD A,[IY+Real::EXPONENT]
    LD [IX+Real::EXPONENT],A
    JR Z,TakeSecond                     ; the one at HL is 0
    SUB D                               ; how many places its mantissa goes to the right
    CP 33                               ; it is too small to matter
    JR NC,TakeSecond
    JR AddMantissas
    FirstIsLarger:
    XOR A
    SUB [IY+Real::EXPONENT]
    JR Z,SetSign                        ; the one at DE is 0
    ADD A,[IX+Real::EXPONENT]
    CP 33                               ; it is too small to matter
    JR NC,SetSign
    PUSH HL
    POP IY
    EX DE,HL

    ; HL points to the smaller number now, and IY to the larger one, or both have the same exponent.
    AddMantissas:
    LD E,A
    LD A,B
    XOR C                               ; negative = set if the signs are different
    PUSH AF
    PUSH BC
    LD A,E
    CALL LoadShiftedAtMost33
    LD A,C
    POP BC
    LD C,A
    POP AF
    JP M,SubtractMantissas
    LD A,[IY]
    ADD A,L
    LD L,A
    LD A,[IY+Real::MANTISSA+1]
    ADC A,H
    LD H,A
    LD A,[IY+Real::MANTISSA+2]
    ADC A,E
    LD E,A
    LD A,[IY+Real::SIGN]
    SET 7,A
    ADC A,D
    LD D,A
    JP NC,RoundAndStore                 ; the sum has no carry
    RR D                                ; the carry becomes the highest bit
    RR E
    RR H
    RR L
    RR C
    INC [IX+Real::EXPONENT]
    JP NZ,RoundAndStore
    JP StoreLargest
    TakeSecond:
    LD A,[IY+Real::MANTISSA+2]
    LD [IX+Real::MANTISSA+2],A
    LD A,[IY+Real::MANTISSA+1]
    LD [IX+Real::MANTISSA+1],A
    LD A,[IY]
    LD [IX],A
    SetSign:
    LD [IX+Real::SIGN],B
    SCF
    RET

    ; The signs are different: subtract the smaller number from the larger one.
    SubtractMantissas:
    XOR A
    SUB C
    LD C,A
    LD A,[IY]
    SBC A,L
    LD L,A
    LD A,[IY+Real::MANTISSA+1]
    SBC A,H
    LD H,A
    LD A,[IY+Real::MANTISSA+2]
    SBC A,E
    LD E,A
    LD A,[IY+Real::SIGN]
    SET 7,A
    SBC A,D
    LD D,A
    JR NC,Finish

    ; The exponents were the same and the other mantissa was larger. Change the result's sign.
    LD A,B
    CPL
    LD B,A
    XOR A
    SUB C
    LD C,A
    LD A,0
    SBC A,L
    LD L,A
    LD A,0
    SBC A,H
    LD H,A
    LD A,0
    SBC A,E
    LD E,A
    LD A,0
    SBC A,D
    LD D,A
    Finish:
    JP NormalizeAndStore
.endproc

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Squares a number, and keeps what it was.
;; In: HL = the number
;; Out: carry = set if the result fits; <Argument> = the number as it was
;; Keeps: HL
.proc Square
    LD DE,Argument
    CALL CopyFromHl
    EX DE,HL
    ; Falls into Multiply.
.endproc

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Multiplies two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL
.proc Multiply
    PUSH DE
    POP IY
    PUSH HL
    POP IX
    LD A,[IY+Real::EXPONENT]
    OR A
    JR Z,Zero
    DEC A                               ; <AddExponents> adds the 1 again, for a quotient
    CALL AddExponents
    JR Z,Zero
    JR NC,TooLarge
    PUSH AF
    PUSH BC
    CALL MultiplyMantissas
    LD A,C
    POP BC
    LD C,A
    POP AF
    BIT 7,D                             ; is the highest bit 1 already?
    JR NZ,SetExponent
    DEC A                               ; the exponent is too small: the result is 0
    JR Z,Zero
    SLA C
    ADC HL,HL
    RL E
    RL D
    SetExponent:
    LD [IX+Real::EXPONENT],A
    OR A
    JP NZ,RoundAndStore
    TooLarge:
    JP StoreLargest
    Zero:
    JP StoreZero
.endproc

;; Multiplies two mantissas.
;; In: IX, IY = the numbers, with the highest bit of the one at IX set
;; Out: DE, HL = the higher 32 bits of the product; C = the next eight
;; Keeps: IX, IY
.proc MultiplyMantissas
    LD HL,0
    LD E,L
    LD D,H
    LD A,[IY]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::MANTISSA+1]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::MANTISSA+2]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::SIGN]
    OR $80                              ; the sign's bit is always 1 in the mantissa
    ; Falls into MultiplyByte.
.endproc

;; Multiplies the mantissa at IX by a byte, and adds the product so far, shifted to the right.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product; C = the eight bits below it
;; Keeps: IX, IY
.proc MultiplyByte
    LD B,8
    RRA
    ; C = the bits that are left, with those that leave the product coming in at its top
    LD C,A
    NextBit:
    JR NC,Shift
    LD A,L
    ADD A,[IX]
    LD L,A
    LD A,H
    ADC A,[IX+Real::MANTISSA+1]
    LD H,A
    LD A,E
    ADC A,[IX+Real::MANTISSA+2]
    LD E,A
    LD A,D
    ADC A,[IX+Real::SIGN]
    LD D,A
    Shift:
    RR D
    RR E
    RR H
    RR L
    RR C
    DJNZ NextBit
    RET
.endproc

;; The same as <MultiplyByte>, and faster if the byte is 0.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product
;; Keeps: IX, IY
.proc MultiplyByteOrZero
    OR A
    JR NZ,MultiplyByte
    LD L,H                              ; 0: shift the product by eight bits
    LD H,E
    LD E,D
    LD D,A
    RET
.endproc

.endif

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Divides 1 by a number.
;; In: HL = the number
;; Out: carry = set if the result fits
;; Keeps: HL (but not always on a 464 when the result is too large)
.proc Reciprocal
    CALL CopyToFactor
    EX DE,HL
.if MODEL = 464
    CALL SetOne
    JP Divide
.else
    PUSH DE
    CALL SetOne
    POP DE
    ; Falls into Divide.
.endif
.endproc

.if MODEL = 464

;; Tests whether a number is so close to 0 that a function's result is simple.
;; In: HL = the number; B = an exponent of 2, less than 0
;; Out: carry = set if the number is 2^B or more, without regard to the sign; then A = its exponent
;; Keeps: BC, DE, HL, IY
.proc TestSize
    CALL GetExponent
    RET P                               ; 0.5 or more, with carry = set, or 0
    CP B
    RET Z
    CCF
    RET
.endproc

;; Copies a number to <SavedNumber>.
;; In: HL = the number
;; Out: HL = <SavedNumber>; DE = the number
;; Keeps: BC, IX, IY
.proc SaveNumber
    EX DE,HL
    LD HL,SavedNumber
    JP Copy
.endproc

;; Copies a number to <Factor>.
;; In: HL = the number
;; Out: HL = <Factor>; DE = the number
;; Keeps: BC, IX, IY
.proc CopyToFactor
    EX DE,HL
    ; Falls into CopyDeToFactor.
.endproc

;; Copies a number to <Factor>.
;; In: DE = the number
;; Out: HL = <Factor>
;; Keeps: BC, DE, IX, IY
.proc CopyDeToFactor
    LD HL,Factor
    JP Copy
.endproc

;; Squares a number, and keeps what it was.
;; In: HL = the number
;; Out: carry = set if the result fits; <Argument> = the number as it was
;; Keeps: HL (but not always when the result is too large)
.proc Square
    EX DE,HL
    LD HL,Argument
    CALL Copy
    EX DE,HL
    JP Multiply
.endproc

;; Gives the number 1.
;; In: HL = the result's address
;; Out: carry = set
;; Keeps: BC, DE, HL, IX, IY
.proc SetOne
    PUSH DE
    LD DE,One
    CALL Copy
    POP DE
    SCF
    RET
.endproc

;; The number 1.
One:
    .byte $00, $00, $00, $00, $81       ; 1

;; Subtracts a real number from another.
;; In: HL = the number; DE = what is subtracted
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
.proc Subtract
    LD A,1
    JR AddWithSigns
.endproc

;; Subtracts the other way round.
;; In: HL = what is subtracted, and the result's place; DE = the number to subtract from
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
.proc SubtractFrom
    LD A,$80
    JR AddWithSigns
.endproc

;; Adds two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
.proc Add
    XOR A
    ; Falls into AddWithSigns.
.endproc

;; Adds two real numbers, one of them with the other sign if wanted.
;; In: HL = one, and the result's place; DE = the other; A = 0 for no change, 1 to change the sign of the one at DE, and
;;   $80 to change that of the one at HL
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
.proc AddWithSigns
    PUSH HL
    POP IX
    PUSH DE
    POP IY
    LD B,[IX+Real::SIGN]                ; B = the sign of the one at HL; C = the other's
    LD C,[IY+Real::SIGN]
    OR A
    JR Z,HasSigns
    JP M,ChangeFirst
    LD A,$80
    XOR C
    LD C,A
    JR HasSigns
    ChangeFirst:
    XOR B
    LD B,A
    HasSigns:
    LD A,[IX+Real::EXPONENT]
    CP [IY+Real::EXPONENT]
    JR NC,FirstIsLarger

    ; The one at DE is larger, or at least its exponent is. Its sign and exponent go to the result.
    LD D,B
    LD B,C
    LD C,D
    OR A
    LD D,A
    LD A,[IY+Real::EXPONENT]
    LD [IX+Real::EXPONENT],A
    JR Z,TakeSecond                     ; the one at HL is 0
    SUB D                               ; how many places its mantissa goes to the right
    CP 33                               ; it is too small to matter
    JR NC,TakeSecond
    JR AddMantissas
    FirstIsLarger:
    XOR A
    SUB [IY+Real::EXPONENT]
    JR Z,SetSign                        ; the one at DE is 0
    ADD A,[IX+Real::EXPONENT]
    CP 33                               ; it is too small to matter
    JR NC,SetSign
    PUSH HL
    POP IY
    EX DE,HL

    ; HL points to the smaller number now, and IY to the larger one, or both have the same exponent.
    AddMantissas:
    LD E,A
    LD A,B
    XOR C                               ; negative = set if the signs are different
    PUSH AF
    PUSH BC
    LD A,E
    CALL LoadShiftedAtMost33
    LD A,C
    POP BC
    LD C,A
    POP AF
    JP M,SubtractMantissas
    LD A,[IY]
    ADD A,L
    LD L,A
    LD A,[IY+Real::MANTISSA+1]
    ADC A,H
    LD H,A
    LD A,[IY+Real::MANTISSA+2]
    ADC A,E
    LD E,A
    LD A,[IY+Real::SIGN]
    SET 7,A
    ADC A,D
    LD D,A
    JP NC,RoundAndStore                 ; the sum has no carry
    RR D                                ; the carry becomes the highest bit
    RR E
    RR H
    RR L
    RR C
    INC [IX+Real::EXPONENT]
    JP NZ,RoundAndStore
    JP StoreLargest
    TakeSecond:
    LD A,[IY+Real::MANTISSA+2]
    LD [IX+Real::MANTISSA+2],A
    LD A,[IY+Real::MANTISSA+1]
    LD [IX+Real::MANTISSA+1],A
    LD A,[IY]
    LD [IX],A
    SetSign:
    LD [IX+Real::SIGN],B
    SCF
    RET

    ; The signs are different: subtract the smaller number from the larger one.
    SubtractMantissas:
    XOR A
    SUB C
    LD C,A
    LD A,[IY]
    SBC A,L
    LD L,A
    LD A,[IY+Real::MANTISSA+1]
    SBC A,H
    LD H,A
    LD A,[IY+Real::MANTISSA+2]
    SBC A,E
    LD E,A
    LD A,[IY+Real::SIGN]
    SET 7,A
    SBC A,D
    LD D,A
    JR NC,Finish

    ; The exponents were the same and the other mantissa was larger. Change the result's sign.
    LD A,B
    CPL
    LD B,A
    XOR A
    SUB C
    LD C,A
    LD A,0
    SBC A,L
    LD L,A
    LD A,0
    SBC A,H
    LD H,A
    LD A,0
    SBC A,E
    LD E,A
    LD A,0
    SBC A,D
    LD D,A
    Finish:
    ADD A,A                             ; is the highest bit 1 already?
    JP C,RoundAndStore
    JP NormalizeAndStore
.endproc

;; Multiplies a real number by ten.
;; In: HL = the number
;; Out: carry = set if the result fits
;; Keeps: HL (but not always when the result is too large)
.proc MultiplyByTen
    LD DE,PowersOfTen
    ; Falls into Multiply.
.endproc

;; Multiplies two real numbers.
;; In: HL = one, and the result's place; DE = the other
;; Out: carry = set if the result fits; clear if not, and then it is the largest number
;; Keeps: HL (but not always when the result is too large)
.proc Multiply
    PUSH DE
    POP IY
    PUSH HL
    POP IX
    LD A,[IY+Real::EXPONENT]
    OR A
    JR Z,Zero
    DEC A                               ; <AddExponents> adds the 1 again, for a quotient
    CALL AddExponents
    JR Z,Zero
    JR NC,TooLarge
    PUSH AF
    PUSH BC
    CALL MultiplyMantissas
    LD A,C
    POP BC
    LD C,A
    POP AF
    BIT 7,D                             ; is the highest bit 1 already?
    JR NZ,SetExponent
    DEC A                               ; the exponent is too small: the result is 0
    JR Z,Zero
    SLA C
    RL L
    RL H
    RL E
    RL D
    SetExponent:
    LD [IX+Real::EXPONENT],A
    OR A
    JP NZ,RoundAndStore
    TooLarge:
    JP StoreLargest
    Zero:
    JP StoreZero
.endproc

;; Multiplies two mantissas.
;; In: IX, IY = the numbers, with the highest bit of the one at IX set
;; Out: DE, HL = the higher 32 bits of the product; C = the next eight
;; Keeps: IX, IY
.proc MultiplyMantissas
    LD HL,0
    LD E,L
    LD D,H
    LD A,[IY]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::MANTISSA+1]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::MANTISSA+2]
    CALL MultiplyByteOrZero
    LD A,[IY+Real::SIGN]
    OR $80                              ; the sign's bit is always 1 in the mantissa
    ; Falls into MultiplyByte.
.endproc

;; Multiplies the mantissa at IX by a byte, and adds the product so far, shifted to the right.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product; C = the eight bits below it
;; Keeps: IX, IY
.proc MultiplyByte
    LD B,8
    RRA
    ; C = the bits that are left, with those that leave the product coming in at its top
    LD C,A
    NextBit:
    JR NC,Shift
    LD A,L
    ADD A,[IX]
    LD L,A
    LD A,H
    ADC A,[IX+Real::MANTISSA+1]
    LD H,A
    LD A,E
    ADC A,[IX+Real::MANTISSA+2]
    LD E,A
    LD A,D
    ADC A,[IX+Real::SIGN]
    LD D,A
    Shift:
    RR D
    RR E
    RR H
    RR L
    RR C
    DJNZ NextBit
    RET
.endproc

;; The same as <MultiplyByte>, and faster if the byte is 0.
;; In: A = the byte; DE, HL = the product so far; IX = the number
;; Out: DE, HL = the new product
;; Keeps: IX, IY
.proc MultiplyByteOrZero
    OR A
    JR NZ,MultiplyByte
    LD L,H                              ; 0: shift the product by eight bits
    LD H,E
    LD E,D
    LD D,A
    RET
.endproc

;; Divides a real number by ten.
;; In: HL = the number
;; Out: carry = set
;; Keeps: HL
.proc DivideByTen
    LD DE,PowersOfTen
    ; Falls into Divide.
.endproc

.endif

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Divides a real number by another.
;; In: HL = the number, and the result's place; DE = what to divide it by
;; Out: carry = set if it could be done; otherwise the result is the largest number, and zero = set if the divisor is 0
;; Keeps: HL (but not always on a 464 when the result is too large)
.proc Divide
    PUSH DE
    POP IY
    PUSH HL
    POP IX
    XOR A
    SUB [IY+Real::EXPONENT]
    JR Z,ByZero                         ; divided by 0
    CALL AddExponents                   ; A = the divisor's exponent, negated
    JP Z,StoreZero
    JR NC,TooLarge
    PUSH BC                             ; the sign
    LD C,A                              ; the exponent, if the dividend's mantissa isn't the smaller one
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    LD B,[IY+Real::SIGN]
    SET 7,B
    CALL CompareMantissas               ; a dividend with the smaller mantissa is doubled first
.if MODEL = 464
    JR NC,ShiftDividend
.else
    JR C,ShiftDividend
.endif
    LD A,C
    OR A
    JR NZ,Divide
    JR TooLargeWithSign
    ShiftDividend:
    DEC C
    ADD HL,HL
    RL E
    RL D
    Divide:
    LD [IX+Real::EXPONENT],C
    CALL DivideForByte
    LD [IX+Real::SIGN],C
    CALL DivideForByte
    LD [IX+Real::MANTISSA+2],C
    CALL DivideForByte
    LD [IX+Real::MANTISSA+1],C
    CALL DivideForByte

    ; Round: $80 or more below the mantissa if what is left is half the divisor or more.
.if MODEL = 464
    CALL NC,CompareMantissas
.else
    CCF
    CALL C,CompareMantissas
    CCF
.endif
    SBC A,A                             ; A = $FF or 0
    LD L,C
    LD H,[IX+Real::MANTISSA+1]
    LD E,[IX+Real::MANTISSA+2]
    LD D,[IX+Real::SIGN]
    POP BC
    LD C,A
    JP RoundAndStore
    TooLargeWithSign:
    POP BC
    TooLarge:
    JP StoreLargest
    ByZero:
.if MODEL = 464
    CALL LargestWithSign
.else
    LD B,[IX+Real::SIGN]
    CALL StoreLargest
.endif
    XOR A
    RET
.endproc

;; Gives eight bits of a quotient of mantissas.
;; In: DE, HL = the dividend; carry = the bit above it; B = the highest byte of the divisor, with its highest bit
;;   set; IY = the divisor
;; Out: C = the bits; DE, HL = what is left of the dividend, shifted; carry = the bit above it
;; Keeps: B, IX, IY
.proc DivideForByte
    LD C,1                              ; this 1 comes out after eight bits
    NextBit:
    JR C,Subtract
    LD A,D
    CP B
.if MODEL = 464
    CCF
    CALL Z,CompareMantissas::Rest
.else
    CALL Z,CompareMantissas::Rest
    CCF
.endif
    JR NC,HasBit
    Subtract:
    LD A,L
    SUB [IY]
    LD L,A
    LD A,H
    SBC A,[IY+Real::MANTISSA+1]
    LD H,A
    LD A,E
    SBC A,[IY+Real::MANTISSA+2]
    LD E,A
    LD A,D
    SBC A,B
    LD D,A
    SCF
    HasBit:
    RL C
    SBC A,A                             ; $FF if it was the last bit
    ADD HL,HL
    RL E
    RL D
    INC A
    JR NZ,NextBit
    RET
.endproc

.if MODEL = 464

;; Compares two mantissas.
;; In: DE, HL = one; B = the highest byte of the other, with its highest bit set; IY = the other
;; Out: carry = clear if the first one is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
.proc CompareMantissas
    LD A,D
    CP B
    CCF
    RET NZ
    Rest:
    LD A,E
    CP [IY+Real::MANTISSA+2]
    CCF
    RET NZ
    LD A,H
    CP [IY+Real::MANTISSA+1]
    CCF
    RET NZ
    LD A,L
    CP [IY]
    CCF
    RET
.endproc

.else

;; Compares two mantissas.
;; In: DE, HL = one; B = the highest byte of the other, with its highest bit set; IY = the other
;; Out: carry = set if the first one is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
.proc CompareMantissas
    LD A,D
    CP B
    RET NZ
    Rest:
    LD A,E
    CP [IY+Real::MANTISSA+2]
    RET NZ
    LD A,H
    CP [IY+Real::MANTISSA+1]
    RET NZ
    LD A,L
    CP [IY]
    RET
.endproc

.endif

;; Adds the exponents for a product or a quotient, and sets the highest bit of the mantissa at IX.
;; In: IX, IY = the numbers; A = the second exponent byte: less 1 for a product, and negated for a quotient
;; Out: carry = set if the sum fits; then A = the result's exponent byte plus 1 for a quotient, with 0 for 256;
;;   otherwise zero = set if the result is 0; B = the result's sign in bit 7
;; Keeps: DE, HL, IX, IY
.proc AddExponents
    LD C,A
    LD A,[IX+Real::SIGN]
    XOR [IY+Real::SIGN]
    LD B,A
    LD A,[IX+Real::EXPONENT]
    OR A
    RET Z                               ; the first number is 0
    ADD A,C

    ; The sum of the bytes has <REAL_BIAS> twice, and so it must be from $80 to $17F: then its bits 7 and 8 are
    ; different.
    LD C,A
    RRA
    XOR C
    LD A,C
    JP P,Outside
    SET 7,[IX+Real::SIGN]
    SUB REAL_BIAS-1
    SCF
    RET NZ
    CP 1                                ; 256: zero = clear
    RET
    Outside:
    OR A
    RET M                               ; too large
    XOR A
    RET
.endproc

;; Gives a number's exponent of 2.
;; In: HL = the number
;; Out: A = the exponent, and carry = set; for the number 0, A = 0, carry = clear and zero = set; IX = the number
;; Keeps: BC, DE, HL, IY
.proc GetExponent
    PUSH HL
    POP IX
    LD A,[IX+Real::EXPONENT]
    OR A
    RET Z
    SUB REAL_BIAS
    SCF
    RET
.endproc

.if MODEL = 464

;; Multiplies a real number other than 0 by a power of two.
;; In: HL = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits; clear if not, and then it is the largest number, but
;;   <LargestWithSign> can leave the carry set for a negative one
;; Keeps: C, DE, HL
.proc ScaleByPowerOfTwo
    PUSH HL
    POP IX
    ; Falls into ScaleAtIx.
.endproc

;; Multiplies a real number other than 0 by a power of two.
;; In: IX = the number; A = the exponent, with a sign
;; Out: carry = set if the result fits; clear if not, and then it is the largest number, but
;;   <LargestWithSign> can leave the carry set for a negative one
;; Keeps: C, DE, HL
.proc ScaleAtIx
    OR A
    JP M,IsNegative
    ADD A,[IX+Real::EXPONENT]
    LD [IX+Real::EXPONENT],A
    CCF
    RET C
    JR LargestWithSign
    IsNegative:
    ADD A,[IX+Real::EXPONENT]
    JR C,Store
    XOR A                               ; it is too small: the result is 0
    SCF
    Store:
    LD [IX+Real::EXPONENT],A
    RET
.endproc

;; Makes a number the largest one, with the same sign.
;;
;; It has no `RET`, so it goes on into <Compare>. The carry is clear then for a positive number, but a negative one is
;; less than most at DE, and leaves it set.
;; In: IX = the number; HL = the same; DE = any number
;; Out: A, carry, zero = what <Compare> gives; IX = HL; IY = DE
;; Keeps: C, DE, HL
.proc LargestWithSign
    LD B,[IX+Real::SIGN]                ; the largest number has the same sign
    CALL StoreLargest
    ; Falls into Compare.
.endproc

.endif

;; Compares two real numbers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL
.proc Compare
    PUSH HL
    POP IX
.if MODEL = 464
    PUSH DE
    POP IY
.endif
    ; Falls into CompareAtIx.
.endproc

.if MODEL = 464

;; Compares two real numbers.
;; In: IX = one; IY = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
.proc CompareAtIx
    LD A,[IX+Real::EXPONENT]
    CP [IY+Real::EXPONENT]
    JR C,SignAtIx::OtherIsLarger
    JR NZ,SignAtIx                      ; the exponent of the first is larger
    OR A
    RET Z                               ; both are 0
    LD A,[IX+Real::SIGN]
    XOR [IY+Real::SIGN]
    JP M,SignAtIx                       ; the signs are different
    LD A,[IX+Real::SIGN]
    SUB [IY+Real::SIGN]
    JR NZ,Different
    LD A,[IX+Real::MANTISSA+2]
    SUB [IY+Real::MANTISSA+2]
    JR NZ,Different
    LD A,[IX+Real::MANTISSA+1]
    SUB [IY+Real::MANTISSA+1]
    JR NZ,Different
    LD A,[IX]
    SUB [IY]
    RET Z
    Different:
    SBC A,A                             ; bit 7 = 1 if the first one is closer to 0
    XOR [IY+Real::SIGN]                 ; which makes it less, unless they are negative
    ; Falls into SignOfBit7.
.endproc

.else

;; Compares two real numbers.
;; In: IX = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX
.proc CompareAtIx
    PUSH DE
    POP IY
    LD A,[IX+Real::EXPONENT]
    CP [IY+Real::EXPONENT]
    JR C,Different
    JR NZ,SignAtIx                      ; the exponent of the first is larger
    OR A
    RET Z                               ; both are 0
    LD A,[IX+Real::SIGN]
    XOR [IY+Real::SIGN]
    JP M,SignAtIx                       ; the signs are different
    LD A,[IX+Real::SIGN]
    SUB [IY+Real::SIGN]
    JR NZ,Different
    LD A,[IX+Real::MANTISSA+2]
    SUB [IY+Real::MANTISSA+2]
    JR NZ,Different
    LD A,[IX+Real::MANTISSA+1]
    SUB [IY+Real::MANTISSA+1]
    JR NZ,Different
    LD A,[IX]
    SUB [IY]
    RET Z
    Different:
    SBC A,A                             ; bit 7 = 1 if the first one is closer to 0
    XOR [IY+Real::SIGN]                 ; which makes it less, unless they are negative
    ; Falls into SignOfBit7.
.endproc

.endif

;; Gives -1 or 1 for a sign.
;; In: A = the sign in bit 7
;; Out: A = -1 and carry = set if bit 7 is 1, and A = 1 if it is 0
;; Keeps: BC, DE, HL, IX, IY
.proc SignOfBit7
    ADD A,A
    SBC A,A
    RET C
    INC A
    RET
.endproc

;; Gives -1 or 1 for the sign of a real number.
;; In: IX = the number
;; Out: A = -1 and carry = set if it is negative, and A = 1 if not
;; Keeps: BC, DE, HL, IX, IY
.proc SignAtIx
    LD A,[IX+Real::SIGN]
    JR SignOfBit7
.if MODEL = 464
    OtherIsLarger:
    LD A,[IY+Real::SIGN]
    CPL
    JR SignOfBit7
.endif
.endproc

;; Gives the sign of a real number.
;; In: HL = the number
;; Out: A = 1, 0 or -1, with negative and carry = set for -1, and zero = set for 0; IX = the number
;; Keeps: BC, DE, HL, IY
.proc GetSign
    PUSH HL
    POP IX
    LD A,[IX+Real::EXPONENT]
    OR A
    RET Z
.if MODEL = 464
    LD A,[IX+Real::SIGN]
    ADD A,A
    SBC A,A
    RET C
    INC A
    RET
.else
    JR SignAtIx
.endif
.endproc

;; Changes the sign of a real number.
;; In: HL = the number
;; Out: IX = the number
;; Keeps: BC, DE, HL, IY
.proc Negate
    PUSH HL
    POP IX
    ; Falls into NegateAtIx.
.endproc

;; Changes the sign of a real number.
;; In: IX = the number
;; Keeps: BC, DE, HL, IX, IY
.proc NegateAtIx
    LD A,[IX+Real::SIGN]
    XOR $80
    LD [IX+Real::SIGN],A
    RET
.endproc

.if MODEL = 464

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
;; In: HL, IX = the number
;; Out: carry = set if it fits; then the integer is without a sign and low byte first; C = how many bytes it needs, at
;;   least 1; B = the sign in bit 7; zero = set if there was no fraction; negative = set if the fraction was a half or
;;   more
;; Keeps: IX, IY
.proc TruncateAtIx
    XOR A
    SUB [IX+Real::EXPONENT]
    JR NZ,NotZero
    LD B,4
    ClearByte:
    LD [HL],A
    INC HL
    DJNZ ClearByte
    LD C,1
    SCF
    RET
    NotZero:
    ADD A,REAL_BIAS+32
    RET NC                              ; it needs more than 32 bits
    PUSH HL
    CALL LoadShifted
    XOR A
    CP B                                ; carry = set if there may be ones below C
    ADC A,A
    OR C                                ; A = the fraction: its first bit in bit 7, and not 0 if there is any
    LD C,L
    LD B,H
    POP HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    LD [HL],E
    INC HL
    LD E,A
    LD A,[HL]
    LD [HL],D
    AND $80
    LD B,A

    ; Count the bytes, from the highest one that isn't 0.
    LD C,4
    XOR A
    CountBytes:
    OR [HL]
    JR NZ,TestFraction
    DEC HL
    DEC C
    JR NZ,CountBytes
    INC C
    TestFraction:
    LD A,E
    OR A
    SCF
    RET
.endproc

.endif

;; Loads a mantissa, shifted to the right by up to 33 places.
;; In: HL = the number; A = the number of places, more than 33 for 33
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
.proc LoadShifted
    CP 33
    JR C,LoadShiftedAtMost33
    LD A,33
    ; Falls into LoadShiftedAtMost33.
.endproc

;; The same as <LoadShifted> for up to 33 places.
;; In: HL = the number; A = the number of places
;; Out: DE, HL = the mantissa, with the high half in DE; C = the eight bits below it; B = 0 only if
;;   the bits below C are 0; a whole byte that went to C and isn't 0 is also in B
;; Keeps: IX, IY
.proc LoadShiftedAtMost33
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    EX DE,HL
    SET 7,D                             ; the sign's bit is always 1 in the mantissa
    LD BC,0
    JR TestByte
    ShiftByte:
    LD C,A
    LD A,B                              ; B collects all that goes to C and below
    OR L
    LD B,A
    LD A,C
    LD C,L
    LD L,H
    LD H,E
    LD E,D
    LD D,0
    TestByte:
    SUB 8
    JR NC,ShiftByte
    ADD A,8
    RET Z
    ShiftBit:
    SRL D
    RR E
    RR H
    RR L
    RR C
    DEC A
    JR NZ,ShiftBit
    RET
.endproc

.if MODEL = 464

;; Shifts a mantissa to the left until its highest bit is 1.
;; In: DE, HL = the mantissa; C = the eight bits below it; A = the exponent byte
;; Out: DE, HL, C = the shifted one; A = the new exponent byte, 0 if the number is 0 or too small
;; Keeps: B, IX, IY
.proc Normalize
    INC D
    DEC D
    RET M
    JR NZ,ShiftBit
    LD D,A
    LD A,E
    OR H
    OR L
    OR C
    RET Z
    LD A,D
    ShiftByte:
    SUB 8
    JR C,TooSmall
    RET Z
    LD D,E
    LD E,H
    LD H,L
    LD L,C
    LD C,0
    INC D
    DEC D
    JR Z,ShiftByte
    RET M
    ShiftBit:
    DEC A
    RET Z
    SLA C
    RL L
    RL H
    RL E
    RL D
    JP P,ShiftBit
    RET
    TooSmall:
    XOR A
    RET
.endproc

.else

;; Shifts a mantissa to the left until its highest bit is 1. The caller has tested D.
;; In: DE, HL = the mantissa; C = the eight bits below it; A = the exponent byte; zero = set if D = 0
;; Out: DE, HL, C = the shifted one; A = the new exponent byte, 0 if the number is 0 or too small
;; Keeps: B, IX, IY
.proc Normalize
    JR NZ,ShiftBit
    LD D,A
    LD A,E
    OR H
    OR L
    OR C
    RET Z
    LD A,D
    ShiftByte:
    SUB 8
    JR C,TooSmall
    RET Z
    LD D,E
    LD E,H
    LD H,L
    LD L,C
    LD C,0
    INC D
    DEC D
    JR Z,ShiftByte
    RET M
    ShiftBit:
    DEC A
    RET Z
    SLA C
    ADC HL,HL
    RL E
    RL D
    JP P,ShiftBit
    RET
    TooSmall:
    XOR A
    RET
.endproc

.endif

; retrocore: ignore=keeps:HL -- it comes back from IX when the result is stored
;; Makes a real number of a mantissa in its place.
;; In: HL = the mantissa; C = the eight bits below it; B = the exponent byte; A = the sign in bit 7
;; Out: carry = set if it fits
;; Keeps: HL (but not always on a 464 when the result is too large), IY
.proc FromMantissa
    PUSH HL
    POP IX
    LD [IX+Real::EXPONENT],B
    LD B,A
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    ; Falls into NormalizeAndStore.
.endproc

;; Normalizes, rounds and stores a result.
;; In: DE, HL = the mantissa; C = the eight bits below it; B = the sign in bit 7; IX = the result, with its exponent
;;   byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
.proc NormalizeAndStore
    LD A,[IX+Real::EXPONENT]
.if MODEL = 464
    CALL Normalize
.else
    DEC D                               ; is the highest bit 0?
    INC D
    CALL P,Normalize
.endif
    LD [IX+Real::EXPONENT],A
    ; Falls into RoundAndStore.
.endproc

;; Rounds and stores a result.
;; In: DE, HL = the mantissa, with its highest bit set; C = the eight bits below it; B = the sign in bit 7; IX = the
;;   result, with its exponent byte
;; Out: carry = set if it fits; clear if not, and then the result is the largest number; HL = the result, but on
;;   a 464 only if it fits
;; Keeps: B, IX, IY
.proc RoundAndStore
    SLA C                               ; carry = set for a half or more
    JR NC,Store
    INC L
    JR NZ,Store
    INC H
    JR NZ,Store
.if MODEL = 464
    INC E
    JR NZ,Store
    INC D
.else
    INC DE
    LD A,D
    OR E
.endif
    JR NZ,Store
    INC [IX+Real::EXPONENT]             ; the mantissa became 1
    JR Z,StoreLargest
    LD D,$80
    Store:
    LD A,B
    OR $7F
    AND D                               ; the sign takes the place of the highest bit
    LD [IX+Real::SIGN],A
    LD [IX+Real::MANTISSA+2],E
    LD [IX+Real::MANTISSA+1],H
    LD [IX],L
    Done:
    PUSH IX
    POP HL
    SCF
    RET
.endproc

;; Makes the result 0.
;; In: IX = the result
;; Out: carry = set; HL = the result
;; Keeps: BC, DE, IX, IY
.proc StoreZero
    XOR A
    LD [IX+Real::EXPONENT],A
    JR RoundAndStore::Done
.endproc

.if MODEL = 464

;; Makes the result the largest number.
;; In: IX = the result
;; Out: carry = clear; zero = clear; negative = set
;; Keeps: C, DE, HL, IX, IY
.proc StoreLargestPositive
    LD B,0
    ; Falls into StoreLargest.
.endproc

.else

;; Makes the result the largest number.
;; In: IX = the result
;; Out: carry = clear; zero = clear; negative = set; HL = the result
;; Keeps: C, DE, IX, IY
.proc StoreLargestPositive
    LD B,0
    ; Falls into StoreLargest.
.endproc

.endif

.if MODEL = 464

;; Makes the result the largest number, with a sign.
;; In: IX = the result; B = the sign in bit 7
;; Out: carry = clear; zero = clear; negative = set
;; Keeps: BC, DE, HL, IX, IY
.proc StoreLargest
    LD A,B
    OR $7F
    LD [IX+Real::SIGN],A
    OR $FF
    LD [IX+Real::EXPONENT],A
    LD [IX],A
    LD [IX+Real::MANTISSA+1],A
    LD [IX+Real::MANTISSA+2],A
    RET
.endproc

.else

;; Makes the result the largest number, with a sign.
;; In: IX = the result; B = the sign in bit 7
;; Out: carry = clear; zero = clear; negative = set; HL = the result
;; Keeps: BC, DE, IX, IY
.proc StoreLargest
    PUSH IX
    POP HL
    LD A,B
    OR $7F
    LD [IX+Real::SIGN],A
    OR $FF
    LD [IX+Real::EXPONENT],A
    LD [HL],A
    LD [IX+Real::MANTISSA+1],A
    LD [IX+Real::MANTISSA+2],A
    RET
.endproc

.endif

.if MODEL = 464

    .res 5, $C7                         ; not used

;; Splits an integer for printing it, as <ToDecimal> does it for a real number.
;; In: HL = the integer
;; Out: HL = the integer without its sign; B = the sign in bit 7; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: D, IX, IY
.proc SplitInteger
    LD B,H
    CALL DropSign
    JR SetTwoBytes
.endproc

;; The same for an integer without a sign.
;; In: HL = the integer
;; Out: B = 0, the sign; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: A, F, D, HL, IX, IY
.proc SplitUnsigned
    LD B,0
    ; Falls into SetTwoBytes.
.endproc

;; Sets the number of bytes and the exponent for <SplitInteger>.
;; Out: C = 2; E = 0
;; Keeps: A, F, B, D, HL, IX, IY
.proc SetTwoBytes
    LD E,0
    LD C,2
    RET
.endproc

;; Gives an integer its sign.
;; In: HL = the integer without a sign; B = the sign in bit 7
;; Out: carry = set if it is from -32768 to 32767; HL = the integer
;; Keeps: BC, DE, IX, IY
.proc JoinInteger
    LD A,H
    OR A
    JP M,IsLarge
    OR B
    JP M,NegateInteger
    SCF
    RET
    IsLarge:
    XOR $80                             ; only -32768 is possible
    OR L
    RET NZ
    LD A,B
    SCF
    ADC A,A                             ; carry = set for a negative sign
    RET
.endproc

;; Adds two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the sum fits; HL = the sum
;; Keeps: BC, DE, IX, IY
.proc AddIntegers
    OR A
    ADC HL,DE
    SCF
    RET PO
    OR $FF
    RET
.endproc

;; Subtracts an integer the other way round.
;; In: HL = what is subtracted; DE = the integer to subtract from
;; Out: carry = set if the result fits; HL = the result; DE = what is subtracted
;; Keeps: BC, IX, IY
.proc SubtractIntegerFrom
    EX DE,HL
    ; Falls into SubtractIntegers.
.endproc

;; Subtracts an integer from another.
;; In: HL = the integer; DE = what is subtracted
;; Out: carry = set if the result fits; HL = the result
;; Keeps: BC, DE, IX, IY
.proc SubtractIntegers
    OR A
    SBC HL,DE
    SCF
    RET PO
    OR $FF
    RET
.endproc

;; Multiplies two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the product fits; HL = the product
;; Keeps: C, IX, IY
.proc MultiplyIntegers
    CALL DropSigns
    CALL MultiplyUnsigned
    JP NC,JoinInteger
    OR $FF
    RET
.endproc

;; Drops the signs of two integers.
;; In: HL = one; DE = the other
;; Out: HL, DE = the integers without signs; B = the sign of their product in bit 7
;; Keeps: C, IX, IY
.proc DropSigns
    LD A,H
    XOR D
    LD B,A
    EX DE,HL
    CALL DropSign
    EX DE,HL
    JP DropSign
.endproc

;; Multiplies two integers without signs.
;; In: HL = one; DE = the other
;; Out: carry = clear if the product is less than 65536; HL = the product
;; Keeps: BC, IX, IY
.proc MultiplyUnsigned
    LD A,H
    OR A
    JR Z,HasByte
    LD A,D
    OR A
    SCF
    RET NZ                              ; both are 256 or more
    EX DE,HL
    HasByte:
    OR L
    RET Z
    LD A,D                              ; A = the one below 256; DE and HL = the other
    OR E
    LD A,L
    LD L,E
    LD H,D
    RET Z                               ; the other one is 0
    CP 3
    JR C,ByOneOrTwo

    ; The bits come out of A from the highest one on, with a 1 after the last.
    SCF
    FindFirstBit:
    ADC A,A
    JR NC,FindFirstBit
    NextBit:
    ADD HL,HL
    RET C
    ADD A,A
    JR NC,TestLast
    ADD HL,DE
    RET C
    TestLast:
    CP $80                              ; only the 1 after the last bit is left
    JR NZ,NextBit
    RET
    ByOneOrTwo:
    CP 1
    RET Z
    ADD HL,HL
    RET
.endproc

;; Divides an integer by another, and drops the fraction.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the result fits; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: C, IX, IY
.proc DivideIntegers
    CALL DivideWithoutSigns
    SetSign:
    JP C,JoinInteger
    RET
.endproc

;; Gives what is left of an integer divided by another. It has the sign of the first one.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: IX, IY
.proc Modulo
    LD C,H
    CALL DivideWithoutSigns
    EX DE,HL
    LD B,C
    JR DivideIntegers::SetSign
.endproc

;; Divides two integers without regard to their signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the divisor isn't 0; HL = the result; DE = what is left; B = the result's sign in bit 7
;; Keeps: C, IX, IY
.proc DivideWithoutSigns
    CALL DropSigns
    ; Falls into DivideUnsigned.
.endproc

;; Divides two integers without signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set, HL = the result, DE = what is left; for a divisor of 0, carry = clear and zero = set
;; Keeps: BC, IX, IY
.proc DivideUnsigned
    LD A,D
    OR E
    RET Z
    PUSH BC
    EX DE,HL
    LD B,1                              ; B counts the steps
    LD A,H
    OR A
    JR NZ,ShiftDivisor
    LD A,D
    CP L
    JR C,ShiftDivisor
    LD H,L                              ; a small divisor moves up by a byte at once
    LD L,0
    LD B,9

    ; Shift the divisor to the left until it is more than the integer.
    ShiftDivisor:
    LD A,E
    SUB L
    LD A,D
    SBC A,H
    JR C,HasDivisor
    INC B
    ADD HL,HL
    JR NC,ShiftDivisor
    CCF
    HasDivisor:
    CCF                                 ; the divisor's bit 16
    LD A,B
    LD B,H                              ; BC = the divisor
    LD C,L
    LD HL,0
    DEC A
    JR NZ,Divide
    JR Done
    NextBit:
    ADD HL,HL
    Divide:
    PUSH AF
    LD A,B
    RRA
    LD B,A
    LD A,C
    RRA
    LD C,A
    LD A,E
    SUB C
    LD A,D
    SBC A,B
    JR C,HasBit
    LD D,A
    LD A,E
    SUB C
    LD E,A
    INC L
    HasBit:
    POP AF
    DEC A
    JR NZ,NextBit
    Done:
    SCF
    POP BC
    RET
.endproc

;; Drops the sign of an integer.
;; In: HL = the integer
;; Out: HL = the integer without its sign
;; Keeps: BC, DE, IX, IY
.proc DropSign
    LD A,H
    OR A
    RET P
    ; Falls into NegateInteger.
.endproc

;; Changes the sign of an integer.
;; In: HL = the integer
;; Out: carry = set; clear for -32768, which has no opposite; HL = the result
;; Keeps: BC, DE, IX, IY
.proc NegateInteger
    XOR A
    SUB L
    LD L,A
    SBC A,H
    SUB L
    CP H
    LD H,A
    SCF                                 ; only 0 and $8000 are the same with the other sign
    RET NZ
    CP 1
    RET
.endproc

;; Gives the sign of an integer.
;; In: HL = the integer
;; Out: A = -1 with negative and carry = set if it is negative; A = 0 and zero = set if its low byte is 0, which is so
;;   for 0 but also for 256, 512 and so on; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
.proc SignOfInteger
    LD A,H
    ADD A,A
    SBC A,A
    RET C
    OR L
    RET Z
    XOR A
    INC A
    RET
.endproc

;; Compares two integers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
.proc CompareIntegers
    LD A,H
    XOR D
    LD A,H
    JP P,SameSigns
    ADD A,A                             ; different signs: a negative first one is less
    FromCarry:
    SBC A,A
    RET C
    INC A
    RET
    SameSigns:
    CP D
    JR NZ,FromCarry
    LD A,L
    SUB E
    JR NZ,FromCarry
    RET
.endproc

    .byte $C7, $C7, $C7, $01            ; not used

.endif

.endscope
