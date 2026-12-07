;; MODEL 100 ROM: THE KEYBOARD'S SCAN AND ITS BUFFER, BREAK, SOUND, THE CLOCK AND CHARACTER DRAWING
;;
;; Runs at $7055-$744B. Model100.asm describes the ROM as a whole and how it is named.

KEYSCN:
    LXI H,INTRET
    PUSH H
    LXI H,KBTICK
    DCR M
    RNZ
    MVI M,$03
    LXI H,KBRAW+8
    LXI D,KBMOD
    CALL KEYMOD
    CMA
    CMP M
    MOV M,A
    CZ BRKKEY
    XRA A
    OUT $B9
    IN $E8
    INR A
    MVI A,$FF
    OUT $B9
    JZ KEYIDL
    MVI A,$7F
    MVI C,$07

KEYSCN_1:
    DCX H
    DCX D
    MOV B,A
    OUT $B9
    IN $E8
    CMA
    CMP M
    MOV M,A
    JNZ KEYSCN_2
    LDAX D
    CMP M
    CNZ KEYNEW

KEYSCN_2:
    MVI A,$FF
    OUT $B9
    MOV A,B
    RRC
    DCR C
    JP KEYSCN_1
    DCX H
    MVI M,$02
    LXI H,KBDBC
    DCR M
    JZ KEYDWN
    INR M
    RM
    LDA KBBIT
    LHLD KBADR
    ANA M
    RZ
    LDA KBCNT
    CPI $02
    RNC
    LXI H,KBRPT
    DCR M
    RNZ
    MVI M,$06
    MVI A,$01
    STA BLKCNT
    JMP KEYDEC

KEYNEW:
    PUSH B
    PUSH H
    PUSH D
    MOV B,A
    MVI A,$80
    MVI E,$07

KEYNEW_1:
    MOV D,A
    ANA M
    JZ KEYNEW_2
    ANA B
    JZ KEYNEW_4

KEYNEW_2:
    MOV A,D
    RRC
    DCR E
    JP KEYNEW_1
    POP D

KEYNEW_3:
    POP H
    MOV A,M
    STAX D
    POP B
    RET

KEYNEW_4:
    LXI H,KBDBC
    INR A
    CMP M
    JNZ KEYNEW_5
    POP D
    POP H
    POP B
    RET

KEYNEW_5:
    MOV M,A
    MOV A,C
    RLC
    RLC
    RLC
    ORA E
    INX H
    MOV M,A
    INX H
    MOV M,D
    POP D
    XCHG
    SHLD KBADR
    XCHG
    JMP KEYNEW_3

BRKKEY:
    LDAX D
    MOV B,A
    MOV A,M
    STAX D
    RLC
    RNC
    MOV A,B
    RLC
    RC
    XTHL
    LXI H,$71C4
    XTHL
    MVI B,$00
    MOV D,B
    MOV A,M
    RRC
    MVI A,$03
    RC
    MVI A,$13
    RET

KEYDWN:
    DCX H
    MVI M,$54
    DCX H
    LDA KBMOD
    MOV M,A

KEYDEC:
    LDA KBKEY
    MOV C,A
    LXI D,$002C
    MOV B,D
    CPI $33
    JC KEYDEC_1
    LXI H,KBBIT
    MOV M,B

KEYDEC_1:
    LDA KBMDS
    RRC
    PUSH PSW
    MOV A,C
    CMP E
    JC KEYDEC_5
    CPI $30
    JNC KEYDEC_2
    POP PSW
    PUSH PSW
    RRC
    JC KEYDEC_5

KEYDEC_2:
    LXI H,D_7CEF
    POP PSW
    JNC KEYDEC_3
    LXI H,D_7CDB

KEYDEC_3:
    DAD B
    MOV A,M
    RLC
    ORA A
    RAR
    MOV C,A
    JNC KEYDEC_14
    CPI $08
    JNC KEYDEC_4
    LDA D_F650
    ANI $E0
    JNZ KEYDEC_4
    LHLD CURLIN
    MOV A,H
    ANA L
    INR A
    JZ KEYDEC_4
    LXI H,KEYTRP
    DAD B
    MOV A,M
    ORA A
    JZ KEYDEC_4
    MOV A,C
    ORI $80
    JMP KEYDEC_13

KEYDEC_4:
    DCR B
    JMP KEYDEC_14

KEYDEC_5:
    POP PSW
    JC KEYDEC_6
    MOV E,B

KEYDEC_6:
    RRC
    PUSH PSW
    JC KEYNUM

KEYDEC_7:
    LXI H,D_7C49
    RRC
    JC KEYDEC_9
    LXI H,D_7CA1
    RRC
    JC KEYDEC_9
    RRC
    JNC KEYDEC_8
    LXI H,D_7BF1
    DAD B
    PUSH D
    MOV D,A
    CALL KEYSRC
    MOV A,D
    POP D
    JZ KEYDEC_11

