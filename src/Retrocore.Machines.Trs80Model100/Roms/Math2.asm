;; MODEL 100 ROM: THE BCD MATH PACKAGE: ABS, SGN, CONVERSIONS, NUMBER INPUT AND OUTPUT
;;
;; Runs at $33F2-$3EEF. Model100.asm describes the ROM as a whole and how it is named.

FN_ABS:
    CALL VSIGN
    RP

VNEG:
    RST 5
    JM INEG
    JZ TMERR

NEG:
    LXI H,FAC
    MOV A,M
    ORA A
    RZ
    XRI $80
    MOV M,A
    RET

FN_SGN:
    CALL VSIGN

CONIA:
    MOV L,A
    RAL
    SBB A
    MOV H,A
    JMP MAKINT

VSIGN:
    RST 5
    JZ TMERR
    JP SIGN
    LHLD FACLO

ISIGN:
    MOV A,H
    ORA L
    RZ
    MOV A,H
    JMP ICOMPS

PUSHF:
    XCHG
    LHLD FACLO
    XTHL
    PUSH H
    LHLD FAC
    XTHL
    PUSH H
    XCHG
    RET

MOVFM:
    CALL MOVRM

MOVFR:
    XCHG
    SHLD FACLO
    MOV H,B
    MOV L,C
    SHLD FAC
    XCHG
    RET

MOVRF:
    LHLD FACLO
    XCHG
    LHLD FAC
    MOV C,L
    MOV B,H
    RET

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

MOVMF:
    LXI D,FAC
    MVI B,$04
    JMP MOVE1

VMOVAM:
    LXI D,ARG

MOVVFM:
    XCHG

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

MOVE1D:
    LDAX D
    MOV M,A
    DCX D
    DCX H
    DCR B
    JNZ MOVE1D
    RET

VMOVFA:
    LXI H,ARG

VMOVFM:
    LXI D,MOVVFM
    JMP VMVVFM

VMOVAF:
    LXI H,ARG

VMOVMF:
    LXI D,VMOVE

VMVVFM:
    PUSH D
    LXI D,FAC
    LDA VALTYP
    CPI $02
    RNZ
    LXI D,FACLO
    RET

FCOMP:
    MOV A,C
    ORA A
    JZ SIGN
    LXI H,FCOMPS
    PUSH H
    RST 6
    MOV A,C
    RZ
    LXI H,FAC
    XRA M
    MOV A,C
    RM
    CALL FCOMP_1
    RAR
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
    POP H
    RET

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

XDCOMP:
    LXI D,ARG
    LDAX D
    ORA A
    JZ SIGN
    LXI H,FCOMPS
    PUSH H
    RST 6
    LDAX D
    MOV C,A
    RZ
    LXI H,FAC
    XRA M
    MOV A,C
    RM
    MVI B,$08

XDCOMP_1:
    LDAX D
    SUB M
    JNZ XDCOMP_2
    INX D
    INX H
    DCR B
    JNZ XDCOMP_1
    POP B
    RET

XDCOMP_2:
    RAR
    XRA C
    RET

DCOMP:
    CALL XDCOMP
    JNZ FCOMPS
    RET

FN_CINT:
    RST 5
    LHLD FACLO
    RM
    JZ TMERR
    CALL FACINT
    JC OVERR
    XCHG

MAKINT:
    SHLD FACLO

VALINT:
    MVI A,$02

CONISD:
    STA VALTYP
    RET

CONIS2:
    LXI B,$32C5
    LXI D,$8076
    CALL FCOMP
    RNZ
    LXI H,$8000

CONIS1:
    POP D
    JMP MAKINT

FN_CSNG:
    RST 5
    RPO
    JM CONSI
    JZ TMERR
    CALL VALSNG
    CALL FACLEN
    INX H
    MOV A,B
    ORA A
    RAR
    MOV B,A
    JMP DROUND_1

CONSI:
    LHLD FACLO

CONSIH:
    MOV A,H

CONSIH_1:
    ORA A
    PUSH PSW
    CM INEGHL
    CALL VALSNG
    XCHG
    LXI H,$0000
    SHLD FAC
    SHLD FACLO
    MOV A,D
    ORA E
    JZ PPSWRT
    LXI B,$0500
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
    DAD D
    INR A
    JC CONSIH_3
    MOV H,B
    MOV L,C
    POP B
    POP D
    XCHG
    INR C
    DCR C
    JNZ CONSIH_4
    ORA A
    JZ CONSIH_7
    PUSH PSW
    MVI A,$40
    ADD B
    STA FAC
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
    RP
    JMP NEG

