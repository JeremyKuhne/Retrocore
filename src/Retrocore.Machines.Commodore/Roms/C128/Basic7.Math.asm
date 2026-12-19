; COMMODORE 128 BASIC 7.0: THE FLOATING-POINT PACKAGE ($882E-$9A73)

; The arithmetic, conversions and constants, string garbage collection, the kernal call wrappers, LOAD, SAVE and the
; file statements' calls, the trigonometric functions, PRINT USING and INSTR.

;; Subtracts FAC1 from the packed five-byte number at A/Y in RAM bank 1 (FAC1 = memory - FAC1). The operand is
;; unpacked into FAC2 by CONUPK.
;; In: A = address low, Y = address high
;; Out: FAC1 = difference
FSUB:
    JSR CONUPK

;; Subtracts FAC1 from FAC2 (FAC1 = FAC2 - FAC1) by flipping FAC1's sign, recomputing ARISGN and adding. Used for the
;; binary minus operator.
;; In: FAC1, FAC2
;; Out: FAC1 = FAC2 - FAC1
FSUBT:
    LDA FACSGN
    EOR #255
    STA FACSGN
    EOR ARGSGN
    STA ARISGN
    LDA FACEXP
    JMP FADDT
FADD5:
    JSR SHIFTR
    BCC FADD4

;; Adds the packed five-byte number at A/Y in RAM bank 1 to FAC1, unpacking it into FAC2 first.
;; In: A = address low, Y = address high
;; Out: FAC1 = sum
FADD:
    JSR CONUPK

;; Adds FAC2 to FAC1. If FAC1 is zero, FAC2 is simply copied into FAC1. The entry tests the zero flag, so it must
;; reflect FACEXP, as CONUPK and ROMUPK leave it; the operator dispatcher and the jump table also enter here.
;; In: FAC1, FAC2, ARISGN = FACSGN xor ARGSGN, zero flag = set if FACEXP is 0
;; Out: FAC1 = FAC1 + FAC2 (normalized)
FADDT:
    BNE FADDT_FAC_NONZERO
    JMP MOVFA
FADDT_FAC_NONZERO:
    LDX FACOV
    STX OLDOV
    LDX #ARGEXP
    LDA ARGEXP

;; Body of the addition once FAC1 is known to be non-zero: aligns the operand with the smaller exponent by shifting it
;; right, then adds or subtracts the mantissas according to ARISGN and normalizes. FINML6 enters here directly with an
;; exponent of its own for FAC2.
;; In: A = exponent to use for FAC2, X = #ARGEXP (the operand shifted when FAC2 is the smaller; FINML6 passes 0
;; because its FAC2 exponent is always the larger), ARISGN, OLDOV = FAC2 rounding byte
;; Out: FAC1 = sum
FADDC:
    TAY
    BNE FADDC_ALIGN
    RTS
FADDC_ALIGN:
    SEC
    SBC FACEXP
    BEQ FADD4
    BCC FADDA
    STY FACEXP
    LDY ARGSGN
    STY FACSGN
    EOR #255
    ADC #0
    LDY #0
    STY OLDOV
    LDX #FAC
    BNE FADD1
FADDA:
    LDY #0
    STY FACOV
FADD1:
    CMP #$F9
    BMI FADD5
    TAY
    LDA FACOV
    LSR 1,X
    JSR ROLSHF
FADD4:
    BIT ARISGN
    BPL FADD2
    LDY #FACEXP
    CPX #ARGEXP
    BEQ SUBIT
    LDY #ARGEXP
SUBIT:
    SEC
    EOR #255
    ADC OLDOV
    STA FACOV
    LDA a:4,Y
    SBC 4,X
    STA FACLO
    LDA a:3,Y
    SBC 3,X
    STA FACMO
    LDA a:2,Y
    SBC 2,X
    STA FACMOH
    LDA a:1,Y
    SBC 1,X
    STA FACHO

;; Finishes building a number in FAC1 from a raw mantissa: when carry is clear the mantissa is a two's-complement
;; negative and is negated first (flipping FACSGN), then the value is normalized. Used by the integer-to-float
;; conversions and INT.
;; In: carry = set for a positive mantissa, clear for a two's-complement negative one; FACEXP, FACSGN, FACHO..FACLO,
;; FACOV
;; On exit: FAC1 normalized.
FADFLT:
    BCS NORMAL
    JSR NEGFAC

;; Normalizes FAC1: shifts the mantissa and FACOV left (whole bytes first, then bits) until the top bit is set,
;; lowering the exponent to match. A zero mantissa or an exponent underflow leaves FAC1 = 0.
;; In: FACEXP, FACHO..FACLO, FACOV
;; On exit: FAC1 normalized.
NORMAL:
    LDY #0
    TYA
    CLC
NORM3:
    LDX FACHO
    BNE NORM1
    LDX FACHO+1
    STX FACHO
    LDX FACMOH+1
    STX FACMOH
    LDX FACMO+1
    STX FACMO
    LDX FACOV
    STX FACLO
    STY FACOV
    ADC #8
    CMP #$20
    BNE NORM3

;; Makes FAC1 zero by clearing FACEXP and FACSGN (the mantissa is left as it was).
;; Out: A = 0
ZEROFC:
    LDA #0

;; Stores A in FACEXP and FACSGN; FPWRT jumps here with A = 0 to return zero.
;; In: A = value (0)
ZEROF1:
    STA FACEXP

;; Stores A in FACSGN; MULDIV jumps here with A = 0 when the result exponent is exactly zero.
;; In: A = value (0)
ZEROML:
    STA FACSGN
    RTS
FADD2:
    ADC OLDOV
    STA FACOV
    LDA FACLO
    ADC ARGLO
    STA FACLO
    LDA FACMO
    ADC ARGMO
    STA FACMO
    LDA FACMOH
    ADC ARGMOH
    STA FACMOH
    LDA FACHO
    ADC ARGHO
    STA FACHO
    JMP SQUEEZ
NORM2:
    ADC #1
    ASL FACOV
    ROL FACLO
    ROL FACMO
    ROL FACMOH
    ROL FACHO
NORM1:
    BPL NORM2
    SEC
    SBC FACEXP
    BCS ZEROFC
    EOR #255
    ADC #1
    STA FACEXP

;; After a mantissa addition: if it carried out of FACHO, shifts the mantissa right one bit with the carry entering at
;; the top and bumps the exponent (RNDSHF).
;; In: carry = set if the mantissa overflowed
SQUEEZ:
    BCC RNDRTS

;; Increments FACEXP and rotates the mantissa and FACOV right one bit, the carry entering bit 7 of FACHO. Gives
;; ?OVERFLOW ERROR if the exponent wraps to zero.
;; In: carry = bit to shift in at the top
RNDSHF:
    INC FACEXP
    BEQ OVERR
    ROR FACHO
    ROR FACMOH
    ROR FACMO
    ROR FACLO
    ROR FACOV
RNDRTS:
    RTS

;; Negates FAC1 in the raw form used during addition: flips FACSGN and replaces the mantissa and FACOV by their two's
;; complement.
NEGFAC:
    LDA FACSGN
    EOR #255
    STA FACSGN

;; Replaces the mantissa FACHO..FACLO and FACOV by their two's complement, leaving FACSGN alone. QINT uses it to make
;; a negative integer.
NEGFCH:
    LDA FACHO
    EOR #255
    STA FACHO
    LDA FACMOH
    EOR #255
    STA FACMOH
    LDA FACMO
    EOR #255
    STA FACMO
    LDA FACLO
    EOR #255
    STA FACLO
    LDA FACOV
    EOR #255
    STA FACOV
    INC FACOV
    BNE INCFRT

;; Adds one to the four-byte mantissa FACLO..FACHO.
;; Out: zero = set if the whole mantissa wrapped to zero
INCFAC:
    INC FACLO
    BNE INCFRT
    INC FACMO
    BNE INCFRT
    INC FACMOH
    BNE INCFRT
    INC FACHO
INCFRT:
    RTS

;; Reports ?OVERFLOW ERROR.
OVERR:
    LDX #ERROV
    JMP ERROR

;; Multiplication step for a zero multiplier byte: shifts the partial product (RESHO..RESLO into FACOV) right by a
;; whole byte, filling from BITS, then continues into SHIFTR. The shift is exactly eight bits only when carry is set
;; on entry; with carry clear one more bit is shifted (see MLTPLY).
;; In: A = 0, carry, BITS = fill byte (0, or $FF from QINT)
MULSHF:
    LDX #RESHO-1
SHFTR2:
    LDY 4,X
    STY FACOV
    LDY 3,X
    STY 4,X
    LDY 2,X
    STY 3,X
    LDY 1,X
    STY 2,X
    LDY BITS
    STY 1,X

;; Shifts the four-byte mantissa at X+1..X+4 right: whole bytes at a time while possible (the byte shifted out goes to
;; FACOV, BITS fills the top), then single bits with the sign of the top byte kept, the outgoing bits collecting in A.
;; Used to align operands for addition and by QINT.
;; In: X = zero-page address one below the mantissa (#FAC, #ARGEXP or #RESHO-1), A = minus the number of bits to
;; shift, BITS = fill byte, carry = clear
;; Out: A = extension byte holding the bits shifted out, Y = 0, carry = clear
SHIFTR:
    ADC #8
    BMI SHFTR2
    BEQ SHFTR2
    SBC #8
    TAY
    LDA FACOV
    BCS SHFTRT
SHFTR3:
    ASL 1,X
    BCC SHFTR4
    INC 1,X
SHFTR4:
    ROR 1,X
    ROR 1,X

;; Inner part of SHIFTR's bit loop, entered after the top byte has been shifted: rotates the other three mantissa
;; bytes at X+2..X+4 and A right, then loops until Y counts up to zero.
;; In: X = mantissa base as for SHIFTR, A = extension byte, Y = minus the remaining bit count, carry = bit entering
;; X+2
ROLSHF:
    ROR 2,X
    ROR 3,X
    ROR 4,X
    ROR
    INY
    BNE SHFTR3
SHFTRT:
    CLC
    RTS

;; The constant 1.0 in packed form.
FONE:
    .byte 129,0,0,0,0

;; Coefficient table for LOG's odd polynomial: a degree byte of 3 followed by four packed constants (about 0.4343,
;; 0.5766, 0.9618, 2.8854) that approximate log2((1+t)/(1-t)) in powers of t.
LOGCN2:
    .byte 3
    .byte 127,94,86,203,121
    .byte 128,19,155,11,100
    .byte 128,118,56,147,22
    .byte 130,56,170,59,32

;; The constant 0.7071 (the square root of 0.5) in packed form.
SQR05:
    .byte 128,53,4,243,52

;; The constant 1.4142 (the square root of 2) in packed form.
SQR20:
    .byte 129,53,4,243,52

;; The constant -0.5 in packed form.
NEGHLF:
    .byte 128,128,0,0,0

;; The constant ln 2 = 0.6931 in packed form.
LOG2:
    .byte 128,49,114,23,248

;; LOG function: natural logarithm of FAC1. Reports ?ILLEGAL QUANTITY ERROR if FAC1 is zero or negative. The binary
;; exponent is set aside, the mantissa m (0.5 to 1) is mapped to t = (m - 0.7071)/(m + 0.7071), the LOGCN2 polynomial
;; and -0.5 give log2(m), the exponent is added and the sum is multiplied by ln 2.
;; In: FAC1
;; Out: FAC1 = ln(FAC1)
LOG:
    JSR SIGN
    BEQ LOGERR
    BPL LOG1
LOGERR:
    JMP FCERR
