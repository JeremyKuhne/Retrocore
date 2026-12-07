;; MODEL 100 ROM: THE COLD AND WARM RESETS, THE PRINTER, THE RS-232 PORT AND THE MODEM
;;
;; Runs at $6CD6-$6F45. Model100.asm describes the ROM as a whole and how it is named.

INITIO:
    DI
    LXI H,$FF40
    MVI B,$BD
    CALL L_4F0A
    INR A

IOINIT:
    PUSH PSW
    DI
    MVI A,$19
    SIM
    IN $C8
    MVI A,$43
    OUT $B8
    MVI A,$05
    CALL CLKCMD
    MVI A,$ED
    OUT $BA
    XRA A
    STA PORTE8
    OUT $E8
    OUT $A8

.if MODEL = 100
    CALL IOCPOL
.else
    CALL L_6C2C
.endif

    CALL LCDALL
    XRA A
    OUT $FE
    CALL LCDALL
    MVI A,$3B
    OUT $FE
    CALL LCDSTP
    CALL LCDALL
    MVI A,$39
    OUT $FE
    EI
    CALL IOCSTA
    JNC IOINIT_2

IOINIT_1:
    XRA A

IOINIT_2:
    STA D_FC81
    ORA A
    JZ IOINIT_3
    LDA D_FFFC
    ORA A
    JNZ IOINIT_3
    POP PSW
    RZ
    LHLD VARTAB
    LXI D,$E000
    RST 3
    RNC
    CALL IOCBOT
    PUSH PSW
    JC IOINIT_1

IOINIT_3:
    POP PSW
    RET

PRINTR:
    PUSH B
    MOV C,A

PRINTR_1:
    CALL SHFBRK
    JC PRINTR_3
    IN $BB
    ANI $06
    XRI $02
    JNZ PRINTR_1
    CALL INTOFF
    MOV A,C
    OUT $B9
    LDA PORTE8
    MOV B,A
    ORI $02
    OUT $E8
    MOV A,B
    OUT $E8
    MVI B,$24

PRINTR_2:
    DCR B
    JNZ PRINTR_2
    MVI A,$09
    SIM

PRINTR_3:
    MOV A,C
    POP B
    RET

RCVX:
    LDA XONENA
    ORA A
    JZ RCVX_1
    LDA OWNXOF
    INR A
    RZ

RCVX_1:
    LDA RCVCNT
    ORA A
    RET

RV232C:
    PUSH H
    PUSH D
    PUSH B
    LXI H,INTRET_2
    PUSH H
    LXI H,RCVCNT

RV232C_1:
    CALL SHFBRK
    RC
    CALL RCVX
    JZ RV232C_1
    CPI $03
    CC SENDCQ
    DI
    DCR M
    CALL RCVIDX
    MOV A,M
    XCHG
    INX H
    INX H
    INR M
    DCR M
    RZ
    DCR M
    JZ RV232C_2
    CMP A
    RET

RV232C_2:
    ORI $FF
    RET

RCVINT:
    CALL D_F5FC
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    LXI H,INTRET_1
    PUSH H
    IN $C8
    LXI H,RCVMSK
    ANA M
    MOV C,A
    IN $D8
    ANI $0E
    MOV B,A
    JNZ RCVINT_2
    MOV A,C
    CPI $11
    JZ RCVINT_1
    CPI $13
    JNZ RCVINT_2
    .byte $3E                           ; MVI A,$AF: skips the next byte

RCVINT_1:
    XRA A
    STA RMTXOF
    LDA XONENA
    ORA A
    RNZ

RCVINT_2:
    LXI H,RCVCNT
    MOV A,M
    CPI $40
    RZ
    CPI $28
    CNC SENDCS
    PUSH B
    INR M
    INX H
    CALL RCVIDX
    POP B
    MOV M,C
    MOV A,B
    ORA A
    RZ
    XCHG
    INX H
    DCR M
    INR M
    RNZ
    LDA RCVCNT
    MOV M,A
    RET