CONTBL:
    .byte $F0, $D8, $18, $FC, $9C, $FF, $F6, $FF, $FF, $FF

FN_CDBL:
    RST 5
    RNC
    JZ TMERR
    CM CONSI

CONDS:
    LXI H,$0000
    SHLD DFACLO
    SHLD DFACLO+2
    MOV A,H
    STA FAC+8

VALDBL:
    MVI A,$08
    JMP VALSNG_1

VALSNG:
    MVI A,$04

VALSNG_1:
    JMP CONISD

CHKSTR:
    RST 5
    RZ
    JMP TMERR

FACINT:
    LXI H,FACINT_6
    PUSH H
    LXI H,FAC
    MOV A,M
    ANI $7F
    CPI $46
    RNC
    SUI $41
    JNC FACINT_1
    ORA A
    POP D
    LXI D,$0000
    RET

FACINT_1:
    INR A
    MOV B,A
    LXI D,$0000
    MOV C,D
    INX H

FACINT_2:
    MOV A,C
    INR C
    RAR
    MOV A,M
    JC FACINT_3
    RAR
    RAR
    RAR
    RAR
    JMP FACINT_4

FACINT_3:
    INX H

FACINT_4:
    ANI $0F
    SHLD DDVEND
    MOV H,D
    MOV L,E
    DAD H
    RC
    DAD H
    RC
    DAD D
    RC
    DAD H
    RC
    MOV E,A
    MVI D,$00
    DAD D
    RC
    XCHG
    LHLD DDVEND
    DCR B
    JNZ FACINT_2
    LXI H,$8000
    RST 3
    LDA FAC
    RC
    JZ FACINT_5
    POP H
    ORA A
    RP
    XCHG
    CALL INEGHL
    XCHG
    ORA A
    RET

FACINT_5:
    ORA A
    RP
    POP H
    RET

FACINT_6:
    STC
    RET

DCXBRT:
    DCX B
    RET

FN_FIX:
    RST 5
    RM
    RST 6
    JP FN_INT
    CALL NEG
    CALL FN_INT
    JMP VNEG

FN_INT:
    RST 5
    RM
    LXI H,FAC+8
    MVI C,$0E
    JNC FN_INT_1
    JZ TMERR
    LXI H,FAC+4
    MVI C,$06

FN_INT_1:
    LDA FAC
    ORA A
    JM FN_INT_3
    ANI $7F
    SUI $41
    JC ZERO
    INR A
    SUB C
    RNC
    CMA
    INR A
    MOV B,A

FN_INT_2:
    DCX H
    MOV A,M
    ANI $F0
    MOV M,A
    DCR B
    RZ
    XRA A
    MOV M,A
    DCR B
    JNZ FN_INT_2
    RET

FN_INT_3:
    ANI $7F
    SUI $41
    JNC FN_INT_4
    LXI H,$FFFF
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
    INR E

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
    RZ
    MOV A,C
    CPI $06
    LXI B,$10C1
    LXI D,$0000
    JZ FADD
    XCHG
    SHLD ARG+6
    SHLD ARG+4
    SHLD ARG+2
    MOV H,B
    MOV L,C
    SHLD ARG
    JMP DADD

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

ISUB:
    MOV A,H
    RAL
    SBB A
    MOV B,A
    CALL INEGHL
    MOV A,C
    SBB B
    JMP IADD_1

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
    ADC B
    RRC
    XRA H
    JP CONIS1
    PUSH B
    XCHG
    CALL CONSIH
    POP PSW
    POP H
    CALL PUSHF
    CALL CONSIH
    POP B
    POP D
    JMP FADD

IMULT:
    MOV A,H
    ORA L
    JZ MAKINT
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
    JC IMULT_5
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
    JM IMULT_4
    POP D
    MOV A,B
    JMP INEGA

IMULT_4:
    XRI $80
    ORA L
    JZ IMULT_7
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
    JMP FMULT

IMULT_7:
    MOV A,B
    ORA A
    POP B
    JM MAKINT
    PUSH D
    CALL CONSIH
    POP D
    JMP NEG