LOG1:
    LDA FACEXP
    SBC #127
    PHA
    LDA #128
    STA FACEXP
    LDA #<SQR05
    LDY #>SQR05
    JSR ROMADD
    LDA #<SQR20
    LDY #>SQR20
    JSR ROMDIV
    LDA #<FONE
    LDY #>FONE
    JSR ROMSUB
    LDA #<LOGCN2
    LDY #>LOGCN2
    JSR POLYX
    LDA #<NEGHLF
    LDY #>NEGHLF
    JSR ROMADD
    PLA
    JSR FINLOG
    LDA #<LOG2
    LDY #>LOG2

;; Multiplies FAC1 by the packed number at A/Y, read in the current memory configuration (ROMUPK); used for ROM
;; constants.
;; In: A = address low, Y = address high
;; Out: FAC1 = FAC1 * constant
ROMMLT:
    JSR ROMUPK
    JMP FMULTT

;; Adds 0.5 to FAC1 (used for rounding in FOUT and in SIN).
;; Out: FAC1 = FAC1 + 0.5
FADDH:
    LDA #<FHALF
    LDY #>FHALF

;; Adds the packed number at A/Y, read in the current memory configuration, to FAC1.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant + FAC1
ROMADD:
    JSR ROMUPK
    JMP FADDT

;; Subtracts FAC1 from the packed number at A/Y, read in the current memory configuration.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant - FAC1
ROMSUB:
    JSR ROMUPK
    JMP FSUBT

;; Divides the packed number at A/Y, read in the current memory configuration, by FAC1. ?DIVISION BY ZERO ERROR if
;; FAC1 is zero.
;; In: A = address low, Y = address high
;; Out: FAC1 = constant / FAC1
ROMDIV:
    JSR ROMUPK
    JMP FDIVT

;; Multiplies FAC1 by the packed five-byte number at A/Y in RAM bank 1, unpacking it into FAC2 first.
;; In: A = address low, Y = address high
;; Out: FAC1 = product
FMULT:
    JSR CONUPK

;; Multiplies FAC1 by FAC2. A zero FAC1 returns at once. Otherwise MULDIV forms the exponent and sign, the RES bytes
;; are cleared, and each byte of FAC1 from FACOV up to FACHO is fed as a multiplier byte to MLTPLY or MLTPL1, after
;; which MOVFR normalizes the product. In -02 FACOV and FACMOH went through MLTPLY (which skips zero bytes); -04 sends
;; them through MLTPL1 as part of the -04 multiply fix (release note 17). On entry: FAC1, FAC2, ARISGN, zero flag =
;; set if FACEXP is 0.
;; Out: FAC1 = FAC1 * FAC2
FMULTT:
    BNE FMULTT_MULTIPLY
    JMP MULTRT
FMULTT_MULTIPLY:
    JSR MULDIV
    LDA #0
    STA RESHO
    STA RESMOH
    STA RESMO
    STA RESLO
    LDA FACOV
.if REVISION = 2
    JSR MLTPLY
.else
    JSR MLTPL1
.endif
    LDA FACLO
    JSR MLTPLY
    LDA FACMO
    JSR MLTPLY
    LDA FACMOH
.if REVISION = 2
    JSR MLTPLY
.else
    JSR MLTPL1
.endif
    LDA FACHO
    JSR MLTPL1
    JMP MOVFR

;; Multiplies FAC2 into the partial product by one multiplier byte, taking the MULSHF byte-shift shortcut when the
;; byte is zero. -02 set carry before that shortcut so the shift was always exactly eight bits (its fix for the old
;; double-zero bug), which release note 17 says gave small errors such as 2^15 = 32768.0001. -04 removed the SEC (the
;; byte is a NOP) and routes FACOV and FACMOH around this routine instead. In -04 a nine-bit shift can still happen
;; when FACLO and FACMO are both zero, an error of under one unit in the last mantissa bit.
;; In: A = multiplier byte, carry (used by MULSHF when A = 0)
MLTPLY:
    BNE MLTPL1
.if REVISION = 2
    SEC
.else
    NOP
.endif
    JMP MULSHF

;; Multiplies FAC2 into the partial product by one multiplier byte bit by bit: for each of the eight bits it adds
;; FAC2's mantissa to RESHO..RESLO when the bit is set, then shifts the product and FACOV right.
;; In: A = multiplier byte
;; Out: carry = set
MLTPL1:
    LSR
    ORA #$80
MLTPL2:
    TAY
    BCC MLTPL3
    CLC
    LDA RESLO
    ADC ARGLO
    STA RESLO
    LDA RESMO
    ADC ARGMO
    STA RESMO
    LDA RESMOH
    ADC ARGMOH
    STA RESMOH
    LDA RESHO
    ADC ARGHO
    STA RESHO
MLTPL3:
    ROR RESHO
    ROR RESMOH
    ROR RESMO
    ROR RESLO
    ROR FACOV
    TYA
    LSR
    BNE MLTPL2

;; Return point of the multiply routines.
MULTRT:
    RTS

;; Loads FAC2 with the packed five-byte number at A/Y, read with plain loads in the current memory configuration (ROM
;; constants, or RAM below the ROMs), and sets ARISGN.
;; In: A = address low, Y = address high
;; Out: FAC2 = value, ARISGN = ARGSGN xor FACSGN, A = FACEXP with the zero flag set if FAC1 is 0, Y = 0, INDEX1 =
;; address
ROMUPK:
    STA INDEX1
    STY INDEX1+1
    LDY #4
    LDA (INDEX1),Y
    STA ARGLO
    DEY
    LDA (INDEX1),Y
    STA ARGMO
    DEY
    LDA (INDEX1),Y
    STA ARGMOH
    DEY
    LDA (INDEX1),Y
    STA ARGSGN
    EOR FACSGN
    STA ARISGN
    LDA ARGSGN
    ORA #$80
    STA ARGHO
    DEY
    LDA (INDEX1),Y
    STA ARGEXP
    LDA FACEXP
    RTS

;; Like ROMUPK but reads the number from RAM bank 1 (where BASIC keeps variables) through INDIN1_RAM1, saving and
;; restoring the MMU configuration around the reads.
;; In: A = address low, Y = address high
;; Out: FAC2 = value, ARISGN = ARGSGN xor FACSGN, A = FACEXP with the zero flag set if FAC1 is 0, Y = 0, INDEX1 =
;; address
CONUPK:
    STA INDEX1
    STY INDEX1+1
    LDA MMU_CONFIG_REG
    PHA
    LDY #4
    JSR INDIN1_RAM1
    STA ARGLO
    DEY
    JSR INDIN1_RAM1
    STA ARGMO
    DEY
    JSR INDIN1_RAM1
    STA ARGMOH
    DEY
    JSR INDIN1_RAM1
    STA ARGSGN
    EOR FACSGN
    STA ARISGN
    LDA ARGSGN
    ORA #128
    STA ARGHO
    DEY
    JSR INDIN1_RAM1
    STA ARGEXP
    PLA
    STA MMU_CONFIG_REG
    LDA FACEXP
    RTS

;; Forms the exponent of a product or quotient: adds ARGEXP to FACEXP and removes the bias (FDIVT negates FACEXP
;; first), and sets FACSGN from ARISGN. If FAC2 is zero or the exponent underflows it drops its caller's return
;; address and jumps to ZEROFC, so FAC1 = 0 goes straight back to whoever called the multiply or divide. ?OVERFLOW
;; ERROR if the exponent is too large.
;; In: FACEXP, ARGEXP, ARISGN
;; On exit: FACEXP, FACSGN set.
MULDIV:
    LDA ARGEXP

;; MULDIV with the exponent to add supplied in A instead of ARGEXP; EXP uses it to scale its result by a power of two.
;; In: A = biased exponent to add, zero flag = set if A is 0, ARISGN
;; On exit: As MULDIV.
MLDEXP:
    BEQ ZEREMV
    CLC
    ADC FACEXP
    BCC TRYOFF
    BMI GOOVER
    CLC
    .byte $2C
TRYOFF:
    BPL ZEREMV
    ADC #128
    STA FACEXP
    BNE TRYOFF_SET_SIGN
    JMP ZEROML
TRYOFF_SET_SIGN:
    LDA ARISGN
    STA FACSGN
    RTS

;; Handles an exponent that is too large in EXP: a positive argument gives ?OVERFLOW ERROR, a negative one drops the
;; caller's return address and returns zero through ZEROFC.
;; In: FACSGN
MLDVEX:
    LDA FACSGN
    EOR #255
    BMI GOOVER
ZEREMV:
    PLA
    PLA
    JMP ZEROFC
GOOVER:
    JMP OVERR

;; Multiplies FAC1 by ten: FAC1 is rounded and copied to FAC2, FAC2's exponent is raised by two (four times FAC1),
;; FAC1 is added and the sum doubled. ?OVERFLOW ERROR if the result is too large.
;; In: FAC1
;; Out: FAC1 = FAC1 * 10, FAC2 = copy of the original
MUL10:
    JSR MOVAF
    TAX
    BEQ MUL10R
    CLC
    ADC #2
    BCS GOOVER

;; Second half of MUL10, entered with a different exponent for FAC2: adds FAC2 (with exponent A) to FAC1 and doubles
;; the sum. Assigning TI$ enters with A = FACEXP + 1 to multiply by six.
;; In: A = exponent for FAC2, FAC2 = copy of FAC1
;; Out: FAC1
FINML6:
    LDX #0
    STX ARISGN
    JSR FADDC
    INC FACEXP
    BEQ GOOVER
MUL10R:
    RTS

;; The constant 10 in packed form.
TENC:
    .byte 132,32,0,0,0

;; Reports ?DIVISION BY ZERO ERROR.
DOVERR:
    LDX #ERRDVO
    JMP ERROR

;; Divides FAC1 by ten. The result sign comes from ARISGN, which is set to 0, so the result is always positive; FIN
;; and FOUT use it only on magnitudes.
;; In: FAC1
;; Out: FAC1 = |FAC1| / 10
DIV10:
    JSR MOVAF
    LDA #<TENC
    LDY #>TENC
    LDX #0

;; Loads FAC1 with the packed number at A/Y (current memory configuration) and divides FAC2 by it. SIN uses it to
;; divide by 2*pi.
;; In: A = address low, Y = address high, X = value for ARISGN (the result sign), FAC2 = dividend
;; Out: FAC1 = FAC2 / constant
FDIVF:
    STX ARISGN
    JSR MOVFM
    JMP FDIVT

;; Divides the packed five-byte number at A/Y in RAM bank 1 by FAC1. ?DIVISION BY ZERO ERROR if FAC1 is zero.
;; In: A = address low, Y = address high
;; Out: FAC1 = memory / FAC1
FDIV:
    JSR CONUPK

;; Divides FAC2 by FAC1 by long division of the mantissas (FAC1 is rounded first). ?DIVISION BY ZERO ERROR if FAC1 is
;; zero, ?OVERFLOW ERROR if the quotient is too large.
;; In: FAC1 = divisor, FAC2 = dividend, ARISGN, zero flag = set if FACEXP is 0
;; Out: FAC1 = FAC2 / FAC1
FDIVT:
    BEQ DOVERR
    JSR ROUND
    LDA #0
    SEC
    SBC FACEXP
    STA FACEXP
    JSR MULDIV
    INC FACEXP
    BEQ GOOVER
    LDX #$FC
    LDA #1
DIVIDE:
    LDY ARGHO
    CPY FACHO
    BNE SAVQUO
    LDY ARGMOH
    CPY FACMOH
    BNE SAVQUO
    LDY ARGMO
    CPY FACMO
    BNE SAVQUO
    LDY ARGLO
    CPY FACLO
SAVQUO:
    PHP
    ROL
    BCC QSHFT
    INX
    STA RESLO,X
    BEQ LD100
    BPL DIVNRM
    LDA #1
QSHFT:
    PLP
    BCS DIVSUB

;; Long-division step: shifts FAC2's mantissa left one bit and goes on to the next quotient bit.
SHFARG:
    ASL ARGLO
    ROL ARGMO
    ROL ARGMOH
    ROL ARGHO
    BCS SAVQUO
    BMI DIVIDE
    BPL SAVQUO
