;; MODEL 100 ROM: THE BCD MATH PACKAGE: ABS, SGN, CONVERSIONS, NUMBER INPUT AND OUTPUT
;;
;; Runs at $33F2-$3EEF. Model100.asm describes the ROM as a whole and how it is named.
;;
;; The FAC's moves, signs and comparisons; the conversions between the types (FRCINT is FN_CINT, FRCSNG FN_CSNG and
;; FRCDBL FN_CDBL); the integer arithmetic, and the single-precision arithmetic, which widens to double and goes on in
;; Math1.asm; FIN, which reads a number from text; FOUT and PUFOUT, which write one, free or in a PRINT USING field;
;; and the ^ operator. Most names are Microsoft's, from MBASIC and Level II, where the routine does the same job; the
;; code under them is the Model 100's own for its BCD numbers, and Math1.asm describes their format.

;; Replaces the FAC with its absolute value, for any numeric type (the ABS function).
;;
;; Errors: Type mismatch for a string
FN_ABS:
    CALL VSIGN                          ; A = the sign
    RP                                  ; already positive

;; Negates the FAC, whatever its numeric type.
;;
;; Remarks: An integer goes to INEG, which makes -32768 a single 32768.
;;
;; Errors: Type mismatch for a string
VNEG:
    RST 5                               ; GETYPE
    JM INEG                             ; an integer
    JZ TMERR

;; Flips the sign of the single- or double-precision FAC, unless it is zero.
;;
;; Out:   A = the new sign-and-exponent byte, HL = FAC
;; Keeps: BC, DE
NEG:
    LXI H,FAC
    MOV A,M
    ORA A
    RZ                                  ; zero stays zero
    XRI $80                             ; flip the sign
    MOV M,A
    RET

;; Gives the sign of the FAC as an integer, for the SGN function.
;;
;; Out:   FAC = 1, 0 or -1, an integer
;; Errors: Type mismatch for a string
FN_SGN:
    CALL VSIGN                          ; A = 1, 0 or -1

;; Sign-extends A into HL and stores it as an integer in the FAC.
;;
;; In:    A = the number
;; Out:   HL = the number, FAC = it, an integer
CONIA:
    MOV L,A
    RAL
    SBB A
    MOV H,A
    JMP MAKINT

;; Gives the sign of the FAC, for any numeric type.
;;
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Errors: Type mismatch for a string
VSIGN:
    RST 5                               ; GETYPE
    JZ TMERR
    JP SIGN                             ; single or double
    LHLD FACLO

;; Gives the sign of the integer in HL.
;;
;; In:    HL = the integer
;; Out:   A = 1, 0 or $FF (-1) as it is positive, zero or negative, with the flags to match
;; Keeps: BC, DE, HL
ISIGN:
    MOV A,H
    ORA L
    RZ                                  ; zero
    MOV A,H
    JMP ICOMPS

;; Pushes the single-precision FAC under the return address.
;;
;; Remarks: The sign-and-exponent byte and the first digits end on top, so POP B and POP D take the number back into
;; BCDE: C the sign and exponent, B the first two digits, E and D the rest.
;;
;; Out:   DE = the return address
;; Keeps: BC, HL
PUSHF:
    XCHG
    LHLD FACLO
    XTHL                                ; under the return address
    PUSH H
    LHLD FAC
    XTHL                                ; the first two bytes on top
    PUSH H
    XCHG
    RET

;; Loads the single-precision FAC from the four bytes at HL, as MOVRM reads them, E, D, C, B, not as MOVMF stores
;; them. Nothing in the ROM calls it.
;;
;; In:    HL = the number
MOVFM:
    CALL MOVRM

;; Copies BCDE into the single-precision FAC.
;;
;; In:    BC/DE = the number: C the sign and exponent, B the first digits, E and D the rest
;; Out:   DE = BC
;; Keeps: A, BC, HL
MOVFR:
    XCHG
    SHLD FACLO
    MOV H,B
    MOV L,C
    SHLD FAC
    XCHG
    RET

;; Loads BCDE from the single-precision FAC.
;;
;; Out:   BC/DE = the number, as MOVFR takes it, HL = the FAC's first two bytes
;; Keeps: A
MOVRF:
    LHLD FACLO
    XCHG
    LHLD FAC
    MOV C,L
    MOV B,H
    RET

;; Loads BCDE from the four bytes at HL, a single precision number as it is stored: C, B, E, D.
;;
;; In:    HL = the number
;; Out:   BC/DE = the number, as MOVFR takes it, HL = the byte after it
;; Keeps: A
MOVRMN:
    MOV C,M
    INX H
    MOV B,M
    INX H
    MOV E,M
    INX H
    MOV D,M
    INX H
    RET

;; Loads E, D, C and B from the four bytes at HL, in that order.
;;
;; Remarks: MBASIC's MOVRM, whose numbers are stored low byte first. Here it reads a single as PUSHF left it, as
;; NEXT reads the FOR entry's limit, or two words, as a string's descriptor or the FOR entry's line and text
;; pointer.
;;
;; In:    HL = the bytes
;; Out:   DE = the first word, BC = the second, HL = the byte after them
;; Entry: GETBCD = loads D, C and B, INXHRT = increments HL
;; Keeps: A
MOVRM:
    MOV E,M
    INX H

GETBCD:
    MOV D,M
    INX H
    MOV C,M
    INX H
    MOV B,M

INXHRT:
    INX H
    RET

;; Copies the single-precision FAC to the four bytes at HL.
;;
;; In:    HL = where to copy it
;; Out:   HL = the byte after them, DE = FACLO+2, B = 0
;; Keeps: C
MOVMF:
    LXI D,FAC
    MVI B,$04
    JMP MOVE1

;; Copies the number at HL into ARG, sized by VALTYP.
;;
;; In:    HL = the number, VALTYP = the type, which is the size
;; Out:   HL = the byte after the copy in ARG, DE = the byte after the number, B = 0
;; Keeps: C
VMOVAM:
    LXI D,ARG

;; Copies a number sized by VALTYP from HL to DE.
;;
;; In:    HL = the source, DE = the destination
;; Keeps: C
MOVVFM:
    XCHG

;; Copies a number sized by VALTYP from DE to HL.
;;
;; In:    DE = the source, HL = the destination, VALTYP = the type, which is the size: 2, 3, 4 or 8
;; Out:   DE = the byte after the source, HL = the byte after the destination, B = 0
;; Entry: MOVE1 = copies B bytes
;; Keeps: C
VMOVE:
    LDA VALTYP
    MOV B,A

MOVE1:
    LDAX D
    MOV M,A
    INX D
    INX H
    DCR B
    JNZ MOVE1
    RET

;; Copies B bytes from DE to HL, downward, from the last byte.
;;
;; In:    B = the bytes, DE = the source's last byte, HL = the destination's
;; Out:   DE, HL = the bytes before them, B = 0
;; Keeps: C
MOVE1D:
    LDAX D
    MOV M,A
    DCX D
    DCX H
    DCR B
    JNZ MOVE1D
    RET

;; Copies ARG into the FAC, sized by VALTYP.
;;
;; Keeps: C
VMOVFA:
    LXI H,ARG

;; Copies the number at HL into the FAC, sized by VALTYP.
;;
;; In:    HL = the number
;; Keeps: C
VMOVFM:
    LXI D,MOVVFM
    JMP VMVVFM

;; Copies the FAC into ARG, sized by VALTYP.
;;
;; Keeps: C
VMOVAF:
    LXI H,ARG

;; Copies the FAC to HL, sized by VALTYP.
;;
;; In:    HL = where to copy it
;; Keeps: C
VMOVMF:
    LXI D,VMOVE

;; Goes to the copy routine in DE with DE at the FAC's first byte for its type: FACLO for an integer, else FAC.
;;
;; In:    DE = MOVVFM or VMOVE, HL = the other address
;; Keeps: C
VMVVFM:
    PUSH D
    LXI D,FAC
    LDA VALTYP
    CPI $02
    RNZ
    LXI D,FACLO
    RET

;; Compares BCDE with the single-precision FAC.
;;
;; In:    BC/DE = the number, as MOVFR takes it
;; Out:   A = 1, 0 or $FF (-1) as the FAC is larger, equal or smaller, with the flags to match
;; Keeps: BC, DE
FCOMP:
    MOV A,C
    ORA A
    JZ SIGN                             ; BCDE is zero: the FAC's sign
    LXI H,FCOMPS
    PUSH H                              ; FCOMPS turns the answer round
    RST 6                               ; SIGN: is the FAC zero?
    MOV A,C
    RZ                                  ; yes: BCDE's sign decides
    LXI H,FAC
    XRA M
    MOV A,C
    RM                                  ; the signs differ
    CALL FCOMP_1                        ; compare the bytes
    RAR                                 ; carry: BCDE's byte was smaller
    XRA C
    RET