IDIV:
    MOV A,H
    ORA L
    JZ DV0ERR
    CALL IMULDV
    PUSH B
    XCHG
    CALL INEGHL
    MOV B,H
    MOV C,L
    LXI H,$0000
    MVI A,$11
    PUSH PSW
    ORA A
    JMP IDIV_3

IDIV_1:
    PUSH PSW
    PUSH H
    DAD B
    JNC IDIV_2
    POP PSW
    STC
    JMP IDIV_3

IDIV_2:
    POP H

IDIV_3:
    MOV A,E
    RAL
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
    PUSH D
    JMP IMULT_3

IMULDV:
    MOV A,H
    XRA D
    MOV B,A
    CALL INEGH
    XCHG

INEGH:
    MOV A,H

INEGA:
    ORA A
    JP MAKINT

INEGHL:
    XRA A
    MOV C,A
    SUB L
    MOV L,A
    MOV A,C
    SBB H
    MOV H,A
    JMP MAKINT

INEG:
    LHLD FACLO
    CALL INEGHL
    MOV A,H
    XRI $80
    ORA L
    RNZ

INEG2:
    XRA A
    JMP CONSIH_1

IMOD:
    PUSH D
    CALL IDIV
    XRA A
    ADD D
    RAR
    MOV H,A
    MOV A,E
    RAR
    MOV L,A
    CALL VALINT
    POP PSW
    JMP INEGA

FADDS:
    CALL MOVRM

FADD:
    CALL MOVAR
    CALL CONDS
    JMP DADD

FSUB:
    CALL NEG
    JMP FADD

FMULT:
    CALL MOVAR
    CALL CONDS
    JMP DMULT

FDIVT:
    POP B
    POP D

FDIV:
    LHLD FACLO
    XCHG
    SHLD FACLO
    PUSH B
    LHLD FAC
    XTHL
    SHLD FAC
    POP B
    CALL MOVAR
    CALL CONDS
    JMP DDIV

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

DCRART:
    DCR A
    RET

DCXHRT:
    DCX H
    RET

POPHRT:
    POP H
    RET

FIN:
    XCHG
    LXI B,$00FF
    MOV H,B
    MOV L,B
    CALL MAKINT
    XCHG
    MOV A,M
    CPI $2D
    PUSH PSW
    JZ FIN_1
    CPI $2B
    JZ FIN_1
    DCX H

FIN_1:
    RST 2
    JC FINDIG
    CPI $2E
    JZ FINDP
    CPI $65
    JZ FIN_2
    CPI $45

FIN_2:
    JNZ FIN_5
    PUSH H
    RST 2
    CPI $6C
    JZ FIN_3
    CPI $4C
    JZ FIN_3
    CPI $71
    JZ FIN_3
    CPI $51

FIN_3:
    POP H
    JZ FIN_4
    RST 5
    JNC FINEX
    XRA A
    JMP FINEX_1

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

FINEX:
    ORA A

FINEX_1:
    CALL FINFRC
    RST 2
    PUSH D
    MVI D,$00
    CALL MINPLS
    MOV C,D
    POP D

FINEC:
    RST 2
    JNC FINEC_2
    MOV A,E
    CPI $0C
    JNC FINEC_1
    RLC
    RLC
    ADD E
    RLC
    ADD M
    SUI $30
    MOV E,A
    JMP FINEC

FINEC_1:
    MVI E,$80
    JMP FINEC

FINEC_2:
    INR C
    JNZ FINE
    XRA A
    SUB E
    MOV E,A

FINE:
    RST 5
    JM FINE_1
    LDA FAC
    ORA A
    JZ FINE_1
    MOV A,D
    SUB B
    ADD E
    ADI $40
    STA FAC
    ORA A
    CM FINE_3

FINE_1:
    POP PSW
    PUSH H
    CZ VNEG
    RST 5
    JNC FINE_2
    POP H
    RPE
    PUSH H
    LXI H,POPHRT
    PUSH H
    CALL CONIS2
    RET

FINE_2:
    CALL DROUND
    POP H
    RET

FINE_3:
    JMP OVERR

FINDP:
    RST 5
    INR C
    JNZ FINE
    JNC FINDP_1
    CALL FINFRC
    LDA FAC
    ORA A
    JNZ FINDP_1
    MOV D,A

FINDP_1:
    JMP FIN_1

