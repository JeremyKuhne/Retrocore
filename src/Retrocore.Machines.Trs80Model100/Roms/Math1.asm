;; MODEL 100 ROM: FRE AND THE BCD MATH PACKAGE: ARITHMETIC AND THE TRANSCENDENTAL FUNCTIONS
;;
;; Runs at $2B4C-$33F1. Model100.asm describes the ROM as a whole and how it is named.
;;
;; The Model 100's numbers are decimal, not MBASIC's binary: a single or double is a sign-and-exponent byte and then
;; packed BCD digits, two a byte, the first digit the most significant: 6 digits for a single (4 bytes), 14 for a
;; double (8 bytes). The byte's bit 7 is the sign and its low 7 bits the exponent, the power of ten offset by $40,
;; with the point before the first digit: $41 $10 ... is 1.0, $40 $50 ... is 0.5, and a byte of 0 is zero,
;; whatever the digits. The FAC holds a number from $FC18 (FAC), with a guard byte of two more digits at FAC+8 for
;; rounding; an integer is at FACLO, $FC1A. ARG, at $FC69, is the second operand, with its own guard byte at ARG+8.
;;
;; The arithmetic is all in double precision: DADD, DSUB, DMULT and DDIV take FAC and ARG, and the single-precision
;; FADD to FDIV (Math2.asm) widen their operands and use them. The functions work in double precision too, on rational
;; and polynomial approximations evaluated by POLY and POLYX with the coefficient tables here.

;; Gives the free memory, for the FRE function.
;;
;; Remarks: For a number, it is the space between the arrays' end and the stack. For a string, it is the free string
;; space, after the argument is freed (FREFAC) and the strings collected (GARBA2).
;;
;; In:    FAC = the argument
;; Out:   FAC = SP - STREND for a number, FRETOP - STKTOP for a string
;; Entry: CLCDIF = gives FRETOP - STKTOP; MBASIC's name, though nothing here jumps to it
FN_FRE:
    LHLD STREND
    XCHG
    LXI H,$0000
    DAD SP                              ; HL = the stack pointer
    RST 5                               ; GETYPE
    JNZ GIVDBL                          ; a number: the memory free
    CALL FREFAC
    CALL GARBA2

CLCDIF:
    XCHG
    LHLD STKTOP
    XCHG
    LHLD FRETOP
    JMP GIVDBL

;; Subtracts the double-precision ARG from the double-precision FAC.
;;
;; Remarks: ARG's sign is flipped and the sum taken by DADD; ARG is changed.
;;
;; In:    FAC, ARG = double-precision numbers
;; Out:   FAC = FAC - ARG
;; Errors: Overflow
DSUB:
    LXI H,ARG
    MOV A,M
    ORA A
    RZ
    XRI $80                             ; flip ARG's sign
    MOV M,A
    JMP DADD_1                          ; and add

;; Adds the number at HL to the FAC, both double precision, for NEXT's double-precision step (DBLNXT).
;;
;; In:    HL = the number, VALTYP = 8
;; Out:   FAC = the sum
;; Errors: Overflow
DADDV:
    CALL VMOVAM

;; Adds the double-precision ARG to the double-precision FAC.
;;
;; Remarks: The number with the smaller exponent goes to ARG, swapping them if need be, and its digits are shifted
;; right to line up (DSHFTR), the digits shifted out going to ARG's guard byte. If the signs agree the digits are
;; added (DADDAA), a carry out of the top making the exponent one larger; if not, ARG's are subtracted (MANSUB) and
;; the difference normalized (DNORML). A number 16 or more digits smaller leaves the larger as the sum. The result is
;; rounded on its guard byte (DROUND).
;;
;; In:    FAC, ARG = double-precision numbers
;; Out:   FAC = FAC + ARG
;; Errors: Overflow
;; Entry: DADD_1 = with A = ARG's sign-and-exponent byte and HL = ARG, for DSUB
DADD:
    LXI H,ARG
    MOV A,M
    ORA A
    RZ                                  ; ARG is zero: the FAC stands

DADD_1:
    ANI $7F
    MOV B,A
    LXI D,FAC
    LDAX D
    ORA A
    JZ VMOVFA                           ; the FAC is zero: the sum is ARG
    ANI $7F
    SUB B                               ; A = the exponents' difference
    JNC DADD_3                          ; the FAC's is the larger
    CMA
    INR A
    PUSH PSW
    PUSH H
    MVI B,$08                           ; swap them, a byte at a time

DADD_2:
    LDAX D
    MOV C,M
    MOV M,A
    MOV A,C
    STAX D
    INX D
    INX H
    DCR B
    JNZ DADD_2
    POP H
    POP PSW

DADD_3:
    CPI $10                             ; 16 digits or more apart
    RNC                                 ; ARG is too small to count
    PUSH PSW
    XRA A
    STA FAC+8
    STA ARG+8                           ; clear the guard bytes
    LXI H,ARG+1
    POP PSW
    CALL DSHFTR                         ; line ARG up with the FAC
    LXI H,ARG
    LDA FAC
    XRA M                               ; do the signs differ?
    JM DADD3                            ; yes: subtract
    LDA ARG+8
    STA FAC+8                           ; ARG's guard digits are the sum's
    CALL DADDAA
    JNC DROUND                          ; no carry out of the top
    XCHG
    MOV A,M
    INR M                               ; exponent up by one
    XRA M
    JM OVERR                            ; into the sign bit: overflow
    CALL DSHFRB                         ; make room for the carry
    MOV A,M
    ORI $10                             ; a first digit of 1
    MOV M,A
    JMP DROUND

DADD3:
    CALL MANSUB

;; Normalizes the FAC, so that its first digit is not zero, then rounds it (DROUND).
;;
;; Remarks: The leading zero bytes are counted, a zero digit after them shifted out, and the rest moved up over the
;; zero bytes, the exponent going down by each digit. A mantissa of all zeros, guard byte included, makes the FAC
;; zero. An exponent that falls to exactly 0 leaves a positive number's byte 0, which is zero, and a negative one's
;; $80, which SIGN reads as negative, not zero.
;;
;; In:    FAC = an unnormalized number, from FAC+1 to the guard byte at FAC+8
;; Out:   FAC = the number normalized and rounded
;; Errors: Overflow if the exponent goes below zero, or from DROUND
DNORML:
    LXI H,FAC+1
    LXI B,$0800                         ; B = 8 bytes, C = the digits moved