FCOMP_1:
    MOV A,C
    CMP M
    RNZ
    INX H
    MOV A,B
    CMP M
    RNZ
    INX H
    MOV A,E
    CMP M
    RNZ
    INX H
    MOV A,D
    SUB M
    RNZ
    POP H
    POP H                               ; equal: drop FCOMP_1's return and FCOMPS
    RET

;; Compares the integers HL and DE.
;;
;; In:    HL = the first integer, DE = the second
;; Out:   A = 1, 0 or $FF (-1) as HL is larger, equal or smaller, with the flags to match
;; Keeps: BC, DE, HL
ICOMP:
    MOV A,D
    XRA H
    MOV A,H
    JM ICOMPS
    CMP D
    JNZ ICOMP_1
    MOV A,L
    SUB E
    RZ

ICOMP_1:
    JMP SIGNS

;; Compares the double-precision FAC with ARG.
;;
;; Remarks: The signs decide first; then the bytes are compared from the exponent down, and the answer turned round
;; for negative numbers.
;;
;; Out:   A = 1, 0 or $FF (-1) as the FAC is larger, equal or smaller, with the flags to match
XDCOMP:
    LXI D,ARG
    LDAX D
    ORA A
    JZ SIGN                             ; ARG is zero: the FAC's sign
    LXI H,FCOMPS
    PUSH H
    RST 6                               ; SIGN: is the FAC zero?
    LDAX D
    MOV C,A
    RZ                                  ; yes: ARG's sign decides
    LXI H,FAC
    XRA M
    MOV A,C
    RM                                  ; the signs differ
    MVI B,$08

XDCOMP_1:
    LDAX D
    SUB M
    JNZ XDCOMP_2
    INX D
    INX H
    DCR B
    JNZ XDCOMP_1
    POP B                               ; equal: drop the return to FCOMPS
    RET

XDCOMP_2:
    RAR
    XRA C
    RET

;; Compares ARG with the double-precision FAC, for the relational operators (DBLDSP, Tables.asm): XDCOMP with the
;; answer turned round, as MBASIC's and Level II's DCOMP is.
;;
;; Out:   A = 1, 0 or $FF (-1) as ARG is larger, equal or smaller, with the flags to match
DCOMP:
    CALL XDCOMP
    JNZ FCOMPS
    RET

;; Converts the FAC to an integer in HL, for the CINT function: Microsoft's FRCINT.
;;
;; Remarks: The digits after the point are dropped, so a single or double is truncated toward zero (FACINT).
;;
;; Out:   HL = the integer, FACLO = it, VALTYP = 2
;; Errors: Type mismatch for a string, Overflow outside -32768 to 32767
FN_CINT:
    RST 5                               ; GETYPE
    LHLD FACLO
    RM                                  ; an integer already
    JZ TMERR
    CALL FACINT                         ; DE = the whole part
    JC OVERR
    XCHG

;; Stores HL as an integer in the FAC.
;;
;; In:    HL = the integer
;; Out:   FACLO = HL, VALTYP = 2
;; Entry: VALINT = sets VALTYP to 2, CONISD = sets VALTYP to A
;; Keeps: BC, DE, HL
MAKINT:
    SHLD FACLO

VALINT:
    MVI A,$02

CONISD:
    STA VALTYP
    RET

;; Makes a single-precision FAC of exactly -32768 an integer, returning from its caller.
;;
;; Remarks: For a FAC of -32768 it goes on to CONIS1, whose POP drops CONIS2's own return address, and stores $8000
;; as an integer, returning to the caller's caller; for any other number it returns to its caller.
;;
;; Entry: CONIS1 = pops a return address and stores HL as an integer
CONIS2:
    LXI B,$32C5
    LXI D,$8076
    CALL FCOMP                          ; -32768?
    RNZ                                 ; no
    LXI H,$8000

CONIS1:
    POP D
    JMP MAKINT

;; Converts the FAC to single precision, for the CSNG function: Microsoft's FRCSNG.
;;
;; Remarks: A double is rounded on its seventh and eighth digits (DROUND_1); its other bytes stay in the FAC.
;;
;; Out:   FAC = the number, VALTYP = 4
;; Errors: Type mismatch for a string, Overflow
FN_CSNG:
    RST 5                               ; GETYPE
    RPO                                 ; single already
    JM CONSI                            ; an integer
    JZ TMERR
    CALL VALSNG
    CALL FACLEN
    INX H                               ; the seventh and eighth digits
    MOV A,B
    ORA A
    RAR
    MOV B,A
    JMP DROUND_1                        ; round on them

;; Converts the integer FAC to single precision.
;;
;; Out:   FAC = the number, VALTYP = 4
;; Entry: CONSIH = converts the integer in HL, CONSIH_1 = with A = H, or with A = 0 to take HL as unsigned
;;   (INEG2)
CONSI:
    LHLD FACLO

CONSIH:
    MOV A,H

CONSIH_1:
    ORA A
    PUSH PSW
    CM INEGHL                           ; its magnitude
    CALL VALSNG
    XCHG
    LXI H,$0000
    SHLD FAC
    SHLD FACLO
    MOV A,D
    ORA E
    JZ PPSWRT                           ; zero
    LXI B,$0500                         ; five digits at most
    LXI H,FAC+1
    PUSH H
    LXI H,CONTBL

CONSIH_2:
    MVI A,$FF
    PUSH D
    MOV E,M
    INX H
    MOV D,M
    INX H
    XTHL
    PUSH B

CONSIH_3:
    MOV B,H
    MOV C,L
    DAD D                               ; take the power of ten off
    INR A
    JC CONSIH_3                         ; until it goes below zero
    MOV H,B
    MOV L,C
    POP B
    POP D
    XCHG
    INR C
    DCR C
    JNZ CONSIH_4                        ; past the first digit
    ORA A
    JZ CONSIH_7                         ; a leading zero
    PUSH PSW
    MVI A,$40
    ADD B
    STA FAC                             ; the exponent: the digits left
    POP PSW

CONSIH_4:
    INR C
    XTHL
    PUSH PSW
    MOV A,C
    RAR
    JNC CONSIH_5
    POP PSW
    ADD A
    ADD A
    ADD A
    ADD A
    MOV M,A
    JMP CONSIH_6

CONSIH_5:
    POP PSW
    ORA M
    MOV M,A
    INX H

CONSIH_6:
    XTHL

CONSIH_7:
    MOV A,D
    ORA E
    JZ CONSIH_8
    DCR B
    JNZ CONSIH_2

CONSIH_8:
    POP H
    POP PSW
    RP                                  ; positive
    JMP NEG

;; -10000, -1000, -100, -10 and -1, which CONSIH adds to take an integer's digits.
CONTBL:
    .byte $F0, $D8, $18, $FC, $9C, $FF, $F6, $FF, $FF, $FF

;; Converts the FAC to double precision, for the CDBL function: Microsoft's FRCDBL.
;;
;; Out:   FAC = the number, VALTYP = 8
;; Errors: Type mismatch for a string
FN_CDBL:
    RST 5                               ; GETYPE
    RNC                                 ; double already
    JZ TMERR
    CM CONSI                            ; an integer: single first

;; Converts the single-precision FAC to double precision, clearing the digits after the sixth and the guard byte.
;;
;; Out:   VALTYP = 8
;; Entry: VALDBL = sets VALTYP to 8
CONDS:
    LXI H,$0000
    SHLD DFACLO
    SHLD DFACLO+2
    MOV A,H
    STA FAC+8

VALDBL:
    MVI A,$08
    JMP VALSNG_1

;; Sets VALTYP to single precision.
;;
;; Keeps: BC, DE, HL
VALSNG:
    MVI A,$04

VALSNG_1:
    JMP CONISD

;; Returns if the FAC holds a string.
;;
;; Errors: Type mismatch if it is a number
;; Keeps: BC, DE, HL
CHKSTR:
    RST 5                               ; GETYPE
    RZ
    JMP TMERR