FININT:
    RST 2
    POP PSW
    PUSH H
    LXI H,POPHRT
    PUSH H
    LXI H,FN_CINT
    PUSH H
    PUSH PSW
    JMP FINE

FINDBF:
    ORA A

FINSNF:
    CALL FINFRC
    RST 2
    JMP FINE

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

FINDIG:
    SUI $30
    JNZ FINDIG_1
    ORA C
    JZ FINDIG_1
    ANA D
    JZ FIN_1

FINDIG_1:
    INR D
    MOV A,D
    CPI $07
    JNZ FINDIG_2
    ORA A
    CALL FINFRC

FINDIG_2:
    PUSH D
    MOV A,B
    ADD C
    INR A
    MOV B,A
    PUSH B
    PUSH H
    MOV A,M
    SUI $30
    PUSH PSW
    RST 5
    JP FINDGV
    LHLD FACLO
    LXI D,$0CCD
    RST 3
    JNC FINDG2
    MOV D,H
    MOV E,L
    DAD H
    DAD H
    DAD D
    DAD H
    POP PSW
    MOV C,A
    DAD B
    MOV A,H
    ORA A
    JM FINDG1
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
    CALL CONSI

FINDGV:
    POP PSW
    POP H
    POP B
    POP D
    JNZ FINDGD
    LDA FAC
    ORA A
    MVI A,$00
    JNZ FINDGD
    MOV D,A
    JMP FIN_1

FINDGD:
    PUSH D
    PUSH B
    PUSH H
    PUSH PSW
    LXI H,FAC
    MVI M,$01
    MOV A,D
    CPI $10
    JC FINDGD_1
    POP PSW
    JMP FINDGE

FINDGD_1:
    INR A
    ORA A
    RAR
    MVI B,$00
    MOV C,A
    DAD B
    POP PSW
    MOV C,A
    MOV A,D
    RAR
    MOV A,C
    JNC FINDGD_2
    ADD A
    ADD A
    ADD A
    ADD A

FINDGD_2:
    ORA M
    MOV M,A
    JMP FINDGE

INPRT:
    PUSH H
    LXI H,INTXT
    CALL STROUT
    POP H

LINPRT:
    LXI B,STROUI
    PUSH B
    CALL MAKINT
    XRA A
    STA TEMP3
    LXI H,FBUFFR+1
    MVI M,$20
    ORA M
    JMP FOUT2

FOUT:
    XRA A

PUFOUT:
    CALL FOUINI
    ANI $08
    JZ FOUT1
    MVI M,$2B

FOUT1:
    XCHG
    CALL VSIGN
    XCHG
    JP FOUT2
    MVI M,$2D
    PUSH B
    PUSH H
    CALL VNEG
    POP H
    POP B
    ORA H

FOUT2:
    INX H
    MVI M,$30
    LDA TEMP3
    MOV D,A
    RAL
    LDA VALTYP
    JC FOUTFX
    JZ FOUTZR
    CPI $04
    JNC FOUFRV
    LXI B,$0000
    CALL FOUTCI

FOUTZS:
    LXI H,FBUFFR+1
    MOV B,M
    MVI C,$20
    LDA TEMP3
    MOV E,A
    ANI $20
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
    RST 2
    JZ FOTZS4
    CPI $45
    JZ FOTZS4
    CPI $44
    JZ FOTZS4
    CPI $30
    JZ FOTZS1
    CPI $2C
    JZ FOTZS1
    CPI $2E
    JNZ FOTZS2

FOTZS4:
    DCX H
    MVI M,$30

FOTZS2:
    MOV A,E
    ANI $10
    JZ FOTZS3
    DCX H
    MVI M,$24

FOTZS3:
    MOV A,E
    ANI $04
    RNZ
    DCX H
    MOV M,B
    RET

FOUFRV:
    PUSH H
    CALL FACLEN
    MOV D,B
    INR D
    LXI B,$0300
    LDA FAC
    SUI $3F
    JC FOFRS1
    INR D
    CMP D
    JNC FOFRS1
    INR A
    MOV B,A
    MVI A,$02

FOFRS1:
    SUI $02
    POP H
    PUSH PSW
    CALL FOUTLZ
    MVI M,$30
    CZ INXHRT
    CALL FOUTCV

FOFRS2:
    DCX H
    MOV A,M
    CPI $30
    JZ FOFRS2
    CPI $2E
    CNZ INXHRT
    POP PSW
    JZ FOUTDN