DIVSUB:
    TAY
    LDA ARGLO
    SBC FACLO
    STA ARGLO
    LDA ARGMO
    SBC FACMO
    STA ARGMO
    LDA ARGMOH
    SBC FACMOH
    STA ARGMOH
    LDA ARGHO
    SBC FACHO
    STA ARGHO
    TYA
    JMP SHFARG
LD100:
    LDA #64
    BNE QSHFT
DIVNRM:
    ASL
    ASL
    ASL
    ASL
    ASL
    ASL
    STA FACOV
    PLP

;; Moves the product or quotient in RESHO..RESLO into FAC1's mantissa and normalizes it.
;; Out: FAC1
MOVFR:
    LDA RESHO
    STA FACHO
    LDA RESMOH
    STA FACMOH
    LDA RESMO
    STA FACMO
    LDA RESLO
    STA FACLO
    JMP NORMAL

;; Loads FAC1 from the packed five-byte number at A/Y, read with plain loads in the current memory configuration, and
;; clears FACOV.
;; In: A = address low, Y = address high
;; Out: FAC1 = value, Y = 0, zero flag = set if the value is 0, INDEX1 = address
MOVFM:
    STA INDEX1
    STY INDEX1+1
    LDY #4
    LDA (INDEX1),Y
    STA FACLO
    DEY
    LDA (INDEX1),Y
    STA FACMO
    DEY
    LDA (INDEX1),Y
    STA FACMOH
    DEY
    LDA (INDEX1),Y
    STA FACSGN
    ORA #128
    STA FACHO
    DEY
    LDA (INDEX1),Y
    STA FACEXP
    STY FACOV
    RTS

;; Rounds FAC1 and stores it packed in TEMPF2.
;; Out: Y = 0
MOV2F:
    LDX #TEMPF2
    .byte $2C

;; Rounds FAC1 and stores it packed in TEMPF1.
;; Out: Y = 0
MOV1F:
    LDX #TEMPF1
    LDY #0

;; Rounds FAC1 and stores it in packed five-byte form at X/Y in the current memory configuration, then clears FACOV.
;; In: X = address low, Y = address high
;; Out: Y = 0, INDEX1 = address
MOVMF:
    JSR ROUND
    STX INDEX1
    STY INDEX1+1
    LDY #4
    LDA FACLO
    STA (INDEX),Y
    DEY
    LDA FACMO
    STA (INDEX),Y
    DEY
    LDA FACMOH
    STA (INDEX),Y
    DEY
    LDA FACSGN
    ORA #127
    AND FACHO
    STA (INDEX),Y
    DEY
    LDA FACEXP
    STA (INDEX),Y
    STY FACOV
    RTS

;; Copies FAC2 into FAC1, sign included, and clears FACOV.
;; Out: X = 0
MOVFA:
    LDA ARGSGN

;; Copies FAC2's exponent and mantissa into FAC1 with the sign given in A, and clears FACOV.
;; In: A = new FACSGN
;; Out: X = 0
MOVFA1:
    STA FACSGN
    LDX #5
MOVFA1_COPY_LOOP:
    LDA ARGEXP-1,X
    STA FACEXP-1,X
    DEX
    BNE MOVFA1_COPY_LOOP
    STX FACOV
    RTS

;; Rounds FAC1 and copies it, sign included, into FAC2, then clears FACOV.
;; Out: A = FACEXP, X = 0
MOVAF:
    JSR ROUND

;; Copies FAC1 into FAC2 without rounding, and clears FACOV.
;; Out: A = FACEXP, X = 0
MOVEF:
    LDX #6
MOVAFL:
    LDA FACEXP-1,X
    STA ARGEXP-1,X
    DEX
    BNE MOVAFL
    STX FACOV
MOVRTS:
    RTS

;; Rounds FAC1 by its rounding byte: if FAC1 is non-zero and bit 7 of FACOV is set, the mantissa is incremented (and
;; renormalized if it overflows). FACOV is shifted in the process.
ROUND:
    LDA FACEXP
    BEQ MOVRTS
    ASL FACOV
    BCC MOVRTS

;; Adds one to FAC1's mantissa and, if it wraps, shifts it right and bumps the exponent. EXP enters here to round.
INCRND:
    JSR INCFAC
    BNE MOVRTS
    JMP RNDSHF

;; Gives the sign of FAC1.
;; Out: A = 0 for zero, 1 for positive, $FF for negative (zero and negative flags to match)
SIGN:
    LDA FACEXP
    BEQ SIGNRT
FCSIGN:
    LDA FACSGN

;; Converts bit 7 of A into a sign result.
;; In: A = byte whose bit 7 is the sign
;; Out: A = 1 if bit 7 was clear, $FF if set
FCOMPS:
    ROL
    LDA #$FF
    BCS SIGNRT
    LDA #1
SIGNRT:
    RTS

;; SGN function: FAC1 becomes -1, 0 or 1.
;; In: FAC1
;; Out: FAC1
SGN:
    JSR SIGN

;; Converts the signed byte in A to floating point in FAC1.
;; In: A = value (-128 to 127)
;; Out: FAC1
FLOAT:
    STA FACHO
    LDA #0
    STA FACHO+1
    LDX #136

