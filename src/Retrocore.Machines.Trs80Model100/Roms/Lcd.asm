;; MODEL 100 ROM: THE SCREEN'S CONTROLS, ESCAPE SEQUENCES AND FUNCTION-KEY LINE
;;
;; Runs at $4222-$4643. Model100.asm describes the ROM as a whole and how it is named.

CRLF:
    MVI A,$0D
    RST 4
    MVI A,$0A
    RST 4
    RET

ST_BEEP:
    MVI A,$07
    RST 4
    RET

HOME:
    MVI A,$0B
    RST 4
    RET

CLS:
    MVI A,$0C
    RST 4
    RET

SETSYS:
    MVI A,$54
    JMP ESCA

RSTSYS:
    MVI A,$55
    JMP ESCA

LOCK:
    MVI A,$56
    JMP ESCA

UNLOCK:
    MVI A,$57
    JMP ESCA

CURSON:
    MVI A,$50
    JMP ESCA

CUROFF:
    MVI A,$51
    JMP ESCA

DELLIN:
    MVI A,$4D
    JMP ESCA

INSLIN:
    MVI A,$4C
    JMP ESCA

ERAEOL:
    MVI A,$4B
    JMP ESCA

ESCRSM:
    MVI A,$58
    JMP ESCA

REVIF:
    ORA M
    RZ

ENTREV:
    MVI A,$70
    JMP ESCA

EXTREV:
    MVI A,$71

ESCA:
    PUSH PSW
    MVI A,$1B
    RST 4
    POP PSW
    RST 4
    RET

BOTLIN:
    LHLD SCRLIN
    MVI H,$01

POSIT:
    MVI A,$59
    CALL ESCA
    MOV A,L
    ADI $1F
    RST 4
    MOV A,H
    ADI $1F
    RST 4
    RET

ERAFNK:
    LDA SYSLIN
    ANA A
    RZ
    CALL RSTSYS
    LHLD CSRY
    PUSH H
    CALL BOTLIN
    CALL ERAEOL
    POP H
    CALL POSIT
    CALL ESCRSM
    XRA A
    RET

STDSPF:
    CALL STFNK

DSPFNK:
    LHLD CSRY
    LDA SCRLIN
    CMP L
    JNZ DSPFNK_1
    PUSH H
    CALL PRVSCR
    MVI L,$01
    CALL POSIT
    CALL DELLIN
    POP H
    DCR L

DSPFNK_1:
    PUSH H
    CALL RSTSYS
    CALL BOTLIN
    LXI H,$F789
    MVI E,$08
    LDA REVFLG
    PUSH PSW
    CALL EXTREV

DSPFNK_2:
    LDA LINLEN
    CPI $28
    LXI B,$040C
    JZ DSPFNK_3
    LXI B,$0907

DSPFNK_3:
    PUSH H
    LXI H,$FAC3
    MOV A,E
    SUI $06
    JZ DSPFNK_4
    DCR A
    DCX H

DSPFNK_4:
    CZ REVIF
    POP H
    CALL KEYTXT
    DAD B
    CALL EXTREV
    DCR E
    CNZ OUTSPC
    JNZ DSPFNK_2
    CALL ERAEOL
    CALL SETSYS
    POP PSW
    ANA A
    CNZ ENTREV
    POP H
    CALL POSIT
    CALL ESCRSM
    XRA A
    RET

DSP:
    PUSH H
    PUSH D
    PUSH B
    PUSH PSW
    RST 7
    .byte $08                           ; the hook's offset in the table at $FADA
    CALL DSP_1
    JMP L_14ED

DSP_1:
    MOV C,A
    XRA A
    STA D_FAC7
    LDA SCRNUM
    ANA A
    JNZ DSP_4
    CALL DSP_2
    LHLD CSRY
    SHLD LCDCSR
    RET

DSP_2:
    CALL HIDCSR
    CALL DSPCHR

DSP_3:
    LHLD CSRY
    XCHG
    CALL SETCEL
    LDA CSRFLG
    ANA A
    RZ
    JMP SHWCSR

DSP_4:
    RST 7
    .byte $3C                           ; the hook's offset in the table at $FADA

DSPCHR:
    LXI H,ESCSTA
    MOV A,M
    ANA A
    JNZ DSPESC
    MOV A,C
    LHLD CSRY
    CPI $09
    JZ DSPTAB
    CPI $7F
    JZ DSPDEL
    CPI $20
    JC DSPCTL
    CALL DSPPUT
    CALL DSPRHT
    RNZ
    MVI H,$01
    JMP DSPLF

DSPCTL:
    LXI H,$4388
    MVI C,$08

DSPCTL_1:
    INX H
    INX H
    DCR C
    RM
    CMP M
    INX H
    JNZ DSPCTL_1
    MOV A,M
    INX H
    MOV H,M
    MOV L,A
    PUSH H
    LHLD CSRY
    RET