FOFLDN:
    MVI M,$45
    INX H
    MVI M,$2B
    JP FOUCE1
    MVI M,$2D
    CMA
    INR A

FOUCE1:
    MVI B,$2F

FOUCE2:
    INR B
    SUI $0A
    JNC FOUCE2
    ADI $3A
    INX H
    MOV M,B
    INX H
    MOV M,A

FOUTZR:
    INX H

FOUTDN:
    MVI M,$00
    XCHG
    LXI H,FBUFFR+1
    RET

FOUTFX:
    INX H
    PUSH B
    CPI $04
    MOV A,D
    JNC FOUFXV
    RAR
    JC FFXIFL
    LXI B,$0603
    CALL FOUICC
    POP D
    MOV A,D
    SUI $05
    CP FOTZER
    CALL FOUTCI

FOUTTD:
    MOV A,E
    ORA A
    CZ DCXHRT
    DCR A
    CP FOTZER

FOUTTS:
    PUSH H
    CALL FOUTZS
    POP H
    JZ FFXIX1
    MOV M,B
    INX H

FFXIX1:
    MVI M,$00
    LXI H,FBUFFR

FOUBE1:
    INX H

FOUBE5:
    LDA TEMP2
    SUB L
    SUB D
    RZ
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
    RST 2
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
    RST 2
    JNC FOUBE4
    DCX H
    JMP FOUBE3_1

FOUBE3:
    DCX H
    MOV M,A

FOUBE3_1:
    POP PSW
    JZ FOUBE3
    POP B
    JMP FOUBE5

FOUBE4:
    POP PSW
    JZ FOUBE4
    POP H
    MVI M,$25
    RET

FOUFXV:
    PUSH H
    RAR
    JC FFXFLV
    CALL FACLEN
    MOV D,B
    LDA FAC
    SUI $4F
    JC FFXSDC
    POP H
    POP B
    CALL FOUT
    LXI H,FBUFFR
    MVI M,$25
    RET

FFXSDC:
    RST 6
    CNZ FOUTNV
    POP H
    POP B
    JM FFXXVS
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
    CM FOUTDV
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

FFXIFL:
    PUSH H
    PUSH D
    CALL CONSI
    POP D

FFXFLV:
    CALL FACLEN
    MOV E,B
    RST 6
    PUSH PSW
    CNZ FOUTNV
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
    CALL FOUTDV
    JNZ FFXLV1
    PUSH H
    CALL DSHFT1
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
    JNZ FFXLV3_1
    CALL DCXHRT
    MOV A,M
    CPI $2E
    CNZ INXHRT
    SHLD TEMP2

FFXLV3_1:
    POP PSW
    LDA FAC
    JZ FFXLV2
    ADD E
    SUB B
    SUB D

FFXLV2:
    PUSH B
    CALL FOFLDN
    XCHG
    POP D
    JMP FOUTTS

FOTZER:
    ORA A

FOTZR1:
    RZ
    DCR A
    MVI M,$30
    INX H
    JMP FOTZR1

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

FOUTED:
    DCR B

FOUTED_1:
    JNZ FOUED1

FOUTDP:
    MVI M,$2E
    SHLD TEMP2
    INX H
    MOV C,B
    RET

FOUED1:
    DCR C
    RNZ
    MVI M,$2C
    INX H
    MVI C,$03
    RET

FOUTCV:
    PUSH D
    PUSH H
    PUSH B
    CALL FACLEN
    MOV A,B
    POP B
    POP H
    LXI D,FAC+1
    STC

FOUCD1:
    PUSH PSW
    CALL FOUTED
    LDAX D
    JNC FOUCD1_1
    RAR
    RAR
    RAR
    RAR
    JMP FOUCD1_2

FOUCD1_1:
    INX D

FOUCD1_2:
    ANI $0F
    ADI $30
    MOV M,A
    INX H
    POP PSW
    DCR A
    CMC
    JNZ FOUCD1
    JMP FOUTCI_1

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
    MVI B,$2F

FOUCI2:
    INR B
    MOV A,L
    SUB E
    MOV L,A
    MOV A,H
    SBB D
    MOV H,A
    JNC FOUCI2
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
    MOV M,A
    POP D
    RET

FOITBL:
    .byte $10, $27, $E8, $03, $64, $00, $0A, $00, $01, $00