;; Takes the whole part of the single- or double-precision FAC as an integer in DE, truncating toward zero.
;;
;; Remarks: The digits before the point are read into DE, a digit at a time; DDVEND holds the place while they are.
;; A negative result is also stored as the integer FAC (INEGHL), except -32768; a positive one leaves the FAC as it
;; was.
;;
;; Out:   DE = the integer, carry = set if it is outside -32768 to 32767
FACINT:
    LXI H,FACINT_6
    PUSH H                              ; returns through FACINT_6 for overflow
    LXI H,FAC
    MOV A,M
    ANI $7F
    CPI $46                             ; 100000 or more
    RNC
    SUI $41
    JNC FACINT_1                        ; 1 or more
    ORA A
    POP D
    LXI D,$0000                         ; below 1: zero
    RET

FACINT_1:
    INR A
    MOV B,A                             ; B = the digits before the point
    LXI D,$0000
    MOV C,D
    INX H

FACINT_2:
    MOV A,C
    INR C
    RAR
    MOV A,M
    JC FACINT_3                         ; the second digit of a byte
    RAR
    RAR
    RAR
    RAR
    JMP FACINT_4

FACINT_3:
    INX H

FACINT_4:
    ANI $0F
    SHLD DDVEND                         ; keep the place
    MOV H,D
    MOV L,E
    DAD H
    RC
    DAD H
    RC
    DAD D
    RC
    DAD H                               ; times 10
    RC
    MOV E,A
    MVI D,$00
    DAD D                               ; plus the digit
    RC
    XCHG
    LHLD DDVEND
    DCR B
    JNZ FACINT_2
    LXI H,$8000
    RST 3                               ; DCOMPR: above 32768?
    LDA FAC
    RC
    JZ FACINT_5                         ; exactly 32768
    POP H
    ORA A
    RP                                  ; positive: done
    XCHG
    CALL INEGHL                         ; negate it
    XCHG
    ORA A
    RET

FACINT_5:
    ORA A
    RP                                  ; +32768 overflows
    POP H
    RET

FACINT_6:
    STC
    RET

;; Takes one from BC and returns.
DCXBRT:
    DCX B
    RET

;; Truncates the FAC toward zero, for the FIX function.
;;
;; Remarks: INT for a positive number, and for a negative one INT of its magnitude, negated (VNEG).
;;
;; Errors: Type mismatch for a string
FN_FIX:
    RST 5                               ; GETYPE
    RM                                  ; an integer
    RST 6                               ; SIGN
    JP FN_INT                           ; positive: INT
    CALL NEG
    CALL FN_INT
    JMP VNEG

;; Takes the largest whole number not above the FAC, for the INT function: Microsoft's INT.
;;
;; Remarks: The digits after the point are cleared. A negative number that loses a nonzero digit has 1 taken off
;; (FADD or DADD), and one above -1 and below 0 gives the integer -1.
;;
;; Out:   FAC = the result; an integer stays one
;; Errors: Type mismatch for a string
FN_INT:
    RST 5                               ; GETYPE
    RM                                  ; an integer
    LXI H,FAC+8
    MVI C,$0E                           ; 14 digits for a double
    JNC FN_INT_1
    JZ TMERR
    LXI H,FAC+4
    MVI C,$06                           ; 6 for a single

FN_INT_1:
    LDA FAC
    ORA A
    JM FN_INT_3                         ; negative
    ANI $7F
    SUI $41
    JC ZERO                             ; below 1: zero
    INR A
    SUB C
    RNC                                 ; no digits after the point
    CMA
    INR A
    MOV B,A                             ; B = the digits to clear

FN_INT_2:
    DCX H
    MOV A,M
    ANI $F0                             ; clear a second digit
    MOV M,A
    DCR B
    RZ
    XRA A
    MOV M,A                             ; then its first digit too
    DCR B
    JNZ FN_INT_2
    RET

FN_INT_3:
    ANI $7F
    SUI $41
    JNC FN_INT_4
    LXI H,$FFFF                         ; above -1: -1
    JMP MAKINT

FN_INT_4:
    INR A
    SUB C
    RNC
    CMA
    INR A
    MOV B,A
    MVI E,$00

FN_INT_5:
    DCX H
    MOV A,M
    MOV D,A
    ANI $F0
    MOV M,A
    CMP D
    JZ FN_INT_6
    INR E                               ; a nonzero digit dropped

FN_INT_6:
    DCR B
    JZ FN_INT_8
    XRA A
    MOV M,A
    CMP D
    JZ FN_INT_7
    INR E

FN_INT_7:
    DCR B
    JNZ FN_INT_5

FN_INT_8:
    INR E
    DCR E
    RZ                                  ; none dropped: done
    MOV A,C
    CPI $06
    LXI B,$10C1                         ; BCDE = -1
    LXI D,$0000
    JZ FADD                             ; a single: add -1
    XCHG
    SHLD ARG+6
    SHLD ARG+4
    SHLD ARG+2
    MOV H,B
    MOV L,C
    SHLD ARG
    JMP DADD                            ; a double: ARG = -1, added

;; Multiplies BC by DE unsigned into DE, for an array's size or element offset.
;;
;; In:    BC = the multiplicand, DE = the multiplier
;; Out:   DE = the product
;; Errors: Subscript out of range (BSERR) if it passes 65535
;; Keeps: BC, HL
UMULT:
    PUSH H
    LXI H,$0000
    MOV A,B
    ORA C
    JZ UMULT_3
    MVI A,$10

UMULT_1:
    DAD H
    JC BSERR
    XCHG
    DAD H
    XCHG
    JNC UMULT_2
    DAD B
    JC BSERR

UMULT_2:
    DCR A
    JNZ UMULT_1

UMULT_3:
    XCHG
    POP H
    RET

;; Subtracts the integer HL from DE into the FAC, going to floating point on overflow.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE - HL, an integer, or the double FADD leaves
ISUB:
    MOV A,H
    RAL
    SBB A
    MOV B,A
    CALL INEGHL
    MOV A,C
    SBB B
    JMP IADD_1

;; Adds the integers HL and DE into the FAC, going to floating point on overflow.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE + HL, an integer, or the double FADD leaves
;; Entry: IADD_1 = with A = the second's sign extended, for ISUB
IADD:
    MOV A,H
    RAL
    SBB A

IADD_1:
    MOV B,A
    PUSH H
    MOV A,D
    RAL
    SBB A
    DAD D
    ADC B                               ; the sum's 17 bits
    RRC
    XRA H
    JP CONIS1                           ; it fits
    PUSH B
    XCHG
    CALL CONSIH
    POP PSW
    POP H
    CALL PUSHF
    CALL CONSIH
    POP B
    POP D
    JMP FADD                            ; as floating point

;; Multiplies the integers DE and HL into the FAC, going to floating point on overflow.
;;
;; Remarks: Their magnitudes (IMULDV) are multiplied by shifts and adds, then the sign put back; a product above
;; 32768 goes to FMULT, and exactly 32768 to a single, unless it is -32768, which stays an integer.
;;
;; In:    DE = the first operand, HL = the second
;; Out:   FAC = DE * HL, an integer, or a single or double
;; Entry: IMULT_3 = puts the sign in B's bit 7 on the magnitude in HL, popping DE, for IDIV
IMULT:
    MOV A,H
    ORA L
    JZ MAKINT                           ; times zero
    PUSH H
    PUSH D
    CALL IMULDV
    PUSH B
    MOV B,H
    MOV C,L
    LXI H,$0000
    MVI A,$10

IMULT_1:
    DAD H
    JC IMULT_5                          ; overflow
    XCHG
    DAD H
    XCHG
    JNC IMULT_2
    DAD B
    JC IMULT_5

IMULT_2:
    DCR A
    JNZ IMULT_1
    POP B
    POP D

IMULT_3:
    MOV A,H
    ORA A
    JM IMULT_4                          ; 32768 or more
    POP D
    MOV A,B
    JMP INEGA                           ; the sign back

IMULT_4:
    XRI $80
    ORA L
    JZ IMULT_7                          ; exactly 32768
    XCHG
    JMP IMULT_6

IMULT_5:
    POP B
    POP H

IMULT_6:
    CALL CONSIH
    POP H
    CALL PUSHF
    CALL CONSIH
    POP B
    POP D
    JMP FMULT                           ; as floating point

IMULT_7:
    MOV A,B
    ORA A
    POP B
    JM MAKINT                           ; -32768 fits
    PUSH D
    CALL CONSIH
    POP D
    JMP NEG                             ; +32768 as a single

;; Divides the integer DE by HL into the FAC, truncating toward zero (the \ operator).
;;
;; Remarks: A shift-and-subtract loop of 17 steps on the magnitudes: HL holds the remainder and BC the divisor
;; negated. The result's sign goes on through IMULT_3.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   FAC = DE \ HL, an integer, but the single 32768 for -32768 \ -1, DE = the remainder's magnitude, doubled
;; Errors: Division by zero if HL is zero
IDIV:
    MOV A,H
    ORA L
    JZ DV0ERR                           ; division by zero
    CALL IMULDV
    PUSH B
    XCHG
    CALL INEGHL                         ; BC = minus the divisor
    MOV B,H
    MOV C,L
    LXI H,$0000
    MVI A,$11                           ; 17 steps
    PUSH PSW
    ORA A
    JMP IDIV_3