KEYDEC_8:
    RRC
    CC KEYCAP
    LXI H,D_7BF1

KEYDEC_9:
    DAD D

KEYDEC_10:
    DAD B

KEYDEC_11:
    POP PSW
    MOV A,M
    JNC KEYDEC_12
    CPI $60
    RNC
    ANI $3F
    .byte $DA                           ; JC $C8B7: skips the next two bytes, unless it jumps

KEYDEC_12:
    ORA A
    RZ
    MOV C,A
    ANI $EF
    CPI $03
    JNZ KEYDEC_14
    LDA D_F650
    ANI $C0
    JNZ KEYDEC_14
    MOV A,C

KEYDEC_13:
    STA KBSPC
    CPI $03
    RNZ
    LXI H,KBCNT
    MVI M,$01
    INX H
    JMP KEYDEC_15

KEYDEC_14:
    LXI H,KBCNT
    MOV A,M
    CPI $20
    RZ
    INR M
    RLC
    INX H
    MOV E,A
    DAD D

KEYDEC_15:
    MOV M,C
    INX H
    MOV M,B
    POP PSW

INTRET:
    MVI A,$09
    SIM

INTRET_1:
    POP PSW

INTRET_2:
    POP B
    POP D
    POP H
    EI
    RET

KEYIDL:
    LXI H,KBIDLE
    DCR M
    RNZ
    LXI H,KBRAW
    MVI B,$11
    JMP L_4F0A

KEYNUM:
    MOV A,C
    CPI $1A
    LXI H,D_7C1D
    JC KEYDEC_10
    CPI $2C
    JC KEYNUM_1
    CPI $30
    JC KEYNUM_2

KEYNUM_1:
    POP PSW
    PUSH PSW
    JMP KEYDEC_7

KEYNUM_2:
    SUI $2C
    LXI H,D_7D2F
    MOV C,A
    DAD B
    JMP KEYDEC_11

KEYCAP:
    MOV A,C
    CPI $1A
    RNC
    MVI E,$2C
    RET

KEYSRC:
    MOV A,M
    MVI E,$06
    LXI H,D_7CF9

KEYSRC_1:
    CMP M
    INX H
    RZ
    INX H
    DCR E
    JP KEYSRC_1
    RET

KYREAD:
    CALL INTOFF
    LDA KBCNT
    ORA A
    JZ KYREAD_3
    LXI H,KBCNT+2
    MOV A,M
    ADI $02
    DCX H
    MOV A,M
    PUSH PSW
    DCX H
    DCR M
    MOV A,M
    RLC
    MOV C,A
    INX H
    LXI D,KBCNT+3

KYREAD_1:
    DCR C
    JM KYREAD_2
    LDAX D
    MOV M,A
    INX H
    INX D
    JMP KYREAD_1

KYREAD_2:
    POP PSW

KYREAD_3:
    PUSH PSW
    MVI A,$09
    SIM
    POP PSW
    RET

KEYX:
    CALL BRKCHK
    JZ KEYX_1
    CPI $03
    JNZ KEYX_1
    ORA A
    STC
    RET

KEYX_1:
    LDA KBCNT
    ORA A
    RET

BRKCHK:
    PUSH H
    LXI H,KBSPC
    MOV A,M
    MVI M,$00
    POP H
    ORA A
    RP
    PUSH H
    PUSH B
    LXI H,$F7CA
    MOV C,A
    MVI B,$00
    DAD B
    DAD B
    DAD B
    CALL TRPREQ
    POP B
    POP H
    XRA A
    RET

SHFBRK:
    PUSH B
    IN $B9
    MOV C,A
    CALL KEYMOD
    PUSH PSW
    MOV A,C
    OUT $B9
    POP PSW
    POP B
    ANI $81
    RNZ
    STC
    RET

KEYMOD:
    MVI A,$FF
    OUT $B9
    IN $BA
    ANI $FE
    MOV B,A
    OUT $BA
    IN $E8
    PUSH PSW
    MOV A,B
    INR A
    OUT $BA
    POP PSW
    RET

MUSIC:
    DI
    MOV A,E
    OUT $BC
    MOV A,D
    ORI $40
    OUT $BD
    MVI A,$C3
    OUT $B8
    IN $BA
    ANI $F8
    ORI $20
    OUT $BA

MUSIC_1:
    CALL SHFBRK
    JNC MUSIC_2
    MVI A,$03
    STA KBSPC
    JMP MUSIC_4

MUSIC_2:
    MVI C,$64

MUSIC_3:
    PUSH B
    MVI C,$1E
    CALL DELAY
    POP B
    DCR C
    JNZ MUSIC_3
    DCR B
    JNZ MUSIC_1

MUSIC_4:
    IN $BA
    ORI $04
    OUT $BA
    CALL L_6E83
    EI
    RET