;; Converts the signed 16-bit integer in FACHO (high) and FACHO+1 (low) to floating point. GIVAYF jumps here.
;; In: FACHO, FACHO+1, X = exponent (#144 for a 16-bit integer)
;; Out: FAC1
FLOATS:
    LDA FACHO
    EOR #255
    ROL

;; Converts the integer in FACHO (high) and FACHO+1 (low) to floating point, clearing the two lower mantissa bytes;
;; the carry says whether it is unsigned or a two's-complement negative.
;; In: FACHO, FACHO+1, X = exponent (#144 for a 16-bit integer), carry = set for a positive value, clear for a
;; negative one
;; Out: FAC1
FLOATC:
    LDA #0
    STA FACLO
    STA FACMO

;; Converts a mantissa already in FACHO..FACLO to floating point with the exponent in X; the TI function uses it with
;; X = 160 for the jiffy count.
;; In: FACHO..FACLO, X = exponent, A = value for FACOV and FACSGN (0), carry = as FADFLT
;; Out: FAC1
FLOATB:
    STX FACEXP
    STA FACOV
    STA FACSGN
    JMP FADFLT

;; ABS function: clears the sign bit of FACSGN.
;; Out: FAC1 = |FAC1|
ABS:
    LSR FACSGN
    RTS

;; Compares FAC1 with the packed number at A/Y, read with plain loads in the current memory configuration (M128 says
;; bank 1, which is not what the code does). FAC1's rounding byte takes part in the last-byte comparison.
;; In: A = address low, Y = address high
;; Out: A = 0 if equal, 1 if FAC1 is greater, $FF if FAC1 is less (zero and negative flags to match)
FCOMP:
    STA INDEX2
    STY INDEX2+1
    LDY #0
    LDA (INDEX2),Y
    INY
    TAX
    BEQ SIGN
    LDA (INDEX2),Y
    EOR FACSGN
    BMI FCSIGN
    CPX FACEXP
    BNE FCOMPC
    LDA (INDEX2),Y
    ORA #128
    CMP FACHO
    BNE FCOMPC
    INY
    LDA (INDEX2),Y
    CMP FACMOH
    BNE FCOMPC
    INY
    LDA (INDEX2),Y
    CMP FACMO
    BNE FCOMPC
    INY
    LDA #127
    CMP FACOV
    LDA (INDEX2),Y
    SBC FACLO
    BEQ QINTRT
FCOMPC:
    LDA FACSGN
    BCC FCOMPD
    EOR #255
FCOMPD:
    JMP FCOMPS

;; Converts FAC1 to a 32-bit two's-complement integer in FACHO..FACLO (FACHO most significant), rounding down toward
;; minus infinity; FACEXP is left as it was. No range check is made.
;; In: FAC1
;; Out: FACHO..FACLO = integer (BITS = 0 too, except for a zero FAC1)
QINT:
    LDA FACEXP
    BEQ CLRFAC
    SEC
    SBC #$A0
    BIT FACSGN
    BPL QISHFT
    TAX
    LDA #255
    STA BITS
    JSR NEGFCH
    TXA
QISHFT:
    LDX #FAC
    CMP #$F9
    BPL QINT1
    JSR SHIFTR
    STY BITS
QINTRT:
    RTS
QINT1:
    TAY
    LDA FACSGN
    AND #128
    LSR FACHO
    ORA FACHO
    STA FACHO
    JSR ROLSHF
    STY BITS
    RTS

;; INT function: replaces FAC1 by the largest whole number not above it. Values of 2^31 and up are already whole and
;; are left alone. The routine calls ROUND_QINT (which rounds by FACOV before QINT, the fix for INT(.9+.1) giving 0)
;; and floats the integer back.
;; In: FAC1
;; Out: FAC1, INTEGR = low byte of the integer
INT:
    LDA FACEXP
    CMP #$A0
    BCS INTRTS
    JSR ROUND_QINT
    STY FACOV
    LDA FACSGN
    STY FACSGN
    EOR #128
    ROL
    LDA #152+8
    STA FACEXP
    LDA FACLO
    STA INTEGR
    JMP FADFLT

;; Fills FAC1's four mantissa bytes with A (QINT uses it to give integer 0 for a zero FAC1).
;; In: A = fill value
;; Out: Y = A
CLRFAC:
    STA FACHO
    STA FACMOH
    STA FACMO
    STA FACLO
    TAY
INTRTS:
    RTS

;; Converts the decimal number text that starts with A into FAC1, reading further characters either through CHRGET or,
;; for VAL, from RAM bank 1 at INDEX1. It accepts a leading + or -, digits, one decimal point and an E exponent with
;; an optional sign (as a character or as the plus and minus tokens). ?OVERFLOW ERROR for an exponent of 100 or more
;; (a negative one that large just gives 0).
;; In: A = first character, carry = clear if it is a digit (as CHRGET returns), X = 0 to read program text through
;; CHRGET or non-zero to read bank 1 at INDEX1
;; Out: FAC1 = value
FIN:
    STX FIN_BANK
    LDY #0
    LDX #$0A
FIN_CLEAR_WORK:
    STY DECCNT,X
    DEX
    BPL FIN_CLEAR_WORK
    BCC FINDGQ
    CMP #'-'
    BNE QPLUS
    STX SGNFLG
    BEQ FINC
QPLUS:
    CMP #'+'
    BNE FIN1

;; FIN's loop head: fetches the next character and dispatches on digit, point or E.
FINC:
    JSR FIN_CHRGET
FINDGQ:
    BCC FINDIG
FIN1:
    CMP #'.'
    BEQ FINDP
    CMP #'E'
    BNE FINE
    JSR FIN_CHRGET
    BCC FNEDG1
    CMP #MINUTK
    BEQ FINEC1
    CMP #'-'
    BEQ FINEC1
    CMP #PLUSTK
    BEQ FINEC
    CMP #'+'
    BEQ FINEC
    BNE FINEC2
FINEC1:
    ROR EXPSGN

;; Fetches the next exponent character in FIN.
FINEC:
    JSR FIN_CHRGET
FNEDG1:
    BCC FINEDG
FINEC2:
    BIT EXPSGN
    BPL FINE
    LDA #0
    SEC
    SBC TENEXP
    JMP FINE1
FINDP:
    ROR DPTFLG
    BIT DPTFLG
    BVC FINC
FINE:
    LDA TENEXP

;; FIN's finish: scales FAC1 by ten to the power (exponent minus digits after the point) with MUL10 or DIV10, then
;; applies a leading minus sign.
;; In: A = decimal exponent from the E part
FINE1:
    SEC
    SBC DECCNT
    STA TENEXP
    BEQ FINQNG
    BPL FINMUL
FINDIV:
    JSR DIV10
    INC TENEXP
    BNE FINDIV
    BEQ FINQNG
FINMUL:
    JSR MUL10
    DEC TENEXP
    BNE FINMUL
FINQNG:
    LDA SGNFLG
    BMI NEGXQS
    RTS
NEGXQS:
    JMP NEGOP
FINDIG:
    PHA
    BIT DPTFLG
    BPL FINDG1
    INC DECCNT
FINDG1:
    JSR MUL10
    PLA
    SEC
    SBC #'0'
    JSR FINLOG
    JMP FINC

;; Adds the signed byte in A to FAC1. FIN uses it to add each digit, LOG to add the binary exponent.
;; In: A = signed value
;; Out: FAC1 = FAC1 + A
FINLOG:
    PHA
    JSR MOVAF
    PLA
    JSR FLOAT
    LDA ARGSGN
    EOR FACSGN
    STA ARISGN
    LDX FACEXP
    JMP FADDT
FINEDG:
    LDA TENEXP
    CMP #10
    BCC MLEX10
    LDA #100
    BIT EXPSGN
    BMI MLEXMI
    JMP OVERR
MLEX10:
    ASL
    ASL
    CLC
    ADC TENEXP
    ASL
    CLC
    LDY #0
    STA SYNTMP
    LDA FIN_BANK
    BNE MLEX10_DIGIT_BANK1
    JSR INDTXT
    JMP MLEX10_ADD_DIGIT
MLEX10_DIGIT_BANK1:
    JSR INDIN1_RAM1
MLEX10_ADD_DIGIT:
    ADC SYNTMP
    SEC
    SBC #'0'
MLEXMI:
    STA TENEXP
    JMP FINEC

;; Fetches FIN's next character with CHRGET's conventions: through CHRGET when FIN_BANK is 0, otherwise by advancing
;; INDEX1 and reading RAM bank 1, skipping spaces.
;; In: FIN_BANK, INDEX1
;; Out: A = character, carry = clear for a digit, zero = set for a colon or zero byte
FIN_CHRGET:
    LDA FIN_BANK
    BNE FIN_CHRGET_1
    JMP CHRGET
FIN_CHRGET_1:
    INC INDEX1
    BNE FIN_CHRGET_2
    INC INDEX1+1

;; Reads the character at INDEX1 in RAM bank 1 without advancing and classifies it like CHRGET (skipping spaces). VAL
;; enters here to get the first character before calling FIN.
;; In: INDEX1
;; Out: A = character, carry = clear for a digit, zero = set for a colon or zero byte
FIN_CHRGET_2:
    LDY #0
    JSR INDIN1_RAM1
    CMP #':'
    BCS FIN_CHRGET_DONE
    CMP #' '
    BEQ FIN_CHRGET_1
    SEC
    SBC #'0'
    SEC
    SBC #$D0
FIN_CHRGET_DONE:
    RTS

;; The constant 99999999.9 in packed form (FOUT's lower bound for nine-digit scaling).
N0999:
    .byte $9B,$3E,$BC,$1F,$FD

;; The constant 999999999.25 in packed form (FOUT's upper bound for nine-digit scaling).
N9999:
    .byte $9E,$6E,$6B,$27,$FD

;; The constant 1E9 in packed form; FOUT multiplies numbers below 1 by it first.
NMIL:
    .byte $9E,$6E,$6B,$28,$00

;; Prints " IN " and then the current line number, for error and BREAK messages.
;; In: CURLIN
INPRT:
    JSR K_PRIMM
    .byte " IN ",0

;; Prints the current line number CURLIN.
;; In: CURLIN
CURPRT:
    LDA CURLIN+1
    LDX CURLIN

;; Prints an unsigned 16-bit integer, such as a line number. FOUTC is entered with Y = 0, so the sign position falls
;; just below FBUFFR and the number is printed without a leading space.
;; In: A = high byte, X = low byte
LINPRT:
    STA FACHO
    STX FACHO+1
    LDX #144
    SEC
    JSR FLOATC
    JSR FOUTC
    JMP STROUT

;; Converts FAC1 to text in FBUFFR ($0100), ending in a zero byte: a leading space or minus sign, then up to nine
;; significant digits, in fixed notation or with an E exponent when outside the range 0.01 to 999999999. FAC1 is
;; destroyed.
;; In: FAC1
;; Out: A = address low, Y = address high of the text (FBUFFR)
FOUT:
    LDY #1

;; FOUT with the position of the sign character chosen by the caller: the sign goes at FBUFFR-1+Y and the digits
;; follow. STR$ and LINPRT use Y = 0.
;; In: Y = sign position + 1, FAC1
;; Out: A = address low, Y = address high of the text
FOUTC:
    LDA #' '
    BIT FACSGN
    BPL FOUT1
    LDA #'-'
FOUT1:
    STA a:FBUFFR-1,Y
    STA FACSGN
    STY FBUFPT
    INY
    LDA #'0'
    LDX FACEXP
    BNE *+5
    JMP FOUT19
    LDA #0
    CPX #128
    BEQ FOUT37
    BCS FOUT7
FOUT37:
    LDA #<NMIL
    LDY #>NMIL
    JSR ROMMLT
    LDA #$F7
FOUT7:
    STA DECCNT
FOUT4:
    LDA #<N9999
    LDY #>N9999
    JSR FCOMP
    BEQ BIGGES
    BPL FOUT9
FOUT3:
    LDA #<N0999
    LDY #>N0999
    JSR FCOMP
    BEQ FOUT38
    BPL FOUT5
FOUT38:
    JSR MUL10
    DEC DECCNT
    BNE FOUT3
FOUT9:
    JSR DIV10
    INC DECCNT
    BNE FOUT4
FOUT5:
    JSR FADDH
BIGGES:
    JSR QINT
    LDX #1
    LDA DECCNT
    CLC
    ADC #$0A
    BMI FOUTPI
    CMP #$0B
    BCS FOUT6
    ADC #$FF
    TAX
    LDA #2
FOUTPI:
    SEC
FOUT6:
    SBC #2
    STA TENEXP
    STX DECCNT
    TXA
    BEQ FOUT39
    BPL FOUT8
FOUT39:
    LDY FBUFPT
    LDA #'.'
    INY
    STA a:FBUFFR-1,Y
    TXA
    BEQ FOUT16
    LDA #'0'
    INY
    STA a:FBUFFR-1,Y
FOUT16:
    STY FBUFPT
FOUT8:
    LDY #0

;; Entry into FOUT's digit loop used by the TI$ variable: converts the integer in FAC1 to digits using the time part
;; of FOUTBL (from FDCEND), giving hours, minutes and seconds as six digits.
;; In: FAC1 = integer from QINT, Y = FDCEND-FOUTBL, DECCNT, TENEXP, FBUFPT set by the caller
FOUTIM:
    LDX #128
FOUT2:
    LDA FACLO
    CLC
    ADC FOUTBL+3,Y
    STA FACLO
    LDA FACMO
    ADC FOUTBL+2,Y
    STA FACMO
    LDA FACMOH
    ADC FOUTBL+1,Y
    STA FACMOH
    LDA FACHO
    ADC FOUTBL,Y
    STA FACHO
    INX
    BCS FOUT41
    BPL FOUT2
    BMI FOUT40
FOUT41:
    BMI FOUT2
FOUT40:
    TXA
    BCC FOUTYP
    EOR #255
    ADC #10
FOUTYP:
    ADC #47
    INY
    INY
    INY
    INY
    STY FDECPT
    LDY FBUFPT
    INY
    TAX
    AND #127
    STA a:FBUFFR-1,Y
    DEC DECCNT
    BNE STXBUF
    LDA #'.'
    INY
    STA a:FBUFFR-1,Y
STXBUF:
    STY FBUFPT
    LDY FDECPT
    TXA
    EOR #255
    AND #128
    TAX
    CPY #FDCEND-FOUTBL
    BEQ FOULDY
    CPY #TIMEND-FOUTBL
    BNE FOUT2
FOULDY:
    LDY FBUFPT
FOUT11:
    LDA a:FBUFFR-1,Y
    DEY
    CMP #'0'
    BEQ FOUT11
    CMP #'.'
    BEQ FOUT12
    INY
FOUT12:
    LDA #'+'
    LDX TENEXP
    BEQ FOUT17
    BPL FOUT14
    LDA #0
    SEC
    SBC TENEXP
    TAX
    LDA #'-'
FOUT14:
    STA FBUFFR+1,Y
    LDA #'E'
    STA FBUFFR,Y
    TXA
    LDX #47
    SEC
FOUT15:
    INX
    SBC #10
    BCS FOUT15
    ADC #58
    STA FBUFFR+3,Y
    TXA
    STA FBUFFR+2,Y
    LDA #0
    STA FBUFFR+4,Y
    BEQ FOUT20

;; FOUT's case for a zero FAC1: stores "0" and ends the text.
FOUT19:
    STA a:FBUFFR-1,Y
FOUT17:
    LDA #0
    STA FBUFFR,Y
FOUT20:
    LDA #<FBUFFR
    LDY #>FBUFFR
    RTS

;; The constant 0.5 in packed form.
FHALF:
    .byte 128,0,0,0,0

;; FOUT's table of 32-bit signed powers of ten with alternating signs (-10^8, 10^7 down to -1), used to extract digits
;; by repeated addition, followed (at FDCEND) by the time table.
FOUTBL:
    .byte 250,10,31,0
    .byte 0,152,150,128
    .byte 255,240,189,192
    .byte 0,1,134,160
    .byte 255,255,216,240
    .byte 0,0,3,232
    .byte 255,255,255,156
    .byte 0,0,0,10
    .byte 255,255,255,255

;; Time-of-day digit table used for TI$: -2160000, 216000, -36000, 3600, -600, 60 (jiffies per ten hours, hour, ten
;; minutes, minute, ten seconds, second). Also marks the end of the decimal table.
FDCEND:
    .byte 255,223,10,128
    .byte 0,3,75,192
    .byte 255,255,115,96
    .byte 0,0,14,16
    .byte 255,255,253,168
    .byte 0,0,0,60

;; Marks the end of the time table.
TIMEND:

;; SQR function: square root of FAC1, computed as FAC1 raised to 0.5 through FPWR. A negative argument gives ?ILLEGAL
;; QUANTITY ERROR from LOG.
;; In: FAC1
;; Out: FAC1
SQR:
    JSR MOVAF
    LDA #<FHALF
    LDY #>FHALF

;; Raises FAC2 to the power of the packed number at A/Y (loaded into FAC1 in the current memory configuration).
;; In: A = address low, Y = address high, FAC2 = base
;; Out: FAC1
FPWR:
    JSR MOVFM

;; The ^ operator: raises FAC2 to the power FAC1 as EXP(LOG(base) * exponent). A zero exponent gives 1 and a zero base
;; gives 0 (also for negative exponents). A negative base is allowed only with a whole-number exponent, the sign then
;; following its parity; otherwise ?ILLEGAL QUANTITY ERROR. Uses TEMPF3.
;; In: FAC1 = exponent, FAC2 = base, zero flag = set if FACEXP is 0
;; Out: FAC1
FPWRT:
    BEQ EXP
    LDA ARGEXP
    BNE FPWRT1
    JMP ZEROF1
FPWRT1:
    LDX #<TEMPF3
    LDY #>TEMPF3
    JSR MOVMF
    LDA ARGSGN
    BPL FPWR1
    JSR INT
    LDA #<TEMPF3
    LDY #>TEMPF3
    JSR FCOMP
    BNE FPWR1
    TYA
    LDY INTEGR
FPWR1:
    JSR MOVFA1
    TYA
    PHA
    JSR LOG
    LDA #<TEMPF3
    LDY #>TEMPF3
    JSR FMULT
    JSR EXP
    PLA
    LSR
    BCC NEGRTS

;; Unary minus: flips the sign of FAC1 unless it is zero.
NEGOP:
    LDA FACEXP
    BEQ NEGRTS
    LDA FACSGN
    EOR #255
    STA FACSGN
NEGRTS:
    RTS

;; The constant 1/ln 2 = 1.4427 in packed form.
LOGEB2:
    .byte 129,56,170,59,41

;; Coefficient table for EXP's polynomial: a degree byte of 7 followed by eight packed constants (about 2.1E-5 up to
;; 0.6931 and 1) approximating 2 to a fractional power.
EXPCON:
    .byte 7
    .byte 113,52,88,62,86
    .byte 116,22,126,179,27
    .byte 119,47,238,227,133
    .byte 122,29,132,28,42
    .byte 124,99,89,88,10
    .byte 126,117,253,231,198
    .byte 128,49,114,24,16
    .byte 129,0,0,0,0

;; EXP function: e to the power FAC1. FAC1 is multiplied by 1/ln 2, split into a whole part and a fraction, the EXPCON
;; polynomial gives 2 to the fraction, and the whole part is added to the exponent through MLDEXP. Too large an
;; argument gives ?OVERFLOW ERROR; a very negative one gives 0. Uses FAC2 and OLDOV.
;; In: FAC1
;; Out: FAC1
EXP:
    LDA #<LOGEB2
    LDY #>LOGEB2
    JSR ROMMLT
    LDA FACOV
    ADC #80
    BCC STOLD
    JSR INCRND
STOLD:
    STA OLDOV
    JSR MOVEF
    LDA FACEXP
    CMP #136
    BCC EXP1
GOMLDV:
    JSR MLDVEX
EXP1:
    JSR INT
    LDA INTEGR
    CLC
    ADC #129
    BEQ GOMLDV
    SEC
    SBC #1
    PHA
    LDX #5
SWAPLP:
    LDA ARGEXP,X
    LDY FACEXP,X
    STA FACEXP,X
    STY ARGEXP,X
    DEX
    BPL SWAPLP
    LDA OLDOV
    STA FACOV
    JSR FSUBT
    JSR NEGOP
    LDA #<EXPCON
    LDY #>EXPCON
    JSR POLY
    LDA #0
    STA ARISGN
    PLA
    JSR MLDEXP
    RTS

;; Evaluates an odd polynomial x*P(x^2) for x in FAC1 with the coefficient table at A/Y (degree byte, then packed
;; constants from the highest power down). Uses TEMPF1 for x and TEMPF2 for x^2.
;; In: A = table address low, Y = table address high, FAC1 = x
;; Out: FAC1
POLYX:
    STA POLYPT
    STY POLYPT+1
    JSR MOV1F
    LDA #TEMPF1
    JSR FMULT
    JSR POLY1
    LDA #<TEMPF1
    LDY #>TEMPF1
    JMP FMULT

;; Evaluates the polynomial whose table is at A/Y for x in FAC1 by Horner's rule; the table holds a degree byte n and
;; then n+1 packed constants, highest power first. Uses TEMPF2, POLYPT and DEGREE.
;; In: A = table address low, Y = table address high, FAC1 = x
;; Out: FAC1
POLY:
    STA POLYPT
    STY POLYPT+1

;; POLY with the table address already in POLYPT.
;; In: POLYPT, FAC1 = x
;; Out: FAC1
POLY1:
    JSR MOV2F
    LDA (POLYPT),Y
    STA DEGREE
    LDY POLYPT
    INY
    TYA
    BNE POLY3
    INC POLYPT+1
POLY3:
    STA POLYPT
    LDY POLYPT+1
POLY2:
    JSR ROMMLT
    LDA POLYPT
    LDY POLYPT+1
    CLC
    ADC #5
    BCC POLY4
    INY
POLY4:
    STA POLYPT
    STY POLYPT+1
    JSR ROMADD
    LDA #<TEMPF2
    LDY #>TEMPF2
    DEC DEGREE
    BNE POLY2
    RTS

;; Turns a Kernal error return into a BASIC error: A = 0 becomes BREAK, any other value is used as the error number.
;; In: A = Kernal error code
EREXIT:
    TAX
    BNE EREXIY

;; Reports BREAK (the STOP key was pressed during a Kernal call).
BREAK_EXIT:
    LDX #ERBRK

;; Jumps to ERROR with the error number in X.
;; In: X = error number
EREXIY:
    JMP ERROR

;; Calls the Kernal OPEN with the I/O block mapped in.
;; Out: carry = set on error, A = Kernal error code
K_OPEN:
    JSR PUT_IO_IN_MAP
    JSR _OPEN
    RTS

;; Sends A to the current output channel through BSOUT; a Kernal error becomes a BASIC error.
;; In: A = character
OUTCH:
    JSR K_BSOUT
    BCS EREXIT
    RTS

;; Reads a character from the current input channel through BASIN; a Kernal error becomes a BASIC error.
;; Out: A = character
INCHR:
    JSR K_BASIN
    BCS EREXIT
    RTS

;; Makes logical file X the output channel (CHKOUT) and clears DS$ for disk devices; an error becomes a BASIC error. A
;; is preserved when there is no error.
;; In: X = logical file number
COOUT:
    PHA
    JSR PUT_IO_IN_MAP
    JSR _CHKOUT
    JSR DSCHK
    TAX
    PLA
    BCC COOUT_OK
    TXA
    BCS EREXIT
COOUT_OK:
    RTS

;; Makes logical file X the input channel (CHKIN) and clears DS$ for disk devices; an error becomes a BASIC error.
;; In: X = logical file number
COIN:
    JSR PUT_IO_IN_MAP
    JSR _CHKIN
    JSR DSCHK
    BCS EREXIT
    RTS

;; Gets a character through the Kernal GETIN; if GETIN returns carry set (STOP key) it reports BREAK.
;; Out: A = character (0 if none)
CGETL:
    JSR PUT_IO_IN_MAP
    JSR _GETIN
    BCS BREAK_EXIT
    RTS

;; SAVE statement: parses the name, device and secondary address with PLSV and saves the program text from TXTTAB to
;; TEXT_TOP in bank 0.
SAVE:
    JSR PLSV

;; Saves the BASIC program with file parameters already set (DSAVE enters here).
SAVENP:
    LDX TEXT_TOP
    LDY TEXT_TOP+1
    LDA #<TXTTAB

;; Calls the Kernal SAVE with the I/O block mapped in, then checks for errors and clears DS$ for disk devices.
;; In: A = zero-page address of the start pointer, X = end address low, Y = end address high
SAVENB:
    JSR PUT_IO_IN_MAP
    JSR _SAVESP
    JSR DSCHK
    BCS EREXIT
    RTS

; VERIFY statement: as LOAD with VERCK = 1, comparing the file with the program in memory and printing OK in direct
; mode, or reporting ?VERIFY ERROR.
VERIFY:
    LDA #1
    .byte $2C

;; LOAD statement: parses parameters with PLSV and loads a program to TXTTAB. In direct mode it then prints READY,
;; relinks, clears variables and returns to the main loop; in a running program it relinks and runs the new program
;; from its start through FLOAD, keeping the variables; with bit 6 of RUNMOD set (RUN "name") it just returns. ?LOAD
;; ERROR if the status shows a problem.
LOAD:
    LDA #0
    STA VERCK
    JSR PLSV

;; Common LOAD/VERIFY code after the parameters are set; DLOAD and DVERIFY enter here.
;; In: VERCK = 0 to load, 1 to verify
CLD10:
    JSR PUT_IO_IN_MAP
    LDA VERCK
    LDX TXTTAB
    LDY TXTTAB+1
    JSR _LOADSP
    PHP
    JSR DSCHK
    PLP
    BCS JERXIT
    LDA VERCK
    BEQ CLD50
    LDX #ERVFY
    JSR K_READST
    AND #$10
    BNE CLD55
    BIT RUNMOD
    BMI CLD20
    JSR K_PRIMM
    .byte CR,"OK",CR,0
CLD20:
    RTS
CLD50:
    JSR K_READST
    AND #$FF-$40
    BEQ CLD60

;; Reports ?LOAD ERROR.
LOAD_ERROR:
    LDX #ERLOAD
CLD55:
    JMP ERROR
CLD60:
    STX TEXT_TOP
    STY TEXT_TOP+1
    BIT RUNMOD
    BMI CLD70
    BVS CLD20
    JSR REDDY
    JSR LNKPRG
    JSR RUNC
    JMP MAIN
CLD70:
    JSR STXTPT
    JSR LNKPRG
    JMP FLOAD

;; OPEN statement: parses logical file, device, secondary address and name with PAOC and opens the file.
OPEN:
    JSR PAOC
    CLC
    JSR K_OPEN
    JSR DSCHK
    BCS JERXIT
    RTS

;; CLOSE statement: parses the logical file number with PAOC and closes it (carry clear asks for a real close).
CLOSE:
    JSR PAOC
    JSR PUT_IO_IN_MAP
    LDA ANDMSK
    CLC
    JSR K_CLOSE
    JSR DSCHK
    BCC CLD20
JERXIT:
    JMP EREXIT

;; Parses the optional parameters of SAVE, LOAD and VERIFY: file name, device (default 1) and secondary address
;; (default 0), passing them to SETNAM and SETLFS. It sets the load bank to 0 and the file-name bank to 1. Missing
;; trailing parameters keep their defaults.
PLSV:
    LDA #0
    JSR K_SETNAM
    LDX #1
    LDY #0
    JSR K_SETLFS
    JSR K_SETBANK
    JSR PAOC20
    JSR PAOC15
    JSR PAOC20
    JSR PLSV7
    LDY #0
    STX ANDMSK
    JSR K_SETLFS
    JSR PAOC20
    JSR PLSV7
    TXA
    TAY
    LDX ANDMSK
    JMP K_SETLFS

;; Requires a comma followed by something, then evaluates a byte expression.
;; Out: X = value
PLSV7:
    JSR PAOC30
    JMP GETBYT

;; Returns to its caller's caller (dropping one return address) when the statement has ended, so a parser can stop at
;; the first missing parameter.
PAOC20:
    JSR CHRGOT
    BNE PAOCX
    PLA
    PLA
PAOCX:
    RTS

;; Requires a comma followed by more text, else ?SYNTAX ERROR.
PAOC30:
    JSR CHKCOM

;; Reports ?SYNTAX ERROR if the statement ends here.
;; Out: A = current character
PAOC32:
    JSR CHRGOT
    BNE PAOCX
    JMP SNERR

;; Parses OPEN and CLOSE parameters: logical file (required, kept in ANDMSK), device (default 1, kept in EORMSK),
;; secondary address (default 0, or $FF for device 3 and up) and file name, passing them to SETLFS and SETNAM with
;; both banks set for bank 0 data and bank 1 names.
PAOC:
    LDA #0
    LDX #1
    JSR K_SETBANK
    JSR K_SETNAM
    JSR PAOC32
    JSR GETBYT
    STX ANDMSK
    TXA
    LDX #1
    LDY #0
    JSR K_SETLFS
    JSR PAOC20
    JSR PLSV7
    STX EORMSK
    LDY #0
    LDA ANDMSK
    CPX #3
    BCC PAOC5
    DEY
PAOC5:
    JSR K_SETLFS
    JSR PAOC20
    JSR PLSV7
    TXA
    TAY
    LDX EORMSK
    LDA ANDMSK
    JSR K_SETLFS
    JSR PAOC20
    JSR PAOC30

;; Evaluates a string expression and passes it to SETNAM as the file name.
PAOC15:
    JSR FRMSTR
    LDX INDEX1
    LDY INDEX1+1
    JMP K_SETNAM

;; After a Kernal I/O call, clears DS$ (OLDCLR) if the current device is 4 or higher, so the disk status is read
;; afresh. The flags are also kept.
;; Keeps: A
DSCHK:
    PHP
    PHA
    LDA _FA
    CMP #4
    BCC DSCHK_DONE
    JSR OLDCLR
DSCHK_DONE:
    PLA
    PLP
    RTS

;; Calls the Kernal READST with the I/O block mapped in.
;; Out: A = status
K_READST:
    JSR PUT_IO_IN_MAP
    JMP _READST

;; Calls the Kernal SETLFS with the I/O block mapped in.
;; In: A = logical file, X = device, Y = secondary address
K_SETLFS:
    JSR PUT_IO_IN_MAP
    JMP _SETLFS

;; Calls the Kernal SETNAM with the I/O block mapped in.
;; In: A = name length, X = address low, Y = address high
K_SETNAM:
    JSR PUT_IO_IN_MAP
    JMP _SETNAM

;; Calls the Kernal BASIN with the I/O block mapped in.
;; Out: A = character, carry = set on error
K_BASIN:
    JSR PUT_IO_IN_MAP
    JMP _BASIN

;; Calls the Kernal BSOUT with the I/O block mapped in.
;; In: A = character
K_BSOUT:
    JSR PUT_IO_IN_MAP
    JMP _BSOUT

;; Calls the Kernal CLRCH with the I/O block mapped in.
K_CLRCH:
    JSR PUT_IO_IN_MAP
    JMP _CLRCH

;; Calls the Kernal CLOSE with the I/O block mapped in.
;; In: A = logical file
K_CLOSE:
    JSR PUT_IO_IN_MAP
    JMP _CLOSE

;; Calls the Kernal CLALL with the I/O block mapped in.
K_CLALL:
    JSR PUT_IO_IN_MAP
    JMP _CLALL

;; Calls the Kernal PRIMM with the I/O block mapped in; the zero-terminated text that follows the JSR is printed and
;; skipped.
K_PRIMM:
    JSR PUT_IO_IN_MAP
    JMP _PRIMM

;; Calls the Kernal SETBANK with the I/O block mapped in.
;; In: A = data bank, X = file-name bank
K_SETBANK:
    JSR PUT_IO_IN_MAP
    JMP _SET_BANK

;; Calls the editor's PLOT with ROM and RAM bank 0 mapped but not the I/O block. Setting the cursor (carry clear) on
;; the 80-column screen needs I/O, so in -02 CHAR corrupted RAM at $D600-$D601; -04 makes CHAR call CHAR_PATCH instead
;; (release note 4). SCNCLR still sets the cursor through here in both revisions.
;; In: carry = set to read the cursor position, clear to set it; X = row, Y = column
;; Out: X = row, Y = column
K_JPLOT:
    STA SW_ROM_RAM0
    JMP _JPLOT

;; Calls the Kernal STOP with the I/O block mapped in.
;; Out: zero = set if the STOP key is pressed
K_STOP:
    JSR PUT_IO_IN_MAP
    JMP _STOP

;; Allocates A bytes of string space in RAM bank 1 below FRETOP, plus two bytes after the string for its back-link,
;; which is set to (length, $FF) to mark it unused until a descriptor claims it. If there is no room it runs GARBA2
;; once and tries again, then gives ?OUT OF MEMORY ERROR.
;; In: A = length
;; Out: X = address low, Y = address high (also in FRESPC), A = length
GETSPA:
    LSR GARBFL
TRYAG2:
    TAX
    BEQ GETRTS
    PHA
    LDA FRETOP
    SEC
    SBC #2
    LDY FRETOP+1
    BCS TRYAG3
    DEY
TRYAG3:
    STA INDEX1
    STY INDEX1+1
    TXA
    EOR #$FF
    SEC
    ADC INDEX1
    BCS TRYAG4
    DEY
TRYAG4:
    CPY STREND+1
    BCC GARBAG
    BNE STRFRE
    CMP STREND
    BCC GARBAG
STRFRE:
    STA FRESPC
    STY FRESPC+1
    LDY #1
    LDA #$FF
    STA SW_ROM_RAM1
    STA (INDEX1),Y
    DEY
    PLA
    STA (INDEX1),Y
    LDX FRESPC
    LDY FRESPC+1
    STX FRETOP
    STY FRETOP+1
GETRTS:
    RTS

;; GETSPA's fallback: collects garbage and retries, or reports ?OUT OF MEMORY ERROR if a collection was already done.
GARBAG:
    LDA GARBFL
    BMI GRBG99
    JSR GARBA2
    SEC
    ROR GARBFL
    PLA
    BNE TRYAG2
GRBG99:
    JMP OMERR

;; Garbage collection of string space in RAM bank 1. Temporary strings first get back-links to their descriptors; the
;; collector then walks the strings from the top of memory (MAX_MEM_1) down to FRETOP, moving each string still in use
;; up over the unused ones and fixing its descriptor through the back-link. FRETOP is then updated. Called by GETSPA
;; (through GARBAG), FRE, REASON (the memory check) and PAINT, and through the JGARBA2 jump table entry.
;; Out: FRETOP = new bottom of string space
GARBA2:
    LDX TEMPPT
GARB1:
    CPX #TEMPST
    BEQ GARB2
    JSR SLR1
    BEQ GARB1
    TXA
    LDY #0
    STA SW_ROM_RAM1
    STA (TEMPF2),Y
    TYA
    INY
    STA (TEMPF2),Y
    BNE GARB1
GARB2:
    LDY #0
    STY HIGHDS
    LDX MAX_MEM_1
    LDY MAX_MEM_1+1
    STX GRBTOP
    STX GRBPNT
    STX FRESPC
    STY GRBTOP+1
    STY GRBPNT+1
    STY FRESPC+1
    TXA

;; GARBA2's loop over the strings, one per pass.
GLOOP:
    JSR CHKGRB
    BNE COL01
COL00A:
    DEY
    JSR INDGRB
    JSR MOVPNT
    SEC
    ROR HIGHDS
    BNE GLOOP
COL01:
    BIT HIGHDS
    BPL COL03
    LDX #0
    STX HIGHDS
    LDA #2
COL02:
    LDY #1
    JSR INDGRB
    STA (GRBTOP),Y
    DEY
    JSR INDGRB
    STA (GRBTOP),Y
    JSR INDIN1_RAM1
    TAX
    JSR MOVTOP
    STA FRESPC
    STY FRESPC+1
    TXA
    JSR MOVPNT
    TXA
    TAY
GLOP1:
    DEY
    JSR INDGRB
    STA (GRBTOP),Y
    DEX
    BNE GLOP1
    LDY #2
COL02B:
    LDA a:GRBTOP-1,Y
    STA (INDEX1),Y
    DEY
    BNE COL02B
    LDA GRBPNT
    LDY GRBPNT+1
    JSR CHKGRB
    BEQ COL00A
    BNE COL02
COL03:
    LDY #0
    JSR INDIN1_RAM1
    TAX
    JSR MOVTOP
    STA FRESPC
    STY FRESPC+1
    TXA
    JSR MOVPNT
    JMP GLOOP

;; GARBA2 step: if the scan pointer has reached FRETOP it restores the marks of the temporary strings, sets FRETOP
;; from FRESPC and returns to GARBA2's caller (dropping one return address). Otherwise it moves the pointers past the
;; next back-link and says whether that string is unused.
;; In: A = GRBPNT low, Y = GRBPNT high
;; Out: zero = set if the string is unused, else INDEX1 = address of its descriptor
CHKGRB:
    CPY FRETOP+1
    BCC CFRE4
    BNE CFRE1
    CMP FRETOP
    BEQ CFRE4
    BCC CFRE4
CFRE1:
    BIT HIGHDS
    BMI CFRE2
    LDA #2
    JSR MOVTOP
CFRE2:
    LDA #2
    JSR MOVPNT
    LDY #1
    JSR INDGRB
    CMP #$FF
    BNE CFRE3
    RTS
CFRE3:
    JSR INDGRB
    STA a:INDEX1,Y
    DEY
    BPL CFRE3
    RTS
CFRE4:
    LDX TEMPPT
CFRE4A:
    CPX #TEMPST
    BEQ CFRE4B
    JSR SLR1
    BEQ CFRE4A
    LDY #0
    STA (TEMPF2),Y
    INY
    LDA #$FF
    STA (TEMPF2),Y
    BNE CFRE4A
CFRE4B:
    PLA
    PLA
    LDA FRESPC
    LDY FRESPC+1
    STA FRETOP
    STY FRETOP+1
    RTS

;; Lowers the collector's scan pointer GRBPNT by A.
;; In: A = amount
;; Out: A = new GRBPNT low, Y = new GRBPNT high
MOVPNT:
    EOR #$FF
    SEC
    ADC GRBPNT
    LDY GRBPNT+1
    BCS MOVPNT_STORE
    DEY
MOVPNT_STORE:
    STA GRBPNT
    STY GRBPNT+1
    RTS

;; Lowers the collector's destination pointer GRBTOP by A.
;; In: A = amount
;; Out: A = new GRBTOP low, Y = new GRBTOP high
MOVTOP:
    EOR #$FF
    SEC
    ADC GRBTOP
    LDY GRBTOP+1
    BCS MOVTOP_STORE
    DEY
MOVTOP_STORE:
    STA GRBTOP
    STY GRBTOP+1
    RTS

;; Reads the temporary string descriptor below zero-page offset X and points TEMPF2 at that string's back-link (string
;; address plus length).
;; In: X = offset just past the descriptor
;; Out: X = offset of the descriptor, A = string length, zero = set if the length is 0, TEMPF2 = back-link address
SLR1:
    DEX
    LDA $00,X
    STA TEMPF2+1
    DEX
    LDA $00,X
    STA TEMPF2
    DEX
    LDA $00,X
    PHA
    CLC
    ADC TEMPF2
    STA TEMPF2
    BCC SLR2
    INC TEMPF2+1
SLR2:
    PLA
    RTS

;; COS function: computes SIN(FAC1 + pi/2).
;; In: FAC1 = angle in radians
;; Out: FAC1
COS:
    LDA #<PI2
    LDY #>PI2
    JSR ROMADD

;; SIN function: divides FAC1 by 2*pi, keeps the fractional part, folds it into the quarter turn around zero and
;; evaluates the SINCON odd polynomial. Uses FAC2, TEMPF1, TEMPF2 and TANSGN.
;; In: FAC1 = angle in radians
;; Out: FAC1
SIN:
    JSR MOVAF
    LDA #<TWOPI
    LDY #>TWOPI
    LDX ARGSGN
    JSR FDIVF
    JSR MOVAF
    JSR INT
    LDA #0
    STA ARISGN
    JSR FSUBT
    LDA #<FR4
    LDY #>FR4
    JSR ROMSUB
    LDA FACSGN
    PHA
    BPL SIN1
    JSR FADDH
    LDA FACSGN
    BMI SIN2
    LDA TANSGN
    EOR #$FF
    STA TANSGN

;; Point in SIN where the reduced argument is negated; COSC enters here.
SIN1:
    JSR NEGOP
SIN2:
    LDA #<FR4
    LDY #>FR4
    JSR ROMADD
    PLA
    BPL SIN3
    JSR NEGOP
SIN3:
    LDA #<SINCON
    LDY #>SINCON
    JMP POLYX

;; TAN function: computes the sine with SIN, then reuses the reduced argument that SIN left in TEMPF1 to get the
;; cosine through COSC, and divides. ?DIVISION BY ZERO ERROR where the cosine is exactly zero. Uses TEMPF1, TEMPF3 and
;; TANSGN.
;; In: FAC1 = angle in radians
;; Out: FAC1
TAN:
    JSR MOV1F
    LDA #0
    STA TANSGN
    JSR SIN
    LDX #<TEMPF3
    LDY #>TEMPF3
    JSR MOVMF
    LDA #<TEMPF1
    LDY #>TEMPF1
    JSR MOVFM
    LDA #0
    STA FACSGN
    LDA TANSGN
    JSR COSC
    LDA #<TEMPF3
    LDY #>TEMPF3
    JMP FDIV

;; TAN's helper: pushes A (the TANSGN flag) as SIN's saved sign and finishes SIN from SIN1, which turns the reduced
;; argument into its cosine.
;; In: A = TANSGN, FAC1 = reduced argument
COSC:
    PHA
    JMP SIN1

;; The constant pi/2 in packed form.
PI2:
    .byte 129,73,15,218,162

;; The constant 2*pi in packed form.
TWOPI:
    .byte 131,73,15,218,162

;; The constant 0.25 in packed form.
FR4:
    .byte 127,0,0,0,0

;; Coefficient table for SIN's odd polynomial in turns: a degree byte of 5 followed by six packed constants (about
;; -14.38, 42.01, -76.70, 81.61, -41.34, 2*pi).
SINCON:
    .byte 5,132,230,26,45
    .byte 27,134,40,7,251
    .byte 248,135,153,104,137
    .byte 1,135,35,53,223,225
    .byte 134,165,93,231,40,131
    .byte 73,15,218,162

;; ATN function: arctangent of FAC1 in radians. A negative argument is made positive and the sign restored at the end;
;; for an argument above 1 the reciprocal is used and the result taken from pi/2. The ATNCON odd polynomial does the
;; rest.
;; In: FAC1
;; Out: FAC1
ATN:
    LDA FACSGN
    PHA
    BPL ATN1
    JSR NEGOP
ATN1:
    LDA FACEXP
    PHA
    CMP #129
    BCC ATN2
    LDA #<FONE
    LDY #>FONE
    JSR ROMDIV
ATN2:
    LDA #<ATNCON
    LDY #>ATNCON
    JSR POLYX
    PLA
    CMP #129
    BCC ATN3
    LDA #<PI2
    LDY #>PI2
    JSR ROMSUB
ATN3:
    PLA
    BPL ATN4
    JMP NEGOP
ATN4:
    RTS

;; Coefficient table for ATN's odd polynomial: a degree byte of 11 followed by twelve packed constants (about -0.00068
;; up to -0.3333 and 1).
ATNCON:
    .byte 11,118,179,131
    .byte 189,211,121,30,244
    .byte 166,245,123,131,252
    .byte 176,16
    .byte 124,12,31,103,202
    .byte 124,222,83,203,193
    .byte 125,20,100,112,76
    .byte 125,183,234,81,122
    .byte 125,99,48,136,126
    .byte 126,146,68,153,58
    .byte 126,76,204,145,199
    .byte 127,170,170,170,19
    .byte 129,0,0,0,0