DNORML_1:
    MOV A,M
    ORA A
    JNZ DNORML_2
    INX H
    DCR C                               ; a zero byte: two digits
    DCR C
    DCR B
    JNZ DNORML_1
    JMP ZERO                            ; all zero

DNORML_2:
    ANI $F0
    JNZ DNORML_3                        ; a first digit already
    PUSH H
    CALL DSHFTL                         ; shift a zero digit out
    POP H
    DCR C

DNORML_3:
    MVI A,$08
    SUB B                               ; A = the zero bytes skipped
    JZ DNORML_5
    PUSH PSW
    PUSH B
    MOV C,B
    LXI D,FAC+1
    CALL MOVEUP                         ; move the rest up
    POP B
    POP PSW
    MOV B,A
    XRA A

DNORML_4:
    STAX D
    INX D
    DCR B
    JNZ DNORML_4

DNORML_5:
    MOV A,C
    ORA A
    JZ DROUND
    LXI H,FAC
    MOV B,M
    ADD M                               ; the exponent less the digits moved
    MOV M,A
    XRA B
    JM OVERR                            ; it passed below zero
    RZ                                  ; never taken: C is not zero here

;; Rounds the FAC on its guard byte: 50 or more there adds one to the last digit.
;;
;; Remarks: A carry out of the first digit makes the mantissa $10 and the exponent one larger. The guard byte keeps
;; its value.
;;
;; In:    FAC = a normalized number, FAC+8 = the guard digits
;; Out:   FAC = the number rounded
;; Errors: Overflow
;; Entry: DROUND_1 = rounds on the byte at HL, with B = the bytes above it, for FN_CSNG's single and FOUTDV
DROUND:
    LXI H,FAC+8
    MVI B,$07                           ; the 7 bytes above the guard byte

DROUND_1:
    MOV A,M
    CPI $50
    RC                                  ; below 50: no rounding
    DCX H
    XRA A
    STC                                 ; add one

DROUND_2:
    ADC M
    DAA
    MOV M,A
    RNC
    DCX H
    DCR B
    JNZ DROUND_2
    MOV A,M
    INR M                               ; a carry out of the top: exponent up
    XRA M
    JM OVERR                            ; overflow
    INX H
    MVI M,$10                           ; and the mantissa 1000...
    RET

;; Adds ARG's 7 mantissa bytes to the FAC's, guard bytes left out.
;;
;; Out:   carry = set for a carry out of the first digit, DE = FAC, HL = ARG
;; Uses:  A, B
DADDAA:
    LXI H,ARG+7
    LXI D,FAC+7
    MVI B,$07

;; Adds the B-byte packed BCD number ending at HL into the one ending at DE, last byte first.
;;
;; In:    B = the bytes, DE = the destination's last byte, HL = the source's last byte
;; Out:   carry = set for a carry out of the top, DE = the byte before the destination, HL = the byte before the
;;   source, B = 0
;; Uses:  A
BCDADD:
    XRA A

BCDADD_1:
    LDAX D
    ADC M
    DAA
    STAX D
    DCX D
    DCX H
    DCR B
    JNZ BCDADD_1
    RET

;; Subtracts ARG's mantissa from the FAC's, guard bytes included, leaving the difference's magnitude.
;;
;; Remarks: An ARG guard byte of exactly $50 is made $51 first. The subtraction adds the nines' complement of ARG
;; with a carry in; if it borrows, ARG was the larger, and the difference is complemented and the FAC's sign
;; flipped.
;;
;; Out:   FAC = the difference, unnormalized: its mantissa from FAC+1 to the guard byte
;; Uses:  A, BC, DE, HL, ARG+8
MANSUB:
    LXI H,ARG+8
    MOV A,M
    CPI $50                             ; an exact half
    JNZ MANSUB_1
    INR M                               ; is made $51

MANSUB_1:
    LXI D,FAC+8
    MVI B,$08                           ; from the guard bytes up
    STC

MANSUB_2:
    MVI A,$99
    ACI $00
    SUB M                               ; the nines' complement of ARG's byte
    MOV C,A
    LDAX D
    ADD C                               ; added to the FAC's
    DAA
    STAX D
    DCX D
    DCX H
    DCR B
    JNZ MANSUB_2
    RC                                  ; no borrow: done
    XCHG
    MOV A,M
    XRI $80                             ; flip the sign
    MOV M,A
    LXI H,FAC+8
    MVI B,$08
    XRA A

MANSUB_3:
    MVI A,$9A
    SBB M                               ; complement the difference
    ACI $00
    DAA
    CMC
    MOV M,A
    DCX H
    DCR B
    JNZ MANSUB_3
    RET

;; Shifts the B bytes ending at the FAC's guard byte left one digit, a zero coming in at the end.
;;
;; In:    B = the bytes
;; Out:   HL = FAC+8
;; Entry: DSHFTL_1 = shifts the B bytes ending at HL, keeping HL
;; Keeps: BC, E
DSHFTL:
    LXI H,FAC+8

DSHFTL_1:
    PUSH B
    MOV D,B
    MVI C,$04

DSHFTL_2:
    PUSH H
    ORA A

DSHFTL_3:
    MOV A,M
    RAL
    MOV M,A
    DCX H
    DCR B
    JNZ DSHFTL_3
    MOV B,D
    POP H
    DCR C
    JNZ DSHFTL_2
    POP B
    RET

;; Shifts the 8 bytes from HL right by A digits, zeros coming in at the top, for DADD's alignment.
;;
;; Remarks: Whole bytes are moved first (MOVEDN), then an odd digit shifted (DSHFTR_2). The digits shifted out of
;; the eighth byte are lost.
;;
;; In:    A = the digits, below 16, HL = the first byte (ARG+1)
;; Entry: DSHFTR_2 = shifts the A bytes from HL right one digit
;; Uses:  A, BC, DE, HL
DSHFTR:
    ORA A
    RAR                                 ; A = whole bytes, carry = an odd digit
    PUSH PSW
    ORA A
    JZ DSHFTR_5                         ; no whole bytes
    PUSH PSW
    CMA
    INR A
    MOV C,A
    MVI B,$FF
    LXI D,$0007
    DAD D                               ; HL = the last byte
    MOV D,H
    MOV E,L
    DAD B
    MVI A,$08
    ADD C
    MOV C,A
    PUSH B
    CALL MOVEDN                         ; move the bytes down by A
    POP B
    POP PSW
    INX H
    INX D
    PUSH D
    MOV B,A
    XRA A

