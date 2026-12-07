;; MODEL 100 ROM: INSERTING AND DELETING IN RAM FILES, THE ROM'S DIRECTORY AND BASIC'S ENTRY
;;
;; Runs at $6B61-$6CD5. Model100.asm describes the ROM as a whole and how it is named.

INSCHR:
    LXI B,$0001
    PUSH PSW
    CALL MAKHOL
    POP B
    RC
    MOV M,B
    INX H
    RET

MAKHOL:
    XCHG
    LHLD STREND
    DAD B
    RC
    MVI A,$88
    SUB L
    MOV L,A
    MVI A,$FF
    SBB H
    MOV H,A
    RC
    DAD SP
    CMC
    RC

OPNHOL:
    PUSH B
    CALL ADJPTR
    LHLD STREND
    MOV A,L
    SUB E
    MOV E,A
    MOV A,H
    SBB D
    MOV D,A
    PUSH D
    MOV E,L
    MOV D,H
    DAD B
    SHLD STREND
    XCHG
    DCX D
    DCX H
    POP B
    MOV A,B
    ORA C
    CNZ MOVDWN
    INX H
    POP B
    RET

MASDEL:
    MOV A,B
    ORA C
    RZ
    PUSH H
    PUSH B
    PUSH H
    DAD B
    XCHG
    LHLD STREND
    XCHG
    MOV A,E
    SUB L
    MOV C,A
    MOV A,D
    SBB H
    MOV B,A
    POP D
    MOV A,B
    ORA C
    CNZ MOVMEM
    XCHG
    SHLD STREND
    POP B
    XRA A
    SUB C
    MOV C,A
    SBB A
    SUB B
    MOV B,A
    POP H

ADJPTR:
    PUSH H
    LHLD COSTRT
    DAD B
    SHLD COSTRT
    LHLD VARTAB
    DAD B
    SHLD VARTAB
    LHLD ARYTAB
    DAD B
    SHLD ARYTAB
    POP H
    RET

MOVMEM:
    MOV A,M
    STAX D
    INX H
    INX D
    DCX B
    MOV A,B
    ORA C
    JNZ MOVMEM
    RET

MOVDWN:
    MOV A,M
    STAX D
    DCX H
    DCX D
    DCX B
    MOV A,B
    ORA C
    JNZ MOVDWN
    RET

ROMDIR:
    .byte $B0, "IlBASIC  ", $00, $B0, $EE, $5D, $54, $45
    .byte "XT   ", $00, $B0, "FQTELCOM "
    .byte $00, $B0, "h[ADDRSS ", $00, $B0, $6F, $5B, $53
    .byte "CHEDL ", $00, $88, $00, $00, $00

.if MODEL = 100
    .byte "Suzuki ", $C8, $00, $00, $00, "Hayas"
    .byte $68, $69, $48, $00, $00, $00, "RickY "
.else
IOCSET:
    STA IOCFLG
    JMP IOCPOL

    .byte $20, $C8, $00, $00, $00

PRTSK2:
    PUSH B
    CALL PRTSKP
    POP B
    RET

    .byte $69, $48, $00, $00, $00

LNKCLR:
    STA D_F809
    JMP LNKFIL_4
.endif

    .byte $20

BASIC:
    CALL SETSTK
    CALL SIGNON
    LXI H,$F999
    SHLD PRGDIR
    LHLD D_F99A
    SHLD TXTTAB

BASRET:
    CALL FNKRST
    CALL FNKSB
    XRA A
    STA D_F650
    INR A
    STA D_FAAD
    LXI H,LLSMSG
    SHLD D_F88A
    CALL LINKER
    CALL RUNC
    JMP READY

LLSMSG:
    .byte "llist", Ascii::CR, $00

SETSTK:
    LHLD VARTAB
    LXI B,$0178
    DAD B
    XCHG
    LHLD MEMSIZ
    RST 3
    JC SETSTK_1
    DCR H

SETSTK_1:
    SHLD STKTOP
    RET

FNKSAV:
    LXI H,FNKTXT
    LXI D,FNKBAS
    JMP FNKRST_1

FNKRST:
    LXI H,FNKBAS
    LXI D,FNKTXT

FNKRST_1:
    MVI B,$80
    JMP CPYMEM

CMDSRC:
    DCX H
    RST 2

CMDSRC_1:
    LDAX D
    INR A
    RZ
    PUSH H
    MVI B,$04

CMDSRC_2:
    LDAX D
    MOV C,A
    CALL MAKUPL
    CMP C
    INX D
    INX H
    JNZ CMDSRC_3
    DCR B
    JNZ CMDSRC_2
    POP PSW
    PUSH H
    XCHG
    MOV E,M
    INX H
    MOV D,M
    XCHG
    POP D
    XTHL
    PUSH H
    XCHG
    INR H
    DCR H
    RET

CMDSRC_3:
    INX D
    DCR B
    JNZ CMDSRC_3
    INX D
    POP H
    JMP CMDSRC_1