;; PRINT USING (entered from PRINT at the USING token): evaluates the format string, which must contain at least one #
;; (?SYNTAX ERROR otherwise), then after a semicolon prints each expression of the comma-separated list in the next
;; field of the format, reusing it from the start when it runs out. Strings are placed in the field (centred with =,
;; right-justified with >); numbers are converted with FOUT and laid out by FFORM. The text after the last field is
;; printed too, and a final semicolon suppresses the carriage return.
USING:
    LDX #$FF
    STX ENDFD
    JSR CHRGET
    JSR FRMEVL
    JSR CHKSTR
    LDA FACMO
    PHA
    LDA FACMO+1
    PHA
    LDY #2
LDFORM:
    JSR INDFMO
    DEY
    STA a:FORM,Y
    BNE LDFORM
    JSR INDFMO
    STA LFOR
    TAY
    BEQ SER
CNCJ:
    DEY
    JSR INDFRM
    CMP #'#'
    BEQ CSCOL
    TYA
    BNE CNCJ
SER:
    JMP SNERR
CSCOL:
    LDA #';'
EEX2:
    JSR SYNCHR
    STY Z_P_TEMP_1
    STY BNR
    JSR FRMEVL
    BIT VALTYP
    BPL CONV
    JSR INI
    JSR ANAF
    LDX CHSN
    BEQ PRCHA
    LDX #0
    SEC
    LDA CFORM
    SBC HULP
    BCC PRCHA
    LDX #'='
    CPX CHSN
    BNE SCHS1
    LSR
    ADC #0