FACLEN:
    RST 5
    LXI H,FAC+7
    MVI B,$0E
    RNC
    LXI H,FAC+3
    MVI B,$06
    RET

FOUINI:
    STA TEMP3
    PUSH PSW
    PUSH B
    PUSH D
    CALL FN_CDBL
    LXI H,DZERO
    LDA FAC
    ANA A
    CZ DMOVFM
    POP D
    POP B
    POP PSW
    LXI H,FBUFFR+1
    MVI M,$20
    RET

FOUTDV:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    CMA
    INR A
    MOV E,A
    MVI A,$01
    JZ FOUTDV_2
    CALL FACLEN
    PUSH H

FOUTDV_1:
    CALL DSHFT1
    DCR E
    JNZ FOUTDV_1
    POP H
    INX H
    MOV A,B
    RRC
    MOV B,A
    CALL DROUND_1
    CALL FOUTSD

FOUTDV_2:
    POP B
    ADD B
    POP B
    POP D
    POP H
    RET

FOUTNV:
    PUSH B
    PUSH H
    CALL FACLEN
    LDA FAC
    SUI $40
    SUB B
    STA FAC
    POP H
    POP B
    ORA A
    RET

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

FPWR:
    CALL MOVAR
    CALL CONDS
    CALL PUSHDA
    CALL DSWAP
    CALL POPDA

DPWR:
    LDA ARG
    ORA A
    JZ IPWR_1
    MOV H,A
    LDA FAC
    ORA A
    JZ IPWR_3
    CALL PUSHDF
    CALL PWRINT
    JC DPWR_2
    XCHG
    SHLD TEMP8
    CALL VALDBL
    CALL POPDA
    CALL PWRINT
    CALL VALDBL
    LHLD TEMP8
    JNC IPWR_6
    LDA ARG
    PUSH PSW
    PUSH H
    CALL DMOVFA
    LXI H,FBUFFR
    CALL DMOVMF
    LXI H,FONE
    CALL DMOVFM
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
    JMP IPWR_9

DPWR_2:
    CALL VALDBL
    CALL DMOVFA
    CALL DSWAP
    CALL FN_LOG
    CALL POPDA
    CALL DMULT
    JMP FN_EXP

IPWR:
    MOV A,H
    ORA L
    JNZ IPWR_2

IPWR_1:
    LXI H,$0001
    JMP IPWR_5

IPWR_2:
    MOV A,D
    ORA E
    JNZ IPWR_6

IPWR_3:
    MOV A,H
    RAL
    JNC IPWR_4
    JMP DV0ERR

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
    CM INEGHL
    MOV B,H
    MOV C,L
    LXI H,$0001

IPWR_7:
    ORA A
    MOV A,B
    RAR
    MOV B,A
    MOV A,C
    RAR
    MOV C,A
    JNC IPWR_8
    CALL PWRMUL
    JNZ IPWR_11

IPWR_8:
    MOV A,B
    ORA C
    JZ IPWR_12
    PUSH H
    MOV H,D
    MOV L,E
    CALL PWRMUL
    XCHG
    POP H
    JZ IPWR_7
    PUSH B
    PUSH H
    LXI H,FBUFFR
    CALL DMOVMF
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
    JNC IPWR_10
    PUSH B
    LXI H,FBUFFR
    CALL DMULM
    POP B

IPWR_10:
    MOV A,B
    ORA C
    JZ IPWR_12
    PUSH B
    CALL PUSHDF
    LXI H,FBUFFR
    PUSH H
    CALL DMOVFM
    POP H
    PUSH H
    CALL DMULM
    POP H
    CALL DMOVMF
    CALL POPDF
    JMP IPWR_9

IPWR_11:
    PUSH B
    PUSH D
    CALL L_7FF4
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
    RP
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
    JNZ IPWR_14
    LHLD TEMP8
    ORA H
    RP
    MOV A,L
    RRC
    ANA B
    JMP OVERR

IPWR_14:
    CALL DMOVAF
    LXI H,FONE
    CALL DMOVFM
    JMP DDIV

PWRMUL:
    PUSH B
    PUSH D
    CALL IMULT
    LDA VALTYP
    CPI $02
    POP D
    POP B
    RET

PWRINT:
    CALL DMOVFA
    CALL PUSHDA
    CALL FN_INT
    CALL POPDA
    CALL XDCOMP
    STC
    RNZ
    JMP FACINT
