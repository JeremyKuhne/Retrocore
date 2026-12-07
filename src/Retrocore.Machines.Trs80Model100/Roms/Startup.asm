;; MODEL 100 ROM: THE COLD START, MAX, BASIC'S SIGN-ON AND THE BYTES-FREE MESSAGE
;;
;; Runs at $7D33-$7FFF. Model100.asm describes the ROM as a whole and how it is named.


.if MODEL = 100
COLD:
    DI
    LXI SP,$FCC0
    LXI H,$2710

COLD_1:
    DCX H
    MOV A,H
    ORA L
    JNZ COLD_1
.else
COLD:
    LXI SP,$FCC0
    DCR A
    JNZ L_1BA8

COLD_1:
    IN $D8
    ANA A
    JP COLD_1
.endif

    MVI A,$43
    OUT $B8
    MVI A,$EC
    OUT $BA
    MVI A,$FF
    OUT $B9
    IN $E8
    ANI $82
    MVI A,$ED
    OUT $BA
    JZ COLDIN
    LHLD D_F5F0
    LXI D,$8A4D
    RST 3
    JNZ COLDIN
    LDA D_FAC1
    MOV D,A
    CALL RAMSIZ
    CMP D
    JNZ COLDIN
    CALL D_F605
    MVI A,$00
    JNZ COLD_2
    DCR A

COLD_2:
    LXI H,$F62A
    CMP M
    JNZ COLDIN
    LHLD D_F5F2
    XCHG
    LXI H,$0000
    SHLD D_F5F2
    LXI H,$9C0B
    RST 3
    JNZ COLD_3
    LHLD PWRSP
    SPHL
    CALL D_F5F6
    CALL IORSM
    LHLD DRWSP
    PUSH H
    CALL REDRAW
    POP H
    MOV A,H
    ANA A
    JZ POPALL
    SPHL
    JMP DRWCHR_4

COLD_3:
    LDA D_F651
    ANA A
    JZ COLD_4
    CALL IORSM
    CALL L_5D53
    CALL REDRAW
    JMP L_5FDD

COLD_4:
    LXI H,$FAAF
    SHLD FNKPTR
    LHLD STKTOP
    SPHL
    CALL D_F5F6
    CALL STKINI
    LXI H,MENU
    PUSH H
    .byte $F6                           ; ORI $AF: skips the next byte

IORSM:
    XRA A
    CALL IOINIT
    XRA A
    STA D_F656
    LDA SEROPN
    ANA A
    RZ
    LXI H,SERSET-1
    RST 2
    CNC INXHRT
    JMP SETSER

COLDIN:
    LXI SP,$F5E6
    CALL RAMSIZ
    MVI B,$90
    LXI D,$F5F0
    LXI H,RAMIMG
    CALL L_2542
    CALL HOOKIN
    MVI A,$0C
    STA D_F930
    MVI A,$64
    STA PWRCNT
    LXI H,D_5B46
    CALL STFNK
    CALL L_6C93
    MVI B,$58
    LXI D,ROMDIR
    LXI H,DIRTBL
    CALL MOVE1
    MVI B,$D1
    XRA A

COLDIN_1:
    MOV M,A
    INX H
    DCR B
    JNZ COLDIN_1
    MVI M,$FF
    CALL D_F605
    JNZ COLDIN_2
    DCR A
    STA D_F62A
    LXI H,$F9BA
    MVI M,$F0
    INX H
    INX H
    INX H
    LXI D,$FAA6
    MVI B,$06
    CALL MOVE1
    MVI M,$20
    INX H
    MVI M,$00

COLDIN_2:
    XRA A
    STA D_F787
    STA D_FCA7
    CALL ST_IPL_2
    STA PWRDUE
    MVI A,$3A
    STA KBUF-1
    LXI H,$FBD4
    SHLD PRMPRV
    SHLD STKTOP
    SHLD MEMSIZ
    MVI A,$01
    STA D_FBB3
    CALL SETMAX
    CALL STKINI
    LHLD D_FAC0
    XRA A
    MOV M,A
    INX H
    SHLD TXTTAB
    SHLD D_F99A
    MOV M,A
    INX H
    MOV M,A
    INX H
    SHLD DOSTRT
    SHLD D_F9A5
    MVI M,$1A
    INX H
    SHLD COSTRT
    SHLD VARTAB
    LXI H,$F999
    SHLD PRGDIR
    CALL NEWPGM
    CALL INITIO
    LXI H,$0000
    SHLD D_F92D
    LXI H,CLKINI
    CALL CLKWR
    JMP MENU