DSHFTR_1:
    MOV M,A                             ; zero the bytes above them
    INX H
    DCR B
    JNZ DSHFTR_1
    POP H
    POP PSW
    RNC                                 ; no odd digit
    MOV A,C

DSHFTR_2:
    PUSH B
    PUSH D
    MOV D,A
    MVI C,$04

DSHFTR_3:
    MOV B,D
    PUSH H
    ORA A

DSHFTR_4:
    MOV A,M
    RAR                                 ; a bit at a time, four times
    MOV M,A
    INX H
    DCR B
    JNZ DSHFTR_4
    POP H
    DCR C
    JNZ DSHFTR_3
    POP D
    POP B
    RET

;; Shifts the FAC's mantissa and guard byte, FAC+1 to FAC+8, right one digit, a zero coming in at the top.
;;
;; Out:   HL = FAC+1
;; Entry: DSHFRB_1 = shifts the 8 bytes from HL, keeping HL
;; Keeps: BC, DE
DSHFRB:
    LXI H,FAC+1

DSHFRB_1:
    MVI A,$08
    JMP DSHFTR_2

DSHFTR_5:
    POP PSW
    RNC
    JMP DSHFRB_1

;; Multiplies the double-precision FAC by the double-precision ARG.
;;
;; Remarks: The FAC is copied to DTEMP, the multiple by 1, and MULTBL below it gets the multiples by 80, 40, 20, 10,
;; 8, 4 and 2 (MULDBL's doublings, and BCDADD for 10). Each byte of ARG, from its last back and skipping the zero
;; bytes at the end, adds the multiples its bits select into the product in the FAC, which then moves down a byte (two
;; digits); so the 28-digit product ends from FAC+1 to FAC+14, and is normalized and rounded on its guard byte, the
;; digits past it dropped. The result's sign and exponent wait at DEXP, below the FAC.
;;
;; In:    FAC, ARG = double-precision numbers
;; Out:   FAC = FAC * ARG; zero if either is zero or the exponent falls below the range
;; Errors: Overflow
;; Entry: DMULT_3 = adds the number at DTEMP times ARG into FAC..FAC+14, with DE = DTEMP+7, for RND: the FAC's
;;   number moves down a byte with each of ARG's bytes, from its last nonzero one,
;;   DMULT_10 = with HL = FAC, moves DEXP into the FAC and normalizes, for DDIV
DMULT:
    RST 6                               ; SIGN
    RZ                                  ; a zero FAC is the answer
    LDA ARG
    ORA A
    JZ ZERO                             ; zero ARG: zero
    MOV B,A
    LXI H,FAC
    XRA M
    ANI $80
    MOV C,A                             ; C = the result's sign
    MOV A,B
    ANI $7F
    MOV B,A
    MOV A,M
    ANI $7F
    ADD B                               ; A = the exponents' sum
    MOV B,A
    MVI M,$00
    ANI $C0
    RZ                                  ; below $40: too small, zero
    CPI $C0
    JNZ DMULT_1
    JMP OVERR                           ; $C0 or more: overflow

DMULT_1:
    MOV A,B
    ADI $40                             ; take off the offset
    ANI $7F
    RZ                                  ; too small: zero
    ORA C
    DCX H
    MOV M,A                             ; DEXP = the result's sign and exponent
    LXI D,DTEMP+7
    LXI B,$0008
    LXI H,FAC+7
    PUSH D
    CALL MOVEDN                         ; the FAC to DTEMP, its first byte now zero
    INX H
    XRA A
    MVI B,$08

DMULT_2:
    MOV M,A                             ; the product starts at zero
    INX H
    DCR B
    JNZ DMULT_2
    POP D
    LXI B,DMULT_10
    PUSH B                              ; return through DMULT_10

DMULT_3:
    CALL MULDBL                         ; the multiples by 2, 4 and 8
    PUSH H
    LXI B,$0008
    XCHG
    CALL MOVEDN                         ; the multiple by 8 again below them
    XCHG
    LXI H,MULTBL+$37
    MVI B,$08
    CALL BCDADD                         ; plus the multiple by 2 makes 10
    POP D
    CALL MULDBL                         ; the multiples by 20, 40 and 80
    MVI C,$07
    LXI D,ARG+7                         ; ARG's last byte

DMULT_4:
    LDAX D
    ORA A
    JNZ DMULT_5
    DCX D
    DCR C                               ; skip ARG's zero bytes at the end
    JMP DMULT_4

DMULT_5:
    LDAX D                              ; A = the next byte of ARG
    DCX D
    PUSH D
    LXI H,MULTBL+7                      ; the multiple by 80

DMULT_6:
    ADD A                               ; its next bit
    JC DMULT_8                          ; set: add the multiple
    JZ DMULT_9                          ; no bits left

DMULT_7:
    LXI D,$0008
    DAD D                               ; the next multiple down
    JMP DMULT_6

DMULT_8:
    PUSH PSW
    MVI B,$08
    LXI D,FAC+7
    PUSH H
    CALL BCDADD                         ; add it into the product
    POP H
    POP PSW
    JMP DMULT_7

DMULT_9:
    MVI B,$0F
    LXI D,FAC+14
    LXI H,FAC+15
    CALL MOVE1D                         ; the product down a byte
    MVI M,$00
    POP D
    DCR C
    JNZ DMULT_5
    RET

DMULT_10:
    DCX H
    MOV A,M
    INX H
    MOV M,A                             ; the result's sign and exponent back
    JMP DNORML

;; Doubles the 8-byte number ending at DE three times into the three 8-byte places below it, for MULTBL.
;;
;; In:    DE = the number's last byte
;; Out:   DE = the last byte of the third, the number times 8, HL = the byte before the third
MULDBL:
    LXI H,$FFF8
    DAD D
    MVI C,$03

MULDBL_1:
    MVI B,$08
    ORA A

MULDBL_2:
    LDAX D
    ADC A
    DAA
    MOV M,A
    DCX H
    DCX D
    DCR B
    JNZ MULDBL_2
    DCR C
    JNZ MULDBL_1
    RET

;; Divides the double-precision FAC by the double-precision ARG.
;;
;; Remarks: Long division a digit at a time: ARG is subtracted from the dividend in the FAC until it borrows, and
;; added back; the count is the next quotient digit, written to DTEMP, and the dividend moves left a digit. The
;; divisor's length leaves out its trailing zero bytes (DDVSOR, DDVLEN). A first digit of zero takes one from the
;; exponent instead of a place in the quotient, and a remainder of zero ends it early. Fifteen digits are made, the
;; last one for rounding, and the quotient moves into the FAC to be normalized and rounded (DMULT_10).
;;
;; In:    FAC, ARG = double-precision numbers
;; Out:   FAC = FAC / ARG; zero if FAC is zero or the exponent falls below the range
;; Errors: Division by zero for an ARG of zero, Overflow
DDIV:
    LDA ARG
    ORA A
    JZ DV0ERR                           ; division by zero
    MOV B,A
    LXI H,FAC
    MOV A,M
    ORA A
    JZ ZERO                             ; zero divided is zero
    XRA B
    ANI $80
    MOV C,A                             ; C = the result's sign
    MOV A,B
    ANI $7F
    MOV B,A
    MOV A,M
    ANI $7F
    SUB B                               ; the exponents' difference
    MOV B,A
    RAR
    XRA B
    ANI $40
    MVI M,$00
    JZ DDIV_2                           ; in range
    MOV A,B
    ANI $80
    RNZ                                 ; too small: zero

DDIV_1:
    JMP OVERR

DDIV_2:
    MOV A,B
    ADI $41                             ; the offset back, and one more
    ANI $7F
    MOV M,A
    JZ DDIV_1
    ORA C
    MVI M,$00
    DCX H
    MOV M,A                             ; DEXP = the result's sign and exponent
    LXI D,FAC+7
    LXI H,ARG+7
    MVI B,$07

DDIV_3:
    MOV A,M
    ORA A
    JNZ DDIV_4
    DCX D
    DCX H
    DCR B                               ; the divisor's trailing zero bytes left out
    JNZ DDIV_3

DDIV_4:
    SHLD DDVSOR                         ; the divisor's last byte
    XCHG
    SHLD DDVEND                         ; the dividend's byte under it
    MOV A,B
    STA DDVLEN                          ; the divisor's length
    LXI H,DTEMP                         ; the quotient goes to DTEMP

DDIV_5:
    MVI B,$0F                           ; 15 digits

DDIV_6:
    PUSH H
    PUSH B
    LHLD DDVSOR
    XCHG
    LHLD DDVEND
    LDA DDVLEN
    MVI C,$FF                           ; C counts the subtractions

DDIV_7:
    STC
    INR C
    MOV B,A
    PUSH H
    PUSH D

DDIV_8:
    MVI A,$99
    ACI $00
    XCHG
    SUB M                               ; the nines' complement of the divisor
    XCHG
    ADD M                               ; added to the dividend
    DAA
    MOV M,A
    DCX H
    DCX D
    DCR B
    JNZ DDIV_8
    MOV A,M
    CMC
    SBI $00                             ; and the borrow from the byte above
    MOV M,A
    POP D
    POP H
    LDA DDVLEN
    JNC DDIV_7                          ; no borrow: once more
    MOV B,A
    XCHG
    CALL BCDADD                         ; add the divisor back
    JNC DDIV_9
    XCHG
    INR M

DDIV_9:
    MOV A,C                             ; A = the digit
    POP B
    MOV C,A
    PUSH B
    MOV A,B
    ORA A
    RAR
    MOV B,A
    INR B
    MOV E,B
    MVI D,$00
    LXI H,FAC-1
    DAD D
    CALL DSHFTL_1                       ; the dividend left a digit
    POP B
    POP H
    MOV A,B
    INR C
    DCR C
    JNZ DDIV_14                         ; a nonzero digit
    CPI $0F
    JZ DDIV_13                          ; a zero first digit
    RRC
    RLC
    JNC DDIV_14                         ; B odd: is the dividend zero?
    PUSH B
    PUSH H
    LXI H,FAC
    MVI B,$08

DDIV_10:
    MOV A,M
    ORA A
    JNZ DDIV_12                         ; not zero
    INX H
    DCR B
    JNZ DDIV_10
    POP H
    POP B
    MOV A,B
    ORA A
    RAR
    INR A
    MOV B,A
    XRA A

DDIV_11:
    MOV M,A                             ; zeros for the rest of the quotient
    INX H
    DCR B
    JNZ DDIV_11
    JMP DDIV_17

DDIV_12:
    POP H
    POP B
    MOV A,B
    JMP DDIV_14

DDIV_13:
    LDA DEXP
    MOV E,A
    DCR A                               ; take one off the exponent instead
    STA DEXP
    XRA E
    JP DDIV_5                           ; still in range: the digit again
    JMP ZERO                            ; too small: zero

DDIV_14:
    RAR
    MOV A,C
    JC DDIV_15
    ORA M                               ; the second digit of a byte
    MOV M,A
    INX H
    JMP DDIV_16

DDIV_15:
    ADD A
    ADD A
    ADD A
    ADD A
    MOV M,A                             ; the first digit of a byte

DDIV_16:
    DCR B
    JNZ DDIV_6

DDIV_17:
    LXI H,FAC+8
    LXI D,DTEMP+7
    MVI B,$08
    CALL MOVE1D                         ; the quotient into the FAC
    JMP DMULT_10

;; Copies C bytes from HL to DE, upward.
;;
;; In:    C = the bytes, HL = the source, DE = the destination
;; Out:   HL, DE = the bytes after them, C = 0
;; Uses:  A
;; Keeps: B
MOVEUP:
    MOV A,M
    STAX D
    INX H
    INX D
    DCR C
    JNZ MOVEUP
    RET

;; Copies C bytes from HL to DE, downward, from the last byte.
;;
;; In:    C = the bytes, HL = the source's last byte, DE = the destination's
;; Out:   HL, DE = the bytes before them, C = 0
;; Uses:  A
;; Keeps: B
MOVEDN:
    MOV A,M
    STAX D
    DCX H
    DCX D
    DCR C
    JNZ MOVEDN
    RET

;; Takes the cosine of the FAC, in radians, for the COS function.
;;
;; Remarks: The angle is made turns (IN2PI), and the sine taken of a quarter turn less its magnitude (FN_SIN_1).
;;
;; In:    FAC = the angle, double precision
;; Out:   FAC = its cosine
FN_COS:
    LXI H,IN2PI
    CALL DMULM                          ; turns
    LDA FAC
    ANI $7F
    STA FAC                             ; their magnitude
    LXI H,FR4
    CALL DSUBM                          ; less a quarter turn
    CALL NEG                            ; a quarter turn less them
    JMP FN_SIN_1

;; Takes the sine of the FAC, in radians, for the SIN function.
;;
;; Remarks: The angle is made turns (IN2PI) and reduced to its fraction of a turn; a fraction from 1/4 to 3/4 is
;; taken from 1/2, and one of 3/4 or more less 1, leaving -1/4 to 1/4, whose sine SINCON's odd polynomial gives
;; (POLYX). A negative angle is made positive and the result negated (ABSNEG).
;;
;; In:    FAC = the angle, double precision
;; Out:   FAC = its sine
;; Entry: FN_SIN_1 = with the angle in turns, for COS
FN_SIN:
    LXI H,IN2PI
    CALL DMULM                          ; turns

FN_SIN_1:
    LDA FAC
    ORA A
    CM ABSNEG                           ; negative: make it positive, negate the sine
    CALL PUSHDF
    CALL FN_INT                         ; the whole turns
    CALL DMOVAF
    CALL POPDF
    CALL DSUB                           ; the fraction of a turn
    LDA FAC
    CPI $40
    JC FN_SIN_3                         ; below 0.1
    LDA FAC+1
    CPI $25
    JC FN_SIN_3                         ; below 1/4
    CPI $75
    JNC FN_SIN_2                        ; 3/4 or more
    CALL DMOVAF
    LXI H,DHALF
    CALL DMOVFM
    CALL DSUB                           ; 1/2 less the fraction
    JMP FN_SIN_3

FN_SIN_2:
    LXI H,FONE
    CALL DMOVAM
    CALL DSUB                           ; the fraction less 1

FN_SIN_3:
    LXI H,SINCON
    JMP POLYX

;; Takes the tangent of the FAC, in radians, for the TAN function: its sine divided by its cosine.
;;
;; In:    FAC = the angle, double precision
;; Out:   FAC = its tangent
;; Errors: Overflow where the cosine is zero
FN_TAN:
    CALL PUSHDF
    CALL FN_COS                         ; the cosine
    CALL DSWAP
    CALL FN_SIN                         ; the sine
    CALL POPARG
    LDA ARG
    ORA A
    JNZ DDIV                            ; the sine over the cosine
    JMP OVERR                           ; a zero cosine

;; Takes the arctangent of the FAC, in radians, for the ATN function.
;;
;; Remarks: A negative number is made positive and the result negated (ABSNEG); one of 1 or more is turned round,
;; as pi/2 less the arctangent of its reciprocal.
;;
;; In:    FAC = the number, double precision
;; Out:   FAC = its arctangent
FN_ATN:
    LDA FAC
    ORA A
    RZ
    CM ABSNEG                           ; negative: make it positive, negate the result
    CPI $41
    JC ATNLT1                           ; below 1
    CALL DMOVAF
    LXI H,FONE
    CALL DMOVFM
    CALL DDIV                           ; the reciprocal
    CALL ATNLT1
    CALL DMOVAF
    LXI H,PI2
    CALL DMOVFM
    JMP DSUB                            ; pi/2 less its arctangent

;; Takes the arctangent of an FAC from 0 to 1.
;;
;; Remarks: A number of TAN15, 2 - SQR(3), or more is reduced first, as pi/6 plus the arctangent of
;; (x*SQR(3) - 1) / (x + SQR(3)); the rest is ATNSER's.
;;
;; In:    FAC = the number
;; Out:   FAC = its arctangent
ATNLT1:
    LXI H,TAN15
    CALL DCMPM
    JM ATNSER                           ; below TAN15: the series alone
    CALL PUSHDF
    LXI H,SQRT3
    CALL DADDM                          ; x + SQR(3)
    CALL DSWAP
    LXI H,SQRT3
    CALL DMULM                          ; x * SQR(3)
    LXI H,FONE
    CALL DSUBM                          ; x * SQR(3) - 1
    CALL POPARG
    CALL DDIV                           ; over x + SQR(3)
    CALL ATNSER
    LXI H,PI6
    JMP DADDM                           ; plus pi/6

;; Evaluates the arctangent's odd polynomial (ATNCON) for a small FAC.
;;
;; In:    FAC = the number, its magnitude below TAN15
;; Out:   FAC = its arctangent
ATNSER:
    LXI H,ATNCON
    JMP POLYX

;; Takes the natural logarithm of the FAC, for the LOG function.
;;
;; Remarks: The number is split into a power of ten and a mantissa from SQR(10)/10 to SQR(10). For the mantissa m,
;; z = (m - 1) / (m + 1), and log10(m) = z * (TWOLOG + z^2 * P(z^2) / Q(z^2)), with P's coefficients at LOGP and
;; Q's at LOGQ; the power of ten is added and the sum multiplied by LN10. The exponent waits at TEMP3.
;;
;; In:    FAC = the number, double precision
;; Out:   FAC = its natural logarithm
;; Errors: Illegal function call for zero or a negative number
FN_LOG:
    RST 6                               ; SIGN
    JM FCERR
    JZ FCERR                            ; zero or negative: an error
    LXI H,FAC
    MOV A,M
    PUSH PSW
    MVI M,$41                           ; the mantissa from 1 to 10
    LXI H,SQRT10
    CALL DCMPM
    JM FN_LOG_1                         ; below SQR(10)
    POP PSW
    INR A                               ; else the power one more
    PUSH PSW
    LXI H,FAC
    DCR M                               ; and the mantissa a tenth

FN_LOG_1:
    POP PSW
    STA TEMP3                           ; TEMP3 = the exponent
    CALL PUSHDF
    LXI H,FONE
    CALL DADDM                          ; m + 1
    CALL DSWAP
    LXI H,FONE
    CALL DSUBM                          ; m - 1
    CALL POPARG
    CALL DDIV                           ; z
    CALL PUSHDF
    CALL DSQUAR                         ; z squared
    CALL PUSHDF
    CALL PUSHDF
    LXI H,LOGQ
    CALL POLY                           ; Q(z^2)
    CALL DSWAP
    LXI H,LOGP
    CALL POLY                           ; P(z^2)
    CALL POPARG
    CALL DDIV                           ; P/Q
    CALL POPARG
    CALL DMULT                          ; z^2 * P/Q
    LXI H,TWOLOG
    CALL DADDM                          ; plus TWOLOG
    CALL POPARG
    CALL DMULT                          ; times z: log10 of the mantissa
    CALL PUSHDF
    LDA TEMP3
    SUI $41                             ; the power of ten
    MOV L,A
    ADD A
    SBB A
    MOV H,A
    CALL CONSIH                         ; as a number
    CALL CONDS
    CALL POPARG
    CALL DADD                           ; plus the power
    LXI H,LN10
    JMP DMULM                           ; times LN(10)

;; Takes the square root of the FAC, for the SQR function.
;;
;; Remarks: Newton's method, seven rounds of g = (x/g + g) / 2, from a first guess in ARG with half the exponent and
;; a first digit from the number's; TEMP3 counts the rounds.
;;
;; In:    FAC = the number, double precision
;; Out:   FAC = its square root
;; Errors: Illegal function call for a negative number
FN_SQR:
    RST 6                               ; SIGN
    RZ                                  ; SQR(0) is 0
    JM FCERR
    CALL DMOVAF                         ; the first guess in ARG
    LDA FAC
    ORA A
    RAR
    ACI $20
    STA ARG                             ; with half the exponent
    LDA FAC+1
    ORA A
    RRC
    ORA A
    RRC
    ANI $33
    ADI $10
    STA ARG+1                           ; and a first digit
    MVI A,$07                           ; seven rounds

FN_SQR_1:
    STA TEMP3
    CALL PUSHDF
    CALL PSHARG
    CALL DDIV                           ; x / g
    CALL POPARG
    CALL DADD                           ; plus g
    LXI H,DHALF
    CALL DMULM                          ; halved
    CALL DMOVAF
    CALL POPDF
    LDA TEMP3
    DCR A
    JNZ FN_SQR_1
    JMP DMOVFA                          ; FAC = the last guess

;; Raises e to the power in the FAC, for the EXP function.
;;
;; Remarks: The power is made one of ten (LOG10E) and split into its whole part n, truncated toward zero, and the
;; fraction f. A fraction above 1/2 has 1/2 taken off and the result multiplied by SQRT10 at the end. Ten to the
;; fraction is (Q(f^2) + f*P(f^2)) / (Q(f^2) - f*P(f^2)), with P's coefficients at EXPCON and Q's at EXPDEN; n is
;; then added to the exponent. An n below -128 gives zero; an n of -128, or one that takes the exponent below its
;; range, overflows. TEMP3 holds n; DTEMP holds the denominator.
;;
;; In:    FAC = the power, double precision
;; Out:   FAC = e to that power
;; Errors: Overflow for an n of 128 or more or of -128, or when n takes the exponent out of its range, or for a
;;   power of ten beyond -32768 to 32767 (FN_CINT)
FN_EXP:
    LXI H,LOG10E
    CALL DMULM                          ; the power of ten
    CALL PUSHDF
    CALL FN_CINT                        ; HL = its whole part, n
    MOV A,L
    RAL
    SBB A
    CMP H
    JZ FN_EXP_2                         ; n fits a signed byte
    MOV A,H
    ORA A
    JP FN_EXP_1                         ; too large: overflow
    CALL VALDBL
    CALL POPDF
    LXI H,DZERO
    JMP DMOVFM                          ; too small: zero

FN_EXP_1:
    JMP OVERR

FN_EXP_2:
    SHLD TEMP3                          ; TEMP3 = n
    CALL FN_CDBL
    CALL DMOVAF
    CALL POPDF
    CALL DSUB                           ; f, the fraction
    LXI H,DHALF
    CALL DCMPM                          ; is it above 1/2?
    PUSH PSW
    JZ FN_EXP_3
    JC FN_EXP_3
    LXI H,DHALF
    CALL DSUBM                          ; yes: f - 1/2

FN_EXP_3:
    CALL PUSHDF
    LXI H,EXPCON
    CALL POLYX                          ; f * P(f^2)
    CALL DSWAP
    LXI H,EXPDEN
    CALL POLYX2                         ; Q(f^2)
    CALL POPARG
    CALL PSHARG
    CALL PUSHDF
    CALL DSUB                           ; Q - f*P
    LXI H,DTEMP
    CALL DMOVMF                         ; kept at DTEMP
    CALL POPARG
    CALL POPDF
    CALL DADD                           ; f*P + Q
    LXI H,DTEMP
    CALL DMOVAM
    CALL DDIV                           ; over Q - f*P
    POP PSW
    JC FN_EXP_4
    JZ FN_EXP_4
    LXI H,SQRT10
    CALL DMULM                          ; times SQR(10) for the half taken off

FN_EXP_4:
    LDA TEMP3
    LXI H,FAC
    MOV C,M
    ADD M                               ; plus n
    MOV M,A
    XRA C
    RP                                  ; the sign kept: done
    JMP OVERR

;; Gives a random number from 0 to below 1, for the RND function.
;;
;; Remarks: RNDX holds the generator's 14 digits. A new one is the last times RNDMUL plus RNDADD, its last 14
;; digits kept (DMULT_3); the result is RNDX's digits taken as a fraction, normalized. RND(0) repeats the last
;; number, and a negative argument is stored in RNDX as the seed before the next is made. DTEMP holds the last
;; number while it is multiplied.
;;
;; In:    FAC = the argument, double precision
;; Out:   FAC = the number
FN_RND:
    RST 6                               ; SIGN
    LXI H,RNDX
    JZ FN_RND_1                         ; RND(0): the last number again
    CM DMOVMF                           ; negative: the argument is the seed
    LXI H,DTEMP
    LXI D,RNDX
    CALL MOV8DH                         ; DTEMP = the last number
    LXI H,RNDMUL
    CALL DMOVAM
    LXI H,RNDADD
    CALL DMOVFM                         ; FAC = RNDADD
    LXI D,DTEMP+7
    CALL DMULT_3                        ; plus the last times RNDMUL
    LXI D,FAC+8
    LXI H,RNDX+1
    MVI B,$07
    CALL MOVE1                          ; keep its last 14 digits
    LXI H,RNDX
    MVI M,$00

FN_RND_1:
    CALL DMOVFM                         ; FAC = RNDX
    LXI H,FAC
    MVI M,$40                           ; as a fraction
    XRA A
    STA FAC+8
    JMP DNORML

;; Starts the random numbers again, copying RNDINI into RNDX, as the variables are cleared (CLEARC).
;;
;; Uses:  A, B, DE, HL
RNDCLR:
    LXI D,RNDINI
    LXI H,RNDX
    JMP MOV8DH

;; Seeds the random numbers with the integer in HL. Nothing in the ROM calls it.
;;
;; Remarks: CONSIH writes only the FAC's first four bytes, so the seed's last four are whatever DFACLO held.
;;
;; In:    HL = the seed
RNDSET:
    CALL CONSIH
    LXI H,RNDX
    JMP DMOVMF

;; Adds the double-precision number at HL to the FAC.
;;
;; In:    HL = the number
;; Out:   FAC = FAC + the number
;; Errors: Overflow
DADDM:
    CALL DMOVAM
    JMP DADD

;; Subtracts the double-precision number at HL from the FAC.
;;
;; In:    HL = the number
;; Out:   FAC = FAC - the number
;; Errors: Overflow
DSUBM:
    CALL DMOVAM
    JMP DSUB

;; Squares the double-precision FAC.
;;
;; Out:   FAC = FAC * FAC
;; Errors: Overflow
DSQUAR:
    LXI H,FAC

;; Multiplies the FAC by the double-precision number at HL.
;;
;; In:    HL = the number
;; Out:   FAC = FAC * the number
;; Errors: Overflow
DMULM:
    CALL DMOVAM
    JMP DMULT

;; Divides the FAC by the double-precision number at HL. Nothing in the ROM calls it.
;;
;; In:    HL = the number
;; Out:   FAC = FAC / the number
;; Errors: Division by zero, Overflow
DDIVM:
    CALL DMOVAM
    JMP DDIV

;; Compares the double-precision FAC with the double-precision number at HL (XDCOMP).
;;
;; In:    HL = the number
;; Out:   A = 1, 0 or $FF (-1) as the FAC is larger, equal or smaller, with the flags to match: carry set for
;;   smaller, zero set for equal; ARG = the number
DCMPM:
    CALL DMOVAM
    JMP XDCOMP

;; Copies the double-precision FAC into ARG.
;;
;; Out:   HL = FAC+8, DE = ARG+8
;; Keeps: C
DMOVAF:
    LXI H,FAC

;; Copies the 8 bytes at HL into ARG.
;;
;; In:    HL = the number
;; Out:   HL = the byte after it, DE = ARG+8
;; Keeps: C
DMOVAM:
    LXI D,ARG

;; Copies the 8 bytes at HL to DE.
;;
;; In:    HL = the source, DE = the destination
;; Out:   HL = the byte after the source, DE = the byte after the destination
;; Keeps: C
MOV8HD:
    XCHG
    CALL MOV8DH
    XCHG
    RET

;; Copies ARG into the FAC, as a double.
;;
;; Keeps: C
DMOVFA:
    LXI H,ARG

;; Copies the 8 bytes at HL into the FAC.
;;
;; In:    HL = the number
;; Out:   HL = the byte after it, DE = FAC+8
;; Keeps: C
DMOVFM:
    LXI D,FAC
    JMP MOV8HD

;; Copies the double-precision FAC to the 8 bytes at HL.
;;
;; In:    HL = where to copy it
;; Out:   HL = the byte after them
;; Keeps: C
DMOVMF:
    LXI D,FAC

;; Copies the 8 bytes at DE to HL.
;;
;; In:    DE = the source, HL = the destination
;; Out:   DE, HL = the bytes after them
;; Keeps: C
MOV8DH:
    MVI B,$08
    JMP MOVE1

;; Exchanges the double-precision FAC with the double on the stack, under the return address.
;;
;; Remarks: The return address waits in FBUFFR. ARG gets the number from the stack.
DSWAP:
    POP H
    SHLD FBUFFR
    CALL POPARG
    CALL PUSHDF
    CALL DMOVFA
    LHLD FBUFFR
    PCHL

;; Makes a negative FAC positive (NEG), and has its caller's result negated: the caller returns through NEG.
;;
;; Remarks: The last three instructions are MBASIC's PSHNEG.
;;
;; In:    FAC = a negative number; NEG flips any sign, so the callers test it first (CM ABSNEG)
ABSNEG:
    CALL NEG
    LXI H,NEG
    XTHL
    PCHL

;; Evaluates the polynomial with the coefficient table at HL for the square of the FAC: P(x^2).
;;
;; In:    FAC = x, HL = the table, as POLY's
;; Out:   FAC = P(x^2)
POLYX2:
    SHLD FBUFFR
    CALL DSQUAR
    LHLD FBUFFR
    JMP POLY

;; Evaluates the odd polynomial x * P(x^2) for the FAC, with the coefficient table at HL.
;;
;; In:    FAC = x, HL = the table, as POLY's
;; Out:   FAC = x * P(x^2)
POLYX:
    SHLD FBUFFR
    CALL PUSHDF
    LHLD FBUFFR
    CALL POLYX2
    CALL POPARG
    JMP DMULT

;; Evaluates the polynomial with the coefficient table at HL for the FAC, by Horner's rule.
;;
;; Remarks: x waits in FBUFFR.
;;
;; In:    FAC = x, HL = the table: a count, then the coefficients in double precision, the highest power's first
;;   and the constant last
;; Out:   FAC = P(x)
POLY:
    MOV A,M                             ; A = the count
    PUSH PSW
    INX H
    PUSH H
    LXI H,FBUFFR
    CALL DMOVMF                         ; FBUFFR = x
    POP H
    CALL DMOVFM                         ; FAC = the first coefficient

POLY_1:
    POP PSW
    DCR A
    RZ
    PUSH PSW
    PUSH H
    LXI H,FBUFFR
    CALL DMULM                          ; times x
    POP H
    CALL DMOVAM                         ; ARG = the next coefficient
    PUSH H
    CALL DADD                           ; added
    POP H
    JMP POLY_1

;; Pushes the double-precision ARG under the return address, its first two bytes on top.
PSHARG:
    LXI H,ARG+7
    JMP PUSHDM

;; Pushes the double-precision FAC under the return address, its first two bytes on top.
PUSHDF:
    LXI H,FAC+7

;; Pushes the 8 bytes ending at HL under the return address, the first two on top.
;;
;; In:    HL = the last byte
;; Out:   DE = the byte before the first
PUSHDM:
    MVI A,$04
    POP D                               ; the return address

PUSHDM_1:
    MOV B,M
    DCX H
    MOV C,M
    DCX H
    PUSH B
    DCR A
    JNZ PUSHDM_1
    XCHG
    PCHL                                ; return

;; Pops a double from under the return address into ARG.
POPARG:
    LXI H,ARG
    JMP POPDM

;; Pops a double from under the return address into the FAC.
POPDF:
    LXI H,FAC

;; Pops a double from under the return address into the 8 bytes at HL.
;;
;; In:    HL = where it goes
;; Out:   DE = the byte after them
POPDM:
    MVI A,$04
    POP D                               ; the return address

POPDM_1:
    POP B
    MOV M,C
    INX H
    MOV M,B
    INX H
    DCR A
    JNZ POPDM_1
    XCHG
    PCHL                                ; return

;; The 14 digits .14389820420821, which RND adds to each product; the first byte, 0, is not used.
RNDADD:
    .byte $00, $14, $38, $98, $20, $42, $08, $21

;; The 14 digits .21132486540519, by which RND multiplies the last number; the first byte, 0, is not used.
RNDMUL:
    .byte $00, $21, $13, $24, $86, $54, $05, $19

;; The 14 digits .40649651372358, RNDX's first value (RNDCLR); the first byte, 0, is not used.
RNDINI:
    .byte $00, $40, $64, $96, $51, $37, $23, $58

;; The double-precision 0.43429448190324, log10(e), which makes EXP's power one of ten.
LOG10E:
    .byte $40, $43, $42, $94, $48, $19, $03, $24

;; The double-precision 0.5, its first two bytes $40 $50 and the rest DZERO's zeros.
DHALF:
    .byte $40, $50

;; The double-precision zero.
DZERO:
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; The double-precision 1.0.
FONE:
    .byte $41, $10, $00, $00, $00, $00, $00, $00

;; The double-precision 0.25, a quarter turn.
FR4:
    .byte $40, $25, $00, $00, $00, $00, $00, $00

;; The double-precision 3.1622776601684, SQR(10).
SQRT10:
    .byte $41, $31, $62, $27, $76, $60, $16, $84

;; The double-precision 0.8685889638065, 2 * log10(e), the constant term of LOG's series.
TWOLOG:
    .byte $40, $86, $85, $88, $96, $38, $06, $50

;; The double-precision 2.302585092994, LN(10).
LN10:
    .byte $41, $23, $02, $58, $50, $92, $99, $40

;; The double-precision 1.5707963267949, pi/2.
PI2:
    .byte $41, $15, $70, $79, $63, $26, $79, $49

;; The double-precision 0.26794919243112, 2 - SQR(3), the tangent of pi/12.
TAN15:
    .byte $40, $26, $79, $49, $19, $24, $31, $12

;; The double-precision 1.7320508075689, SQR(3).
SQRT3:
    .byte $41, $17, $32, $05, $08, $07, $56, $89

;; The double-precision 0.5235987755983, pi/6.
PI6:
    .byte $40, $52, $35, $98, $77, $55, $98, $30

;; The double-precision 0.1591549430919, 1/(2*pi), which makes radians turns.
IN2PI:
    .byte $40, $15, $91, $54, $94, $30, $91, $90

;; EXP's even part Q: 4 coefficients, for POLYX2.
EXPDEN:
    .byte $04, $41, $10, $00, $00, $00, $00, $00, $00, $43, $15, $93, $74, $15, $23, $60
    .byte $31, $44, $27, $09, $31, $69, $40, $85, $16, $44, $44, $97, $63, $35, $57, $40
    .byte $58

;; EXP's odd part P: 3 coefficients, for POLYX.
EXPCON:
    .byte $03, $42, $18, $31, $23, $60, $15, $92, $75, $43, $83, $14, $06, $72, $12, $93
    .byte $71, $44, $51, $78, $09, $19, $91, $51, $62

;; LOG's numerator P: 4 coefficients, for POLY.
LOGP:
    .byte $04, $C0, $71, $43, $33, $82, $15, $32, $26, $41, $62, $50, $36, $51, $12, $79
    .byte $08, $C2, $13, $68, $23, $70, $24, $15, $03, $41, $85, $16, $73, $19, $87, $23
    .byte $89

;; LOG's denominator Q: 5 coefficients, for POLY.
LOGQ:
    .byte $05, $41, $10, $00, $00, $00, $00, $00, $00, $C2, $13, $21, $04, $78, $35, $01
    .byte $56, $42, $47, $92, $52, $56, $04, $38, $73, $C2, $64, $90, $66, $82, $74, $09
    .byte $43, $42, $29, $41, $57, $50, $17, $23, $23

;; SIN's odd polynomial in turns: 8 coefficients, for POLYX; the last is 2*pi.
SINCON:
    .byte $08, $C0, $69, $21, $56, $92, $29, $18, $09, $41, $38, $17, $28, $86, $38, $57
    .byte $71, $C2, $15, $09, $44, $99, $47, $48, $01, $42, $42, $05, $86, $89, $66, $73
    .byte $55, $C2, $76, $70, $58, $59, $68, $32, $91, $42, $81, $60, $52, $49, $27, $55
    .byte $13, $C2, $41, $34, $17, $02, $24, $03, $98, $41, $62, $83, $18, $53, $07, $17
    .byte $96

;; ATN's odd polynomial: 8 coefficients, for POLYX.
;;
;; Remarks: One digit of the fifth coefficient, -1/7, differs on the Tandy 102.
ATNCON:
    .byte $08, $BF, $52, $08, $69, $39, $04, $00, $00, $3F, $75, $30, $71, $49, $13, $48
    .byte $00, $BF, $90, $81, $34, $32, $24, $70, $50, $40, $11, $11, $07, $94, $18, $40
    .byte $29, $C0, $14, $28

.if MODEL = 100
    .byte $56
.else
    .byte $57
.endif

    .byte $08, $55, $48, $84, $40, $19, $99, $99, $99, $94, $89, $67, $C0, $33, $33, $33
    .byte $33, $33, $31, $60, $41, $10, $00, $00, $00, $00, $00, $00

;; Gives the sign of the single- or double-precision FAC.
;;
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Entry: FCOMPS = gives the sign of A's bit 7 turned round, ICOMPS = the sign of A's bit 7, SIGNS = 1 or $FF as
;;   carry is clear or set
;; Keeps: BC, DE, HL
SIGN:
    LDA FAC
    ORA A
    RZ                                  ; an exponent of 0 is zero
    LDA FAC
    JMP ICOMPS

FCOMPS:
    CMA

ICOMPS:
    RAL

SIGNS:
    SBB A
    RNZ
    INR A
    RET

;; Makes the FAC zero, clearing its exponent.
;;
;; Out:   A = 0
;; Keeps: BC, DE, HL
ZERO:
    XRA A
    STA FAC
    RET