SCHS1:
    TAX
PRCHA:
    LDY #0
CHX:
    TXA
    BEQ CPEF
    DEX
OBLK:
    LDA #' '
    BNE OUTC
CPEF:
    CPY HULP
    BCS OBLK
    JSR INDIN1_RAM1
    INY
OUTC:
    JSR CDOUT
    BNE CHX
    BEQ REAY
CONV:
    JSR FOUT
    LDY #$FF
USING_CONV_MEASURE:
    INY
    LDA FBUFFR,Y
    BNE USING_CONV_MEASURE
    TYA
    JSR STRSPA
    LDY #0
    STA SW_ROM_RAM1
USING_CONV_COPY:
    LDA FBUFFR,Y
    BEQ CONV4
    STA (DSCTMP+1),Y
    INY
    BNE USING_CONV_COPY
CONV4:
    JSR PUTNEW
    JSR INI
    JSR FFORM
REAY:
    JSR CHRGOT
    CMP #','
    BEQ EEX2
    SEC
    ROR Z_P_TEMP_1
    JSR ANAF
    PLA
    TAY
    PLA
    JSR FRETMP
    JSR CHRGOT
    CMP #';'
    BEQ NOCR
    JMP CRDO
NOCR:
    JMP CHRGET

;; Prints one number through the current format field: takes the FOUT text (length in HULP), collects its digits,
;; decimal point position, sign and exponent, analyses the field with ANAF, shifts and rounds to fit, and prints it
;; with CHOUT. If it cannot fit, the field is filled with asterisks. The fill character comes from PUFILL.
;; In: FBUFFR = FOUT text, HULP = its length, X = Y = 0 (from INI)
FFORM:
    STA SW_ROM_RAM0
    LDA PUFILL
    STA BLFD
    LDA #$FF