IDIV_1:
    PUSH PSW
    PUSH H
    DAD B
    JNC IDIV_2                          ; it didn't go
    POP PSW
    STC
    JMP IDIV_3

IDIV_2:
    POP H

IDIV_3:
    MOV A,E
    RAL                                 ; the quotient and remainder left
    MOV E,A
    MOV A,D
    RAL
    MOV D,A
    MOV A,L
    RAL
    MOV L,A
    MOV A,H
    RAL
    MOV H,A
    POP PSW
    DCR A
    JNZ IDIV_1
    XCHG
    POP B
    PUSH D                              ; the remainder, for IMOD
    JMP IMULT_3

;; Makes DE and HL positive for an integer multiply or divide, leaving the result's sign in B's bit 7.
;;
;; In:    DE, HL = the operands
;; Out:   HL = the magnitude of DE, DE = the magnitude of HL, B = the operands' high bytes XORed
IMULDV:
    MOV A,H
    XRA D
    MOV B,A
    CALL INEGH
    XCHG

;; Stores the magnitude of the integer in HL as the integer FAC.
;;
;; In:    HL = the integer
;; Out:   HL = its magnitude, FACLO = it
;; Entry: INEGA = negates HL if A is negative
INEGH:
    MOV A,H

INEGA:
    ORA A
    JP MAKINT

;; Negates the integer in HL and stores it as the integer FAC.
;;
;; In:    HL = the integer
;; Out:   HL = its negative, FACLO = it, C = 0, carry = set unless HL was zero
INEGHL:
    XRA A
    MOV C,A
    SUB L
    MOV L,A
    MOV A,C
    SBB H
    MOV H,A
    JMP MAKINT

;; Negates the integer FAC, turning the one overflow case (-32768) into the single-precision 32768.
;;
;; Entry: INEG2 = converts the unsigned value in HL to single precision
INEG:
    LHLD FACLO
    CALL INEGHL
    MOV A,H
    XRI $80
    ORA L
    RNZ                                 ; not -32768

INEG2:
    XRA A
    JMP CONSIH_1

;; Takes the remainder of the integer DE divided by HL into the FAC (the MOD operator).
;;
;; Remarks: The remainder has the sign of the dividend.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   FAC = DE MOD HL, an integer
;; Errors: Division by zero if HL is zero
IMOD:
    PUSH D
    CALL IDIV                           ; DE = the remainder, doubled
    XRA A
    ADD D
    RAR                                 ; halved
    MOV H,A
    MOV A,E
    RAR
    MOV L,A
    CALL VALINT
    POP PSW
    JMP INEGA                           ; the dividend's sign

;; Adds the single-precision number at HL, read by MOVRM (E, D, C, B), to the FAC. Nothing in the ROM calls it.
;;
;; In:    HL = the number
FADDS:
    CALL MOVRM

;; Adds BCDE to the single-precision FAC.
;;
;; Remarks: Both are widened to double precision (MOVAR, CONDS) and added by DADD, so the sum is a double.
;;
;; In:    BC/DE = the number, as MOVFR takes it, FAC = a single
;; Out:   FAC = BCDE + FAC, double precision
;; Errors: Overflow
FADD:
    CALL MOVAR
    CALL CONDS
    JMP DADD

;; Subtracts the single-precision FAC from BCDE, as FADD of its negative.
;;
;; In:    BC/DE = the number, FAC = a single
;; Out:   FAC = BCDE - FAC, double precision
;; Errors: Overflow
FSUB:
    CALL NEG                            ; BCDE plus minus the FAC
    JMP FADD

;; Multiplies the single-precision FAC by BCDE, in double precision (DMULT).
;;
;; In:    BC/DE = the number, FAC = a single
;; Out:   FAC = BCDE * FAC, double precision
;; Errors: Overflow
FMULT:
    CALL MOVAR
    CALL CONDS
    JMP DMULT

;; Pops a single-precision number into BCDE and divides it by the FAC (FDIV), for INTDIV's / on integers.
FDIVT:
    POP B
    POP D

;; Divides BCDE by the single-precision FAC, in double precision (DDIV).
;;
;; In:    BC/DE = the dividend, FAC = the divisor, a single
;; Out:   FAC = BCDE / FAC, double precision
;; Errors: Division by zero, Overflow
FDIV:
    LHLD FACLO
    XCHG
    SHLD FACLO                          ; swap the FAC and BCDE
    PUSH B
    LHLD FAC
    XTHL
    SHLD FAC
    POP B
    CALL MOVAR                          ; ARG = the divisor
    CALL CONDS
    JMP DDIV

;; Copies BCDE into ARG as a double: the single's four bytes, then four zero bytes.
;;
;; In:    BC/DE = the number, as MOVFR takes it
;; Out:   HL = 0
MOVAR:
    XCHG
    SHLD ARG+2
    MOV H,B
    MOV L,C
    SHLD ARG
    LXI H,$0000
    SHLD ARG+4
    SHLD ARG+6
    RET

;; Takes one from A and returns.
DCRART:
    DCR A
    RET

;; Takes one from HL and returns.
DCXHRT:
    DCX H
    RET

;; Pops HL and returns.
POPHRT:
    POP H
    RET