SIGNON:
    LXI H,SGNMSG
    CALL STROUT

BYTFRE:
    LHLD VARTAB
    XCHG
    LHLD STKTOP
    MOV A,L
    SUB E
    MOV L,A
    MOV A,H
    SBB D
    MOV H,A
    LXI B,$FFF2
    DAD B
    CALL LINPRT
    LXI H,BYTMSG
    JMP STROUT

HOOKIN:
    LXI H,$FADA
    LXI B,$1D02
    LXI D,$7FF3

HOOKIN_1:
    MOV M,E
    INX H
    MOV M,D
    INX H
    DCR B
    JNZ HOOKIN_1
    MVI B,$13
    LXI D,FCERR
    DCR C
    JNZ HOOKIN_1
    RET

RAMSIZ:
    LXI H,$C000

RAMSIZ_1:
    MOV A,M
    CMA
    MOV M,A
    CMP M
    CMA
    MOV M,A
    MOV A,H
    JNZ RAMSIZ_2
    INR L
    JNZ RAMSIZ_1
    SUI $20
    MOV H,A
    JM RAMSIZ_1

RAMSIZ_2:
    MVI L,$00
    ADI $20
    MOV H,A
    SHLD D_FAC0
    RET

CLKINI:
    .byte $00, $00, $00, $00, $00, $00, $01, $00, $00, $01

ST_MAX:
    RST 1
    .byte TK_FILES                      ; SYNCHR
    RST 1
    .byte TK_EQUAL                      ; SYNCHR
    CALL GETBYT
    JNZ SNERR
    CPI $10
    JNC FCERR
    SHLD TEMP
    PUSH PSW
    CALL L_4E22
    POP PSW
    CALL SETMAX
    CALL CLEARC_1
    JMP NEWSTT

SETMAX:
    PUSH PSW
    LHLD HIMEM
    LXI D,$FEF5

SETMAX_1:
    DAD D
    DCR A
    JP SETMAX_1
    XCHG
    LHLD STKTOP
    MOV B,H
    MOV C,L
    LHLD MEMSIZ
    MOV A,L
    SUB C
    MOV L,A
    MOV A,H
    SBB B
    MOV H,A
    POP PSW
    PUSH H
    PUSH PSW
    LXI B,$008C
    DAD B
    MOV B,H
    MOV C,L
    LHLD VARTAB
    DAD B
    RST 3
    JNC OMERR
    POP PSW
    STA MAXFIL
    MOV L,E
    MOV H,D
    SHLD D_FC83
    DCX H
    DCX H
    SHLD MEMSIZ
    POP B
    MOV A,L
    SUB C
    MOV L,A
    MOV A,H
    SBB B
    MOV H,A
    SHLD STKTOP
    DCX H
    DCX H
    POP B
    SPHL
    PUSH B
    LDA MAXFIL
    MOV L,A
    INR L
    MVI H,$00
    DAD H
    DAD D
    XCHG
    PUSH D
    LXI B,$0109

SETMAX_2:
    MOV M,E
    INX H
    MOV M,D
    INX H
    XCHG
    MVI M,$00
    DAD B
    XCHG
    DCR A
    JP SETMAX_2
    POP H
    LXI B,$0009
    DAD B
    SHLD D_FC87
    RET

BYTMSG:
    .byte " Bytes free", $00

SGNMSG:
    .byte "TRS-80 Model 100"
    .byte " Software", Ascii::CR, Ascii::LF, "Copr."
    .byte " 1983 Microsoft", Ascii::CR
    .byte $0A, $00

HOOK:
    XTHL
    PUSH PSW
    MOV A,M
    STA D_FAC9
    POP PSW
    INX H
    XTHL
    PUSH H
    PUSH B
    PUSH PSW
    LXI H,$FADA
    LDA D_FAC9
    MOV C,A
    MVI B,$00
    DAD B
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    POP PSW
    POP B
    XTHL
    RET

DBLARG:
    CALL FN_CDBL
    JMP DMOVAF

.if MODEL = 100
    .byte $00, $00, $00, $00, $00, $00
.else
BUFCOM:
    LXI H,BUFMIN
    MVI M,$2C
    RET
.endif