LCDCTL:
    DISPATCH $07, BELL
    DISPATCH $08, DSPBSP
    DISPATCH $09, DSPTAB
    DISPATCH $0A, DSPLF
    DISPATCH $0B, DSPHOM
    DISPATCH $0C, DSPCLS
    DISPATCH $0D, DSPCR
    DISPATCH $1B, ESCST

DRWCHK:
    LDA D_FAC7
    ANA A
    RZ
    POP PSW
    RET

LSTLIN:
    LDA SYSLIN
    ADI $08
    RET

ESCY:
    MVI A,$02
    .byte $01                           ; LXI B,$AF3E: skips the next two bytes

ESCST:
    .byte $3E                           ; MVI A,$AF: skips the next byte

ESCEND:
    XRA A
    STA ESCSTA
    RET

ESCTAB:
    DISPATCH 'j', DSPCLS
    DISPATCH 'E', DSPCLS
    DISPATCH 'K', DSPEOL
    DISPATCH 'J', DSPEOF
    DISPATCH 'l', DSPERL
    DISPATCH 'L', DSPILN
    DISPATCH 'M', DSPDLN
    DISPATCH 'Y', ESCY
    DISPATCH 'A', DSPUP
    DISPATCH 'B', DSPDWN
    DISPATCH 'C', DSPRHT
    DISPATCH 'D', DSPLFT
    DISPATCH 'H', DSPHOM
    DISPATCH 'p', RVSON
    DISPATCH 'q', RVSOFF
    DISPATCH 'P', DSPCON
    DISPATCH 'Q', DSPCOF
    DISPATCH 'T', SYSON
    DISPATCH 'U', SYSOFF
    DISPATCH 'V', LCKON
    DISPATCH 'W', LCKOFF
    DISPATCH 'X', ESCRES

DSPESC:
    MOV A,C
    CPI $1B
    MOV A,M
    JZ DSPESC_3
    ANA A
    JP DSPESC_1
    CALL ESCEND
    MOV A,C
    LXI H,$43B6
    MVI C,$16
    JMP DSPCTL_1

DSPESC_1:
    DCR A
    STA ESCSTA
    LDA LINLEN
    LXI D,CSRX
    JZ DSPESC_2
    LDA SCRLIN
    LXI H,SYSLIN
    ADD M
    DCX D

DSPESC_2:
    MOV B,A
    MOV A,C
    SUI $20
    CMP B
    INR A
    STAX D
    RC
    MOV A,B
    STAX D
    RET

RVSON:
    .byte $F6                           ; ORI $AF: skips the next byte

RVSOFF:
    XRA A
    STA REVFLG
    RET

SYSOFF:
    XRA A
    .byte $C2                           ; JNZ $FF3E: skips the next two bytes, unless it jumps

SYSON:
    MVI A,$FF
    STA SYSLIN
    RET

LCKON:
    .byte $F6                           ; ORI $AF: skips the next byte

LCKOFF:
    XRA A
    STA SCRLCK
    RET

DSPESC_3:
    INX H
    MOV M,A
    JMP ESCST

ESCRES:
    LXI H,ESCSTA+1
    MOV A,M
    MVI M,$00
    DCX H
    MOV M,A
    RET

DSPRHT:
    LDA LINLEN
    CMP H
    RZ
    INR H
    JMP CSRSET

DSPLFT:
    DCR H
    RZ
    JMP CSRSET

DSPBSP:
    CALL DSPLFT
    RNZ
    LDA LINLEN
    MOV H,A

DSPUP:
    DCR L
    RZ
    JMP CSRSET

DSPDWN:
    CALL L_63CD
    CMP L
    RZ
    JC DSPDWN_1
    INR L

CSRSET:
    SHLD CSRY
    RET

DSPDWN_1:
    DCR L
    XRA A
    JMP CSRSET

DSPTAB:
    LDA CSRX
    PUSH PSW
    MVI A,$20
    RST 4
    POP B
    LDA CSRX
    CMP B
    RZ
    DCR A
    ANI $07
    JNZ DSPTAB
    RET

DSPLF:
    CALL DSPDWN
    RNZ
    LDA SCRLCK
    ANA A
    RNZ
    CALL CSRSET
    CALL PRVSCR
    MVI L,$01
    JMP DSPDLN_1

DSPHOM:
    MVI L,$01

DSPCR:
    MVI H,$01
    JMP CSRSET

DSPCON:
    MVI A,$01
    STA CSRFLG
    CALL DRWCHK
    JMP SHWCSR

DSPCOF:
    XRA A
    STA CSRFLG
    CALL DRWCHK
    JMP HIDCSR

DSPDLN:
    CALL DSPCR

DSPDLN_1:
    CALL DRWCHK
    CALL LSTLIN
    SUB L
    RC
    JZ DSPERL

DSPDLN_2:
    PUSH PSW
    MVI H,$28