;; Reads the number at HL into the FAC, choosing the type from the number (Microsoft's FIN).
;;
;; Remarks: It starts as an integer while it fits, becomes single precision past 32767, at a point or at an E
;; exponent, and double at a seventh digit, an E exponent on a double, a D exponent or a # suffix; % makes it an
;; integer and ! single. The digits go into the FAC's mantissa as they come, up to 15 of them, and FINE sets the
;; exponent from their count, the point and the E or D part. As the number is read, D counts the digits, B those
;; after the point, C is $FF before the point and 0 after, and E holds the exponent.
;;
;; In:    HL = the text, at the number
;; Out:   FAC = the number, VALTYP = its type, HL = the text after it
;; Errors: Overflow
FIN:
    XCHG
    LXI B,$00FF
    MOV H,B
    MOV L,B
    CALL MAKINT                         ; FAC = 0, an integer; HL = 0
    XCHG
    MOV A,M
    CPI $2D
    PUSH PSW                            ; zero set for a minus, to negate at the end
    JZ FIN_1
    CPI $2B
    JZ FIN_1
    DCX H                               ; no sign: read the first character again

FIN_1:
    RST 2                               ; CHRGTR: carry for a digit
    JC FINDIG
    CPI $2E
    JZ FINDP
    CPI $65
    JZ FIN_2
    CPI $45

FIN_2:
    JNZ FIN_5
    PUSH H                              ; an E: does ELSE or EQV start here?
    RST 2                               ; CHRGTR
    CPI $6C
    JZ FIN_3
    CPI $4C
    JZ FIN_3
    CPI $71
    JZ FIN_3
    CPI $51

FIN_3:
    POP H
    JZ FIN_4                            ; yes: the number ends before it
    RST 5                               ; GETYPE
    JNC FINEX                           ; a double stays double
    XRA A
    JMP FINEX_1                         ; anything else becomes single

FIN_4:
    MOV A,M

FIN_5:
    CPI $25
    JZ FININT
    CPI $23
    JZ FINDBF
    CPI $21
    JZ FINSNF
    CPI $64
    JZ FINEX
    CPI $44
    JNZ FINE

;; Reads a number's E or D exponent into E, after making the number single or double precision (FINFRC).
;;
;; In:    A = nonzero for double precision, zero for single, HL = the text, at the E or D
;; Entry: FINEX_1 = with zero set for single precision, clear for double
;; See:   <MINPLS>
FINEX:
    ORA A

FINEX_1:
    CALL FINFRC
    RST 2                               ; CHRGTR
    PUSH D
    MVI D,$00
    CALL MINPLS                         ; D = $FF for a minus
    MOV C,D                             ; C = the exponent's sign
    POP D

;; Adds the exponent's digits into E, then ends the number at FINE.
;;
;; Remarks: An exponent that would reach 120 or more is made 128.
;;
;; In:    C = $FF for a minus sign, E = the exponent so far, HL = the text
FINEC:
    RST 2                               ; CHRGTR
    JNC FINEC_1                         ; not a digit: the end
    MOV A,E
    CPI $0C                             ; E of 12 or more?
    JNC FINEDO
    RLC
    RLC
    ADD E
    RLC
    ADD M
    SUI $30
    MOV E,A                             ; E = E * 10 + the digit
    JMP FINEC

FINEDO:
    MVI E,$80                           ; cap it at 128
    JMP FINEC

FINEC_1:
    INR C                               ; a minus?
    JNZ FINE
    XRA A
    SUB E
    MOV E,A                             ; negate it

;; Ends the number: sets the FAC's exponent, applies its sign, rounds a double, and makes -32768 an integer.
;;
;; Remarks: The exponent is $40 plus the digits kept, less those after the point, plus E.
;;
;; In:    D = the digits, B = those after the point, E = the exponent, HL = the text after the number, SP = at
;;   the sign flags FIN pushed
;; Out:   FAC = the number
;; Errors: Overflow
FINE:
    RST 5                               ; GETYPE
    JM FINE_1                           ; an integer has no exponent
    LDA FAC
    ORA A
    JZ FINE_1                           ; zero has none
    MOV A,D
    SUB B
    ADD E
    ADI $40
    STA FAC                             ; the exponent
    ORA A
    CM FINE_3                           ; out of range

FINE_1:
    POP PSW
    PUSH H
    CZ VNEG                             ; a leading minus
    RST 5                               ; GETYPE
    JNC FINE_2                          ; a double: round it
    POP H
    RPE                                 ; not single precision
    PUSH H
    LXI H,POPHRT
    PUSH H
    CALL CONIS2                         ; -32768 becomes an integer
    RET

FINE_2:
    CALL DROUND                         ; on the guard digits
    POP H
    RET

FINE_3:
    JMP OVERR

;; Takes a decimal point: the first makes an integer single precision; a second ends the number.
;;
;; In:    C = $FF before the first point, HL = the text, at the point
FINDP:
    RST 5                               ; GETYPE
    INR C                               ; C goes from $FF to 0 at the first point
    JNZ FINE                            ; a second point ends the number
    JNC FINDP_1
    CALL FINFRC                         ; single precision
    LDA FAC
    ORA A
    JNZ FINDP_1
    MOV D,A                             ; still zero: no digits kept

FINDP_1:
    JMP FIN_1

;; Ends a number with a % suffix, making it an integer (FN_CINT).
;;
;; In:    HL = the text, at the %, SP = at the sign flags FIN pushed
FININT:
    RST 2                               ; CHRGTR
    POP PSW
    PUSH H
    LXI H,POPHRT
    PUSH H
    LXI H,FN_CINT                       ; before that, make it an integer
    PUSH H
    PUSH PSW
    JMP FINE

;; Ends a number with a # suffix, making it double precision.
;;
;; Entry: FINSNF = ends a number with a ! suffix, making it single
FINDBF:
    ORA A                               ; nonzero picks double precision

FINSNF:
    CALL FINFRC
    RST 2                               ; CHRGTR
    JMP FINE

;; Makes the FAC single precision if zero is set, double if it is clear.
;;
;; In:    zero = the choice
;; Keeps: BC, DE, HL
FINFRC:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    CZ FN_CSNG
    POP PSW
    CNZ FN_CDBL
    POP B
    POP D
    POP H
    RET

;; Takes the digit at HL into the number being read.
;;
;; Remarks: A leading zero before the point is skipped. An integer is multiplied by 10 and the digit added while it
;; fits (FINDGE), and goes to single precision when it would not (FINDG1, FINDG2). In a single or double the
;; digit is put in the mantissa (FINDGD); a zero before any other digit counts only for the point.
;;
;; In:    A = the digit's character, HL = the text, at the digit, D, B, C = as FIN keeps them
FINDIG:
    SUI $30
    JNZ FINDIG_1                        ; not a zero
    ORA C
    JZ FINDIG_1                         ; after the point it counts
    ANA D
    JZ FIN_1                            ; a leading zero: skip it

FINDIG_1:
    INR D                               ; one more digit kept
    MOV A,D
    CPI $07
    JNZ FINDIG_2
    ORA A
    CALL FINFRC                         ; a seventh digit: double precision

FINDIG_2:
    PUSH D
    MOV A,B
    ADD C
    INR A
    MOV B,A                             ; B counts it if it follows the point
    PUSH B
    PUSH H
    MOV A,M
    SUI $30
    PUSH PSW
    RST 5                               ; GETYPE
    JP FINDGV                           ; not an integer
    LHLD FACLO
    LXI D,$0CCD
    RST 3                               ; DCOMPR: 3277 or more?
    JNC FINDG2                          ; yes: single precision
    MOV D,H
    MOV E,L
    DAD H
    DAD H
    DAD D                               ; times 10
    DAD H
    POP PSW
    MOV C,A
    DAD B
    MOV A,H
    ORA A
    JM FINDG1                           ; past 32767
    SHLD FACLO

FINDGE:
    POP H
    POP B
    POP D
    JMP FIN_1

FINDG1:
    MOV A,C
    PUSH PSW

FINDG2:
    CALL CONSI                          ; single precision

FINDGV:
    POP PSW
    POP H
    POP B
    POP D
    JNZ FINDGD                          ; not a zero
    LDA FAC
    ORA A
    MVI A,$00
    JNZ FINDGD                          ; the number has digits
    MOV D,A                             ; a zero before any other digit
    JMP FIN_1

;; Puts the digit in A into the FAC's mantissa as digit D; past the fifteenth it is dropped.
;;
;; In:    A = the digit, D = its place, from 1
FINDGD:
    PUSH D
    PUSH B
    PUSH H
    PUSH PSW
    LXI H,FAC
    MVI M,$01                           ; a nonzero exponent until FINE
    MOV A,D
    CPI $10
    JC FINDGD_1                         ; fewer than 16
    POP PSW
    JMP FINDGE                          ; drop it

FINDGD_1:
    INR A
    ORA A
    RAR
    MVI B,$00
    MOV C,A
    DAD B                               ; HL = its byte
    POP PSW
    MOV C,A
    MOV A,D
    RAR
    MOV A,C
    JNC FINDGD_2                        ; even: the second digit
    ADD A
    ADD A
    ADD A
    ADD A

FINDGD_2:
    ORA M
    MOV M,A
    JMP FINDGE

;; Prints " in " and then the line number in HL, as in "Break in 100".
;;
;; In:    HL = the line number
INPRT:
    PUSH H
    LXI H,INTXT
    CALL STROUT                         ; " in "
    POP H

;; Prints HL as an unsigned decimal number (FOUT2, then STROUI), for a line number.
;;
;; In:    HL = the integer
LINPRT:
    LXI B,STROUI
    PUSH B                              ; print the text when FOUT2 returns
    CALL MAKINT
    XRA A
    STA TEMP3                           ; no format flags
    LXI H,FBUFFR+1
    MVI M,$20
    ORA M                               ; zero clear
    JMP FOUT2

;; Converts the FAC to text in free format, returning its address in HL.
;;
;; Remarks: A positive number starts with a space, a negative one with -. The number is made double precision first
;; (FOUINI), so a single is printed as the double it converts to, without its trailing zeros.
;;
;; Out:   HL = the text in FBUFFR+1, ending in a zero byte
FOUT:
    XRA A

;; Converts the FAC to text under PRINT USING's format flags.
;;
;; In:    A = the format flags (TEMP3): bit 7 for a fixed field, 6 for commas, 5 to fill with *, 4 for $, 3 for a +
;;   sign, 2 for the sign after the number, 0 for exponential form, B = the digits before the point,
;;   C = the digits after it, counting the point
;; Out:   HL = the text in FBUFFR, or FBUFFR+1 in free format, ending in a zero byte
PUFOUT:
    CALL FOUINI                         ; as a double
    ANI $08
    JZ FOUT1
    MVI M,$2B                           ; a + sign

;; Puts a - at HL for a negative FAC and makes it positive, going on at FOUT2.
;;
;; In:    HL = the sign's place
FOUT1:
    XCHG
    CALL VSIGN                          ; zero set if the value is zero
    XCHG
    JP FOUT2
    MVI M,$2D                           ; a - sign
    PUSH B
    PUSH H
    CALL VNEG                           ; and make it positive
    POP H
    POP B
    ORA H

;; Writes the FAC's digits after the sign at HL, by its type and the format: a field (FOUTFX), zero, free format
;; (FOUFRV) or an integer (FOUTCI and FOUTZS).
;;
;; In:    HL = the sign's place, zero = set if the value is zero, TEMP3 = the format flags
FOUT2:
    INX H
    MVI M,$30                           ; a 0 for a zero value
    LDA TEMP3
    MOV D,A
    RAL                                 ; carry: a fixed field
    LDA VALTYP
    JC FOUTFX                           ; a PRINT USING field
    JZ FOUTZR                           ; zero
    CPI $04
    JNC FOUFRV                          ; single or double: free format
    LXI B,$0000
    CALL FOUTCI                         ; an integer's five digits

;; Blanks, or fills with *, the leading zeros and commas, adding $ and the sign as the format asks.
;;
;; In:    FBUFFR+1 = the formatted number, TEMP3 = the format flags
;; Out:   HL = the number's first character, B = its sign character, zero = clear if the sign goes after
FOUTZS:
    LXI H,FBUFFR+1
    MOV B,M                             ; B = the sign
    MVI C,$20
    LDA TEMP3
    MOV E,A
    ANI $20                             ; fill with *?
    JZ FOTZS1
    MOV A,B
    CMP C
    MVI C,$2A
    JNZ FOTZS1
    MOV A,E
    ANI $04
    JNZ FOTZS1
    MOV B,C

FOTZS1:
    MOV M,C
    RST 2                               ; CHRGTR: the next character
    JZ FOTZS4
    CPI $45
    JZ FOTZS4
    CPI $44
    JZ FOTZS4
    CPI $30
    JZ FOTZS1                           ; a leading zero
    CPI $2C
    JZ FOTZS1                           ; or a comma
    CPI $2E
    JNZ FOTZS2

FOTZS4:
    DCX H
    MVI M,$30                           ; put back a zero

FOTZS2:
    MOV A,E
    ANI $10
    JZ FOTZS3
    DCX H
    MVI M,$24                           ; a $

FOTZS3:
    MOV A,E
    ANI $04
    RNZ
    DCX H
    MOV M,B                             ; the sign before the number
    RET

;; Formats the double-precision FAC in free format: fixed notation from 0.01 to below 10^14, else E notation with
;; one digit before the point.
;;
;; Out:   HL = FBUFFR+1, DE = the end of the text
FOUFRV:
    PUSH H
    CALL FACLEN                         ; B = 14 digits
    MOV D,B
    INR D
    LXI B,$0300
    LDA FAC
    SUI $3F                             ; A = the digits before the point, plus one
    JC FOFRS1                           ; below 0.01: E notation
    INR D
    CMP D
    JNC FOFRS1                          ; too large: E notation
    INR A
    MOV B,A                             ; B = the point's place
    MVI A,$02

FOFRS1:
    SUI $02
    POP H
    PUSH PSW
    CALL FOUTLZ                         ; the point, for a number below 1
    MVI M,$30
    CZ INXHRT
    CALL FOUTCV                         ; the digits

;; Strips the trailing zeros and a bare decimal point, then adds the exponent, if any.
FOFRS2:
    DCX H
    MOV A,M
    CPI $30
    JZ FOFRS2                           ; strip the trailing zeros
    CPI $2E
    CNZ INXHRT                          ; and a bare point
    POP PSW
    JZ FOUTDN                           ; no exponent

;; Writes an E exponent with its sign and two digits at HL, then ends the text.
;;
;; In:    A = the power of ten, the flags set by it, HL = where it goes
;; Out:   HL = FBUFFR+1, DE = the end of the text
FOFLDN:
    MVI M,$45                           ; E
    INX H
    MVI M,$2B
    JP FOUCE1
    MVI M,$2D                           ; or -
    CMA
    INR A

FOUCE1:
    MVI B,$2F

FOUCE2:
    INR B
    SUI $0A                             ; B = the tens digit
    JNC FOUCE2
    ADI $3A
    INX H
    MOV M,B
    INX H
    MOV M,A

;; Ends the formatted text at HL+1 with a zero byte and returns its start.
;;
;; Out:   HL = FBUFFR+1, DE = the end of the text
;; Entry: FOUTDN = ends it at HL
FOUTZR:
    INX H

FOUTDN:
    MVI M,$00
    XCHG
    LXI H,FBUFFR+1
    RET

;; Formats the FAC into a PRINT USING field.
;;
;; Remarks: FOUINI has made every number a double, so the integer branch after JNC FOUFXV, and FFXIFL, are never
;; reached.
;;
;; In:    A = VALTYP, D = the format flags, HL = FBUFFR+2, BC = the field sizes (as PUFOUT's)
;; Out:   HL = the field in FBUFFR, ending in a zero byte
FOUTFX:
    INX H
    PUSH B
    CPI $04
    MOV A,D
    JNC FOUFXV                          ; single or double
    RAR
    JC FFXIFL                           ; exponential form
    LXI B,$0603
    CALL FOUICC
    POP D
    MOV A,D
    SUI $05
    CP FOTZER
    CALL FOUTCI                         ; the integer's digits

;; Writes the zeros after the decimal point of a fixed field, then finishes at FOUTTS.
;;
;; In:    E = the places after the decimal point, counting the point, HL = the end of the digits
FOUTTD:
    MOV A,E
    ORA A
    CZ DCXHRT                           ; no places: drop the point
    DCR A
    CP FOTZER

;; Finishes a fixed field: adds a trailing sign, tidies the leading characters, and makes the number fit.
;;
;; In:    D = the digits wanted before the decimal point, HL = the end of the text, TEMP2 = the decimal point
FOUTTS:
    PUSH H
    CALL FOUTZS
    POP H
    JZ FFXIX1                           ; the sign goes first
    MOV M,B                             ; the sign after the number
    INX H

FFXIX1:
    MVI M,$00
    LXI H,FBUFFR

;; Drops leading characters until the number fits the digits wanted before the point, or marks it with % if it
;; can't.
;;
;; In:    D = the digits wanted before the decimal point, HL = the character before the first to look at
;; Out:   HL = the field's start
;; Entry: FOUBE5 = with HL at the first to look at
FOUBE1:
    INX H

FOUBE5:
    LDA TEMP2
    SUB L
    SUB D
    RZ                                  ; it fits
    MOV A,M
    CPI $20
    JZ FOUBE1
    CPI $2A
    JZ FOUBE1
    DCX H
    PUSH H

FOUBE2:
    PUSH PSW
    LXI B,FOUBE2
    PUSH B
    RST 2                               ; CHRGTR
    CPI $2D
    RZ
    CPI $2B
    RZ
    CPI $24
    RZ
    POP B
    CPI $30
    JNZ FOUBE4
    INX H
    RST 2                               ; CHRGTR
    JNC FOUBE4
    DCX H
    JMP FOUBE1_1

FOUBE3:
    DCX H
    MOV M,A

FOUBE1_1:
    POP PSW
    JZ FOUBE3
    POP B
    JMP FOUBE5

FOUBE4:
    POP PSW
    JZ FOUBE4
    POP H
    MVI M,$25                           ; it doesn't: mark it
    RET

;; Formats a single or double into a PRINT USING field: in exponential form if the format asks, else fixed;
;; a number of 10^14 or more is written in free format after a %.
FOUFXV:
    PUSH H
    RAR
    JC FFXFLV                           ; exponential form
    CALL FACLEN
    MOV D,B
    LDA FAC
    SUI $4F                             ; 10^14 or more?
    JC FFXSDC
    POP H
    POP B
    CALL FOUT                           ; yes: free format
    LXI H,FBUFFR
    MVI M,$25                           ; after a %
    RET

;; Formats a fixed-point field with D significant digits, padding with zeros and dropping the digits that don't
;; fit (FFXXVS).
FFXSDC:
    RST 6                               ; SIGN
    CNZ FOUTNV                          ; A = the power of ten
    POP H
    POP B
    JM FFXXVS                           ; digits after the point
    PUSH B
    MOV E,A
    MOV A,B
    SUB D
    SUB E
    CP FOTZER
    CALL FOUTCD
    CALL FOUTCV
    ORA E
    CNZ FOTZEC
    ORA E
    CNZ FOUTED
    POP D
    JMP FOUTTD

;; Formats a fixed-point value that has digits after the decimal point, dropping those that don't fit
;; (FOUTDV).
FFXXVS:
    MOV E,A
    MOV A,C
    ORA A
    CNZ DCRART
    ADD E
    JM FFXXV8
    XRA A

FFXXV8:
    PUSH B
    PUSH PSW
    CM FOUTDV                           ; drop the digits that don't fit
    POP B
    MOV A,E
    SUB B
    POP B
    MOV E,A
    ADD D
    MOV A,B
    JM FFXXV3
    SUB D
    SUB E
    CP FOTZER
    PUSH B
    CALL FOUTCD
    JMP FFXXV6

FFXXV3:
    CALL FOTZER
    MOV A,C
    CALL FOUTDP
    MOV C,A
    XRA A
    SUB D
    SUB E
    CALL FOTZER
    PUSH B
    MOV B,A
    MOV C,A

FFXXV6:
    CALL FOUTCV
    POP B
    ORA C
    JNZ FFXXV7
    LHLD TEMP2

FFXXV7:
    ADD E
    DCR A
    CP FOTZER
    MOV D,B
    JMP FOUTTS

;; Formats an integer in PRINT USING's exponential form, by converting it to single precision first. Nothing reaches
;; it: FOUINI makes every number a double.
FFXIFL:
    PUSH H
    PUSH D
    CALL CONSI
    POP D

;; Formats a single or double value in PRINT USING's exponential form.
FFXFLV:
    CALL FACLEN
    MOV E,B
    RST 6                               ; SIGN
    PUSH PSW
    CNZ FOUTNV                          ; A = the power of ten
    POP PSW
    POP H
    POP B
    PUSH PSW
    MOV A,C
    ORA A
    PUSH PSW
    CNZ DCRART
    ADD B
    MOV C,A
    MOV A,D
    ANI $04
    CPI $01
    SBB A
    MOV D,A
    ADD C
    MOV C,A
    SUB E
    PUSH PSW
    JP FFXLV1
    CALL FOUTDV                         ; drop the digits that don't fit
    JNZ FFXLV1
    PUSH H
    CALL DSHFRB                         ; rounding made another digit
    LXI H,FAC
    INR M
    POP H

FFXLV1:
    POP PSW
    PUSH B
    PUSH PSW
    JM FFXLV3
    XRA A

FFXLV3:
    CMA
    INR A
    ADD B
    INR A
    ADD D
    MOV B,A
    MVI C,$00
    CZ FOUTLZ
    CALL FOUTCV
    POP PSW
    CP FOTZNC
    CALL FOUTED
    POP B
    POP PSW
    JNZ FFXFLV_1
    CALL DCXHRT
    MOV A,M
    CPI $2E
    CNZ INXHRT
    SHLD TEMP2

FFXFLV_1:
    POP PSW
    LDA FAC
    JZ FFXLV2                           ; no power of ten
    ADD E
    SUB B
    SUB D

FFXLV2:
    PUSH B
    CALL FOFLDN                         ; the exponent
    XCHG
    POP D
    JMP FOUTTS

;; Writes A zeros at HL.
;;
;; In:    A = the count, HL = where they go
;; Out:   HL = after them, A = 0
FOTZER:
    ORA A

FOTZR1:
    RZ
    DCR A
    MVI M,$30
    INX H
    JMP FOTZR1

;; Unless zero is set, writes A zeros at HL, counting each but the first with FOUTED for the point and commas.
;;
;; Entry: FOTZRC = unless zero is set, counts with FOUTED before each zero, FOTZEC = writes at least one zero
FOTZNC:
    JNZ FOTZEC

FOTZRC:
    RZ
    CALL FOUTED

FOTZEC:
    MVI M,$30
    INX H
    DCR A
    JMP FOTZRC

;; Sets B and C for FOUTED for the digits of a fixed field: B = D + E + 1, one more than the digits before the
;; point, and C one more than those before the first comma.
;;
;; Entry: FOUICC = makes C zero unless the format asks for commas
FOUTCD:
    MOV A,E
    ADD D
    INR A
    MOV B,A
    INR A

FOTCD1:
    SUI $03
    JNC FOTCD1
    ADI $05
    MOV C,A

FOUICC:
    LDA TEMP3
    ANI $40
    RNZ
    MOV C,A
    RET

;; Counts the first digit for FOUTED, or, if the point comes before it (B below 1), writes the point and 1 - B
;; zeros.
;;
;; In:    B = the digits before the point, C = those before a comma, HL = where the text goes
;; Out:   C = 0 after a point
FOUTLZ:
    DCR B
    JP FOUTED_1
    SHLD TEMP2
    MVI M,$2E

FOUTLZ_1:
    INX H
    MVI M,$30
    INR B
    MOV C,B
    JNZ FOUTLZ_1
    INX H
    RET

;; Counts a digit: writes the decimal point when B runs out, or a comma when C does.
;;
;; In:    B = one more than the digits left before the point, C = those before the next comma, HL = where the
;;   text goes
;; Out:   HL = after anything written, TEMP2 = the point's place, once written
;; Entry: FOUTED_1 = with B already counted, FOUTDP = writes the point
FOUTED:
    DCR B                               ; the point's place?

FOUTED_1:
    JNZ FOUED1

FOUTDP:
    MVI M,$2E                           ; the point
    SHLD TEMP2
    INX H
    MOV C,B
    RET

FOUED1:
    DCR C                               ; a comma's?
    RNZ
    MVI M,$2C                           ; the comma
    INX H
    MVI C,$03
    RET

;; Writes the single or double FAC's digits at HL, all 6 or 14 of them, counting each with FOUTED, and ends the
;; text with a zero byte.
;;
;; In:    B, C = FOUTED's counts, HL = where they go
;; Keeps: DE
FOUTCV:
    PUSH D
    PUSH H
    PUSH B
    CALL FACLEN
    MOV A,B
    POP B
    POP H
    LXI D,FAC+1                         ; the first digits
    STC                                 ; carry: the first digit of a byte

FOUCD1:
    PUSH PSW
    CALL FOUTED
    LDAX D
    JNC FOUTCV_1
    RAR
    RAR
    RAR
    RAR
    JMP FOUTCV_2

FOUTCV_1:
    INX D

FOUTCV_2:
    ANI $0F
    ADI $30                             ; as a character
    MOV M,A
    INX H
    POP PSW
    DCR A
    CMC                                 ; the other digit next
    JNZ FOUCD1
    JMP FOUTCI_1

;; Writes the integer FAC as five decimal digits at HL, leading zeros included, counting each with FOUTED, and ends
;; the text with a zero byte.
;;
;; In:    B, C = FOUTED's counts, HL = where they go
;; Out:   FACLO = 0
;; Entry: FOUTCI_1 = counts the last place and ends the text, for FOUTCV
;; Keeps: DE
FOUTCI:
    PUSH D
    LXI D,FOITBL
    MVI A,$05

FOUCI1:
    CALL FOUTED
    PUSH B
    PUSH PSW
    PUSH H
    XCHG
    MOV C,M
    INX H
    MOV B,M
    PUSH B
    INX H
    XTHL
    XCHG
    LHLD FACLO
    MVI B,$2F                           ; B counts the subtractions as a digit

FOUCI2:
    INR B
    MOV A,L
    SUB E
    MOV L,A
    MOV A,H
    SBB D
    MOV H,A
    JNC FOUCI2                          ; until it goes below zero
    DAD D
    SHLD FACLO
    POP D
    POP H
    MOV M,B
    INX H
    POP PSW
    POP B
    DCR A
    JNZ FOUCI1

FOUTCI_1:
    CALL FOUTED
    MOV M,A                             ; the zero byte at the end
    POP D
    RET

;; 10000, 1000, 100, 10 and 1, for FOUTCI.
FOITBL:
    .byte $10, $27, $E8, $03, $64, $00, $0A, $00, $01, $00

;; Gives the last byte and the digits of the FAC's mantissa for its type.
;;
;; Out:   HL = FAC+7 and B = 14 for a double, with carry clear, else HL = FAC+3 and B = 6
;; Keeps: C, DE
FACLEN:
    RST 5                               ; GETYPE
    LXI H,FAC+7
    MVI B,$0E
    RNC
    LXI H,FAC+3
    MVI B,$06
    RET

;; Stores the format flags, makes the FAC double precision (FN_CDBL), and puts a space, a positive number's sign,
;; at FBUFFR+1.
;;
;; In:    A = the format flags
;; Out:   HL = FBUFFR+1, TEMP3 = the flags
;; Errors: Type mismatch for a string
;; Keeps: A, BC, DE
FOUINI:
    STA TEMP3
    PUSH PSW
    PUSH B
    PUSH D
    CALL FN_CDBL                        ; double precision
    LXI H,DZERO
    LDA FAC
    ANA A
    CZ DMOVFM                           ; a zero: all its bytes zero
    POP D
    POP B
    POP PSW
    LXI H,FBUFFR+1
    MVI M,$20                           ; a space for the sign
    RET

;; Shifts the FAC's mantissa right by minus A digits and rounds it, for a fixed field's digits that don't fit.
;;
;; Remarks: The exponent stays, so the value is divided by that power of ten.
;;
;; In:    A = minus the digits to drop, zero for none
;; Out:   A = the digits left to the last nonzero one (FOUTSD), plus the A given; 1 for none dropped
;; Keeps: BC, DE, HL
FOUTDV:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    CMA
    INR A
    MOV E,A                             ; E = the digits to drop
    MVI A,$01
    JZ FOUTDV_2
    CALL FACLEN
    PUSH H

FOUTDV_1:
    CALL DSHFRB                         ; one digit right
    DCR E
    JNZ FOUTDV_1
    POP H
    INX H
    MOV A,B
    RRC
    MOV B,A
    CALL DROUND_1                       ; round on the byte after the last digit
    CALL FOUTSD                         ; A = the digits left

FOUTDV_2:
    POP B
    ADD B
    POP B
    POP D
    POP H
    RET

;; Makes the FAC's exponent byte the power of ten that its digits, taken as a whole number, need.
;;
;; Remarks: MBASIC's FOUTNV scales the number by powers of ten to bring it into range; in BCD it is the exponent
;; alone.
;;
;; In:    FAC = a positive number
;; Out:   A = the exponent less $40 and the digits, the flags set by it
;; Keeps: BC, HL
FOUTNV:
    PUSH B
    PUSH H
    CALL FACLEN
    LDA FAC
    SUI $40
    SUB B
    STA FAC                             ; the power of ten
    POP H
    POP B
    ORA A
    RET

;; Counts the FAC's digits up to the last nonzero one.
;;
;; Out:   A = the count, 0 for none
;; Keeps: BC, DE
FOUTSD:
    PUSH B
    CALL FACLEN

FOUTSD_1:
    MOV A,M
    ANI $0F
    JNZ FOUTSD_2
    DCR B
    MOV A,M
    ORA A
    JNZ FOUTSD_2
    DCX H
    DCR B
    JNZ FOUTSD_1

FOUTSD_2:
    MOV A,B
    POP B
    RET

;; Raises the single-precision BCDE to the power in the FAC, in double precision (DPWR), for the ^ operator.
;;
;; In:    BC/DE = the base, FAC = the power
FPWR:
    CALL MOVAR                          ; ARG = the base
    CALL CONDS
    CALL PSHARG
    CALL DSWAP                          ; FAC = the base, the stack the power
    CALL POPARG                         ; ARG = the power

;; Raises the double-precision FAC to the power in ARG, for the ^ operator.
;;
;; Remarks: A power of zero gives 1. A whole power from -32768 to 32767 is done by squaring and multiplying (IPWR's
;; loop), as integers while both are whole numbers and the result fits, else in double precision with the base
;; in FBUFFR; a negative one takes the reciprocal at the end. Any other power is EXP(power * LOG(base)). TEMP8
;; holds the power.
;;
;; In:    FAC = the base, ARG = the power
;; Out:   FAC = the result
;; Errors: Division by zero for zero to a negative power, Illegal function call for a negative base to a power
;;   that is not whole, Overflow
DPWR:
    LDA ARG
    ORA A
    JZ IPWR_1                           ; a power of zero: 1
    MOV H,A
    LDA FAC
    ORA A
    JZ IPWR_3                           ; a base of zero
    CALL PUSHDF
    CALL PWRINT                         ; a whole power?
    JC DPWR_2                           ; no: EXP and LOG
    XCHG
    SHLD TEMP8                          ; TEMP8 = the power
    CALL VALDBL
    CALL POPARG
    CALL PWRINT                         ; a whole base too?
    CALL VALDBL
    LHLD TEMP8
    JNC IPWR_6                          ; yes: as integers
    LDA ARG
    PUSH PSW
    PUSH H
    CALL DMOVFA
    LXI H,FBUFFR
    CALL DMOVMF                         ; FBUFFR = the base
    LXI H,FONE
    CALL DMOVFM                         ; FAC = 1
    POP H
    MOV A,H
    ORA A
    PUSH PSW
    JP DPWR_1
    XRA A
    MOV C,A
    SUB L
    MOV L,A
    MOV A,C
    SBB H
    MOV H,A

DPWR_1:
    PUSH H
    JMP IPWR_9                          ; the double loop

DPWR_2:
    CALL VALDBL
    CALL DMOVFA
    CALL DSWAP
    CALL FN_LOG                         ; LOG of the base
    CALL POPARG
    CALL DMULT                          ; times the power
    JMP FN_EXP                          ; EXP of it

;; Raises the integer DE to the power in HL, for the ^ operator.
;;
;; In:    DE = the base, HL = the power
;; Out:   FAC = the result: an integer while it fits, else double precision; double for a negative power
;; Errors: Division by zero for zero to a negative power, Overflow
IPWR:
    MOV A,H
    ORA L
    JNZ IPWR_2                          ; a nonzero power

IPWR_1:
    LXI H,$0001                         ; a power of zero: 1
    JMP IPWR_5

IPWR_2:
    MOV A,D
    ORA E
    JNZ IPWR_6                          ; a nonzero base

IPWR_3:
    MOV A,H
    RAL
    JNC IPWR_4                          ; zero to a positive power: 0
    JMP DV0ERR                          ; to a negative power

IPWR_4:
    LXI H,$0000

IPWR_5:
    JMP MAKINT

IPWR_6:
    SHLD TEMP8
    PUSH D
    MOV A,H
    ORA A
    PUSH PSW
    CM INEGHL                           ; the power's magnitude
    MOV B,H
    MOV C,L
    LXI H,$0001                         ; HL = the result

IPWR_7:
    ORA A
    MOV A,B
    RAR
    MOV B,A
    MOV A,C
    RAR
    MOV C,A
    JNC IPWR_8                          ; the power's low bit
    CALL PWRMUL                         ; set: the result times the base
    JNZ IPWR_11                         ; too large: on in double precision

IPWR_8:
    MOV A,B
    ORA C
    JZ IPWR_12                          ; no bits left
    PUSH H
    MOV H,D
    MOV L,E
    CALL PWRMUL                         ; the base squared
    XCHG
    POP H
    JZ IPWR_7                           ; still an integer
    PUSH B
    PUSH H
    LXI H,FBUFFR
    CALL DMOVMF                         ; FBUFFR = the base squared
    POP H
    CALL CONSIH
    CALL CONDS

IPWR_9:
    POP B
    MOV A,B
    ORA A
    RAR
    MOV B,A
    MOV A,C
    RAR
    MOV C,A
    JNC IPWR_10                         ; the power's low bit
    PUSH B
    LXI H,FBUFFR
    CALL DMULM                          ; set: the result times the base
    POP B

IPWR_10:
    MOV A,B
    ORA C
    JZ IPWR_12                          ; no bits left
    PUSH B
    CALL PUSHDF
    LXI H,FBUFFR
    PUSH H
    CALL DMOVFM
    POP H
    PUSH H
    CALL DMULM                          ; the base squared
    POP H
    CALL DMOVMF
    CALL POPDF
    JMP IPWR_9

IPWR_11:
    PUSH B
    PUSH D
    CALL DBLARG
    POP H
    CALL CONSIH
    CALL CONDS
    LXI H,FBUFFR
    CALL DMOVMF
    CALL DMOVFA
    POP B
    JMP IPWR_10

IPWR_12:
    POP PSW
    POP B
    RP                                  ; a positive power: done
    LDA VALTYP
    CPI $02
    JNZ IPWR_13
    PUSH B
    CALL CONSIH
    CALL CONDS
    POP B

IPWR_13:
    LDA FAC
    ORA A
    JNZ IPWR_14                         ; a nonzero result
    LHLD TEMP8
    ORA H
    RP
    MOV A,L
    RRC
    ANA B
    JMP OVERR                           ; too small: its reciprocal would overflow

IPWR_14:
    CALL DMOVAF
    LXI H,FONE
    CALL DMOVFM                         ; FAC = 1
    JMP DDIV                            ; over the result

;; Multiplies the integers HL and DE by IMULT, for the integer power.
;;
;; Out:   zero = set if the product is still an integer, then in HL
;; Keeps: BC, DE
PWRMUL:
    PUSH B
    PUSH D
    CALL IMULT
    LDA VALTYP
    CPI $02
    POP D
    POP B
    RET

;; Tells whether ARG is a whole number that fits an integer, for the power.
;;
;; Out:   carry = clear if it is, with DE = it
PWRINT:
    CALL DMOVFA
    CALL PSHARG
    CALL FN_INT                         ; its whole part
    CALL POPARG
    CALL XDCOMP                         ; the same?
    STC
    RNZ                                 ; no
    JMP FACINT                          ; yes: does it fit?