.if MODEL = 100
PIOBLK:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    MOV E,M
    INX H
    MOV D,M
    INX H
    MOV C,M
    INX H
    MOV B,M
    INX H
    MOV A,M
    OUT $70
    DI
    INX H
    MOV A,M
    OUT $71
    INX H
    MOV A,M
    OUT $72

PIOBLK_1:
    MOV A,B
    ORA C
    JZ INTRET_1
    IN $73
    STAX D
    INX D
    DCX B
    JMP PIOBLK_1
.else
USGSTR:
    CALL CHKSTR
    PUSH H
    LHLD FACLO
    LXI D,$F5F0
    RST 3
    XCHG
    CC PUTTMP
    POP H
    RET

RCVDEL:
    CALL RV232C
    RC
    CPI $7F
    STC
    CMC
    RNZ
    MOV B,A
    LDA D_F65B
    CPI $3A
    MOV A,B
    CMC
    RET

    .byte $3C, $C9
.endif

CLKRD:
    .byte $F6                           ; ORI $AF: skips the next byte

CLKWR:
    XRA A
    PUSH PSW
    CALL INTOFF
    MVI A,$03
    CNZ CLKCMD
    MVI A,$01
    CALL CLKCMD
    MVI C,$07
    CALL DELAY
    MVI B,$0A

CLKWR_1:
    MVI C,$04
    MOV D,M

CLKWR_2:
    POP PSW
    PUSH PSW
    JZ CLKWR_3
    IN $BB
    RAR
    MOV A,D
    RAR
    MOV D,A
    XRA A
    JMP CLKWR_4

CLKWR_3:
    MOV A,D
    RRC
    MOV D,A
    MVI A,$10
    RAR
    RAR
    RAR
    RAR
    OUT $B9

CLKWR_4:
    ORI $09
    OUT $B9
    ANI $F7
    OUT $B9
    DCR C
    JNZ CLKWR_2
    MOV A,D
    RRC
    RRC
    RRC
    RRC
    ANI $0F
    MOV M,A
    INX H
    DCR B
    JNZ CLKWR_1
    POP PSW
    MVI A,$02
    CZ CLKCMD
    XRA A
    CALL CLKCMD
    JMP INTON

CLKCMD:
    OUT $B9
    LDA PORTE8
    ORI $04
    OUT $E8
    ANI $FB
    OUT $E8
    RET

CSRBLK:
    CALL INTOFF
    LXI H,KEYSCN
    PUSH H
    LXI H,BLKCNT
    DCR M
    RNZ
    MVI M,$7D
    DCX H
    MOV A,M
    ORA A
    JP CSRBLK_1
    RPO

CSRBLK_1:
    XRI $01
    MOV M,A

CSRINV:
    PUSH H
    LXI H,CELBUF
    MVI D,$00
    CALL LCDCEL
    MVI B,$06
    DCX H

CSRINV_1:
    MOV A,M
    CMA
    MOV M,A
    DCX H
    DCR B
    JNZ CSRINV_1
    INX H
    MVI D,$01
    CALL LCDCEL
    POP H
    RET

HIDCSR:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    CALL INTOFF
    LXI H,CSRSTA
    MOV A,M
    RRC
    CC CSRINV
    MVI M,$80
    JMP INTRET

SHWCSR:
    PUSH PSW
    PUSH H
    CALL INTOFF
    LXI H,CSRSTA
    MOV A,M
    ANI $7F
    MOV M,A
    INX H
    MVI M,$01
    MVI A,$09
    SIM
    POP H
    POP PSW
    RET

DRWCHR:
    CALL INTOFF
    LXI H,$0000
    DAD SP
    SHLD DRWSP
    DCR D
    DCR E
    XCHG
    SHLD CELCOL
    MOV A,C
    LXI D,D_7710
    SUI $20
    JZ DRWCHR_1
    INX D
    CPI $60
    JC DRWCHR_1
    LXI D,$76B1

DRWCHR_1:
    PUSH PSW
    MOV L,A
    MVI H,$00
    MOV B,H
    MOV C,L
    DAD H
    DAD H
    DAD B
    POP PSW
    PUSH PSW
    JC DRWCHR_2
    DAD B

DRWCHR_2:
    DAD D
    POP PSW
    JNC DRWCHR_3
    LXI D,CELBUF
    PUSH D
    MVI B,$05
    CALL L_2542
    XRA A
    STAX D
    POP H

DRWCHR_3:
    MVI D,$01
    CALL LCDCEL

DRWCHR_4:
    XRA A
    STA D_FFF9
    CALL LCDSTP

INTON:
    MVI A,$09
    SIM
    RET

SETCEL:
    CALL INTOFF
    DCR D
    DCR E
    XCHG
    SHLD CELCOL
    JMP INTON