ANA:
    STA SNO
    JMP INSY
STP:
    STX POINT

;; FFORM's loop over the characters of the number text.
INSY:
    CPY HULP
    BEQ EOA
    LDA FBUFFR,Y
    INY
    CMP #' '
    BEQ INSY
    CMP #'-'
    BEQ ANA
    CMP #'.'
    BEQ STP
    CMP #'E'
    BEQ LSG
    STA FBUFFR,X
    STX ENR
    INX
    BIT POINT
    BPL INSY
    INC VN
    JMP INSY
LSG:
    LDA FBUFFR,Y
    CMP #'-'
    BNE NOMN
    ROR USGN
NOMN:
    INY
    STY UEXP
EOA:
    LDA POINT
    BPL RTTS
    STX POINT
RTTS:
    JSR ANAF
    LDA VF
    CMP #$FF
    BEQ ERST
    LDA FESP
    BEQ CFF
    LDA UEXP
    BNE ETE
    LDX ENR
    JSR ET2
    DEC FBUFFR+2,X
    INX
    STX UEXP
    JSR ALG
    BEQ HUP
ETE:
    LDY POSP
    BNE SSWE
    LDY SNO
    BMI SSWE
    LDA VF
ERST:
    BEQ ERRF
    DEC VF
    BNE RSPA
    LDA NF
    BEQ ERRF
RSPA:
    INC SWE
SSWE:
    JSR SHPN
    JSR UROUND
    JSR SHPN

;; FFORM's exit to CHOUT, which prints the number.
HUP:
    JMP CHOUT
CFF:
    LDY UEXP
    BEQ FTF
    STA HULP
    SEC
    ROR ETOF
    LDY POINT
    LDA USGN
    BPL NO4
    JSR NOS3
    JMP RNDD
NO4:
    JSR NOS4
FTF:
    LDY POINT
    BEQ RNDD
    JSR CHO
    BEQ DEVN

;; FFORM step that rounds the digits before checking the field size.
RNDD:
    JSR UROUND
    JMP DEVN2
DEVN:
    DEC VN

;; FFORM step that compares the digits before the point with the room in the field.
DEVN2:
    SEC
    LDA VF
    SBC VN
    BCC ERRF
    STA SWE
    LDY POSP
    BNE AHP
    LDY SNO
    BMI AHP
    TAY
    BEQ ERRF
    DEY
    BNE LDVN
    LDA NF
    ORA VN
    BNE HUP

;; Fills the rest of the field with asterisks (number does not fit).
ERRF:
    LDA #'*'
STOUT:
    JSR CDOUT
    BNE STOUT
    RTS
AHP:
    TAY
    BEQ HUP
LDVN:
    LDA VN
    BNE HUP
    DEC SWE
    INC Z_P_TEMP_1
    JMP HUP

;; Moves the decimal point so the number of digits before it matches the format field (VF against VN), adjusting the
;; exponent digits for each place moved.
SHPN:
    SEC
    LDA VF
    SBC VN
    BEQ RDY
    LDY POINT
    BCC PNTL
    STA HULP
INCY:
    CPY ENR
    BEQ ITY
    BCS NOS1
ITY:
    INY
NOS1:
    INC VN

;; Moves the decimal point one place right, lowering the exponent.
NOS4:
    JSR EADO
    DEC HULP
    BNE INCY
    BEQ POIT
PNTL:
    EOR #$FF
    ADC #1
    STA HULP
DECY:
    CPY BNR
    BEQ INZ
    DEY
    DEC VN
    JMP INZ2
INZ:
    INC Z_P_TEMP_1

;; Moves the decimal point one place left, raising the exponent.
INZ2:
    LDA #$80

;; Adjusts the exponent by the direction in A and continues moving the point left.
;; In: A = $80
NOS3:
    JSR EADJ
    DEC HULP
    BNE DECY
POIT:
    STY POINT
RDY:
    RTS

;; Exponent digit carry helper for EADJ: when the digit just changed wrapped (zero flag set) it puts back 0 or 9 and
;; steps to the higher digit; otherwise it returns straight to EADJ's caller.
;; In: zero = set if the digit wrapped, X = digit index
;; Out: carry = set if another digit must be adjusted
SEXP:
    BNE RETRN
    EOR #$09
    STA FBUFFR,X
    DEX
    CPX UEXP
    RTS

;; Lowers the exponent of the number being formatted by one.
EADO:
    LDA #0

;; Changes the two-digit exponent kept after UEXP in FBUFFR by one, up or down according to A and the exponent sign
;; USGN (always decrementing the digits while ETOF is set, when E notation is being turned into fixed notation);
;; ?OVERFLOW ERROR past 99. When the exponent passes zero the sign is flipped and the exponent becomes 01, except
;; while ETOF is set: then it stores the point in POINT and returns to its caller's caller.
;; In: A = 0 to lower the value of the exponent, $80 to raise it
EADJ:
    LDX UEXP
    INX
    BIT ETOF
    BMI TAG2
    EOR USGN
    BEQ TAG2
TAG1:
    JSR TAG3
    JSR SEXP
    BCS TAG1
    JMP OVERR
TAG2:
    LDA FBUFFR,X
    DEC FBUFFR,X
    CMP #'0'
    JSR SEXP
    BCS TAG2
    BIT ETOF
    BPL ET3
    STY POINT
RETRN:
    PLA
    PLA
    RTS
ET3:
    LDA USGN
    EOR #$80

;; Sets the exponent sign to A and the exponent digits to "01" after position X.
;; In: A = sign for USGN, X = index of the exponent position
ET2:
    STA USGN
    LDA #'0'
    STA FBUFFR+1,X
    LDA #'1'
    STA FBUFFR+2,X
    RTS

;; Increments the exponent digit at FBUFFR,X.
;; In: X = digit index
;; Out: zero = set if the digit was 9 (it now needs a carry)
TAG3:
    LDA FBUFFR,X
    INC FBUFFR,X
    CMP #'9'
    RTS

;; Fetches the next character of the format string (from bank 1). At the end of the format it wraps to the first
;; character, unless the end-of-list flag Z_P_TEMP_1 is set, in which case it returns to its caller's caller.
;; In: Y = index of the previous character
;; Out: A = character, Y = its index, carry = set when the end was reached, CFORM incremented
ANSUB:
    CLC
    INY
    BEQ ANS010
    CPY LFOR
    BCC ANS020