RCVIDX:
    INX H
    MOV C,M
    MOV A,C
    INR A
    ANI $3F
    MOV M,A
    XCHG
    LXI H,RCVBUF
    MVI B,$00
    DAD B
    RET

SENDCQ:
    LDA XONENA
    ANA A
    RZ
    LDA AUTXOF
    DCR A
    RNZ
    STA AUTXOF
    PUSH B
    MVI C,$11
    JMP SDCHR

SENDCS:
    LDA XONENA
    ANA A
    RZ
    LDA AUTXOF
    ORA A
    RNZ
    INR A
    STA AUTXOF
    PUSH B
    MVI C,$13
    JMP SDCHR

SD232C:
    PUSH B
    MOV C,A
    CALL XONCHK
    JC SDCHR_1

SDCHR:
    CALL SHFBRK
    JC SDCHR_1
    IN $D8
    ANI $10
    JZ SDCHR
    MOV A,C
    OUT $C8

SDCHR_1:
    MOV A,C
    POP B
    RET

XONCHK:
    LDA XONENA
    ORA A
    RZ
    MOV A,C
    CPI $11
    JNZ XONCHK_1
    XRA A
    STA AUTXOF
    JMP XONCHK_2

XONCHK_1:
    SUI $13
    JNZ XONCHK_3
    DCR A

XONCHK_2:
    STA OWNXOF
    RET

XONCHK_3:
    CALL SHFBRK
    RC
    LDA RMTXOF
    ORA A
    JNZ XONCHK_3
    RET

BAUDST:
    PUSH H
    MOV A,H
    RLC
    LXI H,BAUDTB-2
    MVI D,$00
    MOV E,A
    DAD D
    SHLD BAUDPT
    POP H

BAUDRS:
    PUSH H
    LHLD BAUDPT
    MOV A,M
    OUT $BC
    INX H
    MOV A,M
    OUT $BD
    MVI A,$C3
    OUT $B8
    POP H
    RET

BAUDTB:
    .byte $00, $48, $6B, $45, $00, $42, $00, $41, $80, $40, $40, $40, $20, $40, $10, $40
    .byte $08, $40

INZCOM:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MVI B,$25
    JC INZCOM_1
    MVI H,$03
    MVI B,$2D

INZCOM_1:
    DI
    CALL BAUDST
    MOV A,B
    OUT $BA
    IN $D8
    MOV A,L
    ANI $1F
    OUT $D8
    CALL SERCLR
    DCR A
    STA SEROPN
    JMP INTRET_1

CLSCOM:
    IN $BA
    ORI $C0
    OUT $BA
    XRA A
    STA SEROPN
    RET

EDGWT:
    MVI E,$00

EDGWT_1:
    IN $D8
    ANI $01
    XRA D
    JNZ EDGWT_2
    INR E
    JP EDGWT_1
    RET

EDGWT_2:
    PUSH PSW
    LDA SNDOFF
    ORA A
    CZ BUZZ
    POP PSW
    RET

CARDET:
    PUSH H
    PUSH D
    PUSH B
    LXI H,CARDET_3
    PUSH H
    IN $BB
    ANI $10
    LXI H,$0249
    LXI B,$1A0E
    JNZ CARDET_1
    LXI H,$0427
    LXI B,$0C07

CARDET_1:
    DI
    IN $D8
    ANI $01
    MOV D,A
    CALL EDGWT
    JM CARDET_2
    XRA D
    MOV D,A
    CALL EDGWT

CARDET_2:
    EI
    RM
    MOV A,E
    CMP B
    RNC
    CMP C
    RC
    DCX H
    MOV A,H
    ORA L
    JNZ CARDET_1
    CALL SERCLR
    POP H
    .byte $C2                           ; JNZ $FFF6: skips the next two bytes, unless it jumps

CARDET_3:
    ORI $FF
    JMP POPBDH

XONON:
    .byte $3E                           ; MVI A,$AF: skips the next byte

XONOFF:
    XRA A
    DI
    STA XONENA
    EI
    RET

SERCLR:
    XRA A
    MOV L,A
    MOV H,A
    SHLD RMTXOF
    SHLD RCVCNT
    SHLD RCVIN
    RET