DSPDLN_3:
    INR L
    CALL GETCEL
    DCR L
    CALL PUTCEL
    DCR H
    JNZ DSPDLN_3
    INR L
    POP PSW
    DCR A
    JNZ DSPDLN_2
    JMP DSPERL

DSPILN:
    CALL DSPCR
    CALL DRWCHK
    CALL LSTLIN
    MOV H,A
    SUB L
    RC
    JZ DSPERL
    MOV L,H

DSPILN_1:
    PUSH PSW
    MVI H,$28

DSPILN_2:
    DCR L
    CALL GETCEL
    INR L
    CALL PUTCEL
    DCR H
    JNZ DSPILN_2
    DCR L
    POP PSW
    DCR A
    JNZ DSPILN_1
    JMP DSPERL

GETCEL:
    PUSH H
    PUSH H
    CALL CELADR
    MOV C,M
    POP H
    CALL REVBIT
    ANA M
    POP H
    RET

DSPDEL:
    LDA REVFLG
    PUSH PSW
    CALL EXTREV
    MVI A,$08
    RST 4
    MVI A,$20
    RST 4
    MVI A,$08
    RST 4
    POP PSW
    ANA A
    RZ
    JMP ENTREV

DSPERL:
    MVI H,$01

DSPEOL:
    CALL DRWCHK

DSPEOL_1:
    MVI C,$20
    XRA A
    CALL PUTCEL
    INR H
    MOV A,H
    CPI $29
    JC DSPEOL_1
    RET

DSPCLS:
    CALL DSPHOM
    CALL PRVCLR

DSPEOF:
    CALL DRWCHK

DSPEOF_1:
    CALL DSPEOL
    CALL LSTLIN
    CMP L
    RC
    RZ
    MVI H,$01
    INR L
    JMP DSPEOF_1

DSPPUT:
    CALL DRWCHK
    LDA REVFLG

PUTCEL:
    PUSH H
    PUSH PSW
    PUSH H
    PUSH H
    CALL REVSET
    POP H
    CALL CELADR
    MOV M,C
    POP D
    CALL DRWCHR
    POP PSW
    ANA A
    POP H
    RZ
    DI
    MVI A,$0D
    SIM
    EI
    CALL CSRINV
    MVI A,$09
    SIM
    RET

CELADR:
    MOV A,L
    ADD A
    ADD A
    ADD L
    ADD A
    ADD A
    ADD A
    MOV E,A
    SBB A
    CMA
    MOV D,A
    MOV L,H
    MVI H,$00
    DAD D
    LXI D,BEGLCD+$100-$29
    DAD D
    RET

REVSET:
    MOV B,A
    CALL REVBIT
    INR B
    DCR B
    JZ REVSET_1
    ORA M
    MOV M,A
    RET

REVSET_1:
    CMA
    ANA M
    MOV M,A
    RET

REVBIT:
    MOV A,L
    ADD A
    ADD A
    ADD L
    MOV L,A
    MOV A,H
    DCR A
    PUSH PSW
    RRC
    RRC
    RRC
    ANI $1F
    ADD L
    MOV L,A
    MVI H,$00
    LXI D,REVMAP-5
    DAD D
    POP PSW
    ANI $07
    MOV D,A
    XRA A
    STC

REVBIT_1:
    RAR
    DCR D
    JP REVBIT_1
    RET

REVFLP:
    PUSH H
    CALL REVBIT
    XRA M
    MOV M,A
    POP H
    RET

PRVCLR:
    CALL DRWCHK
    LDA D_F650
    ADD A
    RP
    PUSH H
    LXI H,PRVBUF
    LXI B,$0140

PRVCLR_1:
    MVI M,$20
    INX H
    DCX B
    MOV A,B
    ORA C
    JNZ PRVCLR_1
    POP H
    RET

PRVSCR:
    CALL DRWCHK
    LDA D_F650
    ADD A
    RP
    LXI D,PRVBUF
    LXI H,PRVBUF+40
    LXI B,$0140
    JMP L_6BDB

REDRAW:
    CALL HIDCSR
    MVI L,$01

REDRAW_1:
    MVI H,$01

REDRAW_2:
    CALL GETCEL
    CALL PUTCEL
    INR H
    MOV A,H
    CPI $29
    JNZ REDRAW_2
    INR L
    MOV A,L
    CPI $09
    JNZ REDRAW_1
    JMP DSP_3

PRVSHW:
    LXI H,PRVBUF
    MVI E,$01

PRVSHW_1:
    MVI D,$01

PRVSHW_2:
    PUSH H
    PUSH D
    MOV C,M
    CALL DRWCHR
    POP D
    POP H
    INX H
    INR D
    MOV A,D
    CPI $29
    JNZ PRVSHW_2
    INR E
    MOV A,E
    CPI $09
    JNZ PRVSHW_1
    RET

QINLIN:
    MVI A,$3F
    RST 4
    MVI A,$20
    RST 4