ANS010:
    LDY Z_P_TEMP_1
    BNE RETRN
ANS020:
    JSR INDFRM
    INC CFORM
    RTS

;; Frees the temporary string in FAC1 (the value to print), keeps its length in HULP and clears the PRINT USING work
;; bytes SWE..CFORM, setting FLAG, POINT and DOLR to $FF.
;; Out: HULP = length, A = 0, X = 0, Y = 0
INI:
    JSR FREFAC
    STA HULP
    LDX #$0A
    LDA #0
STZ:
    STA SWE,X
    DEX
    BPL STZ
    STX FLAG
    STX POINT
    STX DOLR
    TAX
    TAY
    RTS

;; Rounds the digit string in FBUFFR at the last digit the format can show (by the digit after it being 5 or more),
;; carrying into earlier digits and adding a leading 1 if every digit carries.
UROUND:
    CLC
    LDA POINT
    ADC NF
    BCS RRTS
    SEC
    SBC Z_P_TEMP_1
    BCC RRTS
    CMP ENR
    BEQ CBN
    BCS RRTS
CBN:
    CMP BNR
    BCC RRTS
    TAX
    LDA FBUFFR,X
    CMP #'5'
    BCC RRTS
CON1:
    CPX BNR
    BEQ ADD1
    DEX
    JSR TAG3
    STX ENR
    BEQ CON1
    RTS
ADD1:
    LDA #'1'
    STA FBUFFR,X
    INX
    STX POINT
    DEC Z_P_TEMP_1
    BPL RRTS
    INC Z_P_TEMP_1
    INC VN
RRTS:
    RTS

;; With POINT = 0, skips the leading zeros of the number, moving the point and exponent to match; otherwise it only
;; tests the first digit (CHO), leaving the zero flag for its caller's BEQ HUP.
ALG:
    LDY POINT
    BEQ SZER

;; Tests the first digit of the number.
;; Out: A = FBUFFR,BNR, zero = set if it is "0"
CHO:
    LDY BNR

;; Tests the digit at Y.
;; In: Y = index
;; Out: A = FBUFFR,Y, zero = set if it is "0"
CMO:
    LDA FBUFFR,Y
    CMP #'0'
    RTS
NBR:
    INC POINT
    JSR EADO
    INC BNR
    CPY ENR
    BEQ RRTS
    INY
SZER:
    JSR CMO
    BEQ NBR
    RTS

;; Prints the formatted number by walking the format field: each # gets a digit, a leading zero, a fill character or a
;; floating $ or sign; commas, points, + or - and ^^^^ are replaced by the comma and point characters from PUCOMA and
;; PUDOT, the sign and the exponent.
CHOUT:
    LDA DOLR
    BMI CHOU
    INC Z_P_TEMP_1
CHOU:
    LDX BNR
    DEX
    LDY BEGFD

;; CHOUT's loop over the format field.
AFRM:
    JSR INDFRM
    INY
    CMP #','
    BNE PUNT
    BIT FLAG
    BMI BOUT
    STA SW_ROM_RAM0
    LDA PUCOMA
    JMP OUT

;; Prints the fill character (PUFILL, a blank unless PUDEF changed it) in the field.
BOUT:
    LDA BLFD
    JMP OUT
PUNT:
    CMP #'.'
    BNE AFPLUS
    STA SW_ROM_RAM0
    LDA PUDOT
    JMP OUT
AFPLUS:
    CMP #'+'
    BEQ ISPL
    CMP #'-'
    BEQ ISPL1
    CMP #'^'
    BNE PNDD
    LDA #'E'
    JSR CDOUT
    LDY UEXP
    JSR CMO
    BNE MINT
    INY
    JSR CMO
    BEQ POST
MINT:
    LDA #'-'
    BIT USGN
    BMI MOUT
POST:
    LDA #'+'
MOUT:
    JSR CDOUT
    LDX UEXP
    LDA FBUFFR,X
    JSR CDOUT
    LDY ENDFD
    JMP TELX
ISPL1:
    LDA SNO
    BMI BOUT
ISPL:
    LDA SNO
    JMP OUT
ZEROT:
    LDA Z_P_TEMP_1
    BNE ZEROT1
    CPX ENR
    BEQ ZOUT

;; Prints the next digit of the number.
TELX:
    INX
    LDA FBUFFR,X
    .byte $2C
ZOUT:
    LDA #'0'

;; Clears the comma flag and prints A.
;; In: A = character
OUTS:
    LSR FLAG

;; Prints A in the field and goes on with the next format character until the field is used up.
;; In: A = character
OUT:
    JSR CDOUT
    BEQ USING_OUT_FIELD_DONE
    JMP AFRM
USING_OUT_FIELD_DONE:
    RTS

;; Prints a leading position of the field before the number. When a floating dollar sign is pending it prints the
;; PUMONY character. -04 calls USING_PATCH here, which prints a fill character instead when the $ would be followed by
;; a comma (release note 14, "#,##$.##" printing "$,123.45"); -02 only set the dollar flag's bit 7 (SEC, ROR DOLR).
ZEROT1:
    DEC Z_P_TEMP_1
    LDA DOLR
    BMI ZOUT
.if REVISION = 2
    SEC
    ROR DOLR
.else
    JSR USING_PATCH
    NOP
.endif
    STA SW_ROM_RAM0
    LDA PUMONY
    JMP OUTS
PNDD:
    LDA SWE
    BEQ ZEROT
    DEC SWE
PNDX:
    BEQ *+5
    JMP BOUT
    LDA POSP
    BMI PNDX

;; Prints fill characters for commas that come before the sign in the field, then the sign.
TAT:
    JSR INDFRM
    CMP #','
    BNE ISPL1
    LDA BLFD
    JSR CDOUT
    INY
    JMP TAT

;; Prints A through OUTDO and counts down the field width CFORM.
;; In: A = character
;; Out: zero = set when CFORM reaches 0
CDOUT:
    JSR OUTDO
    DEC CFORM
    RTS

;; Analyses the next field of the format: prints the literal characters before it, then finds where the field begins
;; and ends (BEGFD, ENDFD) and counts its parts: digits before and after the point (VF, NF), a + or - (POSP, SNO),
;; ^^^^ (FESP), a floating $ (DOLR), = or > (CHSN), and its width CFORM. ?SYNTAX ERROR for two points, a second sign
;; or fewer than four ^. With the end-of-list flag set it only prints the remaining literal text.
ANAF:
    LDY ENDFD

;; ANAF's loop printing literal characters until a field starts.
GFOR:
    JSR ANSUB
    JSR COMP
    BNE PCHAR
    STY BEGFD
    BCC FFOUN
    TAX
SFUR:
    JSR ANSUB
    BCS NONO
    JSR COM1
    BEQ FOUN1
NONO:
    LDY BEGFD
    TXA
PCHAR:
    JSR OUTDO
    JMP GFOR
FOUN1:
    BCS SFUR
    LDY BEGFD
FFOUN:
    LDX Z_P_TEMP_1
    BNE TRTS
    STX CFORM
    DEY
HYO2:
    DEC CFORM

;; ANAF's loop over the characters of a field.
HYO:
    JSR ANSUB
    BCS EFO
    CMP #','
    BEQ HYO
    JSR ISP
    BCC HYO2
    CMP #'.'
    BNE AVF1
    INX
    CPX #2
    BCC HYO
ERO:
    JMP SNERR
AVF1:
    JSR COM2
    BNE LLAR
    BCC HYO1
    STA CHSN

;; Counts a digit position before or after the point (VF or NF, by X).
HYO1:
    INC VF,X
    JMP HYO
LLAR:
    CMP #'$'
    BNE EXPO
    BIT DOLR
    BPL HYO1
    CLC
    ROR DOLR
    DEC VF
    JMP HYO1
EXPO:
    CMP #'^'
    BNE ISP
    LDX #$02
CHKK:
    JSR ANSUB
    BCS ERO
    CMP #'^'
    BNE ERO
    DEX
    BPL CHKK
    INC FESP
    JSR ANSUB
    BCS EFO

;; Checks for a + or - in the format field and records it (POSP, SNO, ENDFD); a second sign is ?SYNTAX ERROR.
;; In: A = format character
;; Out: carry = clear if it was + or -
ISP:
    CMP #'+'
    BNE CHOM
    LDA SNO
    BPL SPOS
    LDA #'+'
    STA SNO
SPOS:
    LDA POSP
    BNE ERO
    ROR POSP
    STY ENDFD
    INC CFORM
TRTS:
    RTS
CHOM:
    CMP #'-'
    BEQ SPOS
    SEC
EFO:
    STY ENDFD
    DEC ENDFD
    RTS

;; Tests A against the characters that can start a format field: + - . = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COMP:
    CMP #'+'
    BEQ RT
    CMP #'-'
    BEQ RT

;; Tests A against . = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COM1:
    CMP #'.'
    BEQ RT

;; Tests A against = > #.
;; In: A = character
;; Out: zero = set on a match, carry = clear on a match of #
COM2:
    CMP #'='
    BEQ RT
    CMP #'>'
    BEQ RT
    CMP #'#'
    BNE RT
    CLC
RT:
    RTS

;; INSTR function, entered after the first string and its comma have been evaluated: evaluates the second string and
;; an optional start position (default 1, ?ILLEGAL QUANTITY ERROR for 0), then searches the first string for the
;; second from that position. Both temporary strings are freed.
;; In: FAC1 = descriptor of the string to search
;; Out: FAC1 = position of the first match (1-based), or 0 if not found or the second string is empty
INSTR:
    LDA FACMO
    STA TMPDES
    LDA FACMO+1
    STA TMPDES+1
    JSR FRMEVL
    JSR CHKSTR
    LDA FACMO
    STA TMPDES+2
    LDA FACMO+1
    STA TMPDES+3
    LDX #1
    STX FACLO
    JSR CHRGOT
    CMP #')'
    BEQ INSTR_CLOSE_PAREN
    JSR COMBYT
INSTR_CLOSE_PAREN:
    JSR CHKCLS
    LDX FACLO
    BNE INSTR_START_OK
    JMP FCERR
INSTR_START_OK:
    DEX
    STX POSITN
    LDX #3
INSTR_COPY_DESC_PTRS:
    LDA TMPDES,X
    STA PTARG1,X
    DEX
    BPL INSTR_COPY_DESC_PTRS
    LDY #2
INSTR_FETCH_DESCS:
    LDA #PTARG1
    JSR INDSUB_RAM1
    STA a:STR1,Y
    LDA #PTARG2
    JSR INDSUB_RAM1
    STA a:STR2,Y
    DEY
    BPL INSTR_FETCH_DESCS
    LDA STR2
    BEQ INSTNF
INST5:
    LDA #0
    STA MATCH
    CLC
    LDA STR2
    ADC POSITN
    BCS INSTNF
    CMP STR1
    BCC INST6
    BNE INSTNF
INST6:
    LDY MATCH
    CPY STR2
    BEQ INSTFD
    TYA
    CLC
    ADC POSITN
    TAY
    LDA #STR1+1
    JSR INDSUB_RAM1
    STA SYNTMP
    LDY MATCH
    LDA #STR2+1
    JSR INDSUB_RAM1
    CMP SYNTMP
    BEQ INST7
    INC POSITN
    BNE INST5
INST7:
    INC MATCH
    BNE INST6
INSTFD:
    INC POSITN
    LDA POSITN
    .byte $2C
INSTNF:
    LDA #0
    STA SW_ROM_RAM0
    PHA
    LDA TMPDES+2
    LDY TMPDES+3
    JSR FRETMP
    STA SW_ROM_RAM0
    LDA TMPDES
    LDY TMPDES+1
    JSR FRETMP
    PLA
    TAY
    JMP SNGFLT
